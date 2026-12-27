// Regresi audit lanjutan server online: win-trading akun sendiri,
// pemangkasan riwayat dan kotak hadiah, migrasi indeks unik Postgres,
// dan flag perubahan platform sesi.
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
const tunggu = (ms) => new Promise((r) => setTimeout(r, ms));

async function api(path, { method = "GET", token, body, headers = {} } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}), ...headers },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
async function verified(u, platform = "mobile", headers = {}) {
  const reg = await api("/v1/auth/register", { method: "POST",
    body: { username: u, email: u + "@uji.example", pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const code = [...mailer.sent].reverse()
    .find((m) => m.to === u + "@uji.example").text.match(/\b([0-9]{6})\b/)[1];
  const ver = await api("/v1/auth/verify", { method: "POST", headers,
    body: { username: u, code, platform } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json;
}
// Satu laga ranked tuntas lewat antrean dan laporan dua pemain.
// pemenang: username pemenang atau "seri".
async function lagaRanked(tokenA, namaA, tokenB, namaB, pemenang) {
  let r = await api("/v1/ranked/queue", { method: "POST", token: tokenA, body: {} });
  assert.equal(r.json.status, "menunggu", JSON.stringify(r.json));
  r = await api("/v1/ranked/queue", { method: "POST", token: tokenB, body: {} });
  assert.equal(r.json.status, "berpasangan", JSON.stringify(r.json));
  const code = r.json.code;
  const skorA = pemenang === "seri" ? 2 : pemenang === namaA ? 3 : 1;
  const skorB = pemenang === "seri" ? 2 : pemenang === namaB ? 3 : 1;
  r = await api("/v1/ranked/result", { method: "POST", token: tokenA,
    body: { code, pemenang, skorSaya: skorA, skorLawan: skorB } });
  assert.equal(r.json.status, "menunggu_lawan", JSON.stringify(r.json));
  r = await api("/v1/ranked/result", { method: "POST", token: tokenB,
    body: { code, pemenang, skorSaya: skorB, skorLawan: skorA } });
  assert.equal(r.json.status, "dicatat", JSON.stringify(r.json));
  await tunggu(120); // pasangan antrean kedaluwarsa, boleh antre lagi
  return r.json;
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit-lanjutan-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0, roomTtlMs: 80,
    adminToken: "admintest123" });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

test("win-trading lawan sama: poin berhenti sesudah 3 laga, lawan lain tetap berpoin", async () => {
  const a = (await verified("farm_a")).sessionToken;
  const b = (await verified("farm_b")).sessionToken;
  // Tiga kemenangan pertama melawan lawan yang sama berpoin penuh.
  for (let i = 0; i < 3; i++)
    await lagaRanked(a, "farm_a", b, "farm_b", "farm_a");
  let me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1075);
  me = await api("/v1/ranked/me", { token: b });
  assert.equal(me.json.poin, 940);
  // Kemenangan keempat melawan akun kedua yang sama tidak memanen
  // poin lagi dan yang kalah tidak ikut dihukum; menang tetap tercatat.
  await lagaRanked(a, "farm_a", b, "farm_b", "farm_a");
  me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1075, "poin lawan sama dibatasi");
  assert.equal(me.json.menang, 4, "hasil laga tetap tercatat");
  me = await api("/v1/ranked/me", { token: b });
  assert.equal(me.json.poin, 940, "yang kalah tidak dihukum sesudah batas");
  assert.equal(me.json.kalah, 4);
  // Seri berulang melawan lawan yang sama juga tidak memanen poin.
  await lagaRanked(a, "farm_a", b, "farm_b", "seri");
  me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1075);
  // Riwayat menandai batasnya dan tidak membocorkan id akun lawan.
  const riwayat = await api("/v1/history", { token: a });
  assert.equal(riwayat.json.riwayat[0].poin, 0);
  assert.equal(riwayat.json.riwayat[0].poinDibatasi, true);
  assert.ok(!("lawanId" in riwayat.json.riwayat[0]));
  // Lawan berbeda tetap berpoin penuh: pemain sah tidak dihukum.
  const c = (await verified("farm_c")).sessionToken;
  await lagaRanked(a, "farm_a", c, "farm_c", "farm_a");
  me = await api("/v1/ranked/me", { token: a });
  assert.equal(me.json.poin, 1100);
});
