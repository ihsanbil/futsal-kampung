import test from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { ambilKunci, BAWAAN, saring } from '../api/_atur.js';
import { GET as halaman } from '../api/halaman.js';
import * as panel from '../api/admin/index.js';
import * as pintu from '../api/admin/masuk.js';
import * as donatur from '../api/admin/donatur.js';
import * as kunci from '../api/admin/kunci.js';
import { masuk } from '../api/_pintu.js';
import { POST as saweria } from '../api/saweria.js';

const SANDI = 'sandi-untuk-uji-saja';
process.env.ADMIN_SANDI = SANDI;
process.env.BLOB_READ_WRITE_TOKEN = 'pura-pura';
delete process.env.SAWERIA_STREAM_KEY;
let urut = 0;
const minta = (cara, isi, { kue, asal = 'http://web.uji', ip = `10.0.0.${++urut}`, jenis = 'application/json' } = {}) => new Request('http://web.uji/api/admin', {
  method: cara, body: isi === undefined ? undefined : JSON.stringify(isi),
  headers: { host: 'web.uji', 'x-real-ip': ip, 'content-type': jenis, ...(asal ? { origin: asal } : {}), ...(kue ? { cookie: kue } : {}) },
});
const masukkan = async () => (await pintu.POST(minta('POST', { sandi: SANDI }))).headers.get('set-cookie').split(';')[0];

test('semua pintu panel tertutup tanpa masuk, dengan kue palsu, dan dengan kue kedaluwarsa', async () => {
  const lama = `__Host-admin=${Date.now() - 1000}.${(await masukkan()).split('.')[1]}`;
  const lanjut = (await masukkan()).replace(/=(\d+)/, (_, n) => `=${Number(n) + 999}`);
  for (const kue of [undefined, '__Host-admin=9999999999999.abc', '__Host-admin=', lama, lanjut]) {
    for (const [f, cara, isi] of [[panel.GET, 'GET'], [panel.PUT, 'PUT', {}], [donatur.POST, 'POST', {}], [kunci.PUT, 'PUT', {}], [pintu.DELETE, 'DELETE']]) {
      assert.equal((await f(minta(cara, isi, { kue }))).status, 401);
    }
  }
});

test('kue masuk tertutup rapat dan sandinya tidak pernah ikut', async () => {
  const r = await pintu.POST(minta('POST', { sandi: SANDI }));
  const k = r.headers.get('set-cookie');
  for (const s of ['HttpOnly', 'Secure', 'SameSite=Strict', 'Path=/', '__Host-']) assert.ok(k.includes(s), s);
  assert.ok(!k.includes(SANDI));
  assert.equal(r.headers.get('cache-control'), 'no-store');
});

test('salah sandi lima kali harus menunggu, biar sandi keenam benar', async () => {
  const ip = '10.9.9.9', t = Date.now();
  for (let i = 0; i < 5; i++) assert.equal((await masuk(minta('POST', { sandi: 'x' }, { ip }), t)).status, 401);
  assert.equal((await masuk(minta('POST', { sandi: SANDI }, { ip }), t)).status, 429);
  assert.equal((await masuk(minta('POST', { sandi: SANDI }, { ip }), t + 16 * 60_000)).status, 200);
  const serentak = await Promise.all(Array.from({ length: 12 }, () => masuk(minta('POST', { sandi: 'x' }, { ip: '10.9.9.8' }), t)));
  assert.equal(serentak.filter((r) => r.status === 401).length, 5);
});

test('kiriman dari situs lain ditolak walau kuenya benar', async () => {
  const kue = await masukkan();
  for (const asal of ['https://jahat.uji', '', 'null']) assert.equal((await panel.PUT(minta('PUT', { atur: BAWAAN }, { kue, asal }))).status, 403);
  assert.equal((await panel.PUT(minta('PUT', { atur: BAWAAN }, { kue, jenis: 'text/plain' }))).status, 400);
});

test('tanpa sandi atau dengan sandi pendek panel tidak bisa dibuka', async () => {
  for (const s of ['', 'pendek']) { process.env.ADMIN_SANDI = s; assert.equal((await pintu.POST(minta('POST', { sandi: s }))).status, 503); assert.equal((await panel.GET(minta('GET'))).status, 503); }
  process.env.ADMIN_SANDI = SANDI;
});

test('mengganti sandi mengeluarkan yang sedang masuk', async () => {
  const kue = await masukkan();
  assert.equal((await panel.GET(minta('GET', undefined, { kue }))).status, 200);
  process.env.ADMIN_SANDI = 'sandi-baru-yang-lain';
  assert.equal((await panel.GET(minta('GET', undefined, { kue }))).status, 401);
  process.env.ADMIN_SANDI = SANDI;
});

test('setelan disaring: tautan berbahaya ditolak, nilai aneh kembali ke bawaan', () => {
  assert.deepEqual(saring({}).atur, BAWAAN);
  assert.deepEqual(saring(null).atur, BAWAAN);
  assert.deepEqual(saring(BAWAAN), { atur: BAWAAN, salah: {} });
  for (const t of ['javascript:alert(1)', 'http://saweria.co/a', 'https://saweria.co.jahat.uji/a', 'https://a@jahat.uji', 'saweria.co/a']) assert.ok(saring({ donasi: { tautan: t } }).salah['donasi.tautan'], t);
  assert.equal(saring({ donasi: { status: 'buka', tautan: 'https://saweria.co/contoh' } }).atur.donasi.tautan, 'https://saweria.co/contoh');
  assert.ok(saring({ donasi: { status: 'buka' } }).salah['donasi.tautan']);
  assert.ok(saring({ sosial: { tiktok: 'https://jahat.uji' } }).salah['sosial.tiktok']);
  assert.equal(saring({ sosial: { tiktok: '' } }).atur.sosial.tiktok, '');
  assert.deepEqual(saring({ donasi: { jumlah: [50000, 'x', 10000, 10000, -5, 1e12] } }).atur.donasi.jumlah, [10000, 50000]);
  const { teks } = saring({ teks: { janji: 'a'.repeat(900), 'KUNCI ANEH': 'x', __proto__: { x: 1 }, angka: 5, kosong: '' } }).atur;
  assert.deepEqual(Object.keys(teks), ['janji', 'kosong']);
  assert.equal(teks.janji.length, 500);
  assert.equal(saring({ seragam: { kaus: 'red;}' } }).atur.seragam.kaus, BAWAAN.seragam.kaus);
});

test('kunci Saweria bisa ditempel sebagai kunci atau sebagai alamat widget', () => {
  assert.equal(ambilKunci(' abcdef123456 '), 'abcdef123456');
  assert.equal(ambilKunci('https://saweria.co/widgets/alert?streamKey=abcdef123456&x=1'), 'abcdef123456');
  for (const s of ['', 'pendek', 'ada spasi di sini', null, 'https://saweria.co/nama']) assert.equal(ambilKunci(s), '');
});

test('dari ujung ke ujung: simpan setelan, isi kunci, donasi masuk, urus papan', async () => {
  const kue = await masukkan();
  const atur = structuredClone(BAWAAN);
  Object.assign(atur.donasi, { status: 'buka', tautan: 'https://saweria.co/contoh', baris: 5 });
  assert.equal((await panel.PUT(minta('PUT', { atur }, { kue }))).status, 200);
  assert.ok(globalThis.BUANG.includes('halaman'));
  assert.equal((await (await halaman()).json()).atur.donasi.status, 'buka');

  assert.equal((await kunci.PUT(minta('PUT', { kunci: 'kunci-saweria-uji' }, { kue }))).status, 200);
  const isiPanel = await (await panel.GET(minta('GET', undefined, { kue }))).text();
  assert.equal(JSON.parse(isiPanel).kunci, true);
  assert.ok(!isiPanel.includes('kunci-saweria-uji'));

  const d = { version: '1', id: 'a1b2c3d4-0000-4000-8000-000000000001', type: 'donation', amount_raw: 25000, donator_name: 'Budi', donator_email: 'budi@example.com', created_at: '2027-01-02T03:04:05Z' };
  const tanda = createHmac('sha256', 'kunci-saweria-uji').update(d.version + d.id + d.amount_raw + d.donator_name + d.donator_email).digest('hex');
  const kirim = () => saweria(new Request('http://web.uji/api/saweria', { method: 'POST', body: JSON.stringify(d), headers: { 'Saweria-Callback-Signature': tanda } }));
  assert.equal((await kirim()).status, 200);
  assert.equal((await kirim()).status, 200);
  const papanKini = async () => (await (await halaman()).json()).papan;
  assert.deepEqual(await papanKini(), { orang: 1, total: 25000, urutan: [{ nama: 'Budi', jumlah: 25000, kali: 1 }] });

  const urus = (p) => donatur.POST(minta('POST', p, { kue }));
  assert.equal((await urus({ aksi: 'hapus', id: d.id })).status, 422);
  const t = await (await urus({ aksi: 'tambah', nama: 'Pak RT', jumlah: 50000 })).json();
  assert.equal(t.papan.urutan[0].nama, 'Pak RT');
  assert.equal((await urus({ aksi: 'tambah', nama: 'A', jumlah: 'x' })).status, 422);
  assert.equal((await urus({ aksi: 'ubah', id: d.id, nama: 'Budi S' })).status, 200);
  assert.equal((await urus({ aksi: 'ubah', id: d.id, sembunyi: true })).status, 200);
  assert.deepEqual((await papanKini()).urutan.map((o) => o.nama), ['Pak RT']);
  await kirim();                                    // kiriman ulang dari Saweria tidak memunculkannya lagi
  assert.equal((await papanKini()).orang, 1);
  assert.equal((await urus({ aksi: 'hapus', id: t.donasi.find((x) => x.langsung).id })).status, 200);
  assert.equal((await papanKini()).orang, 0);
  assert.equal((await urus({ aksi: 'hapus', id: 'tidak-ada' })).status, 422);
});
