// Audit server 28 Des 2026: regresi bug terbukti server online.
// Setiap tes di berkas ini gagal pada kode sebelum perbaikannya.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import http from "node:http";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";
import { validUsername } from "../src/server.js";
import { saringChat } from "../src/filter.js";

const PIN = "84729163";
let app, base, mailer, store;
let tundaSuratEksporMs = 0;

async function api(path, { method = "GET", token, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
async function verified(username) {
  const email = username + "@uji.example";
  const reg = await api("/v1/auth/register",
    { method: "POST", body: { username, email, pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const code = [...mailer.sent].reverse().find((m) => m.to === email)
    .text.match(/\b([0-9]{6})\b/)[1];
  const ver = await api("/v1/auth/verify",
    { method: "POST", body: { username, code } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json.sessionToken;
}
const tunggu = (ms) => new Promise((r) => setTimeout(r, ms));

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit28-"));
  mailer = new CaptureMailer();
  const kirimAsli = mailer.send.bind(mailer);
  mailer.send = async (m) => {
    if (tundaSuratEksporMs && m.subject.includes("Salinan"))
      await tunggu(tundaSuratEksporMs);
    return kirimAsli(m);
  };
  store = new FileStore(join(dir, "db.json"));
  app = await createApp({ port: 0, host: "127.0.0.1", store, mailer,
    resendCooldownMs: 0, hasilMinMs: 0, adminToken: "admintest123",
    friendPendingMax: 1 });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

test("ekspor data lambat tidak memblokir request lain", async () => {
  const tok = await verified("antre_ekspor");
  tundaSuratEksporMs = 1500;
  try {
    const ekspor = api("/v1/account/data-export",
      { method: "POST", token: tok, body: {} });
    await tunggu(200); // ekspor sudah masuk antrean fitur
    const t0 = Date.now();
    const me = await api("/v1/me", { token: tok });
    assert.equal(me.status, 200);
    assert.ok(Date.now() - t0 < 700,
      "/v1/me ikut antre di belakang ekspor: " + (Date.now() - t0) + "ms");
    const t1 = Date.now();
    const rewards = await api("/v1/rewards", { token: tok });
    assert.equal(rewards.status, 200);
    assert.ok(Date.now() - t1 < 700,
      "GET fitur baca ikut antre: " + (Date.now() - t1) + "ms");
    assert.equal((await ekspor).status, 200);
  } finally {
    tundaSuratEksporMs = 0;
  }
});

test("body lambat antrean tidak memblokir antrean pemain lain", async () => {
  const tokA = await verified("antre_lambat_a");
  const tokB = await verified("antre_lambat_b");
  const body = JSON.stringify({ action: "join" });
  const setengah = Math.ceil(body.length / 2);
  const lambat = new Promise((resolve, reject) => {
    const req = http.request(base + "/v1/casual/queue", {
      method: "POST",
      headers: { "content-type": "application/json",
        authorization: "Bearer " + tokA,
        "content-length": Buffer.byteLength(body) },
    }, (res) => {
      let d = "";
      res.on("data", (c) => { d += c; });
      res.on("end", () => resolve({ status: res.statusCode,
        json: JSON.parse(d) }));
    });
    req.on("error", reject);
    req.write(body.slice(0, setengah));
    setTimeout(() => req.end(body.slice(setengah)), 1500);
  });
  await tunggu(250); // request lambat sudah sampai server
  const t0 = Date.now();
  const cepat = await api("/v1/casual/queue",
    { method: "POST", token: tokB, body: { action: "join" } });
  assert.equal(cepat.status, 200, JSON.stringify(cepat.json));
  assert.ok(Date.now() - t0 < 700,
    "antrean kedua ikut menunggu body lambat: " + (Date.now() - t0) + "ms");
  const hasilLambat = await lambat;
  assert.equal(hasilLambat.status, 200, JSON.stringify(hasilLambat.json));
  await api("/v1/casual/queue",
    { method: "POST", token: tokA, body: { action: "leave" } });
  await api("/v1/casual/queue",
    { method: "POST", token: tokB, body: { action: "leave" } });
});

test("undangan teman paralel tidak menembus batas pending penerima", async () => {
  const tokTarget = await verified("teman_target28");
  const tok1 = await verified("teman_pengirim1");
  const tok2 = await verified("teman_pengirim2");
  // Snapshot dibaca lalu responsnya lambat, seperti latensi Postgres:
  // dua permintaan sama sama melihat pending penerima masih kosong.
  const asli = store.listFriendships.bind(store);
  store.listFriendships = async (...a) => {
    const r = await asli(...a);
    await tunggu(150);
    return r;
  };
  try {
    // http.request mentah dua soket: fetch bisa menserialkan koneksi
    // ke asal yang sama dan menyembunyikan race ini.
    const kirimMentah = (token) => new Promise((resolve, reject) => {
      const body = JSON.stringify({ username: "teman_target28" });
      const req = http.request(base + "/v1/friends/request", {
        method: "POST",
        headers: { "content-type": "application/json",
          authorization: "Bearer " + token,
          "content-length": Buffer.byteLength(body) },
      }, (res) => {
        let d = "";
        res.on("data", (c) => { d += c; });
        res.on("end", () => resolve({ status: res.statusCode,
          json: JSON.parse(d) }));
      });
      req.on("error", reject);
      req.end(body);
    });
    const hasil = await Promise.all([kirimMentah(tok1), kirimMentah(tok2)]);
    assert.deepEqual(hasil.map((r) => r.status).sort(), [200, 400],
      "dua undangan lolos batas pending 1: " + JSON.stringify(hasil));
  } finally {
    store.listFriendships = asli;
  }
  const daftar = await api("/v1/friends", { token: tokTarget });
  assert.equal(daftar.json.undanganMasuk.length, 1);
});

test("username ancaman, jual beli, curang, dan pindah aplikasi ditolak", () => {
  // Username tampil di chat anak dan papan peringkat; kategori
  // saringan yang ditahan di chat tidak boleh lolos sebagai nama.
  for (const u of ["aku bunuh kamu", "jual akun murah", "pakai cheat",
    "whatsapp123", "alamat rumahku", "tidak ada yang suka kamu"])
    assert.equal(validUsername(u), false, u);
  for (const u of ["Budi Santoso", "Wati", "Iga", "Raka Pratama"])
    assert.equal(validUsername(u), true, u);
});

test("saringan menangkap kata kasar pendek berpemisah dan zero-width", () => {
  for (const t of ["a s u", "b a b i", "t a i", "a\u200bsu", "b\u200ba\u200bb\u200bi"])
    assert.equal(saringChat(t).ok, false, JSON.stringify(t));
  for (const t of ["main bagus sekali", "coba bisa main", "ayo main lagi"])
    assert.equal(saringChat(t).ok, true, t);
});

test("flood frame ping WebSocket dibatasi laju frame", async () => {
  const net = await import("node:net");
  const { randomBytes } = await import("node:crypto");
  const port = Number(new URL(base).port);
  const hasil = await new Promise((resolve) => {
    const sock = net.connect(port, "127.0.0.1", () => {
      sock.write("GET /v1/ws/chat HTTP/1.1\r\nHost: x\r\n" +
        "Upgrade: websocket\r\nConnection: Upgrade\r\n" +
        "Sec-WebSocket-Key: " + randomBytes(16).toString("base64") +
        "\r\nSec-WebSocket-Version: 13\r\n\r\n");
    });
    let buf = Buffer.alloc(0), upgraded = false, pong = 0, selesai = false;
    const akhiri = (tertutup) => {
      if (selesai) return;
      selesai = true;
      sock.destroy();
      resolve({ tertutup, pong });
    };
    sock.on("data", (d) => {
      buf = Buffer.concat([buf, d]);
      if (!upgraded) {
        const i = buf.indexOf("\r\n\r\n");
        if (i < 0) return;
        upgraded = true;
        buf = buf.subarray(i + 4);
        const frame = Buffer.from([0x89, 0x80, 1, 2, 3, 4]); // ping masked kosong
        sock.write(Buffer.concat(Array(1500).fill(frame)));
      }
      for (let i = 0; i + 1 < buf.length; i++)
        if (buf[i] === 0x8a && buf[i + 1] === 0x00) pong++;
      buf = Buffer.alloc(0);
    });
    sock.on("close", () => akhiri(true));
    sock.on("error", () => akhiri(true));
    setTimeout(() => akhiri(false), 2500);
  });
  assert.equal(hasil.tertutup, true,
    "koneksi flood ping tidak ditutup, pong=" + hasil.pong);
  assert.ok(hasil.pong < 1500, "semua ping dibalas: " + hasil.pong);
});

test("klaim hadiah dan spin gacha gagal simpan tidak menggandakan atau menelan koin", async () => {
  const tok = await verified("koin_gagal_simpan");
  await api("/v1/save", { method: "PUT", token: tok,
    body: { baseVersion: 0, save: { versi: 2, koin: 1000, level: 1, xp: 0 } } });
  const buat = await api("/v1/admin/game/reward", { method: "POST",
    token: "admintest123",
    body: { username: "koin_gagal_simpan", judul: "Uji", koin: 500 } });
  const rewardId = buat.json.hadiah.id;
  // Semantik Postgres: getFeature mengembalikan salinan segar, jadi
  // mutasi lokal yang gagal disimpan tidak ikut terbawa.
  const getAsli = store.getFeature.bind(store);
  const putAsli = store.putFeature.bind(store);
  store.getFeature = async (...a) => {
    const r = await getAsli(...a);
    return r ? structuredClone(r) : r;
  };
  let gagalReward = true, gagalGacha = true;
  store.putFeature = async (row) => {
    if (gagalReward && row.kind === "reward" && row.data?.diambil) {
      gagalReward = false;
      throw new Error("simpan gagal simulasi");
    }
    if (gagalGacha && row.kind === "gacha_state") {
      gagalGacha = false;
      throw new Error("simpan gagal simulasi");
    }
    return putAsli(row);
  };
  try {
    const klaim1 = await api("/v1/rewards/claim",
      { method: "POST", token: tok, body: { id: rewardId } });
    assert.equal(klaim1.status, 500);
    let save = await api("/v1/save", { token: tok });
    assert.equal(save.json.save.koin, 1000,
      "koin klaim yang gagal simpan tidak dikembalikan");
    const klaim2 = await api("/v1/rewards/claim",
      { method: "POST", token: tok, body: { id: rewardId } });
    assert.equal(klaim2.status, 200, JSON.stringify(klaim2.json));
    save = await api("/v1/save", { token: tok });
    assert.equal(save.json.save.koin, 1500, "hadiah 500 masuk dua kali");

    const spin1 = await api("/v1/gacha/spin",
      { method: "POST", token: tok, body: {} });
    assert.equal(spin1.status, 500);
    save = await api("/v1/save", { token: tok });
    assert.equal(save.json.save.koin, 1500,
      "harga spin yang gagal simpan tidak dikembalikan");
    const spin2 = await api("/v1/gacha/spin",
      { method: "POST", token: tok, body: {} });
    assert.equal(spin2.status, 200, JSON.stringify(spin2.json));
    assert.equal(spin2.json.saldoKoin, 1400);
    assert.equal(spin2.json.koleksi.length, 1);
  } finally {
    store.getFeature = getAsli;
    store.putFeature = putAsli;
  }
});

test("klaim misi gagal simpan hadiah tidak menelan hak klaim", async () => {
  const tok = await verified("misi_gagal_simpan");
  const akun = await store.getAccountByUsername("misi_gagal_simpan");
  await store.putFeature({ kind: "history", id: "uji-misi-28",
    accountId: akun.id, updatedAt: Date.now(),
    data: { code: "123456", mode: "seru", lawan: "lawan", platform: "mobile",
      skorSaya: 3, skorLawan: 0, hasil: "menang", poin: 0, waktu: Date.now() } });
  const putAsli = store.putFeature.bind(store);
  let gagal = true;
  store.putFeature = async (row) => {
    if (gagal && row.kind === "reward") {
      gagal = false;
      throw new Error("simpan gagal simulasi");
    }
    return putAsli(row);
  };
  try {
    const klaim1 = await api("/v1/missions/claim",
      { method: "POST", token: tok, body: { id: "main-1" } });
    assert.equal(klaim1.status, 500);
    const klaim2 = await api("/v1/missions/claim",
      { method: "POST", token: tok, body: { id: "main-1" } });
    assert.equal(klaim2.status, 200,
      "hak klaim misi hilang sesudah gagal simpan: " + JSON.stringify(klaim2.json));
  } finally {
    store.putFeature = putAsli;
  }
});
