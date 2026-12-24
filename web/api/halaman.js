// Isi halaman web yang bisa berubah: setelan dari panel admin dan papan donatur.
import { BAWAAN, saring } from './_atur.js';
import { papan } from './_donasi.js';
import { adaGudang, bacaAtur, bacaDonasi } from './_gudang.js';

export async function GET() {
  try {
    if (!adaGudang()) return Response.json({ atur: BAWAAN, papan: papan([]) }, { headers: { 'Cache-Control': 'no-store' } });
    const [a, daftar] = await Promise.all([bacaAtur(), bacaDonasi()]);
    const atur = a ? saring(a).atur : BAWAAN;
    return Response.json({ atur, papan: papan(daftar, atur.donasi.baris) }, {
      // disimpan di CDN dan dibuang begitu ada donasi atau setelan baru, jadi gudangnya jarang dibuka
      headers: { 'Cache-Control': 'public, max-age=0, must-revalidate', 'Vercel-CDN-Cache-Control': 'public, max-age=3600, stale-while-revalidate=86400', 'Vercel-Cache-Tag': 'halaman' },
    });
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'halaman_gagal', sebab: e.message }));
    return Response.json({ pesan: 'Belum bisa dibuka' }, { status: 503, headers: { 'Cache-Control': 'no-store' } });
  }
}
