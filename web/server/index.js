// Server web Futsal 27 di Cloudflare. Berkas halaman dikirim langsung oleh Cloudflare; yang lewat sini hanya /api/.
import { ambilKunci, banding, saring } from './atur.js';
import { catatan, rapikan, sah } from './donasi.js';
import { balasan, periksa } from './komentar.js';
import { periksaLaporan } from './laporan.js';
import { cariVideo, telusuri } from './video.js';
import { asalSama, bacaTerbatas, dariSini, isi, jaga, jawab, keluar, masuk } from './pintu.js';
import { golongan } from './galat.js';
import { kendaliGame } from './game.js';
import { urusServer } from './pasang.js';
import { pemain } from './pemain.js';
import { alamatApk, BERKAS_TEST, kueBaru, kueDari, layak, sidikKue, TERBARU, TEST, tipe, tulisKue, versiDari } from './unduhan.js';
export { Gudang } from './gudang.js';

/** Dipanggil Saweria setiap ada donasi. */
async function saweria(req, env, gudang) {
  const teks = await bacaTerbatas(req, 20_000);
  if (teks === null) return jawab(413, { pesan: 'Terlalu besar' });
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
  if (banding(atur.play.versi, TEST) > 0) salah['play.versi'] = `Rilis terbaru baru ${TEST}`;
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
  let idBaru = '';
  if (d.aksi === 'tambah') {
    const jumlah = Number(d.jumlah);
    if (!Number.isSafeInteger(jumlah) || jumlah < 1000 || jumlah > 100_000_000) return jawab(422, { pesan: 'Jumlahnya minimal Rp1.000' });
    idBaru = `langsung-${crypto.randomUUID()}`;
    await gudang.tambah({ id: idBaru, nama: rapikan(d.nama), jumlah, waktu: new Date().toISOString() }, true);
  } else if (d.aksi === 'ubah') {
    if (!(await gudang.ubah(id, typeof d.nama === 'string' ? rapikan(d.nama) : null, typeof d.sembunyi === 'boolean' ? d.sembunyi : null))) return jawab(422, { pesan: 'Donasinya tidak ditemukan' });
  } else if (d.aksi === 'hapus') {
    if (!(await gudang.hapus(id))) return jawab(422, { pesan: 'Donasi dari Saweria hanya bisa disembunyikan' });
  } else return jawab(422, { pesan: 'Perintahnya tidak dikenal' });
  // Halaman pertama saja, bukan semua donasi; `diubah` baris yang baru
  // diurus supaya panel bisa memperbarui salinan lamanya yang sudah
  // termuat lebih jauh dari halaman pertama.
  const diubah = d.aksi === 'hapus' ? null : await gudang.satuDonasi(idBaru || id);
  return jawab(200, { ...(await gudang.donasiPanel()), papan: await gudang.papanDonasi(), diubah });
}

/** Halaman donasi berikutnya untuk panel. Kursornya dari jawaban
 * sebelumnya; bentuk rusak ditolak, isinya tetap parameter terikat. */
async function bacaDonatur(req, env, gudang) {
  const mentah = new URL(req.url).searchParams.get('kursor');
  if (mentah === null) return jawab(200, await gudang.donasiPanel());
  const cocok = /^([^|]{1,40})\|(\d{1,15})$/.exec(mentah), urut = Number(cocok?.[2]);
  if (!cocok || Number.isNaN(Date.parse(cocok[1])) || !Number.isSafeInteger(urut) || urut <= 0) return jawab(422, { pesan: 'Daftar donasinya sudah berubah. Muat ulang panelnya.' });
  return jawab(200, await gudang.donasiPanel({ waktu: cocok[1], urut }));
}

/** Sambungan yang mengabarkan komentar baru dan papan donatur ke halaman yang sedang terbuka. */
async function langsung(req, env, gudang) {
  if (req.headers.get('upgrade')?.toLowerCase() !== 'websocket') return jawab(426, { pesan: 'Hanya untuk WebSocket' });
  if (!asalSama(req)) return jawab(403, { pesan: 'Ditolak' });
  return gudang.fetch(req);
}

/** Versi terbaru di GitHub, dicek paling sering tiap 10 menit. Kalau GitHub tidak menjawab, dipakai yang terakhir diketahui. */
async function versiTerbaru(gudang, { versi, dicek }) {
  if (Date.now() - dicek < 10 * 60_000) return versi;
  const baru = await fetch(TERBARU, { method: 'HEAD', redirect: 'manual', signal: AbortSignal.timeout(3000) }).then((r) => versiDari(r.headers.get('location'))).catch(() => '');
  await gudang.simpanVersi(baru || versi, Date.now());
  return baru || versi;
}

/** Tombol unduh: hitung perangkatnya sekali, lalu teruskan ke APK stabil, atau ke berkas versi test kalau ?berkas=windows atau ?berkas=test. Apa pun yang terjadi, orangnya tetap sampai ke berkasnya. */
async function unduh(req, env, gudang) {
  const berkas = new URL(req.url).searchParams.get('berkas'), test = Object.hasOwn(BERKAS_TEST, berkas ?? '') ? BERKAS_TEST[berkas] : '';
  const kepala = new Headers({ 'Cache-Control': 'no-store', 'X-Robots-Tag': 'noindex', Location: test || TERBARU });
  try {
    if (!test) {
      const tujuan = await gudang.tujuan();
      const versi = tujuan.tautan ? '' : await versiTerbaru(gudang, tujuan);
      // simpanan bisa tertinggal 10 menit, padahal versi lama sudah terkunci dari Online begitu web ini tayang
      kepala.set('Location', tujuan.tautan || alamatApk(versi && banding(versi, TEST) < 0 ? TEST : versi));
    }
    if (layak(req.headers, req.cf, new URL(req.url).host)) {
      const token = kueDari(req.headers) || kueBaru();
      if (await gudang.hitungUnduhan(sidikKue(token), req.headers.get('cf-connecting-ip') ?? '-', tipe(req.headers), Date.now())) kepala.set('Set-Cookie', tulisKue(token));
    }
  } catch (e) { console.error(JSON.stringify({ kejadian: 'gagal', rute: 'unduh', sebab: e.message })); }
  return new Response(null, { status: 302, headers: kepala });
}

const bacaKomentar = async (req, env, gudang) => jawab(200, await gudang.komentar(nomor(new URL(req.url).searchParams.get('sebelum')) || undefined));

async function kirimKomentar(req, env, gudang) {
  if (!dariSini(req)) return jawab(403, { pesan: 'Ditolak' });
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  const { komentar, salah } = periksa(d);
  if (salah) return jawab(422, { pesan: salah });
  const r = await gudang.kirimKomentar(komentar, req.headers.get('cf-connecting-ip') ?? '-', Date.now());
  if (r.tutup) return jawab(403, { pesan: 'Kolom komentarnya sedang ditutup.' });
  if (r.ganda) return jawab(409, { pesan: 'Komentar itu sudah terkirim.' });
  if (r.tunggu) return jawab(429, { pesan: `Pelan-pelan. Bisa kirim lagi ${Math.ceil(r.tunggu / 60_000)} menit lagi.` });
  return jawab(201, { komentar: r.komentar });
}

async function urusKomentar(req, env, gudang) {
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  const id = nomor(d.id);
  let ada;
  if (d.aksi === 'balas') {
    const b = balasan(d.isi);
    if (b === null) return jawab(422, { pesan: 'Balasannya kepanjangan. Paling banyak 500 huruf.' });
    ada = await gudang.ubahKomentar(id, b, null);
  } else if (d.aksi === 'sembunyi' && typeof d.sembunyi === 'boolean') ada = await gudang.ubahKomentar(id, null, d.sembunyi);
  else if (d.aksi === 'hapus') ada = await gudang.hapusKomentar(id);
  else return jawab(422, { pesan: 'Perintahnya tidak dikenal' });
  // Halaman pertama saja; `diubah` baris yang baru diurus supaya panel
  // bisa memperbarui salinan lamanya yang sudah termuat lebih jauh.
  return ada ? jawab(200, { ...(await gudang.komentarPanel()), diubah: d.aksi === 'hapus' ? null : await gudang.satuKomentar(id) })
    : jawab(422, { pesan: 'Komentarnya sudah tidak ada' });
}

/** Halaman komentar berikutnya untuk panel. */
async function bacaKomentarPanel(req, env, gudang) {
  const mentah = new URL(req.url).searchParams.get('sebelum');
  if (mentah === null) return jawab(200, await gudang.komentarPanel());
  const sebelum = nomor(mentah);
  if (!sebelum) return jawab(422, { pesan: 'Daftar komentarnya sudah berubah. Muat ulang panelnya.' });
  return jawab(200, await gudang.komentarPanel(sebelum));
}

/** Tombol "Kirim laporan" di game. Datangnya dari game, bukan dari halaman web, jadi asalnya tidak dicek. */
async function kirimLaporan(req, env, gudang) {
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  const { laporan, salah } = periksaLaporan(d);
  if (salah) return jawab(422, { pesan: salah });
  if (!(await gudang.kirimLaporan(laporan, req.headers.get('cf-connecting-ip') ?? '-', Date.now()))) return jawab(429, { pesan: 'Laporan hari ini sudah cukup. Makasih, kirim lagi besok ya.' });
  console.log(JSON.stringify({ kejadian: 'laporan', hp: laporan.hp, laga: laporan.laga?.fps ?? null, jelajah: laporan.jelajah?.fps ?? null }));
  return jawab(201, { pesan: 'Terkirim' });
}
async function urusLaporan(req, env, gudang) {
  const d = await isi(req);
  if (d?.aksi !== 'hapus') return jawab(422, { pesan: 'Perintahnya tidak dikenal' });
  return (await gudang.hapusLaporan(nomor(d.id))) ? jawab(200, await gudang.laporanPanel()) : jawab(422, { pesan: 'Laporannya sudah tidak ada' });
}

/** Cari video kreator terbaru di YouTube, lalu simpan. Dipanggil jadwal tiap 3 jam dan tombol Cari sekarang. */
async function cariBaru(gudang, kunci) {
  const r = await telusuri(kunci, await gudang.kenalVideo());
  await gudang.simpanTemuan(r);
  console.log(JSON.stringify({ kejadian: 'video', cocok: r.video?.filter((v) => v.cocok).length ?? null, salah: r.salah ?? null }));
  return r;
}

/** Video kreator di panel. Tautan yang ditempel hanya diubah jadi judul dan nama channel; menyimpannya urusan tombol Simpan. */
async function urusVideo(req, env, gudang) {
  const d = await isi(req);
  if (!d) return jawab(400, { pesan: 'Kirimannya rusak' });
  if (d.aksi === 'tolak' && /^[\w-]{11}$/.test(d.id) && typeof d.tolak === 'boolean') await gudang.tolakVideo(d.id, d.tolak);
  else if (d.aksi === 'cari' || d.aksi === 'kunci') {
    const kunci = d.aksi === 'kunci' ? (typeof d.kunci === 'string' ? d.kunci.trim() : '') : await gudang.kunciVideo();
    if (!/^[\w.-]{20,200}$/.test(kunci)) return jawab(422, { pesan: d.aksi === 'kunci' ? 'Itu bukan kunci YouTube. Salin seluruhnya dari Google Cloud.' : 'Isi dulu kunci YouTube-nya.' });
    const { salah } = await cariBaru(gudang, kunci);
    if (salah) return jawab(422, { pesan: salah });
    if (d.aksi === 'kunci') await gudang.simpanKunciVideo(kunci);   // sesudah terbukti bisa dipakai
  } else if (d.aksi) return jawab(422, { pesan: 'Perintahnya tidak dikenal' });
  else {
    const { video, salah } = await cariVideo(d.tautan);
    return video ? jawab(200, { video }) : jawab(422, { pesan: salah });
  }
  return jawab(200, { temuan: await gudang.temuanPanel() });
}

const nomor = (v) => { const n = Number(v); return Number.isSafeInteger(n) && n > 0 ? n : 0; };

const TERBUKA = {
  'GET /api/halaman': async (req, env, gudang) => jawab(200, await gudang.halaman()),
  'POST /api/saweria': saweria,
  'GET /api/langsung': langsung,
  'GET /api/kabar': async (req, env, gudang) => jawab(200, await gudang.kabarAwal()),
  'GET /api/unduh': unduh,
  'GET /api/komentar': bacaKomentar,
  'POST /api/komentar': kirimKomentar,
  'POST /api/laporan': kirimLaporan,
  'POST /api/admin/masuk': masuk,
};
const DIJAGA = {
  'GET /api/admin': async (req, env, gudang) => jawab(200, await gudang.panel()),
  'PUT /api/admin': simpanAtur,
  'PUT /api/admin/kunci': simpanKunci,
  'POST /api/admin/video': urusVideo,
  'POST /api/admin/donatur': urusDonatur,
  'GET /api/admin/donatur': bacaDonatur,
  'GET /api/admin/komentar': bacaKomentarPanel,
  'POST /api/admin/komentar': urusKomentar,
  'GET /api/admin/laporan': async (req, env, gudang) => jawab(200, await gudang.laporanPanel()),
  'POST /api/admin/laporan': urusLaporan,
  'GET /api/admin/server': urusServer,
  'POST /api/admin/server': urusServer,
  'DELETE /api/admin/masuk': keluar,
};

export default {
  /** Jadwal di wrangler.jsonc: mencari video kreator baru. Tanpa kunci YouTube tidak melakukan apa-apa. */
  async scheduled(acara, env) {
    const gudang = env.GUDANG.getByName('utama', { locationHint: 'apac' }), kunci = await gudang.kunciVideo();
    if (kunci) await cariBaru(gudang, kunci);
  },
  async fetch(req, env) {
    const { pathname } = new URL(req.url), rute = `${req.method} ${pathname}`;
    const terbuka = Object.hasOwn(TERBUKA, rute) && TERBUKA[rute], dijaga = Object.hasOwn(DIJAGA, rute) && DIJAGA[rute];
    const game = pathname.startsWith('/api/admin/game/');
    const akun = pathname.startsWith('/api/pemain/');
    if (akun) return pemain(req, pathname);
    if (!terbuka && !dijaga && !game) return jawab(404, { pesan: 'Tidak ada' });
    try {
      const gudang = env.GUDANG.getByName('utama', { locationHint: 'apac' });
      const penolak = (dijaga || game) && (await jaga(req, env, gudang));
      if (penolak) return penolak;
      if (game) return kendaliGame(req, env, pathname.slice('/api/admin'.length));
      return await (terbuka || dijaga)(req, env, gudang);
    } catch (e) {
      console.error(JSON.stringify({ kejadian: 'gagal', rute, sebab: e.message }));
      const sebab = golongan(e);
      return jawab(500, { sebab, pesan: sebab.startsWith('jatah') ? 'Jatah harian server web sedang habis. Biasanya pulih jam 07.00 WIB.' : 'Servernya sedang bermasalah. Coba lagi.' });
    }
  },
};
