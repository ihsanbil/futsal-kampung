// Akun GM pemilik: koin selalu 999999, gacha tidak gagal koin dan
// tidak mengurangi. Pemain biasa tetap dibatasi dan galatnya jelas.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

let app, base, mailer, gm, biasa;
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
  return ver.json.sessionToken;
}
before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-gm-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    gmUsernames: ["gm_uji"], adminToken: "token-admin-uji-1234567890",
    store: new FileStore(join(dir, "db.json")), mailer, resendCooldownMs: 0 });
  base = "http://127.0.0.1:" + (await app.listen()).port;
  gm = await daftar("gm_uji");
  biasa = await daftar("biasa_uji");
});
after(async () => { await app.close(); });

test("GM koin 999999 dari save kosong, belanja tidak mengurangi", async () => {
  let r = await api("/v1/save", { token: gm });
  assert.equal(r.json.gm, true);
  assert.equal(r.json.koin, 999999);
  // Klien lama 1.1.1 belum kenal flag gm: save GM wajib
  // dimaterialisasi berkoin penuh (bukan null) dan versi bergerak
  // tiap sinkron awal, supaya klien lama memuatnya dan koin turun.
  assert.equal(r.json.save.koin, 999999);
  const versiAwal = r.json.version;
  assert.ok(versiAwal >= 1);
  r = await api("/v1/save", { token: gm });
  assert.equal(r.json.version, versiAwal + 1);
  assert.equal(r.json.save.koin, 999999);
  // Unggahan koin belum penuh dijawab bentrok sesudah gabungan
  // tersimpan, supaya klien lama memuat save berkoin penuh.
  r = await api("/v1/save", { method: "PUT", token: gm,
    body: { baseVersion: r.json.version, save: { versi: 2, koin: 0, level: 1 } } });
  assert.equal(r.status, 409);
  assert.equal(r.json.error, "save_bentrok");
  assert.equal(r.json.koin, 999999);
  r = await api("/v1/save", { token: gm });
  assert.equal(r.json.save.koin, 999999);
  // Simulasi belanja toko: klien mengirim koin berkurang, server
  // mengembalikan penuh lewat bentrok yang sama.
  r = await api("/v1/save", { method: "PUT", token: gm,
    body: { baseVersion: r.json.version,
      save: { versi: 2, koin: 12, level: 1 } } });
  assert.equal(r.status, 409);
  assert.equal(r.json.koin, 999999);
  // Sesudah klien memuat koin penuh, unggahan biasa lolos 200.
  r = await api("/v1/save", { token: gm });
  r = await api("/v1/save", { method: "PUT", token: gm,
    body: { baseVersion: r.json.version,
      save: { versi: 2, koin: 999999, level: 1 } } });
  assert.equal(r.status, 200);
  assert.equal(r.json.koin, 999999);
  r = await api("/v1/profile/gm_uji", { token: gm });
  assert.equal(r.json.gm, true);
  assert.equal(r.json.koin, 999999);
  // Pemain lain tidak melihat penanda GM.
  r = await api("/v1/profile/gm_uji", { token: biasa });
  assert.equal(r.json.gm, undefined);
  assert.equal(r.json.koin, undefined);
});

test("gacha GM tidak gagal koin dan saldo tetap penuh", async () => {
  let r = await api("/v1/gacha", { token: gm });
  assert.equal(r.json.aktif, true);
  assert.equal(r.json.saldoKoin, 999999);
  assert.equal(r.json.gm, true);
  for (let i = 0; i < 3; i++) {
    r = await api("/v1/gacha/spin", { method: "POST", token: gm, body: {} });
    assert.equal(r.status, 200, JSON.stringify(r.json));
    assert.equal(r.json.saldoKoin, 999999);
  }
});

test("pemain biasa tidak bisa klaim GM, galat gacha jelas", async () => {
  let r = await api("/v1/save", { method: "PUT", token: biasa,
    body: { baseVersion: 0, save: { versi: 2, koin: 999999, level: 1 } } });
  assert.equal(r.status, 422, "koin awal mustahil ditolak");
  r = await api("/v1/gacha/spin", { method: "POST", token: biasa, body: {} });
  assert.equal(r.status, 409);
  assert.equal(r.json.error, "save_belum_ada");
  r = await api("/v1/save", { method: "PUT", token: biasa,
    body: { baseVersion: 0, save: { versi: 2, koin: 10, level: 1 } } });
  assert.equal(r.status, 200);
  assert.equal(r.json.gm, undefined);
  r = await api("/v1/gacha", { token: biasa });
  assert.equal(r.json.saldoKoin, 10);
  assert.equal(r.json.gm, undefined);
  r = await api("/v1/gacha/spin", { method: "POST", token: biasa, body: {} });
  assert.equal(r.status, 409);
  assert.equal(r.json.error, "koin_kurang");
  assert.equal(r.json.harga, 100);
  assert.equal(r.json.saldoKoin, 10);
});

test("login dan healthz menyatakan GM terkonfigurasi", async () => {
  const masuk = await api("/v1/auth/login", { method: "POST",
    body: { username: "GM_UJI", pin: PIN, platform: "mobile" } });
  assert.equal(masuk.status, 200);
  assert.equal(masuk.json.gm, true);
  assert.equal(masuk.json.koin, 999999);
  const sehat = await api("/healthz");
  assert.equal(sehat.json.ok, true);
  assert.equal(sehat.json.gmTerkonfigurasi, 1);
  const profil = await api("/v1/profile/GM_UJI", { token: masuk.json.sessionToken });
  assert.equal(profil.status, 200);
  assert.equal(profil.json.username, "gm_uji");
});

test("klien lama 1.1.1: lokal level 15 menang unggah, koin GM tetap turun", async () => {
  // Banding progres klien 1.1.1 (scripts/online.gd banding_progres):
  // level dulu, koin paling akhir. Save GM server masih level 1,
  // lokal level 15 koin 1194 bintang 8, jadi lokal menang dan
  // diunggah; tanpa bentrok paksa layar tetap 1194.
  const ringkas = (d) => {
    let bintang = 0;
    for (const v of Object.values(d.bintang || {}))
      bintang += [0, 1, 1, 2, 1, 2, 2, 3][v & 7];
    return { level: d.level || 1, tingkat_terbuka: d.tingkat_terbuka || 1,
      juara: (d.juara || []).length, tingkat: d.karier?.tingkat || 0,
      musim: d.legenda?.musim || 0, bintang, xp: d.xp || 0,
      koin: d.koin || 0 };
  };
  const banding = (a, b) => {
    const ra = ringkas(a), rb = ringkas(b);
    for (const k of ["level", "tingkat_terbuka", "juara", "tingkat",
      "musim", "bintang", "xp", "koin"])
      if (ra[k] !== rb[k]) return ra[k] > rb[k] ? 1 : -1;
    return 0;
  };
  const lokal = { versi: 2, level: 15, xp: 40, koin: 1194,
    tingkat_terbuka: 3, juara: [1, 2],
    bintang: { 0: 7, 1: 7, 2: 3 }, tim: { nama: "Bilhaq fc" } };
  // Sinkron awal klien lama: GET save GM, lokal menang, unggah lokal.
  let r = await api("/v1/save", { token: gm });
  assert.ok(banding(lokal, r.json.save) > 0, "lokal level 15 menang");
  r = await api("/v1/save", { method: "PUT", token: gm,
    body: { baseVersion: r.json.version, save: lokal } });
  assert.equal(r.status, 409, "server memaksa klien lama memuat ulang");
  // Penangan 409 klien lama: GET, banding lagi, muat save server.
  r = await api("/v1/save", { token: gm });
  assert.ok(banding(lokal, r.json.save) < 0,
    "gabungan progres sama, koin penuh menang");
  const dimuat = r.json.save;
  assert.equal(dimuat.koin, 999999);
  assert.equal(dimuat.level, 15, "level tidak terhapus");
  assert.equal(ringkas(dimuat).bintang, 8, "bintang tidak terhapus");
  assert.equal(dimuat.tim.nama, "Bilhaq fc", "tim tidak terhapus");
  // Unggahan sesudah memuat koin penuh lolos biasa, tanpa putaran.
  r = await api("/v1/save", { method: "PUT", token: gm,
    body: { baseVersion: r.json.version, save: dimuat } });
  assert.equal(r.status, 200);
});

test("auth chat mendorong save_berubah hanya ke akun GM", async () => {
  // Aplikasi GM yang sudah lama terbuka tidak menarik save lagi selama
  // lokal tidak berubah; deploy server memutus chat dan klien
  // menyambung ulang, jadi auth chat wajib mendorong sinkron ulang.
  // Pemain biasa tidak menerima dorongan dan penanda GM tidak bocor.
  const sambung = (token) => new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws/chat");
    const antre = [];
    const penunggu = [];
    ws.onmessage = (ev) => {
      const item = JSON.parse(ev.data);
      if (penunggu.length) penunggu.shift()(item);
      else antre.push(item);
    };
    ws.next = (ms = 3000) => new Promise((res, rej) => {
      if (antre.length) return res(antre.shift());
      const t = setTimeout(() => rej(new Error("timeout chat")), ms);
      penunggu.push((v) => { clearTimeout(t); res(v); });
    });
    ws.onopen = () => {
      ws.send(JSON.stringify({ type: "auth", sessionToken: token,
        aturanChat: true }));
      resolve(ws);
    };
    ws.onerror = reject;
  });
  const wsGm = await sambung(gm);
  assert.equal((await wsGm.next()).type, "riwayat");
  const dorongan = await wsGm.next();
  assert.equal(dorongan.type, "save_berubah");
  assert.equal(dorongan.gm, true);
  assert.equal(dorongan.koin, 999999);
  wsGm.close();
  const wsBiasa = await sambung(biasa);
  assert.equal((await wsBiasa.next()).type, "riwayat");
  await assert.rejects(wsBiasa.next(400), /timeout chat/,
    "pemain biasa tidak menerima save_berubah");
  wsBiasa.close();
});

test("save GM bentuk progres di luar rentang tetap diterima, admin diagnosis dan paksa", async () => {
  // Save asli pemilik bisa berisi jurus/xp/bintang di luar rentang
  // pemain biasa; penolakan 422 membuat klien lama tidak pernah
  // memuat koin penuh. GM bebas bentuk progres, kunci tetap dijaga.
  let r = await api("/v1/save", { token: gm });
  const lokal = { versi: 2, level: 15, xp: 9999, koin: 1194,
    jurus: ["kilat", "warga", "laser"], bintang: { 99: 7 },
    koleksi: ["bukan-dari-gacha"], tim: { nama: "Bilhaq fc" } };
  r = await api("/v1/save", { method: "PUT", token: gm,
    body: { baseVersion: r.json.version, save: lokal } });
  assert.equal(r.status, 409, JSON.stringify(r.json));
  r = await api("/v1/save", { token: gm });
  assert.equal(r.json.save.koin, 999999);
  assert.equal(r.json.save.level, 15);
  assert.equal(r.json.save.tim.nama, "Bilhaq fc");
  // Panel admin: overview menampilkan diagnosis GM dan memaksa
  // save berkoin penuh; gm-force hanya untuk username GM terdaftar.
  const admin = "token-admin-uji-1234567890";
  r = await api("/v1/admin/game/overview", { token: admin });
  assert.equal(r.status, 200);
  assert.equal(r.json.gmAkun.length, 1);
  assert.equal(r.json.gmAkun[0].username, "gm_uji");
  assert.equal(r.json.gmAkun[0].ada, true);
  assert.equal(r.json.gmAkun[0].level, 15);
  assert.equal(r.json.gmAkun[0].koin, 999999);
  r = await api("/v1/admin/game/gm-force", { method: "POST", token: admin,
    body: { username: "biasa_uji" } });
  assert.equal(r.status, 404, "bukan GM tidak bisa dipaksa");
  r = await api("/v1/admin/game/gm-force", { method: "POST", token: admin,
    body: { username: "gm_uji" } });
  assert.equal(r.status, 200);
  assert.equal(r.json.gmAkun[0].koin, 999999);
});
