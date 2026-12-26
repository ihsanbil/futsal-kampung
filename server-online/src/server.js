// Server online FUTSAL 27: akun username dan PIN atau kata sandi di server
// kita sendiri dengan email wajib terverifikasi, tanpa penyedia login luar,
// save awan berversi, ruang kode WebSocket untuk mabar jarak jauh.
// Satu proses, pustaka bawaan Node. Konfigurasi lewat variabel lingkungan.
// Token, PIN, dan alamat IP mentah tidak pernah ditulis ke log.
import { createServer as httpCreateServer } from "node:http";
import { randomBytes, randomInt, scrypt, timingSafeEqual, createHash } from "node:crypto";
import { promisify } from "node:util";
import { FileStore } from "./store-file.js";
import { PgStore } from "./store-pg.js";
import { acceptUpgrade } from "./ws.js";
import { createMailer } from "./mailer.js";

const scryptAsync = promisify(scrypt);
const sha256 = (s) => createHash("sha256").update(s).digest("hex");

export const DEFAULTS = {
  port: Number(process.env.PORT || 3000),
  host: "0.0.0.0",
  trustProxy: process.env.TRUST_PROXY === "1",
  sessionTtlMs: 30 * 24 * 3600 * 1000,
  roomTtlMs: 5 * 60 * 1000, // kode belum berpasangan kedaluwarsa 5 menit
  roomMaxMs: 2 * 3600 * 1000, // laga berpasangan maksimal 2 jam
  roomIdleMs: 90 * 1000,
  maxRooms: 500,
  maxConnsPerIp: 10,
  maxBinaryBytes: 1024, // potret laga sekitar 201 bait, ruang longgar
  maxTextBytes: 1024,
  wsRatePerSec: 90,
  wsBurst: 180,
  maxSaveBytes: 64 * 1024,
  maxCoinTotal: 10_000_000,
  maxCoinFirstSave: 100_000,
  maxCoinGainPerSave: 5_000,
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
  pendingTtlMs: 7 * 24 * 3600 * 1000,
};

const USERNAME_RE = /^[a-z0-9_]{3,20}$/;
const RESERVED = new Set(["admin", "futsal27", "futsal", "muse", "sistem", "system", "moderator", "official"]);
const SAVE_KEYS = new Set([
  "versi", "tim", "koin", "karier", "misi", "rekor", "warna_terbuka",
  "tingkat_terbuka", "juara", "level", "xp", "runtun", "jurus", "bintang",
  "klub", "legenda", "pengaturan", "liga", "koleksi",
]);

export function validUsername(u) {
  return typeof u === "string" && USERNAME_RE.test(u) && !RESERVED.has(u);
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
  const intIn = (v, lo, hi) => v === undefined || (Number.isInteger(v) && v >= lo && v <= hi);
  if (!intIn(save.koin, 0, cfg.maxCoinTotal)) return "koin di luar rentang";
  if (!intIn(save.level, 1, 999)) return "level di luar rentang";
  if (!intIn(save.xp, 0, 10_000_000)) return "xp di luar rentang";
  if (save.koleksi !== undefined) {
    if (!Array.isArray(save.koleksi) || save.koleksi.length > 500 ||
        save.koleksi.some((x) => typeof x !== "string" || x.length > 64))
      return "koleksi tidak sah";
  }
  const koin = save.koin || 0;
  if (!prevSave) {
    if (koin > cfg.maxCoinFirstSave) return "koin awal terlalu besar";
  } else if (koin - (prevSave.koin || 0) > cfg.maxCoinGainPerSave) {
    return "kenaikan koin terlalu besar dalam satu kiriman";
  }
  return null;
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
  const connsPerIp = new Map();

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
    if (failureBlocked(key, cfg.codeMaxAttempts) ||
        failureBlocked(ipKey(req) + ":" + kind, cfg.codeMaxAttempts * 4))
      return "blocked";
    const hash = account && (kind === "verify" ? account.verifyCodeHash : account.resetCodeHash);
    const expiresAt = account && (kind === "verify" ? account.verifyExpiresAt : account.resetExpiresAt);
    const ok = !!hash && expiresAt > Date.now() &&
      typeof code === "string" && /^[0-9]{6}$/.test(code) && (await verifyPin(code, hash));
    if (!ok) {
      bumpFailure(key, cfg.codeMaxAttempts, cfg.loginWindowMs);
      bumpFailure(ipKey(req) + ":" + kind, cfg.codeMaxAttempts * 4, cfg.loginWindowMs);
      const n = failures.get(key)?.count || 1;
      await sleep(Math.min(cfg.loginDelayMaxMs, cfg.loginDelayBaseMs * 2 ** (n - 1)));
      return "bad";
    }
    clearFailures(key);
    return "ok";
  }
  const resendAllowed = (accountId, kind) => {
    const key = "resend:" + kind + ":" + accountId;
    if (failureBlocked(key, cfg.resendMax)) return false;
    const last = failures.get(key + ":last");
    if (last && Date.now() - last < cfg.resendCooldownMs) return false;
    failures.set(key + ":last", Date.now());
    bumpFailure(key, cfg.resendMax, cfg.resendWindowMs);
    return true;
  };

  function clientIp(req) {
    if (cfg.trustProxy && req.headers["x-forwarded-for"])
      return String(req.headers["x-forwarded-for"]).split(",")[0].trim();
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
        try { resolve(chunks.length ? JSON.parse(Buffer.concat(chunks).toString("utf8")) : {}); }
        catch { reject(new Error("bad_json")); }
      });
      req.on("error", reject);
    });
  }

  async function newSession(accountId) {
    const token = randomBytes(32).toString("base64url");
    const now = Date.now();
    await store.createSession({
      tokenHash: sha256(token), accountId,
      expiresAt: now + cfg.sessionTtlMs, createdAt: now,
    });
    return { sessionToken: token, expiresAt: now + cfg.sessionTtlMs };
  }
  async function authAccount(req) {
    const h = req.headers.authorization || "";
    if (!h.startsWith("Bearer ")) return null;
    const token = h.slice(7).trim();
    if (!token || token.length > 200) return null;
    const s = await store.getSession(sha256(token));
    if (!s || s.expiresAt < Date.now()) return null;
    const account = await store.getAccountById(s.accountId);
    return account ? { account, tokenHash: s.tokenHash } : null;
  }

  function closeRoom(room, reason) {
    if (room.closed) return;
    room.closed = true;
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
    room.timer = setTimeout(() => closeRoom(room, "room_expired"), Math.max(0, deadline - Date.now()));
    room.timer.unref?.();
  }
  function accountInRoom(accountId) {
    for (const room of rooms.values())
      if (room.host.accountId === accountId || room.guest?.accountId === accountId) return room;
    return null;
  }

  async function handle(req, res) {
    const url = new URL(req.url, "http://x");
    const path = url.pathname;
    const method = req.method;
    try {
      if (method === "GET" && path === "/healthz") return send(res, 200, { ok: true });

      if (method === "POST" && path === "/v1/auth/register") {
        const b = await readBody(req, 4096);
        const username = typeof b.username === "string" ? b.username.toLowerCase() : "";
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
        const account = {
          id: randomBytes(16).toString("hex"), username, email,
          emailVerified: false, pinHash: await hashPin(b.pin),
          verifyCodeHash: null, verifyExpiresAt: null,
          resetCodeHash: null, resetExpiresAt: null, createdAt: Date.now(),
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
        const username = typeof b.username === "string" ? b.username.toLowerCase() : "";
        const account = validUsername(username) ? await store.getAccountByUsername(username) : null;
        const result = await checkCode(req, account && !account.emailVerified ? account : null, "verify", b.code);
        if (result === "blocked") return fail(res, 429, "terlalu_banyak_percobaan");
        if (result !== "ok") return fail(res, 401, "kode_tidak_sah");
        await store.updateAccount(account.id,
          { emailVerified: true, verifyCodeHash: null, verifyExpiresAt: null });
        return send(res, 200, { username, emailVerified: true, ...(await newSession(account.id)) });
      }

      if (method === "POST" && path === "/v1/auth/resend-verification") {
        const b = await readBody(req, 4096);
        const username = typeof b.username === "string" ? b.username.toLowerCase() : "";
        const account = validUsername(username) ? await store.getAccountByUsername(username) : null;
        // Jawaban selalu sama, ada akunnya atau tidak.
        if (account && !account.emailVerified && resendAllowed(account.id, "verify"))
          await sendCodeMail(account, "verify");
        return send(res, 200, { ok: true });
      }

      if (method === "POST" && path === "/v1/auth/forgot") {
        const b = await readBody(req, 4096);
        const email = typeof b.email === "string" ? b.email.toLowerCase().trim() : "";
        const account = validEmail(email) ? await store.getAccountByEmail(email) : null;
        // Jawaban selalu sama, email terdaftar atau tidak.
        if (account && account.emailVerified && resendAllowed(account.id, "reset"))
          await sendCodeMail(account, "reset");
        return send(res, 200, { ok: true });
      }

      if (method === "POST" && path === "/v1/auth/reset") {
        const b = await readBody(req, 4096);
        const email = typeof b.email === "string" ? b.email.toLowerCase().trim() : "";
        if (!validPin(b.newPin)) return fail(res, 400, "pin_tidak_sah");
        const account = validEmail(email) ? await store.getAccountByEmail(email) : null;
        const result = await checkCode(req, account && account.emailVerified ? account : null, "reset", b.code);
        if (result === "blocked") return fail(res, 429, "terlalu_banyak_percobaan");
        if (result !== "ok") return fail(res, 401, "kode_tidak_sah");
        await store.updateAccount(account.id, {
          pinHash: await hashPin(b.newPin), resetCodeHash: null, resetExpiresAt: null,
        });
        await store.deleteSessionsForAccount(account.id);
        clearFailures("acct:" + sha256(account.username).slice(0, 32));
        return send(res, 200, { username: account.username, ...(await newSession(account.id)) });
      }

      if (method === "POST" && path === "/v1/auth/login") {
        const b = await readBody(req, 4096);
        const username = typeof b.username === "string" ? b.username.toLowerCase() : "";
        const acctKey = "acct:" + sha256(username).slice(0, 32);
        if (failureBlocked(acctKey, cfg.loginMaxFailures) ||
            failureBlocked(ipKey(req), cfg.loginMaxFailuresIp))
          return fail(res, 429, "terlalu_banyak_percobaan");
        const account = validUsername(username) ? await store.getAccountByUsername(username) : null;
        const ok = typeof b.pin === "string" && (await verifyPin(b.pin, account?.pinHash));
        if (!account || !ok) {
          bumpFailure(acctKey, cfg.loginMaxFailures, cfg.loginWindowMs);
          bumpFailure(ipKey(req), cfg.loginMaxFailuresIp, cfg.loginWindowMs);
          // Jeda bertambah sesudah gagal: 250, 500, 1000, 2000, maks 4000 ms.
          const n = failures.get(acctKey)?.count || 1;
          await sleep(Math.min(cfg.loginDelayMaxMs, cfg.loginDelayBaseMs * 2 ** (n - 1)));
          // Pesan sama untuk akun tidak ada dan PIN salah.
          return fail(res, 401, "username_atau_pin_salah");
        }
        clearFailures(acctKey);
        if (!account.emailVerified) return fail(res, 403, "email_belum_terverifikasi");
        return send(res, 200, { username, ...(await newSession(account.id)) });
      }

      // Semua di bawah ini wajib masuk akun.
      const auth = await authAccount(req);
      if (!auth) return fail(res, 401, "belum_masuk");
      const { account } = auth;

      if (method === "POST" && path === "/v1/auth/logout") {
        await store.deleteSession(auth.tokenHash);
        return send(res, 200, { ok: true });
      }
      if (method === "POST" && path === "/v1/auth/logout-all") {
        await store.deleteSessionsForAccount(account.id);
        return send(res, 200, { ok: true });
      }
      if (method === "POST" && path === "/v1/auth/change-pin") {
        const b = await readBody(req, 4096);
        if (!validPin(b.newPin)) return fail(res, 400, "pin_tidak_sah");
        const ok = typeof b.oldPin === "string" && (await verifyPin(b.oldPin, account.pinHash));
        if (!ok) return fail(res, 401, "pin_salah");
        await store.updateAccount(account.id, { pinHash: await hashPin(b.newPin) });
        await store.deleteSessionsExcept(account.id, auth.tokenHash);
        return send(res, 200, { ok: true });
      }
      if (method === "GET" && path === "/v1/me")
        return send(res, 200, { username: account.username, emailVerified: account.emailVerified, createdAt: account.createdAt });

      if (method === "GET" && path === "/v1/save") {
        const row = await store.getSave(account.id);
        if (!row) return send(res, 200, { version: 0, save: null, updatedAt: null });
        return send(res, 200, { version: row.version, save: row.save, updatedAt: row.updatedAt });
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
        const err = validateSave(b.save, cfg, cur?.save || null);
        if (err) return fail(res, 422, "save_tidak_sah", { detail: err });
        const row = await store.putSave(account.id, b.baseVersion, b.save, Date.now());
        if (!row) {
          const now = await store.getSave(account.id);
          return fail(res, 409, "save_bentrok", { serverVersion: now?.version ?? 0, serverUpdatedAt: now?.updatedAt ?? null });
        }
        return send(res, 200, { version: row.version, updatedAt: row.updatedAt });
      }

      if (method === "POST" && path === "/v1/rooms") {
        if (rooms.size >= cfg.maxRooms) return fail(res, 503, "ruang_penuh");
        const existing = accountInRoom(account.id);
        if (existing) closeRoom(existing, "room_closed");
        let code;
        do { code = String(randomInt(0, 1_000_000)).padStart(6, "0"); } while (rooms.has(code));
        const roomToken = randomBytes(32).toString("base64url");
        const room = {
          code, createdAt: Date.now(), pairedAt: null, closed: false, timer: null,
          host: { accountId: account.id, tokenHash: sha256(roomToken), conn: null },
          guest: null,
        };
        rooms.set(code, room);
        roomsByToken.set(room.host.tokenHash, room);
        armRoomTimer(room);
        return send(res, 201, { code, roomToken, role: "host", expiresAt: room.createdAt + cfg.roomTtlMs });
      }

      if (method === "POST" && path === "/v1/rooms/join") {
        const b = await readBody(req, 4096);
        const joinKey = "join:" + account.id;
        if (failureBlocked(joinKey, cfg.joinMaxFailures) ||
            failureBlocked(ipKey(req) + ":join", cfg.joinMaxFailures * 2))
          return fail(res, 429, "terlalu_banyak_percobaan");
        const code = typeof b.code === "string" ? b.code : "";
        const room = /^[0-9]{6}$/.test(code) ? rooms.get(code) : null;
        // Kode salah, kedaluwarsa, sudah berpasangan, dan ruang sendiri
        // semuanya dijawab sama supaya kode tidak bisa ditebak dari galat.
        if (!room || room.guest || room.host.accountId === account.id ||
            room.createdAt + cfg.roomTtlMs < Date.now()) {
          bumpFailure(joinKey, cfg.joinMaxFailures, cfg.loginWindowMs);
          bumpFailure(ipKey(req) + ":join", cfg.joinMaxFailures * 2, cfg.loginWindowMs);
          return fail(res, 404, "kode_tidak_ditemukan");
        }
        const existing = accountInRoom(account.id);
        if (existing) closeRoom(existing, "room_closed");
        const roomToken = randomBytes(32).toString("base64url");
        room.guest = { accountId: account.id, tokenHash: sha256(roomToken), conn: null };
        room.pairedAt = Date.now();
        roomsByToken.set(room.guest.tokenHash, room);
        armRoomTimer(room);
        for (const side of [room.host, room.guest])
          if (side.conn && !side.conn.closed)
            side.conn.sendText(JSON.stringify({ type: "paired", role: side === room.host ? "host" : "guest" }));
        return send(res, 200, { roomToken, role: "guest" });
      }

      if (method === "POST" && path === "/v1/account/delete") {
        const b = await readBody(req, 4096);
        const ok = typeof b.pin === "string" && (await verifyPin(b.pin, account.pinHash));
        if (!ok) return fail(res, 401, "pin_salah");
        const room = accountInRoom(account.id);
        if (room) closeRoom(room, "room_closed");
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
    res.on("finish", () => console.log(req.method, new URL(req.url, "http://x").pathname, res.statusCode, Date.now() - t0 + "ms"));
    handle(req, res);
  });

  server.on("upgrade", (req, socket) => {
    const url = new URL(req.url, "http://x");
    if (url.pathname !== "/v1/ws") return socket.destroy();
    const key = ipKey(req);
    if ((connsPerIp.get(key) || 0) >= cfg.maxConnsPerIp) return socket.destroy();
    const conn = acceptUpgrade(req, socket);
    if (!conn) return socket.destroy();
    connsPerIp.set(key, (connsPerIp.get(key) || 0) + 1);

    let side = null;
    let room = null;
    let tokens = cfg.wsBurst;
    let lastRefill = Date.now();
    let lastSeen = Date.now();
    const authTimer = setTimeout(() => { if (!side) conn.close(1008, "auth timeout"); }, 5000);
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
      if (!side) {
        if (msg.type !== "auth" || typeof msg.sessionToken !== "string" || typeof msg.roomToken !== "string")
          return conn.close(1008, "auth dulu");
        const s = await store.getSession(sha256(msg.sessionToken));
        const r = roomsByToken.get(sha256(msg.roomToken));
        const found = r && [r.host, r.guest].find((x) => x && x.tokenHash === sha256(msg.roomToken));
        if (!s || s.expiresAt < Date.now() || !r || r.closed || !found || found.accountId !== s.accountId || found.conn)
          return conn.close(1008, "auth gagal");
        room = r;
        side = found;
        side.conn = conn;
        clearTimeout(authTimer);
        conn.sendText(JSON.stringify({ type: "hello", role: room.host === side ? "host" : "guest", paired: !!room.guest }));
        if (room.guest) conn.sendText(JSON.stringify({ type: "paired", role: room.host === side ? "host" : "guest" }));
        return;
      }
      if (msg.type === "ping") return conn.sendText(JSON.stringify({ type: "pong" }));
      if (msg.type === "ready" || msg.type === "bye") {
        const p = peer();
        if (p?.conn && !p.conn.closed) p.conn.sendText(JSON.stringify({ type: msg.type }));
        if (msg.type === "bye") closeRoom(room, "room_closed");
        return;
      }
      return conn.close(1003, "pesan tidak dikenal");
    });

    conn.on("binary", (buf) => {
      lastSeen = Date.now();
      if (!side) return conn.close(1008, "auth dulu");
      if (buf.length > cfg.maxBinaryBytes) return conn.close(1009, "terlalu besar");
      if (!rateOk()) return conn.close(1008, "terlalu cepat");
      const p = peer();
      if (p?.conn && !p.conn.closed) p.conn.sendBinary(buf); // diteruskan apa adanya, tidak disimpan
    });

    conn.on("close", () => {
      clearTimeout(authTimer);
      clearInterval(idleTimer);
      connsPerIp.set(key, Math.max(0, (connsPerIp.get(key) || 1) - 1));
      if (side && room && !room.closed) {
        side.conn = null;
        const p = peer();
        if (p?.conn && !p.conn.closed) p.conn.sendText(JSON.stringify({ type: "peer_left" }));
        // Ruang yang sudah berpasangan ditutup; sambung ulang laga adalah
        // tahap berikutnya, bukan diam diam membuka kode lagi.
        if (room.guest) closeRoom(room, "room_closed");
      }
    });
  });

  return {
    cfg, store, server, mailer,
    listen: () => new Promise((resolve) => server.listen(cfg.port, cfg.host, () => resolve(server.address()))),
    close: async () => {
      for (const room of [...rooms.values()]) closeRoom(room, "room_closed");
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
