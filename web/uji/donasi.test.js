import test from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { catatan, papan, rapikan, sah } from '../api/_donasi.js';
import { tambah } from '../api/_gudang.js';
import { POST } from '../api/saweria.js';

const contoh = { version: '2022.01', created_at: '2027-01-02T03:04:05+00:00', id: 'a1b2c3d4-0000-4000-8000-000000000001', type: 'donation', amount_raw: 25000, cut: 1250, donator_name: 'Budi', donator_email: 'budi@example.com', message: 'mantap' };
const tanda = (d, k) => createHmac('sha256', k).update(`${d.version}${d.id}${d.amount_raw}${d.donator_name}${d.donator_email}`).digest('hex');

test('hanya kiriman bertanda tangan benar yang diterima', () => {
  assert.equal(sah(contoh, tanda(contoh, 'kunci'), 'kunci'), true);
  assert.equal(sah(contoh, tanda(contoh, 'lain'), 'kunci'), false);
  assert.equal(sah({ ...contoh, amount_raw: 9000000 }, tanda(contoh, 'kunci'), 'kunci'), false);
  assert.equal(sah({ ...contoh, donator_name: 'Orang lain' }, tanda(contoh, 'kunci'), 'kunci'), false);
  for (const t of [null, undefined, '', 'abc']) assert.equal(sah(contoh, t, 'kunci'), false);
  assert.equal(sah(contoh, tanda(contoh, 'x'), ''), false);
});

test('pintu masuk menolak tanpa kunci, tanpa tanda, dan isi rusak', async () => {
  const kirim = (isi, h = {}) => POST(new Request('http://x/api/saweria', { method: 'POST', body: isi, headers: h })).then((r) => r.status);
  delete process.env.SAWERIA_STREAM_KEY;
  assert.equal(await kirim(JSON.stringify(contoh), { 'Saweria-Callback-Signature': tanda(contoh, 'kunci') }), 503);
  process.env.SAWERIA_STREAM_KEY = 'kunci';
  assert.equal(await kirim(JSON.stringify(contoh)), 401);
  const palsu = { 'Saweria-Callback-Signature': '0'.repeat(64) };
  assert.equal(await kirim(JSON.stringify(contoh), palsu), 401);
  assert.equal(await kirim('bukan json', palsu), 400);
  assert.equal(await kirim('null', palsu), 401);
  assert.equal(await kirim('x'.repeat(20001)), 413);
  const uji = { ...contoh, id: '00000000-0000-0000-0000-000000000000' };
  assert.equal(await kirim(JSON.stringify(uji), { 'Saweria-Callback-Signature': tanda(uji, 'kunci') }), 200);
});

test('email dan pesan tidak ikut disimpan', () => {
  assert.deepEqual(catatan(contoh), { id: contoh.id, nama: 'Budi', jumlah: 25000, waktu: '2027-01-02T03:04:05.000Z' });
});

test('kiriman uji dan kiriman rusak dilewati', () => {
  assert.equal(catatan({ ...contoh, id: '00000000-0000-0000-0000-000000000000' }), null);
  assert.equal(catatan({ ...contoh, type: 'subscription' }), null);
  for (const n of [0, -5, 1.5, 'x', null, Infinity]) assert.equal(catatan({ ...contoh, amount_raw: n }), null);
});

test('nama dirapikan sebelum dipasang', () => {
  assert.equal(rapikan('  Pak   RT  '), 'Pak RT');
  assert.equal(rapikan('<b>Asep</b>'), 'bAsepb');
  for (const n of ['main di judi.com', 'https://x', '', '...', null]) assert.equal(rapikan(n), 'Seseorang');
  assert.equal([...rapikan('a'.repeat(90))].length, 24);
});

test('papan menjumlahkan nama yang sama dan mengurutkannya', () => {
  const c = (id, nama, jumlah, waktu) => ({ id, nama, jumlah, waktu });
  const p = papan([c('1', 'Budi', 10000, '2027-01-01'), c('2', 'Asep', 25000, '2027-01-03'), c('3', 'budi', 20000, '2027-01-04'), c('4', 'Cecep', 25000, '2027-01-02')]);
  assert.deepEqual(p.urutan, [{ nama: 'Budi', jumlah: 30000, kali: 2 }, { nama: 'Cecep', jumlah: 25000, kali: 1 }, { nama: 'Asep', jumlah: 25000, kali: 1 }]);
  assert.equal(p.total, 80000);
  assert.equal(p.orang, 3);
  assert.deepEqual(papan([]), { orang: 0, total: 0, urutan: [] });
});

test('empat donasi bersamaan tercatat semua, yang dikirim ulang tidak dobel', async () => {
  let isi = null, versi = 0;
  const jeda = () => new Promise((r) => setTimeout(r, Math.random() * 8));
  const buku = {
    async baca() { await jeda(); return { isi, etag: isi ? versi : null }; },
    async simpan(d, etag) { await jeda(); if ((isi ? versi : null) !== etag) return false; isi = d; versi++; return true; },
  };
  const kirim = (n) => tambah({ id: `donasi-${n}`, nama: 'A', jumlah: 1, waktu: '' }, buku);
  await Promise.all([1, 2, 3, 4].map(kirim));
  assert.equal(await kirim(2), false);
  assert.equal(isi.length, 4);
});
