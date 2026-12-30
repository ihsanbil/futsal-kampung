// Pengumuman: disaring, disiarkan ke halaman yang terbuka hanya kalau isinya berubah.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';
import { createTestHarness } from 'wrangler';
import { BAWAAN, saring } from '../server/atur.js';
import { CATATAN, TEST, WAJIB } from '../server/unduhan.js';

const RUMAH = 'https://web.uji';
const server = createTestHarness({ root: fileURLToPath(new URL('..', import.meta.url)), workers: [{ configPath: 'wrangler.jsonc' }] });
let gudang;
before(async () => { await server.listen(); gudang = (await server.getWorker().getEnv()).GUDANG.getByName('utama'); });
after(() => server.close());

test('pengumuman disaring dan isian yang kurang ditunjukkan', () => {
  const p = (v) => saring({ pengumuman: v });
  assert.deepEqual(p({ tampil: false, teks: 'lama', tautan: 'https://contoh.uji/a' }).atur.pengumuman, { tampil: false, bentuk: 'modal', judul: '', teks: 'lama', aksi: 'tautan', tautan: 'https://contoh.uji/a', tombol: '' });
  assert.equal(p({ teks: ' satu \r\n\r\n\r\n\r\n  dua\u202e ' }).atur.pengumuman.teks, 'satu\n\ndua');
  assert.equal(p({ teks: 'a'.repeat(900) }).atur.pengumuman.teks.length, 400);
  assert.equal(p({ bentuk: 'aneh', aksi: 'hapus' }).atur.pengumuman.bentuk, 'modal');
  assert.equal(p({ aksi: 'hapus' }).atur.pengumuman.aksi, 'tutup');
  assert.ok(p({ tampil: true, teks: '  ' }).salah['pengumuman.teks']);
  assert.ok(p({ tampil: true, teks: 'x', aksi: 'tautan' }).salah['pengumuman.tautan']);
  assert.ok(p({ tautan: 'javascript:alert(1)' }).salah['pengumuman.tautan']);
  assert.deepEqual(p({ tampil: true, teks: 'x', aksi: 'unduh' }).salah, {});
});

test('pengumuman baru langsung disiarkan, setelan lain tidak ikut mengabari', async () => {
  const r = await server.fetch(RUMAH + '/api/langsung', { headers: { upgrade: 'websocket', origin: RUMAH, 'cf-connecting-ip': '10.0.0.1' } }), kabar = [];
  r.webSocket.addEventListener('message', (e) => kabar.push(JSON.parse(e.data)));
  r.webSocket.accept();
  const tunggu = async (n) => { for (let i = 0; i < 100 && kabar.length < n; i++) await new Promise((l) => setTimeout(l, 20)); };
  await tunggu(1);
  assert.equal(kabar[0].pengumuman.tampil, false);
  const atur = structuredClone(BAWAAN);
  atur.donasi.baris = 5;
  await gudang.simpanAtur(atur);
  atur.pengumuman = { ...atur.pengumuman, tampil: true, teks: 'Turnamen dibuka' };
  await gudang.simpanAtur(atur);
  await tunggu(2);
  assert.deepEqual(kabar.slice(1), [{ jenis: 'pengumuman', pengumuman: atur.pengumuman }]);
  r.webSocket.close();
});

test('game selalu diberi tahu versi rilis sekarang, walau panel masih berisi rilis lama', async () => {
  const kabar = async () => (await (await server.fetch(RUMAH + '/api/kabar', { headers: { 'cf-connecting-ip': '10.0.0.9' } })).json()).update;
  await gudang.simpanAtur(saring({ update: { terbaru: '1.1.3', minimum: '1.1.3', android: 'https://contoh.uji/lama.apk' } }).atur);
  assert.deepEqual(await kabar(), { terbaru: TEST, minimum: WAJIB, android: '', pc: '', catatan: CATATAN });
  await gudang.simpanAtur(saring({ update: { terbaru: '99.0.0', minimum: '1.1.3', catatan: 'Dari panel' } }).atur);
  assert.deepEqual(await kabar(), { terbaru: '99.0.0', minimum: '1.1.3', android: '', pc: '', catatan: 'Dari panel' });
});
