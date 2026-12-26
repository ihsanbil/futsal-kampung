import assert from 'node:assert/strict';
import test from 'node:test';
import { kendaliGame } from '../server/game.js';

const req = (jalan, isi) => new Request('https://x/api/admin' + jalan, {
  method: isi ? 'POST' : 'GET',
  headers: isi ? { 'content-type': 'application/json' } : {},
  body: isi ? JSON.stringify(isi) : undefined,
});

test('panel game tanpa token secret jujur belum tersambung', async () => {
  const r = await kendaliGame(req('/game/overview'), {}, '/game/overview');
  assert.equal(r.status, 503);
  assert.match((await r.json()).pesan, /GAME_ADMIN_TOKEN/);
});

test('panel game meneruskan token hanya ke server game', async () => {
  let lihat;
  const palsu = async (url, pilihan) => {
    lihat = { url, pilihan };
    return new Response(JSON.stringify({ ok: true, online: 2, akun: 3 }), { status: 200 });
  };
  const r = await kendaliGame(req('/game/overview'),
    { GAME_ADMIN_TOKEN: 't'.repeat(40) }, '/game/overview', palsu);
  assert.equal(r.status, 200);
  assert.equal(lihat.url, 'https://futsal-kampung.go.altare.global/v1/admin/game/overview');
  assert.equal(lihat.pilihan.headers.authorization, 'Bearer ' + 't'.repeat(40));
  assert.doesNotMatch(JSON.stringify(await r.json()), /t{20}/);
});

test('jalur game di luar daftar ditolak', async () => {
  const r = await kendaliGame(req('/game/hapus-semua', {}),
    { GAME_ADMIN_TOKEN: 't'.repeat(40) }, '/game/hapus-semua');
  assert.equal(r.status, 404);
});

import { saring } from '../server/atur.js';
test('setelan update panel tersaring aman', () => {
  const { atur } = saring({ update: { terbaru: '1.0.10-test', minimum: '1.0.9-test',
    android: 'https://haqstudio.my.id/unduh', pc: 'javascript:jahat', catatan: 'Menu baru' } });
  assert.equal(atur.update.terbaru, '1.0.10-test');
  assert.equal(atur.update.minimum, '1.0.9-test');
  assert.equal(atur.update.pc, '');
});
