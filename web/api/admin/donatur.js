// Mengurus papan donatur: ganti nama, sembunyikan, catat donasi yang diterima langsung.
import { randomUUID } from 'node:crypto';
import { invalidateByTag } from '@vercel/functions';
import { papan, urus } from '../_donasi.js';
import { adaGudang, bacaDonasi, ubahDonasi } from '../_gudang.js';
import { isi, jaga, jawab } from '../_pintu.js';

export async function POST(req) {
  const tolak = await jaga(req);
  if (tolak) return tolak;
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  if (!adaGudang()) return jawab(503, { sebab: 'gudang', pesan: 'Penyimpanan belum dibuat' });
  const baru = { id: `langsung-${randomUUID()}`, waktu: new Date().toISOString() };
  try {
    let pesan = '';
    await ubahDonasi((daftar) => {
      const h = urus(daftar, d, baru);
      pesan = h.pesan ?? '';
      return h.daftar;
    });
    if (pesan) return jawab(422, { pesan });
    await invalidateByTag('halaman').catch((e) => console.error('halaman', e.message));
    const donasi = await bacaDonasi();
    return jawab(200, { donasi, papan: papan(donasi) });
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'admin_donatur_gagal', sebab: e.message }));
    return jawab(500, { pesan: 'Gagal menyimpan. Coba lagi.' });
  }
}
