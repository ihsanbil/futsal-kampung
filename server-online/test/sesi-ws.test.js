// Pencabutan sesi dan kedaluwarsa sesi terhadap WebSocket yang hidup:
// ruang laga tidak boleh tetap terbuka sesudah sesi pemiliknya dicabut.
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
const PIN_BARU = "73920184";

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
  return mail.text.match(/\b([0-9]{6})\b/)[1];
}
async function registerVerified(username) {
  const email = username + "@uji.example";
  assert.equal((await api("/v1/auth/register", {
    method: "POST", body: { username, email, pin: PIN },
  })).status, 201);
  const ver = await api("/v1/auth/verify", {
    method: "POST", body: { username, code: lastCode(email) },
  });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json.sessionToken;
}
function wsRoom(sessionToken, roomToken) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws");
    ws.closed = new Promise((res) => { ws.onclose = (ev) => res(ev.code); });
    ws.onopen = () => {
      ws.send(JSON.stringify({ type: "auth", sessionToken, roomToken }));
      resolve(ws);
    };
    ws.onerror = reject;
  });
}
async function ruangBerpasangan(namaA, namaB) {
  const tokenA = await registerVerified(namaA);
  const tokenB = await registerVerified(namaB);
  const buat = await api("/v1/rooms", { method: "POST", token: tokenA, body: {} });
  assert.equal(buat.status, 201, JSON.stringify(buat.json));
  const gabung = await api("/v1/rooms/join", {
    method: "POST", token: tokenB, body: { code: buat.json.code },
  });
  assert.equal(gabung.status, 200, JSON.stringify(gabung.json));
  const wsA = await wsRoom(tokenA, buat.json.roomToken);
  const wsB = await wsRoom(tokenB, gabung.json.roomToken);
  await new Promise((r) => setTimeout(r, 150)); // auth dua sisi selesai
  return { tokenA, tokenB, wsA, wsB };
}
async function pastikanTertutup(ws, pesan) {
  const hasil = await Promise.race([
    ws.closed.then((code) => ({ code })),
    new Promise((r) => setTimeout(() => r(null), 2000)),
  ]);
  assert.ok(hasil, pesan);
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-sesi-ws-"));
  mailer = new CaptureMailer();
  app = await createApp({
    port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0,
  });
  base = "http://127.0.0.1:" + (await app.listen()).port;
});
after(async () => { await app.close(); });

test("logout-all menutup ruang WebSocket pemiliknya", async () => {
  const { tokenA, wsA, wsB } = await ruangBerpasangan("sesi_la_a", "sesi_la_b");
  assert.equal((await api("/v1/auth/logout-all",
    { method: "POST", token: tokenA })).status, 200);
  await pastikanTertutup(wsA, "ruang tuan rumah tetap terbuka sesudah logout-all");
  await pastikanTertutup(wsB, "ruang lawan tetap terbuka sesudah logout-all tuan rumah");
});

test("ganti PIN menutup ruang WebSocket pemiliknya", async () => {
  const { tokenA, wsA, wsB } = await ruangBerpasangan("sesi_gp_a", "sesi_gp_b");
  const r = await api("/v1/auth/change-pin", {
    method: "POST", token: tokenA, body: { oldPin: PIN, newPin: PIN_BARU },
  });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  await pastikanTertutup(wsA, "ruang tuan rumah tetap terbuka sesudah ganti PIN");
  await pastikanTertutup(wsB, "ruang lawan tetap terbuka sesudah ganti PIN tuan rumah");
});

test("reset PIN menutup ruang WebSocket pemiliknya", async () => {
  const { wsA, wsB } = await ruangBerpasangan("sesi_rs_a", "sesi_rs_b");
  const email = "sesi_rs_a@uji.example";
  assert.equal((await api("/v1/auth/forgot",
    { method: "POST", body: { email } })).status, 200);
  const r = await api("/v1/auth/reset", {
    method: "POST", body: { email, code: lastCode(email), newPin: PIN_BARU },
  });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  await pastikanTertutup(wsA, "ruang tuan rumah tetap terbuka sesudah reset PIN");
  await pastikanTertutup(wsB, "ruang lawan tetap terbuka sesudah reset PIN tuan rumah");
});
