// Ruang 2 lawan 2: empat kursi lewat satu kode. Kursi 0 dan 1 satu tim,
// 2 dan 3 tim lawannya. Kursi 0 selalu tuan rumah yang menghitung laga.
// Server hanya menjaga kursi, tanda siap, dan meneruskan biner:
// dari tuan rumah ke semua teman apa adanya, dari teman ke tuan rumah
// dengan satu bait nomor kursi di depan supaya tidak bisa dipalsukan.
import { randomBytes, randomInt } from "node:crypto";

export const KURSI = 4;
const URUT_MASUK = [2, 1, 3]; // yang pertama masuk jadi lawan, berikutnya kawan

export function buatRegu({ cfg, sha256, kodeDipakai = () => false }) {
  const ruang = new Map(); // kode -> ruang
  const token = new Map(); // hash token -> { r, akun }

  const hidup = (k) => !!(k?.conn && !k.conn.closed);
  const kirim = (k, isi) => { if (hidup(k)) k.conn.sendText(JSON.stringify(isi)); };
  const nomor = (r, k) => r.kursi.indexOf(k);

  function daftar(r) {
    return r.kursi.map((k) => k && { username: k.username, platform: k.platform, siap: k.siap, ada: hidup(k) });
  }
  function kabari(r) {
    const kursi = daftar(r);
    r.kursi.forEach((k, i) => kirim(k, { type: "regu", kode: r.kode, aku: i, mulai: r.mulai, kursi }));
  }
  function tutup(r, sebab) {
    if (r.tutup) return;
    r.tutup = true;
    clearTimeout(r.jam);
    ruang.delete(r.kode);
    for (const k of r.kursi) {
      if (!k) continue;
      token.delete(k.token);
      if (hidup(k)) {
        kirim(k, { type: sebab });
        k.conn.close(1000, sebab);
      }
    }
  }
  function pasangJam(r) {
    clearTimeout(r.jam);
    const batas = r.dibuat + (r.pernahMulai ? cfg.roomMaxMs : cfg.reguTtlMs);
    r.jam = setTimeout(() => tutup(r, "room_expired"), Math.max(0, batas - Date.now()));
    r.jam.unref?.();
  }
  function kursiBaru(akun, platform) {
    const rahasia = randomBytes(32).toString("base64url");
    return [rahasia, { accountId: akun.id, username: akun.username, platform, token: sha256(rahasia), conn: null, siap: false }];
  }
  function milik(accountId) {
    for (const r of ruang.values())
      if (r.kursi.some((k) => k?.accountId === accountId)) return r;
    return null;
  }
  // Keluar: tuan rumah menutup ruang, teman hanya mengosongkan kursinya
  // dan laga yang sedang jalan dilanjutkan komputer.
  function lepas(r, k) {
    if (r.tutup) return;
    const i = nomor(r, k);
    if (i < 0) return;
    if (i === 0) return tutup(r, "room_closed");
    r.kursi[i] = null;
    token.delete(k.token);
    if (hidup(k)) k.conn.close(1000, "bye");
    periksaSiap(r);
    kabari(r);
  }
  function periksaSiap(r) {
    if (r.mulai) return;
    const isi = r.kursi.filter(Boolean);
    if (isi.length < 2 || !isi.every((k) => hidup(k) && k.siap)) return;
    r.mulai = true;
    if (!r.pernahMulai) {
      r.pernahMulai = true;
      pasangJam(r);
    }
  }

  return {
    jumlah: () => ruang.size,
    ada: (kode) => ruang.has(kode),
    cari: (kode) => ruang.get(kode) || null,
    milik,
    buat(akun, platform, versi) {
      let kode;
      do { kode = String(randomInt(0, 1_000_000)).padStart(6, "0"); } while (ruang.has(kode) || kodeDipakai(kode));
      const [rahasia, k] = kursiBaru(akun, platform);
      const r = { kode, versi, dibuat: Date.now(), mulai: false, pernahMulai: false, tutup: false, jam: null, kursi: [k, null, null, null] };
      ruang.set(kode, r);
      token.set(k.token, { r, k });
      pasangJam(r);
      return { kode, rahasia, sampai: r.dibuat + cfg.reguTtlMs };
    },
    masuk(r, akun, platform) {
      const i = r.mulai || r.tutup ? undefined : URUT_MASUK.find((n) => !r.kursi[n]);
      if (i === undefined) return null;
      const [rahasia, k] = kursiBaru(akun, platform);
      r.kursi[i] = k;
      token.set(k.token, { r, k });
      kabari(r);
      return { rahasia, kursi: i };
    },
    keluarkan(accountId) {
      for (const r of [...ruang.values()]) {
        const k = r.kursi.find((x) => x?.accountId === accountId);
        if (k) lepas(r, k);
      }
    },
    cariToken: (hash) => token.get(hash) || null,
    // Koneksi yang sudah lolos pemeriksaan sesi duduk di kursinya.
    sambung(pegang, conn, akun, platform) {
      const { r, k } = pegang;
      if (r.tutup || nomor(r, k) < 0 || k.conn) return null;
      k.conn = conn;
      k.username = akun.username;
      k.platform = platform;
      kabari(r);
      return {
        teks(msg) {
          if (msg.type === "bye") return lepas(r, k);
          if (r.tutup || nomor(r, k) < 0) return;
          if (msg.type === "siap" && !r.mulai) {
            k.siap = msg.ya !== false;
            periksaSiap(r);
          } else if (msg.type === "pindah" && !r.mulai && !k.siap) {
            const ke = msg.ke;
            const dari = nomor(r, k);
            if (dari === 0 || ![1, 2, 3].includes(ke) || r.kursi[ke]) return;
            r.kursi[dari] = null;
            r.kursi[ke] = k;
          } else if (msg.type === "selesai" && k === r.kursi[0] && r.mulai) {
            // laga usai: semua kembali ke lobi dan siap lagi dari awal
            r.mulai = false;
            for (const x of r.kursi) if (x) x.siap = false;
          } else return;
          kabari(r);
        },
        biner(buf) {
          const i = nomor(r, k);
          if (r.tutup || i < 0 || !buf.length) return;
          if (i === 0) {
            for (const x of r.kursi.slice(1)) if (hidup(x)) x.conn.sendBinary(buf);
          } else if (hidup(r.kursi[0])) {
            r.kursi[0].conn.sendBinary(Buffer.concat([Buffer.from([i]), buf]));
          }
        },
        putus() {
          k.conn = null;
          lepas(r, k);
        },
      };
    },
    tutupSemua() { for (const r of [...ruang.values()]) tutup(r, "room_closed"); },
  };
}
