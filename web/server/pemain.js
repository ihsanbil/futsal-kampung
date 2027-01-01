// Halaman masuk pemain di web: jembatan ke server game Altare.
// Token sesi akun hanya hidup di kue HttpOnly, tidak pernah sampai
// ke JavaScript halaman, tidak masuk URL, dan email pemain tidak
// pernah dikirim balik ke peramban.
import { dariSini, isi, jawab } from './pintu.js';
import { GAME_SERVER } from './game.js';

const KUE = '__Host-pemain';
const kue = (isiKue, umur) =>
  `${KUE}=${isiKue}; Path=/; Max-Age=${umur}; HttpOnly; Secure; SameSite=Lax`;
const tokenDari = (req) =>
  new RegExp(`(?:^|;\\s*)${KUE}=([\\w-]{43})(?:;|$)`).exec(req.headers.get('cookie') ?? '')?.[1];

const PESAN = {
  username_tidak_sah: 'Username 2 sampai 24 huruf, boleh nama sendiri dan spasi, tanpa kata kasar atau menyamar admin.',
  email_tidak_sah: 'Alamat emailnya belum benar. Pakai email asli yang bisa kamu buka.',
  pin_tidak_sah: 'PIN 6 sampai 12 angka yang tidak berurutan, atau kata sandi 8 huruf lebih berisi huruf dan angka tanpa spasi.',
  username_atau_email_sudah_dipakai: 'Username atau email itu sudah dipakai. Coba masuk, atau pakai yang lain.',
  username_atau_pin_salah: 'Username atau PIN salah. Periksa lagi, pelan pelan saja.',
  email_belum_terverifikasi: 'Email akun ini belum diverifikasi. Masukkan kode dari email dulu.',
  kode_tidak_sah: 'Kodenya salah atau sudah kedaluwarsa. Minta kode baru lalu coba lagi.',
  terlalu_banyak_percobaan: 'Terlalu banyak percobaan. Tunggu sebentar, lalu coba lagi.',
  akun_dinonaktifkan: 'Akun ini sedang dinonaktifkan. Hubungi HAQ Studio bila ini keliru.',
  belum_masuk: 'Sesi masuk sudah berakhir. Masuk lagi ya.',
  pin_salah: 'PIN salah, jadi belum bisa dilanjutkan.',
  hadiah_tidak_ditemukan: 'Hadiah itu tidak ditemukan.',
  hadiah_sudah_diambil: 'Hadiah itu sudah diambil.',
};
/** Jawaban minta kode. Server game yang belum diperbarui tidak mengirim
 * `surat` dan `tunggu`; saat itu jawabannya tetap seperti biasa. */
function jawabKode(d, terkirim) {
  if (d?.surat === false) return jawab(503, { pesan: 'Surat kode sedang tidak bisa dikirim dari server kami. Coba lagi beberapa menit lagi.' });
  const t = Number(d?.tunggu) || 0;
  if (t > 0) return jawab(200, { pesan: `Kode baru saja diminta. Tunggu ${t > 90 ? Math.ceil(t / 60) + ' menit' : t + ' detik'} sebelum minta lagi, dan cek juga folder spam.` });
  return jawab(200, { pesan: terkirim + ' Cek juga folder spam.' });
}
const pesanDari = (d) => PESAN[d?.error] || 'Ada yang tidak beres. Coba lagi sebentar lagi.';

async function panggil(req, jalan, { method = 'GET', badan, token } = {}, fetchFn) {
  const kepala = { 'content-type': 'application/json' };
  const ip = req.headers.get('cf-connecting-ip');
  if (ip) kepala['x-forwarded-for'] = ip;
  if (token) kepala.authorization = 'Bearer ' + token;
  const r = await fetchFn(GAME_SERVER + jalan, {
    method, headers: kepala,
    body: badan ? JSON.stringify(badan) : undefined,
    signal: AbortSignal.timeout(15000),
  });
  return { status: r.status, d: await r.json().catch(() => ({})) };
}

const teks = (v, maks = 254) => (typeof v === 'string' ? v.slice(0, maks) : '');

/** Platform sesi dari perangkat yang membuka web ini, bukan dari kiriman
 * halaman. Dulu selalu 'pc', jadi masuk lewat HP pun tercatat PC.
 * Tanda HP di User-Agent didahulukan: tablet Android mengirim
 * sec-ch-ua-mobile ?0 padahal tetap perangkat HP untuk ranked. */
const platformDari = (req) => {
  const ua = req.headers.get('user-agent') ?? '';
  if (/Android|iPhone|iPad|iPod|Windows Phone|webOS|BlackBerry|IEMobile|Opera Mini|Mobile|Tablet/i.test(ua)) return 'mobile';
  return req.headers.get('sec-ch-ua-mobile') === '?1' ? 'mobile' : 'pc';
};
const platformSah = (v, req) => (v === 'mobile' || v === 'pc' ? v : platformDari(req));

// Rute terbuka: daftar, masuk, verifikasi, lupa PIN.
const TERBUKA = {
  // Tautan berhenti di email kabar. Cukup kunci acaknya, tanpa masuk akun.
  'POST /api/pemain/berhenti': async (req, fetchFn) => {
    const b = await isi(req); if (!b) return jawab(400, { pesan: 'Kirimannya rusak' });
    const { status } = await panggil(req, '/v1/kabar/berhenti', { method: 'POST', badan: { kunci: teks(b.kunci, 64) } }, fetchFn);
    if (status === 200) return jawab(200, { pesan: 'Sudah. Kamu tidak akan dikirimi email kabar lagi.' });
    return status === 404 ? jawab(404, { pesan: 'Tautannya tidak dikenali. Buka lagi dari emailnya, atau tulis ke admin@haqstudio.my.id.' })
      : jawab(502, { pesan: 'Belum berhasil. Coba lagi sebentar lagi.' });
  },
  'POST /api/pemain/daftar': async (req, fetchFn) => {
    const b = await isi(req); if (!b) return jawab(400, { pesan: 'Kirimannya rusak' });
    const { status, d } = await panggil(req, '/v1/auth/register', {
      method: 'POST',
      badan: { username: teks(b.username, 60), email: teks(b.email), pin: teks(b.pin, 64) },
    }, fetchFn);
    if (status >= 400) return jawab(status, { pesan: pesanDari(d) });
    return jawab(201, { username: d.username, mailSent: !!d.mailSent,
      pesan: d.mailSent ? 'Kode verifikasi sudah dikirim ke email kamu.' : 'Akun dibuat, tetapi email kode belum terkirim. Minta kirim ulang kode.' });
  },
  'POST /api/pemain/verifikasi': (req, fetchFn) => masukkan(req, '/v1/auth/verify',
    (b) => ({ username: teks(b.username, 60), code: teks(b.code, 6), platform: platformDari(req) }), fetchFn),
  'POST /api/pemain/kirim-ulang': async (req, fetchFn) => {
    const b = await isi(req); if (!b) return jawab(400, { pesan: 'Kirimannya rusak' });
    const { status, d } = await panggil(req, '/v1/auth/resend-verification',
      { method: 'POST', badan: { username: teks(b.username, 60) } }, fetchFn);
    if (status >= 400) return jawab(status, { pesan: pesanDari(d) });
    return jawabKode(d, 'Bila akunnya ada dan belum terverifikasi, kode baru sudah dikirim ke emailnya.');
  },
  // isiannya boleh username atau email; server game yang mencarikan akunnya
  'POST /api/pemain/masuk': (req, fetchFn) => masukkan(req, '/v1/auth/login',
    (b) => ({ username: teks(b.username).trim(), pin: teks(b.pin, 64), platform: platformDari(req) }), fetchFn),
  'POST /api/pemain/lupa': async (req, fetchFn) => {
    const b = await isi(req); if (!b) return jawab(400, { pesan: 'Kirimannya rusak' });
    const { status, d } = await panggil(req, '/v1/auth/forgot',
      { method: 'POST', badan: { email: teks(b.email) } }, fetchFn);
    if (status >= 400) return jawab(status, { pesan: pesanDari(d) });
    return jawabKode(d, 'Bila email itu terdaftar, kode atur ulang PIN sudah dikirim ke sana.');
  },
  'POST /api/pemain/atur-ulang': (req, fetchFn) => masukkan(req, '/v1/auth/reset',
    (b) => ({ email: teks(b.email), code: teks(b.code, 6), newPin: teks(b.newPin, 64), platform: platformDari(req) }), fetchFn),
};

async function masukkan(req, jalan, bentuk, fetchFn) {
  const b = await isi(req); if (!b) return jawab(400, { pesan: 'Kirimannya rusak' });
  const { status, d } = await panggil(req, jalan, { method: 'POST', badan: bentuk(b) }, fetchFn);
  if (status >= 400 || !d.sessionToken) {
    const salahEmail = d?.error === 'username_atau_pin_salah' && String(b.username ?? '').includes('@');
    return jawab(status >= 400 ? status : 502, { sebab: d?.error === 'email_belum_terverifikasi' ? 'verifikasi' : undefined,
      pesan: salahEmail ? 'Email atau PIN salah. Periksa lagi, atau pakai username kamu di game.' : pesanDari(d) });
  }
  const umur = Math.max(3600, Math.floor(((d.expiresAt || Date.now() + 30 * 86400000) - Date.now()) / 1000));
  return jawab(200, { username: d.username, platform: platformSah(d.platform, req) },
    { 'Set-Cookie': kue(d.sessionToken, umur) });
}

// Rute wajib masuk: profil gabungan, keluar, hapus, klaim hadiah.
async function profil(req, token, fetchFn) {
  const ambil = (jalan) => panggil(req, jalan, { token }, fetchFn);
  const [saya, statistik, papanHp, papanPc, riwayat, hadiah] = await Promise.all([
    ambil('/v1/me'), ambil('/v1/me/stats'),
    ambil('/v1/ranked/leaderboard?platform=mobile'),
    ambil('/v1/ranked/leaderboard?platform=pc'),
    ambil('/v1/history'), ambil('/v1/rewards'),
  ]);
  if (saya.status === 401) return jawab(401, { pesan: PESAN.belum_masuk }, { 'Set-Cookie': kue('', 0) });
  if (saya.status >= 400) return jawab(502, { pesan: 'Server game tidak menjawab. Coba lagi sebentar lagi.' });
  const ranked = (p) => p.d?.saya ? {
    poin: p.d.saya.poin ?? p.d.saya.points ?? 1000,
    tingkat: p.d.saya.tingkat || 'Gang',
    menang: p.d.saya.menang ?? p.d.saya.wins ?? 0,
    kalah: p.d.saya.kalah ?? p.d.saya.losses ?? 0,
    seri: p.d.saya.seri ?? p.d.saya.draws ?? 0,
    peringkat: p.d.saya.peringkat ?? null,
  } : null;
  // Sebagian panggilan gagal: datanya ditampilkan apa adanya, tapi
  // halaman wajib tahu supaya angka kosong tidak terbaca sebagai
  // statistik/hadiah yang benar-benar hilang.
  const sebagian = [statistik, papanHp, papanPc, riwayat, hadiah].some((p) => p.status >= 400);
  return jawab(200, {
    sebagian,
    username: saya.d.username,
    platform: platformSah(saya.d.platform, req),
    emailVerified: !!saya.d.emailVerified,
    sejak: saya.d.createdAt || null,
    statistik: statistik.d?.statistik || { lagaOnline: 0, gol: 0, menang: 0, kalah: 0, seri: 0 },
    ranked: { mobile: ranked(papanHp), pc: ranked(papanPc) },
    riwayat: Array.isArray(riwayat.d?.riwayat) ? riwayat.d.riwayat.slice(0, 20) : [],
    hadiah: Array.isArray(hadiah.d?.hadiah) ? hadiah.d.hadiah : [],
    belumDiambil: hadiah.d?.belumDiambil ?? 0,
  });
}

const TERTUTUP = {
  'GET /api/pemain/saya': profil,
  'POST /api/pemain/keluar': async (req, token, fetchFn) => {
    const { status } = await panggil(req, '/v1/auth/logout', { method: 'POST', badan: {}, token }, fetchFn);
    // Server game menolak/gagal menutup sesi: jangan mengaku keluar
    // dan jangan buang kuenya, sesinya masih hidup di sana. 401
    // berarti sesinya memang sudah mati, itu boleh dianggap keluar.
    if (status >= 400 && status !== 401)
      return jawab(502, { pesan: 'Server game belum menutup sesinya. Coba keluar lagi sebentar lagi.' });
    return jawab(200, { pesan: 'Sudah keluar. Sampai jumpa di lapangan.' }, { 'Set-Cookie': kue('', 0) });
  },
  'POST /api/pemain/hapus': async (req, token, fetchFn) => {
    const b = await isi(req); if (!b) return jawab(400, { pesan: 'Kirimannya rusak' });
    const { status, d } = await panggil(req, '/v1/account/delete',
      { method: 'POST', badan: { pin: teks(b.pin, 64) }, token }, fetchFn);
    if (status >= 400) return jawab(status, { pesan: pesanDari(d) });
    return jawab(200, { pesan: 'Akun sudah dihapus. Terima kasih sudah main.' }, { 'Set-Cookie': kue('', 0) });
  },
  'POST /api/pemain/klaim': async (req, token, fetchFn) => {
    const b = await isi(req); if (!b) return jawab(400, { pesan: 'Kirimannya rusak' });
    const { status, d } = await panggil(req, '/v1/rewards/claim',
      { method: 'POST', badan: { id: teks(b.id, 60) }, token }, fetchFn);
    if (status >= 400) return jawab(status, { pesan: pesanDari(d) });
    return jawab(200, { pesan: `Hadiah diambil, ${d.koin || 0} koin masuk save game kamu.` });
  },
};

export async function pemain(req, pathname, fetchFn = fetch) {
  const rute = `${req.method} ${pathname}`;
  const terbuka = Object.hasOwn(TERBUKA, rute) && TERBUKA[rute];
  const tertutup = Object.hasOwn(TERTUTUP, rute) && TERTUTUP[rute];
  if (!terbuka && !tertutup) return jawab(404, { pesan: 'Tidak ada' });
  if (req.method === 'POST' && !dariSini(req)) return jawab(403, { pesan: 'Ditolak' });
  try {
    if (terbuka) return await terbuka(req, fetchFn);
    const token = tokenDari(req);
    if (!token) return jawab(401, { pesan: PESAN.belum_masuk });
    return await tertutup(req, token, fetchFn);
  } catch {
    return jawab(502, { pesan: 'Server game tidak menjawab. Coba lagi sebentar lagi.' });
  }
}
