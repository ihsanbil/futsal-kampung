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
