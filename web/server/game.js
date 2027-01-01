// Jembatan panel admin web ke server game Altare. Panel berkunci
// ADMIN_SANDI, token admin game hanya ada sebagai secret Worker
// GAME_ADMIN_TOKEN dan secret Altare ADMIN_TOKEN dengan nilai sama.
// Token itu tidak pernah dikirim ke peramban atau ke klien pemain.
import { isi, jawab } from './pintu.js';

export const GAME_SERVER = 'https://futsal-kampung.go.altare.global';
const JALUR = new Set([
  'GET /game/overview', 'GET /game/reports',
  'POST /game/season', 'POST /game/tournament', 'POST /game/tournament/delete',
  'POST /game/reward', 'POST /game/event', 'POST /game/event/delete', 'POST /game/gacha', 'POST /game/missions',
  'POST /game/community/delete', 'POST /game/mute', 'GET /game/surat', 'POST /game/surat', 'POST /game/kotak', 'POST /game/unmute', 'POST /game/gm-force',
  'POST /game/akun', 'POST /game/disable', 'POST /game/enable',
]);

// Server game dan panel memakai nama field berbeda. Samakan di sini
// supaya panel tidak berhenti di layar memuat.
const tanggal = (v) => typeof v === 'number' ? new Date(v + 7 * 3600000).toISOString().slice(0, 10) : String(v || '').slice(0, 10);
const daftar = (v) => Array.isArray(v) ? v : [];
const PESAN_GALAT = {
  pemain_tidak_ditemukan: 'Username itu tidak terdaftar atau belum verifikasi email. Hadiah tidak dikirim.',
  tanggal_tidak_sah: 'Tanggalnya tidak sah. Periksa tanggal mulai dan selesai.',
  misi_tidak_sah: 'Daftar misinya tidak sah.',
  tidak_ditemukan: 'Jalur kendali game tidak ditemukan.',
  surat_kosong: 'Judul dan isi emailnya wajib diisi.',
  tautan_tidak_sah: 'Tautannya harus https ke haqstudio.my.id, play.google.com, atau groups.google.com.',
  surat_belum_siap: 'Pengirim email belum dipasang di server game.',
  surat_gagal: 'Email contoh gagal terkirim. Coba lagi beberapa menit lagi.',
  surat_masih_jalan: 'Masih ada email yang belum selesai dikirim. Tunggu sampai selesai dulu.',
  surat_tidak_ada: 'Tidak ada email yang sedang dikirim.',
  email_tidak_ada: 'Email itu sudah tidak ada. Tekan Segarkan.',
  alamat_tujuan_salah: 'Alamat tujuannya belum benar. Contoh: nama@gmail.com. Kalau lebih dari satu, pisahkan dengan koma, paling banyak 10.',
  email_ditolak: 'Emailnya ditolak dan tidak terkirim. Bisa jadi jatah kirim hari ini sudah habis.',
  email_ragu: 'Belum pasti terkirim. Cek kotak Terkirim dulu sebelum mengirim lagi.',
  kotak_gagal: 'Kotak email tidak menjawab. Coba lagi sebentar lagi.',
  kotak_kosong_alamat: 'Belum ada alamat email di Cloud Mail.',
  akun_tidak_ditemukan: 'Akun itu tidak ditemukan.',
  kode_tunggu: 'Baru saja dikirimi kode. Tunggu sebentar sebelum mengirim lagi.',
  kode_gagal: 'Kodenya belum terkirim. Pengirim emailnya sedang bermasalah.',
  save_bentrok: 'Save GM belum berubah di server karena bentrok versi. Segarkan lalu paksa lagi.',
};
function sesuaikan(jalan, d) {
  if (d && typeof d === 'object' && d.error && !d.pesan)
    return { ...d, pesan: PESAN_GALAT[d.error] || 'Server game menolak kiriman itu.' };
  if (!d || typeof d !== 'object') return d;
  if (jalan === '/game/reports') return { ...d, laporan: daftar(d.laporan || d.reports).map((r) => ({
    ...r, pelapor: r.pelapor || r.usernamePelapor || '', terlapor: r.terlapor || r.usernameTerlapor || '',
    waktu: r.waktu || r.waktuLapor || r.waktuPesan || 0 })) };
  if (jalan !== '/game/overview' || !d.ok) return d;
  const musim = d.musim ? {
    ...d.musim,
    mulai: tanggal(d.musim.mulai),
    selesai: tanggal(d.musim.selesai),
    hadiah: Array.isArray(d.musim.hadiah)
      ? Object.fromEntries(d.musim.hadiah.map((h) => [h.tingkat, h.koin]))
      : (d.musim.hadiah || {}),
  } : d.musim;
  return {
    ...d,
    online: d.pemainOnline ?? d.online ?? 0,
    // Daftar online panel hanya username dan platform. Bila server lama
    // belum mengirimnya, biarkan tidak ada supaya panel bisa jujur.
    daftarOnline: Array.isArray(d.daftarOnline)
      ? d.daftarOnline.filter((x) => x && typeof x.username === 'string')
        .map((x) => ({ username: x.username, platform: x.platform === 'mobile' || x.platform === 'pc' ? x.platform : '' }))
      : undefined,
    akun: d.akunTerdaftar ?? d.akun ?? 0,
    papanMobile: daftar(d.leaderboard?.mobile || d.papanMobile),
    papanPc: daftar(d.leaderboard?.pc || d.papanPc),
    musim,
    turnamen: daftar(d.turnamen),
    event: daftar(d.event),
    riwayat: daftar(d.riwayat),
    misi: daftar(d.misi),
  };
}

export async function kendaliGame(req, env, jalan, fetchFn = fetch) {
  const rute = req.method + ' ' + jalan;
  if (!JALUR.has(rute)) return jawab(404, { pesan: 'Tidak ada' });
  if (!env.GAME_ADMIN_TOKEN || env.GAME_ADMIN_TOKEN.length < 24)
    return jawab(503, { sebab: 'token_game',
      pesan: 'Token admin game belum dipasang. Tambah secret GAME_ADMIN_TOKEN di Cloudflare futsal27 dengan nilai sama seperti ADMIN_TOKEN di Altare.' });
  const tujuan = jalan === '/game/reports' ? '/v1/admin/reports'
    : jalan === '/game/mute' ? '/v1/admin/mute'
    : ['/game/unmute', '/game/disable', '/game/enable'].includes(jalan) ? '/v1/admin/' + jalan.slice(6)
    : '/v1/admin' + jalan;
  const badan = req.method === 'POST' ? await isi(req) : null;
  if (req.method === 'POST' && !badan) return jawab(400, { pesan: 'Kirimannya rusak' });
  try {
    const r = await fetchFn(GAME_SERVER + tujuan, {
      method: req.method,
      headers: { 'content-type': 'application/json',
        authorization: 'Bearer ' + env.GAME_ADMIN_TOKEN },
      body: badan ? JSON.stringify(badan) : undefined,
      signal: AbortSignal.timeout(15000),
    });
    const d = await r.json().catch(() => ({}));
    return jawab(r.status, sesuaikan(jalan, d));
  } catch {
    return jawab(502, { pesan: 'Server game tidak menjawab. Coba lagi sebentar lagi.' });
  }
}
