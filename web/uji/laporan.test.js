// Laporan kelancaran dari game: aturannya, lalu kirim, batas, panel, dan hapus di mesin Cloudflare yang asli.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';
import { createTestHarness } from 'wrangler';
import { perHp, periksaLaporan, SEORANG_SEHARI } from '../server/laporan.js';

const SANDI = 'sandi-untuk-uji-saja', RUMAH = 'https://web.uji';
const server = createTestHarness({ root: fileURLToPath(new URL('..', import.meta.url)), workers: [{ configPath: 'wrangler.jsonc', vars: { ADMIN_SANDI: SANDI } }] });
let urut = 0;
before(() => server.listen());
after(() => server.close());
const minta = (cara, jalan, isi, { kue, asal, ip = `10.9.0.${++urut}` } = {}) => server.fetch(RUMAH + jalan, {
  method: cara, body: isi === undefined ? undefined : JSON.stringify(isi),
  headers: { 'cf-connecting-ip': ip, 'content-type': 'application/json', ...(asal ? { origin: asal } : {}), ...(kue ? { cookie: kue } : {}) },
});
const contoh = (lain = {}) => ({ versi: '1.3.1', hp: 'samsung SM-A057F', os: 'Android 14', gpu: 'Adreno 610', ram: 3.64, layar: '1600x720', mutu: 0, batas: 60, tangga: 3, laga: { fps: 31.4, berat: 22, detik: 240 }, catatan: 'ngelag pas hujan', ...lain });

test('laporan dirapikan, angka aneh dijepit, dan yang kosong ditolak', () => {
  const { laporan } = periksaLaporan(contoh({ ram: 3.6449, laga: { fps: 9999, berat: -5, detik: 60 }, jelajah: { fps: 20, berat: 9, detik: 5 }, email: 'a@b.c', layar: '<b>' }));
  assert.deepEqual([laporan.ram, laporan.laga, laporan.jelajah, laporan.layar], [3.6, { fps: 240, berat: 0, detik: 60 }, null, '']);
  assert.equal('email' in laporan, false);
  assert.equal(periksaLaporan(contoh({ catatan: 'a\u202eb\n' + 'x'.repeat(900) })).laporan.catatan.length, 300);
  for (const d of [null, {}, contoh({ versi: 'x' }), contoh({ hp: '' }), contoh({ laga: null, catatan: ' ' }), contoh({ laga: { fps: 'NaN', detik: 3 }, catatan: 5 })]) assert.ok(periksaLaporan(d).salah);
});

test('ringkasan per tipe HP memakai nilai tengah, yang paling berat di atas', () => {
  const l = (hp, f) => periksaLaporan(contoh({ hp, laga: { fps: f, berat: 1, detik: 60 } })).laporan;
  assert.deepEqual(perHp([l('B', 58), l('A', 20), l('a', 30), l('A', 25)]).map((x) => [x.hp, x.kali, x.laga]), [['A', 3, 25], ['B', 1, 58]]);
});

test('kirim dari game, tampil hanya di panel, bisa dihapus, dan dibatasi per alamat', async () => {
  for (let i = 0; i < SEORANG_SEHARI; i++) assert.equal((await minta('POST', '/api/laporan', contoh(), { ip: '10.8.0.1' })).status, 201);
  assert.equal((await minta('POST', '/api/laporan', contoh(), { ip: '10.8.0.1' })).status, 429);
  assert.equal((await minta('POST', '/api/laporan', contoh({ hp: 'POCO C65' }), { ip: '10.8.0.2' })).status, 201);
  assert.equal((await minta('POST', '/api/laporan', {})).status, 422);
  for (const j of ['/api/laporan', '/api/admin/laporan']) assert.ok([401, 404].includes((await minta('GET', j)).status));
  assert.equal(JSON.stringify(await (await minta('GET', '/api/kabar')).json()).includes('POCO'), false);

  const kue = (await minta('POST', '/api/admin/masuk', { sandi: SANDI }, { asal: RUMAH })).headers.get('set-cookie').split(';')[0];
  const p = await (await minta('GET', '/api/admin/laporan', undefined, { kue })).json();
  assert.deepEqual([p.laporan.length, p.laporan[0].hp, p.perHp.length], [SEORANG_SEHARI + 1, 'POCO C65', 2]);
  assert.equal(JSON.stringify(p).includes('alamat'), false);
  assert.equal((await minta('POST', '/api/admin/laporan', { aksi: 'hapus', id: p.laporan[0].id }, { kue })).status, 403);
  const h = await (await minta('POST', '/api/admin/laporan', { aksi: 'hapus', id: p.laporan[0].id }, { kue, asal: RUMAH })).json();
  assert.equal(h.laporan.length, SEORANG_SEHARI);
  assert.equal((await minta('POST', '/api/admin/laporan', { aksi: 'hapus', id: p.laporan[0].id }, { kue, asal: RUMAH })).status, 422);
});
