// Dua mode online yang jelas berbeda, aturan tetap IHSAN 26 Des 2026.
// Seru-seruan: santai, boleh lintas platform, tanpa poin.
// Ranked: PC hanya ketemu PC, mobile hanya ketemu mobile, poin per
// akun per platform hanya berubah dari laga ranked sesama platform.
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

async function api(path, { method = "GET", token, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}) },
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
    method: "POST", body: { username, email: emailOf(username), pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const ver = await api("/v1/auth/verify", {
    method: "POST", body: { username, code: lastCode(emailOf(username)), platform } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json.sessionToken;
}
const antre = (mode, token) => api(`/v1/${mode}/queue`, {
  method: "POST", token, body: { action: "join" } });
const poin = async (token) => (await api("/v1/ranked/me", { token })).json;

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-mode-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer, resendCooldownMs: 0, hasilMinMs: 0 });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

let pc, hp, pc2;
test("seru-seruan PC dan mobile berpasangan, poin tidak berubah", async () => {
  pc = await registerVerified("mode_pc", "pc");
  hp = await registerVerified("mode_hp", "mobile");
  pc2 = await registerVerified("mode_pc2", "pc");
  assert.equal((await poin(pc)).poin, 1000);
  let r = await antre("casual", pc);
  assert.equal(r.json.status, "menunggu");
  assert.equal(r.json.mode, "seru");
  r = await antre("casual", hp);
  assert.equal(r.json.status, "berpasangan", "lintas platform boleh di seru-seruan");
  assert.equal(r.json.lawan.username, "mode_pc");
  assert.equal(r.json.lawan.platform, "pc");
  // Hasil seru-seruan tidak ada jalurnya mengubah poin ranked.
  r = await api("/v1/ranked/result", { method: "POST", token: pc,
    body: { code: r.json.code, pemenang: "mode_pc" } });
  assert.equal(r.status, 404);
  assert.equal((await poin(pc)).poin, 1000);
  assert.equal((await poin(hp)).poin, 1000);
});

test("ranked PC dan mobile tidak pernah dipasangkan, poin sesama platform", async () => {
  // Pasangan seru-seruan ditutup dulu: satu akun hanya boleh punya
  // satu kehadiran, antre ranked selagi berpasangan seru ditolak.
  let r = await api("/v1/casual/queue", {
    method: "POST", token: pc, body: { action: "leave" } });
  assert.equal(r.json.status, "keluar");
  r = await api("/v1/casual/queue", { token: hp });
  assert.equal(r.json.status, "keluar", "lawan seru tidak ditinggal hantu");
  r = await antre("ranked", pc);
  assert.equal(r.json.status, "menunggu");
  assert.equal(r.json.mode, "ranked");
  r = await antre("ranked", hp);
  assert.equal(r.json.status, "menunggu", "mobile tidak diambil antrean PC");
  assert.equal(r.json.mode, "ranked");
  r = await antre("ranked", pc2);
  assert.equal(r.json.status, "berpasangan");
  assert.equal(r.json.mode, "ranked",
    "klien wajib tahu pasangan ini Ranked, bukan Seru-seruan");
  assert.equal(r.json.platform, "pc");
  assert.equal(r.json.lawan.platform, "pc");
  assert.equal(r.json.lawan.username, "mode_pc");
  const code = r.json.code;
  // Laporan satu pihak belum mengubah poin.
  r = await api("/v1/ranked/result", { method: "POST", token: pc2,
    body: { code, pemenang: "mode_pc2", skorSaya: 3, skorLawan: 1 } });
  assert.equal(r.json.status, "menunggu_lawan");
  assert.equal((await poin(pc2)).poin, 1000);
  // Laporan beda ditolak, poin tetap.
  r = await api("/v1/ranked/result", { method: "POST", token: pc,
    body: { code, pemenang: "mode_pc", skorSaya: 2, skorLawan: 1 } });
  assert.equal(r.status, 409);
  assert.equal((await poin(pc)).poin, 1000);
  // Dua laporan sama: menang naik, kalah turun, sekali saja.
  await api("/v1/ranked/result", { method: "POST", token: pc,
    body: { code, pemenang: "mode_pc2", skorSaya: 1, skorLawan: 3 } });
  r = await api("/v1/ranked/result", { method: "POST", token: pc2,
    body: { code, pemenang: "mode_pc2", skorSaya: 3, skorLawan: 1 } });
  assert.equal(r.json.status, "dicatat");
  assert.equal(r.json.poin, 1025);
  assert.equal((await poin(pc)).poin, 980);
  r = await api("/v1/ranked/result", { method: "POST", token: pc2,
    body: { code, pemenang: "mode_pc2", skorSaya: 3, skorLawan: 1 } });
  assert.equal(r.json.status, "sudah_dicatat");
  assert.equal((await poin(pc2)).poin, 1025, "tidak dobel");
  // Hasil sudah tercatat: antre lagi bebas tanpa menunggu pasangan
  // kedaluwarsa, ruang laga selesai ditutup untuk dua sisi.
  r = await antre("ranked", pc);
  assert.equal(r.json.status, "menunggu");
  await api("/v1/ranked/queue", {
    method: "POST", token: pc, body: { action: "leave" } });
  r = await api("/v1/ranked/queue", { token: pc2 });
  assert.equal(r.json.status, "keluar");
  // Poin mobile pemain PC tidak ikut berubah: platform terpisah.
  assert.equal((await poin(hp)).poin, 1000);
  // Mobile masih menunggu di ranked, tidak dipasangkan dengan PC.
  r = await api("/v1/ranked/queue", { token: hp });
  assert.equal(r.json.status, "menunggu");
});

test("leaderboard terpisah per platform, peringkatku tampil, email tidak tampil", async () => {
  let r = await api("/v1/ranked/leaderboard?platform=pc", { token: pc });
  assert.equal(r.status, 200);
  assert.equal(r.json.platform, "pc");
  assert.deepEqual(r.json.papan.map((x) => x.username), ["mode_pc2", "mode_pc"]);
  assert.equal(r.json.papan[0].peringkat, 1);
  assert.equal(r.json.papan[0].poin, 1025);
  assert.equal(r.json.papan[0].tingkat, "Gang");
  assert.equal(r.json.papan[0].menang, 1);
  assert.equal(r.json.papan[1].kalah, 1);
  assert.equal(r.json.papan[1].saya, true);
  assert.equal(r.json.saya.peringkat, 2);
  assert.equal(JSON.stringify(r.json).includes("@uji.example"), false);
  // Papan HP kosong: pemain PC tidak masuk, peringkatku belum ada.
  r = await api("/v1/ranked/leaderboard?platform=mobile", { token: hp });
  assert.equal(r.json.platform, "mobile");
  assert.deepEqual(r.json.papan, []);
  assert.equal(r.json.saya.peringkat, null);
  assert.equal(r.json.saya.poin, 1000);
  // Tanpa masuk akun tidak bisa membaca papan.
  r = await api("/v1/ranked/leaderboard");
  assert.equal(r.status, 401);
});
