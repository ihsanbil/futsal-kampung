// Definisi dan penilaian dua indeks unik lower(username)/lower(email),
// dipakai bersama migrasi store-pg.js dan alat diagnosis-duplikat.js
// supaya keduanya tidak pernah berbeda vonis soal indeks yang sama.
//
// Nama indeks saja bukan bukti perlindungan. Indeks bernama sama bisa
// saja unik dan valid tetapi definisinya beda: mengindeks kolom lain
// (lower(email) di nama username), kolom biasa tanpa lower(), gabungan
// beberapa kolom (unik gabungannya tidak menjamin lower(username) unik
// sendiri), indeks parsial berpredikat WHERE (hanya sebagian baris),
// kolasi lain, atau operator class bukan bawaan seperti
// text_pattern_ops yang kesamaannya per byte. CREATE UNIQUE INDEX
// IF NOT EXISTS melewati semua itu diam diam, jadi keadaan dan
// definisinya wajib diperiksa sesudah pemasangan.

export const INDEKS_UNIK = [
  { nama: "accounts_username_lower_uidx", kolom: "username", kunciPublik: true },
  { nama: "accounts_email_lower_uidx", kolom: "email", kunciPublik: false },
];

/**
 * Kueri keadaan indeks bernama $1 (array nama) pada tabel accounts yang
 * sama dengan yang dituju CREATE INDEX ... ON accounts, yaitu yang
 * ketemu lewat search_path ('accounts'::regclass). Indeks bernama sama
 * di skema lain atau pada tabel lain tidak ikut terbaca; bila nama itu
 * dipakai relasi lain di skema yang sama, barisnya tidak ditemukan dan
 * pemanggil melaporkannya.
 */
export const SQL_KEADAAN_INDEKS = `
  SELECT c.relname AS nama, i.indisunique AS unik, i.indisvalid AS valid,
         i.indisready AS siap, pg_get_indexdef(i.indexrelid) AS definisi,
         pg_get_expr(i.indexprs, i.indrelid) AS ekspresi,
         i.indnkeyatts AS jumlah_kunci, i.indpred IS NOT NULL AS parsial,
         am.amname AS metode, oc.opcname AS opclass_nama,
         oc.opcdefault AS opclass_default,
         i.indcollation[0] = a.attcollation AS kolasi_cocok
    FROM pg_index i
    JOIN pg_class c ON c.oid = i.indexrelid
    JOIN pg_am am ON am.oid = c.relam
    LEFT JOIN pg_opclass oc ON oc.oid = i.indclass[0]
    LEFT JOIN pg_attribute a ON a.attrelid = i.indrelid
      AND a.attname = CASE c.relname
        WHEN 'accounts_username_lower_uidx' THEN 'username'
        WHEN 'accounts_email_lower_uidx' THEN 'email' END
   WHERE i.indrelid = 'accounts'::regclass AND c.relname = ANY($1)`;

/**
 * Normalisasi ekspresi dari pg_get_expr supaya bentuk setara yang
 * ditulis Postgres sendiri tidak jadi peringatan palsu:
 * lower((username)::text) dan lower(username) adalah indeks yang sama.
 * Cast ke text/varchar tidak mengubah nilai, jadi dibuang; sisanya
 * harus persis lower(<kolom>). Ekspresi lain, termasuk upper(), trim(),
 * atau kolom lain, sengaja tidak dianggap setara: definisinya beda dan
 * operator yang memutuskan, bukan migrasi yang menebak.
 */
export function normalEkspresi(ekspresi) {
  if (!ekspresi) return null;
  let s = String(ekspresi).toLowerCase().replace(/\s+/g, "").replace(/"/g, "");
  s = s.replace(/^pg_catalog\./, "");
  s = s.replace(/::(text|varchar|charactervarying)/g, "");
  // Kurung ganda mengelilingi satu nama: lower((username)) -> lower(username).
  let sebelum;
  do {
    sebelum = s;
    s = s.replace(/\(\(([a-z_][a-z0-9_]*)\)\)/g, "($1)");
  } while (s !== sebelum);
  return s;
}

/**
 * Nilai satu baris SQL_KEADAAN_INDEKS (atau null bila indeks tidak
 * ditemukan) terhadap definisi yang diharapkan. Mengembalikan daftar
 * masalah berbahasa jelas; sehat hanya bila daftarnya kosong. Kolom
 * INCLUDE, urutan DESC, dan NULLS NOT DISTINCT tidak dipermasalahkan:
 * ketiganya tidak mengubah jaminan unik lower(<kolom>) pada kolom
 * NOT NULL ini.
 */
export function nilaiIndeksUnik(d, baris) {
  if (!baris) {
    return { sehat: false, definisiCocok: false, keadaan: null,
      masalah: ["tidak ditemukan pada tabel accounts sesudah pemasangan " +
        "(nama itu mungkin dipakai relasi lain di skema yang sama)"] };
  }
  const masalah = [];
  if (!baris.unik) masalah.push("tidak unik (indisunique=false)");
  if (!baris.valid) masalah.push("tidak valid (indisvalid=false)");
  if (!baris.siap) masalah.push("tidak siap (indisready=false)");

  const definisiMasalah = [];
  const ekspresi = normalEkspresi(baris.ekspresi);
  if (ekspresi !== `lower(${d.kolom})`)
    definisiMasalah.push("definisi ekspresinya " +
      (baris.ekspresi ? `"${baris.ekspresi}"` : "bukan ekspresi (kolom biasa)") +
      `, bukan lower(${d.kolom})`);
  if (Number(baris.jumlah_kunci) !== 1)
    definisiMasalah.push(`jumlah kolom kuncinya ${baris.jumlah_kunci}, ` +
      `bukan 1 (indeks komposit tidak menjamin lower(${d.kolom}) unik sendiri)`);
  if (baris.parsial)
    definisiMasalah.push("indeks parsial berpredikat WHERE, " +
      "jadi hanya sebagian baris yang dilindungi");
  if (baris.metode !== "btree")
    definisiMasalah.push(`metode indeksnya ${baris.metode ?? "tidak diketahui"}, bukan btree`);
  if (!baris.opclass_default)
    definisiMasalah.push("operator class-nya " +
      `${baris.opclass_nama ?? "tidak diketahui"}, bukan bawaan text ` +
      "(kesamaannya bisa beda, misalnya per byte pada text_pattern_ops)");
  if (!baris.kolasi_cocok)
    definisiMasalah.push(`kolasinya beda dari kolasi kolom ${d.kolom}`);
  masalah.push(...definisiMasalah);

  return {
    sehat: masalah.length === 0,
    definisiCocok: definisiMasalah.length === 0,
    masalah,
    keadaan: {
      indisunique: !!baris.unik, indisvalid: !!baris.valid,
      indisready: !!baris.siap, ekspresi: baris.ekspresi ?? null,
      jumlahKunci: baris.jumlah_kunci ?? null, parsial: !!baris.parsial,
      metode: baris.metode ?? null, opclass: baris.opclass_nama ?? null,
      definisiCocok: definisiMasalah.length === 0,
    },
  };
}
