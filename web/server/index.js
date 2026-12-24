// Server web Futsal 27 di Cloudflare. Berkas halaman dikirim langsung oleh Cloudflare; yang lewat sini hanya /api/.
import { ambilKunci, saring } from './atur.js';
import { catatan, rapikan, sah } from './donasi.js';
import { isi, jaga, jawab, keluar, masuk } from './pintu.js';
export { Gudang } from './gudang.js';

/** Dipanggil Saweria setiap ada donasi. */
async function saweria(req, env, gudang) {
  const teks = await req.text();
  if (teks.length > 20000) return jawab(413, { pesan: 'Terlalu besar' });
  const tanda = req.headers.get('saweria-callback-signature');
  if (!/^[0-9a-f]{64}$/i.test(tanda ?? '')) return jawab(401, { pesan: 'Tanda tangan salah' });
  let d;
  try { d = JSON.parse(teks); } catch { return jawab(400, { pesan: 'Bukan JSON' }); }
  const kunci = await gudang.kunci();
  if (!kunci) return jawab(503, { pesan: 'Donasi belum dibuka' });
  if (!d || typeof d !== 'object' || !sah(d, tanda, kunci)) return jawab(401, { pesan: 'Tanda tangan salah' });
  const c = catatan(d);
  if (!c) return jawab(200, { pesan: 'Bukan donasi, dilewati' });
  const baru = await gudang.tambah(c);
  console.log(JSON.stringify({ kejadian: 'donasi', id: c.id, jumlah: c.jumlah, baru }));
  return jawab(200, { pesan: baru ? 'Tercatat' : 'Sudah tercatat' });
}

async function simpanAtur(req, env, gudang) {
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  const { atur, salah } = saring(d.atur);
  if (Object.keys(salah).length) return jawab(422, { salah, pesan: Object.values(salah)[0] });
  await gudang.simpanAtur(atur);
  return jawab(200, { atur });
}

/** Kunci Saweria hanya bisa diganti, tidak bisa dibaca lagi dari panel. */
async function simpanKunci(req, env, gudang) {
  const kunci = ambilKunci((await isi(req))?.kunci);
  if (!kunci) return jawab(422, { pesan: 'Itu bukan kunci Saweria. Tempel alamat widget Alert, atau kuncinya saja.' });
  await gudang.simpanKunci(kunci);
  return jawab(200, { kunci: true });
}

/** Mengurus papan donatur: catat donasi langsung, ganti nama, sembunyikan, hapus. */
async function urusDonatur(req, env, gudang) {
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  const id = typeof d.id === 'string' ? d.id : '';
  if (d.aksi === 'tambah') {
    const jumlah = Number(d.jumlah);
    if (!Number.isSafeInteger(jumlah) || jumlah < 1000 || jumlah > 100_000_000) return jawab(422, { pesan: 'Jumlahnya minimal Rp1.000' });
    await gudang.tambah({ id: `langsung-${crypto.randomUUID()}`, nama: rapikan(d.nama), jumlah, waktu: new Date().toISOString() }, true);
  } else if (d.aksi === 'ubah') {
    if (!(await gudang.ubah(id, typeof d.nama === 'string' ? rapikan(d.nama) : null, typeof d.sembunyi === 'boolean' ? d.sembunyi : null))) return jawab(422, { pesan: 'Donasinya tidak ditemukan' });
  } else if (d.aksi === 'hapus') {
    if (!(await gudang.hapus(id))) return jawab(422, { pesan: 'Donasi dari Saweria hanya bisa disembunyikan' });
  } else return jawab(422, { pesan: 'Perintahnya tidak dikenal' });
  const { donasi, papan } = await gudang.panel();
  return jawab(200, { donasi, papan });
}

const TERBUKA = {
  'GET /api/halaman': async (req, env, gudang) => jawab(200, await gudang.halaman()),
  'POST /api/saweria': saweria,
  'POST /api/admin/masuk': masuk,
};
const DIJAGA = {
  'GET /api/admin': async (req, env, gudang) => jawab(200, await gudang.panel()),
  'PUT /api/admin': simpanAtur,
  'PUT /api/admin/kunci': simpanKunci,
  'POST /api/admin/donatur': urusDonatur,
  'DELETE /api/admin/masuk': keluar,
};

export default {
  async fetch(req, env) {
    const { pathname } = new URL(req.url), rute = `${req.method} ${pathname}`;
    const terbuka = Object.hasOwn(TERBUKA, rute) && TERBUKA[rute], dijaga = Object.hasOwn(DIJAGA, rute) && DIJAGA[rute];
    if (!terbuka && !dijaga) return jawab(404, { pesan: 'Tidak ada' });
    try {
      const gudang = env.GUDANG.getByName('utama', { locationHint: 'apac' });
      return (dijaga && (await jaga(req, env, gudang))) || (await (terbuka || dijaga)(req, env, gudang));
    } catch (e) {
      console.error(JSON.stringify({ kejadian: 'gagal', rute, sebab: e.message }));
      return jawab(500, { pesan: 'Servernya sedang bermasalah. Coba lagi.' });
    }
  },
};
