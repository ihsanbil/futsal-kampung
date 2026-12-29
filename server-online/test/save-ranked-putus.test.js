// Dua hal yang dulu merugikan pemain jujur:
// 1. save hasil main offline lama ditolak selamanya,
// 2. laga ranked yang hanya dilaporkan satu pemain tidak diputuskan,
//    bahkan pemenang yang keluar duluan dianggap kalah.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp, jatahSave } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

let app, base, mailer;
const PIN = "84729163";
const TUNGGU = 120;
const tidur = (ms) => new Promise((r) => setTimeout(r, ms));
async function api(path, { method = "GET", token, body } = {}) {
  const res = await fetch(base + path, { method,
    headers: { "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body) });
  return { status: res.status, json: await res.json().catch(() => null) };
}
async function daftar(username) {
  const email = username + "@uji.example";
  assert.equal((await api("/v1/auth/register", { method: "POST",
    body: { username, email, pin: PIN } })).status, 201);
  const mail = [...mailer.sent].reverse().find((m) => m.to === email);
  const ver = await api("/v1/auth/verify", { method: "POST",
    body: { username, code: mail.text.match(/\b([0-9]{6})\b/)[1], platform: "mobile" } });
  assert.equal(ver.status, 200);
  return { username, token: ver.json.sessionToken,
    id: (await app.store.getAccountByUsername(username)).id };
}
before(async () => {
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1", mailer,
    store: new FileStore(join(await mkdtemp(join(tmpdir(), "futsal27-putus-")), "db.json")),
    resendCooldownMs: 0, hasilMinMs: 1, rankedTungguLaporMs: TUNGGU });
  base = "http://127.0.0.1:" + (await app.listen()).port;
});
after(async () => { await app.close(); });

const simpan = (p, baseVersion, save) => api("/v1/save", { method: "PUT",
  token: p.token, body: { baseVersion, save: { versi: 2, ...save } } });
/** Pura-pura kiriman terakhir diterima sekian jam lalu. */
async function mundur(p, jam) {
  const r = await app.store.getFeature("save_jatah", p.id);
  await app.store.putFeature({ ...r, data: { ...r.data, pada: r.data.pada - jam * 3600e3 } });
}
const bintang = (n) => Object.fromEntries([...Array(n).keys()].map((i) => [i, 7]));

test("progres hasil main offline lama akhirnya diterima", async () => {
  const p = await daftar("main_offline");
  assert.equal((await simpan(p, 0, { koin: 100, level: 3 })).status, 200);
  const hasil = { koin: 9100, level: 14, xp: 20, bintang: bintang(12), juara: [1, 2], tingkat_terbuka: 3 };
  assert.equal((await simpan(p, 1, hasil)).status, 422, "melonjak dalam hitungan detik tetap ditolak");
  // Gacha dan hadiah ikut memperbarui save, tetapi tidak boleh
  // mengulang hitungan waktunya dari nol.
  await mundur(p, 6);
  const r = await simpan(p, 1, hasil);
  assert.equal(r.status, 200, JSON.stringify(r.json));
});

test("jatah koin tetap mengikuti laju per jam", async () => {
  const p = await daftar("laju_koin");
  assert.equal((await simpan(p, 0, { koin: 0 })).status, 200);
  assert.equal((await simpan(p, 1, { koin: 5000 })).status, 200);
  assert.equal((await simpan(p, 2, { koin: 5500 })).status, 422, "jatah jam ini habis");
  await mundur(p, 1);
  assert.equal((await simpan(p, 2, { koin: 10000 })).status, 200);
  assert.equal((await simpan(p, 3, { koin: 10600 })).status, 422);
  // Libur setahun pun tidak membuka lonjakan koin tanpa batas.
  assert.equal(jatahSave(app.cfg, { pada: 0, koin: 0 }, 9e12).maxCoinGainPerSave, app.cfg.maxCoinJatah);
});

test("akun lama tanpa catatan jatah tidak ikut tersangkut", async () => {
  const p = await daftar("akun_lama");
  assert.equal((await simpan(p, 0, { koin: 0 })).status, 200);
  await app.store.deleteFeature("save_jatah", p.id);
  assert.equal((await simpan(p, 1, { koin: 20000, level: 20, juara: [1, 2, 3], tingkat_terbuka: 4 })).status, 200);
});

function sambung(p, roomToken, laporPutus) {
  return new Promise((res, rej) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws");
    ws.binaryType = "arraybuffer";
    ws.onopen = () => ws.send(JSON.stringify({ type: "auth", sessionToken: p.token, roomToken,
      ...(laporPutus ? { laporPutus: true } : {}) }));
    ws.onmessage = (e) => { if (typeof e.data === "string" && JSON.parse(e.data).type === "hello") res(ws); };
    ws.onerror = rej;
  });
}
/** Laga ranked yang sudah mulai: dua akun baru, dua sambungan. */
let nomor = 0;
async function laga(baru) {
  const n = ++nomor;
  const a = await daftar("tuan_" + n), b = await daftar("tamu_" + n);
  await api("/v1/ranked/queue", { method: "POST", token: a.token, body: { action: "join" } });
  const pb = (await api("/v1/ranked/queue", { method: "POST", token: b.token, body: { action: "join" } })).json;
  const pa = (await api("/v1/ranked/queue", { token: a.token })).json;
  a.ws = await sambung(a, pa.roomToken, baru); b.ws = await sambung(b, pb.roomToken, baru);
  a.ws.send(new Uint8Array([4])); b.ws.send(new Uint8Array([5]));
  await tidur(30);
  const lapor = (p, saya, lawan, isi) => api("/v1/ranked/result", { method: "POST", token: p.token,
    body: isi || { code: pb.code, skorSaya: saya, skorLawan: lawan,
      pemenang: saya === lawan ? "seri" : saya > lawan ? p.username : (p === a ? b : a).username } });
  const poin = async () => [(await api("/v1/ranked/me", { token: a.token })).json.poin,
    (await api("/v1/ranked/me", { token: b.token })).json.poin];
  return { a, b, code: pb.code, lapor, poin };
}

test("pemenang yang keluar duluan tidak lagi kalah, yang menolak melapor kalah", async () => {
  const l = await laga(true);
  assert.equal((await l.lapor(l.a, 3, 1)).json.status, "menunggu_lawan");
  l.a.ws.close();
  await tidur(40);
  assert.deepEqual(await l.poin(), [1000, 1000], "lawan masih diberi waktu melapor");
  await tidur(TUNGGU);
  assert.deepEqual(await l.poin(), [1025, 980]);
});

test("laporan yang telat sesudah ruang tutup tetap diterima", async () => {
  const l = await laga(true);
  await l.lapor(l.a, 2, 2);
  l.a.ws.close();
  await tidur(30);
  assert.equal((await l.lapor(l.b, 2, 2)).json.status, "dicatat");
  assert.deepEqual(await l.poin(), [1005, 1005]);
});

test("keluar di tengah laga tetap kalah", async () => {
  const l = await laga(true);
  l.b.ws.close();
  await tidur(50);
  assert.deepEqual(await l.poin(), [1025, 980]);
  assert.equal((await l.lapor(l.a, 0, 0, { code: l.code, lawanPutus: true })).json.status, "sudah_dicatat");
});

test("mengaku menang lalu kabur di tengah laga tidak mendapat poin", async () => {
  const baru = await laga(true);
  await baru.lapor(baru.a, 9, 0);
  assert.equal((await baru.lapor(baru.b, 0, 0, { code: baru.code, lawanPutus: true })).status, 409,
    "lawan belum keluar");
  baru.a.ws.close();
  await tidur(30);
  assert.equal((await baru.lapor(baru.b, 0, 0, { code: baru.code, lawanPutus: true })).json.status, "dibatalkan");
  const lama = await laga(false);      // aplikasi lama belum bisa melapor lawan putus
  await lama.lapor(lama.a, 9, 0);
  lama.a.ws.close();
  await tidur(TUNGGU + 40);
  assert.deepEqual(await baru.poin(), [1000, 1000]);
  assert.deepEqual(await lama.poin(), [1000, 1000]);
});

test("mengaku kalah langsung dipercaya, laporan yang bertentangan tidak mengubah poin", async () => {
  const kalah = await laga(false);
  await kalah.lapor(kalah.a, 0, 2);
  kalah.a.ws.close();
  const beda = await laga(true);
  await beda.lapor(beda.a, 2, 1);
  assert.equal((await beda.lapor(beda.b, 2, 1)).json.error, "hasil_beda");
  beda.a.ws.close();
  await tidur(TUNGGU + 40);
  assert.deepEqual(await kalah.poin(), [980, 1025]);
  assert.deepEqual(await beda.poin(), [1000, 1000]);
});
