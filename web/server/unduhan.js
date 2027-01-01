// Aturan hitungan unduhan, tanpa jaringan dan tanpa penyimpanan supaya bisa diuji sendiri.
// Satu perangkat dihitung sekali. Penandanya kue di perangkat itu; kalau kuenya dihapus atau memakai jendela samaran, dikenali dari alamat internet dan tipe HP-nya.
// Unduhannya sendiri tidak pernah dihalangi, yang ini hanya menentukan dihitung atau tidak.
import { createHash, randomBytes } from 'node:crypto';
import { WAJIB_TERBARU } from './atur.js';

const REPO = 'https://github.com/ihsanbil/futsal-kampung/releases', KUE = '__Host-hp';
/** Unduhan yang tercatat di GitHub untuk APK 0.7.1 sebelum hitungan ini ada (25 Des 2026). GitHub menghitung permintaan berkas, bukan perangkat, jadi di halaman tertulis "kali diunduh". */
export const DARI_GITHUB = 5227;
export const TERBARU = `${REPO}/latest`;
const BOT = /(?<!cu)bot|crawl|spider|slurp|preview|facebookexternalhit|whatsapp\/|curl|wget|python|java\/|okhttp|go-http|\bnode\b|axios|undici|scrapy|headless|phantom|selenium|playwright|puppeteer|lighthouse/i;          // CUBOT itu merek HP
/** Alamat milik pusat data, bukan orang. Cloudflare tidak termasuk karena dipakai aplikasi 1.1.1.1 di HP. */
const PUSAT_DATA = /amazon|aws|google (cloud|llc)|microsoft|digital ?ocean|ovh|hetzner|linode|akamai|vultr|choopa|contabo|alibaba|tencent|huawei cloud|oracle|leaseweb|m247|datacamp|scaleway|hostinger|hosting|colo(cation|crossing)|data ?cent(er|re)|\bvps\b/i;

/** Nama berkas APK mengikuti alur rilis di .github/workflows/apk.yml. */
export const alamatApk = (versi) => (/^\d+\.\d+\.\d+$/.test(versi ?? '') ? `${REPO}/download/v${versi}/futsal-27-${versi}.apk` : TERBARU);
/** Versi resmi PC dan Android. Tautan cadangannya di index.html harus sama. */
export const TEST = '1.3.1';
export const CATATAN = 'Lebih enteng di HP, tombol lebih besar, kiper lebih halus.';
/** Menggantikan pengumuman di panel yang judulnya masih menyebut versi lama. Dibaca juga pemain yang sudah update. */
export const KABAR_RILIS = { judul: `Versi ${TEST} sudah rilis`,
  teks: `Lebih enteng di HP, tombol dan tulisan lebih besar, gerakan kiper lebih halus, dan tendangan cungkil sudah dibetulkan. Kalau masih lemot, tekan Kirim laporan di game.\n\n${WAJIB_TERBARU}` };
const BETA = { aksi: 'tautan', tautan: 'https://haqstudio.my.id/beta/' };
/** Pengganti KABAR_RILIS menurut tahap Play Store di panel (tab Rilis). */
export const KABAR_PLAY = {
  tunggu: { ...BETA, judul: 'Open beta FUTSAL 27 di Play Store', tombol: 'Lihat cara ikut',
    teks: 'FUTSAL 27 sedang disiapkan masuk Play Store, dan kami butuh penguji.\n\nGabung grup Google kami dulu, lalu tautan betanya dikirim lewat email grup. Cara ikut serta syarat dan ketentuannya ada di haqstudio.my.id/beta' },
  beta: { ...BETA, judul: 'Open beta FUTSAL 27 sudah dibuka', tombol: 'Ikut beta',
    teks: 'FUTSAL 27 sudah bisa dicoba dari Play Store.\n\nGabung grup Google kami, buka tautan betanya, lalu pasang gamenya. Cara ikut serta syarat dan ketentuannya ada di haqstudio.my.id/beta' },
  rilis: { ...KABAR_RILIS, aksi: 'unduh', tautan: '', tombol: '' },
};
export const BERKAS_TEST = { windows: `${REPO}/download/v${TEST}/futsal-27-${TEST}-windows.zip`, test: `${REPO}/download/v${TEST}/futsal-27-${TEST}.apk`, iphone: `${REPO}/download/v${TEST}/futsal-27-${TEST}-iphone.ipa` };
export const versiDari = (alamat) => /\/releases\/tag\/v(\d+\.\d+\.\d+)$/.exec(alamat ?? '')?.[1] ?? '';

/** Tipe HP, misalnya "SM-A155F". Peramban dalam aplikasi menulisnya di User-Agent, Chrome mengirimnya terpisah. */
export function tipe(kepala) {
  const ua = kepala.get('user-agent') ?? '', dariUa = /Android[^;)]*;\s*(?:[a-z]{2}-[a-z]{2};\s*)?([^;)]+?)\s*(?:Build\/|[;)])/.exec(ua)?.[1] ?? '';
  const nama = (kepala.get('sec-ch-ua-model') ?? '').replace(/"/g, '').trim() || (dariUa === 'K' || dariUa === 'wv' ? '' : dariUa);
  return (nama || ['Android', 'iPhone', 'iPad', 'Windows', 'Macintosh', 'CrOS', 'Linux'].find((n) => ua.includes(n)) || 'lain').toUpperCase().slice(0, 60);
}

/** Orang yang menekan tombol unduh di web ini, bukan bot, bukan tautan yang dibuka dari luar. */
export function layak(kepala, cf, rumah) {
  const ua = kepala.get('user-agent') ?? '', situs = kepala.get('sec-fetch-site');
  if (ua.length < 20 || BOT.test(ua) || PUSAT_DATA.test(cf?.asOrganization ?? '')) return false;
  if (/prefetch|prerender/i.test((kepala.get('sec-purpose') ?? '') + (kepala.get('purpose') ?? ''))) return false;
  if (situs) return situs === 'same-origin';
  try { return new URL(kepala.get('referer')).host === rumah; } catch { return false; }
}

export const sidikKue = (token) => createHash('sha256').update(token).digest('base64url');
export const kueDari = (kepala) => new RegExp(`(?:^|;\\s*)${KUE}=([\\w-]{22})(?:;|$)`).exec(kepala.get('cookie') ?? '')?.[1] ?? '';
export const kueBaru = () => randomBytes(16).toString('base64url');
/** Umur kue penanda perangkat. Baris perangkatnya di gudang dilupakan
 * sesudah umur ini juga: peramban sudah tidak mengirim kuenya, jadi
 * mengingat sidiknya lebih lama tidak mengenali siapa siapa lagi. */
export const UMUR_KUE = 400 * 24 * 3600_000;
export const tulisKue = (token) => `${KUE}=${token}; Path=/; Max-Age=${UMUR_KUE / 1000}; HttpOnly; Secure; SameSite=Lax`;
