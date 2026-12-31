// Hitungan unduhan: satu perangkat sekali, bot tidak ikut, dan tombolnya selalu sampai ke berkasnya.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { createTestHarness } from 'wrangler';
import { BAWAAN } from '../server/atur.js';
import { alamatApk, BERKAS_TEST, DARI_GITHUB, layak, TERBARU, TEST, tipe, versiDari } from '../server/unduhan.js';

const RUMAH = 'https://web.uji', APK = 'https://github.com/ihsanbil/futsal-kampung/releases/download/v9.8.7/futsal-27-9.8.7.apk';
const server = createTestHarness({ root: fileURLToPath(new URL('..', import.meta.url)), workers: [{ configPath: 'wrangler.jsonc' }] });
let gudang;
before(async () => { await server.listen(); gudang = (await server.getWorker().getEnv()).GUDANG.getByName('utama'); await gudang.simpanVersi('9.8.7', Date.now()); });
after(() => server.close());

const CHROME = 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36';
const DALAM = (hp) => `Mozilla/5.0 (Linux; Android 14; ${hp} Build/UP1A.231005.007; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/143.0.0.0 Mobile Safari/537.36 Barcelona 400.0`;
const unduh = (ip, { ua = CHROME, hp = 'SM-A155F', situs = 'same-origin', kue, lain = {} } = {}) => server.fetch(RUMAH + '/api/unduh', { redirect: 'manual', headers: {
  'cf-connecting-ip': ip, 'user-agent': ua, ...(hp ? { 'sec-ch-ua-model': `"${hp}"` } : {}), ...(situs ? { 'sec-fetch-site': situs } : {}), ...(kue ? { cookie: kue } : {}), ...lain } });
const jumlah = async () => (await (await server.fetch(RUMAH + '/api/halaman')).json()).unduhan;
const kueDari = (r) => r.headers.get('set-cookie')?.split(';')[0];

test('satu perangkat dihitung sekali, biar diulang, ganti jaringan, atau hapus kue', async () => {
  const r = await unduh('10.0.0.1'), kue = kueDari(r);
  assert.equal(r.status, 302);
  assert.equal(r.headers.get('location'), APK);
  for (const s of ['HttpOnly', 'Secure', 'SameSite=Lax', '__Host-']) assert.ok(r.headers.get('set-cookie').includes(s), s);
  assert.equal(await jumlah(), DARI_GITHUB + 1);
  await unduh('10.0.0.1', { kue });                                                // diulang
  await unduh('10.0.0.2', { kue });                                                // pindah dari WiFi ke paket data
  await unduh('10.0.0.1');                                                         // kue dihapus atau jendela samaran
  await unduh('10.0.0.1', { ua: DALAM('SM-A155F'), hp: '' });                      // dibuka lagi dari peramban di dalam Threads
  await unduh('10.0.0.1', { kue: '__Host-hp=' + 'a'.repeat(22) });                 // kue karangan
  assert.equal(await jumlah(), DARI_GITHUB + 1);
  assert.equal(kueDari(await unduh('10.0.0.1')), undefined);
});

test('perangkat lain di WiFi yang sama ikut dihitung, tapi satu alamat paling banyak lima sehari', async () => {
  const awal = await jumlah();
  await unduh('10.0.0.1', { hp: 'Redmi Note 13' });
  assert.equal(await jumlah(), awal + 1);
  const r = await Promise.all(Array.from({ length: 30 }, (_, n) => unduh('10.0.5.5', { hp: `PALSU-${n}` })));
  assert.ok(r.every((x) => x.status === 302 && x.headers.get('location') === APK));
  assert.equal(await jumlah(), awal + 6);
  await Promise.all(Array.from({ length: 20 }, () => unduh('10.0.5.6')));          // ditekan berkali-kali bersamaan
  assert.equal(await jumlah(), awal + 7);
});

test('bot, tautan dari luar, dan pusat data tetap diteruskan tapi tidak dihitung', async () => {
  const awal = await jumlah();
  const semua = [{ ua: 'curl/8.5.0' }, { ua: '' }, { ua: 'Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)' }, { ua: 'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)' },
    { ua: CHROME.replace('Chrome', 'HeadlessChrome') }, { situs: 'cross-site' }, { situs: 'none' }, { situs: '' }, { situs: '', lain: { referer: 'https://jahat.uji/' } }, { lain: { 'sec-purpose': 'prefetch' } }];
  for (const [n, o] of semua.entries()) { const r = await unduh(`10.2.0.${n}`, o); assert.equal(r.headers.get('location'), APK); assert.equal(r.headers.get('set-cookie'), null, JSON.stringify(o)); }
  assert.equal(await jumlah(), awal);
  await unduh('10.2.1.1', { situs: '', lain: { referer: RUMAH + '/' } });          // peramban lama tanpa Sec-Fetch-Site
  assert.equal(await jumlah(), awal + 1);
  const kepala = new Headers({ 'user-agent': CHROME, 'sec-fetch-site': 'same-origin' });
  for (const o of ['Amazon.com, Inc.', 'DigitalOcean, LLC', 'Google Cloud', 'OVH SAS', 'Hetzner Online GmbH']) assert.equal(layak(kepala, { asOrganization: o }, 'web.uji'), false, o);
  for (const o of ['PT Telekomunikasi Selular', 'PT XL Axiata', 'Biznet Networks', 'Cloudflare, Inc.', undefined]) assert.equal(layak(kepala, { asOrganization: o }, 'web.uji'), true, o);
  assert.equal(layak(new Headers({ 'user-agent': DALAM('CUBOT NOTE 21'), 'sec-fetch-site': 'same-origin' }), {}, 'web.uji'), true);
});

test('setelah 30 hari sidik alamatnya dilupakan, kuenya tetap diingat', async () => {
  const kini = Date.now(), awal = await jumlah(), hitung = (kue, hari) => gudang.hitungUnduhan(kue, '10.3.0.1', 'HP', kini + hari * 86_400_000);
  assert.equal(await hitung('kue-a', 0), true);
  assert.equal(await hitung('kue-b', 29), false);
  assert.equal(await hitung('kue-a', 31), false);
  assert.equal(await hitung('kue-b', 31), true);
  assert.equal(await jumlah(), awal + 2);
});

test('baris perangkat dilupakan sesudah umur kuenya, pangkasnya berbatas', async () => {
  const kini = Date.now(), hari = 86_400_000, awal = await jumlah();
  const hitung = (kue, waktu, ip = '10.7.0.1') => gudang.hitungUnduhan(kue, ip, 'HP', waktu);
  assert.equal(await hitung('kue-lama', kini), true);
  assert.equal(await hitung('kue-lama', kini + 399 * hari), false);   // kuenya masih berlaku
  assert.equal(await hitung('kue-lama', kini + 401 * hari), true);    // kue kedaluwarsa, barisnya dipangkas
  assert.equal(await jumlah(), awal + 2);

  // tumpukan baris kedaluwarsa tidak dibuang semua dalam satu permintaan:
  // yang paling baru dari tumpukan itu masih dikenal sesudah satu pangkas
  for (let n = 0; n < 1005; n++)
    await hitung(`pangkas-${n}`, kini - 401 * hari + n * 1000, `10.8.${n >> 8}.${n & 255}`);
  assert.equal(await hitung('pangkas-1004', kini, '10.9.0.1'), false);
  assert.equal(await hitung('pangkas-0', kini, '10.9.0.2'), true);    // yang tertua sudah terpangkas
});

test('hitungan baru langsung sampai ke halaman yang terbuka', async () => {
  const r = await server.fetch(RUMAH + '/api/langsung', { headers: { upgrade: 'websocket', origin: RUMAH, 'cf-connecting-ip': '10.4.0.9' } }), kabar = [];
  r.webSocket.addEventListener('message', (e) => kabar.push(JSON.parse(e.data)));
  r.webSocket.accept();
  const awal = await jumlah();
  await unduh('10.4.0.1');
  for (let i = 0; i < 100 && !kabar.some((k) => k.jenis === 'unduhan'); i++) await new Promise((l) => setTimeout(l, 20));
  assert.equal(kabar.find((k) => k.jenis === 'awal').unduhan, awal);
  assert.equal(kabar.find((k) => k.jenis === 'unduhan').unduhan, awal + 1);
  r.webSocket.close();
});

test('tujuannya: tautan dari panel, versi terbaru, atau halaman rilis', async () => {
  const atur = structuredClone(BAWAAN);
  atur.unduh = 'https://contoh.uji/game.apk';
  await gudang.simpanAtur(atur);
  assert.equal((await unduh('10.5.0.1')).headers.get('location'), 'https://contoh.uji/game.apk');
  await gudang.simpanAtur(BAWAAN);
  await gudang.simpanVersi('', Date.now());
  assert.equal((await unduh('10.5.0.2')).headers.get('location'), TERBARU);
  await gudang.simpanVersi('1.0.2', Date.now());                                   // baru rilis, simpanannya masih versi lama
  assert.equal((await unduh('10.5.0.3')).headers.get('location'), BERKAS_TEST.test);
  await gudang.simpanVersi('9.8.7', Date.now());
  assert.equal(versiDari('https://github.com/ihsanbil/futsal-kampung/releases/tag/v1.0.2'), '1.0.2');
  for (const s of [null, '', 'https://github.com/login', 'https://github.com/a/b/releases/tag/v1.0.2/../x']) assert.equal(versiDari(s), '');
  for (const s of ['', undefined, '1.0', '1.0.2/../../x']) assert.equal(alamatApk(s), TERBARU);
});

test('versi resmi punya berkas sendiri, tombol utama tetap yang stabil', async () => {
  const ambil = (cari, ip, lain) => server.fetch(RUMAH + '/api/unduh' + cari, { redirect: 'manual', headers: { 'cf-connecting-ip': ip, 'user-agent': CHROME, 'sec-ch-ua-model': '"PC"', 'sec-fetch-site': 'same-origin', ...lain } });
  const awal = await jumlah(), r = await ambil('?berkas=windows', '10.6.0.1');
  assert.equal(r.headers.get('location'), BERKAS_TEST.windows);
  assert.equal((await ambil('?berkas=test', '10.6.0.1', { cookie: kueDari(r) })).headers.get('location'), BERKAS_TEST.test);
  assert.equal((await ambil('?berkas=iphone', '10.6.0.1', { cookie: kueDari(r) })).headers.get('location'), BERKAS_TEST.iphone);
  assert.equal(await jumlah(), awal + 1);                                          // tetap satu perangkat sekali
  const atur = structuredClone(BAWAAN);
  atur.unduh = 'https://contoh.uji/game.apk';                                      // tautan dari panel hanya untuk yang stabil
  await gudang.simpanAtur(atur);
  assert.equal((await ambil('?berkas=windows', '10.6.0.1')).headers.get('location'), BERKAS_TEST.windows);
  await gudang.simpanAtur(BAWAAN);
  for (const s of ['', '?berkas=', '?berkas=__proto__', '?berkas=toString', '?berkas=https://jahat.uji/']) assert.equal((await ambil(s, '10.6.0.1')).headers.get('location'), APK, s);
  const halaman = await readFile(new URL('../index.html', import.meta.url), 'utf8'), nama = TEST.replace('-test', '');
  for (const u of Object.values(BERKAS_TEST)) assert.ok(halaman.includes(`href="${u}"`), u);
  assert.ok(halaman.includes(`Versi resmi ${nama}`));
});

test('tipe HP sama dari Chrome dan dari peramban di dalam aplikasi', () => {
  const k = (ua, hp) => tipe(new Headers({ 'user-agent': ua, ...(hp ? { 'sec-ch-ua-model': hp } : {}) }));
  assert.equal(k(CHROME, '"SM-A155F"'), 'SM-A155F');
  assert.equal(k(DALAM('SM-A155F')), 'SM-A155F');
  assert.equal(k('Mozilla/5.0 (Linux; U; Android 9; id-id; Redmi Note 8 Build/PKQ1) AppleWebKit/537.36'), 'REDMI NOTE 8');
  assert.equal(k(CHROME), 'ANDROID');
  assert.equal(k('Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36', '""'), 'WINDOWS');
});

test('klik unduh tidak membaca ulang seluruh daftar perangkat: jatah baca harian tidak habis', async () => {
  const kini = Date.now();
  for (let i = 0; i < 300; i++) await gudang.hitungUnduhan(`jatah${i}`, `10.${40 + (i >> 8)}.${i & 255}.1`, `HP-${i}`, kini - i * 60_000);
  await gudang.terbaca();
  assert.equal(await gudang.hitungUnduhan('jatah-baru', '10.50.0.1', 'HP', kini), true);
  const baru = await gudang.terbaca();
  assert.equal(await gudang.hitungUnduhan('jatah-baru', '10.50.0.1', 'HP', kini), false);
  const lagi = await gudang.terbaca();
  await gudang.tujuan();
  const tujuan = await gudang.terbaca();
  assert.ok(baru <= 20 && lagi <= 12 && tujuan <= 5, `baris terbaca: baru ${baru}, lagi ${lagi}, tujuan ${tujuan}`);
});
