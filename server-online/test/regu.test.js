// Ruang 2 lawan 2: empat kursi lewat satu kode, siap bersama, biner
// diteruskan ke tempat yang benar, dan orang keluar tidak merusak laga.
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
class Orang {
  constructor(sesi, ruang) {
    this.pesan = []; this.biner = []; this.tutup = null;
    this.ws = new WebSocket(base.replace("http", "ws") + "/v1/ws");
    this.ws.binaryType = "arraybuffer";
    this.ws.onmessage = (e) => typeof e.data === "string" ? this.pesan.push(JSON.parse(e.data)) : this.biner.push([...new Uint8Array(e.data)]);
    this.ws.onclose = (e) => { this.tutup = e.reason || String(e.code); };
    this.buka = new Promise((ok) => { this.ws.onopen = () => { this.kirim({ type: "auth", sessionToken: sesi, roomToken: ruang }); ok(); }; });
  }
  kirim(o) { this.ws.send(JSON.stringify(o)); }
  get regu() { return this.pesan.filter((m) => m.type === "regu").at(-1); }
  async sampai(cek, ket) {
    for (let i = 0; i < 100; i++) { if (cek(this)) return; await tunggu(10); }
    assert.fail(ket + " " + JSON.stringify(this.pesan.at(-1)));
  }
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-regu-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1", store: new FileStore(join(dir, "db.json")), mailer, resendCooldownMs: 0 });
  base = `http://127.0.0.1:${(await app.listen()).port}`;
});
after(async () => { await app.close(); });

const sesi = {};
test("empat orang duduk, pindah kursi, siap, lalu biner sampai ke yang benar", async () => {
  for (const u of ["satu", "dua", "tiga", "empat", "lima"]) sesi[u] = await daftar("regu_" + u);
  let r = await api("/v1/regu", { token: sesi.satu, body: { versi: 12 } });
  assert.equal(r.status, 201, JSON.stringify(r.json));
  const code = r.json.code;
  const a = new Orang(sesi.satu, r.json.roomToken);
  await a.sampai((o) => o.regu?.aku === 0, "tuan rumah duduk");

  r = await api("/v1/regu/join", { token: sesi.dua, body: { code, versi: 11 } });
  assert.equal(r.json.error, "versi_beda");
  r = await api("/v1/rooms/join", { token: sesi.dua, body: { code } });
  assert.equal(r.json.error, "ruang_regu", "kode yang sama lewat pintu 1 lawan 1 diarahkan");
  const o = {};
  for (const [u, kursi] of [["dua", 2], ["tiga", 1], ["empat", 3]]) {
    r = await api("/v1/regu/join", { token: sesi[u], body: { code, versi: 12 } });
    assert.equal(r.status, 200, JSON.stringify(r.json));
    assert.equal(r.json.kursi, kursi, u);
    o[u] = new Orang(sesi[u], r.json.roomToken);
    await o[u].sampai((x) => x.regu?.aku === kursi, u + " duduk");
  }
  r = await api("/v1/regu/join", { token: sesi.lima, body: { code, versi: 12 } });
  assert.equal(r.json.error, "ruang_terisi");
  r = await api("/v1/regu/join", { token: sesi.lima, body: { code: "000000" === code ? "000001" : "000000", versi: 12 } });
  assert.equal(r.status, 404);
  assert.deepEqual(a.regu.kursi.map((k) => k.username), ["regu_satu", "regu_tiga", "regu_dua", "regu_empat"]);
  assert.ok(!JSON.stringify(a.regu).includes("token") && !JSON.stringify(a.regu).includes("accountId"));

  // kursi terisi tidak bisa direbut
  o.dua.kirim({ type: "pindah", ke: 1 });
  await tunggu(60);
  assert.equal(o.dua.regu.aku, 2);
  assert.equal(a.regu.mulai, false);
  for (const x of [a, o.dua, o.tiga]) x.kirim({ type: "siap", ya: true });
  await a.sampai((x) => x.regu.kursi.filter((k) => k.siap).length === 3, "tiga siap");
  assert.equal(a.regu.mulai, false, "belum mulai selama ada yang belum siap");
  o.empat.kirim({ type: "siap", ya: true });
  for (const x of [a, o.dua, o.tiga, o.empat]) await x.sampai((y) => y.regu.mulai === true, "mulai bersama");

  // tuan rumah ke semua, teman hanya ke tuan rumah dengan nomor kursinya
  a.ws.send(new Uint8Array([8, 9, 10]));
  o.empat.ws.send(new Uint8Array([7, 1]));
  o.tiga.ws.send(new Uint8Array([6, 2]));
  await a.sampai((x) => x.biner.length === 2, "biner teman sampai");
  assert.deepEqual(a.biner.sort(), [[1, 6, 2], [3, 7, 1]]);
  for (const x of [o.dua, o.tiga, o.empat]) await x.sampai((y) => y.biner.length === 1, "biner tuan rumah sampai");
  assert.deepEqual(o.dua.biner, [[8, 9, 10]]);

  // laga sudah mulai: orang baru ditolak, yang keluar hanya mengosongkan kursinya
  o.tiga.kirim({ type: "bye" });
  await a.sampai((x) => x.regu.kursi[1] === null, "kursi kosong");
  assert.equal(a.regu.mulai, true);
  assert.equal(o.dua.tutup, null);
  r = await api("/v1/regu/join", { token: sesi.lima, body: { code, versi: 12 } });
  assert.equal(r.json.error, "laga_sudah_mulai");

  // sesudah laga kembali ke lobi, kursi kosong bisa diisi lagi
  o.dua.kirim({ type: "selesai" });      // hanya tuan rumah yang boleh
  await tunggu(60);
  assert.equal(a.regu.mulai, true);
  a.kirim({ type: "selesai" });
  await o.dua.sampai((x) => x.regu.mulai === false && x.regu.kursi.every((k) => !k?.siap), "kembali ke lobi");
  r = await api("/v1/regu/join", { token: sesi.lima, body: { code, versi: 12 } });
  assert.equal(r.json.kursi, 1);
  o.dua.kirim({ type: "pindah", ke: 1 });      // kursi itu sudah dipesan
  await tunggu(40);
  assert.equal(o.dua.regu.aku, 2);

  // tuan rumah putus: ruang tutup untuk semua
  a.ws.close();
  await o.dua.sampai((x) => x.tutup !== null, "ruang tutup");
  assert.ok(o.dua.pesan.some((m) => m.type === "room_closed"));
  r = await api("/v1/regu/join", { token: sesi.lima, body: { code, versi: 12 } });
  assert.equal(r.status, 404);
});

test("dua orang cukup, satu akun satu tempat, dan logout mengosongkan kursi", async () => {
  let r = await api("/v1/regu", { token: sesi.satu, body: { versi: 12 } });
  const code = r.json.code;
  const a = new Orang(sesi.satu, r.json.roomToken);
  await a.sampai((o) => o.regu?.aku === 0, "duduk");
  a.kirim({ type: "siap", ya: true });
  await a.sampai((x) => x.regu.kursi[0].siap, "siap");
  assert.equal(a.regu.mulai, false, "sendirian tidak mulai");
  r = await api("/v1/regu/join", { token: sesi.dua, body: { code, versi: 12 } });
  const token2 = r.json.roomToken;
  // token ruang orang lain tidak bisa dipakai
  const maling = new Orang(sesi.tiga, token2);
  await maling.sampai((x) => x.tutup !== null, "ditolak");
  assert.equal(maling.tutup, "auth gagal");
  const b = new Orang(sesi.dua, token2);
  await b.sampai((x) => x.regu?.aku === 2, "duduk");
  b.kirim({ type: "pindah", ke: 1 });
  await b.sampai((x) => x.regu.aku === 1, "pindah jadi kawan");
  b.kirim({ type: "siap", ya: true });
  await a.sampai((x) => x.regu.mulai, "mulai berdua");
  // antre lawan acak ditolak selama duduk di ruang ini
  r = await api("/v1/casual/queue", { token: sesi.dua, body: { action: "join" } });
  assert.notEqual(r.status, 200, JSON.stringify(r.json));
  // membuat ruang biasa mengosongkan kursinya
  r = await api("/v1/rooms", { token: sesi.dua, body: {} });
  assert.equal(r.status, 201);
  await a.sampai((x) => x.regu.kursi[1] === null, "kursi dilepas");
  await b.sampai((x) => x.tutup !== null, "sambungan lama ditutup");
  a.ws.close();
});
