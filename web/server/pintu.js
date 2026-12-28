// Pintu panel admin. Sandinya hanya ada di Cloudflare (rahasia ADMIN_SANDI).
// Kuenya token acak; di gudang hanya ada sidik jari token dan cap sandi yang tidak bisa ditebak tanpa token itu.
// Mengganti sandi membuat capnya tidak cocok lagi, jadi semua yang sedang masuk ikut keluar.
import { createHash, createHmac, randomBytes, timingSafeEqual } from 'node:crypto';

const KUE = '__Host-admin', LAMA = 7 * 24 * 3600, MINIMAL = 12;

export const jawab = (status, isi, kepala = {}) => Response.json(isi, { status, headers: { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', ...kepala } });

const kue = (isi, umur) => `${KUE}=${isi}; Path=/; Max-Age=${umur}; HttpOnly; Secure; SameSite=Strict`;
const sidik = (token) => createHash('sha256').update(token).digest('base64url');
const cap = (token, sandi) => createHmac('sha256', token).update(sandi).digest('base64url');
const sama = (a, b) => { const x = Buffer.from(a), y = Buffer.from(b); return x.length === y.length && timingSafeEqual(x, y); };
const tokenDari = (req) => new RegExp(`(?:^|;\\s*)${KUE}=([\\w-]{43})(?:;|$)`).exec(req.headers.get('cookie') ?? '')?.[1];
const tanpaSandi = (env) => ((env.ADMIN_SANDI ?? '').length >= MINIMAL ? null : jawab(503, { sebab: 'sandi', pesan: 'Sandi admin belum dipasang di Cloudflare' }));

export const asalSama = (req) => {
  // Asal sama berarti skema, host, dan port persis sama; http di host
  // yang sama bukan asal yang sama dengan halaman https.
  try { return new URL(req.headers.get('origin')).origin === new URL(req.url).origin; } catch { return false; }
};
/** Permintaan yang mengubah sesuatu harus datang dari halaman web ini sendiri. */
export const dariSini = (req) => asalSama(req) && (req.headers.get('sec-fetch-site') ?? 'same-origin') === 'same-origin';

/** Badan kiriman sebagai teks, berhenti membaca begitu melewati batas.
 * null kalau terlalu besar; jangan tampung kiriman raksasa dulu baru ditolak. */
export async function bacaTerbatas(req, maks) {
  if (Number(req.headers.get('content-length')) > maks) return null;
  if (!req.body) return '';
  const pembaca = req.body.getReader(), potongan = [];
  let total = 0;
  for (;;) {
    const { done, value } = await pembaca.read();
    if (done) break;
    total += value.byteLength;
    if (total > maks) { await pembaca.cancel().catch(() => {}); return null; }
    potongan.push(value);
  }
  const gabung = new Uint8Array(total);
  let letak = 0;
  for (const p of potongan) { gabung.set(p, letak); letak += p.byteLength; }
  return new TextDecoder().decode(gabung);
}

/** Isi kiriman JSON, paling besar 100 KB. */
export async function isi(req) {
  if (!/^application\/json\s*(;|$)/i.test(req.headers.get('content-type') ?? '')) return null;
  const t = await bacaTerbatas(req, 100_000);
  if (t === null) return null;
  try { const d = JSON.parse(t); return d && typeof d === 'object' ? d : null; } catch { return null; }
}

/** null kalau boleh lewat, selain itu jawaban penolakannya. */
export async function jaga(req, env, gudang) {
  const belum = tanpaSandi(env);
  if (belum) return belum;
  if (req.method !== 'GET' && !dariSini(req)) return jawab(403, { sebab: 'asal', pesan: 'Ditolak' });
  const token = tokenDari(req);
  const benar = token && sama(await gudang.sesi(sidik(token), Date.now()), cap(token, env.ADMIN_SANDI));
  return benar ? null : jawab(401, { sebab: 'masuk', pesan: 'Masuk dulu' });
}

export async function masuk(req, env, gudang) {
  const belum = tanpaSandi(env);
  if (belum) return belum;
  if (!dariSini(req)) return jawab(403, { sebab: 'asal', pesan: 'Ditolak' });
  const ip = req.headers.get('cf-connecting-ip') ?? '-', sekarang = Date.now();
  const tunggu = await gudang.coba(ip, sekarang);           // dihitung sebelum dicek, supaya tebakan yang datang bersamaan tidak lolos
  if (tunggu > 0) return jawab(429, { sebab: 'tunggu', pesan: `Terlalu sering salah. Coba lagi ${Math.ceil(tunggu / 60_000)} menit lagi.` });
  const d = await isi(req);
  const token = randomBytes(32).toString('base64url');
  const capnya = cap(token, env.ADMIN_SANDI);
  if (typeof d?.sandi !== 'string' || !sama(cap(token, d.sandi), capnya)) {
    console.warn(JSON.stringify({ kejadian: 'admin_salah_sandi' }));
    return jawab(401, { sebab: 'salah', pesan: 'Sandinya salah' });
  }
  await gudang.mulaiSesi(ip, sidik(token), capnya, sekarang, LAMA * 1000);
  return jawab(200, { pesan: 'Masuk' }, { 'Set-Cookie': kue(token, LAMA) });
}

export async function keluar(req, env, gudang) {
  await gudang.tutupSesi(sidik(tokenDari(req)));
  return jawab(200, { pesan: 'Keluar' }, { 'Set-Cookie': kue('', 0) });
}
