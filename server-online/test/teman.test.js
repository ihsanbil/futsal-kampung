// Tes teman, undangan ruang, dan chat teman: undangan harus diterima
// dulu, tolak dan blokir memutus hubungan, chat teman hanya antar teman
// yang saling menerima dengan saringan yang sama, undang ke ruang hanya
// untuk teman online, email tidak pernah tampil.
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
  const json = await res.json().catch(() => null);
  assert.ok(!JSON.stringify(json).includes("@uji.example"),
    "email bocor di jawaban " + path);
  return { status: res.status, json };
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
function wsChat(token) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws/chat");
    const queue = [];
    const waiters = [];
    ws.onmessage = (ev) => {
      const item = JSON.parse(ev.data);
      assert.ok(!ev.data.includes("@uji.example"), "email bocor di pesan ws");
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
async function chatSiap(token) {
  const ws = await wsChat(token);
  const riwayat = await ws.tunggu("riwayat");
  assert.equal(riwayat.type, "riwayat");
  return ws;
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-teman-"));
  mailer = new CaptureMailer();
  app = await createApp({
    port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0, chatMinIntervalMs: 120, chatMaxPerMinute: 20,
  });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

let tokenA, tokenB, tokenC, tokenD, wsA, wsB, wsC;

test("undang teman harus diterima dulu, tolak menghapus undangan", async () => {
  tokenA = await registerVerified("teman_a");
  tokenB = await registerVerified("teman_b");
  tokenC = await registerVerified("teman_c");
  tokenD = await registerVerified("teman_d");
  wsA = await chatSiap(tokenA);
  wsB = await chatSiap(tokenB);
  wsC = await chatSiap(tokenC);

  let r = await api("/v1/friends/request", { method: "POST", token: tokenA, body: { username: "teman_b" } });
  assert.equal(r.json.status, "menunggu");
  const kabar = await wsB.tunggu("undangan_teman");
  assert.equal(kabar.dari, "teman_a");
  r = await api("/v1/friends", { token: tokenB });
  assert.deepEqual(r.json.undanganMasuk, [{ username: "teman_a", platform: "mobile" }]);
  assert.deepEqual(r.json.teman, []);
  r = await api("/v1/friends", { token: tokenA });
  assert.deepEqual(r.json.undanganKeluar, [{ username: "teman_b" }]);

  // Belum diterima: chat teman ditolak, undang ruang ditolak.
  wsA.send(JSON.stringify({ type: "chat_teman", ke: "teman_b", teks: "halo" }));
  assert.equal((await wsA.tunggu("chat_teman_ditolak")).ke, "teman_b");

  r = await api("/v1/friends/respond", { method: "POST", token: tokenB, body: { username: "teman_a", terima: false } });
  assert.equal(r.status, 200);
  assert.equal((await wsA.tunggu("undangan_teman_dijawab")).terima, false);
  r = await api("/v1/friends", { token: tokenA });
  assert.deepEqual(r.json.undanganKeluar, []);
  assert.deepEqual(r.json.teman, []);

  // Undang lagi lalu terima: dua duanya berteman dan saling lihat online.
  r = await api("/v1/friends/request", { method: "POST", token: tokenA, body: { username: "teman_b" } });
  assert.equal(r.json.status, "menunggu");
  await wsB.tunggu("undangan_teman");
  r = await api("/v1/friends/respond", { method: "POST", token: tokenB, body: { username: "teman_a", terima: true } });
  assert.equal(r.status, 200);
  assert.equal((await wsA.tunggu("undangan_teman_dijawab")).terima, true);
  r = await api("/v1/friends", { token: tokenA });
  assert.deepEqual(r.json.teman, [{ username: "teman_b", online: true, platform: "mobile" }]);
  r = await api("/v1/friends", { token: tokenB });
  assert.deepEqual(r.json.teman, [{ username: "teman_a", online: true, platform: "mobile" }]);
});

test("undang username tidak ada dan diri sendiri ditolak generik sama", async () => {
  for (const username of ["tidak_ada_orang_ini", "teman_a"]) {
    const r = await api("/v1/friends/request", { method: "POST", token: tokenA, body: { username } });
    assert.equal(r.status, 400);
    assert.equal(r.json.error, "tidak_bisa_undang");
  }
});

test("chat teman tersaring sama, hanya sampai ke teman, riwayat singkat", async () => {
  await sleep(200);
  wsA.send(JSON.stringify({ type: "chat_teman", ke: "teman_b", teks: "halo teman, main yuk" }));
  const untukB = await wsB.tunggu("chat_teman");
  assert.equal(untukB.dari, "teman_a");
  assert.equal(untukB.teks, "halo teman, main yuk");
  const gemaA = await wsA.tunggu("chat_teman");
  assert.equal(gemaA.id, untukB.id);

  await sleep(200);
  wsA.send(JSON.stringify({ type: "chat_teman", ke: "teman_b", teks: "dasar anjing" }));
  const ditahan = await wsA.tunggu("chat_ditahan");
  assert.equal(ditahan.ke, "teman_b");
  await sleep(300);
  // B tidak menerima pesan tertahan: pesan berikutnya yang B terima
  // adalah jawaban riwayat, bukan chat kasar itu.
  wsB.send(JSON.stringify({ type: "riwayat_teman", username: "teman_a" }));
  const riwayat = await wsB.tunggu("riwayat_teman");
  assert.equal(riwayat.pesan.length, 1);
  assert.equal(riwayat.pesan[0].teks, "halo teman, main yuk");

  // Orang asing tidak bisa chat teman dan tidak dapat riwayatnya.
  wsC.send(JSON.stringify({ type: "chat_teman", ke: "teman_a", teks: "halo orang asing" }));
  assert.equal((await wsC.tunggu("chat_teman_ditolak")).ke, "teman_a");
  wsC.send(JSON.stringify({ type: "riwayat_teman", username: "teman_a" }));
  assert.deepEqual((await wsC.tunggu("riwayat_teman")).pesan, []);

  // Lapor pesan teman tercatat seperti pesan global.
  const r = await api("/v1/chat/report", { method: "POST", token: tokenB, body: { messageId: untukB.id } });
  assert.equal(r.status, 200);
});

test("undang teman online ke ruang, terima memberi kode, tolak memberi kabar", async () => {
  let r = await api("/v1/rooms", { method: "POST", token: tokenA, body: {} });
  assert.equal(r.status, 201);
  const kode = r.json.code;

  // Bukan teman tidak bisa diundang, teman offline juga tidak.
  r = await api("/v1/rooms/invite", { method: "POST", token: tokenA, body: { username: "teman_c", code: kode } });
  assert.equal(r.json.error, "bukan_teman");

  r = await api("/v1/rooms/invite", { method: "POST", token: tokenA, body: { username: "teman_b", code: kode } });
  assert.equal(r.status, 200);
  const undangan = await wsB.tunggu("undangan_ruang");
  assert.equal(undangan.dari, "teman_a");
  assert.equal(undangan.code, undefined, "kode tidak ikut pemberitahuan");

  // Tolak dulu: tuan rumah dikabari, ruang tetap kosong.
  r = await api("/v1/rooms/invite/respond", { method: "POST", token: tokenB, body: { id: undangan.id, terima: false } });
  assert.equal(r.status, 200);
  assert.equal((await wsA.tunggu("undangan_ruang_dijawab")).terima, false);

  // Undang lagi, terima: server memberi kode, gabung jalur kode biasa.
  r = await api("/v1/rooms/invite", { method: "POST", token: tokenA, body: { username: "teman_b", code: kode } });
  assert.equal(r.status, 200);
  const undangan2 = await wsB.tunggu("undangan_ruang");
  r = await api("/v1/rooms/invite/respond", { method: "POST", token: tokenB, body: { id: undangan2.id, terima: true } });
  assert.equal(r.status, 200);
  assert.equal(r.json.code, kode);
  assert.equal((await wsA.tunggu("undangan_ruang_dijawab")).terima, true);
  r = await api("/v1/rooms/join", { method: "POST", token: tokenB, body: { code: r.json.code } });
  assert.equal(r.status, 200);
  assert.equal(r.json.role, "guest");
});

test("status online berubah saat teman putus dan sambung lagi", async () => {
  wsB.close();
  const mati = await wsA.tunggu("teman_status");
  assert.deepEqual([mati.username, mati.online], ["teman_b", false]);
  let r = await api("/v1/friends", { token: tokenA });
  assert.deepEqual(r.json.teman, [{ username: "teman_b", online: false, platform: "" }]);
  // Teman offline tidak bisa diundang ke ruang baru.
  r = await api("/v1/rooms", { method: "POST", token: tokenA, body: {} });
  const kode = r.json.code;
  r = await api("/v1/rooms/invite", { method: "POST", token: tokenA, body: { username: "teman_b", code: kode } });
  assert.equal(r.json.error, "teman_tidak_online");
  wsB = await chatSiap(tokenB);
  const hidup = await wsA.tunggu("teman_status");
  assert.deepEqual([hidup.username, hidup.online], ["teman_b", true]);
});

test("blokir memutus teman, undangan, dan chat teman", async () => {
  // D mengundang A, lalu A memblokir B yang sudah berteman.
  let r = await api("/v1/friends/request", { method: "POST", token: tokenD, body: { username: "teman_a" } });
  assert.equal(r.json.status, "menunggu");
  await wsA.tunggu("undangan_teman");
  r = await api("/v1/chat/block", { method: "POST", token: tokenA, body: { username: "teman_d" } });
  assert.equal(r.status, 200);
  r = await api("/v1/friends", { token: tokenA });
  assert.deepEqual(r.json.undanganMasuk, [], "undangan dari yang diblokir hilang");
  r = await api("/v1/friends/request", { method: "POST", token: tokenD, body: { username: "teman_a" } });
  assert.equal(r.json.error, "tidak_bisa_undang", "yang diblokir tidak bisa mengundang lagi");

  r = await api("/v1/chat/block", { method: "POST", token: tokenA, body: { username: "teman_b" } });
  assert.equal(r.status, 200);
  r = await api("/v1/friends", { token: tokenA });
  assert.deepEqual(r.json.teman, []);
  r = await api("/v1/friends", { token: tokenB });
  assert.deepEqual(r.json.teman, []);
  await sleep(200);
  wsB.send(JSON.stringify({ type: "chat_teman", ke: "teman_a", teks: "masih bisa?" }));
  assert.equal((await wsB.tunggu("chat_teman_ditolak")).ke, "teman_a");
  wsB.send(JSON.stringify({ type: "riwayat_teman", username: "teman_a" }));
  assert.deepEqual((await wsB.tunggu("riwayat_teman")).pesan, [], "riwayat ikut terhapus");
});

test("hapus teman dan batal undangan", async () => {
  await api("/v1/chat/unblock", { method: "POST", token: tokenA, body: { username: "teman_b" } });
  let r = await api("/v1/friends/request", { method: "POST", token: tokenA, body: { username: "teman_b" } });
  assert.equal(r.json.status, "menunggu", "buka blokir tidak mengembalikan teman otomatis");
  await wsB.tunggu("undangan_teman");
  r = await api("/v1/friends/remove", { method: "POST", token: tokenA, body: { username: "teman_b" } });
  assert.equal(r.status, 200);
  r = await api("/v1/friends", { token: tokenB });
  assert.deepEqual(r.json.undanganMasuk, [], "undangan batal hilang di penerima");
});
