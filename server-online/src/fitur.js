// Menu online lanjutan FUTSAL 27 dan kendali panel admin satu pintu:
// riwayat laga, profil pemain, statistik, kotak hadiah, misi harian
// online, turnamen terjadwal, musim ranked, unduh data akun, dan ganti
// username. Semua tindakan admin hanya lewat token server, tidak pernah
// lewat klien pemain. Email pemain tidak dikirim ke pemain lain dan
// tidak tampil utuh di panel admin.
import { randomBytes } from "node:crypto";
import { saringChat, bentukPadat } from "./filter.js";

const idBaru = () => randomBytes(8).toString("hex");
const teks = (v, maks) => typeof v === "string" ? v.trim().slice(0, maks) : "";
const angka = (v, lo, hi, bawaan = 0) =>
  Number.isFinite(Number(v)) ? Math.max(lo, Math.min(hi, Math.round(Number(v)))) : bawaan;
const tanggal = (v, bawaan) => {
  const n = Number(v);
  return Number.isFinite(n) && n > 0 ? n : bawaan;
};
export const hariIni = (kini = Date.now()) =>
  new Date(kini + 7 * 3600 * 1000).toISOString().slice(0, 10); // WIB

export function musimBawaan(kini = Date.now()) {
  const d = new Date(kini + 7 * 3600 * 1000);
  const mulai = Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), 1) - 7 * 3600 * 1000;
  const selesai = Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 1) - 7 * 3600 * 1000;
  return { id: "musim-" + hariIni(mulai).slice(0, 7),
    nama: "Musim " + hariIni(mulai).slice(0, 7), mulai, selesai,
    hadiah: [ { tingkat: "Nusantara", koin: 5000 }, { tingkat: "Kota", koin: 3000 },
      { tingkat: "Kecamatan", koin: 2000 }, { tingkat: "Kampung", koin: 1000 },
      { tingkat: "Gang", koin: 500 } ] };
}
export function misiBawaan() {
  return [
    { id: "main-1", judul: "Main online sekali", target: 1, jenis: "laga", koin: 100 },
    { id: "menang-1", judul: "Menang online sekali", target: 1, jenis: "menang", koin: 200 },
    { id: "gol-3", judul: "Cetak 3 gol online", target: 3, jenis: "gol", koin: 150 },
  ];
}
export function baganTurnamen(peserta) {
  const pasangan = [];
  for (let i = 0; i + 1 < peserta.length; i += 2)
    pasangan.push({ kiri: peserta[i], kanan: peserta[i + 1] });
  if (peserta.length % 2 === 1)
    pasangan.push({ kiri: peserta[peserta.length - 1], kanan: null, bye: true });
  return pasangan;
}

function buatLagaTurnamen(peserta, ronde) {
  return baganTurnamen(peserta).map((x, i) => ({ id: "r" + ronde + "-" + i, ronde,
    kiri: x.kiri, kanan: x.kanan, bye: !!x.bye, skorKiri: null, skorKanan: null,
    pemenang: x.bye ? x.kiri : null, laporan: {} }));
}
async function majukanTurnamen(store, t, kini) {
  if (!Array.isArray(t.laga) || !t.laga.length || t.juara) return t;
  for (let jaga = 0; jaga < 10; jaga++) {
    const ronde = Math.max(...t.laga.map((x) => x.ronde));
    const kiniLaga = t.laga.filter((x) => x.ronde === ronde);
    if (!kiniLaga.every((x) => x.pemenang)) break;
    const menang = kiniLaga.map((x) => x.pemenang);
    if (menang.length === 1) {
      t.juara = menang[0];
      const akun = await store.getAccountByUsername(t.juara);
      if (akun) {
        const id = "turnamen:" + t.id + ":" + akun.id;
        if (!await store.getFeature("reward", id))
          await store.putFeature({ kind: "reward", id, accountId: akun.id, updatedAt: kini,
            data: { id, judul: "Juara " + t.nama, isi: "Hadiah juara turnamen online.",
              koin: t.hadiahKoin || 0, waktu: kini, diambil: false } });
      }
      break;
    }
    t.laga.push(...buatLagaTurnamen(menang, ronde + 1));
  }
  return t;
}
async function siapkanTurnamen(store, row, kini) {
  const t = row.data;
  t.peserta = t.peserta || [];
  let berubah = false;
  if (kini >= t.mulai && t.peserta.length >= 4 && (!Array.isArray(t.laga) || !t.laga.length) && !t.juara) {
    t.laga = buatLagaTurnamen(t.peserta, 1);
    berubah = true;
  }
  const sebelum = JSON.stringify([t.laga, t.juara]);
  await majukanTurnamen(store, t, kini);
  if (berubah || sebelum !== JSON.stringify([t.laga, t.juara]))
    await store.putFeature({ ...row, data: t, updatedAt: kini });
  return t;
}
async function snapshotMusim(store, musim, tingkatRanked, kini) {
  if (kini < musim.selesai) return null;
  const lama = await store.getFeature("season_snapshot", musim.id);
  if (lama) return lama.data;
  const platform = {};
  for (const plat of ["mobile", "pc"]) {
    platform[plat] = (await store.listRanked(plat)).map((r) => ({
      accountId: r.accountId, poin: r.points, tingkat: tingkatRanked(r.points),
      menang: r.wins, kalah: r.losses, seri: r.draws }))
      .sort((x, y) => y.poin - x.poin);
  }
  const data = { musimId: musim.id, selesai: musim.selesai, dibuatPada: kini, platform };
  await store.putFeature({ kind: "season_snapshot", id: musim.id, accountId: null, data, updatedAt: kini });
  return data;
}
// Snapshot musim dan perubahan poin ranked tidak boleh berjalan bersamaan:
// snapshot yang dibuat di tengah penerapan hasil bisa menangkap poin
// separuh berubah, dan hasil pasca-musim bisa ikut snapshot yang telat.
// Satu antrean serial untuk keduanya; snapshot sendiri idempoten karena
// snapshotMusim mengembalikan yang sudah tersimpan apa adanya.
let antreMusim = Promise.resolve();
export function kunciMusim(kerja) {
  const jalan = antreMusim.then(() => kerja());
  antreMusim = jalan.catch(() => {});
  return jalan;
}
// Hanya dipanggil di dalam kunciMusim. Membuat snapshot musim kini bila
// sudah selesai; musim yang belum selesai tidak disentuh sama sekali.
export async function snapshotMusimBilaSelesai(store, tingkatRanked, kini = Date.now()) {
  return snapshotMusim(store, await musimKini(store, kini), tingkatRanked, kini);
}
export function pastikanSnapshotMusim(store, tingkatRanked, kini = Date.now()) {
  return kunciMusim(() => snapshotMusimBilaSelesai(store, tingkatRanked, kini));
}

// Batas bawaan pemangkasan; server meneruskan nilai konfigurasinya.
export const BATAS_RIWAYAT_BAWAAN = { maks: 1000, retensiMs: 180 * 86400e3 };
export const BATAS_HADIAH_BAWAAN = { maksDiambil: 200, retensiMs: 90 * 86400e3 };

// Pangkas riwayat satu akun: yang dipertahankan hanya sekian baris
// terbaru dan yang belum melewati retensi. Baris yang dibuang dilipat
// dulu ke agregat history_stat supaya statistik seumur akun (laga,
// gol, menang, kalah, seri) tidak ikut menyusut. Mengembalikan jumlah
// baris yang dipangkas.
export async function pangkasRiwayat(store, accountId, kini = Date.now(),
  batas = BATAS_RIWAYAT_BAWAAN) {
  const maks = Math.max(1, batas.maks || BATAS_RIWAYAT_BAWAAN.maks);
  const retensiMs = batas.retensiMs || BATAS_RIWAYAT_BAWAAN.retensiMs;
  const baris = await store.listFeatures("history", accountId);
  const korban = baris.filter((r, i) => i >= maks ||
    Number(r.data?.waktu || r.updatedAt || 0) < kini - retensiMs);
  if (!korban.length) return 0;
  const lama = await store.getFeature("history_stat", accountId);
  const dasar = { lagaOnline: 0, gol: 0, menang: 0, kalah: 0, seri: 0,
    ...(lama ? lama.data : {}) };
  for (const r of korban) {
    dasar.lagaOnline++;
    dasar.gol += Number(r.data?.skorSaya || 0);
    if (r.data?.hasil === "menang") dasar.menang++;
    else if (r.data?.hasil === "kalah") dasar.kalah++;
    else dasar.seri++;
  }
  // Agregat ditulis sebelum baris dibuang: bila proses mati di tengah,
  // statistik bisa menghitung korban dua kali pada pemangkasan berikut,
  // tetapi tidak pernah kehilangan hitungan laga yang sudah dimainkan.
  await store.putFeature({ kind: "history_stat", id: accountId,
    accountId, data: dasar, updatedAt: kini });
  for (const r of korban) await store.deleteFeature("history", r.id);
  return korban.length;
}

// Pangkas kotak hadiah satu akun: hanya hadiah yang SUDAH diambil,
// yang melewati retensi atau melebihi sekian terambil terbaru. Hadiah
// belum diambil adalah koin pemain dan tidak pernah dipangkas,
// berapa pun umurnya.
export async function pangkasHadiahDiambil(store, accountId, kini = Date.now(),
  batas = BATAS_HADIAH_BAWAAN) {
  const maks = Math.max(0, batas.maksDiambil ?? BATAS_HADIAH_BAWAAN.maksDiambil);
  const retensiMs = batas.retensiMs || BATAS_HADIAH_BAWAAN.retensiMs;
  const terambil = (await store.listFeatures("reward", accountId))
    .filter((r) => r.data?.diambil);
  const korban = terambil.filter((r, i) => i >= maks ||
    Number(r.data?.diambilPada || r.data?.waktu || r.updatedAt || 0) <
      kini - retensiMs);
  for (const r of korban) await store.deleteFeature("reward", r.id);
  return korban.length;
}

// Catat riwayat diserialkan: pemangkasan membaca lalu mengubah
// agregat, dua laga bersamaan untuk akun yang sama tidak boleh
// melipat baris korban yang sama dua kali.
let antreRiwayat = Promise.resolve();
export function catatRiwayat(store, isi) {
  const jalan = antreRiwayat.then(() => catatRiwayatDalam(store, isi));
  antreRiwayat = jalan.catch(() => {});
  return jalan;
}
async function catatRiwayatDalam(store,
  { code, mode, pemain, skor, pemenangId, poin, poinDibatasi, batasRiwayat }) {
  // pemain: [{id, username, platform}], skor sejajar urutan pemain.
  const kini = Date.now();
  for (let i = 0; i < pemain.length; i++) {
    const saya = pemain[i], lawan = pemain[1 - i];
    const hasil = pemenangId === null ? "seri" : pemenangId === saya.id ? "menang" : "kalah";
    // Id unik per laga: kode ruang enam digit pasti dipakai ulang
    // suatu saat, id dari kode saja menimpa riwayat lama akun yang
    // sama dan menghidupkan laga lama sebagai progres hari ini.
    await store.putFeature({ kind: "history",
      id: code + ":" + saya.id + ":" + kini + ":" + idBaru(),
      accountId: saya.id, updatedAt: kini,
      // lawanId hanya untuk hitungan server (batas lawan yang sama);
      // username bisa berganti, id tidak. Id ini dibuang dari semua
      // jawaban ke pemain dan panel admin lewat riwayatPublik.
      data: { code, mode, lawan: lawan.username, lawanId: lawan.id,
        platformLawan: lawan.platform,
        platform: saya.platform, skorSaya: skor ? skor[i] : null,
        skorLawan: skor ? skor[1 - i] : null, hasil,
        poin: poin ? poin[i] : 0,
        ...(poinDibatasi ? { poinDibatasi: true } : {}),
        waktu: kini } });
  }
  // Pemangkasan oportunistik per akun yang baru main: pertumbuhan
  // riwayat dibatasi tanpa sapuan global yang mahal. Gagal memangkas
  // tidak boleh menggagalkan pencatatan laga yang sudah selesai.
  for (const p of pemain) {
    try {
      await pangkasRiwayat(store, p.id, kini,
        batasRiwayat || BATAS_RIWAYAT_BAWAAN);
    } catch (e) {
      console.error("pangkas riwayat gagal:", e.message);
    }
  }
}

// Bentuk riwayat yang boleh keluar server: tanpa id akun lawan.
export function riwayatPublik(data) {
  const { lawanId, ...sisa } = data || {};
  return sisa;
}

// Koin hadiah dan gacha diubah di save awan oleh server, bukan dipercaya
// ke klien. Mengembalikan {koin, version} atau null bila save belum ada
// atau koin kurang untuk delta negatif.
export const KOIN_GM = 999999;
async function ubahKoinSave(store, accountId, delta, kini, maksKoin = 10_000_000, gm = false) {
  // Save awan bisa diunggah klien tepat di tengah spin atau klaim.
  // Bentrok versi CAS bukan koin kurang: baca baris segar dan coba lagi.
  for (let coba = 0; coba < 5; coba++) {
    let row = await store.getSave(accountId);
    if (gm && (!row || !row.save || typeof row.save !== "object")) {
      const baru = await store.putSave(accountId, 0,
        { versi: 2, koin: KOIN_GM, level: 1, xp: 0 }, kini);
      if (baru) return { koin: KOIN_GM, version: baru.version };
      continue;
    }
    if (!row || !row.save || typeof row.save !== "object") return null;
    if (gm) {
      const save = { ...row.save, koin: KOIN_GM };
      const baru = await store.putSave(accountId, row.version, save, kini);
      if (baru) return { koin: KOIN_GM, version: baru.version };
      continue;
    }
    const koin = Number(row.save.koin || 0);
    if (!Number.isFinite(koin) || koin + delta < 0) return null;
    if (koin + delta > maksKoin) return { penuh: true };
    const save = { ...row.save, koin: koin + delta };
    const baru = await store.putSave(accountId, row.version, save, kini);
    if (baru) return { koin: save.koin, version: baru.version };
  }
  return null;
}
export async function statistik(store, accountId) {
  let kiniStat;
  if (store.statistikHistory) kiniStat = await store.statistikHistory(accountId);
  else {
    const riwayat = await store.listFeatures("history", accountId);
    let gol = 0, menang = 0, kalah = 0, seri = 0;
    for (const r of riwayat) {
      gol += Number(r.data.skorSaya || 0);
      if (r.data.hasil === "menang") menang++;
      else if (r.data.hasil === "kalah") kalah++;
      else seri++;
    }
    kiniStat = { lagaOnline: riwayat.length, gol, menang, kalah, seri };
  }
  // Tambahkan agregat riwayat yang sudah dipangkas supaya statistik
  // seumur akun tidak menyusut karena pemangkasan.
  const dasar = await store.getFeature("history_stat", accountId);
  if (!dasar) return kiniStat;
  return { lagaOnline: kiniStat.lagaOnline + (dasar.data.lagaOnline || 0),
    gol: kiniStat.gol + (dasar.data.gol || 0),
    menang: kiniStat.menang + (dasar.data.menang || 0),
    kalah: kiniStat.kalah + (dasar.data.kalah || 0),
    seri: kiniStat.seri + (dasar.data.seri || 0) };
}

// Semua fitur cek-lalu-tulis (klaim, daftar turnamen/event, gacha) wajib
// serial dalam satu proses: store Postgres mengembalikan salinan segar,
// tanpa antrean ini klaim bersamaan bisa lolos berkali-kali. Yang masuk
// antrean hanya jalur fitur yang mengubah keadaan: request non-fitur
// (save, ruang, antrean laga, teman) dan GET yang hanya membaca tidak
// boleh ikut menunggu di belakang fitur lambat seperti kirim surat
// ekspor, dan badan permintaan dibaca sebelum masuk antrean supaya
// pengirim body lambat tidak menahan semua fitur lain.
let antreFitur = Promise.resolve();
const JALUR_FITUR = new Set([
  "/v1/history", "/v1/matches/result", "/v1/me/stats", "/v1/rewards",
  "/v1/rewards/claim", "/v1/missions", "/v1/missions/claim", "/v1/gacha",
  "/v1/gacha/spin", "/v1/events", "/v1/events/join", "/v1/events/claim",
  "/v1/tournaments", "/v1/tournaments/result", "/v1/tournaments/join",
  "/v1/season", "/v1/season/claim", "/v1/account/data-export",
  "/v1/account/username", "/v1/komunitas", "/v1/komunitas/buat",
  "/v1/komunitas/gabung", "/v1/komunitas/keluar", "/v1/komunitas/papan",
  "/v1/komunitas/lapor", "/v1/komunitas/atur",
]);
// GET yang hanya membaca. Daftar turnamen dan gambaran admin tidak
// termasuk: keduanya menyiapkan bagan turnamen yang bisa menulis.
const GET_BACA_SAJA = new Set([
  "/v1/history", "/v1/me/stats", "/v1/rewards", "/v1/missions",
  "/v1/gacha", "/v1/events", "/v1/season", "/v1/komunitas",
]);
export async function tanganiFitur(ctx, req, res, url) {
  const path = url.pathname;
  const jalurFitur = JALUR_FITUR.has(path) ||
    path.startsWith("/v1/profile/") || path.startsWith("/v1/admin/game/");
  if (!jalurFitur) return null;
  if (req.method === "POST")
    await ctx.readBody(req, path.startsWith("/v1/admin/game/") ? 16384 : 4096);
  const bacaSaja = (req.method === "GET" &&
      (GET_BACA_SAJA.has(path) || path.startsWith("/v1/profile/"))) ||
    // Ekspor data hanya membaca lalu mengirim surat; batas lajunya
    // dicatat sinkron sebelum await pertama, jadi tidak butuh antrean
    // dan surat lambatnya tidak menahan klaim pemain lain.
    path === "/v1/account/data-export";
  if (bacaSaja) return tanganiFiturDalam(ctx, req, res, url);
  const jalan = antreFitur.then(() => tanganiFiturDalam(ctx, req, res, url));
  antreFitur = jalan.catch(() => {});
  return jalan;
}
async function tanganiFiturDalam(ctx, req, res, url) {
  const { store, mailer, cfg, send, fail, readBody, account, auth, adminSah,
    profilRanked, tingkatRanked, validUsername, bersihUsername, pemainOnline, daftarOnline, platformAkun,
    laporanHasil, akunGm } = ctx;
  const gmSaya = akunGm ? akunGm(account) : false;
  const path = url.pathname, method = req.method, kini = Date.now();

  // ---------------------------------------------------------- admin
  if (path.startsWith("/v1/admin/game/")) {
    if (!adminSah(req)) return fail(res, 404, "tidak_ditemukan");
    // Diagnosis akun GM untuk panel: ada tidaknya akun, save server
    // versi/level/koin terakhir. Tanpa email, tanpa token sesi.
    // Membuka overview sekaligus memaksa save GM yang sudah ada
    // berkoin penuh dan versinya bergerak, supaya klien lama yang
    // membuka ulang game memuat gabungan progres + koin penuh.
    const diagnosisGm = async (paksa) => {
      const hasil = [];
      for (const nama of (cfg.gmUsernames || [])) {
        const akun = await store.getAccountByUsername(nama);
        if (!akun) { hasil.push({ username: nama, ada: false }); continue; }
        let row = await store.getSave(akun.id);
        let paksaBerhasil = !paksa;
        if (paksa) {
          // putSave mengembalikan null bila versi dasar basi. Coba
          // lagi dari baris segar; hasil akhir wajib terbukti koin
          // penuh, bukan sekadar endpoint menjawab ok (panel pernah
          // menampilkan berhasil padahal koin dan versi tidak bergerak).
          for (let coba = 0; coba < 3 && !paksaBerhasil; coba++) {
            const dasar = row && row.save && typeof row.save === "object"
              ? row.save : { versi: 2, level: 1, xp: 0 };
            const baru = await store.putSave(akun.id, row ? row.version : 0,
              { ...dasar, koin: KOIN_GM }, kini);
            if (baru) { row = baru; paksaBerhasil = row.save?.koin === KOIN_GM; }
            else row = await store.getSave(akun.id);
          }
        }
        hasil.push({ username: akun.username, ada: true, paksaBerhasil,
          emailVerified: !!akun.emailVerified, disabled: !!akun.disabled,
          saveVersion: row ? row.version : 0,
          level: row?.save?.level ?? null,
          koin: row?.save?.koin ?? null,
          tim: row?.save?.tim?.nama ?? null,
          updatedAt: row?.updatedAt ?? null });
      }
      return hasil;
    };
    if (method === "GET" && path === "/v1/admin/game/overview") {
      const papan = {};
      for (const plat of ["mobile", "pc"]) {
        const baris = [];
        for (const r of await store.listRankedAccounts(plat)) {
          if (r.emailVerified && !r.disabled)
            baris.push({ username: r.username, platform: plat, poin: r.points,
              tingkat: tingkatRanked(r.points), menang: r.wins, kalah: r.losses, seri: r.draws });
        }
        papan[plat] = baris.sort((x, y) => y.poin - x.poin).slice(0, 50);
      }
      const riwayat = (await store.listFeatures("history", null, 100))
        .map((r) => riwayatPublik(r.data));
      // Flag perubahan platform sesi terakhir per akun, untuk admin
      // menilai pola ganti platform. Ini penanda konsistensi, bukan
      // bukti kecurangan: pemain sah bisa punya PC dan HP.
      const platformBerubah = (await store.listFeatures(
        "platform_flag", null, 50)).map((r) => r.data);
      const komunitasAdmin = (await store.listFeatures("community", null, 50))
        .map((r) => bentukKomunitasAdmin(r.data));
      const laporanKomunitas = (await store.listFeatures("community_report", null, 100))
        .map((r) => r.data).sort((a, b) => (b.waktu || 0) - (a.waktu || 0));
      const online = typeof daftarOnline === "function" ? daftarOnline() : [];
      return send(res, 200, { ok: true, pemainOnline: online.length || pemainOnline(),
        daftarOnline: online,
        gmAkun: await diagnosisGm(true),
        akunTerdaftar: await store.countAccounts(), leaderboard: papan,
        riwayat, platformBerubah, komunitas: komunitasAdmin, laporanKomunitas,
        musim: await musimKini(store, kini),
        turnamen: await daftarTurnamen(store, kini), event: await daftarEvent(store, kini), gacha: await gachaKini(store),
        misi: await misiKini(store) });
    }
    const b = method === "POST" ? await readBody(req, 16384) : {};
    if (method === "POST" && path === "/v1/admin/game/gm-force") {
      // Paksa save akun GM berkoin penuh, progres server utuh.
      // Hanya username yang memang terdaftar GM di server.
      const nama = bersihUsername(teks(b.username, 30)).toLowerCase();
      if (!(cfg.gmUsernames || []).includes(nama))
        return fail(res, 404, "pemain_tidak_ditemukan");
      const gmAkun = await diagnosisGm(true);
      const target = gmAkun.find((g) => g.username?.toLowerCase() === nama);
      if (!target?.ada || !target.paksaBerhasil || target.koin !== KOIN_GM)
        return fail(res, 409, "save_bentrok", { gmAkun });
      return send(res, 200, { ok: true, gmAkun });
    }
    if (method === "POST" && path === "/v1/admin/game/season") {
      const musim = { id: teks(b.id, 40) || musimBawaan(kini).id,
        nama: teks(b.nama, 60) || "Musim ranked",
        mulai: tanggal(b.mulai, kini), selesai: tanggal(b.selesai, kini + 30 * 86400e3),
        hadiah: Array.isArray(b.hadiah) ? b.hadiah.slice(0, 10).filter((h) => h && typeof h === "object").map((h) => ({
          tingkat: teks(h.tingkat, 30), koin: angka(h.koin, 0, 100000) }))
          : b.hadiah && typeof b.hadiah === "object"
            ? Object.entries(b.hadiah).slice(0, 10).map(([tingkat, koin]) => ({
              tingkat: teks(tingkat, 30), koin: angka(koin, 0, 100000) }))
            : musimBawaan(kini).hadiah };
      if (musim.selesai <= musim.mulai) return fail(res, 422, "tanggal_tidak_sah");
      await kunciMusim(async () => {
        // Musim lama yang sudah selesai di-snapshot dulu sebelum diganti,
        // supaya definisinya tidak hilang sebelum snapshot sempat dibuat.
        // Edit musim yang sama (id sama) tidak memicu snapshot, jadwalnya
        // masih bisa digeser admin.
        const lama = await musimKini(store, kini);
        if (lama.id !== musim.id)
          await snapshotMusim(store, lama, tingkatRanked, kini);
        // Id musim dipakai ulang untuk musim yang masih berjalan: snapshot
        // lama dengan tanggal selesai berbeda tidak boleh terbawa ke
        // musim baru ini.
        if (musim.selesai > kini) {
          const snapLama = await store.getFeature("season_snapshot", musim.id);
          if (snapLama && snapLama.data.selesai !== musim.selesai)
            await store.deleteFeature("season_snapshot", musim.id);
        }
        await store.putFeature({ kind: "season", id: "kini", accountId: null,
          data: musim, updatedAt: kini });
      });
      return send(res, 200, { ok: true, musim });
    }
    if (method === "POST" && path === "/v1/admin/game/tournament") {
      const t = { id: teks(b.id, 40) || "turnamen-" + idBaru(),
        nama: teks(b.nama, 60) || "Turnamen online",
        mulai: tanggal(b.mulai, kini + 86400e3),
        platform: b.platform === "pc" ? "pc" : b.platform === "mobile" ? "mobile" : "semua",
        hadiahKoin: angka(b.hadiahKoin, 0, 100000, 1000), peserta: [] };
      const lama = await store.getFeature("tournament", t.id);
      if (lama) { t.peserta = lama.data.peserta || []; t.laga = lama.data.laga || []; t.juara = lama.data.juara || null; }
      await store.putFeature({ kind: "tournament", id: t.id, accountId: null,
        data: t, updatedAt: kini });
      return send(res, 200, { ok: true, turnamen: bentukTurnamen(t, kini) });
    }
    if (method === "POST" && path === "/v1/admin/game/tournament/delete") {
      await store.deleteFeature("tournament", teks(b.id, 60));
      return send(res, 200, { ok: true });
    }
    if (method === "POST" && path === "/v1/admin/game/event") {
      const e = { id: teks(b.id, 40) || "event-" + idBaru(),
        judul: teks(b.judul, 60) || "Event FUTSAL 27",
        warna: teks(b.warna, 20) || "emas", gambar: teks(b.gambar, 300),
        mulai: tanggal(b.mulai, kini), selesai: tanggal(b.selesai, kini + 7 * 86400e3),
        syarat: teks(b.syarat, 300), hadiahKoin: angka(b.hadiahKoin, 0, 100000, 500),
        hadiahPerlengkapan: teks(b.hadiahPerlengkapan, 60),
        target: angka(b.target, 1, 100, 3),
        jenis: ["laga", "menang", "gol"].includes(b.jenis) ? b.jenis : "laga",
        peserta: [] };
      if (e.selesai <= e.mulai) return fail(res, 422, "tanggal_tidak_sah");
      const lama = await store.getFeature("event", e.id);
      if (lama) e.peserta = lama.data.peserta || [];
      await store.putFeature({ kind: "event", id: e.id, accountId: null, data: e, updatedAt: kini });
      return send(res, 200, { ok: true, event: bentukEvent(e, kini) });
    }
    if (method === "POST" && path === "/v1/admin/game/event/delete") {
      await store.deleteFeature("event", teks(b.id, 60));
      return send(res, 200, { ok: true });
    }
    if (method === "POST" && path === "/v1/admin/game/gacha") {
      // Panel hanya mengubah harga, pity, peluang, jadwal. Isi pool
      // 40 card tidak dikirim ulang melewati batas body admin.
      const kiniGacha = await gachaKini(store);
      const g = gachaSaring({ ...kiniGacha, ...b,
        isi: Array.isArray(b.isi) ? b.isi : kiniGacha.isi });
      await store.putFeature({ kind: "gacha", id: "kini", accountId: null, data: g, updatedAt: kini });
      return send(res, 200, { ok: true, gacha: g });
    }
    if (method === "POST" && path === "/v1/admin/game/community/delete") {
      await store.deleteFeature("community", teks(b.id, 60));
      return send(res, 200, { ok: true });
    }
    if (method === "POST" && path === "/v1/admin/game/reward") {
      const username = bersihUsername(teks(b.username, 30));
      const target = username ? await store.getAccountByUsername(username) : null;
      if (!target || !target.emailVerified) return fail(res, 404, "pemain_tidak_ditemukan");
      const hadiah = { id: idBaru(), judul: teks(b.judul, 60) || "Hadiah dari HAQ Studio",
        isi: teks(b.isi, 300), koin: angka(b.koin, 0, 100000),
        waktu: kini, diambil: false };
      await store.putFeature({ kind: "reward", id: hadiah.id,
        accountId: target.id, data: hadiah, updatedAt: kini });
      return send(res, 200, { ok: true, hadiah });
    }
    if (method === "POST" && path === "/v1/admin/game/missions") {
      if (!Array.isArray(b.misi) || b.misi.length > 10)
        return fail(res, 422, "misi_tidak_sah");
      const misi = b.misi.filter((m) => m && typeof m === "object").map((m, i) => ({ id: teks(m.id, 30) || "misi-" + i,
        judul: teks(m.judul, 60), target: angka(m.target, 1, 100, 1),
        jenis: ["laga", "menang", "gol"].includes(m.jenis) ? m.jenis : "laga",
        koin: angka(m.koin, 0, 10000, 100) })).filter((m) => m.judul);
      await store.putFeature({ kind: "missions", id: "kini", accountId: null,
        data: { misi }, updatedAt: kini });
      return send(res, 200, { ok: true, misi });
    }
    return fail(res, 404, "tidak_ditemukan");
  }

  // ---------------------------------------------------------- pemain
  if (method === "GET" && path === "/v1/history") {
    const riwayat = (await store.listFeatures("history", account.id, 50))
      .map((r) => riwayatPublik(r.data));
    return send(res, 200, { ok: true, riwayat });
  }
  if (method === "POST" && path === "/v1/matches/result") {
    // Hasil seru-seruan dan ruang kode: dua pemain melaporkan skor yang
    // sama, baru riwayat dicatat. Ranked memakai /v1/ranked/result.
    const b = await readBody(req, 4096);
    const hasil = await laporanHasil(account, b);
    if (!hasil.ok) return fail(res, hasil.status || 400, hasil.error);
    return send(res, 200, { ok: true, status: hasil.status });
  }
  if (method === "GET" && path.startsWith("/v1/profile/")) {
    let mentah = "";
    try { mentah = decodeURIComponent(path.slice(12)); } catch { /* persen rusak */ }
    const username = bersihUsername(mentah);
    const target = username ? await store.getAccountByUsername(username) : null;
    // Profil sendiri selalu bisa dimuat pemilik sesi, walau email
    // belum terverifikasi; pemain lain tetap hanya yang terverifikasi.
    if (!target || target.disabled ||
        (!target.emailVerified && !(account && account.id === target.id)))
      return fail(res, 404, "pemain_tidak_ditemukan");
    return send(res, 200, { ok: true, username: target.username,
      ...(account && account.id === target.id && akunGm && akunGm(target)
        ? { gm: true, koin: KOIN_GM } : {}),
      online: !!platformAkun(target.id), platform: platformAkun(target.id),
      ranked: { mobile: await profilRanked(target.id, "mobile"),
        pc: await profilRanked(target.id, "pc") },
      statistik: await statistik(store, target.id),
      sejak: target.createdAt });
  }
  if (method === "GET" && path === "/v1/me/stats")
    return send(res, 200, { ok: true, username: account.username,
      ...(gmSaya ? { gm: true, koin: KOIN_GM } : {}),
      platform: auth.platform, statistik: await statistik(store, account.id),
      ranked: await profilRanked(account.id, auth.platform),
      musim: await musimKini(store, kini) });
  if (method === "GET" && path === "/v1/rewards") {
    const hadiah = (await store.listFeatures("reward", account.id, 200))
      .map((r) => r.data);
    return send(res, 200, { ok: true, hadiah,
      belumDiambil: hadiah.filter((h) => !h.diambil).length });
  }
  if (method === "POST" && path === "/v1/rewards/claim") {
    const b = await readBody(req, 4096);
    const row = await store.getFeature("reward", teks(b.id, 60));
    if (!row || row.accountId !== account.id) return fail(res, 404, "hadiah_tidak_ditemukan");
    if (row.data.diambil) return fail(res, 409, "hadiah_sudah_diambil");
    const saldo = await ubahKoinSave(store, account.id, row.data.koin || 0, kini, 10_000_000, gmSaya);
    if (!saldo) return fail(res, 409, "save_belum_ada");
    if (saldo.penuh) return fail(res, 409, "saldo_penuh");
    row.data = { ...row.data, diambil: true, diambilPada: kini };
    try {
      await store.putFeature({ ...row, updatedAt: kini });
    } catch (e) {
      // Koin sudah masuk tetapi penanda diambil gagal disimpan:
      // kembalikan koinnya, kalau tidak klaim ulang menggandakan
      // hadiah yang sama.
      await ubahKoinSave(store, account.id, -(row.data.koin || 0), kini, 10_000_000, gmSaya)
        .catch(() => null);
      throw e;
    }
    // Kotak hadiah dipangkas oportunistik sesudah klaim: hanya yang
    // sudah diambil dan lama atau berlebih. Gagal memangkas tidak
    // boleh menggagalkan klaim yang koinnya sudah masuk.
    try {
      await pangkasHadiahDiambil(store, account.id, kini, {
        maksDiambil: cfg?.rewardClaimedMaxPerAccount,
        retensiMs: cfg?.rewardClaimedRetentionMs });
    } catch (e) {
      console.error("pangkas kotak hadiah gagal:", e.message);
    }
    return send(res, 200, { ok: true, koin: row.data.koin || 0,
      saldoKoin: saldo.koin, saveVersion: saldo.version, hadiah: row.data });
  }
  if (method === "GET" && path === "/v1/missions") {
    const misi = await misiKini(store);
    const hari = hariIni(kini);
    const awalHari = Date.parse(hari + "T00:00:00+07:00");
    const riwayatHari = (await store.listFeaturesSince("history", account.id, awalHari))
      .filter((r) => hariIni(r.data.waktu) === hari);
    const progres = { laga: riwayatHari.length,
      menang: riwayatHari.filter((r) => r.data.hasil === "menang").length,
      gol: riwayatHari.reduce((n, r) => n + Number(r.data.skorSaya || 0), 0) };
    const klaim = new Set((await store.listFeaturesSince("mission_claim", account.id, awalHari))
      .filter((r) => r.data.hari === hari).map((r) => r.data.misiId));
    return send(res, 200, { ok: true, hari, misi: misi.map((m) => ({
      ...m, progres: Math.min(progres[m.jenis] || 0, m.target),
      selesai: (progres[m.jenis] || 0) >= m.target, diambil: klaim.has(m.id) })) });
  }
  if (method === "POST" && path === "/v1/missions/claim") {
    const b = await readBody(req, 4096);
    const misi = (await misiKini(store)).find((m) => m.id === b.id);
    if (!misi) return fail(res, 404, "misi_tidak_ditemukan");
    const hari = hariIni(kini);
    const kunci = account.id + ":" + hari + ":" + misi.id;
    if (await store.getFeature("mission_claim", kunci))
      return fail(res, 409, "hadiah_sudah_diambil");
    const riwayatHari = (await store.listFeaturesSince("history", account.id,
        Date.parse(hari + "T00:00:00+07:00")))
      .filter((r) => hariIni(r.data.waktu) === hari);
    const nilai = misi.jenis === "menang"
      ? riwayatHari.filter((r) => r.data.hasil === "menang").length
      : misi.jenis === "gol"
        ? riwayatHari.reduce((n, r) => n + Number(r.data.skorSaya || 0), 0)
        : riwayatHari.length;
    if (nilai < misi.target) return fail(res, 409, "misi_belum_selesai");
    await store.putFeature({ kind: "mission_claim", id: kunci,
      accountId: account.id, data: { hari, misiId: misi.id }, updatedAt: kini });
    const hadiah = { id: idBaru(), judul: "Misi harian: " + misi.judul,
      isi: "Hadiah misi online hari ini.", koin: misi.koin, waktu: kini, diambil: false };
    try {
      await store.putFeature({ kind: "reward", id: hadiah.id,
        accountId: account.id, data: hadiah, updatedAt: kini });
    } catch (e) {
      // Penanda klaim tanpa hadiah menelan hak pemain selamanya.
      await store.deleteFeature("mission_claim", kunci).catch(() => {});
      throw e;
    }
    return send(res, 200, { ok: true, hadiah });
  }
  if (method === "GET" && path === "/v1/gacha") {
    const g = await gachaKini(store);
    const st = await gachaState(store, account.id);
    const rowSave = await store.getSave(account.id);
    return send(res, 200, { ok: true, gacha: g, pity: st.pity, koleksi: st.koleksi,
      aktif: kini >= g.mulai && kini < g.selesai,
      saldoKoin: gmSaya ? KOIN_GM : Number(rowSave?.save?.koin || 0),
      ...(gmSaya ? { gm: true } : {}) });
  }
  if (method === "POST" && path === "/v1/gacha/spin") {
    const bSpin = await readBody(req, 4096);
    const idPermintaan = teks(bSpin.idPermintaan, 80);
    const kunciSpin = idPermintaan ? account.id + ":" + idPermintaan : "";
    if (kunciSpin) {
      const lama = await store.getFeature("gacha_spin", kunciSpin);
      if (lama) return send(res, 200, lama.data);
    }
    const g = await gachaKini(store);
    if (kini < g.mulai || kini >= g.selesai)
      return fail(res, 409, "gacha_tutup", { mulai: g.mulai, selesai: g.selesai });
    // Harga wajib terbayar penuh sebelum putar: kembalian duplikat
    // bukan diskon, koin di bawah harga tidak bisa ikut putar.
    // GM unlimited tidak pernah gagal koin.
    const rowSave = await store.getSave(account.id);
    if (!gmSaya && !rowSave)
      return fail(res, 409, "save_belum_ada", { harga: g.harga });
    if (!gmSaya && Number(rowSave.save?.koin || 0) < g.harga)
      return fail(res, 409, "koin_kurang",
        { harga: g.harga, saldoKoin: Number(rowSave.save?.koin || 0) });
    const st = await gachaState(store, account.id);
    const stBaru = JSON.parse(JSON.stringify(st));
    const hasil = putarGacha(g, stBaru, Math.random);
    const saldo = await ubahKoinSave(store, account.id,
      -g.harga + (hasil.kembaliKoin || 0), kini, 10_000_000, gmSaya);
    if (!saldo || saldo.penuh) return fail(res, 409, "koin_kurang",
      { harga: g.harga, saldoKoin: Number(rowSave?.save?.koin || 0) });
    try {
      await store.putFeature({ kind: "gacha_state", id: account.id, accountId: account.id, data: stBaru, updatedAt: kini });
    } catch (e) {
      // Harga sudah terpotong tetapi hasil spin gagal disimpan:
      // kembalikan harga bersihnya, pemain tidak membayar barang
      // yang tidak pernah diterimanya.
      await ubahKoinSave(store, account.id,
        g.harga - (hasil.kembaliKoin || 0), kini, 10_000_000, gmSaya).catch(() => null);
      throw e;
    }
    const jawabanSpin = { ok: true, ...hasil, harga: g.harga, pity: stBaru.pity,
      koleksi: stBaru.koleksi, saldoKoin: saldo.koin, saveVersion: saldo.version };
    if (kunciSpin) await store.putFeature({ kind: "gacha_spin", id: kunciSpin,
      accountId: account.id, data: jawabanSpin, updatedAt: kini });
    return send(res, 200, jawabanSpin);
  }

  if (method === "GET" && path === "/v1/komunitas") {
    const semua = await daftarKomunitas(store, account, platformAkun);
    return send(res, 200, { ok: true, klubUniversitas: KLUB_UNIVERSITAS,
      komunitas: semua, saya: semua.find((k) => k.anggotaSaya) || null,
      batasAnggota: BATAS_ANGGOTA_KOMUNITAS });
  }
  if (method === "POST" && path.startsWith("/v1/komunitas")) {
    const b = await readBody(req, 4096);
    const penjagaTulis = () => {
      if ((account.chatRulesVersion || 0) < (cfg.chatRulesVersion || 1))
        return fail(res, 403, "aturan_chat_belum_disetujui");
      if (account.chatRestrictedUntil && account.chatRestrictedUntil > kini)
        return fail(res, 403, "chat_dibatasi");
      if (account.mutedUntil && account.mutedUntil > kini)
        return fail(res, 403, "chat_dibisukan");
      return null;
    };
    if (path === "/v1/komunitas/buat") {
      const ditahan = penjagaTulis(); if (ditahan) return ditahan;
      if (await komunitasSaya(store, account.id))
        return fail(res, 409, "sudah_komunitas");
      const nama = teks(b.nama, 32), deskripsi = teks(b.deskripsi, 160);
      if (nama.length < 3 || !saringChat(nama).ok ||
          (deskripsi && !saringChat(deskripsi).ok) ||
          /haqstudio|admin|moderator/.test(bentukPadat(nama + " " + deskripsi)))
        return fail(res, 422, "nama_komunitas_tidak_sah");
      const semua = await store.listFeatures("community");
      if (semua.some((r) => bentukPadat(r.data.nama || "") === bentukPadat(nama)))
        return fail(res, 409, "nama_komunitas_dipakai");
      const klub = KLUB_UNIVERSITAS.find((k) => k.id === b.klubId) || KLUB_UNIVERSITAS[0];
      const data = { id: "kom-" + idBaru(), nama, deskripsi,
        terbuka: b.terbuka !== false, klubId: klub.id,
        perisai: ["bintang", "bola", "api", "ombak", "lentera"].includes(b.perisai) ? b.perisai : "bintang",
        dibuatPada: kini, papan: [],
        anggota: [{ id: account.id, username: account.username, peran: "ketua", masuk: kini }] };
      await store.putFeature({ kind: "community", id: data.id,
        accountId: null, data, updatedAt: kini });
      return send(res, 200, { ok: true, komunitas: bentukKomunitas(data, account, platformAkun) });
    }
    const row = await store.getFeature("community", teks(b.id, 60));
    if (!row) return fail(res, 404, "komunitas_tidak_ditemukan");
    const k = row.data;
    k.anggota = Array.isArray(k.anggota) ? k.anggota : [];
    k.papan = Array.isArray(k.papan) ? k.papan : [];
    const anggotaSaya = k.anggota.find((a) => a.id === account.id);
    if (path === "/v1/komunitas/gabung") {
      if (anggotaSaya) return send(res, 200, { ok: true, komunitas: bentukKomunitas(k, account, platformAkun) });
      if (await komunitasSaya(store, account.id)) return fail(res, 409, "sudah_komunitas");
      if (!k.terbuka) return fail(res, 403, "komunitas_tertutup");
      if (k.anggota.length >= BATAS_ANGGOTA_KOMUNITAS) return fail(res, 409, "komunitas_penuh");
      if (store.isBlockedEither) {
        for (const a of k.anggota)
          if (await store.isBlockedEither(account.id, a.id))
            return fail(res, 403, "komunitas_diblokir");
      }
      k.anggota.push({ id: account.id, username: account.username, peran: "anggota", masuk: kini });
    } else if (path === "/v1/komunitas/keluar") {
      if (!anggotaSaya) return fail(res, 403, "bukan_anggota_komunitas");
      k.anggota = k.anggota.filter((a) => a.id !== account.id);
      if (!k.anggota.length) {
        await store.deleteFeature("community", k.id);
        return send(res, 200, { ok: true, komunitas: null });
      }
      if (anggotaSaya.peran === "ketua") {
        const penerus = k.anggota.find((a) => a.peran === "wakil") || k.anggota[0];
        penerus.peran = "ketua";
      }
    } else if (path === "/v1/komunitas/papan") {
      const ditahan = penjagaTulis(); if (ditahan) return ditahan;
      if (!anggotaSaya || !["ketua", "wakil"].includes(anggotaSaya.peran))
        return fail(res, 403, "bukan_pengurus_komunitas");
      const isi = teks(b.isi, 240);
      if (!isi || !saringChat(isi).ok) return fail(res, 422, "pengumuman_ditahan");
      if (k.papan[0]?.username === account.username &&
          kini - Number(k.papan[0].waktu || 0) < 60_000)
        return fail(res, 429, "pengumuman_terlalu_cepat");
      k.papan = [{ username: account.username, isi, waktu: kini }, ...k.papan].slice(0, 20);
    } else if (path === "/v1/komunitas/atur") {
      if (!anggotaSaya || anggotaSaya.peran !== "ketua")
        return fail(res, 403, "bukan_pengurus_komunitas");
      if (typeof b.terbuka === "boolean") k.terbuka = b.terbuka;
      if (b.wakil) {
        const target = k.anggota.find((a) => a.username === teks(b.wakil, 30));
        if (!target || target.id === account.id)
          return fail(res, 404, "anggota_tidak_ditemukan");
        for (const a of k.anggota) if (a.peran === "wakil") a.peran = "anggota";
        target.peran = "wakil";
      }
      if (b.keluarkan) {
        const target = k.anggota.find((a) => a.username === teks(b.keluarkan, 30));
        if (!target || target.id === account.id)
          return fail(res, 404, "anggota_tidak_ditemukan");
        k.anggota = k.anggota.filter((a) => a.id !== target.id);
      }
    } else if (path === "/v1/komunitas/lapor") {
      const alasan = teks(b.alasan, 160);
      // Satu laporan aktif per pelapor dan komunitas: ketuk berulang
      // memperbarui laporan yang sama, bukan memenuhi penyimpanan.
      await store.putFeature({ kind: "community_report",
        id: account.id + ":" + k.id,
        accountId: account.id, updatedAt: kini,
        data: { komunitasId: k.id, nama: k.nama, pelapor: account.username,
          alasan: saringChat(alasan).ok ? alasan : "Laporan komunitas", waktu: kini } });
      return send(res, 200, { ok: true });
    } else return fail(res, 404, "tidak_ditemukan");
    await store.putFeature({ ...row, accountId: null, data: k, updatedAt: kini });
    return send(res, 200, { ok: true, komunitas: bentukKomunitas(k, account, platformAkun) });
  }
  if (method === "GET" && path === "/v1/events")
    return send(res, 200, { ok: true, event: await daftarEvent(store, kini, account) });
  if (method === "POST" && path === "/v1/events/join") {
    const b = await readBody(req, 4096);
    const row = await store.getFeature("event", teks(b.id, 60));
    if (!row) return fail(res, 404, "event_tidak_ditemukan");
    if (kini >= row.data.selesai) return fail(res, 409, "event_selesai");
    row.data.peserta = row.data.peserta || [];
    if (!row.data.peserta.includes(account.username)) {
      if (row.data.peserta.length >= 5000) return fail(res, 409, "event_penuh");
      row.data.peserta.push(account.username);
      await store.putFeature({ ...row, updatedAt: kini });
    }
    return send(res, 200, { ok: true, event: bentukEvent(row.data, kini, account.username, await progresEvent(store, account.id, row.data)) });
  }
  if (method === "POST" && path === "/v1/events/claim") {
    const b = await readBody(req, 4096);
    const row = await store.getFeature("event", teks(b.id, 60));
    if (!row) return fail(res, 404, "event_tidak_ditemukan");
    const e = row.data;
    if (!(e.peserta || []).includes(account.username)) return fail(res, 403, "belum_ikut_event");
    const kunci = account.id + ":" + e.id;
    if (await store.getFeature("event_claim", kunci)) return fail(res, 409, "hadiah_sudah_diambil");
    if (await progresEvent(store, account.id, e) < e.target) return fail(res, 409, "misi_belum_selesai");
    await store.putFeature({ kind: "event_claim", id: kunci, accountId: account.id, data: { eventId: e.id }, updatedAt: kini });
    const hadiah = { id: idBaru(), judul: "Event: " + e.judul,
      isi: e.hadiahPerlengkapan ? "Perlengkapan: " + e.hadiahPerlengkapan : "Hadiah event masuk kotak hadiah.",
      koin: e.hadiahKoin, waktu: kini, diambil: false };
    try {
      await store.putFeature({ kind: "reward", id: hadiah.id, accountId: account.id, data: hadiah, updatedAt: kini });
    } catch (err) {
      await store.deleteFeature("event_claim", kunci).catch(() => {});
      throw err;
    }
    return send(res, 200, { ok: true, hadiah });
  }
  if (method === "GET" && path === "/v1/tournaments")
    return send(res, 200, { ok: true, turnamen: await daftarTurnamen(store, kini, account.username) });
  if (method === "POST" && path === "/v1/tournaments/result") {
    const b = await readBody(req, 4096);
    const row = await store.getFeature("tournament", teks(b.id, 60));
    if (!row) return fail(res, 404, "turnamen_tidak_ditemukan");
    const t = await siapkanTurnamen(store, row, kini);
    if (t.juara) return fail(res, 409, "turnamen_selesai");
    const laga = (t.laga || []).find((x) => !x.pemenang &&
      (x.kiri === account.username || x.kanan === account.username));
    if (!laga) return fail(res, 409, "laga_turnamen_tidak_ada");
    const skorSaya = b.skorSaya, skorLawan = b.skorLawan;
    if (![skorSaya, skorLawan].every((n) => Number.isInteger(n) && n >= 0 && n <= 30) ||
        skorSaya === skorLawan)
      return fail(res, 422, "skor_turnamen_tidak_sah");
    const lawan = laga.kiri === account.username ? laga.kanan : laga.kiri;
    // Bukti main wajib: riwayat laga online melawan lawan bagan ini,
    // sesudah turnamen mulai, dengan skor persis yang dilaporkan.
    // Riwayat hanya tercatat bila laga benar dimainkan di ruang server
    // dan dua pemain melaporkan skor yang sama, jadi sepakat mengarang
    // skor di formulir turnamen saja tidak cukup. Satu bukti hanya
    // berlaku untuk satu laga turnamen.
    const calon = (await store.listFeaturesSince("history", account.id, t.mulai))
      .filter((r) => r.data && r.data.lawan === lawan &&
        r.data.skorSaya === skorSaya && r.data.skorLawan === skorLawan &&
        r.data.waktu >= t.mulai && typeof r.data.code === "string" &&
        (t.platform === "semua" || r.data.platform === t.platform))
      .map((r) => r.data.code + ":" + r.data.waktu)
      .filter((id) => !laga.bukti || laga.bukti === id);
    let bukti = null;
    for (const id of calon) {
      if (laga.bukti === id ||
          !(await store.getFeature("tournament_proof", id))) { bukti = id; break; }
    }
    if (!bukti) return fail(res, 409, "bukti_main_turnamen_tidak_ada");
    if (laga.bukti !== bukti) {
      laga.bukti = bukti;
      // Bukti dikunci sejak laporan pertama, bukan sesudah laga
      // selesai: bukti yang sama tidak bisa diklaim turnamen lain
      // selagi menunggu laporan lawan di sini.
      await store.putFeature({ kind: "tournament_proof", id: bukti,
        accountId: null, updatedAt: kini,
        data: { turnamen: t.id, laga: laga.id, waktu: kini } });
    }
    const skor = laga.kiri === account.username ? [skorSaya, skorLawan] : [skorLawan, skorSaya];
    laga.laporan = laga.laporan || {};
    laga.laporan[account.username] = skor;
    let status = "menunggu_lawan";
    if (laga.laporan[lawan]) {
      if (JSON.stringify(laga.laporan[lawan]) !== JSON.stringify(skor)) {
        delete laga.laporan[account.username];
        await store.putFeature({ ...row, data: t, updatedAt: kini });
        return fail(res, 409, "skor_turnamen_beda");
      }
      laga.skorKiri = skor[0]; laga.skorKanan = skor[1];
      laga.pemenang = skor[0] > skor[1] ? laga.kiri : laga.kanan;
      status = "dicatat";
      await store.putFeature({ kind: "tournament_proof", id: bukti,
        accountId: null, updatedAt: kini,
        data: { turnamen: t.id, laga: laga.id, waktu: kini } });
      await majukanTurnamen(store, t, kini);
    }
    await store.putFeature({ ...row, data: t, updatedAt: kini });
    return send(res, 200, { ok: true, status, turnamen: bentukTurnamen(t, kini, account.username) });
  }
  if (method === "POST" && path === "/v1/tournaments/join") {
    const b = await readBody(req, 4096);
    const row = await store.getFeature("tournament", teks(b.id, 60));
    if (!row) return fail(res, 404, "turnamen_tidak_ditemukan");
    const t = row.data;
    if (t.platform !== "semua" && t.platform !== auth.platform)
      return fail(res, 403, "platform_tidak_sesuai");
    if (kini >= t.mulai) return fail(res, 409, "pendaftaran_tutup");
    t.peserta = t.peserta || [];
    if (!t.peserta.includes(account.username)) {
      if (t.peserta.length >= 64) return fail(res, 409, "turnamen_penuh");
      t.peserta.push(account.username);
      await store.putFeature({ ...row, data: t, updatedAt: kini });
    }
    return send(res, 200, { ok: true, turnamen: bentukTurnamen(t, kini, account.username) });
  }
  if (method === "GET" && path === "/v1/season") {
    const musim = await musimKini(store, kini);
    const profil = await profilMusim(store, musim, account.id, auth.platform, profilRanked, tingkatRanked, kini);
    const hadiah = (musim.hadiah || []).find((h) => h.tingkat === profil.tingkat);
    return send(res, 200, { ok: true, musim, profil,
      hadiahSaya: hadiah ? hadiah.koin : 0,
      bisaKlaim: kini >= musim.selesai });
  }
  if (method === "POST" && path === "/v1/season/claim") {
    const musim = await musimKini(store, kini);
    if (kini < musim.selesai) return fail(res, 409, "musim_belum_selesai");
    const kunci = account.id + ":" + musim.id + ":" + auth.platform;
    if (await store.getFeature("season_claim", kunci))
      return fail(res, 409, "hadiah_sudah_diambil");
    const profil = await profilMusim(store, musim, account.id, auth.platform, profilRanked, tingkatRanked, kini);
    if (!profil.ikut) return fail(res, 409, "belum_main_ranked");
    const hadiah = (musim.hadiah || []).find((h) => h.tingkat === profil.tingkat);
    await store.putFeature({ kind: "season_claim", id: kunci,
      accountId: account.id, data: { musim: musim.id, poin: profil.poin, tingkat: profil.tingkat }, updatedAt: kini });
    const kotak = { id: idBaru(), judul: "Hadiah " + musim.nama,
      isi: "Tingkat " + profil.tingkat + " di " + musim.nama + ".",
      koin: hadiah ? hadiah.koin : 0, waktu: kini, diambil: false };
    try {
      await store.putFeature({ kind: "reward", id: kotak.id,
        accountId: account.id, data: kotak, updatedAt: kini });
    } catch (e) {
      await store.deleteFeature("season_claim", kunci).catch(() => {});
      throw e;
    }
    return send(res, 200, { ok: true, hadiah: kotak });
  }
  if (method === "POST" && path === "/v1/account/data-export") {
    const kunci = "export:" + account.id;
    if (ctx.failureBlocked(kunci, 3)) return fail(res, 429, "terlalu_banyak_percobaan");
    ctx.bumpFailure(kunci, 3, 86400e3);
    const save = await store.getSave(account.id);
    const data = { username: account.username, email: account.email,
      terdaftarPada: new Date(account.createdAt).toISOString(),
      statistik: await statistik(store, account.id),
      ranked: { mobile: await profilRanked(account.id, "mobile"),
        pc: await profilRanked(account.id, "pc") },
      komunitas: (await daftarKomunitas(store, account, platformAkun))
        .filter((k) => k.anggotaSaya),
      riwayat: (await store.listFeatures("history", account.id))
        .map((r) => riwayatPublik(r.data)),
      hadiah: (await store.listFeatures("reward", account.id)).map((r) => r.data),
      saveVersi: save ? save.version : 0, save: save ? save.save : null };
    const terkirim = await mailer.send({ to: account.email,
      subject: "Salinan data akun FUTSAL 27 kamu",
      text: "Halo " + account.username + ",\n\nIni salinan data akun FUTSAL 27 yang kamu minta:\n\n" +
        JSON.stringify(data, null, 2) +
        "\n\nBila kamu tidak meminta ini, segera ganti PIN akunmu." })
      .catch(() => false);
    if (!terkirim) return fail(res, 503, "surat_gagal");
    return send(res, 200, { ok: true });
  }
  if (method === "POST" && path === "/v1/account/username") {
    const b = await readBody(req, 4096);
    const baru = bersihUsername(teks(b.username, 30));
    if (!validUsername(baru))
      return fail(res, 400, "username_tidak_sah");
    if (baru.toLowerCase() === account.username.toLowerCase())
      return send(res, 200, { ok: true, username: account.username });
    const jeda = 30 * 86400e3;
    if (account.usernameChangedAt && kini - account.usernameChangedAt < jeda)
      return fail(res, 409, "username_baru_diganti",
        { bisaLagiPada: account.usernameChangedAt + jeda });
    if (await store.getAccountByUsername(baru))
      return fail(res, 409, "username_dipakai");
    const cadangan = await store.getFeature("username_reserve", baru.toLowerCase());
    if (cadangan && cadangan.data.sampai > kini && cadangan.accountId !== account.id)
      return fail(res, 409, "username_dipakai");
    const lama = account.username;
    await store.putFeature({ kind: "username_reserve", id: lama.toLowerCase(),
      accountId: account.id, data: { sampai: kini + jeda }, updatedAt: kini });
    try {
      await store.updateAccount(account.id,
        { username: baru, usernameChangedAt: kini });
    } catch (e) {
      // Balapan ganti atau daftar username yang sama: indeks unik
      // Postgres menolak, jawab bentrok bukan galat server.
      if (e && e.code === "23505") return fail(res, 409, "username_dipakai");
      throw e;
    }
    // Peserta turnamen dan event disimpan sebagai username: ikut
    // diganti supaya keikutsertaan dan bagan tidak putus, dan hadiah
    // juara tidak jatuh ke orang lain yang memakai nama lama.
    for (const row of await store.listFeatures("community")) {
      let berubah = false;
      for (const a of row.data.anggota || [])
        if (a.id === account.id && a.username !== baru) { a.username = baru; berubah = true; }
      for (const pos of row.data.papan || [])
        if (pos.username === lama) { pos.username = baru; berubah = true; }
      if (berubah) await store.putFeature({ ...row, updatedAt: kini });
    }
    for (const kind of ["tournament", "event"]) {
      for (const row of await store.listFeatures(kind)) {
        const d = row.data;
        let berubah = false;
        if (Array.isArray(d.peserta) && d.peserta.includes(lama)) {
          d.peserta = d.peserta.map((x) => x === lama ? baru : x);
          berubah = true;
        }
        if (d.juara === lama) { d.juara = baru; berubah = true; }
        for (const laga of d.laga || []) {
          for (const f of ["kiri", "kanan", "pemenang"])
            if (laga[f] === lama) { laga[f] = baru; berubah = true; }
          if (laga.laporan && laga.laporan[lama]) {
            laga.laporan[baru] = laga.laporan[lama];
            delete laga.laporan[lama];
            berubah = true;
          }
        }
        if (berubah) await store.putFeature({ ...row, data: d, updatedAt: kini });
      }
    }
    return send(res, 200, { ok: true, username: baru, usernameLama: lama,
      lamaDicadangkanSampai: kini + jeda });
  }
  return null; // bukan jalur fitur, lanjutkan penanganan server utama
}

async function musimKini(store, kini) {
  const row = await store.getFeature("season", "kini");
  return row ? row.data : musimBawaan(kini);
}
async function misiKini(store) {
  const row = await store.getFeature("missions", "kini");
  return row && Array.isArray(row.data.misi) && row.data.misi.length
    ? row.data.misi : misiBawaan();
}
function bentukTurnamen(t, kini, username = "") {
  const peserta = t.peserta || [];
  const status = t.juara ? "selesai" : kini < t.mulai ? "daftar"
    : peserta.length < 4 ? "ditunda" : "berjalan";
  // Identitas bukti main laga tidak ikut ditampilkan ke pemain lain.
  const laga = (Array.isArray(t.laga) ? t.laga : [])
    .map(({ bukti, ...x }) => x);
  return { ...t, peserta, jumlahPeserta: peserta.length, status, laga,
    juara: t.juara || null,
    terdaftar: username ? peserta.includes(username) : false,
    bagan: laga.length ? laga : status === "berjalan" ? baganTurnamen(peserta) : [] };
}
async function daftarTurnamen(store, kini, username = "") {
  const hasil = [];
  for (const r of await store.listFeatures("tournament"))
    hasil.push(bentukTurnamen(await siapkanTurnamen(store, r, kini), kini, username));
  return hasil.sort((a, b) => a.mulai - b.mulai);
}
async function profilMusim(store, musim, accountId, platform, profilRanked, tingkatRanked, kini) {
  const snap = await kunciMusim(() => snapshotMusim(store, musim, tingkatRanked, kini));
  if (!snap) return profilRanked(accountId, platform);
  const isi = (snap.platform[platform] || []).find((x) => x.accountId === accountId);
  return isi ? { platform, poin: isi.poin, tingkat: isi.tingkat, menang: isi.menang,
      kalah: isi.kalah, seri: isi.seri, snapshot: true, ikut: true }
    : { platform, poin: 1000, tingkat: "Gang", menang: 0, kalah: 0, seri: 0, snapshot: true, ikut: false };
}


function bentukEvent(e, kini, username = "", progres = 0) {
  return { ...e, peserta: undefined, jumlahPeserta: (e.peserta || []).length,
    terdaftar: username ? (e.peserta || []).includes(username) : false,
    progres: Math.min(progres, e.target || 1),
    status: kini < e.mulai ? "akan_datang" : kini >= e.selesai ? "selesai" : "berjalan" };
}
async function progresEvent(store, accountId, e) {
  const riwayat = (await store.listFeaturesSince("history", accountId, e.mulai))
    .filter((r) => r.data.waktu >= e.mulai && r.data.waktu <= e.selesai);
  return e.jenis === "menang" ? riwayat.filter((r) => r.data.hasil === "menang").length
    : e.jenis === "gol" ? riwayat.reduce((n, r) => n + Number(r.data.skorSaya || 0), 0)
    : riwayat.length;
}
async function daftarEvent(store, kini, account = null) {
  const daftar = [];
  for (const r of await store.listFeatures("event"))
    daftar.push(bentukEvent(r.data, kini, account?.username || "",
      account ? await progresEvent(store, account.id, r.data) : 0));
  return daftar.sort((a, b) => a.mulai - b.mulai);
}


// Card Legenda Gang seri Pahlawan: nama dan wajah karangan yang
// terinspirasi nilai pahlawan dunia, bukan nama atau rupa tokoh asli.
// Klubnya universitas fiktif. Card koleksi saja, tidak mengubah laga.
export const KLUB_UNIVERSITAS = [
  { id: "univ-arunika", nama: "Universitas Arunika", singkat: "ARU", kota: "Kota Arunika", julukan: "Surya Gang", gaya: "Menekan tinggi", warna: "emas" },
  { id: "institut-pelita", nama: "Institut Pelita Kota", singkat: "PLT", kota: "Kota Pelita", julukan: "Lentera Lapangan", gaya: "Sabar mengoper", warna: "cyan" },
  { id: "univ-cakrawala", nama: "Universitas Cakrawala Gang", singkat: "CKR", kota: "Kota Cakrawala", julukan: "Sayap Langit", gaya: "Serangan balik kilat", warna: "ungu" },
  { id: "univ-samudra", nama: "Universitas Samudra Raya", singkat: "SAM", kota: "Kota Samudra", julukan: "Ombak Selatan", gaya: "Bertahan rapat", warna: "biru" },
  { id: "institut-kirana", nama: "Institut Kirana", singkat: "KIR", kota: "Kota Kirana", julukan: "Bintang Pasar", gaya: "Gocek berani", warna: "merah muda" },
  { id: "univ-teja", nama: "Universitas Teja Larik", singkat: "TEJ", kota: "Kota Teja", julukan: "Elang Larik", gaya: "Lari tanpa henti", warna: "oranye" },
  { id: "univ-wira", nama: "Universitas Wira Arum", singkat: "WIR", kota: "Kota Wira", julukan: "Banteng Kampus", gaya: "Fisik dan disiplin", warna: "hijau" },
  { id: "institut-bintang", nama: "Institut Bintang Pasar", singkat: "BIN", kota: "Kota Bintang", julukan: "Anak Pasar", gaya: "Kreatif di ruang sempit", warna: "merah" },
];
const klubDari = (id) => KLUB_UNIVERSITAS.find((k) => k.id === id) || KLUB_UNIVERSITAS[0];
const kartu = (id, nama, tingkat, rating, posisi, klubId, gaya, nilai, kisah, s) => {
  const klub = klubDari(klubId);
  return { id, nama, tingkat, jenis: "kartu pemain", seri: "Legenda Gang: Pahlawan",
    rating, posisi, negara: klub.kota, kodeNegara: klub.singkat,
    klub: klub.nama, klubId: klub.id, julukanKlub: klub.julukan,
    gaya, nilai, kisah, kaki: rating % 2 ? "Kanan" : "Kiri",
    statistik: { lari: s[0], tembak: s[1], oper: s[2], gocek: s[3], jaga: s[4], fisik: s[5] } };
};
export function gachaBawaan() {
  return { harga: 100, pityTarget: 25, mulai: 0, selesai: 4102444800000,
    peluang: { biasa: 60, langka: 28, epik: 9, legenda: 3 },
    klubUniversitas: KLUB_UNIVERSITAS,
    isi: [
      kartu("dipo-wira","Dipo Wira","legenda",95,"PIVO","univ-arunika","Pemimpin Serangan","Berani membela yang lemah","Kapten karangan yang maju paling depan saat timnya terdesak.",[90,96,90,93,58,86]),
      kartu("kartika-rara","Kartika Rara","legenda",94,"ALA","institut-kirana","Sayap Cahaya","Berani membuka jalan","Pemain karangan yang percaya semua anak berhak belajar dan bermain.",[95,90,93,95,62,78]),
      kartu("karna-bima","Karna Bima","legenda",93,"FIXO","univ-wira","Panglima Belakang","Teguh dan menyatukan","Bek karangan yang menenangkan tim sebelum menyerang bersama.",[78,76,92,84,95,90]),
      kartu("amara-samudra","Amara Samudra","legenda",92,"GK","univ-samudra","Penjaga Gerbang","Tenang menjaga rumah","Kiper karangan yang tidak panik walau ombak serangan datang.",[66,42,90,72,96,88]),
      kartu("pena-merdeka","Pena Merdeka","epik",89,"ALA","institut-pelita","Arsitek Operan","Cerdik dan berani bersuara","Gelandang karangan yang membaca permainan seperti membaca peta.",[88,84,94,90,64,74]),
      kartu("layar-timur","Layar Timur","epik",88,"ALA","univ-samudra","Penjelajah Sayap","Pantang menyerah","Sayap karangan yang berlayar jauh lalu pulang membawa cerita.",[94,86,88,91,58,76]),
      kartu("gerbang-fajar","Gerbang Fajar","epik",87,"GK","univ-arunika","Tangan Fajar","Disiplin menjaga amanah","Kiper karangan yang datang paling pagi dan pulang paling akhir.",[62,40,86,68,92,86]),
      kartu("bintang-selatan","Bintang Selatan","epik",87,"PIVO","institut-bintang","Pemburu Ruang","Berani mengambil tanggung jawab","Penyerang karangan yang berani menembak saat semua ragu.",[89,92,82,88,52,80]),
      kartu("lentera-kota","Lentera Kota","epik",86,"FIXO","institut-pelita","Cahaya Belakang","Membimbing tanpa sombong","Bek karangan yang membuat rekan muda berani meminta bola.",[76,70,90,82,90,84]),
      kartu("ombak-utara","Ombak Utara","epik",85,"PIVO","univ-cakrawala","Tabrak Ombak","Kuat menghadapi badai","Pivot karangan yang tetap berdiri saat ditekan dua lawan.",[84,90,78,84,56,90]),
      kartu("sayap-merpati","Sayap Merpati","epik",84,"ALA","univ-teja","Kirim Kabar","Setia dan cepat","Sayap karangan yang selalu kembali membantu bertahan.",[93,82,89,88,66,72]),
      kartu("tembok-arum","Tembok Arum","epik",83,"FIXO","univ-wira","Benteng Arum","Sabar dan teguh","Bek karangan yang jarang terpancing keluar dari posisinya.",[72,66,84,76,91,88]),
      kartu("fajar-larik","Fajar Larik","langka",81,"ALA","univ-teja","Lari Pagi","Rajin berlatih","Pemain karangan yang mengalahkan kantuk sebelum mengalahkan lawan.",[90,78,80,84,56,70]),
      kartu("nadia-lentera","Nadia Lentera","langka",80,"PIVO","institut-pelita","Finisher Dingin","Tenang di saat penting","Penyerang karangan yang menunggu momen, bukan memaksa tembakan.",[82,86,76,82,50,74]),
      kartu("rizal-gerbang","Rizal Gerbang","langka",79,"FIXO","univ-wira","Sapu Bersih","Berani pasang badan","Bek karangan yang menjaga gawang seperti menjaga gerbang kampung.",[72,64,78,74,86,84]),
      kartu("putra-cakrawala","Putra Cakrawala","langka",78,"ALA","univ-cakrawala","Oper Satu Sentuhan","Kerja sama","Sayap karangan yang percaya bola bergerak lebih cepat dari kaki.",[84,74,86,82,60,68]),
      kartu("intan-kirana","Intan Kirana","langka",77,"GK","institut-kirana","Refleks Kucing","Waspada","Kiper karangan yang membaca arah tembakan dari bahu lawan.",[60,38,78,66,88,74]),
      kartu("dewa-bintang","Dewa Bintang","langka",76,"PIVO","institut-bintang","Badan Kuat","Tidak mudah menyerah","Pivot karangan dari pasar yang berlatih sesudah membantu orang tua.",[76,82,70,76,52,86]),
      kartu("laras-arunika","Laras Arunika","langka",75,"ALA","univ-arunika","Gocek Halus","Lembut tetapi berani","Sayap karangan yang melewati lawan tanpa perlu berteriak.",[86,76,82,87,54,66]),
      kartu("galih-samudra","Galih Samudra","langka",74,"FIXO","univ-samudra","Jangkar Tim","Kuat dan setia","Bek karangan yang jadi jangkar saat tim kehilangan arah.",[68,60,80,72,85,86]),
      kartu("sinta-teja","Sinta Teja","langka",73,"ALA","univ-teja","Sayap Kilat","Cepat mengambil peluang","Pemain karangan yang berlari sebelum lawan selesai berpikir.",[91,72,74,80,52,64]),
      kartu("bimo-pelita","Bimo Pelita","langka",72,"PIVO","institut-pelita","Tembak Terarah","Fokus","Penyerang karangan yang mengincar sudut, bukan sekadar keras.",[74,84,72,74,48,78]),
      kartu("rina-cakrawala","Rina Cakrawala","langka",71,"GK","univ-cakrawala","Berani Maju","Percaya diri","Kiper karangan yang berani keluar membantu serangan.",[64,44,82,70,84,72]),
      kartu("yoga-kirana","Yoga Kirana","langka",70,"FIXO","institut-kirana","Baca Permainan","Cerdik","Bek karangan yang memotong operan sebelum bola sampai.",[74,62,82,78,82,74]),
      kartu("dedi-arunika","Dedi Arunika","biasa",69,"ALA","univ-arunika","Pekerja Keras","Rajin","Anak gang karangan yang tidak pernah malas mengejar bola.",[80,68,72,76,58,68]),
      kartu("agus-wira","Agus Wira","biasa",68,"FIXO","univ-wira","Jaga Ketat","Disiplin","Bek karangan yang selalu ingat posisi walau ingin ikut menyerang.",[66,58,70,68,80,78]),
      kartu("bambang-teja","Bambang Teja","biasa",67,"PIVO","univ-teja","Tembak Keras","Berani mencoba","Penyerang karangan yang berani gagal lalu mencoba lagi.",[72,80,64,70,48,76]),
      kartu("joko-larik","Joko Larik","biasa",66,"ALA","univ-teja","Lari Kencang","Semangat","Sayap karangan yang tertawa paling keras saat latihan.",[86,64,68,74,52,64]),
      kartu("rudi-samudra","Rudi Samudra","biasa",65,"GK","univ-samudra","Berani Maju","Berani","Kiper karangan yang berani menutup sudut tembak.",[56,36,70,60,78,72]),
      kartu("slamet-wira","Slamet Wira","biasa",64,"FIXO","univ-wira","Tenang di Belakang","Sabar","Bek karangan yang tidak panik saat ditekan.",[62,56,72,66,76,74]),
      kartu("andi-kirana","Andi Kirana","biasa",63,"ALA","institut-kirana","Gocek Kampung","Kreatif","Pemain karangan yang belajar gocek di gang sempit.",[78,62,66,76,50,62]),
      kartu("budi-bintang","Budi Bintang","biasa",62,"PIVO","institut-bintang","Anak Pasar","Pantang menyerah","Penyerang karangan yang berlatih dengan bola plastik.",[70,68,62,68,46,66]),
      kartu("sari-pelita","Sari Pelita","biasa",61,"ALA","institut-pelita","Oper Rapi","Teliti","Sayap karangan yang operannya jarang meleset.",[76,64,78,74,54,62]),
      kartu("tito-cakrawala","Tito Cakrawala","biasa",60,"FIXO","univ-cakrawala","Kaki Panjang","Waspada","Bek karangan yang jangkauannya mengejutkan lawan.",[70,54,68,64,78,72]),
      kartu("mega-arunika","Mega Arunika","biasa",59,"PIVO","univ-arunika","Sundul Berani","Berani","Pivot karangan yang berani duel bola atas.",[68,74,60,66,48,80]),
      kartu("eko-samudra","Eko Samudra","biasa",58,"GK","univ-samudra","Tangan Lengket","Fokus","Kiper karangan yang menangkap bola tanpa memantul jauh.",[54,34,66,58,76,70]),
      kartu("rina-teja","Rina Teja","biasa",57,"ALA","univ-teja","Lari Sayap","Semangat","Sayap karangan yang selalu menawarkan diri menerima operan.",[84,60,66,72,50,60]),
      kartu("dimas-kirana","Dimas Kirana","biasa",56,"FIXO","institut-kirana","Baca Arah","Cerdik","Bek karangan yang suka menebak arah operan lawan.",[64,52,70,66,74,68]),
      kartu("putri-bintang","Putri Bintang","biasa",55,"PIVO","institut-bintang","Sentuhan Lembut","Sabar","Penyerang karangan yang mengontrol bola lambung dengan tenang.",[72,70,68,74,44,62]),
      kartu("hendra-pelita","Hendra Pelita","biasa",54,"ALA","institut-pelita","Kerja Tim","Setia kawan","Pemain karangan yang lebih senang memberi assist daripada gol.",[74,62,76,72,56,64]),
    ] };
}

export const BATAS_ANGGOTA_KOMUNITAS = 30;
function bentukKomunitas(k, account, platformAkun) {
  const anggota = Array.isArray(k.anggota) ? k.anggota : [];
  const saya = anggota.find((a) => a.id === account.id);
  return { id: k.id, nama: k.nama, deskripsi: k.deskripsi || "",
    terbuka: k.terbuka !== false, klubId: k.klubId,
    klub: klubDari(k.klubId), perisai: k.perisai || "bintang",
    jumlahAnggota: anggota.length, batasAnggota: BATAS_ANGGOTA_KOMUNITAS,
    anggotaSaya: !!saya, peranSaya: saya?.peran || "",
    // Daftar anggota, status online, platform, dan papan hanya untuk
    // anggota. Pemain luar cukup melihat nama, klub, dan jumlahnya,
    // supaya komunitas anak tidak jadi daftar target orang asing.
    anggota: saya ? anggota.map((a) => ({ username: a.username, peran: a.peran,
      online: platformAkun ? !!platformAkun(a.id) : false,
      platform: platformAkun ? platformAkun(a.id) : null })) : [],
    papan: saya ? (Array.isArray(k.papan) ? k.papan : []).slice(0, 20) : [],
    dibuatPada: k.dibuatPada || 0 };
}
function bentukKomunitasAdmin(k) {
  const anggota = Array.isArray(k.anggota) ? k.anggota : [];
  return { id: k.id, nama: k.nama, deskripsi: k.deskripsi || "",
    terbuka: k.terbuka !== false, klub: klubDari(k.klubId),
    jumlahAnggota: anggota.length, batasAnggota: BATAS_ANGGOTA_KOMUNITAS,
    ketua: anggota.find((a) => a.peran === "ketua")?.username || "",
    anggota: anggota.map((a) => ({ username: a.username, peran: a.peran })),
    papan: (Array.isArray(k.papan) ? k.papan : []).slice(0, 20),
    dibuatPada: k.dibuatPada || 0 };
}
async function komunitasSaya(store, accountId) {
  for (const r of await store.listFeatures("community"))
    if ((r.data.anggota || []).some((a) => a.id === accountId)) return r;
  return null;
}
async function daftarKomunitas(store, account, platformAkun) {
  // Urutkan data mentah lalu potong sebelum membentuk jawaban, supaya
  // komunitas ke-51 dan seterusnya tidak ikut diproses tiap tab dibuka.
  const baris = await store.listFeatures("community");
  // Migrasi baris lama: komunitas bukan milik akun pembuat, supaya
  // hapus akun pembuat tidak menghapus komunitas anggota tersisa.
  for (const r of baris) if (r.accountId)
    await store.putFeature({ ...r, accountId: null });
  const mentah = baris.map((r) => r.data);
  const milikSaya = (k) => (k.anggota || []).some((a) => a.id === account.id);
  mentah.sort((a, b) => Number(milikSaya(b)) - Number(milikSaya(a)) ||
    (b.anggota || []).length - (a.anggota || []).length ||
    String(a.nama || "").localeCompare(String(b.nama || "")));
  return mentah.slice(0, 50)
    .map((k) => bentukKomunitas(k, account, platformAkun));
}

function gachaSaring(b) {
  if (!b || typeof b !== "object") b = {};
  const d = gachaBawaan();
  const peluang = {};
  let total = 0;
  for (const t of ["biasa", "langka", "epik", "legenda"]) {
    peluang[t] = angka(b.peluang?.[t], 0, 100, d.peluang[t]); total += peluang[t];
  }
  if (total !== 100) return d;
  const isi = Array.isArray(b.isi) ? b.isi.slice(0, 80)
    .filter((x) => x && typeof x === "object").map((x, i) => {
    const st = x.statistik && typeof x.statistik === "object" ? x.statistik : {};
    return {
    id: teks(x.id, 40) || "isi-" + i, nama: teks(x.nama, 60),
    tingkat: ["biasa", "langka", "epik", "legenda"].includes(x.tingkat) ? x.tingkat : "biasa",
    jenis: teks(x.jenis, 30) || "kartu pemain",
    rating: angka(x.rating, 40, 99, 0),
    posisi: ["GK", "FIXO", "ALA", "PIVO"].includes(x.posisi) ? x.posisi : "ALA",
    negara: teks(x.negara, 24) || "Arunika",
    kodeNegara: (teks(x.kodeNegara, 3) || "ARU").toUpperCase(),
    klub: teks(x.klub, 32) || "Kampung United",
    gaya: teks(x.gaya, 32) || "Pekerja Keras",
    seri: teks(x.seri, 48), klubId: teks(x.klubId, 40),
    julukanKlub: teks(x.julukanKlub, 40), nilai: teks(x.nilai, 80),
    kisah: teks(x.kisah, 180),
    kaki: x.kaki === "Kiri" ? "Kiri" : "Kanan",
    statistik: { lari: angka(st.lari, 10, 99, 60), tembak: angka(st.tembak, 10, 99, 60),
      oper: angka(st.oper, 10, 99, 60), gocek: angka(st.gocek, 10, 99, 60),
      jaga: angka(st.jaga, 10, 99, 60), fisik: angka(st.fisik, 10, 99, 60) } };
    }).filter((x) => x.nama) : d.isi;
  // Pool lama kosmetik tanpa rating diganti pool card fiktif, harga dan
  // peluang simpanan admin tetap dipakai.
  if (!isi.some((x) => x.rating > 0) || !isi.some((x) => x.seri))
    isi.splice(0, isi.length, ...d.isi);
  else if (isi.some((x) => x.seri !== "Legenda Gang: Pahlawan" ||
      !KLUB_UNIVERSITAS.some((k) => k.id === x.klubId) || !x.nilai || !x.kisah))
    return d;
  // Tingkat berpeluang wajib punya isi, dan pity wajib punya tujuan
  // epik atau legenda. Tanpa itu putaran memberi barang tingkat lain
  // diam diam. Id isi kembar dibuang supaya koleksi tidak ambigu.
  const unik = [...new Map(isi.map((x) => [x.id, x])).values()];
  for (const t of ["biasa", "langka", "epik", "legenda"])
    if (peluang[t] > 0 && !unik.some((x) => x.tingkat === t)) return d;
  if (!unik.some((x) => x.tingkat === "epik" || x.tingkat === "legenda")) return d;
  return { harga: angka(b.harga, 1, 10000, d.harga),
    pityTarget: angka(b.pityTarget, 5, 100, d.pityTarget),
    mulai: tanggal(b.mulai, 0), selesai: tanggal(b.selesai, d.selesai),
    peluang, klubUniversitas: KLUB_UNIVERSITAS,
    isi: unik.length ? unik : d.isi };
}
async function gachaKini(store) {
  const row = await store.getFeature("gacha", "kini");
  return row ? gachaSaring(row.data) : gachaBawaan();
}
const PETA_CARD_LAMA = {
  "arka-wisesa": "dipo-wira", "damar-langit": "kartika-rara",
  "bimo-raksa": "karna-bima", "cakra-nara": "pena-merdeka",
  "galih-panca": "gerbang-fajar", "laras-wening": "laras-arunika",
  "fajar-utomo": "fajar-larik", "nadia-larik": "nadia-lentera",
  "rizal-mahesa": "rizal-gerbang", "putra-angkasa": "putra-cakrawala",
  "intan-permata": "intan-kirana", "dewa-saputra": "dewa-bintang",
  "dedi-arun": "dedi-arunika", "agus-bima": "agus-wira",
  "andi-kirana": "andi-kirana" };
async function gachaState(store, accountId) {
  const row = await store.getFeature("gacha_state", accountId);
  if (!row) return { pity: 0, koleksi: [] };
  const st = row.data;
  const lama = Array.isArray(st.koleksi) ? st.koleksi : [];
  const baru = [...new Set(lama.map((id) => PETA_CARD_LAMA[id] || id))];
  if (JSON.stringify(baru) !== JSON.stringify(lama)) {
    st.koleksi = baru;
    await store.putFeature({ ...row, data: st, updatedAt: Date.now() });
  }
  return st;
}
export function putarGacha(g, st, acak) {
  st.pity = (st.pity || 0) + 1;
  let tingkat;
  if (st.pity >= g.pityTarget) {
    tingkat = acak() < 0.25 ? "legenda" : "epik";
    if (!g.isi.some((x) => x.tingkat === tingkat))
      tingkat = tingkat === "legenda" ? "epik" : "legenda";
  }
  else {
    const r = acak() * 100;
    tingkat = r < g.peluang.biasa ? "biasa"
      : r < g.peluang.biasa + g.peluang.langka ? "langka"
      : r < g.peluang.biasa + g.peluang.langka + g.peluang.epik ? "epik" : "legenda";
  }
  if (tingkat === "epik" || tingkat === "legenda") st.pity = 0;
  const calon = g.isi.filter((x) => x.tingkat === tingkat);
  const item = calon[Math.floor(acak() * calon.length)] || g.isi[0];
  const duplikat = st.koleksi.includes(item.id);
  if (!duplikat) st.koleksi.push(item.id);
  return { item, duplikat, kembaliKoin: duplikat ? Math.floor(g.harga * 0.2) : 0 };
}
