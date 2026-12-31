// Laporan kelancaran dari tombol "Kirim laporan" di game: tipe HP, setelan gambar, dan fps. Tidak ada nama, email, atau nomor akun.
// Hanya terlihat di panel admin. Aturannya di sini, tanpa jaringan dan tanpa penyimpanan, supaya bisa diuji sendiri.
export const SIMPAN = 500, UMUR = 90 * 24 * 3600_000, SEORANG_SEHARI = 5, SEMUA_SEHARI = 200;
export const MUTU = ['Rendah', 'Sedang', 'Tinggi', 'Ultra'];
const CATATAN = 300;

const teks = (v, maks) => (typeof v !== 'string' ? '' : [...v.normalize('NFC').replace(/\s+/g, ' ').replace(/[^\P{C}\u200d]/gu, '').replace(/(\p{M}{2})\p{M}+/gu, '$1').trim()].slice(0, maks).join(''));
const angka = (v, min, maks, pecah = 0) => (typeof v === 'number' && Number.isFinite(v) ? Math.min(maks, Math.max(min, Number(v.toFixed(pecah)))) : 0);
/** Ukuran satu mode: fps rata-rata, fps saat berat, dan lamanya. Kurang dari 20 detik belum berarti apa-apa. */
const ukur = (v) => { const detik = angka(v?.detik, 0, 36_000); return detik < 20 ? null : { fps: angka(v.fps, 0, 240), berat: angka(v.berat, 0, 240), detik }; };

/** Kiriman dari game menjadi { laporan } atau { salah }. */
export function periksaLaporan(d) {
  const versi = teks(d?.versi, 12), hp = teks(d?.hp, 60);
  if (!/^\d{1,3}(\.\d{1,3}){1,3}$/.test(versi) || !hp) return { salah: 'Laporannya tidak lengkap.' };
  const laporan = {
    versi, hp, os: teks(d.os, 40), gpu: teks(d.gpu, 60), ram: angka(d.ram, 0, 1024, 1), layar: /^\d{2,5}x\d{2,5}$/.test(d.layar ?? '') ? d.layar : '',
    mutu: angka(d.mutu, 0, MUTU.length - 1), batas: angka(d.batas, 0, 240), tangga: angka(d.tangga, 0, 20), laga: ukur(d.laga), jelajah: ukur(d.jelajah), catatan: teks(d.catatan, CATATAN),
  };
  if (!laporan.laga && !laporan.jelajah && !laporan.catatan) return { salah: 'Main dulu sebentar, atau tulis keluhannya.' };
  return { laporan };
}

/** Per tipe HP: berapa laporan, dan fps tengahnya. Yang paling berat di atas, karena itu yang perlu dibenahi dulu. */
export function perHp(daftar) {
  const m = new Map();
  for (const l of daftar) { const k = l.hp.toLowerCase(); m.set(k, [...(m.get(k) ?? []), l]); }
  const tengah = (a) => { const s = a.filter((x) => x > 0).sort((x, y) => x - y); return s.length ? s[s.length >> 1] : 0; };
  return [...m.values()].map((l) => ({ hp: l[0].hp, ram: l[0].ram, gpu: l[0].gpu, kali: l.length, laga: tengah(l.map((x) => x.laga?.fps ?? 0)), jelajah: tengah(l.map((x) => x.jelajah?.fps ?? 0)) }))
    .sort((a, b) => (a.laga || a.jelajah || 999) - (b.laga || b.jelajah || 999));
}
