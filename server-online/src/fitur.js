// Menu online lanjutan FUTSAL 27 dan kendali panel admin satu pintu:
// riwayat laga, profil pemain, statistik, kotak hadiah, misi harian
// online, turnamen terjadwal, musim ranked, unduh data akun, dan ganti
// username. Semua tindakan admin hanya lewat token server, tidak pernah
// lewat klien pemain. Email pemain tidak dikirim ke pemain lain dan
// tidak tampil utuh di panel admin.
import { randomBytes } from "node:crypto";
import { saringChat } from "./filter.js";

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
  "/v1/account/username",
]);
// GET yang hanya membaca. Daftar turnamen dan gambaran admin tidak
// termasuk: keduanya menyiapkan bagan turnamen yang bisa menulis.
const GET_BACA_SAJA = new Set([
  "/v1/history", "/v1/me/stats", "/v1/rewards", "/v1/missions",
  "/v1/gacha", "/v1/events", "/v1/season",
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
    profilRanked, tingkatRanked, validUsername, bersihUsername, pemainOnline, platformAkun,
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
      return send(res, 200, { ok: true, pemainOnline: pemainOnline(),
        gmAkun: await diagnosisGm(true),
        akunTerdaftar: await store.countAccounts(), leaderboard: papan,
        riwayat, platformBerubah, musim: await musimKini(store, kini),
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
      const g = gachaSaring(b);
      await store.putFeature({ kind: "gacha", id: "kini", accountId: null, data: g, updatedAt: kini });
      return send(res, 200, { ok: true, gacha: g });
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
    return send(res, 200, { ok: true, ...hasil, harga: g.harga, pity: stBaru.pity,
      koleksi: stBaru.koleksi, saldoKoin: saldo.koin, saveVersion: saldo.version });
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


// Card pemain fiktif ala pack FIFA/eFootball: nama, negara, dan klub
// semuanya karangan Futsal 27, tanpa nama atau wajah pemain asli
// berlisensi. Statistik enam: lari, tembak, oper, gocek, jaga, fisik.
// Card koleksi saja, tidak mengubah kekuatan laga.
const kartu = (id, nama, tingkat, rating, posisi, negara, kodeNegara, klub, gaya, kaki, s) => ({
  id, nama, tingkat, jenis: "kartu pemain", rating, posisi, negara, kodeNegara, klub, gaya, kaki,
  statistik: { lari: s[0], tembak: s[1], oper: s[2], gocek: s[3], jaga: s[4], fisik: s[5] } });
export function gachaBawaan() {
  return { harga: 100, pityTarget: 25, mulai: 0, selesai: 4102444800000,
    peluang: { biasa: 60, langka: 28, epik: 9, legenda: 3 },
    isi: [
      kartu("arka-wisesa", "Arka Wisesa", "legenda", 94, "PIVO", "Arunika", "ARU", "Gang Emas", "Raja Gang", "Kanan", [92, 95, 88, 94, 55, 82]),
      kartu("damar-langit", "Damar Langit", "legenda", 91, "ALA", "Samudra", "SAM", "Samudra FC", "Sayap Kilat", "Kiri", [96, 88, 90, 93, 60, 78]),
      kartu("bimo-raksa", "Bimo Raksa", "epik", 87, "FIXO", "Arunika", "ARU", "Tembok Kota", "Benteng Gang", "Kanan", [74, 70, 84, 78, 90, 88]),
      kartu("cakra-nara", "Cakra Nara", "epik", 86, "ALA", "Kirana", "KIR", "Kirana City", "Gocek Ajaib", "Kanan", [90, 84, 87, 91, 58, 74]),
      kartu("galih-panca", "Galih Panca", "epik", 84, "GK", "Samudra", "SAM", "Samudra FC", "Tangan Petir", "Kanan", [62, 40, 82, 66, 91, 84]),
      kartu("laras-wening", "Laras Wening", "epik", 82, "PIVO", "Kirana", "KIR", "Bintang Pasar", "Pemburu Gol", "Kiri", [86, 89, 80, 85, 52, 76]),
      kartu("fajar-utomo", "Fajar Utomo", "langka", 79, "ALA", "Teja", "TEJ", "Elang Gang", "Lari Sayap", "Kanan", [88, 76, 78, 82, 55, 70]),
      kartu("nadia-larik", "Nadia Larik", "langka", 78, "PIVO", "Larik", "LAR", "Kuda Larik", "Finisher Dingin", "Kanan", [80, 84, 72, 79, 48, 72]),
      kartu("rizal-mahesa", "Rizal Mahesa", "langka", 77, "FIXO", "Wira", "WIR", "Banteng Kota", "Sapu Bersih", "Kiri", [70, 64, 76, 72, 84, 82]),
      kartu("putra-angkasa", "Putra Angkasa", "langka", 76, "ALA", "Arunika", "ARU", "Kampung United", "Oper Satu Sentuhan", "Kanan", [82, 72, 84, 80, 58, 68]),
      kartu("intan-permata", "Intan Permata", "langka", 74, "GK", "Kirana", "KIR", "Kirana City", "Refleks Kucing", "Kanan", [58, 36, 74, 62, 85, 72]),
      kartu("dewa-saputra", "Dewa Saputra", "langka", 72, "PIVO", "Teja", "TEJ", "Macan Pasar", "Badan Kuat", "Kanan", [74, 80, 68, 73, 50, 84]),
      kartu("dedi-arun", "Dedi Arun", "biasa", 71, "ALA", "Arunika", "ARU", "Kampung United", "Pekerja Keras", "Kanan", [78, 68, 70, 74, 56, 66]),
      kartu("agus-bima", "Agus Bima", "biasa", 70, "FIXO", "Wira", "WIR", "Banteng Kota", "Jaga Ketat", "Kanan", [64, 58, 68, 66, 78, 76]),
      kartu("bambang-teja", "Bambang Teja", "biasa", 69, "PIVO", "Teja", "TEJ", "Macan Pasar", "Tembak Keras", "Kiri", [70, 78, 62, 68, 46, 74]),
      kartu("joko-larik", "Joko Larik", "biasa", 68, "ALA", "Larik", "LAR", "Kuda Larik", "Lari Kencang", "Kanan", [84, 62, 66, 72, 50, 62]),
      kartu("rudi-samudra", "Rudi Samudra", "biasa", 67, "GK", "Samudra", "SAM", "Samudra FC", "Berani Maju", "Kanan", [54, 34, 68, 58, 76, 70]),
      kartu("slamet-wira", "Slamet Wira", "biasa", 66, "FIXO", "Wira", "WIR", "Tembok Kota", "Tenang di Belakang", "Kiri", [60, 54, 70, 64, 74, 72]),
      kartu("andi-kirana", "Andi Kirana", "biasa", 64, "ALA", "Kirana", "KIR", "Bintang Pasar", "Gocek Kampung", "Kanan", [76, 60, 64, 74, 48, 60]),
      kartu("budi-arunika", "Budi Arunika", "biasa", 62, "PIVO", "Arunika", "ARU", "Gang Emas", "Anak Gang", "Kanan", [68, 66, 60, 66, 44, 64]),
    ] };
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
  const isi = Array.isArray(b.isi) ? b.isi.slice(0, 50)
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
    kaki: x.kaki === "Kiri" ? "Kiri" : "Kanan",
    statistik: { lari: angka(st.lari, 10, 99, 60), tembak: angka(st.tembak, 10, 99, 60),
      oper: angka(st.oper, 10, 99, 60), gocek: angka(st.gocek, 10, 99, 60),
      jaga: angka(st.jaga, 10, 99, 60), fisik: angka(st.fisik, 10, 99, 60) } };
    }).filter((x) => x.nama) : d.isi;
  // Pool lama kosmetik tanpa rating diganti pool card fiktif, harga dan
  // peluang simpanan admin tetap dipakai.
  if (!isi.some((x) => x.rating > 0)) isi.splice(0, isi.length, ...d.isi);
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
    peluang, isi: unik.length ? unik : d.isi };
}
async function gachaKini(store) {
  const row = await store.getFeature("gacha", "kini");
  return row ? gachaSaring(row.data) : gachaBawaan();
}
async function gachaState(store, accountId) {
  const row = await store.getFeature("gacha_state", accountId);
  return row ? row.data : { pity: 0, koleksi: [] };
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
