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
    return new Response(JSON.stringify({ ok: true, pemainOnline: 2, akunTerdaftar: 3,
      leaderboard: { mobile: [{ nama: 'A' }], pc: [] },
      musim: { nama: 'Musim Uji', mulai: 1796058000000, selesai: 1798736400000,
        hadiah: [{ tingkat: 'Gang', koin: 500 }] },
      turnamen: [], event: [], riwayat: [], misi: [] }), { status: 200 });
  };
  const r = await kendaliGame(req('/game/overview'),
    { GAME_ADMIN_TOKEN: 't'.repeat(40) }, '/game/overview', palsu);
  assert.equal(r.status, 200);
  assert.equal(lihat.url, 'https://futsal-kampung.go.altare.global/v1/admin/game/overview');
  assert.equal(lihat.pilihan.headers.authorization, 'Bearer ' + 't'.repeat(40));
  const d = await r.json();
  assert.equal(d.online, 2);
  assert.equal(d.akun, 3);
  assert.deepEqual(d.papanMobile, [{ nama: 'A' }]);
  assert.deepEqual(d.papanPc, []);
  assert.equal(d.musim.hadiah.Gang, 500);
  assert.match(d.musim.mulai, /^\d{4}-\d{2}-\d{2}$/);
  assert.doesNotMatch(JSON.stringify(d), /t{20}/);
});

test('jalur game di luar daftar ditolak', async () => {
  const r = await kendaliGame(req('/game/hapus-semua', {}),
    { GAME_ADMIN_TOKEN: 't'.repeat(40) }, '/game/hapus-semua');
  assert.equal(r.status, 404);
});

import { banding, saring, updateRilis } from '../server/atur.js';
import { TEST, WAJIB } from '../server/unduhan.js';
test('setelan update panel tersaring aman', () => {
  const { atur } = saring({ update: { terbaru: '1.0.10-test', minimum: '1.0.9-test',
    android: 'https://haqstudio.my.id/unduh', pc: 'javascript:jahat', catatan: 'Menu baru' } });
  assert.equal(atur.update.terbaru, '1.0.10-test');
  assert.equal(atur.update.minimum, '1.0.9-test');
  assert.equal(atur.update.pc, '');
});

test('isian update milik rilis lama diganti rilis sekarang, isian baru dihormati', () => {
  const rilis = { terbaru: '1.1.7', minimum: '1.1.7', catatan: 'Baru' };
  const lama = { terbaru: '1.1.3', minimum: '1.1.3', android: 'https://contoh.uji/1.1.3.apk', pc: 'https://contoh.uji/1.1.3.zip', catatan: 'Lama' };
  assert.deepEqual(updateRilis(lama, rilis), { terbaru: '1.1.7', minimum: '1.1.7', android: '', pc: '', catatan: 'Baru' });
  assert.equal(updateRilis({ terbaru: '', minimum: '' }, rilis).minimum, '1.1.7');
  const baru = { terbaru: '1.1.7', minimum: '1.1.5', android: '', pc: '', catatan: 'Tulisan pemilik' };
  assert.equal(updateRilis(baru, rilis), baru);
  assert.ok(banding('1.1.10', '1.1.9') > 0 && banding('1.2', '1.1.9') > 0 && banding('1.1.7-test', '1.1.7') === 0);
  assert.ok(banding(WAJIB, TEST) <= 0, 'versi wajib lebih baru dari yang bisa diunduh: semua pemain terkunci');
});

test('hadiah ke username tidak terdaftar ditolak dengan pesan jelas', async () => {
  const palsu = async () => new Response(JSON.stringify({ error: 'pemain_tidak_ditemukan' }), { status: 404 });
  const r = await kendaliGame(req('/game/reward', { username: 'tidak_ada', judul: 'Uji', koin: 1 }),
    { GAME_ADMIN_TOKEN: 't'.repeat(40) }, '/game/reward', palsu);
  assert.equal(r.status, 404);
  assert.match((await r.json()).pesan, /tidak terdaftar.*Hadiah tidak dikirim/);
});

test('laporan chat panel memakai nama pelapor dan terlapor yang benar', async () => {
  const palsu = async () => new Response(JSON.stringify({ reports: [{
    usernamePelapor: 'pelapor_uji', usernameTerlapor: 'terlapor_uji', teks: 'uji',
    ruang: 'global', waktuLapor: 123, dibisuSampai: 456 }] }), { status: 200 });
  const r = await kendaliGame(req('/game/reports'), { GAME_ADMIN_TOKEN: 't'.repeat(40) }, '/game/reports', palsu);
  const d = await r.json();
  assert.equal(d.laporan[0].pelapor, 'pelapor_uji');
  assert.equal(d.laporan[0].terlapor, 'terlapor_uji');
  assert.equal(d.laporan[0].waktu, 123);
  assert.equal(d.laporan[0].dibisuSampai, 456);
});
