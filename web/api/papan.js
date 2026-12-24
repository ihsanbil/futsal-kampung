// Isi papan donatur untuk halaman web.
import { papan } from './_donasi.js';
import { baca } from './_gudang.js';

export async function GET() {
  try {
    return Response.json(papan((await baca()).daftar), {
      // disimpan di CDN dan dibuang begitu ada donasi baru, jadi gudangnya jarang dibuka
      headers: { 'Cache-Control': 'public, max-age=0, must-revalidate', 'Vercel-CDN-Cache-Control': 'public, max-age=900, stale-while-revalidate=86400', 'Vercel-Cache-Tag': 'papan' },
    });
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'papan_gagal', sebab: e.message }));
    return Response.json({ pesan: 'Papan belum bisa dibuka' }, { status: 503, headers: { 'Cache-Control': 'no-store' } });
  }
}
