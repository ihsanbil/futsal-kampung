// Pintu panel admin. Sandinya hanya ada di Vercel (ADMIN_SANDI). Mengganti sandi otomatis mengeluarkan semua yang sedang masuk.
import { createHmac, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';

const olah = promisify(scrypt);
const KUE = '__Host-admin', LAMA = 7 * 24 * 3600, MINIMAL = 12;
const JATAH = 5, TAHAN = 15 * 60_000;            // salah lima kali: tunggu 15 menit

export const jawab = (status, isi, kepala = {}) => Response.json(isi, { status, headers: { 'Cache-Control': 'no-store', ...kepala } });

export const adaSandi = () => (process.env.ADMIN_SANDI ?? '').length >= MINIMAL;
let simpanan = [];                               // [sandi, kunci turunannya]
const kunci = async () => {
  const s = process.env.ADMIN_SANDI;
  if (simpanan[0] !== s) simpanan = [s, await olah(s, 'futsal27-admin', 32)];
  return simpanan[1];
};
const cap = (k, sampai) => createHmac('sha256', k).update(`masuk:${sampai}`).digest('base64url');
const kue = (isi, umur) => `${KUE}=${isi}; Path=/; Max-Age=${umur}; HttpOnly; Secure; SameSite=Strict`;
const sama = (a, b) => a.length === b.length && timingSafeEqual(a, b);

/** Permintaan yang mengubah sesuatu harus datang dari halaman web ini sendiri. */
const dariSini = (req) => {
  const asal = req.headers.get('origin');
  let host = '';
  try { host = new URL(asal).host; } catch { return false; }
  return host === req.headers.get('host') && (req.headers.get('sec-fetch-site') ?? 'same-origin') === 'same-origin';
};

/** Isi kiriman JSON, paling besar 100 KB. */
export async function isi(req) {
  if (!/^application\/json\b/.test(req.headers.get('content-type') ?? '')) return null;
  const t = await req.text();
  if (t.length > 100_000) return null;
  try { const d = JSON.parse(t); return d && typeof d === 'object' ? d : null; } catch { return null; }
}

/** null kalau boleh lewat, selain itu jawaban penolakannya. */
export async function jaga(req) {
  if (!adaSandi()) return jawab(503, { sebab: 'sandi', pesan: 'Sandi admin belum dipasang di Vercel' });
  if (req.method !== 'GET' && !dariSini(req)) return jawab(403, { sebab: 'asal', pesan: 'Ditolak' });
  const m = new RegExp(`(?:^|;\\s*)${KUE}=(\\d+)\\.([\\w-]+)`).exec(req.headers.get('cookie') ?? '');
  const benar = m && Number(m[1]) > Date.now() && sama(Buffer.from(cap(await kunci(), m[1])), Buffer.from(m[2]));
  return benar ? null : jawab(401, { sebab: 'masuk', pesan: 'Masuk dulu' });
}

const gagal = new Map();                         // ip -> { n, sampai }
export async function masuk(req, sekarang = Date.now()) {
  if (!adaSandi()) return jawab(503, { sebab: 'sandi', pesan: 'Sandi admin belum dipasang di Vercel' });
  if (!dariSini(req)) return jawab(403, { sebab: 'asal', pesan: 'Ditolak' });
  const ip = req.headers.get('x-real-ip') ?? '-';
  if (gagal.size > 5000) for (const [k, g] of gagal) if (g.sampai < sekarang) gagal.delete(k);
  const g = gagal.get(ip);
  const kali = g && g.sampai > sekarang ? g.n : 0;
  if (kali >= JATAH) return jawab(429, { sebab: 'tunggu', pesan: `Terlalu sering salah. Coba lagi ${Math.ceil((g.sampai - sekarang) / 60_000)} menit lagi.` });
  gagal.set(ip, { n: kali + 1, sampai: sekarang + TAHAN });   // dihitung dulu, supaya tebakan yang datang bersamaan tidak lolos
  const d = await isi(req);
  const sandi = typeof d?.sandi === 'string' ? d.sandi.slice(0, 200) : '';
  if (!sama(await olah(sandi, 'futsal27-admin', 32), await kunci())) {
    console.warn(JSON.stringify({ kejadian: 'admin_salah_sandi', kali: kali + 1 }));
    return jawab(401, { sebab: 'salah', pesan: 'Sandinya salah' });
  }
  gagal.delete(ip);
  const sampai = sekarang + LAMA * 1000;
  return jawab(200, { pesan: 'Masuk' }, { 'Set-Cookie': kue(`${sampai}.${cap(await kunci(), sampai)}`, LAMA) });
}
export const keluar = () => jawab(200, { pesan: 'Keluar' }, { 'Set-Cookie': kue('', 0) });
