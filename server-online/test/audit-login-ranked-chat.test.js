// Regresi audit 28 Des 2026: batas login per akun tidak bisa dilewati
// variasi huruf username, skor ranked wajib disepakati dua pemain,
// dan auth chat WebSocket ganda tidak menggandakan koneksi.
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

async function api(path, { method = "GET", token, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
async function verified(u) {
  const email = u.toLowerCase() + "@uji.example";
  const reg = await api("/v1/auth/register", { method: "POST",
    body: { username: u, email, pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const code = [...mailer.sent].reverse()
    .find((m) => m.to === email).text.match(/\b([0-9]{6})\b/)[1];
  const ver = await api("/v1/auth/verify", { method: "POST",
    body: { username: u, code, platform: "mobile" } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json;
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit-login-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0,
    loginDelayBaseMs: 1, loginDelayMaxMs: 2,
    chatMinIntervalMs: 10 });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

test("batas login per akun tidak dilewati variasi huruf besar kecil username", async () => {
  await verified("KunciHuruf");
  // Pencarian akun tidak peka huruf, jadi semua variasi ini akun yang
  // sama dan wajib berbagi satu jatah kegagalan login yang sama.
  const variasi = ["kuncihuruf", "KUNCIHURUF", "Kuncihuruf",
    "kUNCIHURUF", "kunciHuruf"];
  for (const username of variasi) {
    const r = await api("/v1/auth/login", { method: "POST",
      body: { username, pin: "11122233" } });
    assert.equal(r.status, 401, username + " " + JSON.stringify(r.json));
  }
  const keenam = await api("/v1/auth/login", { method: "POST",
    body: { username: "KUNCIhuruf", pin: "11122233" } });
  assert.equal(keenam.status, 429,
    "percobaan keenam akun yang sama wajib dibatasi: " +
    JSON.stringify(keenam.json));
});

test("skor ranked beda tidak dicatat walau pemenangnya sama", async () => {
  const a = (await verified("skor_a")).sessionToken;
  const b = (await verified("skor_b")).sessionToken;
  let r = await api("/v1/ranked/queue", { method: "POST", token: a, body: {} });
  assert.equal(r.json.status, "menunggu", JSON.stringify(r.json));
  r = await api("/v1/ranked/queue", { method: "POST", token: b, body: {} });
  assert.equal(r.json.status, "berpasangan", JSON.stringify(r.json));
  const code = r.json.code;
  // A mengaku menang 30-29, B mengaku A menang 1-0. Pemenang sama
  // tetapi skornya beda: riwayat dan gol misi tidak boleh dicatat
  // dari angka pelapor terakhir yang belum disepakati lawan.
  r = await api("/v1/ranked/result", { method: "POST", token: a,
    body: { code, pemenang: "skor_a", skorSaya: 30, skorLawan: 29 } });
  assert.equal(r.json.status, "menunggu_lawan", JSON.stringify(r.json));
  r = await api("/v1/ranked/result", { method: "POST", token: b,
    body: { code, pemenang: "skor_a", skorSaya: 0, skorLawan: 1 } });
  assert.equal(r.status, 409, JSON.stringify(r.json));
  assert.equal(r.json.error, "hasil_beda");
  r = await api("/v1/ranked/me", { token: a });
  assert.equal(r.json.poin, 1000, "poin tidak berubah sebelum skor sepakat");
  r = await api("/v1/history", { token: a });
  assert.equal(r.json.riwayat.length, 0, "riwayat belum dicatat");
  // Laporan ulang dengan skor yang benar benar sama baru dicatat.
  r = await api("/v1/ranked/result", { method: "POST", token: a,
    body: { code, pemenang: "skor_a", skorSaya: 2, skorLawan: 1 } });
  assert.equal(r.json.status, "menunggu_lawan", JSON.stringify(r.json));
  r = await api("/v1/ranked/result", { method: "POST", token: b,
    body: { code, pemenang: "skor_a", skorSaya: 1, skorLawan: 2 } });
  assert.equal(r.json.status, "dicatat", JSON.stringify(r.json));
  r = await api("/v1/history", { token: a });
  assert.equal(r.json.riwayat[0].skorSaya, 2);
  assert.equal(r.json.riwayat[0].skorLawan, 1);
});

test("auth chat ganda dalam satu kiriman tidak menggandakan koneksi", async () => {
  const tokenX = (await verified("ganda_x")).sessionToken;
  const tokenY = (await verified("ganda_y")).sessionToken;
  for (const token of [tokenX, tokenY]) {
    const setuju = await api("/v1/chat/rules/accept", { method: "POST",
      token, body: { version: 1 } });
    assert.equal(setuju.status, 200);
  }
  const buka = (token, authGanda) => new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws/chat");
    ws.pesan = [];
    ws.onmessage = (ev) => ws.pesan.push(JSON.parse(ev.data));
    ws.onerror = reject;
    ws.onopen = () => {
      const auth = JSON.stringify({ type: "auth", sessionToken: token,
        aturanChat: true });
      ws.send(auth);
      if (authGanda) ws.send(auth); // frame kedua sebelum auth pertama selesai
      resolve(ws);
    };
  });
  const x = await buka(tokenX, true);
  const y = await buka(tokenY, false);
  await tunggu(400);
  assert.equal(x.pesan.filter((m) => m.type === "riwayat").length, 1,
    "auth ganda hanya dibalas satu riwayat: " + JSON.stringify(x.pesan));
  y.send(JSON.stringify({ type: "chat", teks: "halo dari y" }));
  await tunggu(400);
  assert.equal(x.pesan.filter((m) => m.type === "chat").length, 1,
    "pesan global diterima tepat sekali: " + JSON.stringify(x.pesan));
  x.close();
  y.close();
  await tunggu(100);
});
