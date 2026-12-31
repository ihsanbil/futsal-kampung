// Video kreator: tautan YouTube apa pun dikenali, yang bukan YouTube ditolak, dan isi dari YouTube disaring.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { BAWAAN, saring } from '../server/atur.js';
import { cariVideo, kodeVideo } from '../server/video.js';

const A = 'EQgl5OLb6js';
const jawab = (status, isi) => async () => new Response(typeof isi === 'string' ? isi : JSON.stringify(isi), { status });

test('semua bentuk tautan YouTube memberi kode yang sama', () => {
  for (const t of [`https://www.youtube.com/watch?v=${A}`, `https://www.youtube.com/watch?list=x&v=${A}&t=20s`, `https://youtu.be/${A}?si=abc`, `youtu.be/${A}`, `https://m.youtube.com/watch?v=${A}`, `https://youtube.com/shorts/${A}?feature=share`, `https://www.youtube.com/live/${A}`, `  https://www.youtube.com/embed/${A}  `]) assert.equal(kodeVideo(t), A, t);
  for (const t of ['', null, 5, 'halo', 'https://www.youtube.com/@OtakGamerz', 'https://www.youtube.com/watch', 'https://www.youtube.com/watch?v=pendek', `https://youtube.com.jahat.id/watch?v=${A}`, `https://jahat.id/?u=youtu.be/${A}`, `https://www.youtube.com/watch?v=${A}"><`, 'https://vt.tiktok.com/ZSabc/']) assert.equal(kodeVideo(t), '', String(t));
});

test('judul dan channel diambil dari YouTube, sebab gagalnya dijelaskan', async () => {
  let diminta = '';
  const r = await cariVideo(`https://youtu.be/${A}`, async (u) => { diminta = u; return Response.json({ title: 'Main Futsal 27', author_name: 'OtakGamerz', author_url: 'https://www.youtube.com/@OtakGamerz' }); });
  assert.deepEqual(r.video, { id: A, judul: 'Main Futsal 27', channel: 'OtakGamerz', tautan: 'https://www.youtube.com/@OtakGamerz' });
  assert.match(diminta, /^https:\/\/www\.youtube\.com\/oembed\?/);
  assert.match((await cariVideo('https://contoh.id/x', () => assert.fail('jangan bertanya ke luar'))).salah, /bukan tautan/);
  assert.match((await cariVideo(`youtu.be/${A}`, jawab(401, 'Unauthorized'))).salah, /privat/);
  assert.match((await cariVideo(`youtu.be/${A}`, jawab(404, 'Not Found'))).salah, /tidak ditemukan/);
  for (const f of [jawab(500, 'x'), jawab(200, 'bukan json'), jawab(200, {}), async () => { throw new Error('putus'); }]) assert.match((await cariVideo(`youtu.be/${A}`, f)).salah, /tidak menjawab/);
});

test('daftar yang disimpan disaring: kode sah, tidak kembar, paling banyak 12, tautan hanya ke YouTube', () => {
  const v = (id, lain) => ({ id, judul: 'Judul', channel: 'Nama', tautan: 'https://www.youtube.com/@nama', ...lain });
  const k = (n) => `video-${String(n).padStart(5, '0')}`;
  assert.deepEqual(saring({ kreator: [v(A), v(A), v('salah'), v(k(1), { judul: '' }), v(k(2), { tautan: 'javascript:alert(1)' }), null, 'x'] }).atur.kreator, [v(A), v(k(2), { tautan: '' })]);
  assert.equal(saring({ kreator: Array.from({ length: 30 }, (_, i) => v(k(i))) }).atur.kreator.length, 12);
  assert.deepEqual(saring({ kreator: [] }).atur.kreator, []);
  assert.deepEqual(saring({ bagian: {} }).atur.kreator, BAWAAN.kreator, 'setelan lama tanpa daftar memakai bawaan, utuh sesudah disaring');
  for (const x of BAWAAN.kreator) assert.equal(kodeVideo(`https://youtu.be/${x.id}`), x.id);
});

test('halaman hanya membuka pintu ke YouTube, dan pemutarnya baru dimuat sesudah ditekan', () => {
  const baca = (f) => readFileSync(new URL('../' + f, import.meta.url), 'utf8');
  const kepala = baca('_headers');
  assert.equal(kepala.match(/frame-src 'self' https:\/\/www\.youtube-nocookie\.com;/g).length, 2);
  const h = baca('index.html');
  assert.match(h, /id="kreator" data-bagian="kreator"[^>]* hidden>/);
  assert.doesNotMatch(h, /<iframe|ytimg/);
  assert.match(baca('kreator.js'), /b\.onclick = \(\) => putar\(v\)/);
  assert.match(baca('.assetsignore'), /^!\/kreator\.js$/m);
});

// --- pencari otomatis
import { BASI, gabungVideo, telusuri, tentangKita } from '../server/video.js';
const isi = (id, title, lain = {}) => ({ id, snippet: { title, description: '', channelId: 'UCkreator', channelTitle: 'Kreator', publishedAt: '2026-12-28T00:00:00Z', ...lain.snippet }, statistics: { viewCount: '1200' }, status: { embeddable: true, privacyStatus: 'public', ...lain.status } });

test('hanya video tentang game kita yang lolos', () => {
  const v = (title, description = '', lain = {}) => tentangKita(isi(A, title, { snippet: { description, ...lain } }));
  for (const x of BAWAAN.kreator) assert.ok(v(x.judul, 'Unduh di https://haqstudio.my.id'), x.judul);
  assert.ok(v('KEREN❗GAME FUTSAL 27 ANDROID OFFLINE GAMEPLAY'));
  assert.ok(v('𝐅𝐔𝐓𝐒𝐀𝐋 𝟐𝟕 𝐀𝐍𝐃𝐑𝐎𝐈𝐃'), 'huruf hias tetap terbaca');
  assert.ok(v('Game futsal karya anak bangsa', 'Buatan Bilhaqtech'));
  for (const [j, d] of [['FUTSAL 27 VS BUCIL FA U 17', 'Live streaming Eight Bola'], ['FUTSAL 27 MOD APK UNLIMITED COIN', 'haqstudio.my.id'], ['Futsal 27 Android', 'link mod apk di komentar'], ['FC BIH - KØBENHAVN FUTSAL- 27/09/2025', ''], ['Top 10 Game Futsal Offline Android 2025', '']]) assert.equal(v(j, d), false, j);
  assert.equal(v('FUTSAL 27 Android', '', { channelId: 'UCJrKh_hZ2CrwQS8fNku3Rdw' }), false, 'channel sendiri bukan kreator lain');
  assert.equal(tentangKita(isi(A, 'FUTSAL 27 Android', { status: { embeddable: false } })), false);
});

test('pencarian memakai kunci di kepala permintaan, membuang yang tertutup, dan menjelaskan kunci yang salah', async () => {
  const minta = [];
  const ambil = async (u, p) => { minta.push([u, p.headers]); return Response.json({ items: u.includes('/search?') ? [{ id: { videoId: A } }, { id: { videoId: 'baruuuuuuu1' } }] : [isi(A, 'Futsal 27 android'), isi('baruuuuuuu1', 'Lomba futsal RT'), isi('tertutup111', 'Futsal 27 android', { status: { privacyStatus: 'private' } })] }); };
  const { video } = await telusuri('kunci-rahasia', ['tertutup111', A], ambil);
  assert.deepEqual(video.map((v) => [v.id, v.cocok, v.tonton]), [[A, true, 1200], ['baruuuuuuu1', false, 1200]]);
  assert.equal(minta.length, 2);
  for (const [u, k] of minta) { assert.doesNotMatch(u, /rahasia/); assert.equal(k['X-Goog-Api-Key'], 'kunci-rahasia'); }
  assert.equal(new URL(minta[1][0]).searchParams.get('id').split(',').length, 3, 'tidak menanyakan video yang sama dua kali');
  const gagal = (reason, status = 400) => async () => Response.json({ error: { details: [{ reason }] } }, { status });
  assert.match((await telusuri('x', [], gagal('API_KEY_INVALID'))).salah, /Kuncinya salah/);
  assert.match((await telusuri('x', [], gagal('SERVICE_DISABLED', 403))).salah, /belum diaktifkan/);
  assert.match((await telusuri('x', [], async () => { throw new Error('putus'); })).salah, /tidak menjawab/);
});

test('daftar tampil: pilihan dulu, temuan terbaru sesudahnya, yang disembunyikan atau hilang tidak ikut', () => {
  const t = (id, tayang, cocok = true) => ({ id, judul: id, channel: 'K', tautan: '', tonton: 5, tayang, cocok });
  const p = { id: 'pilihan0001', judul: 'P', channel: 'K', tautan: '' }, hilang = { ...p, id: 'hilang00001' }, kini = Date.now();
  const temuan = { dicek: kini, tolak: ['ditolak0001'], video: [t('pilihan0001', '2026-12-01'), t('lama0000001', '2026-12-20'), t('baru0000001', '2026-12-30'), t('ditolak0001', '2026-12-31'), t('lain0000001', '2026-12-31', false)] };
  assert.deepEqual(gabungVideo([p, hilang], temuan, true, kini).map((v) => v.id), ['pilihan0001', 'baru0000001', 'lama0000001']);
  assert.deepEqual(gabungVideo([p, hilang], temuan, false, kini), [{ ...p, tonton: 5 }]);
  assert.deepEqual(gabungVideo([p, hilang], { dicek: 0, video: [], tolak: [] }, true, kini), [p, hilang], 'belum pernah mencari');
  assert.deepEqual(gabungVideo([p], { ...temuan, dicek: kini - BASI - 1 }, true, kini), [p], 'data lebih dari 30 hari tidak dipakai');
  assert.equal(gabungVideo([], { dicek: kini, tolak: [], video: Array.from({ length: 40 }, (_, i) => t(`video-${String(i).padStart(5, '0')}`, '2026-12-30')) }, true, kini).length, 12);
});
