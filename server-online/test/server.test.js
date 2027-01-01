import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { CaptureMailer } from "../src/mailer.js";

let app, base, dataFile, mailer;
const PIN = "84729163";
const emailOf = (u) => `${u}@uji.example`;

async function api(path, { method = "GET", token, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: {
      "content-type": "application/json",
      ...(token ? { authorization: "Bearer " + token } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => null) };
}
function lastCode(to) {
  const mail = [...mailer.sent].reverse().find((m) => m.to === to);
  assert.ok(mail, "surat uji tidak tertangkap untuk " + to);
  assert.match(mail.subject, /^\[UJI LOKAL\]/);
  return mail.text.match(/\b([0-9]{6})\b/)[1];
}
// Daftar lalu verifikasi lewat kode dari penangkap surat uji lokal.
async function registerVerified(username, pin = PIN) {
  const reg = await api("/v1/auth/register", {
    method: "POST", body: { username, email: emailOf(username), pin },
  });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  assert.equal(reg.json.emailVerified, false);
  assert.equal(reg.json.sessionToken, undefined);
  const ver = await api("/v1/auth/verify", {
    method: "POST", body: { username, code: lastCode(emailOf(username)) },
  });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  return ver.json.sessionToken;
}

function wsConnect() {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(base.replace("http", "ws") + "/v1/ws");
    ws.binaryType = "arraybuffer";
    const queue = [];
    const waiters = [];
    ws.onmessage = (ev) => {
      const item = typeof ev.data === "string"
        ? { text: JSON.parse(ev.data) }
        : { binary: Buffer.from(ev.data) };
      if (waiters.length) waiters.shift()(item);
      else queue.push(item);
    };
    ws.next = (timeoutMs = 3000) => new Promise((res, rej) => {
      if (queue.length) return res(queue.shift());
      const t = setTimeout(() => rej(new Error("timeout menunggu pesan ws")), timeoutMs);
      waiters.push((v) => { clearTimeout(t); res(v); });
    });
    ws.closed = new Promise((res) => { ws.onclose = (ev) => res(ev.code); });
    ws.onopen = () => resolve(ws);
    ws.onerror = reject;
  });
}
async function wsAuth(sessionToken, roomToken) {
  const ws = await wsConnect();
  ws.send(JSON.stringify({ type: "auth", sessionToken, roomToken }));
  return ws;
}

before(async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-"));
  dataFile = join(dir, "db.json");
  mailer = new CaptureMailer();
  app = await createApp({
    port: 0, host: "127.0.0.1", store: new FileStore(dataFile), mailer,
    resendCooldownMs: 0, hasilMinMs: 0,
  });
  const addr = await app.listen();
  base = `http://127.0.0.1:${addr.port}`;
});
after(async () => { await app.close(); });

let tokenA, tokenB, tokenC;

test("daftar belum aktif tidak bisa masuk, kode verifikasi uji mengaktifkan", async () => {
  const reg = await api("/v1/auth/register", {
    method: "POST", body: { username: "pemain_a", email: emailOf("pemain_a"), pin: PIN },
  });
  assert.equal(reg.status, 201);
  assert.equal(reg.json.mailSent, true);
  assert.equal(reg.json.sessionToken, undefined);
  const early = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_a", pin: PIN } });
  assert.equal(early.status, 403);
  assert.equal(early.json.error, "email_belum_terverifikasi");
  const code = lastCode(emailOf("pemain_a"));
  const wrong = await api("/v1/auth/verify", {
    method: "POST", body: { username: "pemain_a", code: code === "000000" ? "000001" : "000000" },
  });
  assert.equal(wrong.status, 401);
  const ver = await api("/v1/auth/verify", { method: "POST", body: { username: "pemain_a", code } });
  assert.equal(ver.status, 200);
  tokenA = ver.json.sessionToken;
  // Kode yang sama tidak bisa dipakai ulang.
  const reuse = await api("/v1/auth/verify", { method: "POST", body: { username: "pemain_a", code } });
  assert.equal(reuse.status, 401);
  const login = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_a", pin: PIN } });
  assert.equal(login.status, 200);
  const me = await api("/v1/me", { token: tokenA });
  assert.equal(me.json.username, "pemain_a");
  assert.equal(me.json.email, undefined); // email tidak ditampilkan
  // Bentrok username atau email dijawab generik, tidak menyebut yang mana.
  const dupUser = await api("/v1/auth/register", {
    method: "POST", body: { username: "pemain_a", email: "lain@uji.example", pin: PIN },
  });
  const dupEmail = await api("/v1/auth/register", {
    method: "POST", body: { username: "pemain_z", email: emailOf("pemain_a"), pin: PIN },
  });
  assert.equal(dupUser.status, 409);
  assert.equal(dupEmail.status, 409);
  assert.equal(dupUser.json.error, dupEmail.json.error);
  const badEmail = await api("/v1/auth/register", {
    method: "POST", body: { username: "pemain_y", email: "bukan-email", pin: PIN },
  });
  assert.equal(badEmail.status, 400);
  const badPin = await api("/v1/auth/register", {
    method: "POST", body: { username: "pemain_y", email: emailOf("pemain_y"), pin: "123456" },
  });
  assert.equal(badPin.status, 400);
});

test("kode verifikasi kedaluwarsa ditolak dan batas kirim ulang bekerja", async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-code-"));
  const mailer2 = new CaptureMailer();
  const app2 = await createApp({
    port: 0, host: "127.0.0.1", codeTtlMs: 300, resendCooldownMs: 0, hasilMinMs: 0, resendMax: 2,
    store: new FileStore(join(dir, "db.json")), mailer: mailer2,
  });
  const addr = await app2.listen();
  const b2 = `http://127.0.0.1:${addr.port}`;
  const post = async (path, body) => {
    const r = await fetch(b2 + path, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify(body),
    });
    return { status: r.status, json: await r.json() };
  };
  await post("/v1/auth/register", { username: "kode_a", email: "kode_a@uji.example", pin: PIN });
  const code1 = mailer2.sent.at(-1).text.match(/\b([0-9]{6})\b/)[1];
  await new Promise((r) => setTimeout(r, 450));
  assert.equal((await post("/v1/auth/verify", { username: "kode_a", code: code1 })).status, 401);
  // Kirim ulang maksimal 2 kali; yang ketiga tidak mengirim surat dan
  // menyebut sisa tunggunya.
  const minta = async (username) => {
    const semua = [];
    for (let i = 0; i < 3; i++) semua.push(await post("/v1/auth/resend-verification", { username }));
    return semua;
  };
  const count = mailer2.sent.length;
  const generic = await minta("kode_a");
  assert.equal(mailer2.sent.length, count + 2);
  assert.ok(generic[2].json.tunggu > 3500 && generic[2].json.tunggu <= 3600);
  // Username tidak ada dijawab sama persis di ketiga permintaan itu.
  const ghost = await minta("tidak_ada");
  assert.equal(mailer2.sent.length, count + 2);
  for (let i = 0; i < 3; i++) {
    assert.equal(ghost[i].status, 200);
    assert.ok(Math.abs((ghost[i].json.tunggu || 0) - (generic[i].json.tunggu || 0)) <= 2);
    delete ghost[i].json.tunggu; delete generic[i].json.tunggu;
    assert.deepEqual(ghost[i], generic[i]);
  }
  await app2.close();
});

test("PIN salah ditolak, pesan tidak membocorkan akun, jeda dan batas percobaan bekerja", async () => {
  await registerVerified("pemain_b");
  const noAccount = await api("/v1/auth/login", { method: "POST", body: { username: "tidak_ada", pin: "999999" } });
  assert.equal(noAccount.status, 401);
  const durations = [];
  for (let i = 0; i < 5; i++) {
    const t0 = Date.now();
    const r = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_b", pin: "999999" } });
    durations.push(Date.now() - t0);
    assert.equal(r.status, 401);
    assert.equal(r.json.error, noAccount.json.error);
  }
  assert.ok(durations[2] > durations[0] + 400, `jeda tidak bertambah: ${durations}`);
  const blocked = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_b", pin: PIN } });
  assert.equal(blocked.status, 429);
});

test("token sesi bekerja dan keluar membatalkannya, keluar semua perangkat", async () => {
  tokenC = await registerVerified("pemain_c");
  const login2 = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_c", pin: PIN } });
  assert.equal((await api("/v1/me", { token: tokenC })).status, 200);
  assert.equal((await api("/v1/auth/logout", { method: "POST", token: tokenC })).status, 200);
  assert.equal((await api("/v1/me", { token: tokenC })).status, 401);
  assert.equal((await api("/v1/me", { token: login2.json.sessionToken })).status, 200);
  await api("/v1/auth/logout-all", { method: "POST", token: login2.json.sessionToken });
  assert.equal((await api("/v1/me", { token: login2.json.sessionToken })).status, 401);
  const again = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_c", pin: PIN } });
  tokenC = again.json.sessionToken;
});

test("simpan dan muat save, bentrok versi ditolak, klien kedua membaca save sama", async () => {
  const empty = await api("/v1/save", { token: tokenA });
  assert.deepEqual([empty.json.version, empty.json.save], [0, null]);
  const save = { versi: 2, koin: 1200, level: 7, xp: 300, karier: { musim: 2 }, pengaturan: { musik: 0.5 } };
  const put = await api("/v1/save", { method: "PUT", token: tokenA, body: { baseVersion: 0, save } });
  assert.equal(put.status, 200);
  assert.equal(put.json.version, 1);
  const second = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_a", pin: PIN } });
  const got = await api("/v1/save", { token: second.json.sessionToken });
  assert.equal(got.json.version, 1);
  assert.equal(got.json.save.koin, 1200);
  const stale = await api("/v1/save", { method: "PUT", token: tokenA, body: { baseVersion: 0, save } });
  assert.equal(stale.status, 409);
  assert.equal(stale.json.error, "save_bentrok");
  assert.equal(stale.json.serverVersion, 1);
});

test("save terlalu besar atau nilai tidak masuk akal ditolak", async () => {
  const big = { koin: 10, karier: { catatan: "x".repeat(70000) } };
  assert.equal((await api("/v1/save", { method: "PUT", token: tokenA, body: { baseVersion: 1, save: big } })).status, 413);
  assert.equal((await api("/v1/save", { method: "PUT", token: tokenA, body: { baseVersion: 1, save: { koin: 999999 } } })).status, 422);
  assert.equal((await api("/v1/save", { method: "PUT", token: tokenA, body: { baseVersion: 1, save: { koin: -5 } } })).status, 422);
  assert.equal((await api("/v1/save", { method: "PUT", token: tokenA, body: { baseVersion: 1, save: { koin: 10, chat: "halo" } } })).status, 422);
  const okGain = await api("/v1/save", { method: "PUT", token: tokenA, body: { baseVersion: 1, save: { koin: 1700, level: 7 } } });
  assert.equal(okGain.status, 200);
  assert.equal(okGain.json.version, 2);
});

test("buat ruang hanya sesudah masuk, gabung kode benar berpasangan, kode salah dan orang ketiga ditolak", async () => {
  assert.equal((await api("/v1/rooms", { method: "POST" })).status, 401);
  tokenB = await registerVerified("pemain_d");
  const room = await api("/v1/rooms", { method: "POST", token: tokenA });
  assert.equal(room.status, 201);
  assert.match(room.json.code, /^[0-9]{6}$/);
  const wrong = await api("/v1/rooms/join", { method: "POST", token: tokenB, body: { code: room.json.code === "000000" ? "000001" : "000000" } });
  assert.equal(wrong.status, 404);
  const join = await api("/v1/rooms/join", { method: "POST", token: tokenB, body: { code: room.json.code } });
  assert.equal(join.status, 200);
  assert.equal(join.json.role, "guest");
  const third = await api("/v1/rooms/join", { method: "POST", token: tokenC, body: { code: room.json.code } });
  assert.equal(third.status, 404);

  const host = await wsAuth(tokenA, room.json.roomToken);
  assert.equal((await host.next()).text.type, "hello");
  assert.equal((await host.next()).text.type, "paired");
  const guest = await wsAuth(tokenB, join.json.roomToken);
  assert.equal((await guest.next()).text.type, "hello");
  assert.equal((await guest.next()).text.type, "paired");
  const hostPaired = await host.next();
  assert.equal(hostPaired.text.type, "paired");
  assert.equal(hostPaired.text.lawan.username, "pemain_d");
  const potret = Buffer.alloc(201, 7);
  host.send(potret);
  assert.deepEqual((await guest.next()).binary, potret);
  guest.send(Buffer.from([1, 2, 3]));
  assert.deepEqual((await host.next()).binary, Buffer.from([1, 2, 3]));
  guest.send(JSON.stringify({ type: "ready" }));
  assert.equal((await host.next()).text.type, "ready");
  host.send(JSON.stringify({ type: "ping" }));
  assert.equal((await host.next()).text.type, "pong");
  guest.send(Buffer.alloc(2048, 1));
  assert.equal(await guest.closed, 1009);
  host.close();
  await host.closed;
});

test("ranked: tamu yang masuk ruang duluan menunggu tuan rumah, lalu dikabari berpasangan", async () => {
  const antre = (token) => api("/v1/ranked/queue", { method: "POST", token, body: {} });
  assert.equal((await antre(tokenA)).json.status, "menunggu");
  const tamu = await antre(tokenB);
  assert.equal(tamu.json.status, "berpasangan");
  assert.equal(tamu.json.role, "guest");
  const guest = await wsAuth(tokenB, tamu.json.roomToken);
  const halo = (await guest.next()).text;
  assert.equal(halo.type, "hello");
  assert.equal(halo.paired, false, "tuan rumah belum tersambung, kiriman tim tamu akan hilang");
  const tuan = await api("/v1/ranked/queue", { token: tokenA });
  assert.equal(tuan.json.role, "host");
  const host = await wsAuth(tokenA, tuan.json.roomToken);
  assert.equal((await host.next()).text.paired, true);
  assert.equal((await host.next()).text.type, "paired");
  assert.equal((await guest.next()).text.type, "paired");
  guest.send(Buffer.from([1, 11]));
  assert.deepEqual((await host.next()).binary, Buffer.from([1, 11]));
  // Dua pemain menekan SIAP: kabarnya sampai ke lawan masing masing.
  host.send(JSON.stringify({ type: "ready" }));
  assert.equal((await guest.next()).text.type, "ready");
  guest.send(JSON.stringify({ type: "ready" }));
  assert.equal((await host.next()).text.type, "ready");
  host.close();
  await host.closed;
  assert.equal((await guest.next()).text.type, "peer_left");
  await guest.closed;
});

test("batas laju pesan WebSocket", async () => {
  const room = await api("/v1/rooms", { method: "POST", token: tokenA });
  const join = await api("/v1/rooms/join", { method: "POST", token: tokenB, body: { code: room.json.code } });
  const host = await wsAuth(tokenA, room.json.roomToken);
  await host.next(); await host.next();
  const guest = await wsAuth(tokenB, join.json.roomToken);
  await guest.next(); await guest.next();
  for (let i = 0; i < 300; i++) host.send(Buffer.from([9]));
  assert.equal(await host.closed, 1008);
  guest.close();
});

test("format WebSocket tak dikenal ditolak", async () => {
  const room = await api("/v1/rooms", { method: "POST", token: tokenA });
  const host = await wsAuth(tokenA, room.json.roomToken);
  await host.next();
  host.send(JSON.stringify({ type: "proxy", url: "https://example.com" }));
  assert.equal(await host.closed, 1003);
});

test("ruang kedaluwarsa", async () => {
  const dir = await mkdtemp(join(tmpdir(), "futsal27-exp-"));
  const mailer2 = new CaptureMailer();
  const app2 = await createApp({
    port: 0, host: "127.0.0.1", roomTtlMs: 300,
    store: new FileStore(join(dir, "db.json")), mailer: mailer2,
  });
  const addr = await app2.listen();
  const b2 = `http://127.0.0.1:${addr.port}`;
  const post = async (path, body, token) => {
    const r = await fetch(b2 + path, {
      method: "POST",
      headers: { "content-type": "application/json", ...(token ? { authorization: "Bearer " + token } : {}) },
      body: body ? JSON.stringify(body) : undefined,
    });
    return { status: r.status, json: await r.json() };
  };
  const regVerify = async (u) => {
    await post("/v1/auth/register", { username: u, email: `${u}@uji.example`, pin: PIN });
    const code = mailer2.sent.at(-1).text.match(/\b([0-9]{6})\b/)[1];
    return (await post("/v1/auth/verify", { username: u, code })).json.sessionToken;
  };
  const t1 = await regVerify("kedaluwarsa_a");
  const t2 = await regVerify("kedaluwarsa_b");
  const room = (await post("/v1/rooms", null, t1)).json;
  await new Promise((r) => setTimeout(r, 450));
  const joinRes = await post("/v1/rooms/join", { code: room.code }, t2);
  assert.equal(joinRes.status, 404);
  await app2.close();
});

test("lupa PIN lewat kode email uji, PIN lama mati, sesi lama dicabut, ganti PIN, akun uji dihapus", async () => {
  const t1 = await registerVerified("pemain_e");
  await api("/v1/save", { method: "PUT", token: t1, body: { baseVersion: 0, save: { koin: 777, level: 4 } } });
  // Email tidak terdaftar dijawab sama, tanpa surat baru.
  const before = mailer.sent.length;
  const ghost = await api("/v1/auth/forgot", { method: "POST", body: { email: "hantu@uji.example" } });
  assert.equal(ghost.status, 200);
  assert.equal(mailer.sent.length, before);
  const forgot = await api("/v1/auth/forgot", { method: "POST", body: { email: emailOf("pemain_e") } });
  assert.deepEqual(forgot.json, ghost.json);
  const code = lastCode(emailOf("pemain_e"));
  const wrong = await api("/v1/auth/reset", {
    method: "POST", body: { email: emailOf("pemain_e"), code: code === "000000" ? "000001" : "000000", newPin: "kataSandi9" },
  });
  assert.equal(wrong.status, 401);
  const reset = await api("/v1/auth/reset", {
    method: "POST", body: { email: emailOf("pemain_e"), code, newPin: "kataSandi9" },
  });
  assert.equal(reset.status, 200);
  const reuse = await api("/v1/auth/reset", {
    method: "POST", body: { email: emailOf("pemain_e"), code, newPin: PIN },
  });
  assert.equal(reuse.status, 401);
  assert.equal((await api("/v1/me", { token: t1 })).status, 401); // sesi lama dicabut
  assert.equal((await api("/v1/auth/login", { method: "POST", body: { username: "pemain_e", pin: PIN } })).status, 401);
  const relogin = await api("/v1/auth/login", { method: "POST", body: { username: "pemain_e", pin: "kataSandi9" } });
  assert.equal(relogin.status, 200);
  const seen = await api("/v1/save", { token: relogin.json.sessionToken });
  assert.equal(seen.json.save.koin, 777); // save tetap ada sesudah reset
  // Ganti PIN sesudah masuk dengan PIN lama, sesi lain dicabut.
  const tNow = reset.json.sessionToken;
  assert.equal((await api("/v1/auth/change-pin", {
    method: "POST", token: tNow, body: { oldPin: "999999", newPin: PIN },
  })).status, 401);
  assert.equal((await api("/v1/auth/change-pin", {
    method: "POST", token: tNow, body: { oldPin: "kataSandi9", newPin: PIN },
  })).status, 200);
  assert.equal((await api("/v1/me", { token: relogin.json.sessionToken })).status, 401);
  assert.equal((await api("/v1/me", { token: tNow })).status, 200);
  // Akun uji dihapus sesudahnya, tidak ada data tertinggal.
  assert.equal((await api("/v1/account/delete", { method: "POST", token: tNow, body: { pin: PIN } })).status, 200);
  assert.equal((await api("/v1/auth/login", { method: "POST", body: { username: "pemain_e", pin: PIN } })).status, 401);
});

test("hapus akun dengan konfirmasi PIN menghapus save dan sesi", async () => {
  assert.equal((await api("/v1/account/delete", { method: "POST", token: tokenA, body: { pin: "999999" } })).status, 401);
  assert.equal((await api("/v1/account/delete", { method: "POST", token: tokenA, body: { pin: PIN } })).status, 200);
  assert.equal((await api("/v1/me", { token: tokenA })).status, 401);
  assert.equal((await api("/v1/auth/login", { method: "POST", body: { username: "pemain_a", pin: PIN } })).status, 401);
});

test("PIN, kode surat, dan token mentah tidak ada di berkas simpanan", async () => {
  const raw = await readFile(dataFile, "utf8");
  assert.ok(!raw.includes(PIN), "PIN mentah bocor ke berkas");
  assert.ok(!raw.includes(tokenB), "token sesi mentah bocor ke berkas");
  assert.ok(raw.includes("scrypt$32768$8$1$"), "hash scrypt tidak ditemukan");
  assert.ok(!raw.includes("pemain_e@uji.example"), "email akun terhapus masih tertinggal");
});

test("health minimal", async () => {
  const h = await api("/healthz");
  const { mulai, ...sisa } = h.json;
  assert.deepEqual(sisa, { ok: true, gmTerkonfigurasi: 0, surat: "siap", kampung: 0 });
  assert.ok(mulai <= Date.now() && mulai > Date.now() - 600_000, "waktu menyala dipakai panel untuk tahu Redeploy sudah selesai");
});

test("username bebas nama sendiri, kata kasar dan kembar ditolak", async () => {
  const reg = await api("/v1/auth/register", { method: "POST",
    body: { username: "Ihsan Bilhaq", email: "ihsan@uji.example", pin: PIN } });
  assert.equal(reg.status, 201, JSON.stringify(reg.json));
  assert.equal(reg.json.username, "Ihsan Bilhaq");
  const ver = await api("/v1/auth/verify", { method: "POST",
    body: { username: "ihsan bilhaq", code: lastCode("ihsan@uji.example") } });
  assert.equal(ver.status, 200, JSON.stringify(ver.json));
  assert.equal(ver.json.username, "Ihsan Bilhaq");
  // Login tidak peka huruf besar kecil, tampilan tetap apa adanya.
  const login = await api("/v1/auth/login", { method: "POST",
    body: { username: "IHSAN BILHAQ", pin: PIN } });
  assert.equal(login.status, 200);
  // Kembar beda huruf besar tetap ditolak.
  const kembar = await api("/v1/auth/register", { method: "POST",
    body: { username: "ihsan bilhaq", email: "lain2@uji.example", pin: PIN } });
  assert.equal(kembar.status, 409);
  // Kata kasar dan menyamar admin ditolak, simbol wajar diterima.
  for (const nama of ["anjing", "Admin", "HAQ Studio", "a", "x".repeat(25)]) {
    const r = await api("/v1/auth/register", { method: "POST",
      body: { username: nama, email: "x@uji.example", pin: PIN } });
    assert.equal(r.status, 400, nama);
    assert.equal(r.json.error, "username_tidak_sah");
  }
  const simbol = await api("/v1/auth/register", { method: "POST",
    body: { username: "Budi.27!", email: "budi@uji.example", pin: PIN } });
  assert.equal(simbol.status, 201, JSON.stringify(simbol.json));
});
