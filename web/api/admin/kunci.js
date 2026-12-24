// Menyimpan stream key Saweria. Kuncinya hanya bisa diganti, tidak bisa dibaca lagi dari panel.
import { ambilKunci } from '../_atur.js';
import { adaGudang, simpanKunci } from '../_gudang.js';
import { isi, jaga, jawab } from '../_pintu.js';

export async function PUT(req) {
  const tolak = await jaga(req);
  if (tolak) return tolak;
  const kunci = ambilKunci((await isi(req))?.kunci);
  if (!kunci) return jawab(422, { pesan: 'Itu bukan kunci Saweria. Tempel alamat widget Alert, atau kuncinya saja.' });
  if (!adaGudang()) return jawab(503, { sebab: 'gudang', pesan: 'Penyimpanan belum dibuat' });
  try {
    await simpanKunci(kunci);
    return jawab(200, { kunci: true });
  } catch (e) {
    console.error(JSON.stringify({ kejadian: 'admin_kunci_gagal', sebab: e.message }));
    return jawab(500, { pesan: 'Gagal menyimpan. Coba lagi.' });
  }
}
