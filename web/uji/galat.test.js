// Galat gudang digolongkan tanpa membocorkan isi pesannya.
import test from 'node:test';
import assert from 'node:assert/strict';
import { golongan } from '../server/galat.js';

test('galat gudang digolongkan, isi pesannya tidak ikut keluar', () => {
  for (const [pesan, hasil] of [
    ['Exceeded allowed rows read in Durable Objects free tier.', 'jatah rows read'],
    ['Exceeded allowed volume of requests in Durable Objects free tier.', 'jatah volume of requests'],
    ['no such column: rahasia: SQLITE_ERROR', 'no such column SQLITE_ERROR'],
    ['internal error; reference = abc123', 'internal error; reference = abc123'],
    ['Durable Object reset because its code was updated.', 'reset because'],
    ['kunci-rahasia-donasi rusak', 'TypeError'],
  ]) assert.equal(golongan(new TypeError(pesan)), hasil);
  assert.equal(golongan(null), 'lain');
});
