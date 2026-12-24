// Aturan komentar, tanpa jaringan dan tanpa penyimpanan supaya bisa diuji sendiri. Komentar langsung tayang, jadi yang jelas mengganggu ditolak di sini.
import { rapikan } from './donasi.js';

export const JENIS = ['saran', 'kritik'], SEHALAMAN = 20;
const PANJANG = 500, BARIS = 12;
const TAUTAN = /https?:|www\.|\b[a-z0-9-]+\.(com|net|org|id|xyz|site|vip|io)\b|\b[a-z0-9-]+\.[a-z]{2,10}\/\w/iu;      // "bagus.online dong" bukan tautan, jadi akhiran seperti itu hanya ditolak kalau diikuti garis miring
const NOMOR = /(?:\+?62|\b0)[\s.-]?8(?:[\s.-]?\d){7,}/;
const JUDI = /\b(slot\s*(gacor|online|88|777)|gacor|maxwin|togel|toto\s*macau|judi\s*online|(situs|link|bandar)\s*(slot|judi|bola)|scatter\s*hitam)\b/iu;
const KASAR = /\b(k[o0]nt[o0]l|m[e3]m[e3]k|ng[e3]nt[o0]t|j[e3]mbut|p[e3]p[e3]k|itil|l[o0]nt[e3]|p[e3]r[e3]k|b[a4]ngs[a4]t|[a4]nj[i1]ng|j[a4]nc[o0]k|f+u+c+k\w*|n[i1]gg\w+)\b/iu;
const PEMBUAT = /haq\s*studio|bilhaq|pembuat|developer|\badmin\b|\bofficial\b|\bresmi\b/iu;

/** Buang huruf kendali, huruf tak terlihat, dan tanda yang ditumpuk; baris kosong berderet dirapatkan. */
const bersih = (v) => (typeof v !== 'string' ? '' : v.normalize('NFC').replace(/\r\n?/g, '\n').replace(/\t/g, ' ').replace(/[^\P{C}\n\u200d]/gu, '').replace(/(\p{M}{2})\p{M}+/gu, '$1')
  .split('\n').map((b) => b.replace(/\s+/g, ' ').trim()).join('\n').replace(/\n{3,}/g, '\n\n').trim());
const terlaluPanjang = (isi) => [...isi].length > PANJANG || isi.split('\n').length > BARIS;

/** Kiriman pengunjung menjadi { komentar } atau { salah: 'alasannya' }. */
export function periksa(d) {
  const isi = bersih(d?.isi), asal = bersih(d?.nama), nama = rapikan(asal);
  if ((isi.match(/[\p{L}\p{N}]/gu) ?? []).length < 3) return { salah: 'Tulis dulu komentarmu.' };
  if (terlaluPanjang(isi)) return { salah: `Komentarnya kepanjangan. Paling banyak ${PANJANG} huruf dan ${BARIS} baris.` };
  if (TAUTAN.test(isi)) return { salah: 'Tautan tidak bisa dikirim di sini.' };
  if (NOMOR.test(isi) || NOMOR.test(asal)) return { salah: 'Jangan tulis nomor HP di sini, semua orang bisa melihatnya.' };
  if (JUDI.test(isi) || JUDI.test(asal)) return { salah: 'Komentar ini terbaca sebagai promosi.' };
  if (KASAR.test(isi) || KASAR.test(asal)) return { salah: 'Pakai kata yang sopan, ya. Kritik pedas boleh.' };
  if (PEMBUAT.test(nama)) return { salah: 'Nama itu khusus pembuat game. Pakai nama lain.' };
  return { komentar: { nama, isi, jenis: JENIS.includes(d?.jenis) ? d.jenis : 'saran' } };
}

/** Balasan pembuat dari panel. Tautan boleh. Kosong berarti balasannya dihapus. */
export function balasan(v) {
  const isi = bersih(v);
  return terlaluPanjang(isi) ? null : isi;
}
