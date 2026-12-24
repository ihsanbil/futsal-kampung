// Gudang data web: satu Durable Object di Cloudflare dengan SQLite di dalamnya. Semua permintaan antre di satu tempat, jadi tidak ada yang saling menimpa.
// Email dan pesan donatur tidak disimpan.
import { DurableObject } from 'cloudflare:workers';
import { BAWAAN, saring } from './atur.js';
import { papan } from './donasi.js';

const JATAH = 5, TAHAN = 15 * 60_000;            // salah sandi lima kali: tunggu 15 menit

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
      CREATE TABLE IF NOT EXISTS gagal (ip TEXT PRIMARY KEY, kali INTEGER NOT NULL, sampai INTEGER NOT NULL);`);
  }
  jalankan(perintah, ...isi) { return this.ctx.storage.sql.exec(perintah, ...isi).toArray(); }
  baca(nama) { const [b] = this.jalankan('SELECT isi FROM simpanan WHERE nama = ?', nama); return b ? JSON.parse(b.isi) : null; }
  tulis(nama, isi) {
    this.jalankan('INSERT INTO simpanan (nama, isi) VALUES (?, ?) ON CONFLICT (nama) DO UPDATE SET isi = excluded.isi', nama, JSON.stringify(isi));
    this.halamanKini = null;
  }

  // --- halaman dan setelan
  setelan() { const a = this.baca('atur'); return a ? saring(a).atur : BAWAAN; }
  halaman() {
    if (!this.halamanKini) { const atur = this.setelan(); this.halamanKini = { atur, papan: papan(this.donasi(), atur.donasi.baris) }; }
    return this.halamanKini;
  }
  panel() { const donasi = this.donasi(); return { atur: this.setelan(), donasi, papan: papan(donasi), kunci: Boolean(this.kunci()) }; }
  simpanAtur(atur) { this.tulis('atur', atur); }
  /** Stream key Saweria. Dipakai server saja, tidak pernah dikirim ke peramban. */
  kunci() { return this.baca('kunci') ?? ''; }
  simpanKunci(kunci) { this.tulis('kunci', kunci); }

  // --- donasi
  donasi() {
    return this.jalankan('SELECT id, nama, jumlah, waktu, sembunyi, langsung FROM donasi ORDER BY rowid')
      .map((d) => ({ ...d, sembunyi: d.sembunyi === 1, langsung: d.langsung === 1 }));
  }
  /** true kalau baru; kiriman ulang untuk donasi yang sama tidak dicatat dua kali. */
  tambah({ id, nama, jumlah, waktu }, langsung = false) {
    this.halamanKini = null;
    return this.jalankan('INSERT INTO donasi (id, nama, jumlah, waktu, langsung) VALUES (?, ?, ?, ?, ?) ON CONFLICT (id) DO NOTHING RETURNING id', id, nama, jumlah, waktu, langsung ? 1 : 0).length === 1;
  }
  ubah(id, nama, sembunyi) {
    this.halamanKini = null;
    return this.jalankan('UPDATE donasi SET nama = COALESCE(?, nama), sembunyi = COALESCE(?, sembunyi) WHERE id = ? RETURNING id', nama, sembunyi === null ? null : Number(sembunyi), id).length === 1;
  }
  /** Hanya donasi yang dicatat sendiri oleh admin. Yang dari Saweria cukup disembunyikan. */
  hapus(id) {
    this.halamanKini = null;
    return this.jalankan('DELETE FROM donasi WHERE id = ? AND langsung = 1 RETURNING id', id).length === 1;
  }

  // --- masuk panel
  /** Hitung satu percobaan masuk. Mengembalikan sisa tunggu (milidetik), 0 kalau boleh mencoba. */
  coba(ip, sekarang) {
    this.jalankan('DELETE FROM gagal WHERE sampai <= ?', sekarang);
    const [g] = this.jalankan('SELECT kali, sampai FROM gagal WHERE ip = ?', ip);
    if (g && g.kali >= JATAH) return g.sampai - sekarang;
    this.jalankan('INSERT INTO gagal (ip, kali, sampai) VALUES (?, 1, ?) ON CONFLICT (ip) DO UPDATE SET kali = kali + 1, sampai = excluded.sampai', ip, sekarang + TAHAN);
    return 0;
  }
  mulaiSesi(ip, sidik, cap, sekarang, umur) {
    this.jalankan('DELETE FROM gagal WHERE ip = ?', ip);
    this.jalankan('DELETE FROM sesi WHERE sampai <= ?', sekarang);
    this.jalankan('INSERT INTO sesi (sidik, cap, sampai) VALUES (?, ?, ?)', sidik, cap, sekarang + umur);
  }
  /** Cap sesi yang masih berlaku, atau ''. */
  sesi(sidik, sekarang) { return this.jalankan('SELECT cap FROM sesi WHERE sidik = ? AND sampai > ?', sidik, sekarang)[0]?.cap ?? ''; }
  tutupSesi(sidik) { this.jalankan('DELETE FROM sesi WHERE sidik = ?', sidik); }
}
