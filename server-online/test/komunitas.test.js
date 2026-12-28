// Komunitas aman anak, klub universitas fiktif, dan pool card
// Legenda Gang seri Pahlawan tanpa nama tokoh asli.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

let app, base, mailer, a, b;
const PIN = "84729163";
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
  const code = mail.text.match(/\b([0-9]{6})\b/)[1];
  const ver = await api("/v1/auth/verify", { method: "POST",
    body: { username, code, platform: "mobile" } });
  assert.equal(ver.status, 200);
  const token = ver.json.sessionToken;
  assert.equal((await api("/v1/chat/rules/accept", { method: "POST", token,
    body: { version: 1 } })).status, 200);
  return token;
}
before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-komunitas-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0, adminToken: "admin-uji-komunitas" });
  base = "http://127.0.0.1:" + (await app.listen()).port;
  a = await daftar("kom_a");
  b = await daftar("kom_b");
});
after(async () => { await app.close(); });

test("pool card pahlawan dan klub universitas fiktif", async () => {
  const r = await api("/v1/gacha", { token: a });
  assert.equal(r.status, 200);
  assert.equal(r.json.gacha.isi.length, 40);
  assert.equal(r.json.gacha.klubUniversitas.length, 8);
  for (const item of r.json.gacha.isi) {
    assert.equal(item.seri, "Legenda Gang: Pahlawan");
    assert.ok(item.kisah && item.nilai &&
      (item.klub.startsWith("Universitas") || item.klub.startsWith("Institut")),
      item.nama);
  }
  const nama = r.json.gacha.isi.map((x) => x.nama).join(" ");
  for (const asli of ["Diponegoro", "Kartini", "Soekarno", "Hatta"])
    assert.ok(!nama.includes(asli), "nama tokoh asli tidak dipakai persis");
});

test("komunitas buat gabung papan lapor keluar", async () => {
  let r = await api("/v1/komunitas/buat", { method: "POST", token: a,
    body: { nama: "Gang Fajar FC", deskripsi: "Mabar sopan tiap sore",
      klubId: "univ-arunika", terbuka: true } });
  assert.equal(r.status, 200);
  const id = r.json.komunitas.id;
  assert.equal(r.json.komunitas.peranSaya, "ketua");
  assert.equal(r.json.komunitas.klub.nama, "Universitas Arunika");
  assert.equal(JSON.stringify(r.json).includes("@uji.example"), false);

  r = await api("/v1/komunitas/buat", { method: "POST", token: b,
    body: { nama: "Hubungi wa 081234567890", deskripsi: "", terbuka: true } });
  assert.equal(r.status, 422, "nama berisi kontak ditahan saringan");

  r = await api("/v1/komunitas/buat", { method: "POST", token: b,
    body: { nama: "Ａｄｍｉｎ HAQ . Studio", deskripsi: "HAQ Studio resmi", terbuka: true } });
  assert.equal(r.status, 422, "penyamaran Unicode ditahan");

  r = await api("/v1/admin/game/gacha", { method: "POST",
    token: "admin-uji-komunitas",
    body: { harga: 120, pityTarget: 25,
      peluang: { biasa: 60, langka: 28, epik: 9, legenda: 3 }, mulai: 0,
      selesai: 4102444800000 } });
  assert.equal(r.status, 200, "panel simpan gacha tanpa kirim ulang isi");
  assert.equal(r.json.gacha.isi.length, 40);
  assert.equal(r.json.gacha.harga, 120);

  r = await api("/v1/komunitas", { token: b });
  assert.deepEqual(r.json.komunitas[0].anggota, [],
    "daftar anggota tidak bocor ke pemain luar");
  assert.deepEqual(r.json.komunitas[0].papan, [],
    "papan komunitas tidak bocor ke pemain luar");

  r = await api("/v1/komunitas/gabung", { method: "POST", token: b, body: { id } });
  assert.equal(r.status, 200);
  assert.equal(r.json.komunitas.jumlahAnggota, 2);
  assert.equal(r.json.komunitas.anggota[0].id, undefined, "id akun anggota tidak bocor");

  r = await api("/v1/komunitas/papan", { method: "POST", token: b,
    body: { id, isi: "Halo semua" } });
  assert.equal(r.status, 403, "anggota biasa tidak menulis papan");
  r = await api("/v1/komunitas/papan", { method: "POST", token: a,
    body: { id, isi: "Mabar Seru-seruan sore ini, bawa semangat" } });
  assert.equal(r.status, 200);
  assert.equal(r.json.komunitas.papan[0].username, "kom_a");

  r = await api("/v1/komunitas/lapor", { method: "POST", token: b, body: { id } });
  assert.equal(r.status, 200);
  r = await api("/v1/komunitas/lapor", { method: "POST", token: b, body: { id } });
  assert.equal(r.status, 200);
  r = await api("/v1/admin/game/overview", { token: "admin-uji-komunitas" });
  assert.equal(r.status, 200);
  assert.equal(r.json.komunitas[0].nama, "Gang Fajar FC",
    "komunitas tampil di overview panel admin");
  assert.equal(r.json.laporanKomunitas.length, 1,
    "laporan berulang dari pelapor sama tidak mengganda");

  r = await api("/v1/komunitas/keluar", { method: "POST", token: a, body: { id } });
  assert.equal(r.status, 200);
  r = await api("/v1/komunitas", { token: b });
  assert.equal(r.json.saya.peranSaya, "ketua", "ketua diteruskan ke anggota tersisa");

  r = await api("/v1/account/delete", { method: "POST", token: a, body: { pin: PIN } });
  assert.equal(r.status, 200);
  r = await api("/v1/komunitas", { token: b });
  assert.equal(r.json.saya.nama, "Gang Fajar FC",
    "hapus akun pembuat tidak menghapus komunitas anggota tersisa");
});
