// Aturan donasi, tanpa jaringan dan tanpa penyimpanan supaya bisa diuji sendiri.
import { createHmac, timingSafeEqual } from 'node:crypto';

export const BARIS = 20;                 // sebanyak ini nama yang dikirim ke web
const NAMA_MAKS = 24;
const TANPA_NAMA = 'Seseorang';

/** Tanda tangan Saweria: HMAC-SHA256 dari lima isian yang disambung, kuncinya stream key. */
export function sah(d, tanda, kunci) {
  if (!kunci || typeof tanda !== 'string') return false;
  const isi = [d.version, d.id, d.amount_raw, d.donator_name, d.donator_email].join('');
  const benar = Buffer.from(createHmac('sha256', kunci).update(isi).digest('hex'));
  const kiriman = Buffer.from(tanda.toLowerCase());
  return benar.length === kiriman.length && timingSafeEqual(benar, kiriman);
}

/** Nama yang aman dipasang di papan: tanpa tautan, tanpa huruf aneh, tidak kepanjangan. */
export function rapikan(nama) {
  const n = String(nama ?? '').normalize('NFKC').replace(/[^\p{L}\p{N}\p{Emoji_Presentation} ._'&-]/gu, '').replace(/\s+/g, ' ').trim();
  if (!/[\p{L}\p{N}]/u.test(n) || /https?|www\.|\.(com|net|org|id|xyz|site|online|me|io|co|vip|link)\b/iu.test(n)) return TANPA_NAMA;
  const huruf = [...n];
  return huruf.length > NAMA_MAKS ? huruf.slice(0, NAMA_MAKS - 1).join('').trim() + '…' : n;
}

/** Kiriman Saweria menjadi satu catatan, atau null kalau bukan donasi sungguhan (misalnya tombol uji di Saweria). */
export function catatan(d) {
  const jumlah = Number(d.amount_raw);
  if (d.type !== 'donation' || typeof d.id !== 'string' || !/^[\w-]{8,64}$/.test(d.id) || /^[0-]+$/.test(d.id)) return null;
  if (!Number.isSafeInteger(jumlah) || jumlah <= 0) return null;
  const waktu = Date.parse(d.created_at);
  return { id: d.id, nama: rapikan(d.donator_name), jumlah, waktu: new Date(Number.isNaN(waktu) ? Date.now() : waktu).toISOString() };
}

/** Papan: donasi dengan nama yang sama dijumlahkan, terbesar di atas, yang lebih dulu menang kalau seri. Yang disembunyikan admin tidak ikut. */
export function papan(daftar, baris = BARIS) {
  const orang = new Map();
  for (const c of daftar) {
    if (c.sembunyi) continue;
    const kunci = c.nama.toLowerCase();
    const o = orang.get(kunci) ?? { nama: c.nama, jumlah: 0, kali: 0, sejak: c.waktu };
    o.jumlah += c.jumlah;
    o.kali += 1;
    if (c.waktu < o.sejak) o.sejak = c.waktu;
    orang.set(kunci, o);
  }
  const urut = [...orang.values()].sort((a, b) => b.jumlah - a.jumlah || (a.sejak < b.sejak ? -1 : 1));
  return {
    orang: urut.length,
    total: urut.reduce((n, o) => n + o.jumlah, 0),
    urutan: urut.slice(0, baris).map(({ nama, jumlah, kali }) => ({ nama, jumlah, kali })),
  };
}

/** Perintah panel admin atas daftar donasi. Donasi dari Saweria tidak bisa dihapus, hanya disembunyikan. */
export function urus(daftar, d, baru) {
  if (d.aksi === 'tambah') {
    const jumlah = Number(d.jumlah);
    if (!Number.isSafeInteger(jumlah) || jumlah < 1000 || jumlah > 100_000_000) return { pesan: 'Jumlahnya minimal Rp1.000' };
    return { daftar: [...daftar, { ...baru, nama: rapikan(d.nama), jumlah, langsung: true }] };
  }
  const c = daftar.find((x) => x.id === d.id);
  if (!c) return { pesan: 'Donasinya tidak ditemukan' };
  if (d.aksi === 'hapus') return c.langsung ? { daftar: daftar.filter((x) => x !== c) } : { pesan: 'Donasi dari Saweria hanya bisa disembunyikan' };
  if (d.aksi !== 'ubah') return { pesan: 'Perintahnya tidak dikenal' };
  const hasil = { ...c };
  if (typeof d.nama === 'string') hasil.nama = rapikan(d.nama);
  if (typeof d.sembunyi === 'boolean') hasil.sembunyi = d.sembunyi;
  return { daftar: daftar.map((x) => (x === c ? hasil : x)) };
}
