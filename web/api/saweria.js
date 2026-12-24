// Dipanggil Saweria setiap ada donasi. Alamat ini dipasang di Saweria: https://futsal27.vercel.app/api/saweria
import { invalidateByTag } from '@vercel/functions';
import { catatan, sah } from './_donasi.js';
import { bacaKunci, tambah } from './_gudang.js';

const jawab = (status, pesan) => Response.json({ pesan }, { status });

export async function POST(req) {
  const teks = await req.text();
  if (teks.length > 20000) return jawab(413, 'Terlalu besar');
  const tanda = req.headers.get('saweria-callback-signature');
  if (!/^[0-9a-f]{64}$/i.test(tanda ?? '')) return jawab(401, 'Tanda tangan salah');
  let d, kunci;
  try { d = JSON.parse(teks); } catch { return jawab(400, 'Bukan JSON'); }
  try { kunci = await bacaKunci(); } catch (e) {
    console.error(JSON.stringify({ kejadian: 'kunci_gagal', sebab: e.message }));
    return jawab(500, 'Coba lagi');
  }
  if (!kunci) return jawab(503, 'Donasi belum dibuka');
  if (!d || typeof d !== 'object' || !sah(d, tanda, kunci)) return jawab(401, 'Tanda tangan salah');
  const c = catatan(d);
  if (!c) return jawab(200, 'Bukan donasi, dilewati');
  try {
    const baru = await tambah(c);
    if (baru) await invalidateByTag('halaman').catch((e) => console.error('halaman', e.message));
    console.log(JSON.stringify({ kejadian: 'donasi', id: c.id, jumlah: c.jumlah, baru }));
    return jawab(200, baru ? 'Tercatat' : 'Sudah tercatat');
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'donasi_gagal', id: c.id, sebab: e.message }));
    return jawab(500, 'Gagal mencatat');
  }
}
