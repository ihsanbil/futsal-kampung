// Dipanggil Saweria setiap ada donasi. Alamat ini dipasang di Saweria: https://futsal27.vercel.app/api/saweria
import { invalidateByTag } from '@vercel/functions';
import { catatan, sah } from './_donasi.js';
import { tambah } from './_gudang.js';

const jawab = (status, pesan) => Response.json({ pesan }, { status });

export async function POST(req) {
  const kunci = process.env.SAWERIA_STREAM_KEY;
  if (!kunci) return jawab(503, 'Donasi belum dibuka');
  const teks = await req.text();
  if (teks.length > 20000) return jawab(413, 'Terlalu besar');
  let d;
  try { d = JSON.parse(teks); } catch { return jawab(400, 'Bukan JSON'); }
  if (!d || typeof d !== 'object' || !sah(d, req.headers.get('saweria-callback-signature'), kunci)) return jawab(401, 'Tanda tangan salah');
  const c = catatan(d);
  if (!c) return jawab(200, 'Bukan donasi, dilewati');
  try {
    const baru = await tambah(c);
    if (baru) await invalidateByTag('papan').catch((e) => console.error('papan', e.message));
    console.log(JSON.stringify({ kejadian: 'donasi', id: c.id, jumlah: c.jumlah, baru }));
    return jawab(200, baru ? 'Tercatat' : 'Sudah tercatat');
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'donasi_gagal', id: c.id, sebab: e.message }));
    return jawab(500, 'Gagal mencatat');
  }
}
