// Gudang data web: satu Durable Object di Cloudflare dengan SQLite di dalamnya. Semua permintaan antre di satu tempat, jadi tidak ada yang saling menimpa.
// Email dan pesan donatur tidak disimpan. Komentar tidak menyimpan alamat internet pengirimnya.
// Komentar baru dan papan donatur disiarkan ke semua halaman yang sedang terbuka lewat WebSocket. Gudangnya boleh tidur selama tidak ada kabar.
import { DurableObject } from 'cloudflare:workers';
import { banding, BAWAAN, saring, umumPlay, umumRilis, updateRilis } from './atur.js';
import { papan } from './donasi.js';
import { SEHALAMAN } from './komentar.js';
import { perHp, SEMUA_SEHARI, SEORANG_SEHARI, SIMPAN, UMUR } from './laporan.js';
import { CATATAN, DARI_GITHUB, KABAR_PLAY, KABAR_RILIS, TEST, UMUR_KUE } from './unduhan.js';
import { gabungVideo } from './video.js';
import { createHash, randomBytes } from 'node:crypto';

const JATAH = 5, TAHAN = 15 * 60_000;            // salah sandi lima kali: tunggu 15 menit
const RENTANG = 10 * 60_000, SEORANG = 5, SEMUA = 200;   // komentar per 10 menit: dari satu alamat, dan dari semua orang
const SAMBUNG_SEORANG = 12, SAMBUNG_SEMUA = 3000;
const INGAT = 30 * 24 * 3600_000, SEHARI = 24 * 3600_000, SEALAMAT = 5;   // unduhan: sidik alamat diingat 30 hari; satu alamat paling banyak 5 perangkat baru sehari
const PANEL = 200;                               // komentar dan donasi terbaru yang ditampilkan di panel per halaman
const PANGKAS = 1000;                            // baris perangkat kedaluwarsa yang dibuang per unduhan, supaya tumpukan lama tidak menahan satu permintaan
const umum = ({ id, nama, isi, jenis, waktu, balasan }) => ({ id, nama, isi, jenis, waktu, balasan });

export class Gudang extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.halamanKini = null;                     // supaya tabelnya tidak dibaca ulang untuk tiap pengunjung
    this.jalankan(`
      CREATE TABLE IF NOT EXISTS donasi (
        id TEXT PRIMARY KEY, nama TEXT NOT NULL, jumlah INTEGER NOT NULL CHECK (jumlah > 0), waktu TEXT NOT NULL,
        sembunyi INTEGER NOT NULL DEFAULT 0, langsung INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS simpanan (nama TEXT PRIMARY KEY, isi TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS sesi (sidik TEXT PRIMARY KEY, cap TEXT NOT NULL, sampai INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS gagal (ip TEXT PRIMARY KEY, kali INTEGER NOT NULL, sampai INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS komentar (
        id INTEGER PRIMARY KEY AUTOINCREMENT, nama TEXT NOT NULL, isi TEXT NOT NULL, jenis TEXT NOT NULL CHECK (jenis IN ('saran', 'kritik')), waktu TEXT NOT NULL,
        balasan TEXT NOT NULL DEFAULT '', sembunyi INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS laporan (id INTEGER PRIMARY KEY AUTOINCREMENT, waktu INTEGER NOT NULL, alamat TEXT, isi TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS laju (sidik TEXT NOT NULL, waktu INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS perangkat (kue TEXT PRIMARY KEY, hp TEXT, alamat TEXT, waktu INTEGER NOT NULL);
      CREATE INDEX IF NOT EXISTS perangkat_hp ON perangkat (hp) WHERE hp IS NOT NULL;
      CREATE INDEX IF NOT EXISTS perangkat_alamat ON perangkat (alamat, waktu) WHERE alamat IS NOT NULL;
      CREATE INDEX IF NOT EXISTS perangkat_umur ON perangkat (waktu);
      CREATE INDEX IF NOT EXISTS perangkat_waktu ON perangkat (waktu) WHERE alamat IS NOT NULL;
      CREATE INDEX IF NOT EXISTS donasi_waktu ON donasi (waktu DESC);
      CREATE INDEX IF NOT EXISTS donasi_papan ON donasi (sembunyi, nama, jumlah, waktu);`);
    this.mulaiSeribu();
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));   // dijawab tanpa membangunkan gudang
  }
  jalankan(perintah, ...isi) { const k = this.ctx.storage.sql.exec(perintah, ...isi), hasil = k.toArray(); this.dibaca = (this.dibaca ?? 0) + k.rowsRead; return hasil; }
  baca(nama) { const [b] = this.jalankan('SELECT isi FROM simpanan WHERE nama = ?', nama); return b ? JSON.parse(b.isi) : null; }
  tulis(nama, isi) {
    this.jalankan('INSERT INTO simpanan (nama, isi) VALUES (?, ?) ON CONFLICT (nama) DO UPDATE SET isi = excluded.isi', nama, JSON.stringify(isi));
    if (nama === 'atur' || nama === 'temuan') this.halamanKini = null;
  }

  /** Pilihan donasi sekarang mulai Rp1.000. Sekali saja, dan hanya kalau pilihannya masih yang lama. */
  mulaiSeribu() {
    if (this.baca('mulai-seribu')) return;
    const a = this.baca('atur');
    if (a?.donasi && String(a.donasi.jumlah) === '5000,10000,25000,50000,100000,200000') { a.donasi.jumlah = BAWAAN.donasi.jumlah; this.tulis('atur', a); }
    this.tulis('mulai-seribu', true);
  }

  // --- halaman dan setelan
  setelan() {
    const a = this.baca('atur'), s = a ? saring(a).atur : BAWAAN, { tahap, versi } = s.play;
    // versi Play Store tidak pernah melewati rilis: kalau lebih, semua pemain dari sana terkunci
    const play = tahap !== 'rilis' ? '' : banding(versi, TEST) > 0 ? TEST : versi;
    return { ...s, pengumuman: umumPlay(umumRilis(s.pengumuman, TEST, KABAR_RILIS), tahap, { rilis: KABAR_RILIS, play: KABAR_PLAY }), update: updateRilis(s.update, { terbaru: TEST, catatan: CATATAN, play }) };
  }
  halaman() {
    if (!this.halamanKini) { const s = this.setelan(), atur = { ...s, kreator: gabungVideo(s.kreator, this.temuan(), s.kreatorOtomatis) }; this.halamanKini = { atur, papan: this.papanDonasi(atur.donasi.baris) }; }
    return { ...this.halamanKini, unduhan: this.unduhan() };
  }
  panel() { return { atur: this.setelan(), ...this.donasiPanel(), papan: this.papanDonasi(), kunci: Boolean(this.kunci()), unduhan: this.unduhan(), dariWeb: this.dariWeb(), temuan: this.temuanPanel(), ...this.komentarPanel() }; }
  simpanAtur(atur) {
    const dulu = this.setelan(), lama = JSON.stringify(dulu.pengumuman), kode = new Set(atur.kreator.map((v) => v.id));
    // video yang dibuang dari daftar pilihan jangan muncul lagi lewat pencarian otomatis
    const t = this.temuan(), tolak = new Set(t.tolak);
    for (const v of dulu.kreator) if (!kode.has(v.id)) tolak.add(v.id);
    for (const id of kode) tolak.delete(id);
    this.tulis('temuan', { ...t, tolak: [...tolak].slice(-300) });
    this.tulis('atur', { ...atur, update: { ...atur.update, terbaru: TEST } });   // tautan dan catatannya untuk rilis ini
    const { pengumuman } = this.setelan();       // yang sudah disesuaikan dengan rilis, sama dengan yang dibaca pengunjung baru
    if (JSON.stringify(pengumuman) !== lama) this.siarkan({ jenis: 'pengumuman', pengumuman });
  }
  /** Stream key Saweria. Dipakai server saja, tidak pernah dikirim ke peramban. */
  kunci() { return this.baca('kunci') ?? ''; }
  simpanKunci(kunci) { this.tulis('kunci', kunci); }

  // --- video kreator yang ditemukan otomatis
  temuan() { return this.baca('temuan') ?? { dicek: 0, video: [], tolak: [], galat: '' }; }
  /** Untuk panel: hanya yang tentang game kita, dari yang terbaru. */
  temuanPanel() { const t = this.temuan(); return { siap: Boolean(this.kunciVideo()), dicek: t.dicek, galat: t.galat, video: t.video.filter((v) => v.cocok).sort((a, b) => b.tayang.localeCompare(a.tayang)).map((v) => ({ ...v, tolak: t.tolak.includes(v.id) })) }; }
  simpanTemuan({ video, salah = '' }) { const t = this.temuan(); this.tulis('temuan', salah ? { ...t, galat: salah } : { ...t, video, dicek: Date.now(), galat: '' }); }
  tolakVideo(id, tolak) { const t = this.temuan(), s = new Set(t.tolak); if (tolak) s.add(id); else s.delete(id); this.tulis('temuan', { ...t, tolak: [...s].slice(-300) }); }
  kenalVideo() { return [...this.setelan().kreator, ...this.temuan().video.filter((v) => v.cocok)].map((v) => v.id); }
  /** Kunci YouTube Data API. Dipakai server saja, tidak pernah dikirim ke peramban. */
  kunciVideo() { return this.baca('kunci-video') ?? ''; }
  simpanKunciVideo(kunci) { this.tulis('kunci-video', kunci); }

  // --- Redeploy server game
  /** Deploy hook Altare. Siapa pun yang memegangnya bisa memasang ulang server, jadi tidak pernah dikirim ke peramban. */
  hook() { return this.baca('hook') ?? ''; }
  simpanHook(hook) { this.tulis('hook', hook); }
  pasangTerakhir() { return this.baca('pasang') ?? 0; }
  /** Dicatat sebelum hooknya dipanggil, supaya dua klik bersamaan tidak memasang dua kali. */
  mintaPasang(kini, jeda) { if (kini - this.pasangTerakhir() < jeda) return false; this.tulis('pasang', kini); return true; }
  batalPasang() { this.tulis('pasang', 0); }

  // --- donasi
  /** Papan donatur tanpa membaca semua baris donasi: SQL menggabungkan per
   * nama persis, papan() menggabungkan sisanya yang hanya beda huruf besar
   * kecil. total() bukan SUM(): jumlah raksasa tidak meledakkan papan.
   * Urutan MIN(rowid) menjaga nama tampil dari donasi yang paling dulu. */
  papanDonasi(baris) {
    return papan(this.jalankan('SELECT nama, total(jumlah) AS jumlah, COUNT(*) AS kali, MIN(waktu) AS waktu FROM donasi WHERE sembunyi = 0 GROUP BY nama ORDER BY MIN(rowid)'), baris);
  }
  /** Satu halaman donasi untuk panel, terbaru dulu. `kursor` menunjuk baris
   * terakhir halaman sebelumnya; kursorDonasi null berarti sudah habis.
   * dariSaweria dihitung dari semua baris, bukan halaman ini saja, supaya
   * langkah webhook di ringkasan tidak mundur saat halaman pertama penuh
   * donasi langsung. */
  donasiPanel(kursor = null) {
    const l = kursor
      ? this.jalankan('SELECT rowid AS urut, id, nama, jumlah, waktu, sembunyi, langsung FROM donasi WHERE (waktu, rowid) < (?, ?) ORDER BY waktu DESC, rowid DESC LIMIT ?', kursor.waktu, kursor.urut, PANEL + 1)
      : this.jalankan('SELECT rowid AS urut, id, nama, jumlah, waktu, sembunyi, langsung FROM donasi ORDER BY waktu DESC, rowid DESC LIMIT ?', PANEL + 1);
    const akhir = l[PANEL - 1];
    return {
      donasi: l.slice(0, PANEL).map(({ urut, ...d }) => ({ ...d, sembunyi: d.sembunyi === 1, langsung: d.langsung === 1 })),
      jumlahDonasi: this.jalankan('SELECT COUNT(*) AS n FROM donasi')[0].n,
      dariSaweria: this.jalankan('SELECT 1 FROM donasi WHERE langsung = 0 LIMIT 1').length === 1,
      kursorDonasi: l.length > PANEL ? `${akhir.waktu}|${akhir.urut}` : null,
    };
  }
  satuDonasi(id) {
    const [d] = this.jalankan('SELECT id, nama, jumlah, waktu, sembunyi, langsung FROM donasi WHERE id = ?', id);
    return d ? { ...d, sembunyi: d.sembunyi === 1, langsung: d.langsung === 1 } : null;
  }
  /** true kalau baru; kiriman ulang untuk donasi yang sama tidak dicatat dua kali. */
  tambah({ id, nama, jumlah, waktu }, langsung = false) {
    return this.papanBerubah(this.jalankan('INSERT INTO donasi (id, nama, jumlah, waktu, langsung) VALUES (?, ?, ?, ?, ?) ON CONFLICT (id) DO NOTHING RETURNING id', id, nama, jumlah, waktu, langsung ? 1 : 0));
  }
  ubah(id, nama, sembunyi) {
    return this.papanBerubah(this.jalankan('UPDATE donasi SET nama = COALESCE(?, nama), sembunyi = COALESCE(?, sembunyi) WHERE id = ? RETURNING id', nama, sembunyi === null ? null : Number(sembunyi), id));
  }
  /** Hanya donasi yang dicatat sendiri oleh admin. Yang dari Saweria cukup disembunyikan. */
  hapus(id) {
    return this.papanBerubah(this.jalankan('DELETE FROM donasi WHERE id = ? AND langsung = 1 RETURNING id', id));
  }
  papanBerubah(baris) {
    if (!baris.length) return false;
    this.halamanKini = null;
    this.siarkan({ jenis: 'papan', papan: this.halaman().papan });
    return true;
  }

  // --- unduhan
  dariWeb() { return this.baca('unduhan') ?? 0; }
  unduhan() { return DARI_GITHUB + this.dariWeb(); }
  /** Baris yang lebih tua dari umur kuenya dibuang: kuenya sendiri sudah kedaluwarsa di peramban, jadi perangkat itu memang
   * akan terhitung lagi kalau kembali. Berbatas per kali jalan; sisanya menyusul.
   * Indeksnya disebut sendiri: tanpa itu SQLite membaca SELURUH tabel di tiap klik unduh. Jatah baca harian Cloudflare
   * (5 juta baris) habis 29 Des 2026, dan panel, komentar, serta papan donatur ikut mati. */
  rapikan(sekarang) {
    this.jalankan('DELETE FROM perangkat WHERE kue IN (SELECT kue FROM perangkat INDEXED BY perangkat_umur WHERE waktu <= ? ORDER BY waktu LIMIT ?)', sekarang - UMUR_KUE, PANGKAS);
    this.jalankan('UPDATE perangkat INDEXED BY perangkat_waktu SET hp = NULL, alamat = NULL WHERE alamat IS NOT NULL AND waktu <= ?', sekarang - INGAT);
  }
  /** Berapa baris yang dibaca satu pekerjaan, untuk uji jatah harian. */
  terbaca() { const n = this.dibaca; this.dibaca = 0; return n; }
  /** true kalau perangkat ini baru, jadi hitungannya naik satu. `kue` sudah berupa sidik; alamat dan tipe HP disimpan sebagai sidik dan dilupakan setelah 30 hari. */
  hitungUnduhan(kue, ip, tipe, sekarang) {
    this.rapikan(sekarang);
    const alamat = this.sidik(ip), hp = createHash('sha256').update(`${alamat} ${tipe}`).digest('base64url');
    if (this.jalankan('SELECT 1 FROM perangkat WHERE kue = ?', kue).length || this.jalankan('SELECT 1 FROM perangkat WHERE hp = ? LIMIT 1', hp).length) return false;
    if (this.jalankan('SELECT COUNT(*) AS n FROM perangkat WHERE alamat = ? AND waktu > ?', alamat, sekarang - SEHARI)[0].n >= SEALAMAT) return false;
    this.jalankan('INSERT INTO perangkat (kue, hp, alamat, waktu) VALUES (?, ?, ?, ?)', kue, hp, alamat, sekarang);
    this.tulis('unduhan', this.dariWeb() + 1);
    this.siarkan({ jenis: 'unduhan', unduhan: this.unduhan() });
    return true;
  }
  /** Tujuan tombol unduh: tautan dari panel kalau diisi, dan versi terbaru yang terakhir diketahui. */
  tujuan() { return { tautan: this.halaman().atur.unduh, ...(this.baca('versi') ?? { versi: '', dicek: 0 }) }; }
  simpanVersi(versi, dicek) { this.tulis('versi', { versi, dicek }); }

  // --- komentar
  /** Komentar yang tampil, terbaru dulu. `lagi`: masih ada yang lebih lama. */
  komentar(sebelum = Number.MAX_SAFE_INTEGER) {
    const l = this.jalankan('SELECT id, nama, isi, jenis, waktu, balasan FROM komentar WHERE sembunyi = 0 AND id < ? ORDER BY id DESC LIMIT ?', sebelum, SEHALAMAN + 1);
    return { komentar: l.slice(0, SEHALAMAN), lagi: l.length > SEHALAMAN };
  }
  /** Satu halaman komentar untuk panel, terbaru dulu. `sebelum` id
   * terakhir halaman sebelumnya; kursorKomentar null berarti habis.
   * Tanpa ini komentar ke-201 dan seterusnya tidak bisa diurus lagi. */
  komentarPanel(sebelum = null) {
    const l = sebelum
      ? this.jalankan('SELECT id, nama, isi, jenis, waktu, balasan, sembunyi FROM komentar WHERE id < ? ORDER BY id DESC LIMIT ?', sebelum, PANEL + 1)
      : this.jalankan('SELECT id, nama, isi, jenis, waktu, balasan, sembunyi FROM komentar ORDER BY id DESC LIMIT ?', PANEL + 1);
    return {
      komentar: l.slice(0, PANEL).map((k) => ({ ...k, sembunyi: k.sembunyi === 1 })),
      jumlahKomentar: this.jalankan('SELECT COUNT(*) AS n FROM komentar')[0].n,
      kursorKomentar: l.length > PANEL ? l[PANEL - 1].id : null,
    };
  }
  satuKomentar(id) {
    const [k] = this.jalankan('SELECT id, nama, isi, jenis, waktu, balasan, sembunyi FROM komentar WHERE id = ?', id);
    return k ? { ...k, sembunyi: k.sembunyi === 1 } : null;
  }
  /** Sidik alamat internet, bukan alamatnya. Diacak dengan garam milik gudang ini. IPv6 dihitung per rumah (/64). */
  sidik(ip) {
    let garam = this.baca('garam');
    if (!garam) this.tulis('garam', garam = randomBytes(16).toString('hex'));
    return createHash('sha256').update(garam + (ip.includes(':') ? ip.split(':').slice(0, 4).join(':') : ip)).digest('base64url');
  }
  /** Hasilnya { komentar }, { tutup }, { ganda }, atau { tunggu } dalam milidetik. */
  kirimKomentar({ nama, isi, jenis }, ip, sekarang) {
    if (!this.halaman().atur.bagian.saran) return { tutup: true };
    const sidik = this.sidik(ip), sejak = sekarang - RENTANG;
    this.jalankan('DELETE FROM laju WHERE waktu <= ?', sejak);
    const [l] = this.jalankan('SELECT COUNT(*) AS semua, MIN(waktu) AS awal, COUNT(CASE WHEN sidik = ?1 THEN 1 END) AS sendiri, MIN(CASE WHEN sidik = ?1 THEN waktu END) AS awalku FROM laju', sidik);
    if (l.sendiri >= SEORANG) return { tunggu: l.awalku - sejak };
    if (l.semua >= SEMUA) return { tunggu: l.awal - sejak };
    if (this.jalankan('SELECT 1 FROM (SELECT nama, isi FROM komentar ORDER BY id DESC LIMIT 50) WHERE nama = ? AND isi = ?', nama, isi).length) return { ganda: true };
    this.jalankan('INSERT INTO laju (sidik, waktu) VALUES (?, ?)', sidik, sekarang);
    const [k] = this.jalankan('INSERT INTO komentar (nama, isi, jenis, waktu) VALUES (?, ?, ?, ?) RETURNING *', nama, isi, jenis, new Date(sekarang).toISOString());
    this.siarkan({ jenis: 'komentar', komentar: umum(k) });
    return { komentar: umum(k) };
  }
  ubahKomentar(id, balasan, sembunyi) {
    const [k] = this.jalankan('UPDATE komentar SET balasan = COALESCE(?, balasan), sembunyi = COALESCE(?, sembunyi) WHERE id = ? RETURNING *', balasan, sembunyi === null ? null : Number(sembunyi), id);
    if (k) this.siarkan(k.sembunyi ? { jenis: 'hapus', id } : { jenis: 'komentar', komentar: umum(k) });
    return Boolean(k);
  }
  hapusKomentar(id) {
    const ada = this.jalankan('DELETE FROM komentar WHERE id = ? RETURNING id', id).length === 1;
    if (ada) this.siarkan({ jenis: 'hapus', id });
    return ada;
  }

  // --- laporan kelancaran dari game
  /** Paling banyak SIMPAN baris, jadi membacanya semua tetap murah. Sidik alamat hanya untuk membatasi kiriman, dilupakan sesudah sehari. */
  kirimLaporan(laporan, ip, sekarang) {
    this.jalankan('UPDATE laporan SET alamat = NULL WHERE alamat IS NOT NULL AND waktu <= ?', sekarang - SEHARI);
    this.jalankan('DELETE FROM laporan WHERE waktu <= ?', sekarang - UMUR);
    const alamat = this.sidik(ip);
    const [l] = this.jalankan('SELECT COUNT(alamat) AS semua, COUNT(CASE WHEN alamat = ? THEN 1 END) AS sendiri FROM laporan', alamat);
    if (l.sendiri >= SEORANG_SEHARI || l.semua >= SEMUA_SEHARI) return false;
    this.jalankan('INSERT INTO laporan (waktu, alamat, isi) VALUES (?, ?, ?)', sekarang, alamat, JSON.stringify(laporan));
    this.jalankan('DELETE FROM laporan WHERE id <= (SELECT id FROM laporan ORDER BY id DESC LIMIT 1 OFFSET ?)', SIMPAN);
    return true;
  }
  laporanPanel() {
    const l = this.jalankan('SELECT id, waktu, isi FROM laporan ORDER BY id DESC').map((x) => ({ id: x.id, waktu: x.waktu, ...JSON.parse(x.isi) }));
    return { laporan: l, perHp: perHp(l) };
  }
  hapusLaporan(id) { return this.jalankan('DELETE FROM laporan WHERE id = ? RETURNING id', id).length === 1; }

  // --- sambungan langsung ke halaman yang sedang terbuka
  kabarAwal() { return { jenis: 'awal', papan: this.halaman().papan, pengumuman: this.halaman().atur.pengumuman, update: this.halaman().atur.update, unduhan: this.unduhan(), ...this.komentar() }; }
  fetch(req) {
    const sidik = this.sidik(req.headers.get('cf-connecting-ip') ?? '-');
    if (this.ctx.getWebSockets(sidik).length >= SAMBUNG_SEORANG || this.ctx.getWebSockets().length >= SAMBUNG_SEMUA) return new Response('Penuh', { status: 429 });
    const [tamu, sini] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(sini, [sidik]);
    sini.send(JSON.stringify(this.kabarAwal()));
    return new Response(null, { status: 101, webSocket: tamu });
  }
  siarkan(kabar) {
    const teks = JSON.stringify(kabar);
    for (const s of this.ctx.getWebSockets()) try { s.send(teks); } catch { /* sudah putus */ }
  }
  webSocketMessage(s) { s.close(1008, 'Hanya untuk mendengar'); }
  webSocketClose(s, kode) { try { s.close(kode === 1005 || kode === 1006 ? 1000 : kode); } catch { /* sudah tertutup */ } }

  // --- masuk panel
  /** Hitung satu percobaan masuk. Mengembalikan sisa tunggu (milidetik), 0 kalau boleh mencoba.
   * Alamat internetnya disimpan sebagai sidik, sama seperti komentar. */
  coba(ip, sekarang) {
    const tanda = this.sidik(ip);
    this.jalankan('DELETE FROM gagal WHERE sampai <= ?', sekarang);
    const [g] = this.jalankan('SELECT kali, sampai FROM gagal WHERE ip = ?', tanda);
    if (g && g.kali >= JATAH) return g.sampai - sekarang;
    this.jalankan('INSERT INTO gagal (ip, kali, sampai) VALUES (?, 1, ?) ON CONFLICT (ip) DO UPDATE SET kali = kali + 1, sampai = excluded.sampai', tanda, sekarang + TAHAN);
    return 0;
  }
  mulaiSesi(ip, sidik, cap, sekarang, umur) {
    this.jalankan('DELETE FROM gagal WHERE ip = ?', this.sidik(ip));
    this.jalankan('DELETE FROM sesi WHERE sampai <= ?', sekarang);
    this.jalankan('INSERT INTO sesi (sidik, cap, sampai) VALUES (?, ?, ?)', sidik, cap, sekarang + umur);
  }
  /** Cap sesi yang masih berlaku, atau ''. */
  sesi(sidik, sekarang) { return this.jalankan('SELECT cap FROM sesi WHERE sidik = ? AND sampai > ?', sidik, sekarang)[0]?.cap ?? ''; }
  tutupSesi(sidik) { this.jalankan('DELETE FROM sesi WHERE sidik = ?', sidik); }
}
