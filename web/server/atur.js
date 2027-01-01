// Setelan web yang bisa diubah dari panel admin: bentuk, nilai bawaan, dan penyaringnya.
import { TAMPIL } from './video.js';
export const BAGIAN = ['tempat', 'test', 'kreator', 'penalti', 'gocekan', 'mode', 'seragam', 'pasang', 'donatur', 'saran'];
export const SOSIAL = { telegram: ['t.me'], tiktok: ['tiktok.com'], instagram: ['instagram.com'], youtube: ['youtube.com', 'youtu.be'], github: ['github.com'] };
const WARNA = /^[0-9a-f]{6}$/;

export const BAWAAN = {
  pengumuman: { tampil: false, bentuk: 'modal', judul: '', teks: '', aksi: 'tutup', tautan: '', tombol: '' },
  update: { terbaru: '', android: '', pc: '', catatan: '' },
  play: { tahap: 'tunggu', beta: '', toko: '', versi: '' },          // tunggu: ditinjau Google, beta: uji tertutup dibuka, rilis: sudah tayang
  bagian: Object.fromEntries(BAGIAN.map((b) => [b, true])),
  teks: {},
  sosial: { telegram: 'https://t.me/+TrlbK7LWbXI1NGQ9', tiktok: 'https://www.tiktok.com/@haqstudioid', instagram: 'https://www.instagram.com/haqstudioid/', youtube: 'https://www.youtube.com/@haqstudioid', github: 'https://github.com/ihsanbil/futsal-kampung' },
  // video YouTube buatan kreator (dicek satu-satu 31 Des 2026); yang pertama tampil di layar besar
  kreator: [
    { id: 'OzXLzbgOVgI', judul: '🔥 FUTSAL 27 APK GAME OFFLINE TERBARU! GRAFIS KEREN, MODE KARIER & MABAR WIFI! ⚽', channel: 'SUHU IDOFIE', tautan: 'https://www.youtube.com/@SUHUIDOFIE' },
    { id: 'LpQRYN7jP5o', judul: 'KEREN❗GAME FUTSAL 27 ANDROID OFFLINE GAMEPLAY', channel: '𝐢𝐛𝐳𝐱𝐱𝟑', tautan: 'https://www.youtube.com/@Ibnu_gaming3' },
    { id: 'NNoPeZ9glMA', judul: 'Rilis Game Futsal Dari Indonesia Coy! Wajib Main (Android Offline)', channel: 'adib bagus', tautan: 'https://www.youtube.com/@adib_bagus' },
    { id: 'EQgl5OLb6js', judul: 'FUTSAL 27 MOBILE Android Mode Offline & Online', channel: 'OtakGamerz', tautan: 'https://www.youtube.com/@OtakGamerz' },
    { id: 'Y85u0mhNLEQ', judul: 'FUTSAL 27 ANDROID TERBARU! GAME FUTSAL 3D GRAFIK REALISTIS – SERU BANGET!', channel: 'Alexandria', tautan: 'https://www.youtube.com/@Morbiush' },
  ],
  kreatorOtomatis: true,                        // video baru yang ditemukan di YouTube langsung tampil
  unduh: '',                                    // kosong: rilis terbaru di GitHub
  pc: true,                                     // unduhan versi PC dan cara pasangnya
  hitungan: true,                               // jumlah unduhan tampil di halaman
  donasi: { status: 'segera', tautan: '', jumlah: [1000, 5000, 10000, 25000, 50000, 100000], baris: 10, total: true },
  penalti: { lapangan: 'arena', kiper: 1 },
  seragam: { kaus: 'c8102e', celana: 'f4f4f4', aksen: 'f2b705', motif: 2 },
};

// Potong per huruf utuh, bukan per satuan UTF-16: emoji di batas potong
// tidak boleh meninggalkan separuh pasangan pengganti yang rusak.
const potong = (s, maks) => [...s].slice(0, maks).join('');
const kalimat = (v, maks) => (typeof v === 'string' ? potong(v.replace(/[\u0000-\u001f\u007f\u2028-\u202e\u2066-\u2069]+/g, ' ').trim(), maks) : '');
/** Seperti kalimat, tapi ganti barisnya dipertahankan. */
const paragraf = (v, maks) => (typeof v === 'string' ? potong(v.split(/\r\n?|\n/).map((b) => kalimat(b, maks)).join('\n').replace(/\n{3,}/g, '\n\n').trim(), maks) : '');
/** Hanya alamat https; kalau `rumah` diisi, hanya situs itu. */
const alamat = (v, rumah) => {
  let u;
  try { u = new URL(kalimat(v, 300)); } catch { return ''; }
  if (u.protocol !== 'https:' || u.username || u.password) return '';
  if (rumah && u.port) return '';   // situs resmi tidak memakai port lain
  return !rumah || rumah.some((r) => u.hostname === r || u.hostname.endsWith('.' + r)) ? u.href : '';
};
const angka = (v) => String(v ?? '').split('-')[0].split('.').map((n) => Number.parseInt(n, 10) || 0);
/** Urutan dua versi, sama aturannya dengan banding_versi di game: buntut "-test" diabaikan. */
export const banding = (a, b) => { const x = angka(a), y = angka(b); for (let i = 0; i < Math.max(x.length, y.length); i++) if ((x[i] ?? 0) !== (y[i] ?? 0)) return (x[i] ?? 0) - (y[i] ?? 0); return 0; };
/** Kabar versi untuk game. Yang wajib selalu versi terbaru (permintaan pemilik 31 Des 2026), jadi `minimum` ikut
 * rilis ini dan tidak bisa diisi. Tautan dan catatan dari panel dipakai selama diisi untuk rilis ini juga.
 * `play`: versi yang sudah tayang di Google Play; tinjauan Google bisa makan hari, jadi pemain dari sana
 * tidak boleh dikunci menunggu versi yang belum bisa mereka pasang. */
export const updateRilis = (u, { terbaru, catatan, play = '' }) => {
  const milikIni = u?.terbaru && banding(u.terbaru, terbaru) === 0;
  return { terbaru, minimum: terbaru, android: (milikIni && u.android) || '', pc: (milikIni && u.pc) || '', catatan: (milikIni && u.catatan) || catatan, play: { terbaru: play, minimum: play } };
};
/** Pengumuman rilis yang judulnya menyebut versi lama diganti kabar rilis ini. Pengumuman lain (donasi,
 * event, dan sebagainya) serta pilihan tampil atau tidaknya tetap milik panel. */
export const umumRilis = (p, terbaru, kabar) => { const v = /\d+\.\d+\.\d+/.exec(p?.judul ?? '')?.[0];
  if (v && banding(v, terbaru) < 0) return { ...p, ...kabar, aksi: 'unduh', tautan: '' };
  return p?.teks ? { ...p, teks: p.teks.replace(/Versi di bawah [\d.]+ wajib update untuk main Online dan Ranked\./, WAJIB_TERBARU) } : p; };
/** Pengumuman otomatis ikut tahap Play Store. Yang ditulis sendiri di panel dibiarkan. */
export const umumPlay = (p, tahap, { rilis, play }) => ([rilis, ...Object.values(play)].some((k) => k.teks === p?.teks) ? { ...p, ...play[tahap] } : p);
/** Kalimat aturan versi di pengumuman rilis. */
export const WAJIB_TERBARU = 'Online dan Ranked wajib memakai versi terbaru.';
const satuDari = (v, daftar, asal) => (daftar.includes(v) ? v : asal);
const ya = (v, asal) => (typeof v === 'boolean' ? v : asal);
/** Kiriman panel bisa berbentuk apa saja; bagian yang bukan objek polos
 * dianggap kosong, bukan membuat penyaringnya melempar galat 500. */
const objek = (v) => (v && typeof v === 'object' && !Array.isArray(v) ? v : {});

/** Saring kiriman panel. Hasilnya selalu lengkap dan aman; `salah` berisi isian yang ditolak supaya bisa ditunjukkan di panel. */
export function saring(k) {
  k = objek(k);
  const pengumuman = objek(k.pengumuman), update = objek(k.update),
    bagian = objek(k.bagian), sosial = objek(k.sosial),
    penalti = objek(k.penalti), seragam = objek(k.seragam), play = objek(k.play);
  const salah = {};
  const tautan = (letak, v, rumah, pesan) => {
    const s = kalimat(v, 300), u = s ? alamat(s, rumah) : '';
    if (s && !u) salah[letak] = pesan;
    return u;
  };
  const teks = {};
  for (const [n, v] of Object.entries(objek(k.teks)).slice(0, 120)) if (/^[a-z][a-z0-9-]{0,39}$/.test(n) && typeof v === 'string') teks[n] = kalimat(v, 500);

  const d = objek(k.donasi);
  const jumlah = Array.isArray(d.jumlah) ? [...new Set(d.jumlah.map(Number))].filter((n) => Number.isSafeInteger(n) && n >= 1000 && n <= 10_000_000).sort((a, b) => a - b).slice(0, 6) : [];
  if (Array.isArray(d.jumlah) && !jumlah.length) salah['donasi.jumlah'] = 'Isi minimal satu jumlah, dari Rp1.000 sampai Rp10.000.000.';
  const kreator = [];
  for (const v of Array.isArray(k.kreator) ? k.kreator : BAWAAN.kreator   /* setelan lama belum punya daftar ini */) {
    const { id, judul, channel, tautan: t } = objek(v), nama = kalimat(judul, 100), oleh = kalimat(channel, 60);
    if (kreator.length < TAMPIL && /^[\w-]{11}$/.test(id) && nama && oleh && !kreator.some((x) => x.id === id)) kreator.push({ id, judul: nama, channel: oleh, tautan: alamat(t, SOSIAL.youtube) });
  }
  const atur = {
    kreator,
    kreatorOtomatis: ya(k.kreatorOtomatis, true),
    pengumuman: {
      tampil: ya(pengumuman.tampil, false),
      bentuk: satuDari(pengumuman.bentuk, ['modal', 'baris'], 'modal'),
      judul: kalimat(pengumuman.judul, 60),
      teks: paragraf(pengumuman.teks, 400),
      aksi: satuDari(pengumuman.aksi, ['tutup', 'unduh', 'donasi', 'tautan'], pengumuman.tautan ? 'tautan' : 'tutup'),
      tautan: tautan('pengumuman.tautan', pengumuman.tautan, null, 'Tautannya harus diawali https://'),
      tombol: kalimat(pengumuman.tombol, 24),
    },
    update: {
      terbaru: kalimat(update.terbaru, 24).replace(/[^0-9A-Za-z.-]/g, ''),
      android: tautan('update.android', update.android, null, 'Tautannya harus diawali https://'),
      pc: tautan('update.pc', update.pc, null, 'Tautannya harus diawali https://'),
      catatan: paragraf(update.catatan, 400),
    },
    play: {
      tahap: satuDari(play.tahap, ['tunggu', 'beta', 'rilis'], 'tunggu'),
      beta: tautan('play.beta', play.beta, ['play.google.com'], 'Harus alamat play.google.com'),
      toko: tautan('play.toko', play.toko, ['play.google.com'], 'Harus alamat play.google.com'),
      versi: /^\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(kalimat(play.versi, 11)) ? kalimat(play.versi, 11) : '',
    },
    bagian: Object.fromEntries(BAGIAN.map((b) => [b, ya(bagian[b], true)])),
    teks,
    sosial: Object.fromEntries(Object.entries(SOSIAL).map(([n, r]) => [n, n in sosial ? tautan(`sosial.${n}`, sosial[n], r, `Harus alamat ${r[0]}`) : BAWAAN.sosial[n]])),
    unduh: tautan('unduh', k.unduh, null, 'Tautannya harus diawali https://'),
    pc: ya(k.pc, true),
    hitungan: ya(k.hitungan, true),
    donasi: {
      status: satuDari(d.status, ['sembunyi', 'segera', 'buka'], 'segera'),
      tautan: tautan('donasi.tautan', d.tautan, ['saweria.co'], 'Harus alamat halaman Saweria, misalnya https://saweria.co/nama'),
      jumlah: jumlah.length ? jumlah : BAWAAN.donasi.jumlah,
      baris: satuDari(d.baris, [5, 10, 20], 10),
      total: ya(d.total, true),
    },
    penalti: { lapangan: satuDari(penalti.lapangan, ['arena', 'gor', 'gang', 'gang_malam'], 'arena'), kiper: satuDari(penalti.kiper, [0, 1, 2], 1) },
    seragam: {
      ...Object.fromEntries(['kaus', 'celana', 'aksen'].map((b) => [b, typeof seragam[b] === 'string' && WARNA.test(seragam[b]) ? seragam[b] : BAWAAN.seragam[b]])),
      motif: satuDari(seragam.motif, [0, 1, 2, 9], 2),
    },
  };
  const u = atur.pengumuman;
  if (u.tampil && !u.teks) salah['pengumuman.teks'] = 'Isi dulu pengumumannya.';
  if (u.tampil && u.aksi === 'tautan' && !u.tautan) salah['pengumuman.tautan'] ??= 'Isi dulu tautannya, atau pilih tombol yang lain.';
  const p = atur.play;
  if (kalimat(play.versi, 30) && !p.versi) salah['play.versi'] = 'Tulis seperti 1.3.1';
  if (p.tahap === 'beta' && !p.beta) salah['play.beta'] ??= 'Tempel dulu tautan betanya.';
  if (p.tahap === 'rilis' && !p.toko) salah['play.toko'] ??= 'Tempel dulu alamatnya di Play Store.';
  if (p.tahap === 'rilis' && !p.versi) salah['play.versi'] ??= 'Isi dulu versi yang tayang di sana.';
  if (atur.donasi.status === 'buka' && !atur.donasi.tautan) salah['donasi.tautan'] ??= 'Isi dulu alamat halaman Saweria sebelum donasi dibuka.';
  return { atur, salah };
}

/** Stream key dari isian panel: boleh kuncinya saja, boleh seluruh alamat widget Saweria. */
export function ambilKunci(v) {
  const s = typeof v === 'string' ? v.trim() : '';
  const k = /[?&#]streamKey=([^&#\s]+)/i.exec(s)?.[1] ?? s;
  return /^[\w.-]{8,200}$/.test(k) ? k : '';
}
