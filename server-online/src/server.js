// Server online FUTSAL 27: akun username dan PIN atau kata sandi di server
// kita sendiri dengan email wajib terverifikasi, tanpa penyedia login luar,
// save awan berversi, ruang kode WebSocket untuk mabar jarak jauh.
// Satu proses, pustaka bawaan Node. Konfigurasi lewat variabel lingkungan.
// Token, PIN, dan alamat IP mentah tidak pernah ditulis ke log.
import { createServer as httpCreateServer } from "node:http";
import { isIP } from "node:net";
import { randomBytes, randomInt, scrypt, timingSafeEqual, createHash } from "node:crypto";
import { promisify } from "node:util";
import { FileStore } from "./store-file.js";
import { PgStore } from "./store-pg.js";
import { acceptUpgrade } from "./ws.js";
import { createMailer } from "./mailer.js";
import { saringChat, kunciUlang, bentukPadat } from "./filter.js";
import { buatKampung } from "./kampung.js";
import { buatSurat } from "./surat.js";
import { buatKotak } from "./kotak.js";
import { buatPemain } from "./pemain.js";
import { buatRegu, KURSI } from "./regu.js";
import { tanganiFitur, catatRiwayat, kunciMusim,
  snapshotMusimBilaSelesai, pastikanSnapshotMusim } from "./fitur.js";

/** Kapan proses ini menyala. Panel admin memakainya untuk tahu server yang baru dipasang sudah jalan. */
const MENYALA = Date.now();
const scryptAsync = promisify(scrypt);
const sha256 = (s) => createHash("sha256").update(s).digest("hex");

export const DEFAULTS = {
  port: Number(process.env.PORT || 3000),
  host: "0.0.0.0",
  trustProxy: process.env.TRUST_PROXY === "1",
  trustProxyHops: Math.max(1, Number(process.env.TRUST_PROXY_HOPS) || 1),
  sessionTtlMs: 30 * 24 * 3600 * 1000,
  roomTtlMs: 5 * 60 * 1000, // kode belum berpasangan kedaluwarsa 5 menit
  roomMaxMs: 2 * 3600 * 1000, // laga berpasangan maksimal 2 jam
  roomIdleMs: 90 * 1000,
  kampungMaks: 16, // orang yang saling terlihat di satu kampung
  kampungDetakMs: 100, // letak orang disiarkan sepuluh kali per detik
  kampungAjakMs: 5 * 1000, // jeda antar ajakan tanding
  reguTtlMs: 20 * 60 * 1000, // ruang 2 lawan 2 menunggu empat orang lebih lama
  maxRooms: 500,
  maxConnsPerIp: 10,
  maxConnsTotal: 1000, // semua WebSocket, jaga memori satu proses
  maxBinaryBytes: 1024, // potret laga sekitar 201 bait, ruang longgar
  maxTextBytes: 1024,
  wsRatePerSec: 90,
  wsBurst: 180,
  wsFrameRatePerSec: 240, // semua frame WS termasuk ping/pong kendali
  wsFrameBurst: 480,
  maxSaveBytes: 64 * 1024,
  maxCoinTotal: 10_000_000,
  maxCoinFirstSave: 100_000,
  maxCoinGainPerSave: 5_000,
  maxCoinGainPerHour: 5_000,
  maxXpGainPerSave: 3_000,
  maxStarGainPerSave: 9,
  maxTrainGainPerSave: 8,
  maxJuaraGainPerSave: 1,
  maxTingkatGainPerSave: 1,
  // Tambahan batas per jam sejak kiriman terakhir yang diterima, supaya
  // progres hasil main offline lama tetap bisa masuk (lihat jatahSave).
  xpGainPerHour: 3_000,
  starGainPerHour: 30,
  trainGainPerHour: 10,
  juaraGainPerHour: 1,
  tingkatGainPerHour: 1,
  maxCoinJatah: 100_000,
  loginMaxFailures: 5, // per akun per jendela
  loginMaxFailuresIp: 20, // per alamat per jendela
  loginWindowMs: 15 * 60 * 1000,
  joinMaxFailures: 10,
  registerMaxPerIp: 20, // per alamat per jam, anti panen username
  registerWindowMs: 3600 * 1000,
  loginDelayBaseMs: 250, // jeda bertambah sesudah gagal masuk
  loginDelayMaxMs: 4000,
  codeTtlMs: 15 * 60 * 1000,
  codeMaxAttempts: 5,
  resendMax: 3,
  resendWindowMs: 3600 * 1000,
  resendCooldownMs: 60 * 1000,
  suratKabarJedaMs: 20_000, // jarak antar surat kabar
  suratMaxPerIp: 10, // lupa PIN + kirim ulang per alamat per jam
  pendingTtlMs: 7 * 24 * 3600 * 1000,
  // Chat global dan chat ruang: keamanan anak syarat utama. Tidak ada
  // chat pribadi antar orang asing pada tahap ini.
  chatMaxChars: 200,
  chatMinIntervalMs: 1500, // jeda antar pesan satu akun
  chatMaxPerMinute: 6,
  chatRepeatMs: 60 * 1000, // pesan sama persis ditahan selama ini
  chatMuteStrikes: 3, // pelanggaran dalam jendela ini memicu bisu otomatis
  chatStrikeWindowMs: 5 * 60 * 1000,
  chatAutoMuteMs: 5 * 60 * 1000, // bisu pertama; berikutnya berlipat
  chatRulesVersion: 1, // versi docs/ATURAN-CHAT.md yang wajib disetujui
  chatRestrictionMs: 7 * 24 * 3600 * 1000, // dibatasi chat dan ranked
  chatMuteDecayMs: 30 * 24 * 3600 * 1000, // hitungan bisu luruh sesudah ini
  chatHistoryMax: 50, // hanya pesan terakhir di memori untuk yang baru masuk
  chatMessageMapMax: 200, // pesan yang masih bisa dilaporkan
  reportRetentionMs: 30 * 24 * 3600 * 1000,
  reportMaxKeep: 500,
  reportMaxPerHour: 10,
  // Teman: undangan harus diterima dulu, chat teman hanya antar teman
  // yang saling menerima. Riwayat chat teman sesingkat mungkin: hanya
  // di memori, pesan terakhir per pasangan, hilang saat server restart,
  // blokir, atau putus teman.
  friendMax: 200,
  friendPendingMax: 50,
  friendRequestMaxPerHour: 30,
  friendHistoryMax: 20,
  roomInviteTtlMs: 90 * 1000,
  // Token admin hanya dari variabel lingkungan, tidak pernah di repo,
  // APK, atau log. Kosong berarti endpoint admin tidak ada sama sekali.
  adminToken: process.env.ADMIN_TOKEN || "",
  // Akun GM pemilik game (IHSAN): hanya username yang ditandai di sini
  // lewat variabel lingkungan GM_USERNAMES di server (pisah koma,
  // bukan rahasia, tidak pernah dari klien) atau flag gm di akun.
  // Koin GM selalu 999999 dan belanja tidak menguranginya. Pemain
  // lain tidak bisa mengklaimnya: penanda hanya dibaca server.
  gmUsernames: (process.env.GM_USERNAMES || "").split(",")
    .map((u) => u.trim().toLowerCase()).filter(Boolean),
  // Snapshot musim ranked dibuat tepat waktu oleh timer server, bukan
  // menunggu akses pemain pertama sesudah musim selesai. 0 mematikan
  // timer; pemicu sebelum hasil ranked diterapkan tetap selalu jalan.
  musimSnapshotIntervalMs: 60 * 1000,
  sweepIntervalMs: 60 * 1000, // sapu peta memori yang kedaluwarsa
  hasilMinMs: 60 * 1000, // laga online minimal semenit sebelum hasil sah
  antreTtlMs: 2 * 60 * 1000, // antrean tanpa kabar dianggap pergi
  // Anti win-trading akun sendiri: hanya sekian laga ranked pertama
  // melawan lawan yang sama dalam jendela bergulir ini yang mengubah
  // poin. Laga berikutnya tetap tercatat, tetapi poin dua pemain
  // tidak berubah, jadi menang bergantian atau seri berulang melawan
  // akun kedua sendiri tidak bisa memanen poin. Satu laga sah dan
  // tanding ulang wajar tidak tersentuh batas ini.
  rankedSameOpponentMaxMatches: 3,
  rankedSameOpponentWindowMs: 24 * 3600 * 1000,
  rankedTungguLaporMs: 60 * 1000, // waktu lawan melapor sesudah ruang ranked berakhir
  // Riwayat laga dan kotak hadiah tidak tumbuh selamanya: riwayat
  // per akun dibatasi jumlah dan umur (statistik seumur akun tetap
  // utuh lewat agregat), hadiah yang sudah diambil dipangkas sesudah
  // retensi ini. Hadiah belum diambil tidak pernah dipangkas.
  historyMaxPerAccount: 1000,
  historyRetentionMs: 180 * 24 * 3600 * 1000,
  rewardClaimedMaxPerAccount: 200,
  rewardClaimedRetentionMs: 90 * 24 * 3600 * 1000,
};

export const KOIN_GM = 999999;
export function akunGm(cfg, account) {
  if (!account) return false;
  if (account.gm === true) return true;
  const daftar = cfg?.gmUsernames || [];
  return daftar.includes(String(account.username || "").trim().toLowerCase());
}

// Username bebas: nama sendiri apa adanya boleh, spasi, huruf besar
// kecil, angka, dan simbol wajar boleh. Gerbang utamanya email asli
// terverifikasi. Yang ditolak hanya kosong atau kepanjangan, kata
// kasar (tampil di chat anak), dan menyamar admin atau HAQ Studio.
const RESERVED = new Set(["admin", "administrator", "moderator", "official",
  "haqstudio", "haqstudioid", "sistem", "system", "pengelola",
  "futsal27official", "adminfutsal27", "adminhaqstudio"]);
export function bersihUsername(u) {
  return typeof u === "string" ? u.trim().replace(/\s+/g, " ") : "";
}
const SAVE_KEYS = new Set([
  "versi", "tim", "koin", "karier", "misi", "rekor", "warna_terbuka",
  "tingkat_terbuka", "juara", "level", "xp", "runtun", "jurus", "bintang",
  "klub", "legenda", "jelajah", "pengaturan", "liga", "koleksi", "awal",
]);

export function validUsername(u) {
  const nama = bersihUsername(u);
  if (nama.length < 2 || nama.length > 24) return false;
  if (/[\u0000-\u001f\u007f<>]/.test(nama)) return false;
  const padat = bentukPadat(nama);
  if (RESERVED.has(padat)) return false;
  // Menyamar tidak harus persis: Admin123, HAQ Studio Official,
  // Moderator1, OfficialHAQ semua ditolak. Kontak di username juga
  // ditolak karena tampil di chat anak dan papan peringkat.
  if (/(admin|moderator|haqstudio|official|pengelola|sistem|system)/.test(padat)) return false;
  if (/^(62|0)?8\d{8,}$/.test(padat)) return false;
  if (/\.(com|id|net|org|io|gg|xyz|site|online|me|co|info|link|click)\b/i.test(nama)) return false;
  if (/\bwa\s*\d/i.test(nama)) return false;
  // Semua kategori yang ditahan di chat juga ditolak sebagai username:
  // nama tampil di chat anak dan papan peringkat, jadi ancaman, jual
  // beli akun, ajakan curang, data pribadi, perundungan, tautan,
  // kontak, dan pindah aplikasi tidak boleh lolos lewat nama.
  if (!saringChat(nama).ok) return false;
  return true;
}
export function validPin(pin) {
  if (typeof pin !== "string") return false;
  if (/^[0-9]{6,12}$/.test(pin)) {
    if (/^([0-9])\1+$/.test(pin)) return false; // semua digit sama
    if ("0123456789".includes(pin) || "9876543210".includes(pin)) return false; // urutan lurus
    return true;
  }
  // Kata sandi pilihan pemain: 8 sampai 64 karakter tanpa spasi,
  // minimal satu huruf dan satu digit.
  return pin.length >= 8 && pin.length <= 64 && !/\s/.test(pin) &&
    /[a-zA-Z]/.test(pin) && /[0-9]/.test(pin);
}
export function validEmail(email) {
  return typeof email === "string" && email.length <= 254 &&
    /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email);
}
const newCode = () => String(randomInt(0, 1_000_000)).padStart(6, "0");

async function hashPin(pin) {
  const salt = randomBytes(16);
  const key = await scryptAsync(pin, salt, 64, { N: 32768, r: 8, p: 1, maxmem: 64 * 1024 * 1024 });
  return `scrypt$32768$8$1$${salt.toString("base64")}$${key.toString("base64")}`;
}
async function verifyPin(pin, stored) {
  if (!stored) {
    // Samakan waktu jawab supaya keberadaan akun tidak bocor dari timing.
    await scryptAsync(pin, randomBytes(16), 64, { N: 32768, r: 8, p: 1, maxmem: 64 * 1024 * 1024 });
    return false;
  }
  const [, n, r, p, saltB64, keyB64] = stored.split("$");
  const expected = Buffer.from(keyB64, "base64");
  const key = await scryptAsync(pin, Buffer.from(saltB64, "base64"), expected.length, {
    N: Number(n), r: Number(r), p: Number(p), maxmem: 64 * 1024 * 1024,
  });
  return timingSafeEqual(key, expected);
}

// Validasi bentuk dan rentang save. Mengembalikan pesan galat atau null.
export function validateSave(save, cfg, prevSave) {
  if (!save || typeof save !== "object" || Array.isArray(save)) return "save harus objek";
  for (const k of Object.keys(save)) if (!SAVE_KEYS.has(k)) return `kunci tidak dikenal: ${k}`;
  const walk = (v, depth) => {
    if (depth > 8) return "save terlalu dalam";
    if (typeof v === "number") {
      if (!Number.isFinite(v) || Math.abs(v) > 1e9) return "angka di luar rentang";
      return null;
    }
    if (typeof v === "string") return v.length > 512 ? "teks terlalu panjang" : null;
    if (typeof v === "boolean" || v === null) return null;
    if (Array.isArray(v)) {
      if (v.length > 1000) return "daftar terlalu panjang";
      for (const x of v) { const e = walk(x, depth + 1); if (e) return e; }
      return null;
    }
    if (typeof v === "object") {
      const keys = Object.keys(v);
      if (keys.length > 500) return "objek terlalu besar";
      for (const k of keys) {
        if (k.length > 64) return "nama kunci terlalu panjang";
        const e = walk(v[k], depth + 1);
        if (e) return e;
      }
      return null;
    }
    return "tipe tidak dikenal";
  };
  const err = walk(save, 0);
  if (err) return err;
  // GM pemilik: bentuk progres save aslinya tidak boleh menolak
  // unggahan (mis. jurus/bintang/xp di luar rentang pemain biasa),
  // karena penolakan 422 membuat klien lama tidak pernah memuat
  // koin penuh. Kunci dikenal, kedalaman, dan ukuran tetap dijaga
  // walk di atas; koin sudah dipaksa penuh sebelum validasi.
  if (cfg.gmBebasBentuk) return null;
  const intIn = (v, lo, hi) => v === undefined || (Number.isInteger(v) && v >= lo && v <= hi);
  // Bentuk progres mengikuti aturan game yang sebenarnya (level maks
  // 40, XP per level 120 + 45 per tingkat, 5 tingkat karier, 16 warna,
  // 30 babak bintang, jurus terbuka per level, latihan maks 5), bukan
  // rentang longgar. Save yang mustahil dicapai lewat permainan
  // ditolak, termasuk pada save pertama hasil unggahan progres
  // offline. Batas jujurnya: save pertama yang bentuknya masuk akal
  // tetap dipercaya sampai batas koin awal, karena progres offline
  // memang tidak bisa dibuktikan server; yang dijaga di sini adalah
  // kemustahilan bentuk dan lonjakan antar kiriman sesudahnya.
  if (!intIn(save.versi, 0, 2)) return "versi save tidak dikenal";
  if (!intIn(save.koin, 0, cfg.maxCoinTotal)) return "koin di luar rentang";
  if (!intIn(save.level, 1, 40)) return "level di luar rentang";
  const level = save.level || 1;
  const xpButuh = 120 + 45 * (level - 1);
  if (!intIn(save.xp, 0, xpButuh)) return "xp di luar rentang";
  if (!intIn(save.tingkat_terbuka, 1, 5)) return "tingkat terbuka di luar rentang";
  if (!intIn(save.runtun, 0, 10000)) return "runtun di luar rentang";
  const daftarUnik = (v, sah) => Array.isArray(v) &&
    v.every(sah) && new Set(v).size === v.length;
  if (save.juara !== undefined &&
      !daftarUnik(save.juara, (x) => Number.isInteger(x) && x >= 1 && x <= 5))
    return "juara tidak sah";
  if (save.warna_terbuka !== undefined &&
      !daftarUnik(save.warna_terbuka, (x) => Number.isInteger(x) && x >= 0 && x <= 15))
    return "warna terbuka tidak sah";
  const JURUS_LEVEL = { kilat: 2, warga: 3, laser: 5, lem: 7, palu: 9,
    sarung: 12, maut: 15, baja: 18, bangkit: 22 };
  const petak = level >= 20 ? 3 : level >= 10 ? 2 : level >= 2 ? 1 : 0;
  if (save.jurus !== undefined &&
      (!daftarUnik(save.jurus, (x) => x in JURUS_LEVEL && JURUS_LEVEL[x] <= level) ||
       save.jurus.length > petak))
    return "jurus tidak sah";
  const bitBintang = (b) => {
    let n = 0;
    if (!b || typeof b !== "object" || Array.isArray(b)) return -1;
    for (const [k, v] of Object.entries(b)) {
      if (!/^\d+$/.test(k) || Number(k) > 29 ||
          !Number.isInteger(v) || v < 0 || v > ((save.versi ?? 2) >= 2 ? 7 : 3))
        return -1;
      n += (save.versi ?? 2) >= 2
        ? [0, 1, 1, 2, 1, 2, 2, 3][v] : v;
    }
    return n;
  };
  if (save.bintang !== undefined && bitBintang(save.bintang) < 0)
    return "bintang tidak sah";
  const totalLatih = (tim) => {
    const latih = tim && typeof tim === "object" ? tim.latih : undefined;
    if (latih === undefined) return 0;
    if (!latih || typeof latih !== "object" || Array.isArray(latih)) return -1;
    let n = 0;
    for (const [k, v] of Object.entries(latih)) {
      if (!["lari", "tembak", "rebut", "kiper"].includes(k) ||
          !Number.isInteger(v) || v < 0 || v > 5) return -1;
      n += v;
    }
    return n;
  };
  if (totalLatih(save.tim) < 0) return "latihan tim tidak sah";
  if (save.tim && typeof save.tim === "object" && save.tim.kekuatan !== undefined &&
      !(typeof save.tim.kekuatan === "number" &&
        save.tim.kekuatan >= 0 && save.tim.kekuatan <= 1))
    return "kekuatan tim di luar rentang";
  if (save.koleksi !== undefined &&
      (!daftarUnik(save.koleksi, (x) => typeof x === "string" && x.length <= 64) ||
       save.koleksi.length > 50))
    return "koleksi tidak sah";
  const koin = save.koin || 0;
  if (!prevSave) {
    if (koin > cfg.maxCoinFirstSave) return "koin awal terlalu besar";
    return null;
  }
  if (koin - (prevSave.koin || 0) > cfg.maxCoinGainPerSave)
    return "kenaikan koin terlalu besar dalam satu kiriman";
  // Lonjakan progres antar kiriman dibatasi seperti koin: satu sesi
  // main wajar tidak menaikkan XP, bintang, juara, tingkat, dan
  // latihan sekaligus sampai maksimum.
  const totalXp = (s) => {
    const l = Math.min(40, Math.max(1, s.level || 1));
    return 120 * (l - 1) + 45 * ((l - 1) * (l - 2)) / 2 + (s.xp || 0);
  };
  if (totalXp(save) - totalXp(prevSave) > cfg.maxXpGainPerSave)
    return "kenaikan xp terlalu besar dalam satu kiriman";
  const bitBaru = Math.max(0, bitBintang(save.bintang || {})) -
    Math.max(0, bitBintang(prevSave.bintang || {}));
  if (bitBaru > cfg.maxStarGainPerSave)
    return "kenaikan bintang terlalu besar dalam satu kiriman";
  const juaraBaru = (save.juara || [])
    .filter((x) => !(prevSave.juara || []).includes(x)).length;
  if (juaraBaru > (cfg.maxJuaraGainPerSave ?? 1)) return "kenaikan juara terlalu besar dalam satu kiriman";
  if ((save.tingkat_terbuka || 1) - (prevSave.tingkat_terbuka || 1) >
      (cfg.maxTingkatGainPerSave ?? 1))
    return "kenaikan tingkat terlalu besar dalam satu kiriman";
  if (Math.max(0, totalLatih(save.tim)) -
      Math.max(0, totalLatih(prevSave.tim)) > cfg.maxTrainGainPerSave)
    return "kenaikan latihan terlalu besar dalam satu kiriman";
  return null;
}

/** Batas kenaikan satu kiriman save. Dulu batasnya angka tetap: pemain
 * yang main offline lama selisihnya hanya bertambah, jadi save-nya
 * ditolak selamanya dan progresnya tidak pernah sampai server. Sekarang
 * batas tumbuh mengikuti lama waktu sejak kiriman terakhir diterima.
 * Koin memakai tabungan jatah: terisi per jam, berkurang saat dipakai,
 * jadi kiriman beruntun tetap tidak bisa melewati laju per jam. Baris
 * jatah yang belum ada (akun lama) dianggap sudah lama tidak menyetor. */
export function jatahSave(cfg, jatah, kini) {
  const jam = jatah ? Math.max(0, kini - jatah.pada) / 3600e3 : Infinity;
  const tumbuh = (dasar, perJam) => jam === Infinity
    ? Number.MAX_SAFE_INTEGER : dasar + Math.floor(perJam * jam);
  const koin = jam === Infinity ? cfg.maxCoinJatah
    : Math.min(cfg.maxCoinJatah, Math.floor(jatah.koin + cfg.maxCoinGainPerHour * jam));
  return {
    maxCoinGainPerSave: koin,
    maxXpGainPerSave: tumbuh(cfg.maxXpGainPerSave, cfg.xpGainPerHour),
    maxStarGainPerSave: tumbuh(cfg.maxStarGainPerSave, cfg.starGainPerHour),
    maxTrainGainPerSave: tumbuh(cfg.maxTrainGainPerSave, cfg.trainGainPerHour),
    maxJuaraGainPerSave: tumbuh(cfg.maxJuaraGainPerSave, cfg.juaraGainPerHour),
    maxTingkatGainPerSave: tumbuh(cfg.maxTingkatGainPerSave, cfg.tingkatGainPerHour),
  };
}

export async function createApp(overrides = {}) {
  const cfg = { ...DEFAULTS, ...overrides };
  const store = cfg.store || (process.env.DATABASE_URL
    ? new PgStore(process.env.DATABASE_URL)
    : new FileStore(process.env.DATA_FILE || new URL("../data/db.json", import.meta.url).pathname));
  await store.init();
  const mailer = createMailer(cfg);

  const failures = new Map(); // kunci hash -> {count, resetAt}; alamat di-hash, tidak disimpan mentah
  const rooms = new Map(); // kode -> ruang
  const roomsByToken = new Map(); // hash token ruang -> ruang
  const regu = buatRegu({ cfg, sha256, kodeDipakai: (kode) => rooms.has(kode) }); // ruang 2 lawan 2
  const kampung = buatKampung({ cfg, blokirDari: (id) => daftarBlokir(id),
    temanDari: async (id) => new Set((await store.listFriendships(id))
      .filter((f) => f.status === "accepted").map((f) => (f.aId === id ? f.bId : f.aId))),
    ruangMilik: (id) => {
      for (const r of rooms.values()) if (r.host.accountId === id && !r.guest && !r.closed && r.mode === "seru") return r.code;
      return null;
    } });
  const connsPerIp = new Map();
  let connsTotal = 0;
  const chatConns = new Set(); // {conn, accountId, username} chat global
  const chatHistory = []; // pesan global terakhir, hanya di memori
  const chatMessages = new Map(); // id -> pesan, untuk laporan, terbatas
  const chatState = new Map(); // accountId -> laju, pengulangan, pelanggaran
  const blockCache = new Map(); // accountId -> Set id yang diblokirnya
  const roomInvites = new Map(); // id -> undangan ruang, hanya di memori
  // Operasi ruang dan antrean cek-lalu-ubah dengan await di tengah
  // (cek blokir ke database): tanpa serial, dua gabung bersamaan bisa
  // sama sama lolos cek ruang kosong dan dua antre bisa mengambil
  // lawan yang sama. Satu antrean serial untuk semuanya.
  let antreRuang = Promise.resolve();
  const friendHistory = new Map(); // kunci pasangan -> pesan teman terakhir
  // Ranked dipisah per platform, aturan tetap IHSAN: PC hanya ketemu PC,
  // mobile hanya ketemu mobile. Antreannya dua, tidak pernah dicampur.
  // Ruang teman dan undang teman tetap boleh lintas platform.
  const rankedQueues = { pc: [], mobile: [] }; // [{accountId, username, platform, sejak}]
  const rankedMatches = new Map(); // accountId -> {code, roomToken, role, lawan, kedaluwarsa}
  // Dua mode online yang jelas berbeda, aturan tetap IHSAN 26 Des 2026.
  // Seru-seruan: santai, ruang kode, undang teman, cari lawan acak boleh
  // lintas platform, tanpa poin dan tanpa hukuman kalah.
  // Ranked: berjenjang, PC hanya ketemu PC, mobile hanya ketemu mobile,
  // poin per akun per platform. Antrean keduanya tidak pernah dicampur.
  const casualQueue = []; // satu antrean lintas platform
  const casualMatches = new Map();
  const rankedReports = new Map(); // code -> {platform, pemain:[id,id], laporan:Map, selesai}
  const casualReports = new Map(); // code -> laporan skor seru-seruan dua pemain

  function bumpFailure(key, max, windowMs) {
    const now = Date.now();
    let f = failures.get(key);
    if (!f || f.resetAt < now) f = { count: 0, resetAt: now + windowMs };
    f.count++;
    failures.set(key, f);
    return f.count > max;
  }
  function failureBlocked(key, max) {
    const f = failures.get(key);
    return !!f && f.resetAt >= Date.now() && f.count >= max;
  }
  function clearFailures(key) { failures.delete(key); }
  // Reservasi sinkron sebelum kerja async (scrypt): request paralel
  // tidak bisa semuanya lolos cek batas sebelum kegagalan tercatat.
  function reserveFailure(key, max, windowMs) {
    if (failureBlocked(key, max)) return false;
    bumpFailure(key, max, windowMs);
    return true;
  }
  function releaseFailure(key) {
    const f = failures.get(key);
    if (f && f.count > 0) f.count--;
  }
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

  async function sendCodeMail(account, kind) {
    const code = newCode();
    const expiresAt = Date.now() + cfg.codeTtlMs;
    const patch = kind === "verify"
      ? { verifyCodeHash: await hashPin(code), verifyExpiresAt: expiresAt }
      : { resetCodeHash: await hashPin(code), resetExpiresAt: expiresAt };
    await store.updateAccount(account.id, patch);
    const menit = Math.max(1, Math.round(cfg.codeTtlMs / 60000));
    const subject = kind === "verify"
      ? "Kode verifikasi email FUTSAL 27" : "Kode atur ulang PIN FUTSAL 27";
    const text = kind === "verify"
      ? `Halo ${account.username},\n\nKode verifikasi email akun FUTSAL 27 kamu: ${code}\nKode berlaku ${menit} menit dan hanya bisa dipakai sekali.\nBila kamu tidak mendaftar, abaikan surat ini.`
      : `Halo ${account.username},\n\nKode atur ulang PIN akun FUTSAL 27 kamu: ${code}\nKode berlaku ${menit} menit dan hanya bisa dipakai sekali.\nBila kamu tidak meminta ini, abaikan surat ini dan PIN kamu tidak berubah.`;
    try {
      return await mailer.send({ to: account.email, subject, text });
    } catch (e) {
      console.error("kirim surat gagal:", e.message);
      return false;
    }
  }
  async function checkCode(req, account, kind, code) {
    const key = kind + ":" + (account ? account.id : "tanpa-akun");
    if (!reserveFailure(key, cfg.codeMaxAttempts, cfg.loginWindowMs))
      return "blocked";
    if (!reserveFailure(ipKey(req) + ":" + kind, cfg.codeMaxAttempts * 4, cfg.loginWindowMs)) {
      releaseFailure(key);
      return "blocked";
    }
    const hash = account && (kind === "verify" ? account.verifyCodeHash : account.resetCodeHash);
    const expiresAt = account && (kind === "verify" ? account.verifyExpiresAt : account.resetExpiresAt);
    const ok = !!hash && expiresAt > Date.now() &&
      typeof code === "string" && /^[0-9]{6}$/.test(code) && (await verifyPin(code, hash));
    if (!ok) {
      const n = failures.get(key)?.count || 1;
      await sleep(Math.min(cfg.loginDelayMaxMs, cfg.loginDelayBaseMs * 2 ** (n - 1)));
      return "bad";
    }
    clearFailures(key);
    releaseFailure(ipKey(req) + ":" + kind);
    return "ok";
  }
  // Jatah surat dihitung per tujuan (email atau username yang diketik)
  // dan per alamat, ada akunnya atau tidak, supaya pemain bisa diberi
  // tahu sisa tunggunya tanpa membocorkan email mana yang terdaftar.
  // Hasilnya detik yang harus ditunggu, 0 berarti jatahnya sudah dipakai.
  function pesanSurat(req, kind, tujuan) {
    const kini = Date.now();
    const key = "resend:" + kind + ":" + sha256(tujuan).slice(0, 32);
    const ip = ipKey(req) + ":surat";
    const sisa = [[key, cfg.resendMax], [ip, cfg.suratMaxPerIp]]
      .map(([k, maks]) => (failureBlocked(k, maks) ? failures.get(k).resetAt - kini : 0));
    sisa.push((failures.get(key + ":last") || 0) + cfg.resendCooldownMs - kini);
    const tunggu = Math.max(0, ...sisa);
    if (tunggu > 0) return Math.ceil(tunggu / 1000);
    failures.set(key + ":last", kini);
    bumpFailure(key, cfg.resendMax, cfg.resendWindowMs);
    bumpFailure(ip, cfg.suratMaxPerIp, cfg.resendWindowMs);
    return 0;
  }
  // Surat yang gagal terkirim tidak menghabiskan jatah kirim ulang
  // dan tidak memasang jeda, supaya pemain bisa mencoba lagi.
  function lepasSurat(req, kind, tujuan) {
    const key = "resend:" + kind + ":" + sha256(tujuan).slice(0, 32);
    releaseFailure(key);
    failures.delete(key + ":last");
    releaseFailure(ipKey(req) + ":surat");
  }
  // Menunggu paling lama ms, sesudah itu memakai nilai lain. Pekerjaannya
  // sendiri tetap berjalan; aplikasi menyerah sesudah 15 detik.
  const palingLama = (kerja, ms, lain) => {
    let t;
    return Promise.race([kerja, new Promise((r) => { t = setTimeout(() => r(lain), ms); })])
      .finally(() => clearTimeout(t));
  };
  // Lupa PIN dan kirim ulang kode. surat: false berarti pengiriman
  // sedang bermasalah untuk semua orang, bukan soal email yang diketik.
  async function mintaKode(req, kind, tujuan, cariAkun) {
    const surat = await palingLama(mailer.siap ? mailer.siap() : Promise.resolve(true), 5000, false);
    const tunggu = tujuan ? pesanSurat(req, kind, tujuan) : 0;
    if (tunggu) return { ok: true, surat, tunggu };
    const account = tujuan ? await cariAkun() : null;
    if (account) {
      const terkirim = sendCodeMail(account, kind).then((ok) => {
        if (!ok) lepasSurat(req, kind, tujuan);
      });
      await palingLama(terkirim, 6000);
    }
    return { ok: true, surat };
  }

  // Alamat klien untuk batas per alamat. Di belakang proxy tepercaya,
  // X-Forwarded-For berbentuk "klaim klien, ..., alamat yang ditambah
  // proxy": entri paling kiri ditulis klien sendiri dan bisa
  // dipalsukan untuk melewati batas, jadi yang dibaca adalah entri
  // sejauh trustProxyHops dari kanan, yaitu alamat yang ditambahkan
  // proxy tepercaya terdekat (bawaan satu lompatan). Bentuk yang
  // bukan alamat IP tidak dipercaya dan jatuh ke alamat sambungan
  // langsung. Ini hanya sah bila port server tidak bisa dijangkau
  // langsung dari luar selain lewat proxy itu; keadaan produksi
  // Altare wajib diverifikasi sesudah deploy, tidak bisa dibuktikan
  // dari kode saja.
  function clientIp(req) {
    if (cfg.trustProxy && req.headers["x-forwarded-for"]) {
      const bagian = String(req.headers["x-forwarded-for"])
        .split(",").map((x) => x.trim()).filter(Boolean);
      const calon = bagian[bagian.length - cfg.trustProxyHops];
      if (calon && isIP(calon)) return calon;
    }
    return req.socket.remoteAddress || "?";
  }
  const ipKey = (req) => "ip:" + sha256(clientIp(req)).slice(0, 32);

  function send(res, status, obj) {
    const body = JSON.stringify(obj);
    res.writeHead(status, {
      "content-type": "application/json; charset=utf-8",
      "x-content-type-options": "nosniff",
      "cache-control": "no-store",
    });
    res.end(body);
  }
  const fail = (res, status, error, extra = {}) => send(res, status, { error, ...extra });

  function readBody(req, maxBytes) {
    // Badan yang sudah dibaca sebelum masuk antrean serial dipakai
    // ulang apa adanya; batas ukurannya sudah ditegakkan saat baca
    // pertama dengan batas yang sama atau lebih ketat.
    if (req._badanTersimpan !== undefined)
      return Promise.resolve(req._badanTersimpan);
    return new Promise((resolve, reject) => {
      let size = 0;
      const chunks = [];
      let tooLarge = false;
      req.on("data", (c) => {
        size += c.length;
        if (size > maxBytes) { tooLarge = true; return; } // buang sisanya, jawab 413 di akhir
        chunks.push(c);
      });
      req.on("end", () => {
        if (tooLarge) return reject(new Error("too_large"));
        try {
          const isi = chunks.length ? JSON.parse(Buffer.concat(chunks).toString("utf8")) : {};
          // Semua endpoint menerima objek JSON. null, daftar, dan nilai
          // primitif ditolak di sini supaya penangan tidak membaca
          // properti dari null dan menjawab 500.
          if (!isi || typeof isi !== "object" || Array.isArray(isi))
            return reject(new Error("bad_json"));
          req._badanTersimpan = isi;
          resolve(isi);
        } catch { reject(new Error("bad_json")); }
      });
      req.on("error", reject);
    });
  }

  // Platform melekat pada sesi akun yang masuk dan hanya platform sesi
  // itu yang diteruskan server. Klien tidak bisa mengklaim platform
  // orang lain karena tidak ada jalur yang menerima platform untuk
  // akun lain. Klaim platform diri sendiri pun tidak diterima mentah
  // bila perangkat dikenali dari User-Agent: peramban Windows yang
  // mengaku mobile tetap PC, Android yang mengaku PC tetap mobile,
  // jadi antrean ranked tidak bisa dimasuki platform sebelah hanya
  // dengan mengubah badan permintaan. Batas jujurnya: klien asli
  // Godot tidak menyebut sistem operasi di User-Agent, jadi di jalur
  // itu klaim klien masih dipakai; membuktikannya butuh atestasi
  // perangkat dari klien, bukan sesuatu yang bisa diputuskan server
  // sendiri.
  const platformSah = (v) => (v === "pc" ? "pc" : "mobile");
  // Sumber platform dinyatakan apa adanya: "user-agent" bila perangkat
  // dikenali server dari User-Agent, "klaim-klien" bila User-Agent
  // tidak menyebut sistem operasi (klien Godot) dan klaim klien yang
  // dipakai. Dua duanya bukan atestasi perangkat: User-Agent bisa
  // dipalsukan klien buatan sendiri, dan membuktikan platform butuh
  // atestasi dari sistem operasi atau layanan eksternal yang belum
  // ada. Yang bisa dilakukan server adalah konsistensi: riwayat
  // platform sesi per akun dicatat dan perubahannya di-flag untuk
  // admin, tanpa menghukum pemain yang sah punya PC dan HP.
  function platformDariPermintaan(req, klaim) {
    const ua = String(req?.headers?.["user-agent"] || "").toLowerCase();
    if (/android|iphone|ipad|ipod|windows phone|harmonyos|\bmobile\b/.test(ua))
      return { platform: "mobile", sumber: "user-agent" };
    if (/windows nt|macintosh|mac os x|x11|cros|\blinux\b/.test(ua))
      return { platform: "pc", sumber: "user-agent" };
    return { platform: platformSah(klaim), sumber: "klaim-klien" };
  }
  // Riwayat platform per akun satu baris fitur, dibatasi 20 sesi
  // terakhir. Perubahan platform dari sesi sebelumnya menulis baris
  // flag satu per akun (terbaru menimpa, jumlahnya dihitung) yang
  // tampil di ringkasan admin. Diserialkan supaya login paralel tidak
  // saling menimpa hitungan. Gagal mencatat tidak menggagalkan login.
  let antrePlatform = Promise.resolve();
  function catatPlatformSesi(accountId, plat, sumber) {
    const kerja = async () => {
      const kini = Date.now();
      const lama = await store.getFeature("platform_history", accountId);
      const dataLama = lama ? lama.data : null;
      const berubah = !!dataLama?.terakhir && dataLama.terakhir !== plat;
      const perubahan = (dataLama?.perubahan || 0) + (berubah ? 1 : 0);
      const riwayat = [...(dataLama?.riwayat || []),
        { platform: plat, pada: kini, sumber }].slice(-20);
      await store.putFeature({ kind: "platform_history", id: accountId,
        accountId, updatedAt: kini,
        data: { terakhir: plat, terakhirPada: kini, sumberTerakhir: sumber,
          perubahan, riwayat } });
      if (berubah) {
        const akun = await store.getAccountById(accountId);
        await store.putFeature({ kind: "platform_flag", id: accountId,
          accountId, updatedAt: kini,
          data: { username: akun ? akun.username : "",
            dari: dataLama.terakhir, ke: plat, pada: kini, sumber,
            jumlahPerubahan: perubahan } });
      }
      return berubah;
    };
    const jalan = antrePlatform.then(kerja);
    antrePlatform = jalan.catch(() => {});
    return jalan.catch((e) => {
      console.error("catat platform sesi gagal:", e.message);
      return false;
    });
  }
  async function newSession(accountId, platform, req) {
    const token = randomBytes(32).toString("base64url");
    const now = Date.now();
    const { platform: plat, sumber } = platformDariPermintaan(req, platform);
    await store.createSession({
      tokenHash: sha256(token), accountId, platform: plat,
      expiresAt: now + cfg.sessionTtlMs, createdAt: now,
    });
    const platformBerubah = await catatPlatformSesi(accountId, plat, sumber);
    return { sessionToken: token, expiresAt: now + cfg.sessionTtlMs,
      platform: plat, platformSumber: sumber, platformBerubah };
  }
  async function authAccount(req) {
    const h = req.headers.authorization || "";
    if (!h.startsWith("Bearer ")) return null;
    const token = h.slice(7).trim();
    if (!token || token.length > 200) return null;
    const s = await store.getSession(sha256(token));
    if (!s || s.expiresAt < Date.now()) return null;
    const account = await store.getAccountById(s.accountId);
    if (!account || account.disabled) return null;
    return { account, tokenHash: s.tokenHash, platform: platformSah(s.platform) };
  }

  // Pasangan antrean satu kode dibersihkan untuk dua sisi sekaligus.
  // Tanpa ini pihak yang ditinggal tetap membaca status berpasangan
  // ke ruang yang sudah mati sampai masa berlakunya habis.
  function hapusPasanganKode(code) {
    for (const m of [casualMatches, rankedMatches])
      for (const [id, v] of [...m]) if (v.code === code) m.delete(id);
  }
  function closeRoom(room, reason) {
    if (room.closed) return;
    room.closed = true;
    // Hasil seru-seruan hanya bisa dilaporkan selama ruang hidup,
    // jadi laporannya tidak perlu disimpan sesudah ruang tutup dan
    // kode yang sama dipakai ulang tidak mewarisi status lama.
    casualReports.delete(room.code);
    // Ranked yang tutup sebelum laga mulai tidak punya hasil sah:
    // laporannya ikut dibuang supaya pasangan yang batal tidak bisa
    // dilaporkan belakangan. Yang sudah mulai tetap disimpan, hasil
    // putus atau laporan dua pemain masih harus bisa diterapkan.
    if (room.mode === "ranked" && !room.mulai) rankedReports.delete(room.code);
    hapusPasanganKode(room.code);
    clearTimeout(room.timer);
    rooms.delete(room.code);
    for (const side of [room.host, room.guest]) {
      if (!side) continue;
      roomsByToken.delete(side.tokenHash);
      if (side.conn && !side.conn.closed) {
        try { side.conn.sendText(JSON.stringify({ type: reason })); } catch {}
        side.conn.close(1000, reason);
      }
    }
  }
  function armRoomTimer(room) {
    clearTimeout(room.timer);
    const deadline = room.guest ? room.pairedAt + cfg.roomMaxMs : room.createdAt + cfg.roomTtlMs;
    room.timer = setTimeout(() => {
      closeRoom(room, "room_expired");
      if (room.mode === "ranked" && room.mulai) putusRanked(room.code, null).catch(() => {});
    }, Math.max(0, deadline - Date.now()));
    room.timer.unref?.();
  }
  function accountInRoom(accountId) {
    for (const room of rooms.values())
      if (room.host.accountId === accountId || room.guest?.accountId === accountId) return room;
    return null;
  }
  // Sesi dicabut berarti kehadiran online akun itu berakhir: ruang laga
  // ditutup untuk dua sisi, antrean dan undangan ruang yang belum
  // dijawab dibersihkan, supaya token ruang lama tidak bisa dipakai
  // melanjutkan laga sesudah logout-all, ganti PIN, atau reset PIN.
  // Menutup semua ruang akun ini. Laga ranked yang sudah mulai dan
  // ditinggal lewat jalur mana pun (logout, ganti PIN, reset, hapus
  // akun, dinonaktifkan admin, buat atau gabung ruang lain) tetap
  // kalah seperti putus sambungan, supaya kekalahan tidak bisa
  // dihindari dengan keluar akun di tengah laga.
  async function tutupRuangAkun(accountId) {
    regu.keluarkan(accountId);
    for (const room of [...rooms.values()]) {
      if (room.host.accountId !== accountId && room.guest?.accountId !== accountId)
        continue;
      const lawan = room.host.accountId === accountId ? room.guest : room.host;
      const kalah = room.mode === "ranked" && room.mulai && lawan;
      closeRoom(room, "room_closed");
      if (kalah) await putusRanked(room.code, accountId).catch(() => {});
    }
  }
  function keluarkanDariAntrean(accountId) {
    for (const q of [casualQueue, rankedQueues.pc, rankedQueues.mobile]) {
      const sisa = q.filter((x) => x.accountId !== accountId);
      q.length = 0; q.push(...sisa);
    }
    casualMatches.delete(accountId);
    rankedMatches.delete(accountId);
    for (const [id, u] of [...roomInvites])
      if (u.fromId === accountId || u.toId === accountId) roomInvites.delete(id);
  }
  // Satu akun hanya boleh punya satu kehadiran online: menunggu di
  // satu antrean, berpasangan, atau berada di ruang. Antrean yang
  // sudah lewat masa berlaku tidak dihitung, jadi semua antrean
  // disegarkan dulu sebelum kehadiran akun diperiksa.
  function segarkanAntrean() {
    for (const q of [casualQueue, rankedQueues.pc, rankedQueues.mobile]) {
      const segar = q.filter((x) => Date.now() - x.sejak < cfg.antreTtlMs);
      q.length = 0; q.push(...segar);
    }
  }
  // Entri pasangan hanya sah bila ruangnya masih hidup dan akun ini
  // benar salah satu sisinya. Entri basi dibersihkan untuk dua sisi
  // supaya tidak ada yang memegang kode ruang mati.
  function pasanganHidup(pasangan, accountId) {
    const sudah = pasangan.get(accountId);
    if (!sudah) return null;
    const room = rooms.get(sudah.code);
    if (!room || (room.host.accountId !== accountId &&
        room.guest?.accountId !== accountId)) {
      hapusPasanganKode(sudah.code);
      return null;
    }
    return sudah.kedaluwarsa > Date.now() ? sudah : null;
  }
  // Laga yang hasilnya sudah tercatat selesai: ruangnya ditutup saat
  // pemain antre lagi, supaya ia bebas tanpa menunggu pasangan
  // kedaluwarsa dan tidak membawa ruang lama ke laga berikutnya.
  function tutupRuangSelesaiAkun(accountId) {
    for (const room of [...rooms.values()]) {
      if (room.host.accountId !== accountId && room.guest?.accountId !== accountId)
        continue;
      const selesai = room.mode === "ranked"
        ? rankedReports.get(room.code)?.selesai
        : casualReports.get(room.code)?.selesai;
      if (selesai) closeRoom(room, "room_closed");
    }
  }
  // Kehadiran selain menunggu di antrean yang sedang dimasuki:
  // menunggu di antrean lain (termasuk ranked platform sebelah),
  // berpasangan mode lain, atau berada di ruang mana pun.
  function kehadiranLain(accountId, antreanSendiri) {
    for (const q of [casualQueue, rankedQueues.pc, rankedQueues.mobile])
      if (q !== antreanSendiri && q.some((x) => x.accountId === accountId))
        return true;
    if (accountInRoom(accountId) || regu.milik(accountId)) return true;
    return !!(pasanganHidup(casualMatches, accountId) ||
      pasanganHidup(rankedMatches, accountId));
  }

  // ------------------------------------------------------------ chat
  async function daftarBlokir(accountId) {
    if (!blockCache.has(accountId))
      blockCache.set(accountId, new Set(await store.listBlocks(accountId)));
    return blockCache.get(accountId);
  }
  async function diblokirSalahSatu(a, b) {
    if (a === b) return false;
    return (await daftarBlokir(a)).has(b) || (await daftarBlokir(b)).has(a);
  }
  function tutupChatAkun(accountId) {
    kampung.keluarkan(accountId);
    for (const c of [...chatConns])
      if (c.accountId === accountId) c.conn.close(1008, "sesi berakhir");
  }
  async function bisukan(account, sampai) {
    account.mutedUntil = sampai;
    await store.updateAccount(account.id, { mutedUntil: sampai });
  }
  // Bisu bertahap aturan chat: 5 menit, 30 menit, 2 jam, 24 jam.
  // Hitungan luruh bila 30 hari tanpa bisu. Pelanggaran berat berulang
  // atau bisu kelima membatasi akun dari chat dan ranked 7 hari.
  async function bisuBertahap(account, kini, berat) {
    let muteCount = account.chatMuteCount || 0;
    let severeCount = account.chatSevereCount || 0;
    if (!account.chatLastMuteAt || kini - account.chatLastMuteAt > cfg.chatMuteDecayMs) {
      muteCount = 0;
      severeCount = 0;
    }
    muteCount++;
    if (berat) severeCount++;
    const lipat = [1, 6, 24, 288][Math.min(muteCount - 1, 3)];
    const sampai = kini + cfg.chatAutoMuteMs * lipat;
    const patch = { mutedUntil: sampai, chatMuteCount: muteCount,
      chatSevereCount: severeCount, chatLastMuteAt: kini };
    if (severeCount >= 2 || muteCount >= 5)
      patch.chatRestrictedUntil = kini + cfg.chatRestrictionMs;
    Object.assign(account, patch);
    await store.updateAccount(account.id, patch);
    return account.chatRestrictedUntil && account.chatRestrictedUntil > kini
      ? { type: "chat_dibatasi", sampai: account.chatRestrictedUntil }
      : { type: "chat_dibisukan", sampai };
  }
  // Satu pintu untuk chat global dan chat ruang: saringan, batas panjang,
  // laju, pengulangan, dan bisu otomatis sama di dua duanya. Pesan kena
  // saringan tidak diteruskan dan tidak disimpan; pengirim hanya menerima
  // pemberitahuan generik tanpa kata atau pola yang kena.
  // Klien lama (APK 1.0.8) tidak mengenal tipe penolakan baru dan
  // membuangnya diam diam, pesan hilang tanpa penjelasan. Klien baru
  // menandai auth dengan aturanChat, klien lama menerima tipe lama
  // yang dikenalnya supaya penolakan tetap tampil di layar.
  function hasilUntukKlien(hasil, dukungAturan) {
    if (dukungAturan) return hasil;
    if (hasil.type === "chat_aturan_belum_disetujui")
      return { type: "chat_ditahan", alasan: "aturan_belum_disetujui", versi: hasil.versi };
    if (hasil.type === "chat_dibatasi")
      return { type: "chat_dibisukan", sampai: hasil.sampai };
    return hasil;
  }
  async function prosesChat(account, teksMentah, ruang, platform) {
    const kini = Date.now();
    if (!account.emailVerified || account.disabled) return { type: "chat_ditahan" };
    // Persetujuan aturan tercatat per akun: belum menyetujui versi yang
    // berlaku berarti belum boleh menulis di chat mana pun.
    if ((account.chatRulesVersion || 0) < cfg.chatRulesVersion)
      return { type: "chat_aturan_belum_disetujui", versi: cfg.chatRulesVersion };
    if (account.chatRestrictedUntil && account.chatRestrictedUntil > kini)
      return { type: "chat_dibatasi", sampai: account.chatRestrictedUntil };
    if (account.mutedUntil && account.mutedUntil > kini)
      return { type: "chat_dibisukan", sampai: account.mutedUntil };
    const teks = typeof teksMentah === "string" ? teksMentah.trim() : "";
    let st = chatState.get(account.id);
    if (!st) {
      st = { lastAt: 0, window: [], lastKey: "", lastKeyAt: 0, strikes: [] };
      chatState.set(account.id, st);
    }
    const pelanggaran = async (berat = false) => {
      st.strikes = st.strikes.filter((t) => kini - t < cfg.chatStrikeWindowMs);
      // Pelanggaran berat langsung mencapai ambang bisu.
      for (let i = 0; i < (berat ? cfg.chatMuteStrikes : 1); i++) st.strikes.push(kini);
      if (st.strikes.length >= cfg.chatMuteStrikes) {
        st.strikes = [];
        return await bisuBertahap(account, kini, berat);
      }
      return null;
    };
    if (teks.length === 0 || teks.length > cfg.chatMaxChars)
      return (await pelanggaran()) || { type: "chat_ditahan" };
    const saring = saringChat(teks);
    if (!saring.ok)
      return (await pelanggaran(!!saring.berat)) || { type: "chat_ditahan" };
    const kunci = kunciUlang(teks);
    if (kunci !== "" && kunci === st.lastKey && kini - st.lastKeyAt < cfg.chatRepeatMs)
      return (await pelanggaran()) || { type: "chat_ditahan" };
    st.window = st.window.filter((t) => kini - t < 60 * 1000);
    if (kini - st.lastAt < cfg.chatMinIntervalMs || st.window.length >= cfg.chatMaxPerMinute) {
      const bisu = await pelanggaran();
      if (bisu) return bisu;
      const tunggu = Math.max(cfg.chatMinIntervalMs - (kini - st.lastAt), 1000);
      return { type: "chat_terlalu_cepat", tungguDetik: Math.ceil(tunggu / 1000) };
    }
    st.lastAt = kini;
    st.window.push(kini);
    st.lastKey = kunci;
    st.lastKeyAt = kini;
    const msg = {
      id: randomBytes(8).toString("hex"), accountId: account.id,
      username: account.username, platform: platformSah(platform), teks, waktu: kini, ruang,
    };
    chatMessages.set(msg.id, msg);
    while (chatMessages.size > cfg.chatMessageMapMax)
      chatMessages.delete(chatMessages.keys().next().value);
    if (ruang === "global") {
      chatHistory.push(msg);
      while (chatHistory.length > cfg.chatHistoryMax) chatHistory.shift();
    }
    return { type: "chat_terkirim", id: msg.id, msg };
  }
  const pesanPublik = (m) => ({
    type: "chat", id: m.id, username: m.username, platform: platformSah(m.platform), teks: m.teks,
    waktu: m.waktu, ruang: m.ruang,
  });
  async function siarkanChat(msg) {
    for (const c of [...chatConns]) {
      if (c.conn.closed) continue;
      // Blokir menyembunyikan dua arah: yang memblokir tidak melihat yang
      // diblokir, dan yang diblokir tidak melihat yang memblokir.
      if (await diblokirSalahSatu(c.accountId, msg.accountId)) continue;
      c.conn.sendText(JSON.stringify(pesanPublik(msg)));
    }
  }
  // ------------------------------------------------------------ teman
  const pasanganId = (a, b) => [a, b].sort();
  const kunciPasangan = (a, b) => pasanganId(a, b).join(":");
  const akunOnline = (accountId) => {
    for (const c of chatConns) if (c.accountId === accountId && !c.conn.closed) return true;
    return false;
  };
  const platformAkun = (accountId) => {
    for (const c of chatConns)
      if (c.accountId === accountId && !c.conn.closed) return platformSah(c.platform);
    return "";
  };
  function kirimKeAkun(accountId, obj) {
    for (const c of [...chatConns])
      if (c.accountId === accountId && !c.conn.closed)
        c.conn.sendText(JSON.stringify(obj));
  }
  async function hubunganTeman(a, b) {
    const f = await store.getFriendship(a, b);
    return f && f.status === "accepted" ? f : null;
  }
  async function daftarTemanPublik(account) {
    const teman = [], undanganMasuk = [], undanganKeluar = [];
    const hubungan = await store.listFriendships(account.id);
    const akunLain = new Map((await store.getAccountsByIds(
      hubungan.map((f) => f.aId === account.id ? f.bId : f.aId)))
      .map((a) => [a.id, a]));
    for (const f of hubungan) {
      const lainId = f.aId === account.id ? f.bId : f.aId;
      const lain = akunLain.get(lainId);
      if (!lain || lain.disabled) continue;
      if (f.status === "accepted")
        teman.push({ username: lain.username, online: akunOnline(lainId), platform: platformAkun(lainId) });
      else if (f.requestedBy === account.id)
        undanganKeluar.push({ username: lain.username });
      else
        undanganMasuk.push({ username: lain.username, platform: platformAkun(lainId) });
    }
    const urut = (x, y) => x.username.localeCompare(y.username);
    return { teman: teman.sort(urut), undanganMasuk: undanganMasuk.sort(urut),
      undanganKeluar: undanganKeluar.sort(urut) };
  }
  // Blokir dan putus teman memutus semuanya: hubungan, undangan ruang
  // yang belum dijawab, dan riwayat chat teman pasangan itu.
  function putusSisaHubungan(a, b) {
    friendHistory.delete(kunciPasangan(a, b));
    for (const [id, u] of [...roomInvites])
      if ((u.fromId === a && u.toId === b) || (u.fromId === b && u.toId === a))
        roomInvites.delete(id);
  }
  async function kabariStatusTeman(account, online, platform) {
    for (const f of await store.listFriendships(account.id)) {
      if (f.status !== "accepted") continue;
      const lainId = f.aId === account.id ? f.bId : f.aId;
      kirimKeAkun(lainId, { type: "teman_status", username: account.username, online, platform: platformSah(platform) });
    }
  }
  function adminSah(req) {
    if (!cfg.adminToken) return false;
    const h = req.headers.authorization || "";
    if (!h.startsWith("Bearer ")) return false;
    const diberi = Buffer.from(sha256(h.slice(7).trim()), "hex");
    const benar = Buffer.from(sha256(cfg.adminToken), "hex");
    return timingSafeEqual(diberi, benar);
  }

  // Lawan terlihat sebelum laga mulai: username dan platformnya, supaya
  // pemain stik di PC tidak disangka pemain sentuh. Crossplay ruang
  // teman tetap diizinkan, ini hanya penanda keadilan.
  const pairedMsg = (room, side) => {
    const lawan = room.host === side ? room.guest : room.host;
    return { type: "paired", mode: room.mode || "seru", role: room.host === side ? "host" : "guest",
      saya: { username: side.username || "", platform: platformSah(side.platform) },
      lawan: lawan ? { username: lawan.username || "", platform: platformSah(lawan.platform) } : null };
  };

  const tingkatRanked = (poin) => poin >= 1600 ? "Nusantara" : poin >= 1400 ? "Kota"
    : poin >= 1200 ? "Kecamatan" : poin >= 1050 ? "Kampung" : "Gang";
  async function profilRanked(accountId, platform) {
    const r = await store.getRanked(accountId, platform);
    const poin = r ? r.points : 1000;
    return { platform, poin, tingkat: tingkatRanked(poin),
      menang: r ? r.wins : 0, kalah: r ? r.losses : 0, seri: r ? r.draws : 0 };
  }
  // Poin ranked hanya berubah lewat fungsi ini, hanya untuk laga ranked
  // sesama platform yang hasilnya disepakati dua pemain atau putus
  // sesudah laga mulai. Laga seru-seruan tidak pernah menyentuhnya.
  async function terapkanHasilRanked(code, pemenangId) {
    // Serial dengan pembuatan snapshot musim: hasil yang masuk sesudah
    // musim selesai memicu snapshot dulu, baru poin live berubah, jadi
    // poin pasca-musim tidak pernah ikut snapshot musim yang berakhir.
    return kunciMusim(async () => {
      const info = rankedReports.get(code);
      if (!info || info.selesai) return false;
      info.selesai = true;
      try {
        await snapshotMusimBilaSelesai(store, tingkatRanked);
      } catch (e) {
        info.selesai = false;
        throw e;
      }
      try {
      const pemain = [];
      for (const id of info.pemain) {
        const a = await store.getAccountById(id);
        pemain.push({ id, username: a ? a.username : "", platform: info.platform });
      }
      // Batas lawan yang sama dihitung dari riwayat ranked pasangan
      // ini di platform yang sama dalam jendela bergulir. Riwayat lama
      // sebelum lawanId dicatat dikenali dari username lawan. Fungsi
      // ini serial lewat kunciMusim, jadi hitungan tidak balapan antar
      // hasil ranked dalam satu proses server.
      const sejak = Date.now() - cfg.rankedSameOpponentWindowMs;
      const riwayatPasangan = (await store.listFeaturesSince(
        "history", info.pemain[0], sejak)).filter((r) => r.data &&
        r.data.mode === "ranked" && r.data.platform === info.platform &&
        (r.data.lawanId === info.pemain[1] ||
          (!r.data.lawanId && r.data.lawan === pemain[1].username)));
      const poinDibatasi =
        riwayatPasangan.length >= cfg.rankedSameOpponentMaxMatches;
      const poinDelta = info.poinDelta || [];
      info.baris = info.baris || {};
      info.tercatat = info.tercatat || new Set();
      for (const id of info.pemain) {
        if (info.tercatat.has(id)) continue;
        if (info.baris[id]) {
          await store.putRanked(info.baris[id]);
          info.tercatat.add(id);
          continue;
        }
        const lama = await store.getRanked(id, info.platform);
        const row = lama || { accountId: id, platform: info.platform, points: 1000,
          wins: 0, losses: 0, draws: 0, updatedAt: Date.now() };
        // Menang, kalah, dan seri tetap tercatat apa adanya; yang
        // dibatasi hanya perubahan poinnya, simetris untuk dua pemain,
        // supaya tidak ada arah panen yang tersisa sesudah batas.
        if (pemenangId === null) row.draws++;
        else if (id === pemenangId) row.wins++;
        else row.losses++;
        if (poinDibatasi) poinDelta.push(0);
        else if (pemenangId === null) { row.points += 5; poinDelta.push(5); }
        else if (id === pemenangId) { row.points += 25; poinDelta.push(25); }
        else { const sebelum = row.points; row.points = Math.max(0, row.points - 20); poinDelta.push(row.points - sebelum); }
        row.updatedAt = Date.now();
        info.baris[id] = row;
        info.poinDelta = poinDelta;
        await store.putRanked(row);
        info.tercatat.add(id);
      }
      if (!info.riwayatTercatat) {
        await catatRiwayat(store, { code, mode: "ranked", pemain,
          skor: info.skor || null, pemenangId, poin: poinDelta, poinDibatasi,
          batasRiwayat: { maks: cfg.historyMaxPerAccount,
            retensiMs: cfg.historyRetentionMs } });
        info.riwayatTercatat = true;
      }
      return true;
      } catch (e) {
        // Kegagalan DB sesaat tidak mengunci hasil separuh: laporan
        // yang sama bisa diulang, pemain yang sudah tercatat dilewati.
        info.selesai = false;
        throw e;
      }
    });
  }
  // Ruang ranked berakhir sesudah laga mulai. pergiId pemain yang
  // keluar, null bila ruangnya habis waktu.
  //
  // Dulu yang keluar selalu kalah, dan laga yang hanya dilaporkan satu
  // pemain tidak pernah diputuskan. Akibatnya pemenang yang sudah
  // melapor lalu keluar duluan malah kalah bila laporan lawannya telat
  // atau sengaja tidak dikirim. Sekarang:
  // - belum ada laporan: yang keluar kalah (keluar di tengah laga)
  // - dua laporan berbeda: tidak ada poin sampai keduanya sepakat
  // - satu laporan: lawan diberi waktu melapor, lalu diputuskan
  async function putusRanked(code, pergiId) {
    const info = rankedReports.get(code);
    if (!info || info.selesai || info.batal || info.sengketa) return;
    if (pergiId && !info.pergi) info.pergi = pergiId;
    if (!info.laporan.size) {
      if (pergiId)
        await terapkanHasilRanked(code, info.pemain.find((id) => id !== pergiId));
      return;
    }
    if (info.tenggat) return;
    info.tenggat = setTimeout(() => {
      putusanSepihak(code).catch((e) => console.error("galat putusan ranked", e.message));
    }, cfg.rankedTungguLaporMs);
    info.tenggat.unref?.();
  }
  async function putusanSepihak(code) {
    const info = rankedReports.get(code);
    if (!info || info.selesai || info.batal || info.sengketa || info.laporan.size !== 1) return;
    const [[pelapor, lapor]] = [...info.laporan];
    const diam = info.pemain.find((id) => id !== pelapor);
    // Mengaku kalah selalu dipercaya. Mengaku menang atau seri dipercaya
    // bila yang diam sudah keluar, atau aplikasinya versi yang selalu
    // melapor (hasil atau lawan putus) sehingga diam berarti menolak.
    // Aplikasi lama yang diam bisa saja masih di tengah laga saat lawan
    // keluar, jadi laganya dibatalkan tanpa mengubah poin siapa pun.
    if (lapor.pemenangId === diam || info.pergi === diam || info.bisaPutus.has(diam)) {
      info.skor = lapor.skor;
      await terapkanHasilRanked(code, lapor.pemenangId);
    } else info.batal = true;
  }
  // Hasil seru-seruan dan ruang kode untuk riwayat: dua pemain wajib
  // melaporkan skor yang sama dari sudut masing-masing.
  async function laporanHasil(account, b) {
    const code = typeof b.code === "string" ? b.code : "";
    const room = rooms.get(code);
    const skorSaya = Number(b.skorSaya), skorLawan = Number(b.skorLawan);
    if (!room || !room.guest || room.mode === "ranked" ||
        ![room.host.accountId, room.guest.accountId].includes(account.id))
      return { ok: false, status: 404, error: "laga_tidak_ditemukan" };
    if (cfg.hasilMinMs > 0 && (!room.mulai || Date.now() - (room.mulaiPada || 0) < cfg.hasilMinMs))
      return { ok: false, status: 409, error: "laga_belum_selesai" };
    if (![skorSaya, skorLawan].every((n) => Number.isInteger(n) && n >= 0 && n <= 30))
      return { ok: false, status: 400, error: "skor_tidak_sah" };
    let info = casualReports.get(code);
    if (!info) {
      info = { pemain: [room.host, room.guest].map((x) => ({
        id: x.accountId, username: x.username, platform: x.platform })),
        laporan: new Map(), selesai: false };
      casualReports.set(code, info);
    }
    if (info.selesai) return { ok: true, status: "sudah_dicatat" };
    const idx = info.pemain.findIndex((x) => x.id === account.id);
    const skor = idx === 0 ? [skorSaya, skorLawan] : [skorLawan, skorSaya];
    info.laporan.set(account.id, skor);
    if (info.laporan.size < 2) return { ok: true, status: "menunggu_lawan" };
    const nilai = [...info.laporan.values()];
    if (nilai[0].join("-") !== nilai[1].join("-")) {
      info.laporan.clear();
      return { ok: false, status: 409, error: "hasil_beda" };
    }
    info.selesai = true;
    const pemenangId = skor[0] === skor[1] ? null : info.pemain[skor[0] > skor[1] ? 0 : 1].id;
    await catatRiwayat(store, { code, mode: "seru", pemain: info.pemain,
      skor, pemenangId, poin: [0, 0],
      batasRiwayat: { maks: cfg.historyMaxPerAccount,
        retensiMs: cfg.historyRetentionMs } });
    return { ok: true, status: "dicatat" };
  }
  // Timer snapshot musim: sekali saat server naik (musim bisa sudah
  // selesai selama server mati), lalu berkala. Idempoten dan serial
  // dengan perubahan poin ranked lewat kunciMusim, jadi tick yang
  // berulang atau bersamaan dengan hasil ranked aman.
  let timerSnapshotMusim = null;
  if (cfg.musimSnapshotIntervalMs > 0) {
    const cekSnapshotMusim = () => pastikanSnapshotMusim(store, tingkatRanked)
      .catch((e) => console.error("snapshot musim gagal:", e.message));
    cekSnapshotMusim();
    timerSnapshotMusim = setInterval(cekSnapshotMusim, cfg.musimSnapshotIntervalMs);
    timerSnapshotMusim.unref?.();
  }
  // Sapuan berkala peta memori: tanpa ini entri batas laju per
  // username atau alamat, keadaan chat, cache blokir, undangan ruang
  // kedaluwarsa, pasangan antrean, dan laporan ranked menumpuk
  // selamanya di proses yang hidup berbulan bulan.
  function sapuBerkala() {
    const kini = Date.now();
    for (const [k, v] of failures) {
      if (typeof v === "number") { if (kini - v > cfg.resendWindowMs) failures.delete(k); }
      else if (!v || v.resetAt < kini) failures.delete(k);
    }
    for (const [k, st] of chatState)
      if (kini - st.lastAt > 3600 * 1000 &&
          !st.strikes.some((t) => kini - t < cfg.chatStrikeWindowMs))
        chatState.delete(k);
    while (blockCache.size > 1000) blockCache.delete(blockCache.keys().next().value);
    while (friendHistory.size > 1000) friendHistory.delete(friendHistory.keys().next().value);
    for (const [k, v] of connsPerIp) if (!v) connsPerIp.delete(k);
    for (const [id, u] of roomInvites) if (u.expiresAt < kini) roomInvites.delete(id);
    for (const m of [casualMatches, rankedMatches])
      for (const [id, v] of m) if (v.kedaluwarsa < kini) m.delete(id);
    for (const [code, info] of rankedReports)
      if (kini - (info.dibuatPada || 0) > 3 * 3600 * 1000) rankedReports.delete(code);
  }
  let timerSapu = null;
  if (cfg.sweepIntervalMs > 0) {
    timerSapu = setInterval(sapuBerkala, cfg.sweepIntervalMs);
    timerSapu.unref?.();
  }
  const surat = buatSurat({ store, mailer, jedaMs: cfg.suratKabarJedaMs });
  const kotak = buatKotak({ mailer });
  const pemain = buatPemain({ store,
    online: () => new Set([...chatConns].map((c) => c.accountId)),
    kirimKode: (req, a) => (a.emailVerified ? mintaKode(req, "reset", a.email.toLowerCase(), async () => a)
      : mintaKode(req, "verify", a.username.toLowerCase(), async () => a)),
    keluarkan: async (id) => {
      await store.deleteSessionsForAccount(id);
      tutupChatAkun(id);
      await tutupRuangAkun(id);
      keluarkanDariAntrean(id);
    } });
  const konteksFitur = (account, auth) => ({ store, mailer, cfg,
    send: (...a) => { send(...a); return true; },
    fail: (...a) => { fail(...a); return true; }, readBody,
    account, auth, adminSah, profilRanked, tingkatRanked, validUsername, bersihUsername,
    akunGm: (a) => akunGm(cfg, a),
    pemainOnline: () => new Set([...chatConns].map((c) => c.accountId)).size,
    platformAkun, laporanHasil, failureBlocked, bumpFailure });

  async function handle(req, res) {
    let url;
    try { url = new URL(req.url, "http://x"); }
    catch { return fail(res, 400, "permintaan_tidak_sah"); }
    const path = url.pathname;
    const method = req.method;
    if (!req._serialRuang &&
        ((method === "POST" &&
          ["/v1/rooms", "/v1/rooms/join", "/v1/rooms/invite/respond",
           "/v1/regu", "/v1/regu/join",
           "/v1/casual/queue", "/v1/ranked/queue",
           // Teman dan blokir juga cek-lalu-ubah dengan await di
           // tengah: undangan paralel bisa menembus batas pending
           // penerima, dan blokir yang balapan dengan undangan bisa
           // meninggalkan pertemanan dengan akun yang diblokir.
           "/v1/friends/request", "/v1/friends/respond",
           "/v1/friends/remove", "/v1/chat/block",
           "/v1/chat/unblock"].includes(path)) ||
         (method === "PUT" && path === "/v1/save"))) {
      // Badan dibaca sebelum masuk antrean serial: pengirim body
      // lambat hanya menahan koneksinya sendiri, bukan antrean laga
      // dan save semua pemain lain.
      try {
        await readBody(req, path === "/v1/save" ? cfg.maxSaveBytes + 4096 : 4096);
      } catch (e) {
        return fail(res, e.message === "too_large" ? 413 : 400,
          e.message === "too_large" ? "terlalu_besar" : "json_tidak_sah");
      }
      req._serialRuang = true;
      const jalan = antreRuang.then(() => handle(req, res));
      antreRuang = jalan.catch(() => {});
      return jalan;
    }
    try {
      if (method === "GET" && path === "/healthz") {
        // Keadaan surat hanya dibaca, tidak ditunggu: pemeriksaan kesehatan harus cepat.
        mailer.siap?.().catch(() => {});
        return send(res, 200, { ok: true, gmTerkonfigurasi: (cfg.gmUsernames || []).length,
          surat: mailer.keadaan || "siap", kampung: kampung.jumlah(), mulai: MENYALA });
      }

      // Tautan berhenti dari surat kabar: cukup kunci acaknya, tanpa masuk akun.
      if (method === "POST" && path === "/v1/kabar/berhenti")
        return (await surat.berhenti((await readBody(req, 1024)).kunci))
          ? send(res, 200, { ok: true }) : fail(res, 404, "tautan_tidak_dikenal");

      if (method === "POST" && path === "/v1/auth/register") {
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const email = typeof b.email === "string" ? b.email.toLowerCase().trim() : "";
        if (!validUsername(username)) return fail(res, 400, "username_tidak_sah");
        if (!validEmail(email)) return fail(res, 400, "email_tidak_sah");
        if (!validPin(b.pin)) return fail(res, 400, "pin_tidak_sah");
        // Batas daftar per alamat dihitung untuk semua percobaan, supaya
        // jawaban bentrok tidak bisa dipakai memanen username atau email
        // yang terdaftar secara massal.
        if (failureBlocked(ipKey(req) + ":reg", cfg.registerMaxPerIp))
          return fail(res, 429, "terlalu_banyak_percobaan");
        bumpFailure(ipKey(req) + ":reg", cfg.registerMaxPerIp, cfg.registerWindowMs);
        // Akun belum terverifikasi yang sudah kedaluwarsa dibersihkan supaya
        // username dan emailnya bisa didaftarkan ulang oleh pemiliknya.
        for (const old of [await store.getAccountByUsername(username),
                           await store.getAccountByEmail(email)]) {
          if (old && !old.emailVerified && old.createdAt + cfg.pendingTtlMs < Date.now())
            await store.deleteAccount(old.id);
        }
        const cadangan = store.getFeature
          ? await store.getFeature("username_reserve", username.toLowerCase()) : null;
        if (cadangan && cadangan.data.sampai > Date.now())
          return fail(res, 409, "username_atau_email_sudah_dipakai");
        if (await store.getAccountByUsername(username))
          return fail(res, 409, "username_atau_email_sudah_dipakai");
        const account = {
          id: randomBytes(16).toString("hex"), username, email,
          emailVerified: false, pinHash: await hashPin(b.pin),
          verifyCodeHash: null, verifyExpiresAt: null,
          resetCodeHash: null, resetExpiresAt: null, createdAt: Date.now(),
          chatRulesVersion: 0, chatRulesAcceptedAt: null,
          chatMuteCount: 0, chatSevereCount: 0, chatLastMuteAt: null,
          chatRestrictedUntil: null,
        };
        if (!(await store.createAccount(account)))
          // Tidak menyebut username atau email yang bentrok.
          return fail(res, 409, "username_atau_email_sudah_dipakai");
        const mailSent = await sendCodeMail(account, "verify");
        // Belum aktif dan belum ada sesi sebelum kode di email dipakai.
        return send(res, 201, { username, emailVerified: false, mailSent: !!mailSent });
      }

      if (method === "POST" && path === "/v1/auth/verify") {
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const account = username ? await store.getAccountByUsername(username) : null;
        const result = await checkCode(req, account && !account.emailVerified ? account : null, "verify", b.code);
        if (result === "blocked") return fail(res, 429, "terlalu_banyak_percobaan");
        if (result !== "ok") return fail(res, 401, "kode_tidak_sah");
        if (account.disabled) {
          await store.updateAccount(account.id,
            { verifyCodeHash: null, verifyExpiresAt: null });
          return fail(res, 403, "akun_dinonaktifkan");
        }
        await store.updateAccount(account.id,
          { emailVerified: true, verifyCodeHash: null, verifyExpiresAt: null });
        return send(res, 200, { username: account.username, emailVerified: true, ...(akunGm(cfg, account) ? { gm: true, koin: KOIN_GM } : {}), ...(await newSession(account.id, b.platform, req)) });
      }

      if (method === "POST" && path === "/v1/auth/resend-verification") {
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        // Jawaban selalu sama, ada akunnya atau tidak.
        return send(res, 200, await mintaKode(req, "verify", username.toLowerCase(), async () => {
          const account = await store.getAccountByUsername(username);
          return account && !account.emailVerified ? account : null;
        }));
      }

      if (method === "POST" && path === "/v1/auth/forgot") {
        const b = await readBody(req, 4096);
        const email = typeof b.email === "string" ? b.email.toLowerCase().trim() : "";
        // Jawaban selalu sama, email terdaftar atau tidak. Akun yang belum
        // verifikasi juga dikirimi: dulu diam saja, padahal pemain yang lupa
        // PIN sebelum verifikasi jadi tidak bisa masuk lewat jalan mana pun.
        return send(res, 200, await mintaKode(req, "reset", validEmail(email) ? email : "",
          () => store.getAccountByEmail(email)));
      }

      if (method === "POST" && path === "/v1/auth/reset") {
        const b = await readBody(req, 4096);
        const email = typeof b.email === "string" ? b.email.toLowerCase().trim() : "";
        if (!validPin(b.newPin)) return fail(res, 400, "pin_tidak_sah");
        const account = validEmail(email) ? await store.getAccountByEmail(email) : null;
        const result = await checkCode(req, account, "reset", b.code);
        if (result === "blocked") return fail(res, 429, "terlalu_banyak_percobaan");
        if (result !== "ok") return fail(res, 401, "kode_tidak_sah");
        if (account.disabled) {
          await store.updateAccount(account.id,
            { resetCodeHash: null, resetExpiresAt: null });
          return fail(res, 403, "akun_dinonaktifkan");
        }
        await store.updateAccount(account.id, {
          pinHash: await hashPin(b.newPin), resetCodeHash: null, resetExpiresAt: null,
          // Kode dari surat membuktikan email ini memang miliknya.
          emailVerified: true, verifyCodeHash: null, verifyExpiresAt: null,
        });
        await store.deleteSessionsForAccount(account.id);
        tutupChatAkun(account.id);
        await tutupRuangAkun(account.id);
        keluarkanDariAntrean(account.id);
        clearFailures("acct:" + sha256(account.username.toLowerCase()).slice(0, 32));
        return send(res, 200, { username: account.username, ...(akunGm(cfg, account) ? { gm: true, koin: KOIN_GM } : {}), ...(await newSession(account.id, b.platform, req)) });
      }

      if (method === "POST" && path === "/v1/auth/login") {
        const b = await readBody(req, 4096);
        // Boleh diisi email. Dicarikan username-nya dulu supaya jatah
        // salah PIN tetap satu, tidak jadi dua kali lipat lewat email.
        const isian = bersihUsername(b.username);
        const lewatEmail = validEmail(isian) ? await store.getAccountByEmail(isian.toLowerCase()) : null;
        const username = lewatEmail ? lewatEmail.username : isian;
        // Pencarian akun tidak peka huruf besar kecil, jadi kunci
        // batas per akun wajib dinormalkan sama: tanpa ini variasi
        // huruf username yang sama mendapat jatah gagal baru terus.
        const acctKey = "acct:" + sha256(username.toLowerCase()).slice(0, 32);
        if (!reserveFailure(acctKey, cfg.loginMaxFailures, cfg.loginWindowMs))
          return fail(res, 429, "terlalu_banyak_percobaan");
        if (!reserveFailure(ipKey(req), cfg.loginMaxFailuresIp, cfg.loginWindowMs)) {
          releaseFailure(acctKey);
          return fail(res, 429, "terlalu_banyak_percobaan");
        }
        const account = username ? await store.getAccountByUsername(username) : null;
        const ok = typeof b.pin === "string" && (await verifyPin(b.pin, account?.pinHash));
        if (!account || !ok) {
          // Jeda bertambah sesudah gagal: 250, 500, 1000, 2000, maks 4000 ms.
          const n = failures.get(acctKey)?.count || 1;
          await sleep(Math.min(cfg.loginDelayMaxMs, cfg.loginDelayBaseMs * 2 ** (n - 1)));
          // Pesan sama untuk akun tidak ada dan PIN salah.
          return fail(res, 401, "username_atau_pin_salah");
        }
        clearFailures(acctKey);
        releaseFailure(ipKey(req));
        if (!account.emailVerified) {
          // Kuota email habis 1 Jan 2027 malam, kode verifikasi banyak
          // pendaftar tidak terkirim. Kesalahan server, jadi akun yang
          // dibuat sebelum batas ini boleh langsung masuk dan ditandai
          // terverifikasi. Pendaftar sesudahnya tetap wajib kode email.
          const batas = Number(process.env.VERIFIKASI_DIBEBASKAN_SEBELUM)
            || Date.parse("2027-01-02T00:00:00+07:00");
          if (account.createdAt >= batas)
            return fail(res, 403, "email_belum_terverifikasi");
          await store.updateAccount(account.id,
            { emailVerified: true, verifyCodeHash: null, verifyExpiresAt: null });
          account.emailVerified = true;
        }
        if (account.disabled) return fail(res, 403, "akun_dinonaktifkan");
        return send(res, 200, { username: account.username, ...(akunGm(cfg, account) ? { gm: true, koin: KOIN_GM } : {}), ...(await newSession(account.id, b.platform, req)) });
      }

      // Alat admin IHSAN: hanya dengan token admin dari variabel
      // lingkungan. Tanpa ADMIN_TOKEN endpoint ini tidak ada (404).
      // Token salah dijawab generik dan dibatasi percobaannya.
      if (path.startsWith("/v1/admin/")) {
        if (!cfg.adminToken) return fail(res, 404, "tidak_ditemukan");
        if (failureBlocked(ipKey(req) + ":admin", 10))
          return fail(res, 429, "terlalu_banyak_percobaan");
        if (!adminSah(req)) {
          bumpFailure(ipKey(req) + ":admin", 10, cfg.loginWindowMs);
          return fail(res, 401, "admin_tidak_sah");
        }
        if (path === "/v1/admin/game/surat" && (method === "GET" || method === "POST")) {
          if (method === "GET") return send(res, 200, await surat.keadaan());
          return send(res, ...(await surat.kelola(await readBody(req, 8192))));
        }
        if (path === "/v1/admin/game/kotak" && method === "POST")
          return send(res, ...(await kotak.kelola(await readBody(req, 96 * 1024))));
        if (path === "/v1/admin/game/akun" && method === "POST")
          return send(res, ...(await pemain.kelola(await readBody(req, 4096), req)));
        if (path.startsWith("/v1/admin/game/"))
          // Wajib await: tanpa itu galat penangan admin menjadi
          // penolakan promise tak tertangani dan proses server mati.
          return await tanganiFitur(konteksFitur(null, null), req, res, url);
        if (method === "GET" && path === "/v1/admin/reports") {
          await store.pruneReports(Date.now() - cfg.reportRetentionMs, cfg.reportMaxKeep);
          const reports = await store.listReports(100);
          const isi = [];
          const akunTerlapor = new Map((await store.getAccountsByIds(
            reports.map((r) => r.terlaporId))).map((a) => [a.id, a]));
          for (const r of reports) {
            const terlapor = akunTerlapor.get(r.terlaporId);
            isi.push({ id: r.id, usernameTerlapor: r.usernameTerlapor,
              usernamePelapor: r.usernamePelapor, teks: r.teks, ruang: r.ruang,
              waktuPesan: r.waktuPesan, waktuLapor: r.waktuLapor,
              dibisuSampai: terlapor?.mutedUntil || null });
          }
          return send(res, 200, { reports: isi });
        }
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const target = username ? await store.getAccountByUsername(username) : null;
        if (!target) return fail(res, 404, "akun_tidak_ditemukan");
        if (method === "POST" && path === "/v1/admin/mute") {
          const menit = Number.isInteger(b.menit) ? Math.min(Math.max(b.menit, 1), 10080) : 60;
          const sampai = Date.now() + menit * 60 * 1000;
          await store.updateAccount(target.id, { mutedUntil: sampai });
          return send(res, 200, { ok: true, username, mutedUntil: sampai });
        }
        if (method === "POST" && path === "/v1/admin/unmute") {
          await store.updateAccount(target.id,
            { mutedUntil: null, chatRestrictedUntil: null });
          return send(res, 200, { ok: true, username });
        }
        if (method === "POST" && path === "/v1/admin/disable") {
          await store.updateAccount(target.id, { disabled: true });
          await store.deleteSessionsForAccount(target.id);
          tutupChatAkun(target.id);
          await tutupRuangAkun(target.id);
          keluarkanDariAntrean(target.id);
          return send(res, 200, { ok: true, username, disabled: true });
        }
        if (method === "POST" && path === "/v1/admin/enable") {
          await store.updateAccount(target.id, { disabled: false });
          return send(res, 200, { ok: true, username, disabled: false });
        }
        return fail(res, 404, "tidak_ditemukan");
      }

      // Semua di bawah ini wajib masuk akun.
      const auth = await authAccount(req);
      if (!auth) return fail(res, 401, "belum_masuk");
      const { account } = auth;

      const hasilFitur = await tanganiFitur(konteksFitur(account, auth), req, res, url);
      if (hasilFitur !== null && hasilFitur !== undefined) return hasilFitur;

      if (method === "POST" && path === "/v1/auth/logout") {
        await store.deleteSession(auth.tokenHash);
        tutupChatAkun(account.id);
        await tutupRuangAkun(account.id);
        keluarkanDariAntrean(account.id);
        return send(res, 200, { ok: true });
      }
      if (method === "POST" && path === "/v1/auth/logout-all") {
        await store.deleteSessionsForAccount(account.id);
        tutupChatAkun(account.id);
        await tutupRuangAkun(account.id);
        keluarkanDariAntrean(account.id);
        return send(res, 200, { ok: true });
      }
      if (method === "POST" && path === "/v1/auth/change-pin") {
        const b = await readBody(req, 4096);
        if (!validPin(b.newPin)) return fail(res, 400, "pin_tidak_sah");
        const kunciPin = "pin:" + account.id;
        if (!reserveFailure(kunciPin, cfg.loginMaxFailures, cfg.loginWindowMs))
          return fail(res, 429, "terlalu_banyak_percobaan");
        const ok = typeof b.oldPin === "string" && (await verifyPin(b.oldPin, account.pinHash));
        if (!ok) return fail(res, 401, "pin_salah");
        clearFailures(kunciPin);
        await store.updateAccount(account.id, { pinHash: await hashPin(b.newPin) });
        await store.deleteSessionsExcept(account.id, auth.tokenHash);
        tutupChatAkun(account.id);
        await tutupRuangAkun(account.id);
        keluarkanDariAntrean(account.id);
        return send(res, 200, { ok: true });
      }
      if (method === "GET" && path === "/v1/me")
        return send(res, 200, { username: account.username, emailVerified: account.emailVerified, createdAt: account.createdAt, platform: auth.platform,
          ...(akunGm(cfg, account) ? { gm: true, koin: KOIN_GM } : {}),
          chatRulesVersion: cfg.chatRulesVersion,
          chatRulesAccepted: (account.chatRulesVersion || 0) >= cfg.chatRulesVersion });

      // Aturan chat docs/ATURAN-CHAT.md: persetujuan tercatat per akun.
      if (method === "GET" && path === "/v1/chat/rules")
        return send(res, 200, { version: cfg.chatRulesVersion,
          accepted: (account.chatRulesVersion || 0) >= cfg.chatRulesVersion,
          acceptedAt: account.chatRulesAcceptedAt || null });
      if (method === "POST" && path === "/v1/chat/rules/accept") {
        const b = await readBody(req, 4096);
        if (b.version !== cfg.chatRulesVersion)
          return fail(res, 409, "aturan_chat_berubah", { version: cfg.chatRulesVersion });
        const kini = Date.now();
        await store.updateAccount(account.id,
          { chatRulesVersion: cfg.chatRulesVersion, chatRulesAcceptedAt: kini });
        return send(res, 200, { ok: true, version: cfg.chatRulesVersion, acceptedAt: kini });
      }

      if (method === "GET" && path === "/v1/save") {
        let row = await store.getSave(account.id);
        const gm = akunGm(cfg, account);
        if (gm) {
          // Klien lama (1.1.1) belum kenal flag gm: ia hanya mengadopsi
          // koin server bila save server dimuat saat sinkron awal, dan
          // itu hanya terjadi bila versi server bergerak dari versi
          // dasar klien. Save kosong yang dijawab null membuat klien
          // mengunggah save lokal koin 0 terus, koin GM tidak pernah
          // turun ke HP. Karena itu save GM dimaterialisasi koin
          // penuh dan versinya dinaikkan pada tiap sinkron awal
          // (GET ini hanya dipanggil saat buka game/masuk, bukan
          // polling), klien lama pun memuat save berkoin 999999.
          const dasar = row && row.save && typeof row.save === "object"
            ? row.save : { versi: 2, level: 1, xp: 0 };
          const baru = await store.putSave(account.id, row ? row.version : 0,
            { ...dasar, koin: KOIN_GM }, Date.now());
          if (baru) row = baru;
        }
        if (!row) return send(res, 200, { version: 0, save: null, updatedAt: null,
          ...(gm ? { gm: true, koin: KOIN_GM } : {}) });
        const save = gm ? { ...row.save, koin: KOIN_GM } : row.save;
        return send(res, 200, { version: row.version, save, updatedAt: row.updatedAt,
          ...(gm ? { gm: true, koin: KOIN_GM } : {}) });
      }
      if (method === "PUT" && path === "/v1/save") {
        let b;
        try { b = await readBody(req, cfg.maxSaveBytes + 4096); }
        catch (e) { return fail(res, e.message === "too_large" ? 413 : 400, e.message === "too_large" ? "save_terlalu_besar" : "json_tidak_sah"); }
        if (!Number.isInteger(b.baseVersion) || b.baseVersion < 0)
          return fail(res, 400, "versi_dasar_tidak_sah");
        if (JSON.stringify(b.save || null).length > cfg.maxSaveBytes)
          return fail(res, 413, "save_terlalu_besar");
        const cur = await store.getSave(account.id);
        const curVersion = cur ? cur.version : 0;
        if (curVersion !== b.baseVersion)
          return fail(res, 409, "save_bentrok", { serverVersion: curVersion, serverUpdatedAt: cur?.updatedAt ?? null });
        const gm = akunGm(cfg, account);
        const koinAsli = b.save && typeof b.save === "object" &&
          !Array.isArray(b.save) ? b.save.koin : undefined;
        if (gm && b.save && typeof b.save === "object" && !Array.isArray(b.save))
          b.save = { ...b.save, koin: KOIN_GM };
        // GM pemilik bebas batas lonjakan: save servernya bisa masih
        // level 1 hasil materialisasi kosong, sedangkan save lokal
        // aslinya level 15; batas kenaikan XP/bintang/latihan pemain
        // biasa menolak unggahan itu 422 dan koin GM tidak pernah
        // turun. Bentuk save tetap divalidasi penuh.
        const kiniSave = Date.now();
        const barisJatah = !gm && cur?.save && store.getFeature
          ? await store.getFeature("save_jatah", account.id) : null;
        const batasSave = jatahSave(cfg, barisJatah?.data, kiniSave);
        const err = validateSave(b.save, gm
          ? { ...cfg, gmBebasBentuk: true,
              maxCoinFirstSave: KOIN_GM, maxCoinGainPerSave: KOIN_GM,
              maxXpGainPerSave: Number.MAX_SAFE_INTEGER,
              maxStarGainPerSave: Number.MAX_SAFE_INTEGER,
              maxTrainGainPerSave: Number.MAX_SAFE_INTEGER,
              maxJuaraGainPerSave: Number.MAX_SAFE_INTEGER,
              maxTingkatGainPerSave: Number.MAX_SAFE_INTEGER }
          : { ...cfg, ...batasSave }, cur?.save || null);
        if (err) return fail(res, 422, "save_tidak_sah", { detail: err });
        // Koleksi gacha dicatat server saat spin; save klien hanya
        // boleh menyebut isi yang benar sudah dimenangkan akun ini.
        if (!gm && Array.isArray(b.save.koleksi) && b.save.koleksi.length) {
          const gacha = store.getFeature
            ? await store.getFeature("gacha_state", account.id) : null;
          const milik = new Set(gacha?.data?.koleksi || []);
          if (b.save.koleksi.some((x) => !milik.has(x)))
            return fail(res, 422, "save_tidak_sah",
              { detail: "koleksi bukan milik akun" });
        }
        const naikKoin = gm || !cur?.save ? 0
          : Math.max(0, (b.save.koin || 0) - (cur.save.koin || 0));
        const row = await store.putSave(account.id, b.baseVersion, b.save, Date.now());
        if (!row) {
          const now = await store.getSave(account.id);
          return fail(res, 409, "save_bentrok", { serverVersion: now?.version ?? 0, serverUpdatedAt: now?.updatedAt ?? null });
        }
        if (gm && koinAsli !== KOIN_GM) {
          // Klien lama 1.1.1 belum kenal flag gm dan mengabaikan koin
          // pada jawaban PUT 200. Save lokal berprogres tinggi
          // (level 15) mengalahkan save GM server yang masih level 1
          // pada banding_progres karena koin kunci terakhir, lalu
          // klien mengunggah lokal koin 1194 dan layar tetap 1194
          // walau server menyimpan 999999. Gabungan progres lokal +
          // koin penuh barusan tersimpan utuh di atas; jawab bentrok
          // supaya klien lama mengambil GET, membandingkan lokal
          // melawan gabungan yang progresnya sama persis kecuali
          // koin 999999, dan memuat save server itu. Level, bintang,
          // tim, dan progres lain tidak berubah, hanya koin penuh.
          // Unggahan berikutnya yang sudah berkoin penuh lolos 200
          // biasa, jadi tidak ada putaran bentrok tanpa akhir.
          return fail(res, 409, "save_bentrok", {
            serverVersion: row.version, serverUpdatedAt: row.updatedAt,
            gm: true, koin: KOIN_GM });
        }
        // Jatah hanya dicatat sesudah kiriman benar tersimpan: kiriman
        // yang ditolak atau bentrok versi tidak menghabiskan jatah dan
        // tidak menggeser waktunya, jadi kiriman ulang pasti masuk.
        if (!gm && store.putFeature) {
          const sisa = cur?.save
            ? Math.max(0, batasSave.maxCoinGainPerSave - naikKoin) : cfg.maxCoinGainPerSave;
          await store.putFeature({ kind: "save_jatah", id: account.id,
            accountId: account.id, data: { pada: kiniSave, koin: sisa }, updatedAt: kiniSave });
        }
        return send(res, 200, { version: row.version, updatedAt: row.updatedAt,
          ...(gm ? { gm: true, koin: KOIN_GM } : {}) });
      }

      // Lapor pesan chat dan blokir pemain. Nama tampil hanya username;
      // email tidak pernah dikirim ke klien lain di jalur mana pun.
      if (method === "POST" && path === "/v1/chat/report") {
        const b = await readBody(req, 4096);
        const msg = typeof b.messageId === "string" ? chatMessages.get(b.messageId) : null;
        if (!msg) return fail(res, 404, "pesan_tidak_ditemukan");
        if (msg.accountId === account.id) return fail(res, 400, "tidak_bisa_lapor_sendiri");
        const kunci = "report:" + account.id;
        if (failureBlocked(kunci, cfg.reportMaxPerHour))
          return fail(res, 429, "terlalu_banyak_percobaan");
        bumpFailure(kunci, cfg.reportMaxPerHour, 3600 * 1000);
        const lama = await store.listReports(cfg.reportMaxKeep);
        if (!lama.some((r) => r.pelaporId === account.id && r.messageId === msg.id)) {
          await store.addReport({
            id: randomBytes(8).toString("hex"), pelaporId: account.id,
            terlaporId: msg.accountId, usernameTerlapor: msg.username,
            usernamePelapor: account.username, messageId: msg.id,
            teks: msg.teks, ruang: msg.ruang, waktuPesan: msg.waktu,
            waktuLapor: Date.now(),
          });
          await store.pruneReports(Date.now() - cfg.reportRetentionMs, cfg.reportMaxKeep);
        }
        return send(res, 200, { ok: true });
      }
      if (method === "GET" && path === "/v1/chat/blocks") {
        const ids = await daftarBlokir(account.id);
        const usernames = (await store.getAccountsByIds([...ids]))
          .map((a) => a.username);
        return send(res, 200, { blocked: usernames });
      }
      if (method === "POST" && (path === "/v1/chat/block" || path === "/v1/chat/unblock")) {
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const target = username ? await store.getAccountByUsername(username) : null;
        // Jawaban sama ada akunnya ada atau tidak, supaya blokir tidak
        // bisa dipakai memanen username terdaftar.
        if (target && target.id !== account.id) {
          if (path === "/v1/chat/block") {
            await store.addBlock(account.id, target.id);
            (await daftarBlokir(account.id)).add(target.id);
            // Blokir memutus pertemanan dan undangan dua arah. Pihak
            // lain hanya disuruh menyegarkan daftar, tanpa diberi tahu
            // bahwa dia diblokir.
            await store.deleteFriendship(account.id, target.id);
            putusSisaHubungan(account.id, target.id);
            kirimKeAkun(target.id, { type: "teman_berubah" });
          } else {
            await store.removeBlock(account.id, target.id);
            (await daftarBlokir(account.id)).delete(target.id);
          }
          kampung.blokirBerubah(account.id, target.id, await daftarBlokir(account.id));
        }
        return send(res, 200, { ok: true });
      }

      // Teman: tambah pakai username, undangan harus diterima dulu.
      // Yang tampil hanya username dan status online, email tidak pernah.
      if (method === "GET" && path === "/v1/friends")
        return send(res, 200, await daftarTemanPublik(account));
      if (method === "POST" && path === "/v1/friends/request") {
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const kunci = "friendreq:" + account.id;
        if (failureBlocked(kunci, cfg.friendRequestMaxPerHour))
          return fail(res, 429, "terlalu_banyak_percobaan");
        bumpFailure(kunci, cfg.friendRequestMaxPerHour, 3600 * 1000);
        const target = username ? await store.getAccountByUsername(username) : null;
        // Galat sama untuk username tidak ada, belum terverifikasi,
        // dinonaktifkan, dan memblokir atau diblokir: tidak membocorkan
        // mana yang terjadi.
        if (!target || target.id === account.id || !target.emailVerified || target.disabled ||
            (await diblokirSalahSatu(account.id, target.id)))
          return fail(res, 400, "tidak_bisa_undang");
        const lama = await store.getFriendship(account.id, target.id);
        if (lama && lama.status === "accepted")
          return send(res, 200, { ok: true, status: "teman" });
        if (lama && lama.requestedBy === account.id)
          return send(res, 200, { ok: true, status: "menunggu" });
        const semua = await store.listFriendships(account.id);
        if (semua.filter((f) => f.status === "accepted").length >= cfg.friendMax ||
            semua.filter((f) => f.status === "pending" && f.requestedBy === account.id).length >= cfg.friendPendingMax)
          return fail(res, 400, "tidak_bisa_undang");
        // Sisi penerima juga dibatasi: banyak akun tidak bisa
        // membanjiri satu pemain dengan undangan masuk, dan pemain
        // yang temannya sudah penuh tidak menerima undangan baru.
        const semuaTarget = await store.listFriendships(target.id);
        if (semuaTarget.filter((f) => f.status === "accepted").length >= cfg.friendMax ||
            semuaTarget.filter((f) => f.status === "pending" &&
              f.requestedBy !== target.id).length >= cfg.friendPendingMax)
          return fail(res, 400, "tidak_bisa_undang");
        const [aId, bId] = pasanganId(account.id, target.id);
        const kini = Date.now();
        if (lama) {
          // Dia sudah mengundangmu lebih dulu: undanganmu berarti terima.
          await store.putFriendship({ ...lama, status: "accepted", updatedAt: kini });
          kirimKeAkun(target.id, { type: "undangan_teman_dijawab", username: account.username, platform: auth.platform, terima: true });
          return send(res, 200, { ok: true, status: "teman" });
        }
        await store.putFriendship({ aId, bId, requestedBy: account.id,
          status: "pending", createdAt: kini, updatedAt: kini });
        kirimKeAkun(target.id, { type: "undangan_teman", dari: account.username, platform: auth.platform });
        return send(res, 200, { ok: true, status: "menunggu" });
      }
      if (method === "POST" && path === "/v1/friends/respond") {
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const target = username ? await store.getAccountByUsername(username) : null;
        const lama = target ? await store.getFriendship(account.id, target.id) : null;
        if (!target || !lama || lama.status !== "pending" || lama.requestedBy !== target.id)
          return fail(res, 404, "undangan_tidak_ditemukan");
        if (b.terima === true) {
          for (const id of [account.id, target.id]) {
            const daftar = await store.listFriendships(id);
            if (daftar.filter((f) => f.status === "accepted").length >= cfg.friendMax)
              return fail(res, 409, "teman_penuh");
          }
          await store.putFriendship({ ...lama, status: "accepted", updatedAt: Date.now() });
        }
        else {
          await store.deleteFriendship(account.id, target.id);
          putusSisaHubungan(account.id, target.id);
        }
        kirimKeAkun(target.id, { type: "undangan_teman_dijawab",
          username: account.username, platform: auth.platform, terima: b.terima === true });
        return send(res, 200, { ok: true });
      }
      if (method === "POST" && path === "/v1/friends/remove") {
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const target = username ? await store.getAccountByUsername(username) : null;
        if (target && target.id !== account.id) {
          await store.deleteFriendship(account.id, target.id);
          putusSisaHubungan(account.id, target.id);
          kirimKeAkun(target.id, { type: "teman_berubah" });
        }
        return send(res, 200, { ok: true });
      }

      // Undang teman online ke ruang kode milikmu. Kode ruang tidak ikut
      // di pemberitahuan; kode hanya diberikan server sesudah undangan
      // diterima, lalu gabung berjalan lewat jalur kode yang sama.
      if (method === "POST" && path === "/v1/rooms/invite") {
        const kunciUndang = "roominvite:" + account.id;
        if (failureBlocked(kunciUndang, 30))
          return fail(res, 429, "terlalu_banyak_percobaan");
        bumpFailure(kunciUndang, 30, 3600 * 1000);
        const b = await readBody(req, 4096);
        const username = bersihUsername(b.username);
        const target = username ? await store.getAccountByUsername(username) : null;
        if (!target || !(await hubunganTeman(account.id, target.id)) ||
            (await diblokirSalahSatu(account.id, target.id)))
          return fail(res, 403, "bukan_teman");
        const code = typeof b.code === "string" ? b.code : "";
        const room = /^[0-9]{6}$/.test(code) ? rooms.get(code) : null;
        if (!room || room.host.accountId !== account.id ||
            room.createdAt + cfg.roomTtlMs < Date.now())
          return fail(res, 404, "kode_tidak_ditemukan");
        if (room.guest) return fail(res, 409, "ruang_penuh");
        if (!akunOnline(target.id)) return fail(res, 409, "teman_tidak_online");
        for (const [id, u] of [...roomInvites])
          if (u.fromId === account.id && u.toId === target.id) roomInvites.delete(id);
        const undangan = { id: randomBytes(8).toString("hex"), fromId: account.id,
          fromUsername: account.username, fromPlatform: auth.platform, toId: target.id, code,
          expiresAt: Date.now() + cfg.roomInviteTtlMs };
        roomInvites.set(undangan.id, undangan);
        kirimKeAkun(target.id, { type: "undangan_ruang", id: undangan.id,
          dari: account.username, platform: undangan.fromPlatform, kedaluwarsa: undangan.expiresAt });
        return send(res, 200, { ok: true, id: undangan.id, kedaluwarsa: undangan.expiresAt });
      }
      if (method === "POST" && path === "/v1/rooms/invite/respond") {
        const b = await readBody(req, 4096);
        const undangan = typeof b.id === "string" ? roomInvites.get(b.id) : null;
        if (!undangan || undangan.toId !== account.id || undangan.expiresAt < Date.now()) {
          if (undangan && undangan.expiresAt < Date.now()) roomInvites.delete(undangan.id);
          return fail(res, 404, "undangan_kedaluwarsa");
        }
        roomInvites.delete(undangan.id);
        kirimKeAkun(undangan.fromId, { type: "undangan_ruang_dijawab",
          username: account.username, platform: auth.platform, terima: b.terima === true });
        if (b.terima !== true) return send(res, 200, { ok: true });
        const room = rooms.get(undangan.code);
        if (!room || room.guest || room.host.accountId !== undangan.fromId ||
            room.createdAt + cfg.roomTtlMs < Date.now() ||
            !(await hubunganTeman(account.id, undangan.fromId)) ||
            (await diblokirSalahSatu(account.id, undangan.fromId)))
          return fail(res, 404, "kode_tidak_ditemukan");
        return send(res, 200, { ok: true, code: undangan.code });
      }

      // Dua mode, dua antrean yang tidak pernah dicampur.
      // Seru-seruan (/v1/casual/queue): cari lawan acak santai, boleh
      // lintas platform PC dan mobile, tanpa poin peringkat.
      // Ranked (/v1/ranked/queue): platform diambil dari sesi, bukan
      // badan permintaan, pasangan hanya dari antrean platform sama.
      const modeAntre = path === "/v1/casual/queue" ? "seru"
        : path === "/v1/ranked/queue" ? "ranked" : null;
      if (modeAntre && (method === "POST" || method === "GET")) {
        const plat = auth.platform;
        const antrean = modeAntre === "seru" ? casualQueue : rankedQueues[plat];
        const pasangan = modeAntre === "seru" ? casualMatches : rankedMatches;
        segarkanAntrean();
        if (method === "GET") {
          const sudah = pasanganHidup(pasangan, account.id);
          if (sudah)
            return send(res, 200, { ok: true, status: "berpasangan", mode: modeAntre, platform: plat, ...sudah });
          const menunggu = antrean.some((q) => q.accountId === account.id);
          return send(res, 200, { ok: true, status: menunggu ? "menunggu" : "keluar",
            mode: modeAntre, platform: plat, antre: antrean.length });
        }
        const b = await readBody(req, 4096);
        if (b.action === "leave") {
          const sisa = antrean.filter((q) => q.accountId !== account.id);
          antrean.length = 0; antrean.push(...sisa);
          // Leave sesudah berpasangan membatalkan pasangan itu untuk
          // dua sisi, bukan hanya menghapus entri menunggu yang memang
          // sudah tidak ada. Sebelum laga mulai tidak ada hukuman
          // poin, sama seperti putus sebelum dua sisi tersambung.
          // Sesudah ranked mulai yang keluar kalah, sama seperti bye
          // dan putus sambungan, supaya kekalahan tidak bisa
          // dihindari lewat leave. Ruang mode lain tidak disentuh.
          const room = [...rooms.values()].find((r) => r.guest &&
            r.mode === modeAntre &&
            (r.host.accountId === account.id || r.guest.accountId === account.id));
          if (room) {
            const kalah = room.mode === "ranked" && room.mulai;
            closeRoom(room, "room_closed");
            if (kalah)
              await putusRanked(room.code, account.id).catch(() => {});
          } else {
            const sudah = pasangan.get(account.id);
            if (sudah) hapusPasanganKode(sudah.code);
          }
          return send(res, 200, { ok: true, status: "keluar", mode: modeAntre, platform: plat });
        }
        // Pelanggaran berat chat membatasi ranked juga. Seru-seruan
        // tetap boleh, chatnya yang tertutup selama masa pembatasan.
        if (modeAntre === "ranked" && account.chatRestrictedUntil &&
            account.chatRestrictedUntil > Date.now())
          return fail(res, 403, "ranked_dibatasi", { sampai: account.chatRestrictedUntil });
        // Ruang laga yang hasilnya sudah tercatat ditutup dulu,
        // supaya antre lagi sesudah laga selesai tetap bebas.
        tutupRuangSelesaiAkun(account.id);
        const sudah = pasanganHidup(pasangan, account.id);
        if (sudah)
          return send(res, 200, { ok: true, status: "berpasangan", mode: modeAntre, platform: plat, ...sudah });
        // Satu kehadiran dalam satu waktu: menunggu di mode lain,
        // berpasangan, atau berada di ruang (termasuk ruang kode dan
        // laga yang belum mulai) menolak antre baru, bukan membuat
        // kehadiran kedua yang menelantarkan yang pertama. Pemain
        // keluar dulu dari kehadiran lamanya lewat leave.
        if (kehadiranLain(account.id, antrean))
          return fail(res, 409, "laga_berjalan");
        if (antrean.some((q) => q.accountId === account.id))
          return send(res, 200, { ok: true, status: "menunggu", mode: modeAntre, platform: plat,
            antre: antrean.length });
        let lawan = null;
        for (const q of antrean) {
          if (q.accountId === account.id) continue;
          if (modeAntre === "ranked" && q.platform !== plat) continue;
          // Calon yang ternyata sudah berada di ruang tidak diambil,
          // supaya satu akun tidak berpasangan dua kali.
          if (accountInRoom(q.accountId)) continue;
          if (await diblokirSalahSatu(account.id, q.accountId)) continue;
          lawan = q;
          break;
        }
        if (!lawan) {
          antrean.push({ accountId: account.id, username: account.username,
            platform: plat, sejak: Date.now() });
          return send(res, 200, { ok: true, status: "menunggu", mode: modeAntre, platform: plat,
            antre: antrean.length });
        }
        const sisa = antrean.filter((q) => q.accountId !== lawan.accountId);
        antrean.length = 0; antrean.push(...sisa);
        let code;
        do { code = String(randomInt(0, 1_000_000)).padStart(6, "0"); } while (rooms.has(code) || regu.ada(code));
        const tokenTuan = randomBytes(32).toString("base64url");
        const tokenTamu = randomBytes(32).toString("base64url");
        const room = {
          code, mode: modeAntre, createdAt: Date.now(), pairedAt: Date.now(),
          closed: false, timer: null, mulai: false,
          host: { accountId: lawan.accountId, username: lawan.username, platform: lawan.platform,
            tokenHash: sha256(tokenTuan), conn: null },
          guest: { accountId: account.id, username: account.username, platform: plat,
            tokenHash: sha256(tokenTamu), conn: null },
        };
        rooms.set(code, room);
        roomsByToken.set(room.host.tokenHash, room);
        roomsByToken.set(room.guest.tokenHash, room);
        armRoomTimer(room);
        if (modeAntre === "ranked")
          rankedReports.set(code, { platform: plat, dibuatPada: Date.now(),
            pemain: [lawan.accountId, account.id], laporan: new Map(), selesai: false,
            mulaiPada: 0, bisaPutus: new Set(), sengketa: false, batal: false });
        const kedaluwarsa = Date.now() + cfg.roomTtlMs;
        pasangan.set(lawan.accountId, { code, roomToken: tokenTuan, role: "host",
          lawan: { username: account.username, platform: plat }, kedaluwarsa });
        const milikku = { code, roomToken: tokenTamu, role: "guest",
          lawan: { username: lawan.username, platform: lawan.platform }, kedaluwarsa };
        pasangan.set(account.id, milikku);
        return send(res, 200, { ok: true, status: "berpasangan", mode: modeAntre, platform: plat, ...milikku });
      }
      if (method === "GET" && path === "/v1/ranked/me")
        return send(res, 200, { ok: true, ...(await profilRanked(account.id, auth.platform)) });
      // Papan peringkat ranked, terpisah per platform karena ranked
      // sesama platform. Hanya akun email terverifikasi yang sudah
      // pernah main ranked; yang tampil username, platform, poin,
      // tingkat, menang, kalah, seri. Email tidak pernah tampil.
      // Peringkatku selalu dikirim walau di luar 50 besar papan itu.
      if (method === "GET" && path === "/v1/ranked/leaderboard") {
        const plat = url.searchParams.get("platform") === "pc" ? "pc"
          : url.searchParams.get("platform") === "mobile" ? "mobile" : auth.platform;
        const baris = [];
        for (const r of await store.listRankedAccounts(plat)) {
          if (!r.emailVerified || r.disabled) continue;
          baris.push({ accountId: r.accountId, username: r.username, platform: plat,
            poin: r.points, tingkat: tingkatRanked(r.points),
            menang: r.wins, kalah: r.losses, seri: r.draws });
        }
        baris.sort((x, y) => y.poin - x.poin || y.menang - x.menang
          || x.kalah - y.kalah || x.username.localeCompare(y.username));
        const papan = baris.slice(0, 50).map((r, i) =>
          ({ peringkat: i + 1, username: r.username, platform: r.platform,
            poin: r.poin, tingkat: r.tingkat, menang: r.menang,
            kalah: r.kalah, seri: r.seri, saya: r.accountId === account.id }));
        const idx = baris.findIndex((r) => r.accountId === account.id);
        const profil = await profilRanked(account.id, plat);
        const saya = idx >= 0
          ? { peringkat: idx + 1, username: account.username, ...profil, saya: true }
          : { peringkat: null, username: account.username, ...profil, saya: true };
        return send(res, 200, { ok: true, platform: plat, papan, saya });
      }
      // Hasil ranked: dua pemain wajib melaporkan pemenang dan skor
      // yang sama, baru poin berubah sekali. Laporan beda tidak
      // mengubah apa pun.
      if (method === "POST" && path === "/v1/ranked/result") {
        const b = await readBody(req, 4096);
        const info = typeof b.code === "string" ? rankedReports.get(b.code) : null;
        if (!info || !info.pemain.includes(account.id) || info.platform !== auth.platform)
          return fail(res, 404, "laga_ranked_tidak_ditemukan");
        if (info.selesai)
          return send(res, 200, { ok: true, status: "sudah_dicatat",
            ...(await profilRanked(account.id, auth.platform)) });
        if (info.batal)
          return send(res, 200, { ok: true, status: "dibatalkan",
            ...(await profilRanked(account.id, auth.platform)) });
        // Lawan keluar di tengah laga. Bila lawan itu mengirim laporan
        // seolah laganya selesai, dua cerita ini bertentangan dan laganya
        // batal tanpa poin; bila tidak, kekalahannya sudah diterapkan
        // saat ia keluar.
        if (b.lawanPutus === true) {
          if (!info.pergi || info.pergi === account.id || info.laporan.has(account.id))
            return fail(res, 409, "lawan_belum_keluar");
          info.batal = true;
          return send(res, 200, { ok: true, status: "dibatalkan",
            ...(await profilRanked(account.id, auth.platform)) });
        }
        // Waktu mulai dibaca dari catatan laga, bukan ruangnya: laporan
        // yang datang sesaat sesudah ruang ditutup tetap diterima.
        if (cfg.hasilMinMs > 0 && (!info.mulaiPada ||
            Date.now() - info.mulaiPada < cfg.hasilMinMs))
          return fail(res, 409, "laga_belum_selesai");
        const pemenangNama = bersihUsername(b.pemenang);
        let pemenangId = null;
        if (pemenangNama === "seri") {
          // Username seri sah. Skor tidak sama berarti pemenangnya
          // pemain bernama seri, bukan hasil seri.
          for (const id of info.pemain) {
            const a = await store.getAccountById(id);
            if (a && a.username.toLowerCase() === "seri") pemenangId = id;
          }
        } else {
          for (const id of info.pemain) {
            const a = await store.getAccountById(id);
            if (a && a.username.toLowerCase() === pemenangNama.toLowerCase()) pemenangId = id;
          }
          if (!pemenangId) return fail(res, 400, "pemenang_tidak_sah");
        }
        const skorSaya = Number(b.skorSaya), skorLawan = Number(b.skorLawan);
        if (![skorSaya, skorLawan].every((n) => Number.isInteger(n) && n >= 0 && n <= 30))
          return fail(res, 400, "skor_tidak_sah");
        const pemenangSkor = skorSaya === skorLawan ? null
          : skorSaya > skorLawan ? account.id
          : info.pemain.find((id) => id !== account.id);
        if (pemenangNama === "seri" && pemenangSkor === null) pemenangId = null;
        if (pemenangSkor !== pemenangId) return fail(res, 400, "skor_tidak_sesuai");
        const idx = info.pemain.indexOf(account.id);
        const skor = idx === 0 ? [skorSaya, skorLawan] : [skorLawan, skorSaya];
        info.laporan.set(account.id, { pemenangId, skor });
        const nilai = [...info.laporan.values()];
        if (info.laporan.size < 2)
          return send(res, 200, { ok: true, status: "menunggu_lawan" });
        // Pemenang dan skornya wajib sama sama disepakati, seperti
        // hasil seru-seruan: skor yang beda tidak boleh dicatat dari
        // angka pelapor terakhir, karena skor itu masuk riwayat,
        // statistik gol, misi, dan progres event.
        if (nilai[0].pemenangId !== nilai[1].pemenangId ||
            nilai[0].skor.join("-") !== nilai[1].skor.join("-")) {
          info.laporan.clear();
          info.sengketa = true;
          return fail(res, 409, "hasil_beda");
        }
        info.skor = nilai[0].skor;
        await terapkanHasilRanked(b.code, nilai[0].pemenangId);
        return send(res, 200, { ok: true, status: "dicatat",
          ...(await profilRanked(account.id, auth.platform)) });
      }

      if (method === "POST" && path === "/v1/rooms") {
        if (rooms.size >= cfg.maxRooms) return fail(res, 503, "ruang_penuh");
        // Pindah ke ruang kode mengakhiri kehadiran lama: entri
        // menunggu dan pasangan antrean dibersihkan, ruang lama
        // ditutup untuk dua sisi (ranked yang sudah mulai tetap
        // kalah lewat tutupRuangAkun).
        keluarkanDariAntrean(account.id);
        await tutupRuangAkun(account.id);
        let code;
        do { code = String(randomInt(0, 1_000_000)).padStart(6, "0"); } while (rooms.has(code) || regu.ada(code));
        const roomToken = randomBytes(32).toString("base64url");
        const room = {
          code, mode: "seru", createdAt: Date.now(), pairedAt: null, closed: false, timer: null, mulai: false,
          host: { accountId: account.id, username: account.username, platform: auth.platform, tokenHash: sha256(roomToken), conn: null },
          guest: null,
        };
        rooms.set(code, room);
        roomsByToken.set(room.host.tokenHash, room);
        armRoomTimer(room);
        return send(res, 201, { code, roomToken, role: "host", platform: auth.platform, expiresAt: room.createdAt + cfg.roomTtlMs });
      }

      if (method === "POST" && path === "/v1/rooms/join") {
        const b = await readBody(req, 4096);
        const joinKey = "join:" + account.id;
        if (failureBlocked(joinKey, cfg.joinMaxFailures) ||
            failureBlocked(ipKey(req) + ":join", cfg.joinMaxFailures * 2))
          return fail(res, 429, "terlalu_banyak_percobaan");
        const code = typeof b.code === "string" ? b.code : "";
        // Kode ruang 2 lawan 2 lewat kolom yang sama: game pindah ke pintunya.
        if (regu.ada(code)) return fail(res, 409, "ruang_regu");
        const room = /^[0-9]{6}$/.test(code) ? rooms.get(code) : null;
        // Kode salah, kedaluwarsa, sudah berpasangan, dan ruang sendiri
        // semuanya dijawab sama supaya kode tidak bisa ditebak dari galat.
        if (!room || room.guest || room.host.accountId === account.id ||
            room.createdAt + cfg.roomTtlMs < Date.now() ||
            (room && await diblokirSalahSatu(room.host.accountId, account.id))) {
          bumpFailure(joinKey, cfg.joinMaxFailures, cfg.loginWindowMs);
          bumpFailure(ipKey(req) + ":join", cfg.joinMaxFailures * 2, cfg.loginWindowMs);
          return fail(res, 404, "kode_tidak_ditemukan");
        }
        // Sama seperti buat ruang: gabung ruang kode mengakhiri
        // antrean dan pasangan lama akun ini secara bersih.
        keluarkanDariAntrean(account.id);
        await tutupRuangAkun(account.id);
        const roomToken = randomBytes(32).toString("base64url");
        room.guest = { accountId: account.id, username: account.username, platform: auth.platform, tokenHash: sha256(roomToken), conn: null };
        room.pairedAt = Date.now();
        roomsByToken.set(room.guest.tokenHash, room);
        armRoomTimer(room);
        for (const side of [room.host, room.guest])
          if (side.conn && !side.conn.closed)
            side.conn.sendText(JSON.stringify(pairedMsg(room, side)));
        return send(res, 200, { roomToken, role: "guest", platform: auth.platform,
          lawan: { username: room.host.username, platform: room.host.platform } });
      }

      // Ruang 2 lawan 2, lihat regu.js. Versi laga dititipkan pembuatnya
      // supaya game yang beda versi ditolak sebelum duduk.
      if (method === "POST" && path === "/v1/regu") {
        const b = await readBody(req, 4096);
        if (!Number.isInteger(b.versi) || b.versi < 0 || b.versi > 9999) return fail(res, 400, "versi_tidak_sah");
        if (rooms.size + regu.jumlah() >= cfg.maxRooms) return fail(res, 503, "ruang_penuh");
        keluarkanDariAntrean(account.id);
        await tutupRuangAkun(account.id);
        const x = regu.buat(account, auth.platform, b.versi);
        return send(res, 201, { code: x.kode, roomToken: x.rahasia, kursi: 0, expiresAt: x.sampai });
      }
      if (method === "POST" && path === "/v1/regu/join") {
        const b = await readBody(req, 4096);
        const joinKey = "join:" + account.id;
        if (failureBlocked(joinKey, cfg.joinMaxFailures) ||
            failureBlocked(ipKey(req) + ":join", cfg.joinMaxFailures * 2))
          return fail(res, 429, "terlalu_banyak_percobaan");
        const code = typeof b.code === "string" ? b.code : "";
        const r = /^[0-9]{6}$/.test(code) ? regu.cari(code) : null;
        const isi = r ? r.kursi.filter(Boolean) : [];
        let boleh = !!r && !isi.some((k) => k.accountId === account.id);
        for (const k of isi)
          if (boleh && await diblokirSalahSatu(k.accountId, account.id)) boleh = false;
        if (!boleh) {
          bumpFailure(joinKey, cfg.joinMaxFailures, cfg.loginWindowMs);
          bumpFailure(ipKey(req) + ":join", cfg.joinMaxFailures * 2, cfg.loginWindowMs);
          return fail(res, 404, "kode_tidak_ditemukan");
        }
        if (r.versi !== b.versi) return fail(res, 409, "versi_beda");
        if (r.mulai) return fail(res, 409, "laga_sudah_mulai");
        if (isi.length >= KURSI) return fail(res, 409, "ruang_terisi");
        keluarkanDariAntrean(account.id);
        await tutupRuangAkun(account.id);
        const x = regu.masuk(r, account, auth.platform);
        if (!x) return fail(res, 409, "ruang_terisi");
        return send(res, 200, { roomToken: x.rahasia, kursi: x.kursi });
      }

      if (method === "POST" && path === "/v1/account/delete") {
        const b = await readBody(req, 4096);
        const kunciPin = "pin:" + account.id;
        if (!reserveFailure(kunciPin, cfg.loginMaxFailures, cfg.loginWindowMs))
          return fail(res, 429, "terlalu_banyak_percobaan");
        const ok = typeof b.pin === "string" && (await verifyPin(b.pin, account.pinHash));
        if (!ok) return fail(res, 401, "pin_salah");
        clearFailures(kunciPin);
        await tutupRuangAkun(account.id);
        tutupChatAkun(account.id);
        blockCache.delete(account.id);
        for (const q of [casualQueue, rankedQueues.pc, rankedQueues.mobile]) {
          const sisa = q.filter((x) => x.accountId !== account.id);
          q.length = 0; q.push(...sisa);
        }
        casualMatches.delete(account.id);
        rankedMatches.delete(account.id);
        for (const [id, u] of [...roomInvites])
          if (u.fromId === account.id || u.toId === account.id) roomInvites.delete(id);
        for (const k of [...friendHistory.keys()])
          if (k.split(":").includes(account.id)) friendHistory.delete(k);
        // Username akun terhapus dicadangkan 30 hari tanpa pemilik
        // akun, supaya tidak langsung dipakai orang lain menyamar
        // sebagai pemain yang dikenal teman dan bagan turnamennya.
        if (store.putFeature)
          await store.putFeature({ kind: "username_reserve",
            id: account.username.toLowerCase(), accountId: null,
            data: { sampai: Date.now() + 30 * 86400e3 }, updatedAt: Date.now() });
        // Keanggotaan komunitas ikut hilang dan ketua diteruskan,
        // supaya username terhapus tidak tertinggal di daftar anggota.
        if (store.listFeatures) {
          for (const row of await store.listFeatures("community")) {
            const anggota = (row.data.anggota || [])
              .filter((a) => a.id !== account.id);
            if (anggota.length === (row.data.anggota || []).length) continue;
            if (!anggota.length) {
              await store.deleteFeature("community", row.id);
              continue;
            }
            if (!anggota.some((a) => a.peran === "ketua"))
              (anggota.find((a) => a.peran === "wakil") || anggota[0]).peran = "ketua";
            await store.putFeature({ ...row,
              data: { ...row.data, anggota }, updatedAt: Date.now() });
          }
        }
        await store.deleteAccount(account.id);
        return send(res, 200, { ok: true });
      }

      return fail(res, 404, "tidak_ditemukan");
    } catch (e) {
      if (e.message === "too_large") return fail(res, 413, "terlalu_besar");
      if (e.message === "bad_json") return fail(res, 400, "json_tidak_sah");
      console.error("galat", path, e.message);
      return fail(res, 500, "galat_server");
    }
  }

  const server = httpCreateServer((req, res) => {
    const t0 = Date.now();
    res.on("finish", () => {
      let jalur = "?";
      try { jalur = new URL(req.url, "http://x").pathname; } catch { /* target rusak */ }
      console.log(req.method, jalur, res.statusCode, Date.now() - t0 + "ms");
    });
    handle(req, res);
  });

  // Koneksi HTTP lambat tidak menahan soket tanpa batas.
  server.headersTimeout = 10 * 1000;
  server.requestTimeout = 30 * 1000;
  server.keepAliveTimeout = 5 * 1000;
  server.maxConnections = 1000;
  server.on("upgrade", (req, socket) => {
    let url;
    try { url = new URL(req.url, "http://x"); } catch { return socket.destroy(); }
    if (!["/v1/ws", "/v1/ws/chat", "/v1/ws/kampung"].includes(url.pathname)) return socket.destroy();
    const jalurChat = url.pathname === "/v1/ws/chat";
    const key = ipKey(req);
    if ((connsPerIp.get(key) || 0) >= cfg.maxConnsPerIp) return socket.destroy();
    if (connsTotal >= cfg.maxConnsTotal) return socket.destroy();
    const conn = acceptUpgrade(req, socket,
      Math.max(cfg.maxBinaryBytes, cfg.maxTextBytes) * 4,
      { frameRatePerSec: cfg.wsFrameRatePerSec, frameBurst: cfg.wsFrameBurst });
    if (!conn) return socket.destroy();
    connsPerIp.set(key, (connsPerIp.get(key) || 0) + 1);
    connsTotal++;
    conn.on("close", () => { connsTotal = Math.max(0, connsTotal - 1); });
    // Sesi yang kedaluwarsa di tengah koneksi hidup menutup koneksi
    // itu tepat pada waktunya, walau klien terus ping. Timer dipasang
    // ulang per potongan maksimal sejam karena masa sesi 30 hari
    // melewati batas setTimeout. Mengembalikan fungsi pembatal.
    const jadwalTutupKedaluwarsa = (expiresAt) => {
      let timer = null;
      const pasang = () => {
        const sisa = expiresAt - Date.now();
        if (sisa <= 0) return conn.close(1008, "sesi kedaluwarsa");
        timer = setTimeout(pasang, Math.min(sisa, 3600 * 1000));
        timer.unref?.();
      };
      pasang();
      return () => clearTimeout(timer);
    };

    if (jalurChat) {
      // Chat global: auth JSON pertama berisi token sesi, token tidak
      // pernah masuk URL. Hanya akun email terverifikasi yang sudah
      // masuk dan tidak dinonaktifkan yang bisa menulis atau membaca.
      let saya = null;
      let authBerjalan = false;
      let batalKedaluwarsaChat = null;
      let terakhir = Date.now();
      let emberChat = 20, emberPada = Date.now();
      const authTimerChat = setTimeout(() => { if (!saya) conn.close(1008, "auth timeout"); }, 5000);
      const idleTimerChat = setInterval(() => {
        if (Date.now() - terakhir > cfg.roomIdleMs) conn.close(1000, "idle");
      }, 5000);
      idleTimerChat.unref?.();
      conn.on("text", async (text) => {
        terakhir = Date.now();
        emberChat = Math.min(20, emberChat + (Date.now() - emberPada) / 100);
        emberPada = Date.now();
        if (emberChat < 1) return conn.close(1008, "terlalu cepat");
        emberChat--;
        if (Buffer.byteLength(text) > cfg.maxTextBytes) return conn.close(1009, "terlalu besar");
        let msg;
        try { msg = JSON.parse(text); } catch { return conn.close(1003, "json tidak sah"); }
        if (!saya) {
          // Frame kedua yang datang selagi auth pertama masih dicek
          // ke database tidak boleh ikut auth: tanpa penanda sinkron
          // ini koneksi yang sama masuk daftar chat dua kali, pesan
          // global diterimanya dobel, dan satu entri bocor selamanya
          // sesudah koneksi tutup sehingga akun tampak online terus.
          if (authBerjalan) return;
          if (msg.type !== "auth" || typeof msg.sessionToken !== "string")
            return conn.close(1008, "auth dulu");
          authBerjalan = true;
          const sesi = await store.getSession(sha256(msg.sessionToken));
          const akun = sesi && sesi.expiresAt >= Date.now()
            ? await store.getAccountById(sesi.accountId) : null;
          if (!akun || !akun.emailVerified || akun.disabled)
            return conn.close(1008, "auth gagal");
          saya = { conn, accountId: akun.id, username: akun.username, platform: platformSah(sesi.platform),
            dukungAturan: msg.aturanChat === true };
          chatConns.add(saya);
          clearTimeout(authTimerChat);
          batalKedaluwarsaChat = jadwalTutupKedaluwarsa(sesi.expiresAt);
          const riwayat = [];
          for (const m of chatHistory)
            if (!(await diblokirSalahSatu(akun.id, m.accountId)))
              riwayat.push(pesanPublik(m));
          conn.sendText(JSON.stringify({ type: "riwayat", pesan: riwayat,
            aturan: { versi: cfg.chatRulesVersion,
              disetujui: (akun.chatRulesVersion || 0) >= cfg.chatRulesVersion } }));
          // Akun GM yang aplikasinya sudah lama terbuka tidak pernah
          // menarik save lagi selama save lokal tidak berubah: polling
          // klien hanya mengunggah, tidak mengunduh. Deploy server
          // memutus chat dan klien menyambung ulang sendiri, jadi auth
          // chat adalah satu satunya momen server bisa menyuruh klien
          // sinkron ulang. Klien lama 1.1.1 mengabaikan tipe tak
          // dikenal ini dengan aman; klien baru menjalankannya.
          if (akunGm(cfg, akun))
            conn.sendText(JSON.stringify({ type: "save_berubah",
              gm: true, koin: KOIN_GM }));
          kabariStatusTeman(akun, true, saya.platform);
          return;
        }
        if (msg.type === "auth") return; // auth ulang di koneksi yang sama diabaikan
        if (msg.type === "ping") return conn.sendText(JSON.stringify({ type: "pong" }));
        if (msg.type === "riwayat_teman") {
          const ke = bersihUsername(msg.username);
          const target = validUsername(ke) ? await store.getAccountByUsername(ke) : null;
          const pesan = target && (await hubunganTeman(saya.accountId, target.id)) &&
            !(await diblokirSalahSatu(saya.accountId, target.id))
            ? (friendHistory.get(kunciPasangan(saya.accountId, target.id)) || []) : [];
          return conn.sendText(JSON.stringify({ type: "riwayat_teman", username: ke, pesan }));
        }
        if (msg.type === "chat_teman") {
          // Chat teman hanya antar teman yang saling menerima, saringan
          // dan batas lajunya sama persis dengan chat global.
          const ke = bersihUsername(msg.ke);
          const target = validUsername(ke) ? await store.getAccountByUsername(ke) : null;
          if (!target || !(await hubunganTeman(saya.accountId, target.id)) ||
              (await diblokirSalahSatu(saya.accountId, target.id)))
            return conn.sendText(JSON.stringify({ type: "chat_teman_ditolak", ke }));
          const akun = await store.getAccountById(saya.accountId);
          if (!akun) return conn.close(1008, "akun tidak ada");
          const hasil = await prosesChat(akun, msg.teks, "teman", saya.platform);
          if (hasil.type !== "chat_terkirim")
            return conn.sendText(JSON.stringify({ ...hasilUntukKlien(hasil, saya.dukungAturan), ke }));
          const publik = { type: "chat_teman", id: hasil.msg.id,
            dari: akun.username, platform: saya.platform, ke: target.username,
            teks: hasil.msg.teks, waktu: hasil.msg.waktu };
          const kunci = kunciPasangan(saya.accountId, target.id);
          const riwayatTeman = friendHistory.get(kunci) || [];
          riwayatTeman.push({ id: hasil.msg.id, dari: akun.username, platform: saya.platform,
            teks: hasil.msg.teks, waktu: hasil.msg.waktu });
          while (riwayatTeman.length > cfg.friendHistoryMax) riwayatTeman.shift();
          friendHistory.set(kunci, riwayatTeman);
          kirimKeAkun(target.id, publik);
          kirimKeAkun(saya.accountId, publik);
          return;
        }
        if (msg.type === "chat") {
          const akun = await store.getAccountById(saya.accountId);
          if (!akun) return conn.close(1008, "akun tidak ada");
          const hasil = await prosesChat(akun, msg.teks, "global", saya.platform);
          if (hasil.type !== "chat_terkirim")
            return conn.sendText(JSON.stringify(hasilUntukKlien(hasil, saya.dukungAturan)));
          await siarkanChat(hasil.msg);
          return;
        }
        return conn.close(1003, "pesan tidak dikenal");
      });
      conn.on("binary", () => conn.close(1003, "chat hanya teks"));
      conn.on("close", () => {
        clearTimeout(authTimerChat);
        clearInterval(idleTimerChat);
        batalKedaluwarsaChat?.();
        connsPerIp.set(key, Math.max(0, (connsPerIp.get(key) || 1) - 1));
        if (saya) {
          chatConns.delete(saya);
          if (!akunOnline(saya.accountId))
            store.getAccountById(saya.accountId).then((akun) => {
              if (akun) kabariStatusTeman(akun, false, saya.platform);
            }).catch(() => {});
        }
      });
      return;
    }

    if (url.pathname === "/v1/ws/kampung") {
      // Kampung online: auth JSON pertama, sesudahnya diurus kampung.js.
      let badan = null, authJalan = false, batalSesi = null;
      let terakhir = Date.now(), ember = 40, emberPada = Date.now();
      const authT = setTimeout(() => { if (!badan) conn.close(1008, "auth timeout"); }, 5000);
      const idleT = setInterval(() => {
        if (Date.now() - terakhir > cfg.roomIdleMs) conn.close(1000, "idle");
      }, 5000);
      idleT.unref?.();
      const lajuOk = () => {      // letak 10 kali per detik ditambah pesan sesekali
        const kini = Date.now();
        ember = Math.min(40, ember + (kini - emberPada) / 50);
        emberPada = terakhir = kini;
        if (ember < 1) { conn.close(1008, "terlalu cepat"); return false; }
        ember--;
        return true;
      };
      conn.on("text", async (text) => {
        if (!lajuOk()) return;
        if (Buffer.byteLength(text) > cfg.maxTextBytes) return conn.close(1009, "terlalu besar");
        let msg;
        try { msg = JSON.parse(text); } catch { return conn.close(1003, "json tidak sah"); }
        if (typeof msg?.type !== "string") return conn.close(1003, "pesan tidak dikenal");
        if (badan) return msg.type === "ping" ? conn.sendText(JSON.stringify({ type: "pong" })) : badan.teks(msg);
        if (authJalan) return;
        if (msg.type !== "auth" || typeof msg.sessionToken !== "string" || !Number.isInteger(msg.versi) || msg.versi < 1 || msg.versi > 9999)
          return conn.close(1008, "auth dulu");
        authJalan = true;
        try {
          const s = await store.getSession(sha256(msg.sessionToken));
          const akun = s && s.expiresAt >= Date.now() ? await store.getAccountById(s.accountId) : null;
          if (!akun || !akun.emailVerified || akun.disabled) return conn.close(1008, "auth gagal");
          badan = await kampung.masuk(conn, akun, platformSah(s.platform), msg.versi, msg.rupa);
          if (!badan) return conn.close(1011, "coba lagi");
          clearTimeout(authT);
          batalSesi = jadwalTutupKedaluwarsa(s.expiresAt);
          if (conn.closed) { badan.putus(); batalSesi(); }
        } catch (e) {
          console.error("kampung: gagal masuk", e?.message);
          conn.close(1011, "coba lagi");
        }
      });
      conn.on("binary", (buf) => {
        if (!lajuOk()) return;
        if (!badan) return conn.close(1008, "auth dulu");
        badan.biner(buf);
      });
      conn.on("close", () => {
        clearTimeout(authT);
        clearInterval(idleT);
        batalSesi?.();
        connsPerIp.set(key, Math.max(0, (connsPerIp.get(key) || 1) - 1));
        badan?.putus();
      });
      return;
    }

    let side = null;
    let room = null;
    let duduk = null; // kursi ruang 2 lawan 2
    let authRuangBerjalan = false;
    let batalKedaluwarsa = null;
    let tokens = cfg.wsBurst;
    let lastRefill = Date.now();
    let lastSeen = Date.now();
    const authTimer = setTimeout(() => { if (!side && !duduk) conn.close(1008, "auth timeout"); }, 5000);
    const idleTimer = setInterval(() => {
      if (Date.now() - lastSeen > cfg.roomIdleMs) conn.close(1000, "idle");
    }, 5000);
    idleTimer.unref?.();

    const rateOk = () => {
      const now = Date.now();
      tokens = Math.min(cfg.wsBurst, tokens + ((now - lastRefill) / 1000) * cfg.wsRatePerSec);
      lastRefill = now;
      if (tokens < 1) return false;
      tokens -= 1;
      return true;
    };
    const peer = () => (room && side ? (room.host === side ? room.guest : room.host) : null);

    conn.on("text", async (text) => {
      lastSeen = Date.now();
      if (Buffer.byteLength(text) > cfg.maxTextBytes) return conn.close(1009, "terlalu besar");
      if (!rateOk()) return conn.close(1008, "terlalu cepat");
      let msg;
      try { msg = JSON.parse(text); } catch { return conn.close(1003, "json tidak sah"); }
      if (duduk) {
        if (msg?.type === "ping") return conn.sendText(JSON.stringify({ type: "pong" }));
        if (typeof msg?.type !== "string") return conn.close(1003, "pesan tidak dikenal");
        return duduk.teks(msg);
      }
      if (!side) {
        if (authRuangBerjalan) return;
        if (msg.type !== "auth" || typeof msg.sessionToken !== "string" || typeof msg.roomToken !== "string")
          return conn.close(1008, "auth dulu");
        authRuangBerjalan = true;
        const s = await store.getSession(sha256(msg.sessionToken));
        const pegang = regu.cariToken(sha256(msg.roomToken));
        if (pegang) {
          const akun = s && s.expiresAt >= Date.now() && s.accountId === pegang.k.accountId
            ? await store.getAccountById(s.accountId) : null;
          if (akun && !akun.disabled && akun.emailVerified && !conn.closed)
            duduk = regu.sambung(pegang, conn, akun, platformSah(s.platform));
          if (!duduk) return conn.close(1008, "auth gagal");
          clearTimeout(authTimer);
          batalKedaluwarsa = jadwalTutupKedaluwarsa(s.expiresAt);
          return;
        }
        const r = roomsByToken.get(sha256(msg.roomToken));
        const found = r && [r.host, r.guest].find((x) => x && x.tokenHash === sha256(msg.roomToken));
        if (!s || s.expiresAt < Date.now() || !r || r.closed || !found || found.accountId !== s.accountId || found.conn)
          return conn.close(1008, "auth gagal");
        room = r;
        side = found;
        side.conn = conn;
        const akunRuang = await store.getAccountById(side.accountId);
        // Akun yang dinonaktifkan atau belum terverifikasi tidak
        // masuk ruang walau sesi dan token ruangnya cocok, misalnya
        // dinonaktifkan admin tepat sebelum auth ini diproses.
        if (!akunRuang || akunRuang.disabled || !akunRuang.emailVerified) {
          side.conn = null;
          side = null;
          room = null;
          return conn.close(1008, "auth gagal");
        }
        side.username = akunRuang.username;
        side.platform = platformSah(s.platform);
        side.dukungAturan = msg.aturanChat === true;
        if (msg.laporPutus === true)
          rankedReports.get(room.code)?.bisaPutus.add(side.accountId);
        clearTimeout(authTimer);
        batalKedaluwarsa = jadwalTutupKedaluwarsa(s.expiresAt);
        // Tamu baru dikabari "paired" kalau tuan rumahnya benar benar
        // tersambung. Dari antrean, tamu masuk ruang lebih dulu; game
        // sampai 1.1.5 mengirim timnya sekali begitu mendengar paired,
        // dan kiriman itu hilang kalau tuan rumah belum ada: lobi macet.
        const lawanHello = room.host === side ? room.guest : room.host;
        const lawanAda = !!(lawanHello?.conn && !lawanHello.conn.closed);
        const siapPasangan = side === room.host ? !!room.guest : lawanAda;
        conn.sendText(JSON.stringify({ type: "hello", mode: room.mode || "seru", role: room.host === side ? "host" : "guest",
          paired: siapPasangan,
          saya: { username: side.username, platform: side.platform },
          lawan: lawanHello ? { username: lawanHello.username || "", platform: platformSah(lawanHello.platform) } : null }));
        if (siapPasangan) conn.sendText(JSON.stringify(pairedMsg(room, side)));
        if (lawanAda) lawanHello.conn.sendText(JSON.stringify(pairedMsg(room, lawanHello)));
        return;
      }
      if (msg.type === "ping") return conn.sendText(JSON.stringify({ type: "pong" }));
      if (msg.type === "chat") {
        // Chat ruang teman kena saringan, batas laju, dan blokir yang
        // sama dengan chat global. Tidak ada chat pribadi orang asing.
        const akun = await store.getAccountById(side.accountId);
        if (!akun) return conn.close(1008, "akun tidak ada");
        const hasil = await prosesChat(akun, msg.teks, "ruang", side.platform);
        if (hasil.type !== "chat_terkirim")
          return conn.sendText(JSON.stringify(hasilUntukKlien(hasil, side.dukungAturan)));
        conn.sendText(JSON.stringify({ type: "chat_terkirim", id: hasil.id }));
        const p = peer();
        if (p?.conn && !p.conn.closed && !(await diblokirSalahSatu(side.accountId, p.accountId)))
          p.conn.sendText(JSON.stringify(pesanPublik(hasil.msg)));
        return;
      }
      if (msg.type === "ready" || msg.type === "bye") {
        const p = peer();
        if (p?.conn && !p.conn.closed) p.conn.sendText(JSON.stringify({ type: msg.type }));
        if (msg.type === "bye") {
          // Keluar sukarela sesudah ranked mulai sama dengan putus:
          // yang keluar kalah, tidak bisa menghindari kekalahan.
          if (room.mode === "ranked" && room.mulai && p)
            putusRanked(room.code, side.accountId).catch(() => {});
          closeRoom(room, "room_closed");
        }
        return;
      }
      return conn.close(1003, "pesan tidak dikenal");
    });

    conn.on("binary", (buf) => {
      lastSeen = Date.now();
      if (!side && !duduk) return conn.close(1008, "auth dulu");
      if (buf.length > cfg.maxBinaryBytes) return conn.close(1009, "terlalu besar");
      if (!rateOk()) return conn.close(1008, "terlalu cepat");
      if (duduk) return duduk.biner(buf);
      // Ranked baru dianggap mulai sesudah tuan rumah mengirim MULAI
      // (biner 4) dan tamu membalas SIAP (biner 5). Putus di lobi
      // sebelum itu membatalkan pasangan tanpa poin.
      if (buf.length) {
        if (side === room.host && buf[0] === 4) room.hostMulai = true;
        if (side === room.guest && buf[0] === 5) room.guestSiap = true;
        if (room.hostMulai && room.guestSiap && !room.mulai) {
          room.mulai = true; room.mulaiPada = Date.now();
          const info = rankedReports.get(room.code);
          if (info) info.mulaiPada = room.mulaiPada;
        }
      }
      const p = peer();
      if (p?.conn && !p.conn.closed) p.conn.sendBinary(buf); // diteruskan apa adanya, tidak disimpan
    });

    conn.on("close", () => {
      clearTimeout(authTimer);
      clearInterval(idleTimer);
      batalKedaluwarsa?.();
      connsPerIp.set(key, Math.max(0, (connsPerIp.get(key) || 1) - 1));
      duduk?.putus();
      if (side && room && !room.closed) {
        side.conn = null;
        const p = peer();
        if (p?.conn && !p.conn.closed) p.conn.sendText(JSON.stringify({ type: "peer_left" }));
        // Aturan putus ranked jelas: putus sesudah laga mulai berarti
        // kalah, lawan menang, poin berubah sekali. Putus sebelum dua
        // duanya tersambung tidak mengubah poin. Seru-seruan tidak ada
        // hukuman apa pun.
        if (room.mode === "ranked" && room.mulai && p)
          putusRanked(room.code, side.accountId).catch(() => {});
        if (room.guest) closeRoom(room, "room_closed");
      }
    });
  });

  return {
    cfg, store, server, mailer, surat, sapuBerkala,
    listen: () => new Promise((resolve) => server.listen(cfg.port, cfg.host, () => resolve(server.address()))),
    close: async () => {
      if (timerSnapshotMusim) clearInterval(timerSnapshotMusim);
      if (timerSapu) clearInterval(timerSapu);
      await surat.tutup();
      for (const room of [...rooms.values()]) closeRoom(room, "room_closed");
      regu.tutupSemua();
      kampung.tutupSemua();
      for (const c of [...chatConns]) c.conn.close(1000, "server tutup");
      await new Promise((r) => server.close(r));
      await store.close();
    },
  };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const app = await createApp();
  const addr = await app.listen();
  console.log("futsal27 server-online dengar di", addr.address + ":" + addr.port,
    process.env.DATABASE_URL ? "(postgres)" : "(berkas lokal)");
}
