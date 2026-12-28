// Diagnosis duplikat username/email beda huruf besar kecil di Postgres,
// pasangan migrasi gagal-lembut pasangIndeksUnik di src/store-pg.js.
//
// Bawaan alat ini HANYA membaca (transaksi READ ONLY): keadaan dua indeks
// unik lower(username)/lower(email) dan grup akun yang bertabrakan,
// lengkap dengan umur akun, status verifikasi/nonaktif, dan jumlah data
// terkaitnya, supaya manusia bisa memutuskan akun mana yang dipertahankan.
// Email tidak pernah dicetak; grup email dikenali lewat id dan username
// anggotanya.
//
// Pembersihan tidak pernah otomatis dan tidak pernah menghapus akun.
// Satu-satunya jalan mengubah data adalah karantina eksplisit per id:
//
//   DATABASE_URL=... node tools/diagnosis-duplikat.js \
//     --karantina=<id1>,<id2> --konfirmasi=KARANTINA-2 \
//     --cadangan=/jalan/aman/cadangan-karantina.json
//
// Karantina, dalam satu transaksi dengan baris terkunci dan divalidasi
// ulang: menulis berkas cadangan (username/email lama, mode 600, tidak
// menimpa berkas yang sudah ada), mengganti hanya kolom yang bertabrakan
// (username jadi duplikat-<hash id>, email jadi duplikat-<hash id>@invalid),
// menonaktifkan akun, membuang kode verifikasi/reset, dan mencabut semua
// sesinya. Data game, save, ranked, dan riwayatnya utuh, jadi keputusan
// bisa dibatalkan manual dari berkas cadangan. Grup yang semua anggotanya
// dikarantina ditolak: minimal satu akun harus dipertahankan. Sesudah
// karantina, restart server supaya indeks unik dicoba dipasang lagi.
//
// Kode keluar diagnosis: 0 bila indeks sehat dan tidak ada duplikat,
// 2 bila ada yang harus dibersihkan, 1 bila alatnya sendiri gagal.
import { createHash } from "node:crypto";
import { writeFile } from "node:fs/promises";
import { pathToFileURL } from "node:url";
import {
  INDEKS_UNIK, SQL_KEADAAN_INDEKS, nilaiIndeksUnik,
} from "../src/indeks-unik.js";

// Definisi dan vonis sehat indeks sama persis dengan migrasi
// pasangIndeksUnik, dari src/indeks-unik.js.
export const INDEKS = INDEKS_UNIK;

const BANTUAN = `Pakai:
  node tools/diagnosis-duplikat.js [--batas=50]
      Diagnosis saja (bawaan, hanya membaca). DATABASE_URL wajib terisi.
  node tools/diagnosis-duplikat.js --karantina=<id>[,<id>...] \\
      --konfirmasi=KARANTINA-<jumlah id> --cadangan=<berkas baru>
      Karantina akun duplikat yang disebut satu per satu. Tidak menghapus
      akun; lihat penjelasan di kepala berkas ini.`;

export function uraiArgumen(argv) {
  const hasil = { mode: "diagnosis", ids: [], konfirmasi: "", cadangan: "", batas: 50 };
  for (const a of argv) {
    if (a === "--bantuan" || a === "-h") return { mode: "bantuan" };
    else if (a.startsWith("--karantina="))
      hasil.ids.push(...a.slice(12).split(",").map((s) => s.trim()).filter(Boolean));
    else if (a.startsWith("--konfirmasi=")) hasil.konfirmasi = a.slice(13);
    else if (a.startsWith("--cadangan=")) hasil.cadangan = a.slice(11);
    else if (a.startsWith("--batas=")) {
      hasil.batas = Number(a.slice(8));
      if (!Number.isSafeInteger(hasil.batas) || hasil.batas < 1 || hasil.batas > 500)
        throw new Error("--batas harus bilangan 1 sampai 500");
    } else throw new Error("argumen tidak dikenal: " + a);
  }
  hasil.ids = [...new Set(hasil.ids)];
  if (hasil.ids.length) {
    hasil.mode = "karantina";
    if (hasil.konfirmasi !== `KARANTINA-${hasil.ids.length}`)
      throw new Error(`karantina butuh --konfirmasi=KARANTINA-${hasil.ids.length}`);
    if (!hasil.cadangan)
      throw new Error("karantina butuh --cadangan=<berkas baru> untuk menyimpan nilai lama");
  } else if (hasil.konfirmasi || hasil.cadangan) {
    throw new Error("--konfirmasi/--cadangan hanya untuk --karantina");
  }
  return hasil;
}

const sidikId = (id) => createHash("sha256").update(String(id)).digest("hex").slice(0, 12);
export const namaKarantina = (id) => `duplikat-${sidikId(id)}`;
export const emailKarantina = (id) => `duplikat-${sidikId(id)}@invalid`;

async function denganKlien(pool, jalan) {
  const klien = pool.connect ? await pool.connect() : pool;
  try {
    return await jalan(klien);
  } finally {
    klien.release?.();
  }
}

/** Keadaan indeks dan grup duplikat. Hanya SELECT dalam READ ONLY. */
export async function diagnosis(pool, { batas = 50 } = {}) {
  return denganKlien(pool, async (klien) => {
    await klien.query("BEGIN READ ONLY");
    try {
      await klien.query("SET LOCAL statement_timeout = '30s'");
      const idx = await klien.query(SQL_KEADAAN_INDEKS,
        [INDEKS.map((d) => d.nama)]);
      const indeks = INDEKS.map((d) => {
        const r = idx.rows.find((x) => x.nama === d.nama);
        // Unik dan valid saja tidak cukup: definisi ekspresi, jumlah
        // kolom kunci, predikat parsial, kolasi, dan opclass ikut
        // dinilai, sama seperti peringatan migrasi di server.
        const nilai = nilaiIndeksUnik(d, r || null);
        return { nama: d.nama, kolom: d.kolom, ada: Boolean(r),
          unik: Boolean(r?.unik), valid: Boolean(r?.valid),
          siap: Boolean(r?.siap), definisi: r?.definisi ?? null,
          ekspresi: r?.ekspresi ?? null, parsial: Boolean(r?.parsial),
          masalah: nilai.masalah, sehat: nilai.sehat };
      });

      const duplikat = {};
      const semuaId = new Set();
      for (const d of INDEKS) {
        // Satu grup lebih dari batas, supaya terpotongnya ketahuan.
        const r = await klien.query(
          `SELECT lower(${d.kolom}) AS kunci, COUNT(*)::int AS jumlah,
                  array_agg(id ORDER BY created_at, id) AS ids,
                  array_agg(${d.kolom} ORDER BY created_at, id) AS nilai
             FROM accounts GROUP BY lower(${d.kolom})
            HAVING COUNT(*) > 1
            ORDER BY COUNT(*) DESC, lower(${d.kolom})
            LIMIT $1`, [batas + 1]);
        const grup = r.rows.slice(0, batas).map((x) => {
          x.ids.forEach((id) => semuaId.add(id));
          // Email tidak dicetak: grupnya cukup dikenali dari id anggotanya.
          return d.kolom === "username"
            ? { kunci: x.kunci, nilai: x.nilai, jumlah: x.jumlah, ids: x.ids }
            : { jumlah: x.jumlah, ids: x.ids };
        });
        duplikat[d.kolom] = { grup, terpotong: r.rows.length > batas };
      }

      // Bekal memilih akun yang dipertahankan, tanpa email.
      const akun = {};
      if (semuaId.size) {
        const r = await klien.query(
          `SELECT a.id, a.username, a.created_at, a.email_verified, a.disabled,
                  (SELECT COUNT(*)::int FROM sessions s WHERE s.account_id = a.id) AS sesi,
                  (SELECT COUNT(*)::int FROM saves v WHERE v.account_id = a.id) AS save,
                  (SELECT COUNT(*)::int FROM friendships f
                    WHERE f.a_id = a.id OR f.b_id = a.id) AS pertemanan,
                  (SELECT COUNT(*)::int FROM ranked_points p WHERE p.account_id = a.id) AS ranked,
                  (SELECT COUNT(*)::int FROM feature_rows fr WHERE fr.account_id = a.id) AS fitur
             FROM accounts a WHERE a.id = ANY($1)`, [[...semuaId]]);
        for (const x of r.rows) akun[x.id] = {
          username: x.username, dibuatPada: Number(x.created_at),
          emailTerverifikasi: Boolean(x.email_verified),
          dinonaktifkan: Boolean(x.disabled),
          dataTerkait: { sesi: x.sesi, save: x.save, pertemanan: x.pertemanan,
            ranked: x.ranked, fitur: x.fitur },
        };
      }
      await klien.query("COMMIT");

      const jumlahGrup = duplikat.username.grup.length + duplikat.email.grup.length;
      const saran = [];
      if (jumlahGrup)
        saran.push("Pilih sendiri akun yang dipertahankan di tiap grup " +
          "(bandingkan dibuatPada, emailTerverifikasi, dan dataTerkait), " +
          "lalu karantina sisanya satu per satu lewat --karantina. " +
          "Alat ini tidak memilihkan dan tidak menghapus akun.");
      for (const i of indeks) {
        if (i.sehat) continue;
        if (!i.ada && !duplikat[i.kolom].grup.length && !duplikat[i.kolom].terpotong)
          saran.push(`Indeks ${i.nama} belum ada padahal tidak ada duplikat ` +
            `${i.kolom}: restart server supaya pemasangannya dicoba lagi, ` +
            "lalu diagnosis ulang.");
        else if (i.ada)
          saran.push(`Indeks ${i.nama} ada tetapi TIDAK melindungi ` +
            `keunikan lower(${i.kolom}): ${i.masalah.join("; ")}. ` +
            "Jangan diandalkan; perbaiki manual di jendela perawatan " +
            "(misalnya drop lalu buat ulang persis lower(" + i.kolom +
            ") sesudah duplikat dibersihkan) lalu restart dan diagnosis " +
            "ulang. Alat ini tidak mengubah atau men-drop indeks.");
        else
          saran.push(`Indeks ${i.nama} belum ada: bersihkan duplikat ` +
            `${i.kolom} dulu, lalu restart server supaya pemasangannya ` +
            "dicoba lagi.");
      }
      if (!jumlahGrup && indeks.every((i) => i.sehat))
        saran.push("Tidak ada duplikat dan kedua indeks unik sehat.");
      return { waktu: new Date().toISOString(), indeks, duplikat, akun,
        ringkasan: { grupUsername: duplikat.username.grup.length,
          grupEmail: duplikat.email.grup.length,
          indeksSehat: indeks.filter((i) => i.sehat).length },
        saran };
    } catch (e) {
      await klien.query("ROLLBACK").catch(() => {});
      throw e;
    }
  });
}

/**
 * Periksa baris terkunci: tiap id harus anggota grup duplikat, dan tiap
 * grup yang disentuh harus menyisakan minimal satu akun di luar daftar
 * karantina. Mengembalikan rencana per id; melempar galat bila tidak aman.
 */
export function rencanaKarantina(baris, ids) {
  const perId = new Map(baris.map((r) => [r.id, r]));
  const grup = { username: new Map(), email: new Map() };
  for (const r of baris)
    for (const kolom of ["username", "email"]) {
      const kunci = String(r[kolom]).toLowerCase();
      if (!grup[kolom].has(kunci)) grup[kolom].set(kunci, []);
      grup[kolom].get(kunci).push(r.id);
    }
  const dipilih = new Set(ids);
  return ids.map((id) => {
    const r = perId.get(id);
    if (!r) throw new Error("akun tidak ditemukan: " + id);
    const tabrakan = ["username", "email"].filter((kolom) =>
      grup[kolom].get(String(r[kolom]).toLowerCase()).length > 1);
    if (!tabrakan.length)
      throw new Error("akun bukan anggota grup duplikat, menolak karantina: " + id);
    for (const kolom of tabrakan) {
      const anggota = grup[kolom].get(String(r[kolom]).toLowerCase());
      if (anggota.every((x) => dipilih.has(x)))
        throw new Error(`semua anggota grup duplikat ${kolom} ikut ` +
          "dikarantina; pertahankan minimal satu akun");
    }
    return { id, usernameLama: r.username, emailLama: r.email,
      dinonaktifkanLama: Boolean(r.disabled),
      usernameBaru: tabrakan.includes("username") ? namaKarantina(id) : null,
      emailBaru: tabrakan.includes("email") ? emailKarantina(id) : null };
  });
}

/**
 * Karantina eksplisit. `tulisCadangan(objek)` wajib ada dan dipanggil
 * sebelum perubahan apa pun; bila ia gagal, transaksi dibatalkan.
 * Hasil yang dikembalikan tidak memuat email.
 */
export async function karantina(pool, { ids, konfirmasi, tulisCadangan }) {
  if (konfirmasi !== `KARANTINA-${ids.length}`)
    throw new Error(`karantina butuh konfirmasi KARANTINA-${ids.length}`);
  if (typeof tulisCadangan !== "function")
    throw new Error("karantina butuh penulis berkas cadangan");
  return denganKlien(pool, async (klien) => {
    await klien.query("BEGIN");
    try {
      await klien.query("SET LOCAL lock_timeout = '5s'");
      await klien.query("SET LOCAL statement_timeout = '30s'");
      // Kunci akun terpilih beserta seluruh anggota grupnya, urut id
      // supaya dua karantina bersamaan tidak saling mengunci mati.
      const r = await klien.query(
        `SELECT id, username, email, disabled FROM accounts
          WHERE lower(username) IN
                  (SELECT lower(username) FROM accounts WHERE id = ANY($1))
             OR lower(email) IN
                  (SELECT lower(email) FROM accounts WHERE id = ANY($1))
          ORDER BY id FOR UPDATE`, [ids]);
      const rencana = rencanaKarantina(r.rows, ids);
      const usernameBaru = rencana.map((p) => p.usernameBaru).filter(Boolean);
      const emailBaru = rencana.map((p) => p.emailBaru).filter(Boolean);
      const tabrakanNilai = async (sebelum) => {
        const cek = await klien.query(
          `SELECT (SELECT COUNT(*)::int FROM accounts
                    WHERE lower(username) = ANY($1::text[])) AS n_username,
                  (SELECT COUNT(*)::int FROM accounts
                    WHERE lower(email) = ANY($2::text[])) AS n_email`,
          [usernameBaru, emailBaru]);
        const pas = sebelum
          ? cek.rows[0].n_username === 0 && cek.rows[0].n_email === 0
          : cek.rows[0].n_username === usernameBaru.length &&
            cek.rows[0].n_email === emailBaru.length;
        if (!pas)
          throw new Error("nilai karantina bertabrakan dengan akun lain; dibatalkan" +
            (sebelum ? "" : " (berkas cadangan sudah tertulis tetapi belum berlaku)"));
      };
      await tabrakanNilai(true);

      await tulisCadangan({ waktu: new Date().toISOString(),
        keterangan: "Nilai lama akun yang dikarantina alat diagnosis-duplikat. " +
          "Berisi email: simpan seperti rahasia, hapus sesudah tidak perlu.",
        akun: rencana });

      for (const p of rencana)
        await klien.query(
          `UPDATE accounts
              SET username = COALESCE($2, username),
                  email = COALESCE($3, email),
                  disabled = TRUE,
                  verify_code_hash = NULL, verify_expires_at = NULL,
                  reset_code_hash = NULL, reset_expires_at = NULL
            WHERE id = $1`, [p.id, p.usernameBaru, p.emailBaru]);
      await klien.query("DELETE FROM sessions WHERE account_id = ANY($1)", [ids]);

      // Nama/email karantina tidak boleh bertabrakan dengan akun mana pun,
      // termasuk yang lahir bersamaan di luar kunci grup tadi.
      await tabrakanNilai(false);
      await klien.query("COMMIT");
      return rencana.map((p) => ({ id: p.id,
        usernameLama: p.usernameLama, usernameBaru: p.usernameBaru,
        emailDiganti: Boolean(p.emailBaru) }));
    } catch (e) {
      await klien.query("ROLLBACK").catch(() => {});
      throw e;
    }
  });
}

async function utama(argv) {
  const arg = uraiArgumen(argv);
  if (arg.mode === "bantuan") { console.log(BANTUAN); return 0; }
  if (!process.env.DATABASE_URL)
    throw new Error("DATABASE_URL belum terisi; alat ini tidak menebak database tujuan");
  let pg;
  try { pg = await import("pg"); }
  catch { throw new Error("paket pg belum terpasang: jalankan npm install di server-online"); }
  const pool = new pg.default.Pool({
    connectionString: process.env.DATABASE_URL, max: 1,
    connectionTimeoutMillis: 10_000, query_timeout: 35_000 });
  try {
    if (arg.mode === "karantina") {
      const hasil = await karantina(pool, { ids: arg.ids,
        konfirmasi: arg.konfirmasi,
        tulisCadangan: (isi) => writeFile(arg.cadangan,
          JSON.stringify(isi, null, 2) + "\n", { flag: "wx", mode: 0o600 }) });
      console.log(JSON.stringify({ karantina: hasil,
        langkahBerikut: "Restart server supaya indeks unik dicoba dipasang " +
          "lagi, lalu jalankan diagnosis ulang." }, null, 2));
      return 0;
    }
    const hasil = await diagnosis(pool, { batas: arg.batas });
    console.log(JSON.stringify(hasil, null, 2));
    const bersih = !hasil.ringkasan.grupUsername && !hasil.ringkasan.grupEmail &&
      !hasil.duplikat.username.terpotong && !hasil.duplikat.email.terpotong &&
      hasil.indeks.every((i) => i.sehat);
    return bersih ? 0 : 2;
  } finally {
    await pool.end();
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href)
  utama(process.argv.slice(2)).then(
    (kode) => { process.exitCode = kode; },
    (e) => { console.error("gagal: " + e.message); process.exitCode = 1; });
