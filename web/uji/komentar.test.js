// Aturan komentar, lalu komentar dan siaran langsungnya di mesin Cloudflare yang asli (workerd).
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';
import { createTestHarness } from 'wrangler';
import { BAWAAN } from '../server/atur.js';
import { balasan, periksa } from '../server/komentar.js';

const SANDI = 'sandi-untuk-uji-saja', RUMAH = 'https://web.uji';
const server = createTestHarness({ root: fileURLToPath(new URL('..', import.meta.url)), workers: [{ configPath: 'wrangler.jsonc', vars: { ADMIN_SANDI: SANDI } }] });
let gudang, urut = 0;
before(async () => { await server.listen(); gudang = (await server.getWorker().getEnv()).GUDANG.getByName('utama'); });
after(() => server.close());

const minta = (cara, jalan, isi, { kue, asal = RUMAH, ip = `10.1.${++urut >> 8}.${urut & 255}`, kepala = {} } = {}) => server.fetch(RUMAH + jalan, {
  method: cara, body: isi === undefined ? undefined : JSON.stringify(isi),
  headers: { 'cf-connecting-ip': ip, 'content-type': 'application/json', ...(asal ? { origin: asal } : {}), ...(kue ? { cookie: kue } : {}), ...kepala },
});
const tulis = (isi, lain = {}, opsi) => minta('POST', '/api/komentar', { nama: 'Budi', jenis: 'saran', isi, ...lain }, opsi);
const masuk = async () => (await minta('POST', '/api/admin/masuk', { sandi: SANDI })).headers.get('set-cookie').split(';')[0];
const baca = async (jalan = '/api/komentar') => (await minta('GET', jalan)).json();
/** Satu halaman yang sedang terbuka: semua kabar yang diterimanya ditampung. */
const halaman = async (opsi) => {
  const r = await minta('GET', '/api/langsung', undefined, { ...opsi, kepala: { upgrade: 'websocket' } });
  if (r.status !== 101) return r;
  const kabar = [], s = r.webSocket;
  s.addEventListener('message', (e) => kabar.push(e.data === 'pong' ? 'pong' : JSON.parse(e.data)));
  s.accept();
  const tunggu = async (cocok) => { for (let i = 0; i < 100; i++) { const k = kabar.find(cocok); if (k) return k; await new Promise((l) => setTimeout(l, 20)); } assert.fail('kabarnya tidak datang'); };
  return { s, kabar, tunggu, status: 101 };
};

test('komentar biasa lolos, termasuk kritik pedas dan titik tanpa spasi', () => {
  for (const isi of ['AI-nya bego banget, capek', 'Gamenya bagus.top deh', 'tambahin mode bagus.online dong', 'versi 1.0.2 lebih lancar', 'Skor 10-0 melawan 08 orang', 'mantap 🔥🔥🔥', 'Karakter bacot, situsnya lemot', 'dititik tengah lapangan']) assert.ok(periksa({ isi }).komentar, isi);
  assert.deepEqual(periksa({ isi: '  Halo   semua \r\n\r\n\r\n\r\nbagus ', nama: '', jenis: 'x' }).komentar, { nama: 'Seseorang', isi: 'Halo semua\n\nbagus', jenis: 'saran' });
  assert.equal(periksa({ isi: 'a\u202eb\u200bc\u0000d <b>x</b>' }).komentar.isi, 'abcd <b>x</b>');
  assert.equal(periksa({ isi: 'e' + '\u0301'.repeat(40) + 'lok' }).komentar.isi.length <= 6, true);
});

test('spam, tautan, nomor HP, kata kasar, dan nama pembuat ditolak', () => {
  for (const isi of ['', '  ', '!!', null, 5, {}, 'a'.repeat(501), 'a\n'.repeat(13), 'buka https://jahat.uji', 'www.jahat.uji', 'cek jahat.com ya', 'mampir ke jahat.xyz', 'bit.ly/abc', 'WA 0812 3456 7890', 'wa +62-812-3456-789', 'main slot gacor di sini', 'MAXWIN tiap hari', 'dasar b4ngsat']) assert.ok(periksa({ isi }).salah, String(isi).slice(0, 30));
  for (const nama of ['Haq Studio', 'haqstudio', 'BILHAQTECH', 'Admin', 'Pembuat game']) assert.ok(periksa({ isi: 'halo semua', nama }).salah, nama);
  assert.ok(periksa(null).salah);
  assert.equal(balasan('a'.repeat(501)), null);
  assert.equal(balasan('cek https://haqstudio.my.id'), 'cek https://haqstudio.my.id');
});

test('komentar, balasan, sembunyi, dan hapus langsung sampai ke semua halaman yang terbuka', async () => {
  const kue = await masuk(), [a, b] = [await halaman(), await halaman()];
  assert.equal((await a.tunggu((k) => k.jenis === 'awal')).komentar.length, 0);
  const r = await tulis('Tambahin mode hujan', { nama: 'Rizky' });
  assert.equal(r.status, 201);
  const { komentar } = await r.json();
  for (const h of [a, b]) assert.deepEqual((await h.tunggu((k) => k.jenis === 'komentar')).komentar, komentar);
  assert.deepEqual(Object.keys(komentar).sort(), ['balasan', 'id', 'isi', 'jenis', 'nama', 'waktu']);
  const urus = (p) => minta('POST', '/api/admin/komentar', p, { kue }), id = komentar.id;

  assert.equal((await urus({ aksi: 'balas', id, isi: 'Siap, dicatat' })).status, 200);
  await b.tunggu((k) => k.komentar?.balasan === 'Siap, dicatat');
  assert.equal((await urus({ aksi: 'sembunyi', id, sembunyi: true })).status, 200);
  await b.tunggu((k) => k.jenis === 'hapus' && k.id === id);
  assert.equal((await baca()).komentar.length, 0);
  b.kabar.length = 0;
  assert.equal((await urus({ aksi: 'balas', id, isi: 'rahasia' })).status, 200);        // yang tersembunyi tidak ikut disiarkan
  assert.ok(!JSON.stringify([await b.tunggu((k) => k.jenis === 'hapus')]).includes('rahasia'));
  assert.equal((await urus({ aksi: 'sembunyi', id, sembunyi: false })).status, 200);
  await b.tunggu((k) => k.jenis === 'komentar');
  assert.equal((await urus({ aksi: 'hapus', id })).status, 200);
  assert.equal((await baca()).komentar.length, 0);
  for (const p of [{ aksi: 'hapus', id }, { aksi: 'hapus', id: '1 OR 1=1' }, { aksi: 'balas', id: 0, isi: 'x' }, { aksi: 'aneh', id }, { aksi: 'balas', id, isi: 'x'.repeat(501) }]) assert.equal((await urus(p)).status, 422);

  b.kabar.length = 0;
  await gudang.tambah({ id: 'langsung-uji', nama: 'Pak RT', jumlah: 50000, waktu: new Date().toISOString() }, true);
  assert.equal((await b.tunggu((k) => k.jenis === 'papan')).papan.urutan[0].nama, 'Pak RT');
  a.s.send('ping');
  await a.tunggu((k) => k === 'pong');
  for (const h of [a, b]) h.s.close();
});

test('pengurus komentar tertutup untuk yang belum masuk; kiriman dan sambungan dari situs lain ditolak', async () => {
  for (const [cara, isi] of [['GET'], ['POST', { aksi: 'hapus', id: 1 }]]) assert.equal((await minta(cara, '/api/admin/komentar', isi)).status, 401);
  for (const asal of ['https://jahat.uji', '', 'null']) {
    assert.equal((await tulis('halo semua', {}, { asal })).status, 403);
    assert.equal((await halaman({ asal })).status, 403);
  }
  assert.equal((await minta('GET', '/api/langsung')).status, 426);
  assert.equal((await tulis('halo', {}, { kepala: { 'content-type': 'text/plain' } })).status, 400);
  assert.equal((await tulis('halo https://x.com')).status, 422);
});

test('satu alamat paling banyak lima komentar per sepuluh menit, yang sama persis tidak dobel', async () => {
  const ip = '10.8.8.8', r = await Promise.all(Array.from({ length: 9 }, (_, n) => tulis(`komentar ke-${n}`, {}, { ip })));
  assert.equal(r.filter((x) => x.status === 201).length, 5);
  assert.equal(r.filter((x) => x.status === 429).length, 4);
  assert.equal((await tulis('dari orang lain', {}, { ip: '10.8.8.9' })).status, 201);
  assert.equal((await tulis('dari orang lain', {}, { ip: '10.8.8.7' })).status, 409);
  assert.ok((await gudang.kirimKomentar({ nama: 'B', isi: 'nanti', jenis: 'saran' }, ip, Date.now() + 11 * 60_000)).komentar);
  const v6 = await Promise.all(Array.from({ length: 7 }, (_, n) => tulis(`dari rumah ${n}`, {}, { ip: `2400:1:2:3:${n}::1` })));
  assert.equal(v6.filter((x) => x.status === 201).length, 5);
  const isi = JSON.stringify(await gudang.komentarPanel());
  assert.ok(!isi.includes(ip) && !isi.includes('sidik'));
});

test('komentar lama diambil per dua puluh, urut, tanpa ada yang terlewat', async () => {
  for (let n = 0; n < 45; n++) await gudang.kirimKomentar({ nama: 'Seri', isi: `seri ${n}`, jenis: 'kritik' }, `10.7.0.${n}`, Date.now());
  const semua = [];
  for (let d = await baca(); ; d = await baca(`/api/komentar?sebelum=${semua.at(-1).id}`)) { assert.ok(d.komentar.length <= 20); semua.push(...d.komentar); if (!d.lagi) break; }
  assert.equal(new Set(semua.map((k) => k.id)).size, semua.length);
  assert.deepEqual(semua.map((k) => k.id), semua.map((k) => k.id).sort((a, b) => b - a));
  assert.equal(semua.filter((k) => k.nama === 'Seri').length, 45);
  assert.equal((await baca('/api/komentar?sebelum=abc')).komentar.length, 20);
});

test('kolom yang ditutup dari panel tidak menerima komentar', async () => {
  const atur = structuredClone(BAWAAN);
  atur.bagian.saran = false;
  await gudang.simpanAtur(atur);
  assert.equal((await tulis('masih bisa?')).status, 403);
  atur.bagian.saran = true;
  await gudang.simpanAtur(atur);
  assert.equal((await tulis('sekarang bisa')).status, 201);
});

test('sambungan dibatasi per alamat, dan yang mengirim isi aneh diputus', async () => {
  const h = await Promise.all(Array.from({ length: 14 }, () => halaman({ ip: '10.6.6.6' })));
  assert.equal(h.filter((x) => x.status === 101).length, 12);
  const [satu, ...lain] = h.filter((x) => x.s), putus = new Promise((l) => satu.s.addEventListener('close', (e) => l(e.code)));
  satu.s.send('halo');
  assert.equal(await putus, 1008);
  for (const x of lain) x.s.close();
});

test('pilihan donasi yang lama pindah ke yang mulai Rp1.000, sekali saja', async () => {
  const lama = structuredClone(BAWAAN);
  lama.donasi.jumlah = [5000, 10000, 25000, 50000, 100000, 200000];
  await gudang.simpanAtur(lama);
  await gudang.tulis('mulai-seribu', false);
  await gudang.mulaiSeribu();
  assert.equal((await gudang.halaman()).atur.donasi.jumlah[0], 1000);
  await gudang.simpanAtur(lama);
  await gudang.mulaiSeribu();
  assert.equal((await gudang.halaman()).atur.donasi.jumlah[0], 5000);
  await gudang.simpanAtur(BAWAAN);
});

test('daftar komentar panel berpaginasi, yang lama tetap bisa diurus', async () => {
  const kue = await masuk();
  const awal = (await gudang.komentarPanel()).jumlahKomentar;
  // langsung ke tabel: lewat kirimKomentar kena batas 200 per 10 menit
  await gudang.jalankan(`WITH RECURSIVE s(n) AS (SELECT 0 UNION ALL SELECT n + 1 FROM s WHERE n < 204)
    INSERT INTO komentar (nama, isi, jenis, waktu) SELECT 'Paginasi', 'paginasi ' || n, 'saran', ? FROM s`, new Date().toISOString());
  const pertama = await (await minta('GET', '/api/admin/komentar', undefined, { kue })).json();
  assert.equal(pertama.komentar.length, 200);
  assert.equal(pertama.jumlahKomentar, awal + 205);
  assert.ok(pertama.kursorKomentar);
  const kedua = await (await minta('GET', '/api/admin/komentar?sebelum=' + pertama.kursorKomentar, undefined, { kue })).json();
  assert.equal(kedua.komentar.length, awal + 5);
  assert.equal(kedua.kursorKomentar, null);
  const semua = [...pertama.komentar, ...kedua.komentar];
  assert.equal(new Set(semua.map((k) => k.id)).size, semua.length);
  assert.deepEqual(semua.map((k) => k.id), semua.map((k) => k.id).sort((a, b) => b - a));
  assert.equal((await minta('GET', '/api/admin/komentar?sebelum=abc', undefined, { kue })).status, 422);
  // mengurus komentar di halaman lama: baris barunya ikut di `diubah`
  const lama = kedua.komentar.at(-1);
  const r = await (await minta('POST', '/api/admin/komentar', { aksi: 'balas', id: lama.id, isi: 'dibalas dari halaman lama' }, { kue })).json();
  assert.equal(r.diubah.id, lama.id);
  assert.equal(r.diubah.balasan, 'dibalas dari halaman lama');
  assert.equal(r.komentar.length, 200);
});
