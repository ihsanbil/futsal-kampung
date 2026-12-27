// Snapshot musim ranked wajib tepat waktu: hasil ranked yang masuk
// sesudah musim selesai, sebelum ada akses /v1/season, tidak boleh ikut
// snapshot musim itu. Poin live tetap berubah untuk musim berikutnya.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

const PIN = "84729163";
const ADMIN = "token-admin-uji-panjang";

async function buatApp(extra = {}) {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-musim-"));
  const mailer = new CaptureMailer();
  const app = await createApp({ port: 0, host: "127.0.0.1", adminToken: ADMIN,
    store: new FileStore(join(dir, "db.json")), mailer, resendCooldownMs: 0, hasilMinMs: 0,
    ...extra });
  const base = "http://127.0.0.1:" + (await app.listen()).port;
  const api = async (path, { method = "GET", token, body } = {}) => {
    const res = await fetch(base + path, { method,
      headers: { "content-type": "application/json",
        ...(token ? { authorization: "Bearer " + token } : {}) },
      body: body === undefined ? undefined : JSON.stringify(body) });
    return { status: res.status, json: await res.json().catch(() => null) };
  };
  const daftar = async (username) => {
    const email = username + "@uji.example";
    assert.equal((await api("/v1/auth/register", { method: "POST",
      body: { username, email, pin: PIN } })).status, 201);
    const mail = [...mailer.sent].reverse().find((m) => m.to === email);
    const code = mail.text.match(/\b([0-9]{6})\b/)[1];
    const ver = await api("/v1/auth/verify", { method: "POST",
      body: { username, code, platform: "mobile" } });
    assert.equal(ver.status, 200, JSON.stringify(ver.json));
    return ver.json.sessionToken;
  };
  return { app, api, daftar };
}

async function lagaRanked(api, tokenA, tokenB, pemenang) {
  let r = await api("/v1/ranked/queue", { method: "POST", token: tokenA,
    body: { action: "join" } });
  assert.equal(r.json.status, "menunggu", JSON.stringify(r.json));
  r = await api("/v1/ranked/queue", { method: "POST", token: tokenB,
    body: { action: "join" } });
  assert.equal(r.json.status, "berpasangan", JSON.stringify(r.json));
  const code = r.json.code;
  r = await api("/v1/ranked/result", { method: "POST", token: tokenA,
    body: { code, pemenang, skorSaya: 2, skorLawan: 0 } });
  assert.equal(r.json.status, "menunggu_lawan", JSON.stringify(r.json));
  r = await api("/v1/ranked/result", { method: "POST", token: tokenB,
    body: { code, pemenang, skorSaya: 0, skorLawan: 2 } });
  assert.equal(r.json.status, "dicatat", JSON.stringify(r.json));
  return r;
}

test("hasil ranked sesudah musim selesai tidak ikut snapshot, klaim sekali", async () => {
  // Timer dimatikan: yang diuji pemicu sebelum hasil ranked diterapkan.
  const { app, api, daftar } = await buatApp(
    { musimSnapshotIntervalMs: 0, roomTtlMs: 50, hasilMinMs: 0 });
  try {
    const a = await daftar("musim_a");
    const b = await daftar("musim_b");
    const kini = Date.now();
    let r = await api("/v1/admin/game/season", { method: "POST", token: ADMIN,
      body: { id: "musim-tepat", nama: "Musim Tepat", mulai: kini - 86400e3,
        selesai: kini + 86400e3, hadiah: [{ tingkat: "Gang", koin: 555 }] } });
    assert.equal(r.status, 200, JSON.stringify(r.json));
    // Laga semasa musim berjalan: a menang, poin live 1000 -> 1025.
    await lagaRanked(api, a, b, "musim_a");
    r = await api("/v1/ranked/me", { token: a });
    assert.equal(r.json.poin, 1025);
    // Musim selesai. Belum ada akses /v1/season sama sekali sesudah ini.
    r = await api("/v1/admin/game/season", { method: "POST", token: ADMIN,
      body: { id: "musim-tepat", nama: "Musim Tepat", mulai: kini - 86400e3,
        selesai: Date.now() - 1000, hadiah: [{ tingkat: "Gang", koin: 555 }] } });
    assert.equal(r.status, 200, JSON.stringify(r.json));
    // Hasil ranked masuk sesudah selesai, sebelum akses season:
    // poin live naik ke 1050 tetapi snapshot harus tetap 1025.
    await new Promise((res) => setTimeout(res, 90)); // pasangan lama kedaluwarsa
    await lagaRanked(api, a, b, "musim_a");
    r = await api("/v1/ranked/me", { token: a });
    assert.equal(r.json.poin, 1050, "poin live tetap diterapkan");
    r = await api("/v1/season", { token: a });
    assert.equal(r.json.profil.snapshot, true);
    assert.equal(r.json.profil.poin, 1025,
      "snapshot poin sebelum hasil pasca-musim, bukan sesudahnya");
    assert.equal(r.json.profil.menang, 1);
    assert.equal(r.json.hadiahSaya, 555);
    r = await api("/v1/season/claim", { method: "POST", token: a, body: {} });
    assert.equal(r.status, 200, JSON.stringify(r.json));
    assert.equal(r.json.hadiah.koin, 555);
    r = await api("/v1/season/claim", { method: "POST", token: a, body: {} });
    assert.equal(r.status, 409, "klaim musim tetap sekali");
    // Musim baru tidak rusak: profil live, snapshot lama utuh.
    r = await api("/v1/admin/game/season", { method: "POST", token: ADMIN,
      body: { id: "musim-baru", nama: "Musim Baru", mulai: Date.now(),
        selesai: Date.now() + 86400e3 } });
    assert.equal(r.status, 200, JSON.stringify(r.json));
    r = await api("/v1/season", { token: a });
    assert.equal(r.json.musim.id, "musim-baru");
    assert.equal(r.json.profil.poin, 1050, "musim baru memakai poin live");
    assert.notEqual(r.json.profil.snapshot, true);
    const snap = await app.store.getFeature("season_snapshot", "musim-tepat");
    assert.ok(snap, "snapshot musim lama tersimpan");
    assert.equal(snap.data.platform.mobile
      .find((x) => x.poin === 1025)?.menang, 1);
    assert.equal(await app.store.getFeature("season_snapshot", "musim-baru"),
      null, "musim baru belum di-snapshot");
  } finally {
    await app.close();
  }
});

test("timer server membuat snapshot musim selesai tanpa akses pemain", async () => {
  const { app, api } = await buatApp({ musimSnapshotIntervalMs: 25 });
  try {
    const kini = Date.now();
    const r = await api("/v1/admin/game/season", { method: "POST", token: ADMIN,
      body: { id: "musim-timer", nama: "Musim Timer", mulai: kini - 86400e3,
        selesai: kini - 1000 } });
    assert.equal(r.status, 200, JSON.stringify(r.json));
    let snap = null;
    for (let i = 0; i < 40 && !snap; i++) {
      snap = await app.store.getFeature("season_snapshot", "musim-timer");
      if (!snap) await new Promise((res) => setTimeout(res, 25));
    }
    assert.ok(snap, "snapshot dibuat timer tanpa akses /v1/season");
    assert.ok(snap.data.dibuatPada >= kini - 1000);
    // Idempoten: tick berikutnya tidak menimpa snapshot yang sudah ada.
    const dibuatPada = snap.data.dibuatPada;
    await new Promise((res) => setTimeout(res, 90));
    snap = await app.store.getFeature("season_snapshot", "musim-timer");
    assert.equal(snap.data.dibuatPada, dibuatPada);
  } finally {
    await app.close();
  }
});
