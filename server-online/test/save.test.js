// Save awan: bentuk progres wajib masuk akal menurut aturan game dan
// kenaikan progres antar kiriman dibatasi, bukan hanya koin.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp, validateSave } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

let app, base, mailer, token;
const PIN = "84729163";
async function api(path, { method = "GET", token: t, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json",
      ...(t ? { authorization: "Bearer " + t } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-save-"));
  mailer = new CaptureMailer();
  app = await createApp({
    port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0,
  });
  base = "http://127.0.0.1:" + (await app.listen()).port;
  const email = "save_a@uji.example";
  await api("/v1/auth/register", { method: "POST",
    body: { username: "save_a", email, pin: PIN } });
  const code = [...mailer.sent].reverse().find((m) => m.to === email)
    .text.match(/\b([0-9]{6})\b/)[1];
  const ver = await api("/v1/auth/verify", { method: "POST",
    body: { username: "save_a", code } });
  token = ver.json.sessionToken;
});
after(async () => { await app.close(); });

const simpan = (baseVersion, save) =>
  api("/v1/save", { method: "PUT", token, body: { baseVersion, save } });

test("save pertama yang mustahil menurut aturan game ditolak", async () => {
  const mustahil = [
    { versi: 2, koin: 0, level: 999, xp: 0 },
    { versi: 2, koin: 0, level: 40, xp: 99999 },
    { versi: 2, koin: 0, level: 1, xp: 0, jurus: ["bangkit"] },
    { versi: 2, koin: 0, level: 1, xp: 0, bintang: { 30: 7 } },
    { versi: 2, koin: 0, level: 1, xp: 0, bintang: { 0: 8 } },
    { versi: 2, koin: 0, level: 1, xp: 0, warna_terbuka: [99] },
    { versi: 2, koin: 0, level: 1, xp: 0, juara: [1, 1] },
    { versi: 2, koin: 0, level: 1, xp: 0, tingkat_terbuka: 6 },
    { versi: 2, koin: 0, level: 1, xp: 0, tim: { latih: { lari: 99 } } },
    // Koleksi gacha milik server; klien tidak bisa mengklaim isinya.
    { versi: 2, koin: 0, level: 1, xp: 0, koleksi: ["bola-panda"] },
  ];
  for (const save of mustahil) {
    const r = await simpan(0, save);
    assert.equal(r.status, 422, JSON.stringify(save) + " -> " + JSON.stringify(r.json));
  }
  const awal = await simpan(0, { versi: 2, koin: 100, level: 1, xp: 0,
    tingkat_terbuka: 1, juara: [], bintang: {}, warna_terbuka: [] });
  assert.equal(awal.status, 200, JSON.stringify(awal.json));
});

test("lonjakan progres antar kiriman ditolak, progres wajar diterima", async () => {
  const dasar = { versi: 2, koin: 100, tingkat_terbuka: 1,
    juara: [], bintang: {}, warna_terbuka: [] };
  const lonjak = [
    { ...dasar, level: 40, xp: 1000 },
    { ...dasar, level: 1, xp: 0,
      bintang: Object.fromEntries([...Array(10).keys()].map((i) => [i, 7])) },
    { ...dasar, level: 1, xp: 0, juara: [1, 2] },
    { ...dasar, level: 1, xp: 0, tingkat_terbuka: 5 },
    { ...dasar, level: 1, xp: 0, tim: { latih: { lari: 5, tembak: 5, rebut: 5 } } },
  ];
  for (const save of lonjak) {
    const r = await simpan(1, save);
    assert.equal(r.status, 422, JSON.stringify(save) + " -> " + JSON.stringify(r.json));
  }
  const wajar = await simpan(1, { ...dasar, koin: 400, level: 3, xp: 50,
    tingkat_terbuka: 2, juara: [1], bintang: { 0: 7 }, jurus: ["kilat"] });
  assert.equal(wajar.status, 200, JSON.stringify(wajar.json));
  assert.equal(wajar.json.version, 2);
});

// Kunci simpanan game bertambah dari waktu ke waktu (terakhir "jelajah").
// Kalau server tidak ikut mengenalnya, setiap kiriman pemain yang masuk
// akun ditolak 422 dan progresnya tidak pernah sampai ke awan.
test("setiap kunci simpanan yang dikirim game dikenal server", async () => {
  const gd = await readFile(new URL("../../scripts/data.gd", import.meta.url), "utf8");
  const isi = gd.match(/func isi_simpan\(\) -> Dictionary:\n\treturn \{([\s\S]*?)\}\n/);
  assert.ok(isi, "isi_simpan() ditemukan di scripts/data.gd");
  const kunci = [...isi[1].matchAll(/"([a-z_]+)":/g)].map((m) => m[1]);
  assert.ok(kunci.includes("tim") && kunci.includes("jelajah"));
  for (const k of kunci) {
    const galat = validateSave({ [k]: undefined, versi: 2 }, {});
    assert.doesNotMatch(String(galat), /kunci tidak dikenal/, k);
  }
  const penuh = await simpan(2, { versi: 2, koin: 400, level: 3, xp: 50, tingkat_terbuka: 2, juara: [1], bintang: { 0: 7 },
    jurus: ["kilat"], warna_terbuka: [], jelajah: { kali: 3, bab: 1, cerita: 2, ujian: ["oper"], kerja: { antar: 2 }, nama: 12, garasi: [["sepeda", 1]] } });
  assert.equal(penuh.status, 200, JSON.stringify(penuh.json));
  const balik = await api("/v1/save", { token });
  assert.equal(balik.json.save.jelajah.bab, 1);
});
