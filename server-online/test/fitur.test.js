// Menu online lanjutan dan panel admin satu pintu: riwayat, profil,
// statistik, kotak hadiah, misi, turnamen, musim, unduh data, ganti
// username, dan kendali admin hanya lewat token server.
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
const ADMIN = "token-admin-uji-panjang";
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
function wsChat(token) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws/chat");
    const queue = [], waiters = [];
    ws.onmessage = (ev) => {
      const item = JSON.parse(ev.data);
      const i = waiters.findIndex((w) => w.type === item.type);
      if (i >= 0) waiters.splice(i, 1)[0].res(item); else queue.push(item);
    };
    ws.tunggu = (type) => new Promise((res, rej) => {
      const i = queue.findIndex((m) => m.type === type);
      if (i >= 0) return res(queue.splice(i, 1)[0]);
      const t = setTimeout(() => rej(new Error("timeout menunggu " + type)), 3000);
      waiters.push({ type, res: (v) => { clearTimeout(t); res(v); } });
    });
    ws.onopen = () => { ws.send(JSON.stringify({ type: "auth", sessionToken: token })); resolve(ws); };
    ws.onerror = reject;
  });
}
before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-fitur-"));
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1", adminToken: ADMIN,
    store: new FileStore(join(dir, "db.json")), mailer, resendCooldownMs: 0, hasilMinMs: 0 });
  base = "http://127.0.0.1:" + (await app.listen()).port;
  a = await daftar("fitur_a");
  b = await daftar("fitur_b");
});
after(async () => { await app.close(); });

test("riwayat seru-seruan dicatat sesudah dua laporan skor sama", async () => {
  let r = await api("/v1/casual/queue", { method: "POST", token: a, body: { action: "join" } });
  r = await api("/v1/casual/queue", { method: "POST", token: b, body: { action: "join" } });
  const code = r.json.code;
  r = await api("/v1/matches/result", { method: "POST", token: b,
    body: { code, skorSaya: 1, skorLawan: 3 } });
  assert.equal(r.json.status, "menunggu_lawan");
  r = await api("/v1/matches/result", { method: "POST", token: a,
    body: { code, skorSaya: 3, skorLawan: 1 } });
  assert.equal(r.json.status, "dicatat");
  r = await api("/v1/history", { token: a });
  assert.equal(r.json.riwayat[0].hasil, "menang");
  assert.equal(r.json.riwayat[0].skorSaya, 3);
  r = await api("/v1/me/stats", { token: a });
  assert.equal(r.json.statistik.gol, 3);
  assert.equal(r.json.statistik.lagaOnline, 1);
  r = await api("/v1/profile/fitur_b", { token: a });
  assert.equal(r.json.username, "fitur_b");
  assert.equal(r.json.email, undefined, "email tidak tampil ke pemain lain");
});

test("misi harian dan kotak hadiah", async () => {
  let r = await api("/v1/missions", { token: a });
  const misi = r.json.misi.find((m) => m.id === "gol-3");
  assert.equal(misi.selesai, true);
  r = await api("/v1/missions/claim", { method: "POST", token: a, body: { id: "gol-3" } });
  assert.equal(r.status, 200);
  r = await api("/v1/rewards", { token: a });
  assert.equal(r.json.belumDiambil, 1);
  const id = r.json.hadiah[0].id;
  await api("/v1/save", { method: "PUT", token: a,
    body: { baseVersion: 0, save: { versi: 2, koin: 1000 } } });
  r = await api("/v1/rewards/claim", { method: "POST", token: a, body: { id } });
  assert.equal(r.json.koin, 150);
  assert.equal(r.json.saldoKoin, 1150, "koin hadiah masuk save awan oleh server");
  r = await api("/v1/gacha/spin", { method: "POST", token: a, body: {} });
  assert.equal(r.status, 200);
  assert.ok(r.json.saldoKoin <= 1050, "gacha memotong koin server");
  assert.ok(r.json.item.rating >= 40 && r.json.item.posisi && r.json.item.klub
    && r.json.item.statistik.lari >= 10, "gacha memberi card pemain fiktif");
  r = await api("/v1/rewards/claim", { method: "POST", token: a, body: { id } });
  assert.equal(r.status, 409, "hadiah tidak bisa diambil dua kali");
});

test("admin: gambaran, hadiah, misi, musim, turnamen", async () => {
  let r = await api("/v1/admin/game/overview", { token: a });
  assert.equal(r.status, 401, "token pemain bukan token admin");
  r = await api("/v1/admin/game/overview", { token: ADMIN });
  assert.equal(r.json.akunTerdaftar, 2);
  assert.ok(Array.isArray(r.json.leaderboard.mobile));
  assert.ok(r.json.riwayat.length >= 2);
  r = await api("/v1/admin/game/reward", { method: "POST", token: ADMIN,
    body: { username: "fitur_a", judul: "Hadiah uji", koin: 77 } });
  assert.equal(r.status, 200);
  r = await api("/v1/rewards", { token: a });
  assert.ok(r.json.hadiah.some((h) => h.judul === "Hadiah uji"));
  r = await api("/v1/admin/game/reward", { method: "POST", token: ADMIN,
    body: { username: "tidak_terdaftar_xyz", judul: "Salah ketik", koin: 999 } });
  assert.equal(r.status, 404, "hadiah username tidak terdaftar ditolak");
  assert.equal(r.json.error, "pemain_tidak_ditemukan");
  r = await api("/v1/admin/game/missions", { method: "POST", token: ADMIN,
    body: { misi: [{ id: "main-1", judul: "Main sekali", target: 1, jenis: "laga", koin: 10 }] } });
  assert.equal(r.status, 200);
  const kini = Date.now();
  r = await api("/v1/admin/game/season", { method: "POST", token: ADMIN,
    body: { id: "musim-uji", nama: "Musim Uji", mulai: kini - 86400e3, selesai: kini + 86400e3 } });
  assert.equal(r.json.musim.nama, "Musim Uji");
  r = await api("/v1/season", { token: a });
  assert.equal(r.json.musim.id, "musim-uji");
  r = await api("/v1/admin/game/tournament", { method: "POST", token: ADMIN,
    body: { id: "turnamen-uji", nama: "Turnamen Uji", mulai: kini + 86400e3, hadiahKoin: 500 } });
  assert.equal(r.json.turnamen.status, "daftar");
  r = await api("/v1/tournaments/join", { method: "POST", token: a, body: { id: "turnamen-uji" } });
  assert.equal(r.json.turnamen.terdaftar, true);
  assert.equal(r.json.turnamen.jumlahPeserta, 1);
  r = await api("/v1/admin/game/tournament/delete", { method: "POST", token: ADMIN,
    body: { id: "turnamen-uji" } });
  assert.equal(r.status, 200);
});

test("overview panel: daftar siapa yang online dari koneksi chat, tanpa email", async () => {
  for (const token of [a, b])
    assert.equal((await api("/v1/chat/rules/accept", { method: "POST", token, body: { version: 1 } })).status, 200);
  const wsB = await wsChat(b); await wsB.tunggu("riwayat");
  const wsA = await wsChat(a); await wsA.tunggu("riwayat");
  try {
    const r = await api("/v1/admin/game/overview", { token: ADMIN });
    assert.equal(r.json.pemainOnline, 2);
    assert.deepEqual(r.json.daftarOnline, [
      { username: "fitur_a", platform: "mobile" },
      { username: "fitur_b", platform: "mobile" },
    ], "urut nama, satu akun satu baris");
    assert.doesNotMatch(JSON.stringify(r.json.daftarOnline), /@|email/i);
    const saring = await api("/v1/admin/game/akun", { method: "POST", token: ADMIN,
      body: { aksi: "daftar", saring: "online" } });
    assert.deepEqual(saring.json.pemain.map((x) => [x.username, x.online]).sort(),
      [["fitur_a", true], ["fitur_b", true]]);
  } finally { wsA.close(); wsB.close(); }
});

test("turnamen bagan, hasil dua laporan, juara dapat hadiah sekali, snapshot musim", async () => {
  const c = await daftar("fitur_c"), d = await daftar("fitur_d");
  // Riwayat a lawan b 3-1 dari tes pertama tidak boleh ikut jadi bukti:
  // turnamennya mulai sesudah laga itu, bukan sedetik sebelumnya.
  await new Promise((r) => setTimeout(r, 20));
  const kini = Date.now();
  let r = await api("/v1/admin/game/tournament", { method: "POST", token: ADMIN,
    body: { id: "turnamen-bagan", nama: "Turnamen Bagan", mulai: kini + 86400e3, hadiahKoin: 321 } });
  for (const token of [a, b, c, d])
    assert.equal((await api("/v1/tournaments/join", { method: "POST", token,
      body: { id: "turnamen-bagan" } })).status, 200);
  r = await api("/v1/admin/game/tournament", { method: "POST", token: ADMIN,
    body: { id: "turnamen-bagan", nama: "Turnamen Bagan", mulai: kini, hadiahKoin: 321 } });
  assert.equal(r.json.turnamen.jumlahPeserta, 4, "edit jadwal tidak menghapus peserta");
  r = await api("/v1/tournaments", { token: a });
  let t = r.json.turnamen.find((x) => x.id === "turnamen-bagan");
  assert.equal(t.laga.length, 2);
  const lapor = async (token, skorSaya, skorLawan) => api("/v1/tournaments/result",
    { method: "POST", token, body: { id: "turnamen-bagan", skorSaya, skorLawan } });
  // Bukti main: laga ruang kode yang hasilnya disepakati dua pemain dan
  // tercatat di riwayat server. Tanpa itu laporan turnamen ditolak,
  // walau dua akun sepakat mengarang skor yang sama.
  const mainBukti = async (tuan, tamu, skorTuan, skorTamu) => {
    const buat = await api("/v1/rooms", { method: "POST", token: tuan, body: {} });
    assert.equal(buat.status, 201, JSON.stringify(buat.json));
    assert.equal((await api("/v1/rooms/join", { method: "POST", token: tamu,
      body: { code: buat.json.code } })).status, 200);
    await api("/v1/matches/result", { method: "POST", token: tuan,
      body: { code: buat.json.code, skorSaya: skorTuan, skorLawan: skorTamu } });
    const hasil = await api("/v1/matches/result", { method: "POST", token: tamu,
      body: { code: buat.json.code, skorSaya: skorTamu, skorLawan: skorTuan } });
    assert.equal(hasil.json.status, "dicatat", JSON.stringify(hasil.json));
  };
  let tanpaBukti = await lapor(a, 3, 1);
  assert.equal(tanpaBukti.status, 409, "sepakat skor tanpa main ditolak");
  assert.equal(tanpaBukti.json.error, "bukti_main_turnamen_tidak_ada");
  await mainBukti(a, b, 3, 1);
  assert.equal((await lapor(a, 3, 1)).json.status, "menunggu_lawan");
  assert.equal((await lapor(b, 2, 3)).status, 409, "skor beda dari bukti ditolak");
  assert.equal((await lapor(b, 1, 3)).json.status, "dicatat");
  await mainBukti(c, d, 2, 0);
  assert.equal((await lapor(c, 2, 0)).json.status, "menunggu_lawan");
  assert.equal((await lapor(d, 0, 2)).json.status, "dicatat");
  tanpaBukti = await lapor(a, 3, 1);
  assert.equal(tanpaBukti.status, 409, "bukti lawan semifinal tidak berlaku di final");
  await mainBukti(a, c, 4, 2);
  assert.equal((await lapor(a, 4, 2)).json.status, "menunggu_lawan");
  r = await lapor(c, 2, 4);
  assert.equal(r.json.turnamen.status, "selesai");
  assert.equal(r.json.turnamen.juara, "fitur_a");
  r = await api("/v1/rewards", { token: a });
  assert.equal(r.json.hadiah.filter((h) => h.judul === "Juara Turnamen Bagan").length, 1);
  assert.equal(r.json.hadiah.find((h) => h.judul === "Juara Turnamen Bagan").koin, 321);
  // Bukti main yang sama tidak bisa dipakai ulang di turnamen lain,
  // walau pasangan dan skornya sama persis.
  await api("/v1/admin/game/tournament", { method: "POST", token: ADMIN,
    body: { id: "turnamen-bagan-2", nama: "Turnamen Bagan 2",
      mulai: Date.now() + 86400e3, hadiahKoin: 10 } });
  for (const token of [a, b, c, d])
    assert.equal((await api("/v1/tournaments/join", { method: "POST", token,
      body: { id: "turnamen-bagan-2" } })).status, 200);
  await api("/v1/admin/game/tournament", { method: "POST", token: ADMIN,
    body: { id: "turnamen-bagan-2", nama: "Turnamen Bagan 2",
      mulai: Date.now() - 86400e3, hadiahKoin: 10 } });
  const pakaiUlang = await api("/v1/tournaments/result", { method: "POST", token: c,
    body: { id: "turnamen-bagan-2", skorSaya: 2, skorLawan: 0 } });
  assert.equal(pakaiUlang.status, 409, "bukti main lama tidak bisa dipakai ulang");
  assert.equal(pakaiUlang.json.error, "bukti_main_turnamen_tidak_ada");

  r = await api("/v1/admin/game/season", { method: "POST", token: ADMIN,
    body: { id: "musim-snapshot", nama: "Musim Snapshot", mulai: kini - 86400e3, selesai: kini - 1000,
      hadiah: [{ tingkat: "Gang", koin: 555 }] } });
  r = await api("/v1/season", { token: a });
  assert.equal(r.json.profil.snapshot, true, "profil musim akhir dari snapshot");
  r = await api("/v1/season/claim", { method: "POST", token: a, body: {} });
  assert.equal(r.status, 409, "belum main ranked tidak dapat hadiah musim");
  assert.equal(r.json.error, "belum_main_ranked");
});

test("unduh data ke email dan ganti username sekali per 30 hari", async () => {
  let r = await api("/v1/account/data-export", { method: "POST", token: a, body: {} });
  assert.equal(r.status, 200);
  const surat = [...mailer.sent].reverse()
    .find((m) => m.subject.includes("Salinan data"));
  assert.ok(surat && surat.text.includes("fitur_a"));
  r = await api("/v1/account/username", { method: "POST", token: a,
    body: { username: "fitur_a_baru" } });
  assert.equal(r.json.username, "fitur_a_baru");
  r = await api("/v1/account/username", { method: "POST", token: a,
    body: { username: "fitur_a_lagi" } });
  assert.equal(r.status, 409, "ganti lagi ditahan 30 hari");
  r = await api("/v1/auth/register", { method: "POST",
    body: { username: "fitur_a", email: "lain@uji.example", pin: PIN } });
  assert.equal(r.status, 409, "username lama dicadangkan");
  r = await api("/v1/account/username", { method: "POST", token: b,
    body: { username: "anjing_keren" } });
  assert.equal(r.status, 400, "saringan kata kasar berlaku");
});

test("akun lama username kini terlarang tetap bisa masuk dan profilnya dimuat", async () => {
  // Akun dibuat sebelum aturan menyamar diperketat, mis. haqstudioid.
  // Lookup akun yang sudah ada tidak boleh divalidasi ulang dengan
  // aturan pendaftaran, kalau tidak profilnya 404 pemain_tidak_ditemukan.
  const lama = app.store.data.accounts[0];
  await app.store.createAccount({ id: "akun-lama-uji", username: "haqstudioid",
    email: "lama@uji.example", emailVerified: true, pinHash: lama.pinHash,
    createdAt: Date.now() });
  const masuk = await api("/v1/auth/login", { method: "POST",
    body: { username: "haqstudioid", pin: PIN, platform: "mobile" } });
  assert.equal(masuk.status, 200);
  const profil = await api("/v1/profile/haqstudioid",
    { token: masuk.json.sessionToken });
  assert.equal(profil.status, 200);
  assert.equal(profil.json.username, "haqstudioid");
  // Pendaftaran baru dengan nama menyamar tetap ditolak.
  const daftarBaru = await api("/v1/auth/register", { method: "POST",
    body: { username: "haqstudio99", email: "baru@uji.example", pin: PIN } });
  assert.equal(daftarBaru.status, 400);
});
