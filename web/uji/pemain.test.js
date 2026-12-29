import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pemain } from '../server/pemain.js';

const req = (jalan, { method = 'POST', badan, kue, kepala = {} } = {}) => new Request('https://haqstudio.my.id' + jalan, {
  method,
  headers: { 'content-type': 'application/json', origin: 'https://haqstudio.my.id',
    'sec-fetch-site': 'same-origin', ...(kue ? { cookie: kue } : {}), ...kepala },
  body: badan ? JSON.stringify(badan) : undefined,
});
const token = 'a'.repeat(43);
const palsu = (peta) => async (url, opts = {}) => {
  const jalan = new URL(url).pathname + new URL(url).search;
  const hasil = peta[jalan] || peta[new URL(url).pathname];
  assert.ok(hasil, 'panggilan tak terduga ' + jalan);
  if (hasil.periksa) hasil.periksa(opts);
  return Response.json(hasil.d, { status: hasil.status || 200 });
};

test('masuk: token jadi kue HttpOnly, tidak ada di badan jawaban', async () => {
  const fetchFn = palsu({ '/v1/auth/login': {
    d: { username: 'Budi', sessionToken: token, platform: 'pc', expiresAt: Date.now() + 86400000 },
    periksa: (o) => assert.equal(JSON.parse(o.body).platform, 'pc'),
  } });
  const r = await pemain(req('/api/pemain/masuk', { badan: { username: 'Budi', pin: '123456' } }),
    '/api/pemain/masuk', fetchFn);
  assert.equal(r.status, 200);
  const d = await r.json();
  assert.equal(d.username, 'Budi');
  assert.ok(!JSON.stringify(d).includes(token));
  const kue = r.headers.get('set-cookie');
  assert.match(kue, /__Host-pemain=/);
  assert.match(kue, /HttpOnly/); assert.match(kue, /Secure/); assert.match(kue, /SameSite=Lax/);
});

test('galat masuk diterjemahkan ramah, tanpa membocorkan sebab', async () => {
  const fetchFn = palsu({ '/v1/auth/login': { status: 401, d: { error: 'username_atau_pin_salah' } } });
  const r = await pemain(req('/api/pemain/masuk', { badan: { username: 'X', pin: '1' } }),
    '/api/pemain/masuk', fetchFn);
  assert.equal(r.status, 401);
  assert.match((await r.json()).pesan, /Username atau PIN salah/);
});

test('profil gabungan ranked HP PC, email tidak ikut', async () => {
  const papan = (poin) => ({ d: { ok: true, saya: { poin, tingkat: 'Kampung', menang: 2, kalah: 1, seri: 0, peringkat: 3 } } });
  const fetchFn = palsu({
    '/v1/me': { d: { username: 'Budi', emailVerified: true, platform: 'pc', createdAt: 1 },
      periksa: (o) => assert.equal(o.headers.authorization, 'Bearer ' + token) },
    '/v1/me/stats': { d: { statistik: { lagaOnline: 3, gol: 5, menang: 2, kalah: 1, seri: 0 } } },
    '/v1/ranked/leaderboard?platform=mobile': papan(1025),
    '/v1/ranked/leaderboard?platform=pc': papan(1000),
    '/v1/history': { d: { riwayat: [{ lawan: 'Ani', hasil: 'menang', skorSaya: 3, skorLawan: 1 }] } },
    '/v1/rewards': { d: { hadiah: [{ id: 'h1', judul: 'Uji', koin: 10, diambil: false }], belumDiambil: 1 } },
  });
  const r = await pemain(req('/api/pemain/saya', { method: 'GET', kue: '__Host-pemain=' + token }),
    '/api/pemain/saya', fetchFn);
  assert.equal(r.status, 200);
  const d = await r.json();
  assert.equal(d.ranked.mobile.poin, 1025);
  assert.equal(d.ranked.pc.poin, 1000);
  assert.equal(d.belumDiambil, 1);
  assert.ok(!('email' in d));
});

test('tanpa kue profil ditolak, POST dari asal lain ditolak', async () => {
  const r = await pemain(req('/api/pemain/saya', { method: 'GET' }), '/api/pemain/saya', palsu({}));
  assert.equal(r.status, 401);
  const jahat = new Request('https://haqstudio.my.id/api/pemain/masuk', {
    method: 'POST', headers: { 'content-type': 'application/json', origin: 'https://jahat.example' },
    body: '{}',
  });
  assert.equal((await pemain(jahat, '/api/pemain/masuk', palsu({}))).status, 403);
});

test('hapus akun membersihkan kue', async () => {
  const fetchFn = palsu({ '/v1/account/delete': { d: { ok: true } } });
  const r = await pemain(req('/api/pemain/hapus', { badan: { pin: '123456' }, kue: '__Host-pemain=' + token }),
    '/api/pemain/hapus', fetchFn);
  assert.equal(r.status, 200);
  assert.match(r.headers.get('set-cookie'), /Max-Age=0/);
});

test('masuk lewat HP tercatat mobile, lewat PC tercatat pc, di semua pintu masuk', async () => {
  const HP = 'Mozilla/5.0 (Linux; Android 14; SM-A155F) AppleWebKit/537.36 Chrome/126.0 Mobile Safari/537.36';
  const IPHONE = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 Version/17.5 Mobile/15E148 Safari/604.1';
  const TABLET = 'Mozilla/5.0 (Linux; Android 13; SM-X710) AppleWebKit/537.36 Chrome/126.0 Safari/537.36';
  const PC = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/126.0 Safari/537.36';
  const pintu = [
    ['/api/pemain/masuk', '/v1/auth/login', { username: 'Budi', pin: '123456' }],
    ['/api/pemain/verifikasi', '/v1/auth/verify', { username: 'Budi', code: '123456' }],
    ['/api/pemain/atur-ulang', '/v1/auth/reset', { email: 'budi@example.com', code: '123456', newPin: '654321' }],
  ];
  for (const [jalan, ke, badan] of pintu) {
    for (const [ua, harap, kepala] of [
      [HP, 'mobile', {}], [IPHONE, 'mobile', {}], [PC, 'pc', {}],
      [TABLET, 'mobile', { 'sec-ch-ua-mobile': '?0' }],   // tablet Android: ?0 tapi tetap HP
      [PC, 'mobile', { 'sec-ch-ua-mobile': '?1' }],
    ]) {
      let terkirim;
      const fetchFn = palsu({ [ke]: {
        d: { username: 'Budi', sessionToken: token, expiresAt: Date.now() + 86400000 },
        periksa: (o) => { terkirim = JSON.parse(o.body).platform; },
      } });
      const r = await pemain(req(jalan, { badan, kepala: { 'user-agent': ua, ...kepala } }), jalan, fetchFn);
      assert.equal(r.status, 200, jalan);
      assert.equal(terkirim, harap, `${jalan} ${ua.slice(13, 40)}`);
      assert.equal((await r.json()).platform, harap, `${jalan} jawaban`);
    }
  }
});

test('keluar: server game gagal menutup sesi tidak mengaku keluar, kue tidak dibuang', async () => {
  const gagal = palsu({ '/v1/auth/logout': { status: 500, d: { error: 'galat' } } });
  const r = await pemain(req('/api/pemain/keluar', { badan: {}, kue: '__Host-pemain=' + token }),
    '/api/pemain/keluar', gagal);
  assert.equal(r.status, 502);
  assert.equal(r.headers.get('set-cookie'), null);
  // sesi yang memang sudah mati (401) boleh dianggap keluar
  const mati = palsu({ '/v1/auth/logout': { status: 401, d: { error: 'belum_masuk' } } });
  const r2 = await pemain(req('/api/pemain/keluar', { badan: {}, kue: '__Host-pemain=' + token }),
    '/api/pemain/keluar', mati);
  assert.equal(r2.status, 200);
  assert.match(r2.headers.get('set-cookie'), /Max-Age=0/);
});

test('profil: sebagian panggilan gagal ditandai, bukan angka kosong diam-diam', async () => {
  const papan = { d: { ok: true, saya: null } };
  const fetchFn = palsu({
    '/v1/me': { d: { username: 'Budi', emailVerified: false, platform: 'mobile', createdAt: 1 } },
    '/v1/me/stats': { d: { statistik: { lagaOnline: 1, gol: 0, menang: 0, kalah: 1, seri: 0 } } },
    '/v1/ranked/leaderboard?platform=mobile': papan,
    '/v1/ranked/leaderboard?platform=pc': papan,
    '/v1/history': { d: { riwayat: [] } },
    '/v1/rewards': { status: 500, d: { error: 'galat' } },
  });
  const r = await pemain(req('/api/pemain/saya', { method: 'GET', kue: '__Host-pemain=' + token }),
    '/api/pemain/saya', fetchFn);
  assert.equal(r.status, 200);
  const d = await r.json();
  assert.equal(d.sebagian, true);
  assert.equal(d.emailVerified, false);
});

test('minta kode: sukses, terlalu cepat, surat mati, dan server lama', async () => {
  for (const [jalan, ke, badan] of [
    ['/api/pemain/lupa', '/v1/auth/forgot', { email: 'budi@example.com' }],
    ['/api/pemain/kirim-ulang', '/v1/auth/resend-verification', { username: 'Budi' }],
  ]) {
    for (const [d, status, pesan] of [
      [{ ok: true, surat: true }, 200, /sudah dikirim.*spam/],
      [{ ok: true }, 200, /sudah dikirim.*spam/],
      [{ ok: true, surat: true, tunggu: 42 }, 200, /Tunggu 42 detik/],
      [{ ok: true, surat: true, tunggu: 1500 }, 200, /Tunggu 25 menit/],
      [{ ok: true, surat: false }, 503, /tidak bisa dikirim/],
    ]) {
      const r = await pemain(req(jalan, { badan }), jalan, palsu({ [ke]: { d } }));
      assert.equal(r.status, status, jalan);
      assert.match((await r.json()).pesan, pesan, jalan);
    }
    // server game rusak: jangan mengaku suratnya sudah dikirim
    const rusak = await pemain(req(jalan, { badan }), jalan, palsu({ [ke]: { status: 500, d: {} } }));
    assert.equal(rusak.status, 500);
  }
});

test('masuk: email diteruskan utuh, belum verifikasi ditandai, email salah diberi petunjuk username', async () => {
  const j = '/api/pemain/masuk', panjang = 'nama.yang.panjang.sekali.untuk.sebuah.email.pemain.futsal@contoh.example.id';
  const kirim = (username, jawaban) => pemain(req(j, { badan: { username, pin: '482913' } }), j, palsu({ '/v1/auth/login': jawaban }));
  await kirim(` ${panjang} `, { d: { sessionToken: 'a'.repeat(43), username: 'Budi' }, periksa: (o) => assert.equal(JSON.parse(o.body).username, panjang) });
  const belum = await (await kirim('Budi', { status: 403, d: { error: 'email_belum_terverifikasi' } })).json();
  assert.equal(belum.sebab, 'verifikasi');
  const salah = await (await kirim('budi@contoh.id', { status: 401, d: { error: 'username_atau_pin_salah' } })).json();
  assert.match(salah.pesan, /Email atau PIN salah.*username/);
  assert.equal(salah.sebab, undefined);
});
