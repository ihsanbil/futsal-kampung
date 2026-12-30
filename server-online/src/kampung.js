// Kampung online: orang yang sedang menjelajah kampung saling terlihat.
// Semuanya hanya di memori. Satu akun satu badan; sambungan baru dari
// akun yang sama menggantikan yang lama. Yang saling blokir tidak
// pernah dikirimi kabar satu sama lain.
//
// Biner dari klien, 8 bait: x i16, z i16 (cm), hadap u8, laju u8
// (0,1 m/dtk), keadaan u8 (bit), gerak u8. Server tidak mengartikan
// isinya selain batas kampung, lalu menggabungkannya jadi satu paket
// per putaran: [nomor u8 + 8 bait] untuk tiap orang yang berubah.
export const PANJANG_GERAK = 8;
const BATAS_CM = 14000;
const GAYA_MAKS = 15; // nomor gaya di game
const UCAP_MAKS = 15; // nomor kalimat siap pakai di game, tidak ada teks bebas
const HEX = /^[0-9a-f]{6}$/;
const KUNCI = /^[a-z_]{1,16}$/;

const bulat = (v, maks) => (Number.isInteger(v) && v >= -1 && v <= maks ? v : 0);

// Penampilan dari klien disaring jadi warna dan angka saja, supaya
// tidak ada teks atau isi besar yang ikut tersebar ke pemain lain.
export function bersihRupa(r) {
  const o = r && typeof r === "object" && !Array.isArray(r) ? r : {};
  const warna = Array.isArray(o.warna) ? o.warna.slice(0, 5) : [];
  while (warna.length < 5) warna.push("c8c8c8");
  const tampil = {};
  const isi = o.tampil && typeof o.tampil === "object" && !Array.isArray(o.tampil) ? Object.entries(o.tampil) : [];
  for (const [k, v] of isi.slice(0, 24)) if (KUNCI.test(k)) tampil[k] = bulat(v, 999);
  return {
    warna: warna.map((w) => (typeof w === "string" && HEX.test(w) ? w : "c8c8c8")),
    angka: Array.from({ length: 8 }, (_, i) => bulat(Array.isArray(o.angka) ? o.angka[i] : 0, 999)),
    tampil,
    benih: Number.isInteger(o.benih) ? Math.abs(o.benih) % 1_000_000 : 0,
  };
}

export function buatKampung({ cfg, blokirDari, temanDari, ruangMilik }) {
  const semua = new Set(); // kampung
  const perAkun = new Map(); // accountId -> orang
  let detak = null;

  const hidup = (o) => !o.conn.closed;
  const kirim = (o, isi) => { if (hidup(o)) o.conn.sendText(JSON.stringify(isi)); };
  const lihat = (a, b) => a !== b && !a.blokir.has(b.accountId) && !b.blokir.has(a.accountId);
  const kabari = (o, isi) => { for (const x of o.kampung.orang.values()) if (lihat(x, o)) kirim(x, isi); };
  const publik = (o) => ({ n: o.n, username: o.username, platform: o.platform, rupa: o.rupa });

  function putaran() {
    for (const k of semua) {
      const baru = [...k.orang.values()].filter((o) => o.berubah);
      if (!baru.length) continue;
      for (const o of baru) o.berubah = false;
      for (const x of k.orang.values()) {
        const isi = baru.filter((o) => lihat(x, o)).map((o) => o.gerak);
        if (isi.length && hidup(x)) x.conn.sendBinary(Buffer.concat(isi));
      }
    }
  }

  // Pilih kampung: yang ada temannya dulu, lalu yang paling ramai.
  function pilih(versi, teman) {
    let hasil = null, nilai = -1;
    for (const k of semua) {
      if (k.versi !== versi || k.orang.size >= cfg.kampungMaks) continue;
      let t = 0;
      for (const o of k.orang.values()) if (teman.has(o.accountId)) t++;
      if (t * 100 + k.orang.size > nilai) { nilai = t * 100 + k.orang.size; hasil = k; }
    }
    if (!hasil) {
      hasil = { versi, orang: new Map() };
      semua.add(hasil);
    }
    return hasil;
  }

  function keluar(o, kode = 1000, sebab = "bye") {
    if (o.keluar) return;
    o.keluar = true;
    o.kampung.orang.delete(o.n);
    if (perAkun.get(o.accountId) === o) perAkun.delete(o.accountId);
    kabari(o, { type: "pergi", n: o.n });
    if (!o.kampung.orang.size) semua.delete(o.kampung);
    if (!semua.size && detak) { clearInterval(detak); detak = null; }
    if (hidup(o)) o.conn.close(kode, sebab);
  }

  return {
    jumlah: () => perAkun.size,
    // Dipanggil sesudah sesi dan akunnya diperiksa. Mengembalikan
    // pengurus pesan, atau null kalau koneksinya sudah tertutup.
    async masuk(conn, akun, platform, versi, rupa) {
      const teman = await temanDari(akun.id);
      const blokir = await blokirDari(akun.id);
      // Mulai di sini tidak ada yang ditunggu lagi, jadi tidak ada
      // sambungan lain yang bisa menyela di tengah.
      if (conn.closed) return null;
      const lama = perAkun.get(akun.id);
      if (lama) keluar(lama, 4001, "masuk di perangkat lain");
      const k = pilih(versi, teman);
      let n = 1;
      while (k.orang.has(n)) n++;
      const o = { n, conn, accountId: akun.id, username: akun.username, platform, rupa: bersihRupa(rupa), blokir,
        kampung: k, gerak: null, berubah: false, keluar: false, ajakPada: 0 };
      k.orang.set(n, o);
      perAkun.set(akun.id, o);
      if (!detak) {
        detak = setInterval(putaran, cfg.kampungDetakMs);
        detak.unref?.();
      }
      const lain = [...k.orang.values()].filter((x) => lihat(o, x));
      kirim(o, { type: "kampung", aku: n, maks: cfg.kampungMaks, orang: lain.map(publik) });
      const letak = lain.filter((x) => x.gerak).map((x) => x.gerak);
      if (letak.length) conn.sendBinary(Buffer.concat(letak));
      kabari(o, { type: "datang", ...publik(o) });
      return {
        teks(msg) {
          if (o.keluar) return;
          const tuju = () => {
            const x = k.orang.get(msg.ke);
            return x && lihat(o, x) ? x : null;
          };
          switch (msg.type) {
            case "bye": return keluar(o);
            case "rupa":
              o.rupa = bersihRupa(msg.rupa);
              return kabari(o, { type: "rupa", n, rupa: o.rupa });
            case "gaya":
              if (Number.isInteger(msg.g) && msg.g >= 0 && msg.g <= GAYA_MAKS) kabari(o, { type: "gaya", n, g: msg.g });
              return;
            case "ucap":
              if (Number.isInteger(msg.i) && msg.i >= 0 && msg.i <= UCAP_MAKS) kabari(o, { type: "ucap", n, i: msg.i });
              return;
            case "ajak": {
              // Mengajak tanding: hanya ke ruang yang benar milik pengajak.
              const x = tuju();
              const kini = Date.now();
              if (!x || kini - o.ajakPada < cfg.kampungAjakMs || ruangMilik(o.accountId) !== msg.kode)
                return kirim(o, { type: "ajak_gagal", ke: msg.ke });
              o.ajakPada = kini;
              return kirim(x, { type: "ajak", n, kode: msg.kode });
            }
            case "jawab": {
              const x = tuju();
              if (x) kirim(x, { type: "jawab", n, ya: msg.ya === true });
              return;
            }
          }
        },
        biner(buf) {
          if (o.keluar || buf.length !== PANJANG_GERAK) return;
          if (Math.abs(buf.readInt16LE(0)) > BATAS_CM || Math.abs(buf.readInt16LE(2)) > BATAS_CM) return;
          o.gerak = Buffer.concat([Buffer.from([n]), buf]);
          o.berubah = true;
        },
        putus() { keluar(o); },
      };
    },
    keluarkan(accountId) {
      const o = perAkun.get(accountId);
      if (o) keluar(o, 1008, "sesi berakhir");
    },
    // Sesudah daftar blokir berubah: dua-duanya langsung hilang atau muncul lagi.
    blokirBerubah(a, b, blokirA) {
      const x = perAkun.get(a), y = perAkun.get(b);
      if (x) x.blokir = blokirA;
      if (!x || !y || x.kampung !== y.kampung) return;
      for (const [p, q] of [[x, y], [y, x]]) kirim(p, lihat(p, q) ? { type: "datang", ...publik(q) } : { type: "pergi", n: q.n });
    },
    tutupSemua() { for (const o of [...perAkun.values()]) keluar(o, 1001, "server tutup"); },
  };
}
