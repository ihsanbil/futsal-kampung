// Pengumuman: disaring, disiarkan ke halaman yang terbuka hanya kalau isinya berubah.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';
import { createTestHarness } from 'wrangler';
import { BAWAAN, saring, WAJIB_TERBARU } from '../server/atur.js';
import { CATATAN, KABAR_PLAY, KABAR_RILIS, TEST } from '../server/unduhan.js';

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
  const play = { terbaru: '', minimum: '' }, wajib = { terbaru: TEST, minimum: TEST, play };       // yang wajib selalu yang terbaru
  await gudang.tulis('atur', saring({ update: { terbaru: '1.1.3', minimum: '1.1.3', android: 'https://contoh.uji/lama.apk', catatan: 'Lama' } }).atur);
  assert.deepEqual(await kabar(), { ...wajib, android: '', pc: '', catatan: CATATAN });
  await gudang.simpanAtur(saring({ update: { terbaru: '99.0.0', minimum: '1.1.3', android: 'https://contoh.uji/baru.apk', catatan: 'Dari panel' } }).atur);
  assert.deepEqual(await kabar(), { ...wajib, android: 'https://contoh.uji/baru.apk', pc: '', catatan: 'Dari panel' });
});

test('pengumuman rilis lama diganti kabar rilis sekarang, pengumuman lain dibiarkan', async () => {
  const kabar = async (p) => { await gudang.simpanAtur(saring({ pengumuman: { tampil: true, bentuk: 'modal', aksi: 'unduh', tombol: 'Unduh gratis', teks: 'Isi', ...p } }).atur);
    return (await (await server.fetch(RUMAH + '/api/kabar', { headers: { 'cf-connecting-ip': '10.0.0.8' } })).json()).pengumuman; };
  assert.deepEqual(await kabar({ judul: 'Versi resmi 1.1.3 sudah rilis' }), { tampil: true, bentuk: 'modal', ...KABAR_PLAY.tunggu });
  assert.equal((await kabar({ judul: 'Versi resmi 1.1.3 sudah rilis', tampil: false })).tampil, false);
  assert.deepEqual(await kabar(KABAR_RILIS), { tampil: true, bentuk: 'modal', ...KABAR_PLAY.tunggu });
  assert.deepEqual(saring({ pengumuman: { tampil: true, ...KABAR_PLAY.tunggu } }).atur.pengumuman, { tampil: true, bentuk: 'modal', ...KABAR_PLAY.tunggu });
  for (const judul of ['Bantu donasi', '', `Versi ${TEST} punyaku`, 'Versi 99.0.0']) assert.equal((await kabar({ judul })).teks, 'Isi', judul);
  assert.equal((await kabar({ judul: `Versi ${TEST} sudah rilis`, teks: 'Halo.\n\nVersi di bawah 1.1.7 wajib update untuk main Online dan Ranked.' })).teks, `Halo.\n\n${WAJIB_TERBARU}`);
  assert.deepEqual(saring({ pengumuman: { tampil: true, aksi: 'unduh', ...KABAR_RILIS } }).atur.pengumuman.teks, KABAR_RILIS.teks);
});

test('tahap Play Store: tautannya wajib, pengumuman otomatis dan versi wajib ikut, tulisan sendiri dibiarkan', async () => {
  const s = (play) => saring({ play }), beta = 'https://play.google.com/apps/testing/uji', toko = 'https://play.google.com/store/apps/details?id=uji';
  assert.deepEqual(saring({}).atur.play, { tahap: 'tunggu', beta: '', toko: '', versi: '' });
  assert.ok(s({ tahap: 'beta' }).salah['play.beta'] && s({ tahap: 'beta', beta: 'https://play.google.com.jahat.uji/a' }).salah['play.beta']);
  assert.deepEqual(Object.keys(s({ tahap: 'rilis', versi: '1.3' }).salah).sort(), ['play.toko', 'play.versi']);
  assert.deepEqual([s({ tahap: 'beta', beta }).salah, s({ tahap: 'rilis', toko, versi: '1.3.1' }).salah], [{}, {}]);
  const kabar = async (play, pengumuman) => { await gudang.simpanAtur(saring({ play, pengumuman: { tampil: true, ...pengumuman } }).atur);
    return (await server.fetch(RUMAH + '/api/kabar', { headers: { 'cf-connecting-ip': '10.0.0.7' } })).json(); };
  for (const dulu of [KABAR_RILIS, ...Object.values(KABAR_PLAY)]) for (const [play, tahap] of [[{}, 'tunggu'], [{ tahap: 'beta', beta }, 'beta'], [{ tahap: 'rilis', toko, versi: '1.0.0' }, 'rilis']])
    assert.equal((await kabar(play, dulu)).pengumuman.judul, KABAR_PLAY[tahap].judul);
  assert.equal((await kabar({ tahap: 'beta', beta }, { judul: 'Turnamen', teks: 'Punyaku' })).pengumuman.teks, 'Punyaku');
  assert.deepEqual((await kabar({ tahap: 'beta', beta, versi: '1.0.0' }, {})).update.play, { terbaru: '', minimum: '' }, 'selama beta tidak ada yang dikunci');
  assert.deepEqual((await kabar({ tahap: 'rilis', toko, versi: '1.0.0' }, {})).update.play, { terbaru: '1.0.0', minimum: '1.0.0' });
  assert.equal((await kabar({ tahap: 'rilis', toko, versi: '99.0.0' }, {})).update.play.minimum, TEST, 'tidak boleh melewati rilis');
});
