// Video kreator: pemilik menempel tautan YouTube di panel, judul dan nama channelnya diambil dari YouTube.
const RUMAH = ['youtube.com', 'youtube-nocookie.com'];

/** Kode video dari tautan YouTube apa pun (biasa, pendek, Shorts, siaran langsung). Kosong kalau bukan tautan video. */
export function kodeVideo(v) {
  const s = typeof v === 'string' ? v.trim().slice(0, 300) : '';
  let u;
  try { u = new URL(/^https?:\/\//i.test(s) ? s : 'https://' + s); } catch { return ''; }
  const rumah = u.hostname.replace(/^(www|m|music)\./, '');
  const kode = rumah === 'youtu.be' ? u.pathname.split('/')[1]
    : RUMAH.includes(rumah) ? (u.pathname === '/watch' ? u.searchParams.get('v') : /^\/(?:shorts|live|embed)\/([^/]+)/.exec(u.pathname)?.[1]) : '';
  return /^[\w-]{11}$/.test(kode ?? '') ? kode : '';
}

/** Tanya YouTube siapa pembuatnya. Hanya kode videonya yang dikirim. `ambil` bisa diganti saat diuji. */
export async function cariVideo(tautan, ambil = fetch) {
  const id = kodeVideo(tautan);
  if (!id) return { salah: 'Itu bukan tautan video YouTube. Salin dari tombol Bagikan di videonya.' };
  let r, d;
  try {
    r = await ambil(`https://www.youtube.com/oembed?format=json&url=${encodeURIComponent(`https://www.youtube.com/watch?v=${id}`)}`, { signal: AbortSignal.timeout(6000) });
    if (r.status === 401 || r.status === 403) return { salah: 'Videonya privat, atau pembuatnya tidak mengizinkan videonya diputar di web lain.' };
    if (r.status === 400 || r.status === 404) return { salah: 'Videonya tidak ditemukan. Mungkin sudah dihapus.' };
    d = r.ok ? await r.json() : null;
  } catch { d = null; }
  if (!d?.title || !d.author_name) return { salah: 'YouTube sedang tidak menjawab. Coba lagi sebentar.' };
  return { video: { id, judul: String(d.title), channel: String(d.author_name), tautan: String(d.author_url ?? '') } };
}

// --- pencari otomatis: tiap 3 jam mencari video baru lewat layanan resmi YouTube (YouTube Data API)
const API = 'https://www.googleapis.com/youtube/v3/';
const SENDIRI = 'UCJrKh_hZ2CrwQS8fNku3Rdw';             // channel Haq Studio sendiri, bukan kreator lain
const SEJAK = '2026-12-01T00:00:00Z';                   // sebelum ini gamenya belum dirilis
export const TAMPIL = 12;
/** YouTube meminta data yang tidak diperbarui lagi dibuang paling lama 30 hari. */
export const BASI = 30 * 24 * 3600_000;
const NAMA = /futsal\s*-?\s*27\b/, KITA = /haqstudio|haq studio|bilhaqt|futsal-kampung/, GAME = /\b(games?|gim|gameplay|android|apk|mabar|gamepad)\b/;
/** Apk bajakan tidak boleh ikut dipajang di web resmi. */
const BAJAKAN = /\bmod\b|modapk|unlimited|unlock all|\bcheats?\b|\bhack|\bcrack/;
// huruf hias seperti 𝐅𝐔𝐓𝐒𝐀𝐋 dibaca sebagai huruf biasa
const rata = (s) => String(s ?? '').normalize('NFKC').toLowerCase();

/** Benar kalau videonya tentang game kita: menyebut kita, atau judulnya "Futsal 27" dan isinya soal game. */
export function tentangKita({ snippet: s, status: t }) {
  if (!s || s.channelId === SENDIRI || (t && (t.embeddable === false || (t.privacyStatus && t.privacyStatus !== 'public')))) return false;
  const judul = rata(s.title), semua = `${judul}\n${rata(s.description)}\n${rata((s.tags ?? []).join('\n'))}`;
  return !BAJAKAN.test(judul) && !/mod ?apk|unlimited (money|coin|koin)/.test(semua) && (KITA.test(semua) || (NAMA.test(judul) && GAME.test(semua)));
}

const SEBAB = { API_KEY_INVALID: 'Kuncinya salah. Salin lagi dari Google Cloud.', SERVICE_DISABLED: 'YouTube Data API v3 belum diaktifkan di Google Cloud.', accessNotConfigured: 'YouTube Data API v3 belum diaktifkan di Google Cloud.', quotaExceeded: 'Jatah pencarian hari ini habis. Besok jalan lagi.', rateLimitExceeded: 'Jatah pencarian hari ini habis. Besok jalan lagi.', API_KEY_SERVICE_BLOCKED: 'Kunci ini dibatasi untuk layanan lain. Izinkan YouTube Data API v3 untuk kuncinya.' };
async function minta(jalan, isian, kunci, ambil) {
  let r, d;
  try {
    r = await ambil(`${API}${jalan}?${new URLSearchParams(isian)}`, { headers: { 'X-Goog-Api-Key': kunci }, signal: AbortSignal.timeout(8000) });
    d = await r.json();
  } catch { return { salah: 'YouTube sedang tidak menjawab. Coba lagi sebentar.' }; }
  if (r.ok) return { isi: d.items ?? [] };
  const e = d?.error ?? {}, sebab = [...(e.details ?? []), ...(e.errors ?? [])].map((x) => x.reason).find((x) => SEBAB[x]);
  return { salah: SEBAB[sebab] ?? `YouTube menolak pencariannya (${r.status}).` };
}

/** Cari video baru dan segarkan yang sudah dikenal. `kenal`: kode video di daftar panel dan temuan sebelumnya.
 * Hasilnya hanya yang masih ada, umum, dan boleh diputar di web lain. */
export async function telusuri(kunci, kenal, ambil = fetch) {
  const cari = await minta('search', { part: 'id', type: 'video', q: '"futsal 27" game|android|apk|haqstudio|bilhaqtech', order: 'date', maxResults: 50, safeSearch: 'strict', videoEmbeddable: 'true', publishedAfter: SEJAK }, kunci, ambil);
  if (cari.salah) return cari;
  const kode = [...new Set([...kenal, ...cari.isi.map((x) => x.id?.videoId)])].filter((x) => /^[\w-]{11}$/.test(x ?? '')).slice(0, 100), video = [];
  for (let i = 0; i < kode.length; i += 50) {
    const rinci = await minta('videos', { part: 'snippet,statistics,status', id: kode.slice(i, i + 50).join(',') }, kunci, ambil);
    if (rinci.salah) return rinci;
    video.push(...rinci.isi);
  }
  const boleh = (v) => v.status?.embeddable !== false && (v.status?.privacyStatus ?? 'public') === 'public';
  return { video: video.filter(boleh).map((v) => ({ id: v.id, judul: String(v.snippet?.title ?? ''), channel: String(v.snippet?.channelTitle ?? ''), tautan: `https://www.youtube.com/channel/${v.snippet?.channelId}`,
    tayang: String(v.snippet?.publishedAt ?? ''), tonton: Number(v.statistics?.viewCount) || 0, cocok: tentangKita(v) })) };
}

/** Daftar untuk halaman: pilihan pemilik dulu, lalu temuan otomatis dari yang terbaru. Video yang sudah hilang dari YouTube tidak ikut. */
export function gabungVideo(pilihan, temuan, otomatis, kini = Date.now()) {
  if (!temuan?.dicek || kini - temuan.dicek > BASI) return pilihan;
  const ada = new Map(temuan.video.map((v) => [v.id, v])), sudah = new Set(pilihan.map((v) => v.id)), tolak = new Set(temuan.tolak);
  const tambah = otomatis ? temuan.video.filter((v) => v.cocok && !sudah.has(v.id) && !tolak.has(v.id)).sort((a, b) => b.tayang.localeCompare(a.tayang)) : [];
  return [...pilihan.filter((v) => ada.has(v.id)).map((v) => ({ ...v, tonton: ada.get(v.id).tonton })), ...tambah.map(({ id, judul, channel, tautan, tonton }) => ({ id, judul, channel, tautan, tonton }))].slice(0, TAMPIL);
}
