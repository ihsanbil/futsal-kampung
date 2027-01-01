// Kotak surat pengelola di panel, terhadap Cloud Mail tiruan.
import test from "node:test";
import assert from "node:assert/strict";
import { CaptureMailer, CloudMailMailer } from "../src/mailer.js";
import { buatKotak } from "../src/kotak.js";
import { createApp } from "../src/server.js";
import { cloudMailTiruan } from "./cloudmail-tiruan.js";

const siapkan = (opsi) => {
  const cm = cloudMailTiruan(opsi);
  const mailer = new CloudMailMailer({ baseUrl: "https://surat.uji", email: "admin@haqstudio.my.id", password: "x", fetchFn: cm.fetch });
  return { cm, mailer, kotak: buatKotak({ mailer }) };
};
const diam = async (kerja) => { const asli = console.error; console.error = () => {}; try { return await kerja(); } finally { console.error = asli; } };

test("daftar masuk: semua alamat, terbaru di atas, per halaman, tanpa alamat pengirim otomatis", async () => {
  const { cm, kotak } = siapkan();
  for (let i = 0; i < 35; i++) cm.tambah({ name: "Budi", sendEmail: "budi@uji.example", subject: "Surat " + i, text: "halo  \n dunia", accountId: 1 + (i % 2), unread: i % 2 });
  const [status, a] = await kotak.kelola({ aksi: "daftar", kotak: "masuk" });
  assert.equal(status, 200);
  assert.equal(a.surat.length, 30);
  assert.deepEqual(a.alamat.map((x) => x.email), ["admin@haqstudio.my.id", "halo@haqstudio.my.id"]);
  assert.deepEqual([a.surat[0].judul, a.surat[0].belum, a.surat[1].belum, a.surat[0].cuplik], ["Surat 34", true, false, "halo dunia"]);
  assert.equal(a.surat[0].waktu, Date.UTC(2027, 0, 1, 3, 4, 5));
  const [, b] = await kotak.kelola({ aksi: "daftar", kotak: "masuk", sesudah: a.lanjut });
  assert.deepEqual([b.surat.length, b.surat.at(-1).judul, b.lanjut], [5, "Surat 0", null]);
  const [, c] = await kotak.kelola({ aksi: "daftar", kotak: "masuk", alamat: 2 });
  assert.equal(c.surat.length, 17);
});

test("surat sistem berisi kode pemain tidak tampil dan tidak bisa dibuka", async () => {
  const { cm, kotak } = siapkan();
  const kode = cm.tambah({ type: 1, accountId: 5, sendEmail: "noreply@haqstudio.my.id", toEmail: "budi@uji.example", subject: "Kode", text: "482913", isDel: 2 });
  cm.tambah({ type: 1, accountId: 1, sendEmail: "admin@haqstudio.my.id", toEmail: "sari@uji.example", subject: "Balasan" });
  assert.deepEqual((await kotak.kelola({ aksi: "daftar", kotak: "terkirim" }))[1].surat.map((s) => s.judul), ["Balasan"]);
  assert.deepEqual((await kotak.kelola({ aksi: "daftar", kotak: "terkirim", alamat: 5 }))[1].surat.map((s) => s.judul), ["Balasan"]);
  assert.deepEqual((await kotak.kelola({ aksi: "daftar", kotak: "sampah" }))[1].surat, []);
  const [status, isi] = await kotak.kelola({ aksi: "baca", id: kode.emailId });
  assert.equal(status, 404);
  assert.ok(!JSON.stringify(isi).includes("482913"));
});

test("membuka surat: isi, lampiran, gambar sisipan, lalu tertandai sudah dibaca", async () => {
  const { cm, kotak } = siapkan();
  cm.r2Domain = "berkas.uji.example";
  const s = cm.tambah({ name: "Sari", sendEmail: "sari@uji.example", subject: "Bug", text: "ada bug", content: '<p>ada bug</p><img src="{{domain}}attachments/a.png">', cc: '[{"address":"tono@uji.example"}]',
    attList: [{ key: "attachments/foto layar.png", filename: "foto layar.png", size: 2048 }] });
  const [status, { surat }] = await kotak.kelola({ aksi: "baca", id: s.emailId });
  assert.equal(status, 200);
  assert.match(surat.html, /https:\/\/berkas\.uji\.example\/attachments\/a\.png/);
  assert.deepEqual(surat.lampiran, [{ nama: "foto layar.png", ukuran: 2048, tautan: "https://berkas.uji.example/attachments/foto%20layar.png" }]);
  assert.deepEqual([surat.tembusan, surat.belum, s.unread], ["tono@uji.example", false, 1]);
  await kotak.kelola({ aksi: "belum", id: s.emailId });
  assert.equal(s.unread, 0);
});

test("terkirim: gabungan semua alamat pengelola, per halaman tanpa ada yang terlewat", async () => {
  const { cm, kotak } = siapkan();
  for (let i = 0; i < 90; i++) cm.tambah({ type: 1, accountId: [1, 2, 5][i % 3], sendEmail: cm.akun.find((a) => a.accountId === [1, 2, 5][i % 3]).email, subject: "K" + i });
  const id = [];
  for (let sesudah = null, n = 0; n < 5; n++) {
    const [, j] = await kotak.kelola({ aksi: "daftar", kotak: "terkirim", ...(sesudah ? { sesudah } : {}) });
    id.push(...j.surat.map((s) => s.id));
    if (!(sesudah = j.lanjut)) break;
  }
  assert.equal(id.length, 60);
  assert.deepEqual(id, [...new Set(id)].sort((a, b) => b - a));
});

test("hapus, pulihkan, dan hapus selamanya", async () => {
  const { cm, kotak } = siapkan(), s = cm.tambah({ subject: "Iklan" });
  const isi = async (k) => (await kotak.kelola({ aksi: "daftar", kotak: k }))[1].surat.length;
  await kotak.kelola({ aksi: "hapus", id: s.emailId });
  assert.deepEqual([await isi("masuk"), await isi("sampah")], [0, 1]);
  await kotak.kelola({ aksi: "pulih", id: s.emailId });
  assert.deepEqual([await isi("masuk"), await isi("sampah")], [1, 0]);
  await kotak.kelola({ aksi: "hapus", id: s.emailId });
  await kotak.kelola({ aksi: "musnah", id: s.emailId });
  assert.deepEqual([await isi("masuk"), await isi("sampah")], [0, 0]);
});

test("menulis dan membalas: alamat diperiksa, isi aman, nama studio yang tampil", async () => {
  const { cm, kotak } = siapkan();
  const tulis = (x) => kotak.kelola({ aksi: "kirim", kepada: "budi@uji.example", judul: "Re: Bug", isi: "Halo <b>Budi</b>\nmakasih\n\nsalam", ...x });
  for (const kepada of ["", "budi", "a@b", "a@b.id,rusak", Array.from({ length: 11 }, (_, i) => `a${i}@uji.example`).join(",")])
    assert.deepEqual(await tulis({ kepada }), [400, { error: "alamat_tujuan_salah" }], kepada);
  assert.deepEqual(await tulis({ isi: " " }), [400, { error: "surat_kosong" }]);
  assert.equal(cm.surat.length, 0);
  assert.deepEqual(await tulis({ balas: 7 }), [200, { ok: true }]);
  const b = cm.catat.at(-1).badan;
  assert.deepEqual([b.accountId, b.name, b.sendType, b.emailId, b.receiveEmail], [1, "Haq Studio", "reply", 7, ["budi@uji.example"]]);
  assert.match(b.content, /Halo &lt;b&gt;Budi&lt;\/b&gt;<br>makasih<\/p><p/);
  await tulis({ alamat: 5 });      // alamat pengirim otomatis tidak bisa dipilih
  assert.equal(cm.catat.at(-1).badan.accountId, 1);
  await diam(async () => {
    cm.tolakKirim = "limit";
    assert.deepEqual(await tulis(), [502, { error: "email_ditolak" }]);
    cm.putus = true;      // batas waktu habis: mungkin sudah terkirim, jadi tidak diulang sendiri
    assert.deepEqual(await tulis(), [502, { error: "email_ragu" }]);
  });
});

test("pencarian satu kotak: judul, isi, nama, dan alamat, tanpa kembar", async () => {
  const { cm, kotak } = siapkan();
  cm.tambah({ subject: "bola hilang", text: "bola" });
  cm.tambah({ name: "Bola Mania", sendEmail: "x@uji.example" });
  cm.tambah({ sendEmail: "bola@uji.example" });
  cm.tambah({ subject: "lain" });
  assert.deepEqual((await kotak.kelola({ aksi: "daftar", kotak: "masuk", cari: "bola" }))[1].surat.map((s) => s.id), [3, 2, 1]);
});

test("token mati: masuk ulang sekali; penolakan lain tidak membuat masuk ulang", async () => {
  const { cm, kotak } = siapkan();
  await kotak.kelola({ aksi: "daftar", kotak: "masuk" });
  cm.token = "basi";
  assert.equal((await kotak.kelola({ aksi: "daftar", kotak: "masuk" }))[0], 200);
  assert.equal(cm.masuk, 2);
  await diam(async () => assert.deepEqual(await kotak.kelola({ aksi: "baca", id: 99 }), [404, { error: "email_tidak_ada" }]));
  assert.equal(cm.masuk, 2);
});

test("Cloud Mail versi lama tanpa jalur detail tetap bisa dibaca", async () => {
  const { cm, kotak } = siapkan({ versiLama: true }), s = cm.tambah({ subject: "Lama", content: "<p>isi lama</p>", text: "isi lama" });
  cm.tambah({ subject: "Baru" });
  const [status, j] = await kotak.kelola({ aksi: "baca", id: s.emailId });
  assert.deepEqual([status, j.surat.html, j.surat.judul], [200, "<p>isi lama</p>", "Lama"]);
  assert.deepEqual((await kotak.kelola({ aksi: "daftar", kotak: "sampah" }))[1].surat, []);
});

test("jalur server: hanya dengan token admin, dan jujur kalau pengirim belum dipasang", async () => {
  const T = "a".repeat(40), { cm, mailer } = siapkan();
  cm.tambah({ subject: "Halo" });
  const coba = async (m) => {
    const app = await createApp({ port: 0, host: "127.0.0.1", adminToken: T, mailer: m }), u = `http://127.0.0.1:${(await app.listen()).port}/v1/admin/game/kotak`;
    const minta = (kepala, isi) => fetch(u, { method: "POST", headers: { "content-type": "application/json", ...kepala }, body: JSON.stringify(isi) });
    const h = [(await minta({}, { aksi: "daftar" })).status, await (await minta({ authorization: "Bearer " + T }, { aksi: "daftar", kotak: "masuk" })).json(), (await minta({ authorization: "Bearer " + T }, { aksi: "constructor" })).status];
    await app.close();
    return h;
  };
  const [tanpa, isi, aneh] = await coba(mailer);
  assert.deepEqual([tanpa, isi.surat.length, aneh], [401, 1, 400]);
  assert.deepEqual((await coba(new CaptureMailer()))[1], { ok: true, siap: false });
});
