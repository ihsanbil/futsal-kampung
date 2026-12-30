# Jelajah Kampung
Ide pemilik 30 Des 2026: tambah open world. Disetujui hari itu juga, dikerjakan sesudah rilis 1.1.8.

Satu kampung kecil yang ramai, bukan kota besar yang kosong. Ukurannya sekitar 160 x 100 meter, menyeberanginya dengan lari kira kira setengah menit. Denah: `docs/jelajah.jpg`.

## Yang membuat orang betah
Jalan > ketemu warga > ditantang > main bola 1 sampai 3 menit > dapat koin dan teman baru > tempat baru terbuka.

- **12 warga penantang**, masing-masing punya nama, wajah, dan gaya main sendiri (jago gocek, kiper, tukang tembak). Kalahkan, lalu mereka bisa masuk Tim saya.
- **Laga di lapangan gang mulai di tempat**, tanpa layar muat, karena lapangannya bagian dari kampung.
- **Bola selalu bisa dibawa**: giring di gang, juggling, tendang ke tembok, oper ke anak kampung.
- **Hadiahnya memakai yang sudah ada**: koin, XP, jersey, sepatu, pemain. Tidak ada mata uang baru dan tidak ada uang asli.

## Tempat
| Tempat | Gunanya | Memakai yang sudah ada |
| --- | --- | --- |
| Rumahmu | mulai di sini, ganti jersey, lihat piala | Tim saya, lemari piala |
| Lapangan gang | tantangan 1 lawan 1, 3 lawan 3, 5 lawan 5 | laga dan komentator |
| Warung | minum untuk tenaga laga berikutnya, dengar kabar siapa yang sedang mencari lawan | toko |
| Pos ronda | misi harian | misi |
| Toko sepatu | sepatu, jersey, aksesori | toko |
| Tembok coret | tembak sasaran | latihan tembak |
| Gang sempit | giring melewati orang dan jemuran, berpacu waktu | latihan giring |
| Sekolah | 3 lawan 3 lapangan kecil | laga |
| Balai RT | daftar Piala antar-RT | turnamen |
| Angkot | ke GOR dan arena, terbuka menurut karier | GOR dan arena |
| Jembatan kali | jalan ke kampung sebelah, untuk nanti | belum ada |

## Tahap
**Tahap 1, percobaan.** Rumahmu, satu gang, dan lapangan. Satu warga yang bisa diajak ngobrol dan ditantang. Kamera dari belakang, bola bisa dibawa. Dicoba pemilik di tablet dan laptop. Lanjut hanya kalau lancar, tidak burik, dan terasa seru.
**Tahap 2, kampung ramai.** Warung, pos ronda, toko, tembok coret, gang sempit, 12 warga penantang, merekrut pemain, sore dan malam.
**Tahap 3, cerita.** Sekolah, balai RT, angkot ke GOR dan arena, disambungkan ke Karier dan cerita "Dari Gang ke Arena Nasional".
**Tahap 4, bareng teman.** Jalan-jalan satu kampung dengan teman online, lalu saling menantang.

## Keputusan
- Tokohnya pemain Karier buatanmu, supaya kemajuannya satu.
- Kamera dari belakang badan dan mengikuti sendiri. Begitu laga mulai, kamera pindah ke kamera laga yang biasa.
- Masuk lewat menu sendiri dulu. Kalau sudah bagus, baru dijadikan layar pembuka Karier.

## Kendali
- HP: stik kiri untuk jalan. Tombol kanan hanya tiga: lari, bola, dan satu tombol yang berubah menurut keadaan (ngobrol, masuk, tantang).
- Stik: kiri jalan, R1 lari, silang ngobrol, kotak bola, kanan melihat sekitar. Sama dengan kebiasaan di laga.

## Teknis
- Sudah ada: gerakan jalan, joging, lari, sprint, melambai, dan bertolak pinggang (`gerakan.res`); model jauh yang ringan (`jauh.res`); rumah, warung, pos ronda, motor, dan pohon (`field.gd` `_kampung`); cahaya sore dan malam.
- Belum ada: rumah yang bagus dari dekat (yang sekarang dibuat untuk dilihat dari lapangan, deret belakangnya hanya atap), gerakan ngobrol, duduk, dan minum, jalur jalan warga, tabrakan dengan rumah, kamera belakang.
- Kampung dibagi petak sekitar 30 meter. Petak jauh digambar versi ringan, yang tertutup rumah tidak digambar. Sekarang seluruh kampung satu gumpalan, jadi harus dipecah dulu.
- Sasaran: 30 gambar per detik di tablet pemilik (Mali-G57) dan tetap jalan di HP RAM 4 GB. Warga bergerak penuh paling banyak 8 di dekat pemain, sisanya versi ringan.
- `player.gd` bergantung pada `match.gd` (bola, keadaan laga). Paling aman: mode baru di `match.gd` seperti latihan "santai", isinya di berkas sendiri (`jelajah.gd`), bukan menyalin pemain.
- Laga, ranked, dan mabar yang sekarang tidak boleh berubah. Tes lama harus tetap lulus.

## Risiko
- Kamera dekat membuat badan dan rumah terlihat jelas. Kalau gambarnya kurang bagus, langsung terasa burik. Karena itu tahap 1 kecil tapi harus rapi.
- Pekerjaan terbesarnya rumah dan jalan yang bagus dari dekat, bukan kodenya.
- Ukuran unduhan akan naik.
