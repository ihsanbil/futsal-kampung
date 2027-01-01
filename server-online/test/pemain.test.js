// Akun pemain di panel admin: pencarian, halaman berikutnya, kode PIN, dan pengeluaran.
// Kueri Postgresnya ikut diuji bila FUTSAL_UJI_DATABASE_URL terisi.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { PgStore } from "../src/store-pg.js";
import { CaptureMailer } from "../src/mailer.js";
import { buatPemain } from "../src/pemain.js";

const ADMIN = "token-admin-uji-1234567890";
const isiAkun = async (st, awal) => {
  const buat = async (n, ubah) => {
    const a = { id: awal + String(n).padStart(3, "0"), username: `${awal}${n}`, email: `${awal}${n}@uji.example`, emailVerified: true, pinHash: "RAHASIA-PIN",
      verifyCodeHash: null, verifyExpiresAt: null, resetCodeHash: null, resetExpiresAt: null, createdAt: 1000 + Math.floor(n / 2) };      // waktu daftar sengaja banyak yang kembar
    await st.createAccount({ ...a });
    if (ubah) await st.updateAccount(a.id, ubah);
  };
  for (let n = 0; n < 35; n++) await buat(n);
  await buat(90, { emailVerified: false });
  await buat(91, { disabled: true });
  await buat(92, { mutedUntil: Date.now() + 1e6 });
  await buat(93, { mutedUntil: 5 });
};
/** Semua halaman disusuri; tidak boleh ada yang dobel atau terlewat. */
const susuri = async (st, ubah) => {
  const semua = [];
  let sesudah = null;
  for (let i = 0; i < 9; i++) {
    const r = await st.cariAkun({ cari: "", saring: "semua", kini: Date.now(), sesudah, batas: 7, ...ubah });
    semua.push(...r);
    if (r.length < 7) break;
    sesudah = { dibuat: r.at(-1).createdAt, id: r.at(-1).id };
  }
  return semua;
};
const periksaGudang = async (st, awal) => {
  const s = await susuri(st, { cari: awal });
  assert.equal(s.length, 39);
  assert.equal(new Set(s.map((a) => a.id)).size, 39);
  for (let i = 1; i < s.length; i++) assert.ok(s[i - 1].createdAt > s[i].createdAt || (s[i - 1].createdAt === s[i].createdAt && s[i - 1].id > s[i].id));
  const nama = async (ubah) => (await susuri(st, { cari: awal, ...ubah })).map((a) => a.username);
  assert.deepEqual(await nama({ saring: "belum" }), [awal + "90"]);
  assert.deepEqual(await nama({ saring: "blokir" }), [awal + "91"]);
  assert.deepEqual(await nama({ saring: "bisu" }), [awal + "92"], "bisu yang sudah lewat tidak ikut");
  assert.deepEqual(await nama({ cari: awal + "34@uji" }), [awal + "34"], "email ikut dicari");
  for (const cari of ["%", "_", "'", "\\"]) assert.deepEqual(await nama({ cari: awal + cari }), [], "tanda khusus dicari apa adanya");
};

let app, base, store, mailer;
const api = async (path, { method = "POST", token, body } = {}) => {
  const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: "Bearer " + token } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body) });
  return { status: res.status, json: await res.json().catch(() => null) };
};
const kelola = (body) => api("/v1/admin/game/akun", { token: ADMIN, body });
before(async () => {
  store = new FileStore(join(await mkdtemp(join(tmpdir(), "futsal27-pemain-")), "db.json"));
  await store.init?.();
  await isiAkun(store, "budi");
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1", adminToken: ADMIN, store, mailer });
  base = "http://127.0.0.1:" + (await app.listen()).port;
});
after(() => app.close());

test("gudang berkas: cari, saring, dan halaman berikutnya", () => periksaGudang(store, "budi"));

test("hanya pengelola, dan rahasia akun tidak ikut terkirim", async () => {
  assert.equal((await api("/v1/admin/game/akun", { body: { aksi: "daftar" } })).status, 401);
  const a = await kelola({ aksi: "daftar" }), b = await kelola({ aksi: "daftar", sesudah: a.json.lanjut }), c = await kelola({ aksi: "lihat", username: "BUDI3" });
  assert.deepEqual([a.json.pemain.length, b.json.pemain.length, b.json.lanjut], [30, 9, null]);
  assert.deepEqual([c.json.pemain.username, c.json.pemain.level, c.json.pemain.laga, c.json.pemain.online], ["budi3", null, 0, false]);
  assert.doesNotMatch(JSON.stringify([a.json, b.json, c.json]), /RAHASIA|hash|token/i);
  assert.equal((await kelola({ aksi: "lihat", username: "tidakada" })).json.error, "akun_tidak_ditemukan");
  assert.equal((await kelola({ aksi: "hapus", username: "budi3" })).status, 422);
  assert.equal((await kelola({ aksi: "daftar", sesudah: "ngawur", saring: "ngawur", cari: 5 })).json.pemain.length, 30);
});

test("data main terbaca dari simpanannya", async () => {
  await store.putSave("budi004", 0, { versi: 2, level: 7, koin: 1234, tim: { nama: "Gang FC" } }, 5000);
  const { pemain } = (await kelola({ aksi: "lihat", username: "budi4" })).json;
  assert.deepEqual([pemain.level, pemain.koin, pemain.tim, pemain.disimpan], [7, 1234, "Gang FC", 5000]);
});

test("kode PIN dikirim ke email pemiliknya, kode verifikasi untuk yang belum sah", async () => {
  assert.equal((await kelola({ aksi: "kode", username: "budi5" })).status, 200);
  const s = mailer.sent.at(-1);
  assert.equal(s.to, "budi5@uji.example");
  assert.ok((await store.getAccountByUsername("budi5")).resetCodeHash);
  assert.equal((await kelola({ aksi: "kode", username: "budi90" })).status, 200);
  const belum = await store.getAccountByUsername("budi90");
  assert.ok(belum.verifyCodeHash && !belum.resetCodeHash);
  const lagi = await kelola({ aksi: "kode", username: "budi5" });
  assert.deepEqual([lagi.status, lagi.json.error], [429, "kode_tunggu"], "tidak bisa membanjiri satu orang");
});

test("dikeluarkan: semua sesinya putus, akunnya tetap ada", async () => {
  for (const t of ["a", "b"]) await store.createSession({ tokenHash: t, accountId: "budi006", platform: "mobile", expiresAt: Date.now() + 1e6, createdAt: Date.now() });
  assert.equal((await kelola({ aksi: "keluarkan", username: "budi6" })).status, 200);
  assert.ok(!(await store.getSession("a")) && !(await store.getSession("b")));
  assert.ok(await store.getAccountByUsername("budi6"));
});

test("saring Sedang online hanya akun terhubung, tetap bisa dicari dan dihalaman", async () => {
  const akun = Array.from({ length: 35 }, (_, i) => ({ id: "on" + i, username: "daring" + i,
    email: "daring" + i + "@uji.example", emailVerified: true, createdAt: 2000 + i }));
  akun.push({ id: "off", username: "daring_off", email: "off@uji.example", emailVerified: true, createdAt: 9999 });
  const pemain = buatPemain({
    store: { getAccountsByIds: async (ids) => akun.filter((a) => ids.includes(a.id)) },
    online: () => new Set(akun.slice(0, 35).map((a) => a.id)),
    kirimKode: async () => ({}), keluarkan: async () => {},
  });
  const pertama = await pemain.kelola({ aksi: "daftar", saring: "online" });
  assert.equal(pertama[1].pemain.length, 30);
  assert.ok(pertama[1].pemain.every((x) => x.online));
  const kedua = await pemain.kelola({ aksi: "daftar", saring: "online", sesudah: pertama[1].lanjut });
  assert.deepEqual(kedua[1].pemain.map((x) => x.username),
    ["daring4", "daring3", "daring2", "daring1", "daring0"]);
  const cari = await pemain.kelola({ aksi: "daftar", saring: "online", cari: "daring_off" });
  assert.deepEqual(cari[1].pemain, [], "akun tidak terhubung tidak ikut walau namanya cocok");
});

test("gudang Postgres: cari, saring, dan halaman berikutnya", { skip: !process.env.FUTSAL_UJI_DATABASE_URL }, async () => {
  assert.match(new URL(process.env.FUTSAL_UJI_DATABASE_URL).pathname, /^\/futsal_uji/);
  const pg = new PgStore(process.env.FUTSAL_UJI_DATABASE_URL);
  await pg.init();
  try { await pg.pool.query("DELETE FROM accounts WHERE id LIKE 'pgcari%'"); await isiAkun(pg, "pgcari"); await periksaGudang(pg, "pgcari"); }
  finally { await pg.pool.query("DELETE FROM accounts WHERE id LIKE 'pgcari%'"); await pg.close(); }
});
