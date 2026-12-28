import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import net from "node:net";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";
import { catatRiwayat } from "../src/fitur.js";
import { saringChat } from "../src/filter.js";
import { validUsername } from "../src/server.js";

let app, base, mailer, port;
const PIN = "84729163";
async function api(path, { method = "GET", token, body, raw } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}) },
    body: raw !== undefined ? raw : body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
const codeFor = (to) => [...mailer.sent].reverse()
  .find((m) => m.to === to).text.match(/\b([0-9]{6})\b/)[1];
async function verified(u) {
  const reg = await api("/v1/auth/register", { method: "POST",
    body: { username: u, email: u + "@uji.example", pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  const ver = await api("/v1/auth/verify", { method: "POST",
    body: { username: u, code: codeFor(u + "@uji.example") } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json.sessionToken;
}
before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer,
    resendCooldownMs: 0, hasilMinMs: 0, adminToken: "admintest123" });
  const addr = await app.listen();
  port = addr.port;
  base = `http://127.0.0.1:${port}`;
});
after(async () => { await app.close(); });

test("badan JSON bukan objek ditolak 400 dan server tetap hidup", async () => {
  for (const raw of ["null", "[1,2]", "\"teks\"", "42"]) {
    const r = await api("/v1/auth/register", { method: "POST", raw });
    assert.equal(r.status, 400, raw);
    assert.equal(r.json.error, "json_tidak_sah");
  }
  // Jalur admin game dulu mematikan proses lewat promise tak di-await.
  const adm = await api("/v1/admin/game/gacha", { method: "POST",
    token: "admintest123", raw: "null" });
  assert.equal(adm.status, 400);
  const adm2 = await api("/v1/admin/game/gacha", { method: "POST",
    token: "admintest123", body: { isi: [null, { nama: "Bola Uji", tingkat: "biasa" }] } });
  assert.equal(adm2.status, 200);
  const health = await api("/healthz");
  assert.equal(health.status, 200);
});

test("target permintaan rusak dan persen rusak tidak mematikan server", async () => {
  const token = await verified("persenuser");
  const profil = await api("/v1/profile/%E0%A4%A", { token });
  assert.equal(profil.status, 404);
  const jawaban = await new Promise((resolve) => {
    const s = net.connect(port, "127.0.0.1", () =>
      s.write("OPTIONS * HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n"));
    let data = "";
    s.on("data", (d) => { data += d; });
    s.on("close", () => resolve(data));
    s.on("error", () => resolve(data));
    setTimeout(() => { s.destroy(); resolve(data); }, 3000);
  });
  assert.match(jawaban, /^HTTP\/1\.1 (400|401|404)/);
  const health = await api("/healthz");
  assert.equal(health.status, 200);
});

function wsRoom(sessionToken, roomToken) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws");
    ws.onopen = () => {
      ws.send(JSON.stringify({ type: "auth", sessionToken, roomToken }));
      resolve(ws);
    };
    ws.onerror = reject;
  });
}
const tunggu = (ms) => new Promise((r) => setTimeout(r, ms));

test("logout di tengah laga ranked yang sudah mulai tetap kalah", async () => {
  const t1 = await verified("rankedkabur1");
  const t2 = await verified("rankedkabur2");
  let r = await api("/v1/ranked/queue", { method: "POST", token: t1, body: {} });
  assert.equal(r.json.status, "menunggu");
  r = await api("/v1/ranked/queue", { method: "POST", token: t2, body: {} });
  assert.equal(r.json.status, "berpasangan");
  const m2 = r.json;
  r = await api("/v1/ranked/queue", { method: "GET", token: t1 });
  const m1 = r.json;
  const ws1 = await wsRoom(t1, m1.roomToken);
  const ws2 = await wsRoom(t2, m2.roomToken);
  await tunggu(300); // dua duanya tersambung di lobi
  ws1.send(new Uint8Array([4])); ws2.send(new Uint8Array([5]));
  await tunggu(100); // MULAI + SIAP: laga benar mulai
  // Antre mode lain di tengah laga ditolak.
  r = await api("/v1/casual/queue", { method: "POST", token: t1, body: {} });
  assert.equal(r.status, 409);
  assert.equal(r.json.error, "laga_berjalan");
  // Kabur lewat logout-all: yang kabur kalah, lawan menang.
  r = await api("/v1/auth/logout-all", { method: "POST", token: t1 });
  assert.equal(r.status, 200);
  const poin2 = await api("/v1/ranked/me", { token: t2 });
  assert.equal(poin2.json.poin, 1025);
  assert.equal(poin2.json.menang, 1);
  const login1 = await api("/v1/auth/login", { method: "POST",
    body: { username: "rankedkabur1", pin: PIN } });
  const poin1 = await api("/v1/ranked/me", { token: login1.json.sessionToken });
  assert.equal(poin1.json.poin, 980);
  assert.equal(poin1.json.kalah, 1);
  ws1.close(); ws2.close();
});

test("gabung ruang dan antre paralel tidak dobel walau database lambat", async () => {
  // Store berkas dengan jeda di cek blokir meniru latensi query
  // Postgres, tempat jendela balapnya berada di produksi.
  class Lambat extends FileStore {
    async listBlocks(id) {
      await new Promise((r) => setTimeout(r, 60));
      return super.listBlocks(id);
    }
  }
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit-lambat-"));
  const mailer2 = new CaptureMailer();
  const app2 = await createApp({ port: 0, host: "127.0.0.1",
    store: new Lambat(join(dir, "db.json")), mailer: mailer2,
    resendCooldownMs: 0, hasilMinMs: 0 });
  const addr = await app2.listen();
  const base2 = `http://127.0.0.1:${addr.port}`;
  const api2 = async (path, { method = "GET", token, body } = {}) => {
    const res = await fetch(base2 + path, { method,
      headers: { "content-type": "application/json",
        ...(token ? { authorization: "Bearer " + token } : {}) },
      body: body === undefined ? undefined : JSON.stringify(body) });
    return { status: res.status, json: await res.json().catch(() => null) };
  };
  const buat = async (u) => {
    await api2("/v1/auth/register", { method: "POST",
      body: { username: u, email: u + "@uji.example", pin: PIN } });
    const code = [...mailer2.sent].reverse().find((m) => m.to === u + "@uji.example")
      .text.match(/\b([0-9]{6})\b/)[1];
    const v = await api2("/v1/auth/verify", { method: "POST",
      body: { username: u, code } });
    return v.json.sessionToken;
  };
  try {
    const [a, b, c, d, e] = await Promise.all(
      ["lambat_a", "lambat_b", "lambat_c", "lambat_d", "lambat_e"].map(buat));
    const ruang = await api2("/v1/rooms", { method: "POST", token: a });
    const gabung = await Promise.all([b, c].map((t) =>
      api2("/v1/rooms/join", { method: "POST", token: t,
        body: { code: ruang.json.code } })));
    assert.deepEqual(gabung.map((x) => x.status).sort(), [200, 404],
      "hanya satu tamu yang masuk ruang");
    // Antre: yang kalah gabung ruang menunggu (yang menang sudah
    // punya kehadiran di ruang), d dan e berebut bersamaan.
    const kalahGabung = gabung[0].status === 404 ? b : c;
    const tungguAntre = await api2("/v1/casual/queue",
      { method: "POST", token: kalahGabung, body: {} });
    assert.equal(tungguAntre.json.status, "menunggu");
    const antre = await Promise.all([d, e].map((t) =>
      api2("/v1/casual/queue", { method: "POST", token: t, body: {} })));
    assert.deepEqual(antre.map((x) => x.json.status).sort(),
      ["berpasangan", "menunggu"], "lawan yang sama tidak diambil dua kali");
    // Daftar paralel username sama beda huruf: hanya satu akun.
    const daftar = await Promise.all([0, 1, 2].map((i) =>
      api2("/v1/auth/register", { method: "POST",
        body: { username: i % 2 ? "NamaSama" : "namasama",
          email: `namasama${i}@uji.example`, pin: PIN } })));
    assert.deepEqual(daftar.map((x) => x.status).sort(), [201, 409, 409]);
  } finally {
    await app2.close();
  }
});

test("gacha wajib koin penuh dan hadiah tidak menembus batas koin", async () => {
  const t = await verified("gachaaudit");
  let r = await api("/v1/save", { method: "PUT", token: t,
    body: { baseVersion: 0, save: { versi: 2, koin: 90, level: 1 } } });
  assert.equal(r.status, 200);
  const g = await api("/v1/gacha", { token: t });
  const akun = app.store.data.accounts.find((a) => a.username === "gachaaudit");
  // Koleksi lengkap: hasil apa pun duplikat dan kembali 20 koin,
  // dulu putaran lolos dengan koin 90 untuk harga 100.
  await app.store.putFeature({ kind: "gacha_state", id: akun.id,
    accountId: akun.id, updatedAt: Date.now(),
    data: { pity: 0, koleksi: g.json.gacha.isi.map((x) => x.id) } });
  r = await api("/v1/gacha/spin", { method: "POST", token: t });
  assert.equal(r.status, 409);
  assert.equal(r.json.error, "koin_kurang");
  r = await api("/v1/save", { token: t });
  assert.equal(r.json.save.koin, 90, "koin tidak terpotong");
  // Hadiah di saldo maksimum ditolak dan tetap di kotak.
  const row = app.store.data.saves.find((x) => x.accountId === akun.id);
  row.save = { ...row.save, koin: 10_000_000 };
  const hadiah = await api("/v1/admin/game/reward", { method: "POST",
    token: "admintest123",
    body: { username: "gachaaudit", judul: "Uji penuh", koin: 1000 } });
  assert.equal(hadiah.status, 200);
  r = await api("/v1/rewards/claim", { method: "POST", token: t,
    body: { id: hadiah.json.hadiah.id } });
  assert.equal(r.status, 409);
  assert.equal(r.json.error, "saldo_penuh");
  row.save = { ...row.save, koin: 5000 };
  r = await api("/v1/rewards/claim", { method: "POST", token: t,
    body: { id: hadiah.json.hadiah.id } });
  assert.equal(r.status, 200);
  assert.equal(r.json.saldoKoin, 6000);
});

test("surat lupa PIN dibatasi per alamat, bukan hanya per akun", async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit-surat-"));
  const mailer2 = new CaptureMailer();
  const app2 = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer: mailer2,
    resendCooldownMs: 0, hasilMinMs: 0, suratMaxPerIp: 3 });
  const addr = await app2.listen();
  const base2 = `http://127.0.0.1:${addr.port}`;
  const api2 = async (path, body) => {
    const res = await fetch(base2 + path, { method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(body) });
    return { status: res.status, json: await res.json().catch(() => null) };
  };
  try {
    for (const u of ["surat_a", "surat_b", "surat_c", "surat_d"]) {
      await api2("/v1/auth/register",
        { username: u, email: u + "@uji.example", pin: PIN });
      const code = [...mailer2.sent].reverse()
        .find((m) => m.to === u + "@uji.example").text.match(/\b([0-9]{6})\b/)[1];
      await api2("/v1/auth/verify", { username: u, code });
    }
    const sebelum = mailer2.sent.length;
    for (const u of ["surat_a", "surat_b", "surat_c", "surat_d"]) {
      const r = await api2("/v1/auth/forgot", { email: u + "@uji.example" });
      assert.equal(r.status, 200, "jawaban tetap sama");
    }
    assert.equal(mailer2.sent.length - sebelum, 3,
      "alamat yang sama hanya memicu 3 surat");
  } finally {
    await app2.close();
  }
});

function frameMentah(opcode, payload, { rsv = 0, fin = true } = {}) {
  const mask = Buffer.from([1, 2, 3, 4]);
  const isi = Buffer.from(payload);
  let kepala;
  if (isi.length < 126) {
    kepala = Buffer.from([(fin ? 0x80 : 0) | rsv | opcode, 0x80 | isi.length]);
  } else {
    kepala = Buffer.alloc(4);
    kepala[0] = (fin ? 0x80 : 0) | rsv | opcode;
    kepala[1] = 0x80 | 126;
    kepala.writeUInt16BE(isi.length, 2);
  }
  const tertutup = Buffer.from(isi.map((b, i) => b ^ mask[i % 4]));
  return Buffer.concat([kepala, mask, tertutup]);
}
function wsMentah(frame) {
  return new Promise((resolve) => {
    const s = net.connect(port, "127.0.0.1", () => {
      s.write("GET /v1/ws/chat HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\n" +
        "Connection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n" +
        "Sec-WebSocket-Version: 13\r\n\r\n");
    });
    let data = Buffer.alloc(0), terkirim = false;
    s.on("data", (d) => {
      data = Buffer.concat([data, d]);
      if (!terkirim && data.includes("\r\n\r\n")) {
        terkirim = true;
        data = data.subarray(data.indexOf("\r\n\r\n") + 4);
        s.write(frame);
      }
      // Frame close server: opcode 8, kode di dua bait pertama isi.
      if (terkirim && data.length >= 4 && (data[0] & 0x0f) === 8) {
        resolve(data.readUInt16BE(2));
        s.destroy();
      }
    });
    s.on("error", () => resolve(0));
    s.on("close", () => resolve(0));
    setTimeout(() => { s.destroy(); resolve(0); }, 3000);
  });
}

test("frame WebSocket tidak sah ditutup dengan kode protokol", async () => {
  // Bit RSV tanpa ekstensi yang dinegosiasikan.
  assert.equal(await wsMentah(frameMentah(0x1, "halo", { rsv: 0x40 })), 1002);
  // Frame kendali ping lebih dari 125 bait.
  assert.equal(await wsMentah(frameMentah(0x9, Buffer.alloc(126))), 1002);
  // Teks bukan UTF-8 sah.
  assert.equal(await wsMentah(frameMentah(0x1, Buffer.from([0xff, 0xfe]))), 1007);
  // Frame mengumumkan isi raksasa: ditolak dari kepalanya saja.
  const kepala = Buffer.alloc(4);
  kepala[0] = 0x82; kepala[1] = 0x80 | 126;
  kepala.writeUInt16BE(60000, 2);
  assert.equal(await wsMentah(Buffer.concat([kepala, Buffer.from([1, 2, 3, 4])])), 1009);
});

test("kode ruang dipakai ulang tidak menimpa riwayat dan sesi kedaluwarsa dipangkas", async () => {
  const pemain = [
    { id: "riwayat-a", username: "riwayat_a", platform: "mobile" },
    { id: "riwayat-b", username: "riwayat_b", platform: "mobile" },
  ];
  await catatRiwayat(app.store, { code: "123456", mode: "seru", pemain,
    skor: [3, 1], pemenangId: "riwayat-a", poin: [0, 0] });
  await catatRiwayat(app.store, { code: "123456", mode: "seru", pemain,
    skor: [0, 2], pemenangId: "riwayat-b", poin: [0, 0] });
  const riwayat = await app.store.listFeatures("history", "riwayat-a");
  assert.equal(riwayat.length, 2, "dua laga berkode sama dua duanya tercatat");
  // Sesi kedaluwarsa akun yang sama dibuang saat sesi baru dibuat.
  await app.store.createSession({ tokenHash: "lama", accountId: "riwayat-a",
    platform: "mobile", expiresAt: Date.now() - 1000, createdAt: 0 });
  await app.store.createSession({ tokenHash: "baru", accountId: "riwayat-a",
    platform: "mobile", expiresAt: Date.now() + 100000, createdAt: Date.now() });
  assert.equal(await app.store.getSession("lama"), null);
  assert.ok(await app.store.getSession("baru"));
  app.sapuBerkala(); // tidak melempar galat
});

test("saringan dan username tidak lolos lewat huruf fullwidth atau aksen", () => {
  for (const t of ["ａｎｊｉｎｇ", "ànjing", "anjıng", "contoh。com",
    "０８１２３４５６７８９０"])
    assert.equal(saringChat(t).ok, false, t);
  assert.equal(saringChat("main bagus sekali").ok, true);
  for (const u of ["ａｄｍｉｎ", "4dm1n", "HAQ Studio"])
    assert.equal(validUsername(u), false, u);
  assert.equal(validUsername("Budi Santoso"), true);
});

test("ganti username tidak memutus turnamen dan bukti main tidak dobel", async () => {
  const t = await verified("turnamenlama");
  let r = await api("/v1/admin/game/tournament", { method: "POST",
    token: "admintest123",
    body: { id: "audit-turnamen", nama: "Audit", mulai: Date.now() + 86400e3,
      platform: "semua", hadiahKoin: 100 } });
  assert.equal(r.status, 200);
  r = await api("/v1/tournaments/join", { method: "POST", token: t,
    body: { id: "audit-turnamen" } });
  assert.equal(r.json.turnamen.terdaftar, true);
  r = await api("/v1/account/username", { method: "POST", token: t,
    body: { username: "turnamenbaru" } });
  assert.equal(r.status, 200);
  r = await api("/v1/tournaments", { token: t });
  const t1 = r.json.turnamen.find((x) => x.id === "audit-turnamen");
  assert.equal(t1.terdaftar, true);
  assert.ok(t1.peserta.includes("turnamenbaru"));
  assert.ok(!t1.peserta.includes("turnamenlama"));

  // Bukti main yang sama diklaim dua turnamen: yang kedua ditolak
  // sejak laporan pertama, tidak menunggu laga pertama selesai.
  const nama = ["bukti_a", "bukti_b", "bukti_c", "bukti_d"];
  const token = {};
  for (const u of nama) token[u] = await verified(u);
  for (const id of ["audit-bukti-1", "audit-bukti-2"])
    await app.store.putFeature({ kind: "tournament", id, accountId: null,
      updatedAt: Date.now(),
      data: { id, nama: id, mulai: Date.now() - 1000, platform: "semua",
        hadiahKoin: 100, peserta: nama } });
  const akunA = app.store.data.accounts.find((a) => a.username === "bukti_a");
  await app.store.putFeature({ kind: "history", id: "bukti-riwayat-1",
    accountId: akunA.id, updatedAt: Date.now(),
    data: { code: "654321", mode: "seru", lawan: "bukti_b",
      platform: "mobile", platformLawan: "mobile", skorSaya: 3,
      skorLawan: 1, hasil: "menang", poin: 0, waktu: Date.now() } });
  r = await api("/v1/tournaments/result", { method: "POST", token: token.bukti_a,
    body: { id: "audit-bukti-1", skorSaya: 3, skorLawan: 1 } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  r = await api("/v1/tournaments/result", { method: "POST", token: token.bukti_a,
    body: { id: "audit-bukti-2", skorSaya: 3, skorLawan: 1 } });
  assert.equal(r.status, 409);
  assert.equal(r.json.error, "bukti_main_turnamen_tidak_ada");
});

test("username akun terhapus dicadangkan dari penyamar", async () => {
  const t = await verified("hapusmenyamar");
  let r = await api("/v1/account/delete", { method: "POST", token: t,
    body: { pin: PIN } });
  assert.equal(r.status, 200);
  r = await api("/v1/auth/register", { method: "POST",
    body: { username: "HapusMenyamar", email: "penyamar@uji.example", pin: PIN } });
  assert.equal(r.status, 409);
});

test("akses data terbatas: limit, sejak, statistik, dan papan satu query", async () => {
  const terbatas = await app.store.listFeatures("history", "riwayat-a", 1);
  assert.equal(terbatas.length, 1);
  const sejak = await app.store.listFeaturesSince("history", "riwayat-a",
    Date.now() + 100000);
  assert.equal(sejak.length, 0);
  const stat = await app.store.statistikHistory("riwayat-a");
  assert.deepEqual(stat, { lagaOnline: 2, gol: 3, menang: 1, kalah: 1, seri: 0 });
  const papan = await app.store.listRankedAccounts("mobile");
  assert.ok(Array.isArray(papan));
  const akun = await app.store.getAccountsByIds(["riwayat-a", "tidak-ada"]);
  assert.equal(akun.length, 0);
});

test("kiriman save bentrok tidak menghabiskan jatah koin per jam", async () => {
  const t = await verified("saveaudit");
  let r = await api("/v1/save", { method: "PUT", token: t,
    body: { baseVersion: 0, save: { versi: 2, koin: 0, level: 1 } } });
  assert.equal(r.status, 200);
  const dua = await Promise.all([0, 1].map(() =>
    api("/v1/save", { method: "PUT", token: t,
      body: { baseVersion: 1, save: { versi: 2, koin: 4000, level: 1 } } })));
  assert.deepEqual(dua.map((x) => x.status).sort(), [200, 409]);
  // Sisa jatah jam ini 1000: kiriman berikut harus lolos.
  r = await api("/v1/save", { method: "PUT", token: t,
    body: { baseVersion: 2, save: { versi: 2, koin: 5000, level: 1 } } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
});

test("undangan teman masuk dibatasi supaya pemain tidak dibanjiri", async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-audit-teman-"));
  const mailer2 = new CaptureMailer();
  const app2 = await createApp({ port: 0, host: "127.0.0.1",
    store: new FileStore(join(dir, "db.json")), mailer: mailer2,
    resendCooldownMs: 0, hasilMinMs: 0, friendPendingMax: 2 });
  const addr = await app2.listen();
  const base2 = `http://127.0.0.1:${addr.port}`;
  const api2 = async (path, { method = "POST", token, body } = {}) => {
    const res = await fetch(base2 + path, { method,
      headers: { "content-type": "application/json",
        ...(token ? { authorization: "Bearer " + token } : {}) },
      body: body === undefined ? undefined : JSON.stringify(body) });
    return { status: res.status, json: await res.json().catch(() => null) };
  };
  const buat = async (u) => {
    await api2("/v1/auth/register",
      { body: { username: u, email: u + "@uji.example", pin: PIN } });
    const code = [...mailer2.sent].reverse()
      .find((m) => m.to === u + "@uji.example").text.match(/\b([0-9]{6})\b/)[1];
    return (await api2("/v1/auth/verify", { body: { username: u, code } }))
      .json.sessionToken;
  };
  try {
    await buat("banjir_target");
    const pengirim = await Promise.all(
      ["banjir_a", "banjir_b", "banjir_c"].map(buat));
    const hasil = [];
    for (const t of pengirim)
      hasil.push(await api2("/v1/friends/request",
        { token: t, body: { username: "banjir_target" } }));
    assert.deepEqual(hasil.map((x) => x.status), [200, 200, 400]);
  } finally {
    await app2.close();
  }
});

test("sesi aktif per akun dibatasi 20", async () => {
  for (let i = 0; i < 25; i++)
    await app.store.createSession({ tokenHash: "sesi-" + i,
      accountId: "sesi-audit", platform: "mobile",
      expiresAt: Date.now() + 100000, createdAt: Date.now() + i });
  const milik = app.store.data.sessions
    .filter((x) => x.accountId === "sesi-audit");
  assert.equal(milik.length, 20);
  assert.ok(await app.store.getSession("sesi-24"));
  assert.equal(await app.store.getSession("sesi-0"), null);
});
