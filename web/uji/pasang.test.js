import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { ambilHook, JEDA, LAMA, urusServer } from '../server/pasang.js';

const HOOK = 'https://console.altare.gg/api/deploy-hooks/app_12-ab/rahasia_Sekali-123';
const req = (isi) => new Request('https://x/api/admin/server', isi ? { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(isi) } : {});
const gudangUji = (hook = '', diminta = 0) => ({ h: hook, d: diminta,
  hook() { return this.h; }, simpanHook(v) { this.h = v; }, pasangTerakhir() { return this.d; },
  mintaPasang(kini, jeda) { if (kini - this.d < jeda) return false; this.d = kini; return true; }, batalPasang() { this.d = 0; } });
/** Server game tiruan (healthz) dan Altare tiruan; semua panggilan dicatat. */
const dunia = ({ mulai, mati = false, altare = 200 } = {}) => {
  const lewat = [];
  return { lewat, ambil: async (url, o = {}) => {
    lewat.push(`${o.method ?? 'GET'} ${url}`);
    if (url.endsWith('/healthz')) { if (mati) throw new Error('putus'); return Response.json({ ok: true, mulai }); }
    if (!altare) throw new Error('lama');
    return new Response('{}', { status: altare });
  } };
};

test('hook: alamatnya saja atau perintah curl diterima, alamat lain ditolak', () => {
  for (const v of [HOOK, ` ${HOOK}/ `, `curl -X POST "${HOOK}"`, `curl -X POST '${HOOK}'`]) assert.equal(ambilHook(v), HOOK, v);
  for (const v of ['', null, 5, 'https://jahat.example/api/deploy-hooks/a/rahasia123', 'http://console.altare.gg/api/deploy-hooks/a/rahasia123', 'https://console.altare.gg.jahat.example/api/deploy-hooks/a/rahasia123',
    'https://console.altare.gg/api/deploy-hooks/a', 'https://console.altare.gg/api/lain/a/rahasia123', `${HOOK}?x=1`, `${HOOK}/../../x`, 'https://a@console.altare.gg/api/deploy-hooks/a/rahasia123', `https://jahat.example/?${HOOK}`]) assert.equal(ambilHook(v), '', String(v));
});

test('hook disimpan dan tidak pernah dikirim balik', async () => {
  const g = gudangUji(), w = dunia({ mulai: 5 });
  assert.equal((await (await urusServer(req(), {}, g, w.ambil)).json()).siap, false);
  assert.equal((await urusServer(req({ aksi: 'hook', hook: 'https://jahat.example' }), {}, g, w.ambil)).status, 422);
  assert.equal(g.h, '');
  const r = await urusServer(req({ aksi: 'hook', hook: HOOK }), {}, g, w.ambil), t = await r.text();
  assert.equal(r.status, 200);
  assert.equal(g.h, HOOK);
  assert.equal(JSON.parse(t).siap, true);
  assert.doesNotMatch(t, /rahasia|deploy-hooks/);
  assert.ok(w.lewat.every((x) => x.startsWith('GET ')), 'menyimpan hook tidak memasang apa-apa');
});

test('Redeploy memanggil hook sekali, lalu menunggu server yang lebih baru', async () => {
  const g = gudangUji(HOOK), lama = Date.now() - 9e6;
  let w = dunia({ mulai: lama });
  let d = await (await urusServer(req({ aksi: 'pasang' }), {}, g, w.ambil)).json();
  assert.deepEqual(w.lewat.filter((x) => x.startsWith('POST')), ['POST ' + HOOK]);
  assert.equal(d.sedang, true);
  w = dunia({ mulai: lama });
  const lagi = await urusServer(req({ aksi: 'pasang' }), {}, g, w.ambil);
  assert.equal(lagi.status, 429, 'klik ganda tidak memasang dua kali');
  assert.deepEqual(w.lewat, []);
  d = await (await urusServer(req(), {}, g, dunia({ mati: true }).ambil)).json();
  assert.deepEqual([d.jalan, d.sedang], [false, true], 'mati sebentar saat pergantian bukan gagal');
  d = await (await urusServer(req(), {}, g, dunia({ mulai: Date.now() + 1 }).ambil)).json();
  assert.deepEqual([d.jalan, d.sedang, d.macet], [true, false, false]);
});

test('server lama yang belum mengirim waktu menyala tetap bisa di-Redeploy', async () => {
  const g = gudangUji(HOOK);
  const d = await (await urusServer(req({ aksi: 'pasang' }), {}, g, dunia({}).ambil)).json();
  assert.deepEqual([d.jalan, d.mulai, d.sedang], [true, 0, true]);
});

test('Redeploy yang tidak selesai dalam lima belas menit dikatakan apa adanya', async () => {
  const d = await (await urusServer(req(), {}, gudangUji(HOOK, Date.now() - LAMA - 1), dunia({ mulai: 5 }).ambil)).json();
  assert.deepEqual([d.sedang, d.macet], [false, true]);
});

test('Altare menolak: jelas sebabnya dan boleh langsung dicoba lagi; Altare diam: ditunggu dulu', async () => {
  for (const [altare, kata] of [[404, /tidak mengenal/], [500, /kode 500/], [302, /kode 302/]]) {
    const g = gudangUji(HOOK), r = await urusServer(req({ aksi: 'pasang' }), {}, g, dunia({ mulai: 5, altare }).ambil), t = await r.text();
    assert.equal(r.status, 502); assert.match(t, kata); assert.doesNotMatch(t, /rahasia/); assert.equal(g.d, 0);
  }
  const g = gudangUji(HOOK), r = await urusServer(req({ aksi: 'pasang' }), {}, g, dunia({ mulai: 5, altare: 0 }).ambil);
  assert.match((await r.json()).pesan, /tidak menjawab/);
  assert.ok(Date.now() - g.d < JEDA);
});

test('tanpa hook tidak ada yang dipanggil, dan jalurnya berkunci', async () => {
  const w = dunia({ mulai: 5 });
  assert.equal((await urusServer(req({ aksi: 'pasang' }), {}, gudangUji(), w.ambil)).status, 422);
  assert.deepEqual(w.lewat, []);
  const pintu = readFileSync(new URL('../server/index.js', import.meta.url), 'utf8'), dijaga = pintu.slice(pintu.indexOf('const DIJAGA'));
  for (const r of ["'GET /api/admin/server'", "'POST /api/admin/server'"]) assert.ok(dijaga.includes(r) && pintu.split(r).length === 2, r);
});
