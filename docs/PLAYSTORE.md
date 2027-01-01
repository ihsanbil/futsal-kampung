# FUTSAL 27 di Google Play

Diperiksa 31 Desember 2026. Aturan Google bisa berubah, jadi buka lagi sumbernya sebelum mengirim.
Yang menekan tombol kirim di Play Console selalu pemilik akun, bukan Claude.

## Keadaan sekarang

| Syarat | Keadaan |
| --- | --- |
| Berkas `.aab` ([App Bundle](https://developer.android.com/guide/app-bundle)) | Dirakit workflow "Bangun Google Play" |
| Target Android 16 / API 36 ([syarat](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)) | Sudah |
| Bagian dasar paling besar 200 MB, sisanya di paket aset ([batas](https://support.google.com/googleplay/android-developer/answer/9859372?hl=en)) | Dasar 50 MB, paket aset 271 MB. Unduhan pemain sekitar 309 MB |
| Halaman memori 16 KB | Sudah |
| Izin | Hanya internet dan getar |
| Tidak memperbarui diri di luar Play ([kebijakan](https://support.google.com/googleplay/android-developer/answer/16559646?hl=en)) | Versi Play membuka halaman Play, bukan unduhan di web |
| Lapor dan blokir di chat ([kebijakan UGC](https://support.google.com/googleplay/android-developer/answer/9876937?hl=en)) | Ada, plus saringan kata |
| Hapus akun dari game dan dari web | Ada, `https://haqstudio.my.id/privasi/#hapus` |
| Donasi | Hanya di web. Tautannya tidak boleh ada di versi Play ([pembayaran](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en)) |
| Gambar fitur 1024x500 dan tangkapan layar 1920x1080 | `docs/foto/play/` |

## Urutan mengunggah

1. **Buat aplikasi.** Nama `FUTSAL 27`, bahasa Indonesia, Game, Gratis. Nama paket `com.haqstudio.futsal27` (pilihan pemilik,
   1 Januari 2027), permanen sesudah unggahan pertama. Nama ini baru, jadi tidak butuh APK pembuktian.
2. **Kunci tanda tangan: pakai yang dibuatkan Google** (pilihan bawaan). Kunci versi web tidak perlu dipindahkan, karena dengan
   nama paket yang berbeda versi Play memang aplikasi terpisah. Kunci rilis dipakai sebagai kunci unggah.
3. **Isi App content** dengan jawaban di bawah.
4. **Isi halaman toko** dengan teks dan gambar di bawah.
5. **Uji tertutup.** Akun pribadi baru wajib punya paling sedikit 12 penguji yang ikut 14 hari berturut-turut
   ([syarat](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)). Ajak 15 sampai 20 orang supaya
   aman kalau ada yang keluar.
6. **Ajukan akses produksi** dari Dashboard, jawab pertanyaan ujinya apa adanya, lalu rilis.
7. **Ubah tahapnya di panel admin, tab Rilis.** Uji tertutup lolos: pilih "Beta dibuka" dan tempel tautan betanya. Sudah
   tayang: pilih "Sudah rilis", isi alamat toko dan versinya. Halaman beta, tombol di halaman depan, dan pengumuman otomatis
   ikut berubah. Versi itu yang wajib untuk pemain dari Play, jadi naikkan hanya sesudah versi barunya lolos tinjauan.

## Versi web tetap `com.ihsanbil.futsalkampung`

Supaya pemain lama tetap bisa memperbarui tanpa kehilangan simpanan. Akibatnya versi Play dan versi web terpasang sebagai dua
aplikasi, dan progres offline tidak ikut pindah. Yang ikut hanya progres akun online.

Nama lama ini juga harus didaftarkan: sejak 30 September 2026 Android bersertifikat di Indonesia menolak pemasangan baru dari
aplikasi yang belum terdaftar ([verifikasi pengembang](https://developer.android.com/developer-verification)). Caranya di Play
Console, halaman Android developer verification, Register package name
([panduan](https://support.google.com/googleplay/android-developer/answer/16761053?hl=en)). Pilih sidik `CA:55:A5:9A...` (kunci
rilis, Android 9 ke atas). Sidik `FA:53:C5:75...` adalah kunci lama untuk Android 7 dan 8, tambahkan sesudahnya. Kunci lama itu ada
di repo publik, jadi pendaftarannya jangan ditunda. APK pembuktiannya dibuat `tools/play/bukti.sh` dengan kode yang disalin
pemilik dari Play Console miliknya.

## Jawaban App content

**Iklan:** tidak ada.

**Akses aplikasi:** sebagian fitur butuh masuk. Main offline terbuka langsung. Buat satu akun khusus peninjau di game, lalu
tulis username dan PIN-nya di formulir itu, jangan di tempat lain.

**Kelompok usia:** 13-15, 16-17, dan 18 ke atas. Akun online memang untuk 13 tahun ke atas, dan ada adegan berantem. Jangan
pilih usia di bawah 13, karena itu membawa aturan Keluarga.

**Rating konten:** jawab apa adanya. Ada berantem tangan kosong dengan preman di mode Jelajah, dan darah yang bisa dimatikan.
Pemain bisa saling mengobrol. Tidak ada judi, konten seksual, narkoba, atau pembelian. Gacha memakai koin hasil bermain dan
peluangnya ditulis di game.

**Data safety:** ya, mengumpulkan data. Tidak dibagikan ke pihak lain. Terenkripsi saat dikirim. Pemain bisa minta dihapus.

| Jenis di formulir | Isinya | Wajib? | Tujuan |
| --- | --- | --- | --- |
| Personal info, Email address | Email akun online | Pilihan pemain (offline tanpa akun) | Account management, Developer communications (**yang kedua ditambah sesudah tinjauan pertama lolos**, karena pemain sekarang bisa dikirimi email kabar) |
| Personal info, User IDs | Username | Pilihan pemain | App functionality, Account management |
| Messages, Other in-app messages | Pesan yang dilaporkan, disimpan 30 hari | Pilihan pemain | App functionality, Fraud prevention and security |
| App activity, Other actions | Save game, poin, riwayat laga online | Pilihan pemain | App functionality |
| App info and performance, Diagnostics | Laporan kelancaran, hanya kalau tombolnya ditekan | Pilihan pemain | Analytics |

Tidak ada lokasi, kontak, foto, ID iklan, atau pustaka analitik.

**Kebijakan privasi:** `https://haqstudio.my.id/privasi/`

**Berita, kesehatan, keuangan, pemerintah:** bukan.

## Halaman toko

Nama:

> FUTSAL 27

Deskripsi singkat:

> Futsal 3D dari gang sampai arena nasional. Main offline, online, dan mabar WiFi.

Deskripsi panjang:

> Mulai dari gang belakang rumah, naik sampai arena nasional.
>
> FUTSAL 27 adalah game futsal 3D 5 lawan 5 buatan Indonesia. Gocek, oper, terobos, lalu tembak. Aturannya futsal sungguhan: pelanggaran menumpuk, kartu, tendangan penalti kedua, dan kiper yang tidak boleh sembarangan memegang operan balik.
>
> JELAJAH KAMPUNG
> Jalan bebas di kampung, tantang tim gang lain, kerjakan misi cerita, beli motor, dan bangun kariermu dari pemain cadangan sampai punya klub sendiri. Peta kecamatan di Indonesia bisa diunduh sebagai tambahan.
>
> CARA MAIN
> - Laga cepat, karier pemain, karier tim, turnamen, dan 30 tantangan
> - Berdua di satu layar, atau mabar dua HP lewat WiFi dan hotspot tanpa internet
> - Online: Ranked, main 2 lawan 2, dan bertemu pemain lain di kampung (butuh akun, 13 tahun ke atas)
>
> DI LAPANGAN
> - 29 gocekan, juggling, dan tendangan salto
> - Gang sore, gang malam, GOR, dan arena nasional
> - Komentator berbahasa Indonesia
> - Tayangan ulang gol yang bisa dibagikan
>
> ATUR SENDIRI
> - Tombol layar bisa digeser dan dibesarkan
> - Bisa pakai stik Bluetooth atau USB
> - Seragam, logo, sepatu, dan wajah pemain
> - Pilihan grafis dari Rendah sampai Ultra
>
> Main offline tidak butuh akun dan tidak mengirim data. Semua koin didapat dari bermain.
>
> Saran dan laporan: admin@haqstudio.my.id

Kategori: Sports. Kontak: `admin@haqstudio.my.id`, `https://haqstudio.my.id`.

## Claude ikut mengurus lewat kunci khusus

Tanpa kata sandi akun. Pemilik membuat service account di Google Cloud, mengundang emailnya di Play Console hanya untuk game
ini, lalu menempel isi berkas JSON-nya sendiri di secret GitHub `PLAY_KUNCI`. Kuncinya tidak boleh lewat chat atau masuk repo.
Mencabutnya: hapus email itu dari Users and permissions, atau hapus kuncinya di Google Cloud.

Izin yang dicentang: View app information (read-only), Release to testing tracks, Manage testing tracks and edit tester lists,
Manage store presence, Manage policy related pages, Edit and delete draft apps. Jangan pilih Admin, data keuangan, pesanan, atau
Release to production.

Perintahnya ditulis di `tools/play/perintah.txt`, lalu workflow "Urus Play Console" menjalankannya: `cek - coba`,
`toko - simpan`, atau `unggah alpha simpan`. Versi selalu masuk sebagai draf di jalur uji. Membuat aplikasi, kunci tanda tangan,
rating konten, kelompok usia, dan tombol kirim untuk ditinjau tetap dikerjakan pemilik di Play Console.

## Merakit dan menguji

Jalankan workflow "Bangun Google Play". Hasilnya `futsal-27.aab` yang sudah ditandatangani kunci rilis. Workflow itu juga
memasang gamenya dengan cara yang sama seperti Google Play di Android 12, 14, dan 16 tiruan, lalu bermain seperti pemain baru: Main offline, buat tim, buat pemain,
Belajar main. Lulus hanya kalau lapangannya benar-benar tampil di layar. `version/code` harus naik di setiap unggahan.
