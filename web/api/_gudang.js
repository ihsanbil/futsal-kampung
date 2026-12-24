// Gudang data web: berkas JSON tertutup di Vercel Blob.
//   donasi.json  nomor donasi, nama, jumlah, waktu (email dan pesan tidak disimpan)
//   atur.json    setelan dari panel admin
//   kunci.json   stream key Saweria; tidak pernah dikirim balik ke peramban
import { BlobPreconditionFailedError, get, put } from '@vercel/blob';

export const adaGudang = () => Boolean(process.env.BLOB_READ_WRITE_TOKEN || process.env.BLOB_STORE_ID);

const berkas = (nama) => ({
  async baca() {
    const r = adaGudang() ? await get(nama, { access: 'private', useCache: false }) : null;
    if (!r) return { isi: null, etag: null };
    return { isi: JSON.parse(await new Response(r.stream).text()), etag: r.blob.etag };
  },
  /** false kalau berkasnya keburu diubah kiriman lain. */
  async simpan(isi, etag) {
    if (!adaGudang()) throw new Error('gudang belum dibuat');
    try {
      await put(nama, JSON.stringify(isi), { access: 'private', contentType: 'application/json', ...(etag ? { allowOverwrite: true, ifMatch: etag } : { allowOverwrite: false }) });
      return true;
    } catch (e) {
      if (e instanceof BlobPreconditionFailedError || (!etag && /already exists/i.test(e.message))) return false;
      throw e;
    }
  },
});
const DONASI = berkas('donasi.json'), ATUR = berkas('atur.json'), KUNCI = berkas('kunci.json');

/** Baca, ubah, simpan; diulang kalau ada yang menyimpan duluan. `kerja` mengembalikan isi baru, atau undefined kalau tidak ada yang berubah. */
async function ubah(buku, kerja) {
  for (let i = 0; i < 7; i++) {
    const { isi, etag } = await buku.baca();
    const baru = kerja(isi);
    if (baru === undefined) return false;
    if (await buku.simpan(baru, etag)) return true;
    await new Promise((r) => setTimeout(r, 40 * 2 ** i * (0.5 + Math.random())));
  }
  throw new Error('gudang terus berubah');
}

export const bacaDonasi = async () => (await DONASI.baca()).isi ?? [];
export const ubahDonasi = (kerja) => ubah(DONASI, (isi) => kerja(isi ?? []));
/** Tambahkan satu donasi. Aman dipanggil dua kali untuk donasi yang sama, dan aman kalau dua donasi datang bersamaan. */
export const tambah = (c, buku = DONASI) => ubah(buku, (isi) => ((isi ?? []).some((x) => x.id === c.id) ? undefined : [...(isi ?? []), c]));

export const bacaAtur = async () => (await ATUR.baca()).isi;
export const simpanAtur = (atur) => ubah(ATUR, () => atur);

export const bacaKunci = async () => process.env.SAWERIA_STREAM_KEY || (await KUNCI.baca()).isi?.saweria || '';
export const simpanKunci = (saweria) => ubah(KUNCI, (isi) => ({ ...isi, saweria }));
