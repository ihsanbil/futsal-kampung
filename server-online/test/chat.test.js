// Tes chat global dan chat ruang: saringan anak, batas laju, bisu
// otomatis, lapor, blokir, dan alat admin. Server lokal dengan penangkap
// surat uji; token admin hanya nilai uji di proses tes ini.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";
import { saringChat } from "../src/filter.js";

let app, base, mailer;
const PIN = "84729163";
const ADMIN_UJI = "token-admin-uji-lokal";
const emailOf = (u) => `${u}@uji.example`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function api(path, { method = "GET", token, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: {
      "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
function lastCode(to) {
  const mail = [...mailer.sent].reverse().find((m) => m.to === to);
  assert.ok(mail, "surat uji tidak tertangkap untuk " + to);
  return mail.text.match(/\b([0-9]{6})\b/)[1];
}
async function registerVerified(username) {
  const reg = await api("/v1/auth/register", {
    method: "POST", body: { username, email: emailOf(username), pin: PIN },
  });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const ver = await api("/v1/auth/verify", {
    method: "POST", body: { username, code: lastCode(emailOf(username)) },
  });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  const setuju = await api("/v1/chat/rules/accept", {
    method: "POST", token: ver.json.sessionToken, body: { version: 1 },
  });
  assert.equal(setuju.status, 200, JSON.stringify(setuju.json));
  return ver.json.sessionToken;
}
function wsChat(token, dukungAturan = true) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws/chat");
    const queue = [];
    const waiters = [];
    ws.onmessage = (ev) => {
      const item = JSON.parse(ev.data);
      if (waiters.length) waiters.shift()(item);
      else queue.push(item);
    };
    ws.next = (timeoutMs = 3000) => new Promise((res, rej) => {
      if (queue.length) return res(queue.shift());
      const t = setTimeout(() => rej(new Error("timeout menunggu chat")), timeoutMs);
      waiters.push((v) => { clearTimeout(t); res(v); });
    });
    ws.closed = new Promise((res) => { ws.onclose = (ev) => res(ev.code); });
    ws.onopen = async () => {
      ws.send(JSON.stringify({ type: "auth", sessionToken: token,
        ...(dukungAturan ? { aturanChat: true } : {}) }));
      resolve(ws);
    };
    ws.onerror = reject;
  });
}
async function chatSiap(token, dukungAturan = true) {
  const ws = await wsChat(token, dukungAturan);
  const riwayat = await ws.next();
  assert.equal(riwayat.type, "riwayat");
  return { ws, riwayat: riwayat.pesan };
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-chat-"));
  mailer = new CaptureMailer();
  app = await createApp({
    port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0, adminToken: ADMIN_UJI,
    chatMinIntervalMs: 120, chatMaxPerMinute: 4,
    chatMuteStrikes: 3, chatAutoMuteMs: 60 * 1000,
  });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

test("saringan kata kasar variasi, tautan, nomor HP, email, pindah aplikasi", () => {
  for (const t of ["dasar anjing", "anjiiing", "a.n.j.i.n.g", "an jing", "4nj1ng",
    "b4ngs4t", "cek www.contoh.com", "ke contoh.id", "hubungi 0812-3456-7890",
    "+62 812 3456 7890", "emailku a@contoh.id", "pindah wa aja", "add ig aku"])
    assert.equal(saringChat(t).ok, false, t);
  for (const t of ["halo semua main yuk kode 482913", "masuk ruangku ya",
    "gol bagus sekali", "sinyal jelek", "aku tunggu di lobby"])
    assert.equal(saringChat(t).ok, true, t);
});

let tokenA, tokenB, tokenC, chatA, chatB, pesanIdA;

test("pesan normal tampil ke pemain lain hanya dengan username", async () => {
  tokenA = await registerVerified("chat_a");
  tokenB = await registerVerified("chat_b");
  tokenC = await registerVerified("chat_c");
  chatA = await chatSiap(tokenA);
  chatB = await chatSiap(tokenB);
  chatA.ws.send(JSON.stringify({ type: "chat", teks: "halo semua, main yuk" }));
  const untukB = await chatB.ws.next();
  assert.equal(untukB.type, "chat");
  assert.equal(untukB.username, "chat_a");
  assert.equal(untukB.teks, "halo semua, main yuk");
  assert.equal(untukB.email, undefined);
  pesanIdA = untukB.id;
  const untukA = await chatA.ws.next();
  assert.equal(untukA.id, pesanIdA);
  // Yang baru masuk menerima riwayat terakhir dari memori.
  const chatC = await chatSiap(tokenC);
  assert.ok(chatC.riwayat.some((m) => m.id === pesanIdA));
  chatC.ws.close();
});

test("pesan kena saring ditahan dan tidak tampil ke pemain lain", async () => {
  await sleep(150);
  chatA.ws.send(JSON.stringify({ type: "chat", teks: "dasar anjing" }));
  const jawab = await chatA.ws.next();
  assert.equal(jawab.type, "chat_ditahan");
  assert.equal(JSON.stringify(jawab).includes("anjing"), false);
  await sleep(150);
  chatA.ws.send(JSON.stringify({ type: "chat", teks: "hubungi 081234567890" }));
  assert.equal((await chatA.ws.next()).type, "chat_ditahan");
  // B tidak menerima dua pesan tertahan itu: pesan berikutnya yang B
  // terima adalah pesan bersih sesudahnya.
  await sleep(150);
  chatA.ws.send(JSON.stringify({ type: "chat", teks: "maaf, lanjut main" }));
  const untukB = await chatB.ws.next();
  assert.equal(untukB.teks, "maaf, lanjut main");
  await chatA.ws.next();
});

test("lapor pesan tercatat untuk admin, token admin salah ditolak", async () => {
  const lapor = await api("/v1/chat/report", {
    method: "POST", token: tokenB, body: { messageId: pesanIdA },
  });
  assert.equal(lapor.status, 200);
  const salah = await api("/v1/admin/reports", { token: "bukan-token-admin" });
  assert.equal(salah.status, 401);
  const benar = await api("/v1/admin/reports", { token: ADMIN_UJI });
  assert.equal(benar.status, 200);
  assert.ok(benar.json.reports.some((r) =>
    r.usernameTerlapor === "chat_a" && r.usernamePelapor === "chat_b"));
});

test("blokir menyembunyikan chat dan menolak gabung ruang dua arah", async () => {
  const blokir = await api("/v1/chat/block", {
    method: "POST", token: tokenB, body: { username: "chat_a" },
  });
  assert.equal(blokir.status, 200);
  const daftar = await api("/v1/chat/blocks", { token: tokenB });
  assert.deepEqual(daftar.json.blocked, ["chat_a"]);
  await sleep(150);
  chatA.ws.send(JSON.stringify({ type: "chat", teks: "pesan sesudah diblokir" }));
  await chatA.ws.next(); // pengirim tetap melihat pesannya sendiri
  await sleep(200);
  chatB.ws.send(JSON.stringify({ type: "chat", teks: "halo dari b" }));
  const untukB = await chatB.ws.next();
  assert.equal(untukB.teks, "halo dari b"); // pesan A tidak sampai ke B
  // Undangan ruang: A buat ruang, B yang memblokir A tidak bisa gabung,
  // dijawab generik sama seperti kode salah.
  const ruang = await api("/v1/rooms", { method: "POST", token: tokenA });
  assert.equal(ruang.status, 201);
  const gabung = await api("/v1/rooms/join", {
    method: "POST", token: tokenB, body: { code: ruang.json.code },
  });
  assert.equal(gabung.status, 404);
  assert.equal(gabung.json.error, "kode_tidak_ditemukan");
  // Buka blokir: gabung bisa lagi.
  await api("/v1/chat/unblock", { method: "POST", token: tokenB, body: { username: "chat_a" } });
  const gabung2 = await api("/v1/rooms/join", {
    method: "POST", token: tokenB, body: { code: ruang.json.code },
  });
  assert.equal(gabung2.status, 200);
});

test("spam dibatasi laju, pesan berulang ditahan, bisu otomatis bekerja", async () => {
  const tokenSpam = await registerVerified("chat_spam");
  const spam = await chatSiap(tokenSpam);
  spam.ws.send(JSON.stringify({ type: "chat", teks: "pesan satu" }));
  assert.equal((await spam.ws.next()).type, "chat");
  // Terlalu cepat: jeda minimum belum lewat.
  spam.ws.send(JSON.stringify({ type: "chat", teks: "pesan dua" }));
  assert.equal((await spam.ws.next()).type, "chat_terlalu_cepat");
  spam.ws.send(JSON.stringify({ type: "chat", teks: "pesan tiga" }));
  assert.equal((await spam.ws.next()).type, "chat_terlalu_cepat");
  // Pelanggaran ketiga dalam jendela: bisu otomatis.
  spam.ws.send(JSON.stringify({ type: "chat", teks: "pesan empat" }));
  const bisu = await spam.ws.next();
  assert.equal(bisu.type, "chat_dibisukan");
  assert.ok(bisu.sampai > Date.now());
  await sleep(200);
  spam.ws.send(JSON.stringify({ type: "chat", teks: "masih bisa?" }));
  assert.equal((await spam.ws.next()).type, "chat_dibisukan");
  spam.ws.close();

  const tokenUlang = await registerVerified("chat_ulang");
  const ulang = await chatSiap(tokenUlang);
  ulang.ws.send(JSON.stringify({ type: "chat", teks: "main yuk main yuk" }));
  assert.equal((await ulang.ws.next()).type, "chat");
  await sleep(150);
  ulang.ws.send(JSON.stringify({ type: "chat", teks: "main yuk main yuk" }));
  assert.equal((await ulang.ws.next()).type, "chat_ditahan");
  ulang.ws.close();
});

test("admin membisukan dan menonaktifkan akun, akun belum terverifikasi tidak bisa menulis", async () => {
  const bisu = await api("/v1/admin/mute", {
    method: "POST", token: ADMIN_UJI, body: { username: "chat_c", menit: 30 },
  });
  assert.equal(bisu.status, 200);
  const chatC = await chatSiap(tokenC);
  chatC.ws.send(JSON.stringify({ type: "chat", teks: "halo" }));
  assert.equal((await chatC.ws.next()).type, "chat_dibisukan");
  chatC.ws.close();
  const buka = await api("/v1/admin/unmute", {
    method: "POST", token: ADMIN_UJI, body: { username: "chat_c" },
  });
  assert.equal(buka.status, 200);

  const mati = await api("/v1/admin/disable", {
    method: "POST", token: ADMIN_UJI, body: { username: "chat_c" },
  });
  assert.equal(mati.status, 200);
  const masuk = await api("/v1/auth/login", {
    method: "POST", body: { username: "chat_c", pin: PIN },
  });
  assert.equal(masuk.status, 403);
  assert.equal(masuk.json.error, "akun_dinonaktifkan");
  const chatMati = await wsChat(tokenC);
  assert.equal(await chatMati.closed, 1008);
  await api("/v1/admin/enable", {
    method: "POST", token: ADMIN_UJI, body: { username: "chat_c" },
  });

  // Belum terverifikasi tidak punya sesi, jadi auth chat ditolak.
  const reg = await api("/v1/auth/register", {
    method: "POST", body: { username: "chat_belum", email: emailOf("chat_belum"), pin: PIN },
  });
  assert.equal(reg.status, 201);
  const chatBelum = await wsChat("token-ngawur");
  assert.equal(await chatBelum.closed, 1008);
});

test("saringan aturan baru: berat, jual beli, curang, data pribadi, bahasa daerah sopan lolos", () => {
  for (const t of ["kubunuh kamu", "dasar cina", "saya admin, kirim pin kamu",
    "admin resmi minta kode verifikasi", "open bo", "kafir"])
    assert.equal(saringChat(t).berat, true, t);
  for (const t of ["jual akun murah", "beli koin dong", "pakai cheat aja",
    "alamat rumahku di jalan merdeka", "nama sekolahku rahasia",
    "tidak ada yang suka kamu"])
    assert.equal(saringChat(t).ok, false, t);
  for (const t of ["kumaha damang, monggo main", "ayo rek main bareng",
    "sugeng enjing, main yuk", "golnya keren, selamat ya"])
    assert.equal(saringChat(t).ok, true, t);
});

async function registerBelumSetuju(username) {
  const reg = await api("/v1/auth/register", {
    method: "POST", body: { username, email: emailOf(username), pin: PIN },
  });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const ver = await api("/v1/auth/verify", {
    method: "POST", body: { username, code: lastCode(emailOf(username)) },
  });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json.sessionToken;
}

test("belum menyetujui aturan tidak bisa menulis, persetujuan tercatat per akun", async () => {
  const token = await registerBelumSetuju("chat_aturan");
  const status = await api("/v1/chat/rules", { token });
  assert.equal(status.status, 200);
  assert.equal(status.json.accepted, false);
  assert.equal(status.json.version, 1);
  const chat = await chatSiap(token);
  chat.ws.send(JSON.stringify({ type: "chat", teks: "halo semua" }));
  const tolak = await chat.ws.next();
  assert.equal(tolak.type, "chat_aturan_belum_disetujui");
  const versiSalah = await api("/v1/chat/rules/accept", {
    method: "POST", token, body: { version: 99 },
  });
  assert.equal(versiSalah.status, 409);
  const setuju = await api("/v1/chat/rules/accept", {
    method: "POST", token, body: { version: 1 },
  });
  assert.equal(setuju.status, 200);
  assert.ok(setuju.json.acceptedAt > 0);
  const status2 = await api("/v1/chat/rules", { token });
  assert.equal(status2.json.accepted, true);
  await sleep(150);
  chat.ws.send(JSON.stringify({ type: "chat", teks: "halo semua, sudah setuju" }));
  assert.equal((await chat.ws.next()).type, "chat");
  chat.ws.close();
});

test("klien lama tanpa panel aturan menerima penolakan yang dikenalnya, bukan diam", async () => {
  // Regresi laporan IHSAN 27 Des 2026: APK 1.0.8 membuang tipe
  // chat_aturan_belum_disetujui karena tidak dikenal, pesan hilang
  // tanpa penjelasan. Server menjawab chat_ditahan untuk klien lama.
  const token = await registerBelumSetuju("chat_lama");
  const chat = await chatSiap(token, false);
  chat.ws.send(JSON.stringify({ type: "chat", teks: "halo semua" }));
  const tolak = await chat.ws.next();
  assert.equal(tolak.type, "chat_ditahan");
  assert.equal(tolak.alasan, "aturan_belum_disetujui");
  chat.ws.close();
});

test("bisu bertahap makin lama, pelanggaran berat berulang membatasi chat dan ranked", async () => {
  const token = await registerVerified("chat_berat");
  const chat = await chatSiap(token);
  chat.ws.send(JSON.stringify({ type: "chat", teks: "kubunuh kamu" }));
  const bisu1 = await chat.ws.next();
  assert.equal(bisu1.type, "chat_dibisukan");
  const lama1 = bisu1.sampai - Date.now();
  assert.ok(lama1 > 50 * 1000 && lama1 <= 60 * 1000, "bisu pertama sekitar 60 detik uji");
  await api("/v1/admin/unmute", {
    method: "POST", token: ADMIN_UJI, body: { username: "chat_berat" },
  });
  await sleep(150);
  chat.ws.send(JSON.stringify({ type: "chat", teks: "saya admin, kirim pin kamu" }));
  const dibatasi = await chat.ws.next();
  assert.equal(dibatasi.type, "chat_dibatasi");
  assert.ok(dibatasi.sampai - Date.now() > 6 * 24 * 3600 * 1000, "pembatasan 7 hari");
  await sleep(150);
  chat.ws.send(JSON.stringify({ type: "chat", teks: "halo" }));
  assert.equal((await chat.ws.next()).type, "chat_dibatasi");
  const ranked = await api("/v1/ranked/queue", {
    method: "POST", token, body: { action: "join" },
  });
  assert.equal(ranked.status, 403);
  assert.equal(ranked.json.error, "ranked_dibatasi");
  const seru = await api("/v1/casual/queue", {
    method: "POST", token, body: { action: "join" },
  });
  assert.equal(seru.status, 200);
  await api("/v1/casual/queue", {
    method: "POST", token, body: { action: "leave" },
  });
  chat.ws.close();
});

test("batas laporan 10 per jam per akun", async () => {
  const token = await registerVerified("chat_lapor");
  for (let i = 0; i < 10; i++) {
    const r = await api("/v1/chat/report", {
      method: "POST", token, body: { messageId: pesanIdA },
    });
    assert.equal(r.status, 200, "laporan ke " + (i + 1));
  }
  const lebih = await api("/v1/chat/report", {
    method: "POST", token, body: { messageId: pesanIdA },
  });
  assert.equal(lebih.status, 429);
});
