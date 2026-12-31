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
