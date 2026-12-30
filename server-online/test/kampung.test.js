// Kampung online: saling terlihat, letak tersiar, blokir berlaku dua arah,
// ajakan tanding hanya ke ruang milik sendiri, dan isi aneh tidak lolos.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";
import { bersihRupa } from "../src/kampung.js";

let app, base, mailer;
const PIN = "84729163";
const emailOf = (u) => `${u}@uji.example`;
const tunggu = (ms) => new Promise((r) => setTimeout(r, ms));

async function api(path, { method = "POST", token, body } = {}) {
  const res = await fetch(base + path, { method,
    headers: { "content-type": "application/json", ...(token ? { authorization: "Bearer " + token } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body) });
  return { status: res.status, json: await res.json().catch(() => null) };
}
async function daftar(username) {
  const reg = await api("/v1/auth/register", { body: { username, email: emailOf(username), pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const surat = [...mailer.sent].reverse().find((m) => m.to === emailOf(username));
  const ver = await api("/v1/auth/verify", { body: { username, code: surat.text.match(/\b([0-9]{6})\b/)[1], platform: "mobile" } });
  return ver.json.sessionToken;
}
const RUPA = { warna: ["aa0000", "00aa00", "0000aa", "ffffff", "101010"], angka: [3, 1], tampil: { kulit: 2 }, benih: 7 };
class Orang {
  constructor(sesi, { versi = 1, rupa = RUPA } = {}) {
    this.pesan = []; this.letak = new Map(); this.tutup = null;
    this.ws = new WebSocket(base.replace("http", "ws") + "/v1/ws/kampung");
    this.ws.binaryType = "arraybuffer";
    this.ws.onmessage = (e) => {
      if (typeof e.data === "string") return this.pesan.push(JSON.parse(e.data));
      const b = Buffer.from(e.data);
      assert.equal(b.length % 9, 0);
      for (let i = 0; i < b.length; i += 9) this.letak.set(b[i], [b.readInt16LE(i + 1), b.readInt16LE(i + 3), b[i + 7]]);
    };
    this.ws.onclose = (e) => { this.tutup = e.reason || String(e.code); };
    this.ws.onopen = () => this.kirim({ type: "auth", sessionToken: sesi, versi, rupa });
  }
  kirim(o) { this.ws.send(JSON.stringify(o)); }
  gerak(x, z, keadaan = 0) {
    const b = Buffer.alloc(8);
    b.writeInt16LE(x, 0); b.writeInt16LE(z, 2); b[6] = keadaan;
    this.ws.send(b);
  }
  terakhir(t) { return this.pesan.filter((m) => m.type === t).at(-1); }
  get aku() { return this.terakhir("kampung")?.aku; }
  async sampai(cek, ket) {
    for (let i = 0; i < 150; i++) { if (cek(this)) return; await tunggu(10); }
    assert.fail(ket + " " + JSON.stringify(this.pesan.at(-1)) + " tutup: " + this.tutup);
  }
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-kampung-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1", store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, kampungMaks: 3, kampungDetakMs: 20, kampungAjakMs: 0, maxConnsPerIp: 40, registerMaxPerIp: 100 });
  base = `http://127.0.0.1:${(await app.listen()).port}`;
});
after(async () => { await app.close(); });
const sesi = {};

test("dua orang saling terlihat, letaknya sampai, dan perginya dikabarkan", async () => {
  for (const u of ["satu", "dua", "tiga", "empat"]) sesi[u] = await daftar("kamp_" + u);
  const a = new Orang(sesi.satu);
  await a.sampai((o) => o.aku === 1, "masuk");
  assert.deepEqual(a.terakhir("kampung").orang, []);
  a.gerak(-5600, 700, 2);
  await tunggu(60);
  const b = new Orang(sesi.dua);
  await b.sampai((o) => o.aku === 2 && o.letak.get(1), "yang datang belakangan langsung tahu letak yang sudah ada");
  assert.deepEqual(b.letak.get(1), [-5600, 700, 2]);
  assert.equal(b.terakhir("kampung").orang[0].username, "kamp_satu");
  await a.sampai((o) => o.terakhir("datang")?.n === 2, "kabar datang");
  assert.ok(!JSON.stringify([a.pesan, b.pesan]).match(/accountId|token|@uji/), "tidak ada data akun yang ikut");
  b.gerak(100, -200, 1);
  await a.sampai((o) => o.letak.get(2)?.[0] === 100, "letak tersiar");
  assert.equal(b.letak.has(2), false, "letak sendiri tidak dikirim balik");
  b.kirim({ type: "gaya", g: 3 });
  b.kirim({ type: "ucap", i: 2 });
  b.kirim({ type: "ucap", i: "kata bebas" });
  b.kirim({ type: "gaya", g: 99 });
  await a.sampai((o) => o.terakhir("ucap")?.i === 2 && o.terakhir("gaya")?.g === 3, "gaya dan ucapan");
  await tunggu(40);
  assert.equal(a.pesan.filter((m) => m.type === "ucap" || m.type === "gaya").length, 2, "isi di luar daftar dibuang");
  b.gerak(30000, 0);      // di luar kampung
  await tunggu(60);
  assert.equal(a.letak.get(2)[0], 100);
  const h = await api("/healthz", { method: "GET" });
  assert.equal(h.json.kampung, 2);
  b.kirim({ type: "bye" });
  await a.sampai((o) => o.terakhir("pergi")?.n === 2, "kabar pergi");
  a.ws.close();
  await tunggu(50);
  assert.equal((await api("/healthz", { method: "GET" })).json.kampung, 0);
});

test("versi berbeda dan kampung penuh dipisah, masuk dua kali menggantikan yang lama", async () => {
  const a = new Orang(sesi.satu), b = new Orang(sesi.dua, { versi: 2 });
  await a.sampai((o) => o.aku === 1, "a");
  await b.sampai((o) => o.aku === 1, "b sendirian di kampung versi 2");
  const a2 = new Orang(sesi.satu);
  await a2.sampai((o) => o.aku === 1, "a di perangkat lain");
  await a.sampai((o) => o.tutup === "masuk di perangkat lain", "yang lama ditutup");
  b.ws.close();
  const c = new Orang(sesi.dua), d = new Orang(sesi.tiga);
  await c.sampai((o) => o.aku, "c"); await d.sampai((o) => o.aku, "d");
  const e = new Orang(sesi.empat);
  await e.sampai((o) => o.aku === 1, "yang keempat dapat kampung baru");
  assert.deepEqual(e.terakhir("kampung").orang, []);
  for (const x of [a2, c, d, e]) x.ws.close();
  await tunggu(50);
});

test("yang diblokir tidak saling terlihat, berlaku saat itu juga", async () => {
  const a = new Orang(sesi.satu), b = new Orang(sesi.dua);
  await a.sampai((o) => o.aku, "a"); await b.sampai((o) => o.aku, "b");
  await a.sampai((o) => o.terakhir("datang") || o.terakhir("kampung").orang.length, "terlihat");
  await api("/v1/chat/block", { token: sesi.dua, body: { username: "kamp_satu" } });
  await a.sampai((o) => o.terakhir("pergi")?.n === b.aku, "hilang dari yang diblokir");
  await b.sampai((o) => o.terakhir("pergi")?.n === a.aku, "hilang dari yang memblokir");
  a.gerak(500, 500);
  a.kirim({ type: "ucap", i: 1 });
  await tunggu(80);
  assert.equal(b.letak.size, 0);
  assert.equal(b.terakhir("ucap"), undefined);
  b.ws.close();
  await tunggu(40);
  const b2 = new Orang(sesi.dua);
  await b2.sampai((o) => o.aku, "b masuk lagi");
  assert.deepEqual(b2.terakhir("kampung").orang, [], "tetap tidak terlihat sesudah masuk lagi");
  await api("/v1/chat/unblock", { token: sesi.dua, body: { username: "kamp_satu" } });
  await b2.sampai((o) => o.terakhir("datang")?.username === "kamp_satu", "muncul lagi");
  a.ws.close(); b2.ws.close();
  await tunggu(50);
});

test("ajakan tanding hanya sampai kalau ruangnya milik pengajak", async () => {
  const a = new Orang(sesi.satu), b = new Orang(sesi.dua);
  await a.sampai((o) => o.aku, "a"); await b.sampai((o) => o.aku, "b");
  a.kirim({ type: "ajak", ke: b.aku, kode: "123456" });
  await a.sampai((o) => o.terakhir("ajak_gagal"), "kode karangan ditolak");
  assert.equal(b.terakhir("ajak"), undefined);
  const r = await api("/v1/rooms", { token: sesi.satu, body: {} });
  a.kirim({ type: "ajak", ke: b.aku, kode: r.json.code });
  await b.sampai((o) => o.terakhir("ajak")?.kode === r.json.code, "ajakan sampai");
  b.kirim({ type: "jawab", ke: a.aku, ya: false });
  await a.sampai((o) => o.terakhir("jawab")?.ya === false, "jawaban sampai");
  await api("/v1/auth/logout-all", { token: sesi.dua, body: {} });
  await b.sampai((o) => o.tutup, "keluar semua sesi memutus kampung");
  a.ws.close();
});

test("sesi palsu ditolak dan penampilan disaring", async () => {
  const a = new Orang("palsu");
  await a.sampai((o) => o.tutup === "auth gagal", "ditolak");
  const r = bersihRupa({ warna: ["<b>", "00ff00"], angka: [1e9, 5, "x"], tampil: { kulit: 3, "Bukan Kunci": 1, rambut: "iya" }, benih: -5, nama: "kata kasar" });
  assert.deepEqual(r, { warna: ["c8c8c8", "00ff00", "c8c8c8", "c8c8c8", "c8c8c8"], angka: [0, 5, 0, 0, 0, 0, 0, 0], tampil: { kulit: 3, rambut: 0 }, benih: 5 });
  assert.deepEqual(bersihRupa(null).tampil, {});
});
