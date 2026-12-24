// Isi panel admin (GET) dan simpan setelan (PUT).
import { invalidateByTag } from '@vercel/functions';
import { BAWAAN, saring } from '../_atur.js';
import { papan } from '../_donasi.js';
import { adaGudang, bacaAtur, bacaDonasi, bacaKunci, simpanAtur } from '../_gudang.js';
import { isi, jaga, jawab } from '../_pintu.js';

export async function GET(req) {
  const tolak = await jaga(req);
  if (tolak) return tolak;
  try {
    const [a, donasi, kunci] = await Promise.all([bacaAtur(), bacaDonasi(), bacaKunci()]);
    return jawab(200, { atur: a ? saring(a).atur : BAWAAN, donasi, papan: papan(donasi), kunci: Boolean(kunci), gudang: adaGudang() });
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'admin_baca_gagal', sebab: e.message }));
    return jawab(503, { sebab: 'gudang', pesan: 'Data belum bisa dibuka. Coba lagi.' });
  }
}

export async function PUT(req) {
  const tolak = await jaga(req);
  if (tolak) return tolak;
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  if (!adaGudang()) return jawab(503, { sebab: 'gudang', pesan: 'Penyimpanan belum dibuat' });
  const { atur, salah } = saring(d.atur);
  if (Object.keys(salah).length) return jawab(422, { salah, pesan: Object.values(salah)[0] });
  try {
    await simpanAtur(atur);
    await invalidateByTag('halaman').catch((e) => console.error('halaman', e.message));
    return jawab(200, { atur });
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'admin_simpan_gagal', sebab: e.message }));
    return jawab(500, { pesan: 'Gagal menyimpan. Coba lagi.' });
  }
}
