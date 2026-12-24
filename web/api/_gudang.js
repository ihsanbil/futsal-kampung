// Buku donasi: satu berkas JSON tertutup di Vercel Blob. Isinya nomor donasi, nama, jumlah, dan waktu. Email tidak disimpan.
import { BlobPreconditionFailedError, get, put } from '@vercel/blob';

const BUKU = 'donasi.json';

export async function baca() {
  const r = await get(BUKU, { access: 'private', useCache: false });
  if (!r) return { daftar: [], etag: null };
  return { daftar: JSON.parse(await new Response(r.stream).text()), etag: r.blob.etag };
}

/** false kalau bukunya keburu diubah kiriman lain. */
async function simpan(daftar, etag) {
  try {
    await put(BUKU, JSON.stringify(daftar), { access: 'private', contentType: 'application/json', ...(etag ? { allowOverwrite: true, ifMatch: etag } : { allowOverwrite: false }) });
    return true;
  } catch (e) {
    if (e instanceof BlobPreconditionFailedError || (!etag && /already exists/i.test(e.message))) return false;
    throw e;
  }
}

/** Tambahkan satu catatan. Aman dipanggil dua kali untuk donasi yang sama, dan aman kalau dua donasi datang bersamaan. */
export async function tambah(c, buku = { baca, simpan }) {
  for (let i = 0; i < 7; i++) {
    const { daftar, etag } = await buku.baca();
    if (daftar.some((x) => x.id === c.id)) return false;
    if (await buku.simpan([...daftar, c], etag)) return true;
    await new Promise((r) => setTimeout(r, 40 * 2 ** i * (0.5 + Math.random())));
  }
  throw new Error('buku donasi terus berubah');
}
