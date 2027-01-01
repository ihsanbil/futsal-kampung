// Surat kabar ke pemain: siapa yang dikirimi, jatah harian, tidak pernah
// dobel, dan tautan berhenti. Semua lewat penangkap uji lokal.
// Kueri Postgresnya ikut diuji bila FUTSAL_UJI_DATABASE_URL terisi.
import { test, before, after, beforeEach } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createApp } from "../src/server.js";
import { FileStore } from "../src/store-file.js";
import { PgStore } from "../src/store-pg.js";
import { CaptureMailer, CloudMailMailer } from "../src/mailer.js";
import { bentukSurat, buatSurat, saringSurat } from "../src/surat.js";

const ADMIN = "token-admin-uji-1234567890", HARI = 86400_000;
const ISI = { aksi: "mulai", judul: "Open beta", isi: "Baris satu.\n\nBaris dua.", tombol: "Gabung", tautan: "https://haqstudio.my.id/beta/", sehari: 2 };
let app, base, store, mailer, id = 0;
const api = async (path, { method = "POST", token, body } = {}) => {
  const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: "Bearer " + token } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body) });
  return { status: res.status, json: await res.json().catch(() => null) };
};
const akun = async (st, nama, ubah = {}) => {
  const a = { id: "akun" + ++id, username: nama, email: nama + "@uji.example", emailVerified: true, pinHash: "x", verifyCodeHash: null, verifyExpiresAt: null,
    resetCodeHash: null, resetExpiresAt: null, createdAt: 1000 + id };
  await st.createAccount({ ...a });
  if (ubah.disabled || ubah.emailVerified === false) await st.updateAccount(a.id, ubah);
  return a;
};
const fileStore = async () => { const s = new FileStore(join(await mkdtemp(join(tmpdir(), "futsal27-surat-")), "db.json")); await s.init?.(); return s; };

before(async () => {
  store = await fileStore();
  mailer = new CaptureMailer();
  app = await createApp({ port: 0, host: "127.0.0.1", adminToken: ADMIN, store, mailer, suratKabarJedaMs: 0 });
  base = "http://127.0.0.1:" + (await app.listen()).port;
  for (const n of ["satu", "dua", "tiga"]) await akun(store, n);
  await akun(store, "belum", { emailVerified: false });
  await akun(store, "nonaktif", { disabled: true });
});
after(() => app.close());

test("hanya pengelola yang bisa, dan isinya disaring", async () => {
  assert.equal((await api("/v1/admin/game/surat", { body: ISI })).status, 401);
  assert.equal((await api("/v1/admin/game/surat", { method: "GET" })).status, 401);
  for (const [ubah, galat] of [[{ judul: " " }, "surat_kosong"], [{ isi: "" }, "surat_kosong"], [{ tautan: "http://haqstudio.my.id/" }, "tautan_tidak_sah"],
    [{ tautan: "https://haqstudio.my.id.jahat.uji/" }, "tautan_tidak_sah"], [{ tautan: "javascript:alert(1)" }, "tautan_tidak_sah"]]) {
    const r = await api("/v1/admin/game/surat", { token: ADMIN, body: { ...ISI, ...ubah } });
    assert.deepEqual([r.status, r.json.error], [422, galat]);
  }
  assert.equal(mailer.sent.length, 0);
  assert.equal(saringSurat({ ...ISI, sehari: "banyak" }).surat.sehari, 50);
  const b = bentukSurat(saringSurat({ ...ISI, judul: "<b>x</b>\r\nBcc: a@b" }).surat, "<i>nama</i>", "0".repeat(32));
  assert.equal(b.subject, "<b>x</b> Bcc: a@b");          // satu baris: tidak bisa menyelipkan kepala surat
  assert.doesNotMatch(b.html, /<b>|<i>/);
});

test("contoh hanya ke satu akun, lalu kiriman jalan menurut jatah harian tanpa dobel", async () => {
  assert.equal((await api("/v1/admin/game/surat", { token: ADMIN, body: { ...ISI, aksi: "contoh", username: "belum" } })).status, 404);
  assert.equal((await api("/v1/admin/game/surat", { token: ADMIN, body: { ...ISI, aksi: "contoh", username: "satu" } })).status, 200);
  assert.deepEqual(mailer.sent.splice(0).map((m) => m.to), ["satu@uji.example"]);

  let r = await api("/v1/admin/game/surat", { token: ADMIN, body: ISI });
  assert.equal(r.status, 200);
  assert.equal(r.json.penerima, 3);
  assert.ok(!JSON.stringify(r.json).includes("@"));       // email pemain tidak ikut ke panel
  assert.equal((await api("/v1/admin/game/surat", { token: ADMIN, body: ISI })).json.error, "surat_masih_jalan");
  const kini = Date.now();
  await Promise.all([app.surat.jalankan(kini), app.surat.jalankan(kini)]);      // dua pemicu bersamaan tetap satu surat
  assert.equal(mailer.sent.length, 1);
  for (let i = 0; i < 4; i++) await app.surat.jalankan(kini);
  assert.deepEqual(mailer.sent.map((m) => m.to), ["satu@uji.example", "dua@uji.example"]);

  // "tiga" menekan tautan berhenti dari surat contoh sebelum gilirannya
  await api("/v1/admin/game/surat", { token: ADMIN, body: { ...ISI, aksi: "contoh", username: "tiga" } });
  const surat = mailer.sent.pop(), kunci = /berhenti\/\?k=([0-9a-f]{32})/.exec(surat.text)[1];
  assert.ok(surat.html.includes(kunci) && surat.html.includes('href="https://haqstudio.my.id/beta/"'));
  assert.equal((await api("/v1/kabar/berhenti", { body: { kunci: "f".repeat(32) } })).status, 404);
  assert.equal((await api("/v1/kabar/berhenti", { body: { kunci: { $ne: 1 } } })).status, 404);
  assert.equal((await api("/v1/kabar/berhenti", { body: { kunci } })).status, 200);

  await akun(store, "baru", {}); store.data.accounts.at(-1).createdAt = kini + HARI;    // daftar sesudah surat dimulai
  for (let i = 0; i < 3; i++) await app.surat.jalankan(kini + HARI);
  assert.equal(mailer.sent.length, 2);
  r = await api("/v1/admin/game/surat", { method: "GET", token: ADMIN });
  assert.equal(r.json.surat.status, "selesai");
  assert.equal(r.json.surat.terkirim, 2);
  assert.equal(r.json.penerima, 2);                       // calon surat berikutnya: semua kecuali yang berhenti
});

test("hentikan dan lanjutkan", async () => {
  mailer.sent = [];
  await api("/v1/admin/game/surat", { token: ADMIN, body: { ...ISI, judul: "Kabar kedua" } });
  await api("/v1/admin/game/surat", { token: ADMIN, body: { aksi: "berhenti" } });
  assert.equal(await app.surat.jalankan(), false);
  assert.equal(mailer.sent.length, 0);
  await api("/v1/admin/game/surat", { token: ADMIN, body: { aksi: "lanjut" } });
  await app.surat.jalankan();
  assert.deepEqual(mailer.sent.map((m) => m.to), ["satu@uji.example"]);       // surat baru, jadi dikirimi lagi
});

for (const [nama, buka] of [["berkas", fileStore], ["postgres", process.env.FUTSAL_UJI_DATABASE_URL && (async () => { const s = new PgStore(process.env.FUTSAL_UJI_DATABASE_URL); await s.init(); return s; })]])
  test(`penolakan dicoba lagi sejam kemudian, batas waktu habis tidak diulang (${nama})`, { skip: !buka && "FUTSAL_UJI_DATABASE_URL belum terisi" }, async () => {
    const st = await buka(), a = await akun(st, nama + "satu"), b = await akun(st, nama + "dua"), c = await akun(st, nama + "tiga"), lewat = [];
    let galat = null;
    const s = buatSurat({ store: st, jedaMs: 0, mailer: { configured: true, async siap() { return true; }, async send({ to, diam }) { assert.equal(diam, true); lewat.push(to); if (galat) throw galat; } } });
    try {
      await s.kelola({ ...ISI, sehari: 50 });
      const t = Date.now(), jam = 3600_001;
      galat = Object.assign(new Error("jatah habis " + a.email), { ditolak: true });
      assert.equal(await s.jalankan(t), true);
      assert.equal(await s.jalankan(t + 60_000), false);              // ditahan sejam
      assert.equal((await s.keadaan()).penerima, 3);
      galat = null;
      await s.jalankan(t + jam);
      galat = new Error("batas waktu habis");
      await s.jalankan(t + jam + 1);
      galat = Object.assign(new Error("alamat rusak"), { ditolak: true });
      for (let i = 2; i < 6; i++) await s.jalankan(t + i * jam + 9);
      assert.deepEqual(lewat, [a.email, a.email, b.email, c.email, c.email, c.email]);
      const k = await s.keadaan();
      assert.deepEqual([k.surat.status, k.surat.terkirim, k.surat.gagal], ["selesai", 1, 2]);
      await st.deleteAccount(a.id);                                   // hapus akun ikut menghapus jejak suratnya
      assert.equal((await st.listFeatures("kabar_kunci", a.id)).length, 0);
    } finally { await s.tutup(); for (const x of [a, b, c]) await st.deleteAccount(x.id); await st.deleteFeature("surat", "kini"); await st.close(); }
  });

test("surat kabar yang ditolak tidak membuat lupa PIN dikira mati, isinya HTML jadi", async () => {
  const badan = [];
  const m = new CloudMailMailer({ baseUrl: "https://surat.uji", email: "a", password: "b", accountId: 1, fetchFn: async (u, o) => {
    if (u.endsWith("/send")) { badan.push(JSON.parse(o.body)); return Response.json({ code: 501, message: "ditolak" }); }
    return Response.json({ code: 200, data: { token: "t" } }); } });
  assert.equal(await m.siap(), true);
  await assert.rejects(m.send({ to: "x@uji.example", subject: "s", text: "t", html: "<p>h</p>", diam: true }));
  assert.equal(m.keadaan, "siap");
  assert.equal(badan[0].content, "<p>h</p>");
  await assert.rejects(m.send({ to: "x@uji.example", subject: "s", text: "t" }));
  assert.equal(m.keadaan, "gagal");
});
