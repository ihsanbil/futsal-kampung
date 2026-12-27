// Platform melekat pada sesi dan ranked dipisah per platform.
// Aturan tetap IHSAN: pemain online PC dan mobile tidak bisa
// dipertemukan di ranked. Ruang teman tetap boleh lintas platform.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

let app, base, mailer;
const PIN = "84729163";
const emailOf = (u) => `${u}@uji.example`;

async function api(path, { method = "GET", token, body, headers = {} } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: {
      "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}),
      ...headers,
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
function lastCode(to) {
  const mail = [...mailer.sent].reverse().find((m) => m.to === to);
  return mail.text.match(/\b([0-9]{6})\b/)[1];
}
async function registerVerified(username, platform) {
  const reg = await api("/v1/auth/register", {
    method: "POST", body: { username, email: emailOf(username), pin: PIN },
  });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const ver = await api("/v1/auth/verify", {
    method: "POST",
    body: { username, code: lastCode(emailOf(username)), platform },
  });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  assert.equal(ver.json.platform, platform);
  const setuju = await api("/v1/chat/rules/accept", {
    method: "POST", token: ver.json.sessionToken, body: { version: 1 },
  });
  assert.equal(setuju.status, 200, JSON.stringify(setuju.json));
  return ver.json.sessionToken;
}
function wsChat(token) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws/chat");
    const queue = [];
    const waiters = [];
    ws.onmessage = (ev) => {
      const item = JSON.parse(ev.data);
      const i = waiters.findIndex((w) => w.cocok(item));
      if (i >= 0) waiters.splice(i, 1)[0].res(item);
      else queue.push(item);
    };
    ws.tunggu = (type, timeoutMs = 3000) => new Promise((res, rej) => {
      const i = queue.findIndex((m) => m.type === type);
      if (i >= 0) return res(queue.splice(i, 1)[0]);
      const t = setTimeout(() => rej(new Error("timeout menunggu " + type)), timeoutMs);
      waiters.push({ cocok: (m) => m.type === type,
        res: (v) => { clearTimeout(t); res(v); } });
    });
    ws.onopen = () => {
      ws.send(JSON.stringify({ type: "auth", sessionToken: token }));
      resolve(ws);
    };
    ws.onerror = reject;
  });
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-platform-"));
  mailer = new CaptureMailer();
  app = await createApp({
    port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0, chatMinIntervalMs: 10, chatMaxPerMinute: 30,
  });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

let tokenPc, tokenHp, tokenPc2, tokenHp2;

test("platform sesi tampil di chat global dan daftar teman", async () => {
  tokenPc = await registerVerified("plat_pc", "pc");
  tokenHp = await registerVerified("plat_hp", "mobile");
  const wsPc = await wsChat(tokenPc);
  await wsPc.tunggu("riwayat");
  const wsHp = await wsChat(tokenHp);
  await wsHp.tunggu("riwayat");
  wsPc.send(JSON.stringify({ type: "chat", teks: "halo dari pc", platform: "mobile" }));
  const pesan = await wsHp.tunggu("chat");
  assert.equal(pesan.username, "plat_pc");
  // Klaim platform di pesan diabaikan, yang tampil platform sesi.
  assert.equal(pesan.platform, "pc");
  wsHp.send(JSON.stringify({ type: "chat", teks: "halo dari hp" }));
  let pesan2 = await wsPc.tunggu("chat");
  if (pesan2.username !== "plat_hp") pesan2 = await wsPc.tunggu("chat");
  assert.equal(pesan2.platform, "mobile");
  // Berteman lintas platform tetap boleh.
  let r = await api("/v1/friends/request", {
    method: "POST", token: tokenPc, body: { username: "plat_hp" },
  });
  assert.equal(r.json.status, "menunggu");
  const undang = await wsHp.tunggu("undangan_teman");
  assert.equal(undang.platform, "pc");
  r = await api("/v1/friends/respond", {
    method: "POST", token: tokenHp, body: { username: "plat_pc", terima: true },
  });
  assert.equal(r.status, 200);
  r = await api("/v1/friends", { token: tokenHp });
  assert.deepEqual(r.json.teman,
    [{ username: "plat_pc", online: true, platform: "pc" }]);
  wsPc.close();
  wsHp.close();
});

test("ranked PC dan mobile tidak pernah dipasangkan", async () => {
  tokenPc2 = await registerVerified("plat_pc2", "pc");
  tokenHp2 = await registerVerified("plat_hp2", "mobile");
  // PC masuk antrean, mobile masuk antrean: dua duanya menunggu,
  // tidak dipasangkan walau antrean sebelah ada isinya.
  let r = await api("/v1/ranked/queue", {
    method: "POST", token: tokenPc, body: { action: "join", platform: "mobile" },
  });
  assert.equal(r.json.status, "menunggu");
  assert.equal(r.json.platform, "pc", "platform antrean dari sesi, bukan badan");
  r = await api("/v1/ranked/queue", {
    method: "POST", token: tokenHp, body: { action: "join" },
  });
  assert.equal(r.json.status, "menunggu");
  assert.equal(r.json.platform, "mobile");
  r = await api("/v1/ranked/queue", { token: tokenPc });
  assert.equal(r.json.status, "menunggu");
  // PC kedua datang: berpasangan dengan PC pertama, bukan mobile.
  r = await api("/v1/ranked/queue", {
    method: "POST", token: tokenPc2, body: { action: "join" },
  });
  assert.equal(r.json.status, "berpasangan");
  assert.equal(r.json.lawan.username, "plat_pc");
  assert.equal(r.json.lawan.platform, "pc");
  r = await api("/v1/ranked/queue", { token: tokenPc });
  assert.equal(r.json.status, "berpasangan");
  assert.equal(r.json.lawan.username, "plat_pc2");
  assert.equal(r.json.lawan.platform, "pc");
  // Mobile masih menunggu sampai mobile kedua datang.
  r = await api("/v1/ranked/queue", { token: tokenHp });
  assert.equal(r.json.status, "menunggu");
  r = await api("/v1/ranked/queue", {
    method: "POST", token: tokenHp2, body: { action: "join" },
  });
  assert.equal(r.json.status, "berpasangan");
  assert.equal(r.json.lawan.username, "plat_hp");
  assert.equal(r.json.lawan.platform, "mobile");
});

test("klaim platform kalah dari User-Agent yang dikenal", async () => {
  // Klien web yang mengaku mobile dari peramban Windows tetap PC,
  // dan sebaliknya mengaku PC dari Android tetap mobile. Platform
  // sesi ditentukan server, bukan badan permintaan, bila perangkat
  // bisa dikenali dari User-Agent.
  let r = await api("/v1/auth/login", { method: "POST",
    headers: { "user-agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36" },
    body: { username: "plat_pc", pin: PIN, platform: "mobile" } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.equal(r.json.platform, "pc", "klaim mobile dari Windows ditolak server");
  r = await api("/v1/auth/login", { method: "POST",
    headers: { "user-agent": "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/120 Mobile Safari/537.36" },
    body: { username: "plat_hp", pin: PIN, platform: "pc" } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.equal(r.json.platform, "mobile", "klaim pc dari Android ditolak server");
  // Klien asli Godot tidak menyebut sistem operasi di User-Agent;
  // di jalur itu klaim klien masih dipakai dan belum bisa dibuktikan
  // server tanpa atestasi perangkat dari klien.
  r = await api("/v1/auth/login", { method: "POST",
    headers: { "user-agent": "GodotEngine/4.3.stable.official" },
    body: { username: "plat_pc", pin: PIN, platform: "pc" } });
  assert.equal(r.json.platform, "pc");
});

test("ruang teman lintas platform tetap boleh dan lawan terlihat", async () => {
  const buat = await api("/v1/rooms", { method: "POST", token: tokenPc, body: {} });
  assert.equal(buat.status, 201);
  assert.equal(buat.json.platform, "pc");
  const gabung = await api("/v1/rooms/join", {
    method: "POST", token: tokenHp, body: { code: buat.json.code },
  });
  assert.equal(gabung.status, 200, JSON.stringify(gabung.json));
  assert.deepEqual(gabung.json.lawan, { username: "plat_pc", platform: "pc" });
});
