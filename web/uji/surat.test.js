// Email kabar ke pemain: jembatan panel dan halaman berhenti.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { kendaliGame } from '../server/game.js';
import { pemain } from '../server/pemain.js';
import { readFile } from 'node:fs/promises';

const env = { GAME_ADMIN_TOKEN: 't'.repeat(40) };
const req = (jalan, badan) => new Request('https://haqstudio.my.id' + jalan, { method: badan ? 'POST' : 'GET',
  headers: { 'content-type': 'application/json', origin: 'https://haqstudio.my.id', 'sec-fetch-site': 'same-origin' }, body: badan && JSON.stringify(badan) });

test('panel membaca dan memerintah kiriman email lewat server game', async () => {
  const lewat = [], palsu = async (u, o) => { lewat.push([o.method, new URL(u).pathname, o.headers.authorization, o.body]); return Response.json({ ok: true, penerima: 7 }); };
  assert.equal((await (await kendaliGame(req('/game/surat'), env, '/game/surat', palsu)).json()).penerima, 7);
  await kendaliGame(req('/game/surat', { aksi: 'berhenti' }), env, '/game/surat', palsu);
  assert.deepEqual(lewat, [['GET', '/v1/admin/game/surat', 'Bearer ' + env.GAME_ADMIN_TOKEN, undefined], ['POST', '/v1/admin/game/surat', 'Bearer ' + env.GAME_ADMIN_TOKEN, '{"aksi":"berhenti"}']]);
  const r = await kendaliGame(req('/game/surat', { aksi: 'mulai' }), env, '/game/surat', async () => Response.json({ error: 'surat_masih_jalan' }, { status: 409 }));
  assert.match((await r.json()).pesan, /belum selesai dikirim/);
});

test('tautan berhenti jalan tanpa masuk akun, hanya dari halaman sendiri', async () => {
  const jalan = '/api/pemain/berhenti', kunci = 'a'.repeat(32);
  const coba = (status, r = req(jalan, { kunci })) => pemain(r, jalan, async (u, o) => { assert.equal(new URL(u).pathname, '/v1/kabar/berhenti'); assert.equal(JSON.parse(o.body).kunci, kunci); return Response.json({}, { status }); });
  for (const [dari, jadi] of [[200, 200], [404, 404], [500, 502]]) assert.equal((await coba(dari)).status, jadi);
  const luar = new Request('https://haqstudio.my.id' + jalan, { method: 'POST', headers: { 'content-type': 'application/json', origin: 'https://contoh.uji' }, body: '{}' });
  assert.equal((await coba(200, luar)).status, 403);
});

test('kotak email: diteruskan ke server game, galatnya berbahasa manusia, dan isi email tidak bisa menjalankan skrip', async () => {
  const lewat = [], palsu = async (u, o) => { lewat.push([o.method, new URL(u).pathname, o.body]); return Response.json({ ok: true, surat: [] }); };
  await kendaliGame(req('/game/kotak', { aksi: 'daftar' }), env, '/game/kotak', palsu);
  assert.deepEqual(lewat, [['POST', '/v1/admin/game/kotak', '{"aksi":"daftar"}']]);
  assert.equal((await kendaliGame(req('/game/kotak'), env, '/game/kotak', palsu)).status, 404);
  const r = await kendaliGame(req('/game/kotak', { aksi: 'kirim' }), env, '/game/kotak', async () => Response.json({ error: 'email_ragu' }, { status: 502 }));
  assert.match((await r.json()).pesan, /Belum pasti terkirim/);
  const panel = await readFile(new URL('../admin/panel.js', import.meta.url), 'utf8'), kepala = await readFile(new URL('../_headers', import.meta.url), 'utf8');
  const sandbox = panel.match(/id="em-bingkai"[^>]*sandbox="([^"]*)"/)[1].split(' ');
  assert.ok(!sandbox.some((x) => /scripts|forms|top-navigation/.test(x)));
  assert.match(kepala.split('/admin/*')[1].split('\n\n')[0], /default-src 'none'; script-src 'self';.*img-src 'self' data: https:\/\/i\.ytimg\.com https:\/\/mail\.haqstudio\.my\.id;/);
});
