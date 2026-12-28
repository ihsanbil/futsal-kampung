// Satu akun hanya boleh punya satu kehadiran online: menunggu di satu
// antrean, berpasangan, atau berada di ruang. Leave sesudah
// berpasangan wajib membersihkan ruang untuk dua sisi: sebelum laga
// mulai tanpa hukuman poin, sesudah ranked mulai yang keluar kalah.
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
async function daftar(username) {
  const email = `${username}@uji.example`;
  const reg = await api("/v1/auth/register", {
    method: "POST", body: { username, email, pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const mail = [...mailer.sent].reverse().find((m) => m.to === email);
  const code = mail.text.match(/\b([0-9]{6})\b/)[1];
  const ver = await api("/v1/auth/verify", {
    method: "POST", body: { username, code, platform: "pc" } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json.sessionToken;
}
const antre = (mode, token, action = "join") =>
  api(`/v1/${mode}/queue`, { method: "POST", token, body: { action } });
const statusAntre = (mode, token) => api(`/v1/${mode}/queue`, { token });
const poin = async (token) => (await api("/v1/ranked/me", { token })).json;
function wsRuang(sessionToken, roomToken) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws");
    ws.onopen = () => {
      ws.send(JSON.stringify({ type: "auth", sessionToken, roomToken }));
      resolve(ws);
    };
    ws.onerror = reject;
  });
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-antre-ganda-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0 });
  base = `http://127.0.0.1:${(await app.listen()).port}`;
});
after(async () => { await app.close(); });

test("menunggu satu mode tidak bisa antre mode lain, leave matched belum mulai bersih tanpa poin", async () => {
  const a = await daftar("ganda_a");
  const b = await daftar("ganda_b");
  const c = await daftar("ganda_c");
  let r = await antre("casual", a);
  assert.equal(r.json.status, "menunggu");
  r = await antre("ranked", a);
  assert.equal(r.status, 409, "seru menunggu + ranked ditolak");
  assert.equal(r.json.error, "laga_berjalan");
  assert.equal((await statusAntre("casual", a)).json.status, "menunggu",
    "antrean seru asal tidak hilang oleh percobaan ranked");
  assert.equal((await statusAntre("ranked", a)).json.status, "keluar");

  r = await antre("ranked", b);
  assert.equal(r.json.status, "menunggu");
  r = await antre("casual", b);
  assert.equal(r.status, 409, "ranked menunggu + seru ditolak");
  // Sesi platform sebelah akun yang sama juga tidak bisa antre
  // ranked kedua selagi antrean ranked pertama masih menunggu.
  const loginHp = await api("/v1/auth/login", { method: "POST",
    body: { username: "ganda_b", pin: PIN, platform: "mobile" } });
  assert.equal(loginHp.status, 200, JSON.stringify(loginHp.json));
  r = await antre("ranked", loginHp.json.sessionToken);
  assert.equal(r.status, 409, "ranked PC menunggu + ranked mobile ditolak");

  // Leave saat menunggu membebaskan akun untuk mode lain.
  r = await antre("casual", a, "leave");
  assert.equal(r.json.status, "keluar");
  r = await antre("ranked", a);
  assert.equal(r.json.status, "berpasangan");
  assert.equal(r.json.lawan.username, "ganda_b");
  const code = r.json.code;

  // Leave sesudah berpasangan tetapi sebelum dua sisi tersambung:
  // ruang tutup untuk dua sisi, lawan tidak ditinggal hantu, poin tetap.
  r = await antre("ranked", a, "leave");
  assert.equal(r.json.status, "keluar");
  assert.equal((await statusAntre("ranked", a)).json.status, "keluar");
  assert.equal((await statusAntre("ranked", b)).json.status, "keluar",
    "lawan tidak lagi berpasangan dengan ruang mati");
  assert.equal((await poin(a)).poin, 1000);
  assert.equal((await poin(b)).poin, 1000);
  r = await api("/v1/ranked/result", { method: "POST", token: b,
    body: { code, pemenang: "ganda_b", skorSaya: 3, skorLawan: 1 } });
  assert.equal(r.status, 404, "hasil pasangan yang dibatalkan tidak bisa dilaporkan");
  // Lawan bebas antre lagi dan berpasangan dengan orang berikutnya.
  r = await antre("ranked", b);
  assert.equal(r.json.status, "menunggu");
  r = await antre("ranked", c);
  assert.equal(r.json.status, "berpasangan");
  assert.equal(r.json.lawan.username, "ganda_b");
  await antre("ranked", c, "leave");
  assert.equal((await statusAntre("ranked", b)).json.status, "keluar");
});

test("berpasangan seru tidak bisa antre ranked, buat ruang membersihkan pasangan lawan", async () => {
  const d = await daftar("ganda_d");
  const e = await daftar("ganda_e");
  const f = await daftar("ganda_f");
  const g = await daftar("ganda_g");
  await antre("casual", d);
  let r = await antre("casual", e);
  assert.equal(r.json.status, "berpasangan");
  assert.equal((await antre("ranked", d)).status, 409,
    "sudah berpasangan seru, ranked ditolak");
  assert.equal((await antre("ranked", e)).status, 409);
  // Leave mode yang salah tidak membatalkan pasangan mode lain.
  r = await antre("ranked", e, "leave");
  assert.equal(r.json.status, "keluar");
  assert.equal((await statusAntre("casual", e)).json.status, "berpasangan");
  assert.equal((await statusAntre("casual", d)).json.status, "berpasangan");

  // Buat ruang kode menggantikan pasangan lama secara bersih.
  r = await api("/v1/rooms", { method: "POST", token: e, body: {} });
  assert.equal(r.status, 201, JSON.stringify(r.json));
  const kodeRuang = r.json.code;
  assert.equal((await statusAntre("casual", d)).json.status, "keluar",
    "lawan lama tidak memegang pasangan hantu");
  r = await antre("casual", d);
  assert.equal(r.json.status, "menunggu");
  r = await antre("casual", f);
  assert.equal(r.json.status, "berpasangan");
  assert.equal(r.json.lawan.username, "ganda_d");
  await antre("casual", f, "leave");
  assert.equal((await statusAntre("casual", d)).json.status, "keluar");

  // Berada di ruang kode juga satu kehadiran: tidak bisa antre,
  // baik tuan rumah sendiri maupun tamu yang sudah gabung. Leave
  // antrean tuan rumah yang belum berpasangan tidak menutup ruang
  // kodenya, tamu masih bisa gabung sesudahnya.
  assert.equal((await antre("casual", e)).status, 409);
  await antre("casual", e, "leave");
  assert.equal((await antre("casual", e)).status, 409,
    "ruang kode tuan rumah masih hidup sesudah leave antrean");
  r = await api("/v1/rooms/join", { method: "POST", token: g,
    body: { code: kodeRuang } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.equal((await antre("ranked", g)).status, 409);
  assert.equal((await antre("casual", g)).status, 409);
});

test("gabung ruang kode saat menunggu atau berpasangan membersihkan antrean lama", async () => {
  const j = await daftar("ganda_j");
  const k = await daftar("ganda_k");
  const l = await daftar("ganda_l");
  const m = await daftar("ganda_m");
  const n = await daftar("ganda_n");
  const o = await daftar("ganda_o");

  await antre("casual", j);
  let r = await api("/v1/rooms", { method: "POST", token: k, body: {} });
  r = await api("/v1/rooms/join", { method: "POST", token: j,
    body: { code: r.json.code } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.equal((await statusAntre("casual", j)).json.status, "keluar",
    "entri menunggu lama hilang sesudah gabung ruang");
  r = await antre("casual", l);
  assert.equal(r.json.status, "menunggu",
    "pemain berikutnya tidak dipasangkan dengan hantu di ruang kode");
  await antre("casual", l, "leave");

  await antre("casual", m);
  r = await antre("casual", n);
  assert.equal(r.json.status, "berpasangan");
  r = await api("/v1/rooms", { method: "POST", token: o, body: {} });
  r = await api("/v1/rooms/join", { method: "POST", token: n,
    body: { code: r.json.code } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  assert.equal((await statusAntre("casual", m)).json.status, "keluar",
    "lawan pasangan lama dibersihkan saat n pindah ruang");
});

test("leave ranked sesudah laga mulai: yang keluar kalah, lawan bebas", async () => {
  const h = await daftar("ganda_h");
  const i = await daftar("ganda_i");
  await antre("ranked", h);
  let r = await antre("ranked", i);
  assert.equal(r.json.status, "berpasangan");
  const mI = r.json;
  const mH = (await statusAntre("ranked", h)).json;
  const wsH = await wsRuang(h, mH.roomToken);
  const wsI = await wsRuang(i, mI.roomToken);
  await tunggu(300); // dua sisi tersambung di lobi
  wsH.send(new Uint8Array([4])); wsI.send(new Uint8Array([5]));
  await tunggu(100); // MULAI tuan rumah + SIAP tamu: laga benar mulai
  assert.equal((await antre("casual", h)).status, 409);
  r = await antre("ranked", h, "leave");
  assert.equal(r.json.status, "keluar");
  await tunggu(100);
  assert.equal((await statusAntre("ranked", h)).json.status, "keluar");
  assert.equal((await statusAntre("ranked", i)).json.status, "keluar",
    "lawan tidak tertinggal di ruang mati");
  assert.equal((await poin(h)).poin, 980, "keluar sesudah mulai kalah");
  assert.equal((await poin(h)).kalah, 1);
  assert.equal((await poin(i)).poin, 1025);
  assert.equal((await poin(i)).menang, 1);
  // Dua duanya bebas antre lagi, hukuman tidak dobel.
  assert.equal((await antre("ranked", i)).json.status, "menunggu");
  await antre("ranked", i, "leave");
  assert.equal((await antre("ranked", h)).json.status, "menunggu");
  await antre("ranked", h, "leave");
  assert.equal((await poin(h)).poin, 980);
  wsH.close(); wsI.close();
});

test("bye WebSocket sebelum mulai juga membersihkan status pasangan lawan", async () => {
  const p = await daftar("ganda_p");
  const q = await daftar("ganda_q");
  await antre("casual", p);
  const r = await antre("casual", q);
  assert.equal(r.json.status, "berpasangan");
  const mP = (await statusAntre("casual", p)).json;
  const wsP = await wsRuang(p, mP.roomToken);
  await tunggu(200);
  wsP.send(JSON.stringify({ type: "bye" }));
  await tunggu(200);
  assert.equal((await statusAntre("casual", p)).json.status, "keluar");
  assert.equal((await statusAntre("casual", q)).json.status, "keluar",
    "lawan tidak memegang kode ruang yang sudah tutup");
  wsP.close();
});
