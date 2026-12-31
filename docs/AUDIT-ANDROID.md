# Audit Android, versi 1.3.0 (31 Des 2026)

Diukur di mesin kerja (Xeon 2,1 GHz, tanpa kartu grafis). Belum ada angka dari HP sungguhan.

Koreksi: versi pertama dokumen ini menyebut HUD laga (1,18 ms), komentator (0,55 ms), dan suara (0,50 ms) sebagai pemakan utama. Itu salah ukur.
Pengukur per fungsi menunjukkan ketiganya kecil (sekitar 0,1, 0,008, dan 0,02 ms); yang berat pencarian langkah pemain.

## Baik
- Berkas APK sah: tanda tangan v2 dan v3, minimum Android 7, 64-bit dan 32-bit, cocok dengan halaman memori 16 KB. Izinnya cuma internet dan getar.
- Uji pasang otomatis lulus di Android 9, 10, 11, 12, 14, 15, 16. Android 7 dan 13 belum terbukti di HP tiruan.
- Masuk akun dibatasi percobaannya, token disimpan terenkripsi, semua sambungan lewat HTTPS.
- Pemain tidak bengong: menyerang dan bertahan berdiri diam 1 sampai 5% waktu.
- Memori saat laga Rendah sekitar 430 MB, Jelajah sekitar 680 MB (memori biasa ditambah gambar).

## Kurang
| Temuan | Angka |
|---|---|
| Hemat prosesor untuk HP lemah nyaris tidak menghemat | 3,71 jadi 3,68 ms per bingkai |
| Pencarian langkah pemain (`padan.gd`), beberapa pemain sekaligus di satu bingkai | 0,86 ms rata-rata, 28% kerja skrip laga, lebih dari 1 ms sekali cari |
| HUD dan peta kecil di Jelajah | sekitar setengah kerja skrip (1,93 dari 3,87 ms) |
| Beban tidak rata, terasa patah | rata-rata 3,7 ms, 5% terberat 6 ms ke atas |
| Jelajah Rendah lebih berat dari laga Rendah | 5,6 ms, 478 gambar, 336 ribu segitiga (laga 139 dan 100 ribu) |
| Grafis Tinggi jauh lebih berat dari Sedang | 1,28 juta lawan 167 ribu segitiga |
| Tombol menu di bawah 48 dp | 443 dari 470; yang tersering tingginya 25 dp |
| Tulisan menu di bawah 20 satuan (sekitar 11 sp di HP 6,7 inci) | 65% |
| Telapak kaki meluncur saat menapak | aksi 2,3 m/s (tengah), 10% terburuk saat lari 4,5 m/s |
| Siku kiper menyentak saat menerjang bola dekat | 36,6 derajat per bingkai kuadrat, gerakan lain umumnya di bawah 8 (p95) |
| Tombol kanan menutupi pemain di depan gawang | terlihat di foto laga |
| Ukuran unduhan | 475 MB (1.0.2 sekitar 200 MB); 25 MB di antaranya untuk HP 32-bit |
| Tidak ada laporan otomatis dari HP pemain (fps, tipe HP, tertutup sendiri) | tidak ada |

Enam laga komputer (3 menit): 27 gol, 63% tembakan ke gawang diselamatkan, 73% operan sampai.

## Urutan perbaikan yang disarankan (1.3.1)
1. Ringankan prosesor: pencarian langkah dibuat lebih cepat dan bergiliran, HUD Jelajah hanya menggambar yang berubah, lonjakan diratakan.
2. Ringankan Jelajah Rendah.
3. Tombol dan tulisan menu dibesarkan.
4. Kaki tidak meluncur, siku kiper dihaluskan.
5. Tombol laga memudar saat menutupi pemain; petunjuk tombol saat laga pertama.
6. Tombol "Kirim laporan" (tipe HP dan fps, atas persetujuan pemain).
