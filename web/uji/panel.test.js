// Server diuji di mesin Cloudflare yang asli (workerd), memakai setelan wrangler.jsonc.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { createHash, createHmac } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { createTestHarness } from 'wrangler';
import { ambilKunci, BAWAAN, saring } from '../server/atur.js';
import { asalSama, bacaTerbatas, isi } from '../server/pintu.js';

const SANDI = 'sandi-untuk-uji-saja', RUMAH = 'https://web.uji';
const setelan = (sandi) => ({ root: fileURLToPath(new URL('..', import.meta.url)), workers: [{ configPath: 'wrangler.jsonc', vars: sandi === null ? {} : { ADMIN_SANDI: sandi } }] });
const server = createTestHarness(setelan(SANDI));
let gudang, urut = 0;
const sambung = async () => { gudang = (await server.getWorker().getEnv()).GUDANG.getByName('utama'); };
const gantiSandi = async (sandi) => { await server.update(setelan(sandi)); await sambung(); };
before(async () => { await server.listen(); await sambung(); });
after(() => server.close());

const minta = (cara, jalan, isi, { kue, asal = RUMAH, ip = `10.0.0.${++urut}`, jenis = 'application/json' } = {}) => server.fetch(RUMAH + jalan, {
  method: cara, body: isi === undefined ? undefined : JSON.stringify(isi),
  headers: { 'cf-connecting-ip': ip, 'content-type': jenis, ...(asal ? { origin: asal } : {}), ...(kue ? { cookie: kue } : {}) },
});
const coba = (sandi, ip) => minta('POST', '/api/admin/masuk', { sandi }, { ip });
const masukkan = async () => (await coba(SANDI)).headers.get('set-cookie').split(';')[0];
const PINTU = [['GET', '/api/admin'], ['PUT', '/api/admin', {}], ['POST', '/api/admin/video', {}], ['POST', '/api/admin/donatur', {}], ['GET', '/api/admin/donatur'], ['PUT', '/api/admin/kunci', {}], ['GET', '/api/admin/komentar'], ['POST', '/api/admin/komentar', {}], ['DELETE', '/api/admin/masuk']];
const DONASI = { version: '1', id: 'a1b2c3d4-0000-4000-8000-000000000001', type: 'donation', amount_raw: 25000, donator_name: 'Budi', donator_email: 'budi@example.com', created_at: '2027-01-02T03:04:05Z' };
const cap = (d, k = 'kunci-saweria-uji') => createHmac('sha256', k).update(d.version + d.id + d.amount_raw + d.donator_name + d.donator_email).digest('hex');
const kirim = (isi, tanda) => server.fetch(RUMAH + '/api/saweria', { method: 'POST', body: typeof isi === 'string' ? isi : JSON.stringify(isi), headers: tanda ? { 'Saweria-Callback-Signature': tanda } : {} });

test('semua pintu panel tertutup tanpa masuk, dengan kue palsu, dan dengan kue kedaluwarsa', async () => {
  const kue = await masukkan(), token = kue.split('=')[1];
  const sidik = (t) => createHash('sha256').update(t).digest('base64url');
  const lama = 'x'.repeat(43);
  await gudang.mulaiSesi('-', sidik(lama), createHmac('sha256', lama).update(SANDI).digest('base64url'), Date.now() - 2000, 1000);
  for (const k of [undefined, '__Host-admin=', '__Host-admin=abc', `__Host-admin=${'a'.repeat(43)}`, `__Host-admin=${lama}`, `__Host-admin=${token}x`, `__Host-admin=${sidik(token)}`]) {
    for (const [cara, jalan, isi] of PINTU) assert.equal((await minta(cara, jalan, isi, { kue: k })).status, 401, `${cara} ${jalan} ${k}`);
  }
  assert.equal((await minta('GET', '/api/admin', undefined, { kue })).status, 200);
  for (const [cara, jalan] of [['POST', '/api/admin'], ['GET', '/api/admin/'], ['GET', '/api/admin/kunci'], ['GET', '/api/toString'], ['GET', '/server/index.js']]) assert.equal((await minta(cara, jalan)).status, 404);
});

test('berkas halaman tayang dengan kepala pengaman, berkas server tidak', async () => {
  const buka = (jalan) => server.fetch(RUMAH + jalan);
  for (const jalan of ['/', '/gaya.css', '/atur.js', '/saran.js', '/langsung.js', '/umumkan.js', '/aset/ikon.png', '/admin/', '/admin/panel.js', '/masuk/', '/privasi/', '/privasi/privasi.css', '/beta/', '/beta/beta.css', '/beta/beta.js', '/berhenti/', '/berhenti/berhenti.js']) assert.equal((await buka(jalan)).status, 200, jalan);
  for (const jalan of ['/server/index.js', '/server/pintu.js', '/server/komentar.js', '/server/unduhan.js', '/uji/komentar.test.js', '/uji/panel.test.js', '/wrangler.jsonc', '/package.json', '/node_modules/wrangler/package.json', '/_headers', '/.assetsignore', '/.dev.vars', '/vercel.json']) assert.equal((await buka(jalan)).status, 404, jalan);
  assert.equal((await buka('/')).headers.get('x-frame-options'), 'SAMEORIGIN');
  assert.match((await buka('/admin/')).headers.get('content-security-policy'), /default-src 'none'.*frame-ancestors 'none'/);
  assert.match((await buka('/admin/panel.js')).headers.get('x-robots-tag'), /noindex/);
});

test('kue masuk tertutup rapat dan sandinya tidak pernah ikut', async () => {
  const r = await coba(SANDI), k = r.headers.get('set-cookie');
  for (const s of ['HttpOnly', 'Secure', 'SameSite=Strict', 'Path=/', '__Host-']) assert.ok(k.includes(s), s);
  assert.ok(!k.includes(SANDI));
  assert.equal(r.headers.get('cache-control'), 'no-store');
});

test('salah sandi lima kali harus menunggu, biar sandi keenam benar', async () => {
  for (let i = 0; i < 5; i++) assert.equal((await coba('x', '10.9.9.9')).status, 401);
  assert.equal((await coba(SANDI, '10.9.9.9')).status, 429);
  assert.equal((await coba(SANDI, '10.9.9.7')).status, 200);
  assert.equal(await gudang.coba('10.9.9.9', Date.now() + 16 * 60_000), 0);
  const serentak = await Promise.all(Array.from({ length: 12 }, () => coba('x', '10.9.9.8')));
  assert.equal(serentak.filter((r) => r.status === 401).length, 5);
});

test('kiriman dari situs lain ditolak walau kuenya benar', async () => {
  const kue = await masukkan();
  for (const asal of ['https://jahat.uji', '', 'null']) assert.equal((await minta('PUT', '/api/admin', { atur: BAWAAN }, { kue, asal })).status, 403, asal);
  // http/port lain di host yang sama bukan asal yang sama dengan halaman
  // https (diuji langsung: harness workerd menormalkan skema Origin)
  const permintaan = (asal) => new Request(RUMAH + '/api/admin', { headers: { origin: asal } });
  assert.equal(asalSama(permintaan(RUMAH)), true);
  assert.equal(asalSama(permintaan('http://web.uji')), false);
  assert.equal(asalSama(permintaan('https://web.uji:8443')), false);
  for (const jenis of ['text/plain', 'application/json-foo']) assert.equal((await minta('PUT', '/api/admin', { atur: BAWAAN }, { kue, jenis })).status, 400, jenis);
});

test('keluar menutup sesinya di server juga', async () => {
  const kue = await masukkan();
  assert.equal((await minta('DELETE', '/api/admin/masuk', undefined, { kue })).status, 200);
  assert.equal((await minta('GET', '/api/admin', undefined, { kue })).status, 401);
});

test('tanpa sandi atau dengan sandi pendek panel tidak bisa dibuka; mengganti sandi mengeluarkan yang sedang masuk', async () => {
  const kue = await masukkan();
  for (const s of [null, 'pendek']) {
    await gantiSandi(s);
    assert.equal((await coba(s ?? '')).status, 503);
    assert.equal((await minta('GET', '/api/admin', undefined, { kue })).status, 503);
  }
  await gantiSandi('sandi-baru-yang-lain');
  assert.equal((await minta('GET', '/api/admin', undefined, { kue })).status, 401);
  await gantiSandi(SANDI);
  assert.equal((await minta('GET', '/api/admin', undefined, { kue })).status, 200);
});

test('pintu Saweria menolak tanpa kunci, tanpa tanda, dan isi rusak', async () => {
  assert.equal((await kirim(DONASI, cap(DONASI))).status, 503);
  await gudang.simpanKunci('kunci-saweria-uji');
  const palsu = '0'.repeat(64);
  for (const [isi, tanda, hasil] of [[DONASI, null, 401], [DONASI, palsu, 401], [{ ...DONASI, amount_raw: 9000000 }, cap(DONASI), 401], ['bukan json', palsu, 400], ['null', palsu, 401], ['x'.repeat(20001), palsu, 413]]) assert.equal((await kirim(isi, tanda)).status, hasil);
  const uji = { ...DONASI, id: '00000000-0000-0000-0000-000000000000' };
  assert.equal((await kirim(uji, cap(uji))).status, 200);
  assert.equal((await gudang.donasiPanel()).jumlahDonasi, 0);
});

test('banyak donasi bersamaan tercatat semua, yang dikirim ulang tidak dobel', async () => {
  const semua = Array.from({ length: 20 }, (_, n) => ({ ...DONASI, id: `serentak-${n % 10}` }));
  const r = await Promise.all(semua.map((d) => kirim(d, cap(d))));
  assert.ok(r.every((x) => x.status === 200));
  assert.equal((await gudang.donasiPanel()).jumlahDonasi, 10);
  for (let n = 0; n < 10; n++) assert.equal(await gudang.ubah(`serentak-${n}`, null, true), true);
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
  // grup Telegram: setelan lama yang belum mengenalnya tetap dapat bawaannya, undangan bertanda + lolos, rumah lain ditolak
  assert.equal(saring({ sosial: { tiktok: '' } }).atur.sosial.telegram, BAWAAN.sosial.telegram);
  assert.equal(saring({ sosial: { telegram: 'https://t.me/+AbC_12-x' } }).atur.sosial.telegram, 'https://t.me/+AbC_12-x');
  assert.ok(saring({ sosial: { telegram: 'https://t.me.jahat.uji/+x' } }).salah['sosial.telegram']);
  assert.deepEqual(saring({ donasi: { jumlah: [50000, 'x', 10000, 10000, -5, 1e12] } }).atur.donasi.jumlah, [10000, 50000]);
  const { teks } = saring({ teks: { janji: 'a'.repeat(900), 'KUNCI ANEH': 'x', __proto__: { x: 1 }, angka: 5, kosong: '' } }).atur;
  assert.deepEqual(Object.keys(teks), ['janji', 'kosong']);
  assert.equal(teks.janji.length, 500);
  assert.equal(saring({ seragam: { kaus: 'red;}' } }).atur.seragam.kaus, BAWAAN.seragam.kaus);
  // bentuk kiriman aneh tidak boleh membuat penyaring melempar galat 500,
  // dan warna berbentuk daftar tidak boleh lolos sebagai warna
  assert.deepEqual(saring({ sosial: 'x', pengumuman: 5, donasi: [], teks: 'x' }).atur.sosial, BAWAAN.sosial);
  assert.equal(saring({ seragam: { kaus: ['c8102e'] } }).atur.seragam.kaus, BAWAAN.seragam.kaus);
  // situs resmi dengan port lain ditolak
  assert.ok(saring({ sosial: { tiktok: 'https://tiktok.com:8443/@x' } }).salah['sosial.tiktok']);
  assert.ok(saring({ donasi: { status: 'buka', tautan: 'https://saweria.co:8443/x' } }).salah['donasi.tautan']);
  // emoji persis di batas potong tetap utuh, bukan separuh pasangan pengganti
  const judul = saring({ pengumuman: { judul: 'a'.repeat(59) + '\u{1F600}b' } }).atur.pengumuman.judul;
  assert.equal([...judul].length, 60);
  assert.ok(judul.endsWith('\u{1F600}'));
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
  assert.equal((await minta('PUT', '/api/admin', { atur }, { kue })).status, 200);
  assert.equal((await (await minta('GET', '/api/halaman')).json()).atur.donasi.status, 'buka');

  assert.equal((await minta('PUT', '/api/admin/kunci', { kunci: 'kunci-saweria-uji' }, { kue })).status, 200);
  const isiPanel = await (await minta('GET', '/api/admin', undefined, { kue })).text();
  assert.equal(JSON.parse(isiPanel).kunci, true);
  assert.ok(!isiPanel.includes('kunci-saweria-uji'));

  const d = DONASI, kirimUlang = () => kirim(d, cap(d));
  assert.equal((await kirimUlang()).status, 200);
  assert.equal((await kirimUlang()).status, 200);
  const papanKini = async () => (await (await minta('GET', '/api/halaman')).json()).papan;
  assert.deepEqual(await papanKini(), { orang: 1, total: 25000, urutan: [{ nama: 'Budi', jumlah: 25000, kali: 1 }] });

  const urus = (p) => minta('POST', '/api/admin/donatur', p, { kue });
  assert.equal((await urus({ aksi: 'hapus', id: d.id })).status, 422);
  const t = await (await urus({ aksi: 'tambah', nama: 'Pak RT', jumlah: 50000 })).json();
  assert.equal(t.papan.urutan[0].nama, 'Pak RT');
  assert.equal((await urus({ aksi: 'tambah', nama: 'A', jumlah: 'x' })).status, 422);
  assert.equal((await urus({ aksi: 'ubah', id: d.id, nama: 'Budi S' })).status, 200);
  assert.equal((await urus({ aksi: 'ubah', id: d.id, sembunyi: true })).status, 200);
  assert.deepEqual((await papanKini()).urutan.map((o) => o.nama), ['Pak RT']);
  await kirimUlang();                                    // kiriman ulang dari Saweria tidak memunculkannya lagi
  assert.equal((await papanKini()).orang, 1);
  assert.equal((await urus({ aksi: 'hapus', id: t.donasi.find((x) => x.langsung).id })).status, 200);
  assert.equal((await papanKini()).orang, 0);
  assert.equal((await urus({ aksi: 'hapus', id: 'tidak-ada' })).status, 422);
});

test('badan kiriman raksasa ditolak tanpa ditampung utuh', async () => {
  const besar = new Request('https://web.uji/api/admin/masuk', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ sandi: 'x'.repeat(200_000) }),
  });
  assert.equal(await isi(besar), null);
  const aliran = new Request('https://web.uji/api/saweria', {
    method: 'POST', body: 'x'.repeat(20_001),
  });
  assert.equal(await bacaTerbatas(aliran, 20_000), null);
  const pas = new Request('https://web.uji/api/saweria', { method: 'POST', body: '{"ok":true}' });
  assert.equal(await bacaTerbatas(pas, 20_000), '{"ok":true}');
});

test('daftar donasi panel berpaginasi, papan tetap dari semua baris', async () => {
  const kue = await masukkan();
  const awal = (await gudang.donasiPanel()).jumlahDonasi;
  const papanAwal = await gudang.papanDonasi();
  // satu donasi Saweria paling lama, lalu halaman pertama penuh donasi
  // langsung: langkah webhook di ringkasan tidak boleh mundur karenanya
  await gudang.tambah({ id: 'halaman-saweria', nama: 'Lama', jumlah: 5000, waktu: '2027-02-01T00:00:00.000Z' });
  for (let n = 0; n < 205; n++)
    await gudang.tambah({ id: `halaman-${n}`, nama: 'Halaman', jumlah: 1000, waktu: new Date(Date.UTC(2027, 1, 2) + n * 60_000).toISOString() }, true);
  await gudang.tambah({ id: 'halaman-eka-1', nama: 'Éka', jumlah: 3000, waktu: '2027-03-01T00:00:00.000Z' }, true);
  await gudang.tambah({ id: 'halaman-eka-2', nama: 'éka', jumlah: 2000, waktu: '2027-03-02T00:00:00.000Z' }, true);

  const pertama = await (await minta('GET', '/api/admin', undefined, { kue })).json();
  assert.equal(pertama.donasi.length, 200);
  assert.equal(pertama.jumlahDonasi, awal + 208);
  assert.equal(pertama.dariSaweria, true);
  assert.ok(pertama.kursorDonasi);
  assert.equal(pertama.donasi[0].id, 'halaman-eka-2');   // terbaru dulu
  assert.ok(pertama.donasi.every((d) => d.langsung));

  const kedua = await (await minta('GET', '/api/admin/donatur?kursor=' + encodeURIComponent(pertama.kursorDonasi), undefined, { kue })).json();
  assert.equal(kedua.donasi.length, awal + 8);
  assert.equal(kedua.kursorDonasi, null);
  assert.ok(kedua.donasi.some((d) => d.id === 'halaman-saweria' && !d.langsung));
  const semuaId = [...pertama.donasi, ...kedua.donasi].map((d) => d.id);
  assert.equal(new Set(semuaId).size, semuaId.length);   // tidak ada yang dobel antarhalaman

  // papan dihitung dari semua baris, bukan halaman pertama saja
  assert.equal(pertama.papan.total, papanAwal.total + 215_000);
  assert.equal(pertama.papan.orang, papanAwal.orang + 3);
  assert.deepEqual(pertama.papan.urutan[0], { nama: 'Halaman', jumlah: 205_000, kali: 205 });
  assert.ok(pertama.papan.urutan.some((o) => o.nama === 'Éka' && o.jumlah === 5000 && o.kali === 2));

  // kursor rusak ditolak, bukan membuat server galat
  for (const k of ['rusak', 'x|1', '2026-01-01|0', '2026-01-01|-1', "2026-01-01|1' OR '1'='1", '|1'])
    assert.equal((await minta('GET', '/api/admin/donatur?kursor=' + encodeURIComponent(k), undefined, { kue })).status, 422, k);

  // mengurus baris di luar halaman pertama tetap bisa; jawabannya
  // halaman pertama plus baris yang diubah, bukan semua donasi
  const ubah = await (await minta('POST', '/api/admin/donatur', { aksi: 'ubah', id: 'halaman-saweria', nama: 'Lama Sekali' }, { kue })).json();
  assert.equal(ubah.donasi.length, 200);
  assert.equal(ubah.diubah.nama, 'Lama Sekali');
  assert.equal(ubah.jumlahDonasi, awal + 208);
});
