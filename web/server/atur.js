// Setelan web yang bisa diubah dari panel admin: bentuk, nilai bawaan, dan penyaringnya.
export const BAGIAN = ['tempat', 'penalti', 'gocekan', 'mode', 'seragam', 'pasang', 'donatur', 'saran'];
export const SOSIAL = { tiktok: ['tiktok.com'], instagram: ['instagram.com'], youtube: ['youtube.com', 'youtu.be'], github: ['github.com'] };
const WARNA = /^[0-9a-f]{6}$/;

export const BAWAAN = {
  pengumuman: { tampil: false, teks: '', tautan: '' },
  bagian: Object.fromEntries(BAGIAN.map((b) => [b, true])),
  teks: {},
  sosial: { tiktok: 'https://www.tiktok.com/@bilhaqtv', instagram: 'https://www.instagram.com/bilhaq_tv/', youtube: '', github: 'https://github.com/ihsanbil/futsal-kampung' },
  unduh: '',                                    // kosong: rilis terbaru di GitHub
  hitungan: true,                               // jumlah unduhan tampil di halaman
  donasi: { status: 'segera', tautan: '', jumlah: [1000, 5000, 10000, 25000, 50000, 100000], baris: 10, total: true },
  penalti: { lapangan: 'arena', kiper: 1 },
  seragam: { kaus: 'c8102e', celana: 'f4f4f4', aksen: 'f2b705', motif: 2 },
};

const kalimat = (v, maks) => (typeof v === 'string' ? v.replace(/[\u0000-\u001f\u007f\u2028-\u202e\u2066-\u2069]+/g, ' ').trim().slice(0, maks) : '');
/** Hanya alamat https; kalau `rumah` diisi, hanya situs itu. */
const alamat = (v, rumah) => {
  let u;
  try { u = new URL(kalimat(v, 300)); } catch { return ''; }
  if (u.protocol !== 'https:' || u.username || u.password) return '';
  return !rumah || rumah.some((r) => u.hostname === r || u.hostname.endsWith('.' + r)) ? u.href : '';
};
const satuDari = (v, daftar, asal) => (daftar.includes(v) ? v : asal);
const ya = (v, asal) => (typeof v === 'boolean' ? v : asal);

/** Saring kiriman panel. Hasilnya selalu lengkap dan aman; `salah` berisi isian yang ditolak supaya bisa ditunjukkan di panel. */
export function saring(k) {
  k = k && typeof k === 'object' ? k : {};
  const salah = {};
  const tautan = (letak, v, rumah, pesan) => {
    const s = kalimat(v, 300), u = s ? alamat(s, rumah) : '';
    if (s && !u) salah[letak] = pesan;
    return u;
  };
  const teks = {};
  for (const [n, v] of Object.entries(k.teks ?? {}).slice(0, 120)) if (/^[a-z][a-z0-9-]{0,39}$/.test(n) && typeof v === 'string') teks[n] = kalimat(v, 500);

  const d = k.donasi ?? {};
  const jumlah = Array.isArray(d.jumlah) ? [...new Set(d.jumlah.map(Number))].filter((n) => Number.isSafeInteger(n) && n >= 1000 && n <= 10_000_000).sort((a, b) => a - b).slice(0, 6) : [];
  if (Array.isArray(d.jumlah) && !jumlah.length) salah['donasi.jumlah'] = 'Isi minimal satu jumlah, dari Rp1.000 sampai Rp10.000.000.';
  const atur = {
    pengumuman: { tampil: ya(k.pengumuman?.tampil, false), teks: kalimat(k.pengumuman?.teks, 160), tautan: tautan('pengumuman.tautan', k.pengumuman?.tautan, null, 'Tautannya harus diawali https://') },
    bagian: Object.fromEntries(BAGIAN.map((b) => [b, ya(k.bagian?.[b], true)])),
    teks,
    sosial: Object.fromEntries(Object.entries(SOSIAL).map(([n, r]) => [n, k.sosial && n in k.sosial ? tautan(`sosial.${n}`, k.sosial[n], r, `Harus alamat ${r[0]}`) : BAWAAN.sosial[n]])),
    unduh: tautan('unduh', k.unduh, null, 'Tautannya harus diawali https://'),
    hitungan: ya(k.hitungan, true),
    donasi: {
      status: satuDari(d.status, ['sembunyi', 'segera', 'buka'], 'segera'),
      tautan: tautan('donasi.tautan', d.tautan, ['saweria.co'], 'Harus alamat halaman Saweria, misalnya https://saweria.co/nama'),
      jumlah: jumlah.length ? jumlah : BAWAAN.donasi.jumlah,
      baris: satuDari(d.baris, [5, 10, 20], 10),
      total: ya(d.total, true),
    },
    penalti: { lapangan: satuDari(k.penalti?.lapangan, ['arena', 'gor', 'gang', 'gang_malam'], 'arena'), kiper: satuDari(k.penalti?.kiper, [0, 1, 2], 1) },
    seragam: {
      ...Object.fromEntries(['kaus', 'celana', 'aksen'].map((b) => [b, WARNA.test(k.seragam?.[b]) ? k.seragam[b] : BAWAAN.seragam[b]])),
      motif: satuDari(k.seragam?.motif, [0, 1, 2, 9], 2),
    },
  };
  if (atur.donasi.status === 'buka' && !atur.donasi.tautan) salah['donasi.tautan'] ??= 'Isi dulu alamat halaman Saweria sebelum donasi dibuka.';
  return { atur, salah };
}

/** Stream key dari isian panel: boleh kuncinya saja, boleh seluruh alamat widget Saweria. */
export function ambilKunci(v) {
  const s = typeof v === 'string' ? v.trim() : '';
  const k = /[?&#]streamKey=([^&#\s]+)/i.exec(s)?.[1] ?? s;
  return /^[\w.-]{8,200}$/.test(k) ? k : '';
}
