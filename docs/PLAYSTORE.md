# Persiapan Google Play FUTSAL 27

Dokumen persiapan saja. Belum ada akun developer, belum ada pembayaran, belum ada
submit. Semua syarat di bawah diperiksa dari halaman resmi Google pada
26 Desember 2026. Aturan Google bisa berubah, periksa lagi halaman resminya
sebelum membayar dan sebelum submit.

## Syarat resmi yang berlaku sekarang

1. Akun developer Play Console: biaya pendaftaran sekali bayar US$25, tidak ada
   biaya tahunan. Dibayar dengan kartu kredit atau debit atas nama resmi,
   kartu prabayar tidak diterima, dan biaya tidak dikembalikan bila data
   identitas tidak valid. Pendaftar harus berusia minimal 18 tahun dan
   melewati verifikasi identitas.
   Sumber: Play Console Help, Get started with Play Console,
   https://support.google.com/googleplay/android-developer/answer/6112435?hl=en
2. Akun personal baru: akun personal yang dibuat setelah 13 November 2023
   wajib menjalankan uji tertutup (closed test) dengan minimal 12 penguji
   yang ikut terus menerus minimal 14 hari, baru bisa mengajukan akses
   produksi dari Dashboard Play Console. Penguji yang keluar lalu masuk lagi
   mengulang hitungan 14 harinya. Sesudah pengajuan, Google meninjau jawaban
   soal pengujian dan kesiapan rilis, dan bisa meminta pengujian dilanjutkan
   bila penguji kurang atau keterlibatan penguji dinilai kurang.
   Sumber: Play Console Help, App testing requirements for new personal
   developer accounts,
   https://support.google.com/googleplay/android-developer/answer/14151465?hl=en
3. Target API: sejak 31 Agustus 2026 aplikasi baru dan pembaruan untuk HP dan
   tablet wajib menargetkan Android 16 (API level 36) atau lebih tinggi untuk
   bisa diajukan ke Google Play.
   Sumber: Play Console Help, Target API level requirements for Google Play
   apps,
   https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB
   Keadaan game ini: APK sekarang targetSdkVersion 35 (diperiksa dengan aapt2
   pada build-test/futsal-27.apk, 26 Desember 2026), jadi BELUM memenuhi
   syarat ini. Preset Android Play AAB di export_presets.cfg sudah diset
   gradle_build/target_sdk 36, tetapi hasil AAB-nya wajib dibuktikan dan
   diuji di HP Android 16 sebelum submit, karena template Godot 4.5.1
   bawaannya menargetkan API 35. Pilihan lain yang menunggu keputusan IHSAN:
   naik versi Godot yang template bawaannya sudah API 36.
4. Format AAB: sejak Agustus 2021 aplikasi baru wajib diterbitkan dengan
   Android App Bundle (AAB), bukan APK. AAB yang diunggah ditandatangani
   upload key milik pengembang, lalu Google menandatangani APK distribusi
   lewat Play app signing.
   Sumber: Play Console Help,
   https://support.google.com/googleplay/android-developer/answer/9844279?hl=en-GB
   dan Use Play app signing,
   https://support.google.com/googleplay/android-developer/answer/9842756?hl=en-GB
5. Anak dan keluarga: bila salah satu kelompok usia sasaran mencakup anak,
   aplikasi wajib mematuhi Google Play Families Policy Requirements,
   termasuk konten yang pantas untuk anak, kebijakan privasi yang akurat,
   dan hanya SDK iklan tersertifikasi keluarga bila ada iklan. Kelompok usia
   sasaran wajib dinyatakan di Play Console sebelum terbit, dan Google bisa
   menilai sendiri dari gambar dan bahasa di dalam aplikasi.
   Sumber: Google Play Families policies,
   https://support.google.com/googleplay/android-developer/answer/9893335
   dan Manage target audience and app content settings,
   https://support.google.com/googleplay/android-developer/answer/9867159?hl=en-HK
6. Deklarasi data dan iklan: semua pengembang wajib mengisi formulir Data
   safety di Play Console, termasuk aplikasi yang tidak mengumpulkan data
   pengguna sama sekali, dan tetap wajib menyediakan tautan kebijakan
   privasi. Keberadaan iklan juga wajib dinyatakan di halaman App content,
   dan aplikasi beriklan mendapat label Contains ads.
   Sumber: Provide information for Google Play's Data safety section,
   https://support.google.com/googleplay/android-developer/answer/10787469
   dan Prepare your app for review,
   https://support.google.com/googleplay/android-developer/answer/9859455?hl=en-ZA
7. Kuesioner rating konten wajib diisi untuk mendapat rating usia per wilayah.
   Sumber: Content rating requirements,
   https://support.google.com/googleplay/android-developer/answer/9859655
8. Aset toko: ikon 512x512 PNG 32 bit maksimal 1024 KB, gambar fitur
   (feature graphic) 1024x500 JPEG atau PNG 24 bit tanpa alpha, minimal dua
   tangkapan layar (JPEG atau PNG 24 bit, sisi 320 sampai 3840 px), dan
   untuk game disarankan minimal tiga tangkapan layar lanskap 16:9 minimal
   1920x1080 yang menunjukkan permainan sebenarnya. Nama aplikasi maksimal
   30 karakter, deskripsi singkat maksimal 80 karakter, deskripsi panjang
   maksimal 4000 karakter.
   Sumber: Add preview assets to showcase your app,
   https://support.google.com/googleplay/android-developer/answer/9866151?hl=en-my
   dan Best practices for your store listing,
   https://support.google.com/googleplay/android-developer/answer/13393723

## Keputusan yang menunggu IHSAN

1. Buat akun developer atau tidak, dan kapan. Biayanya US$25 sekali bayar
   dengan kartu atas nama resmi IHSAN sendiri. Ini satu satunya biaya wajib
   dari Google untuk jalur ini.
2. Jenis akun: personal (kena uji tertutup 12 penguji 14 hari) atau
   organisasi (perlu nomor D-U-N-S dan dokumen organisasi). Untuk keadaan
   sekarang personal adalah jalur wajar, tetapi keputusannya milik IHSAN.
3. Nama pengembang yang tampil di toko, misalnya Bilhaqtech atau nama lain.
4. Kelompok usia sasaran yang dinyatakan. Game ini dimainkan anak dan
   tampilannya ramah anak, jadi pilihan jujurnya mencakup anak dan tunduk
   pada Families Policy. Umur persisnya, misalnya mulai 6 tahun atau 9 tahun,
   keputusan IHSAN. Jangan menyatakan dewasa saja untuk menghindari aturan
   keluarga, Google menilai dari isi aplikasi juga.
5. Siapa 12 penguji uji tertutupnya. Harus orang sungguhan dengan akun Google
   dan HP Android, ikut 14 hari terus menerus. Rekrut lebih dari 12 supaya
   aman bila ada yang keluar.
6. Upload key rilis: dibuat dan disimpan IHSAN sendiri di tempat aman di luar
   repo, jangan pernah di-commit. Debug keystore yang ada di repo hanya untuk
   APK test dan tidak boleh dipakai submit.
7. Target API 36: buktikan preset AAB dengan target_sdk 36 dan uji di HP,
   atau naik versi Godot dulu. Jangan submit sebelum salah satu terbukti.
8. Kebijakan privasi: halaman publik yang wajib ada sebelum formulir Data
   safety bisa selesai. Draf isinya ada di bawah, tempat menerbitkannya
   (misalnya haqstudio.my.id) keputusan IHSAN.
9. Harga: gratis atau berbayar, dan negara distribusi. Draf di bawah
   mengasumsikan gratis tanpa pembelian di dalam aplikasi, sesuai keadaan
   game sekarang.

## Draf teks toko Bahasa Indonesia

Nama aplikasi (maksimal 30 karakter):

FUTSAL 27

Deskripsi singkat (maksimal 80 karakter):

Futsal 3D 5 lawan 5 dari gang sampai arena. Mabar lokal, tanpa iklan.

Deskripsi panjang (draf, sesuaikan sebelum submit):

Mulai dari gang belakang rumah, naik sampai arena nasional.

FUTSAL 27 adalah game futsal 3D 5 lawan 5 berbahasa Indonesia. Kendalikan
timmu dengan stik layar, gocek lawan, oper, terobos, dan tembak. Lawan
komputer, main berdua satu layar, atau mabar dua HP lewat WiFi atau hotspot
yang sama tanpa internet dan tanpa server.

Yang ada di dalam game:

- Karier pemain: buat satu pemainmu sendiri, main hanya sebagai dia, dari
  cadangan tim gang naik lewat Liga Lokal Indonesia lima tingkat, gang,
  kampung, kecamatan, kota, sampai nusantara, dan kejar panggilan timnas.
  Ada jadwal semusim, klasemen, dan bonus koin akhir musim.
- Karier tim dan turnamen 5 piala dengan bagan, klasemen, target klub,
  transfer pemain, pemain muda, dan lemari piala.
- 29 gocekan, juggling, tendangan salto, plus dua jurus baru: Sodok Lewat
  dan Congkel Putar.
- 4 lapangan: gang sore, gang malam, GOR, dan arena, lengkap dengan tribun
  penonton yang bersorak saat gol.
- Dua komentator berbahasa Indonesia yang menyebut nama pemain, gocekan,
  dan skor, lalu memberi saran.
- Musik menu, sorakan penonton, dan suara lapangan yang volumenya bisa
  diatur sendiri sendiri.
- Lima sudut kamera yang bisa diganti di tengah laga.
- Toko bola, seragam, dan perayaan gol, termasuk bola panda bercap kaki,
  semua dibeli dengan koin hasil bermain. Tidak ada pembelian uang asli.
- Latihan bernilai C sampai S dan 30 babak tantangan.
- Tayangan ulang gol yang bisa dilewati, 8 selebrasi, dan nilai tiap pemain.
- Tombol layar bisa ditata sendiri, atau main pakai stik Bluetooth dan USB.
- Logo, seragam, wajah, rambut, dan sepatu pemain bisa diatur sendiri.

Tanpa iklan. Tanpa akun. Tanpa pembelian di dalam aplikasi. Simpanan
permainan hanya ada di HP kamu. Mabar hanya lewat jaringan lokal dengan HP
lain di dekatmu, tidak ada server dan tidak ada data yang dikirim ke
internet.

Catatan kejujuran draf: tidak menyebut iOS karena belum ada versi iOS yang
terbukti jalan. Tidak menyebut donasi karena donasi hanya ada di web, bukan
di dalam game. Kata gratis tidak dipakai di deskripsi singkat mengikuti
panduan aset Google yang melarang kata harga dan promosi di aset pratinjau.

## Aset yang dibutuhkan dan yang sudah ada

1. Ikon toko 512x512 PNG maksimal 1024 KB: SUDAH ADA, icon.png di akar repo
   persis 512x512 dan 348125 byte.
2. Gambar fitur 1024x500 tanpa alpha: BELUM ADA persis ukuran itu. Bahan
   terdekat web/aset/arena.jpg, gang.jpg, gor.jpg (1600x900) dan
   docs/foto/logo.jpg (1280x576). Perlu dibuat khusus 1024x500 dari bahan
   itu, jangan asal potong logo saja.
3. Tangkapan layar: syarat minimal dua, saran game tiga lanskap 16:9 minimal
   1920x1080. Yang sudah ada: docs/foto/menu.jpg, bebas.jpg, logo.jpg
   (1280x576), gol.jpg (1280x800), web/aset/arena.jpg, gang.jpg, gor.jpg
   (1600x900), web/aset/cuplikan.jpg (1280x720), dan foto paket di
   build-test/foto (960x540 sampai 1280x720, sebagian latar polos karena
   render uji, jangan dipakai untuk toko). Semuanya di bawah 1920x1080,
   jadi untuk saran kualitas Google perlu tangkapan baru 1920x1080 dari HP
   atau tablet sungguhan yang menunjukkan laga, karier pemain, dan mabar.
   Yang ada sekarang cukup untuk syarat minimal, belum cukup untuk saran
   kualitasnya.
4. Video pratinjau YouTube: tidak wajib, disarankan untuk game. Belum
   disiapkan khusus Play, keputusan IHSAN memakai video yang mana.
5. Kebijakan privasi publik: BELUM ADA halamannya. Draf isi di bawah.
6. AAB rilis bertanda tangan upload key IHSAN: BELUM ADA dan memang belum
   boleh dibuat sebelum keputusan akun dan key. Presetnya sudah disiapkan,
   lihat bagian AAB.

## Draf jawaban deklarasi berdasarkan perilaku game sebenarnya

Diperiksa dari kode pada 26 Desember 2026: scripts/mabar.gd (mabar ENet dan
pencarian ruang UDP hanya di jaringan lokal WiFi atau hotspot yang sama,
tanpa server), export_presets.cfg (satu satunya izin Android adalah
permissions/internet, yang dipakai mabar lokal), tidak ada SDK iklan, tidak
ada akun atau login, tidak ada pembelian di dalam aplikasi, koin hanya dari
bermain, donasi Saweria hanya ada di web haqstudio.my.id dan tidak dibuka
dari dalam game.

1. Iklan (App content, Ads): No, aplikasi tidak mengandung iklan.
2. Data safety, apakah aplikasi mengumpulkan atau membagikan data pengguna:
   No. Tidak ada data yang dikumpulkan ke server pengembang, tidak ada
   analitik, tidak ada laporan kerusakan pihak ketiga, tidak ada ID iklan.
   Simpanan tim, karier, koin, dan setelan hanya tersimpan lokal di
   perangkat. Nama pemain dan nama tim buatan pengguna hanya ada di
   perangkat itu, dan saat mabar hanya dikirim ke HP lawan di jaringan
   lokal yang sama sebagai bagian dari laga, bukan ke pengembang.
   Catatan jujur: jawaban No ini harus diperiksa ulang terhadap AAB final,
   termasuk pustaka bawaan template Godot, sebelum benar benar diajukan.
3. Akun pengguna: tidak ada pembuatan akun, jadi tidak ada kewajiban jalur
   hapus akun. Hapus data cukup dengan menghapus data aplikasi atau
   mencopot aplikasi, karena semua simpanan lokal.
4. Pembelian di dalam aplikasi: tidak ada.
5. Target audience: mencakup anak, umur persis menunggu keputusan IHSAN.
   Karena tidak ada iklan dan tidak ada pengumpulan data, syarat keluarga
   soal SDK iklan dan ID iklan tidak terpicu, tetapi konten tetap harus
   pantas anak dan kebijakan privasi tetap wajib.
6. Rating konten kuesioner: jawab jujur, olahraga futsal tanpa kekerasan
   grafis, tanpa judi, tanpa konten dewasa, ada interaksi pengguna sebatas
   mabar jaringan lokal dengan orang di dekatnya, bukan obrolan daring
   terbuka. Rating akhirnya ditentukan kuesioner Google, jangan dikarang
   di dokumen ini.
7. Akses aplikasi untuk peninjau: semua fitur terbuka tanpa login, tidak
   perlu kredensial peninjau.

Draf isi kebijakan privasi (terbitkan sebagai halaman publik sebelum submit):

Kebijakan Privasi FUTSAL 27. FUTSAL 27 tidak mengumpulkan, menyimpan, atau
membagikan data pribadi pengguna. Game tidak memakai akun, iklan, analitik,
atau layanan pelacakan pihak ketiga. Simpanan permainan seperti tim, karier,
koin, dan setelan hanya tersimpan di perangkat pengguna dan terhapus bila
data aplikasi dihapus atau aplikasi dicopot. Fitur mabar hanya menghubungkan
dua perangkat di jaringan lokal yang sama (WiFi atau hotspot), data laga
hanya bertukar antara kedua perangkat itu dan tidak dikirim ke server mana
pun. Pertanyaan soal kebijakan ini bisa dikirim ke alamat kontak pengembang
yang tercantum di halaman toko. Tambahkan nama pengembang dan alamat kontak
sebenarnya sebelum diterbitkan, jangan memakai alamat contoh.

## AAB: preset dan langkahnya

Preset Android Play AAB sudah ditambahkan di export_presets.cfg: Gradle
build menyala, format ekspor AAB, target_sdk 36, paket dan ikon sama dengan
preset Android, versi mengikuti preset yang ada. Preset Android lama tidak
diubah, APK test tetap dibangun seperti sebelumnya.

Syarat membangun AAB: template ekspor Godot 4.5.1 terpasang, Android build
template terpasang di proyek (folder android/build, dibuat dari menu Project
di editor Godot atau dari android_source.zip di template), OpenJDK 17,
Android SDK, dan upload key rilis milik IHSAN untuk hasil yang bisa submit.
AAB bertanda tangan debug keystore hanya bukti jalur dan TIDAK BISA
disubmit ke Play.

Status bukti jalur di VM ini, dicoba 26 Desember 2026: template ekspor
Godot 4.5.1 dan Android build template berhasil dipasang di salinan uji,
preset Android Play AAB terbaca Godot dan memicu Gradle build, tetapi
Gradle daemon di VM ini selalu mati sebelum menjawab kliennya, pesan
persisnya Could not receive a message from the daemon. Ini batas sandbox
VM yang sama dengan yang sudah tercatat untuk build Android lain, bukan
kesalahan preset. Jadi AAB debug BELUM terbukti terbentuk, target_sdk 36
belum terbukti di hasil nyata, dan jalur AAB jangan diklaim beres hanya
karena presetnya ada. Bukti berikutnya yang masuk akal: jalankan preset
yang sama di CI GitHub atau di komputer biasa dengan Android SDK, lalu
periksa targetSdkVersion hasil AAB dan uji pasang di HP. Workflow CI baru
untuk itu menunggu pemasangan dari akun berscope workflow, sama seperti
workflow iOS.

## Langkah submit persis sesudah akun ada

1. IHSAN membuat akun Play Console sendiri, membayar US$25 sekali, memilih
   personal atau organisasi, dan menyelesaikan verifikasi identitas dan
   perangkat. Muse tidak membuat akun dan tidak membayar.
2. IHSAN membuat upload key rilis dan menyimpannya di luar repo beserta kata
   sandinya di tempat aman. Jangan kirim kata sandi lewat chat.
3. Terbitkan kebijakan privasi di halaman publik dan catat alamatnya.
4. Bangun AAB rilis dari preset Android Play AAB dengan upload key itu,
   periksa targetSdkVersion 36 dan versionCode lebih tinggi dari unggahan
   sebelumnya, lalu uji pasang dan main di HP sungguhan termasuk mabar.
5. Di Play Console buat aplikasi baru: nama FUTSAL 27, bahasa bawaan Bahasa
   Indonesia, game, gratis atau berbayar sesuai keputusan, dan setujui
   Play app signing. Nama paket com.ihsanbil.futsalkampung bersifat permanen
   sesudah unggahan pertama, pastikan memang itu yang mau dipakai.
6. Isi Store listing dari draf di atas: deskripsi singkat dan panjang, ikon
   512, gambar fitur 1024x500, tangkapan layar, kategori game olahraga,
   kontak pengembang, dan alamat kebijakan privasi.
7. Isi App content: iklan No, Data safety sesuai draf, target audience
   mencakup anak sesuai keputusan umur, kuesioner rating konten, akses
   aplikasi tanpa login.
8. Unggah AAB ke uji tertutup (closed testing), undang minimal 12 penguji
   sungguhan, dan biarkan mereka ikut terus menerus minimal 14 hari.
   Kumpulkan masukan mereka, perbaiki yang perlu dengan versionCode baru.
9. Sesudah 14 hari dan 12 penguji terpenuhi, ajukan akses produksi dari
   Dashboard dan jawab pertanyaan pengujian dengan jujur.
10. Sesudah akses produksi disetujui, buat rilis produksi dari AAB yang sama
    atau yang lebih baru, isi catatan rilis, periksa negara distribusi,
    lalu kirim untuk ditinjau. Jangan menekan tombol rilis publik sebelum
    IHSAN menyatakan siap.
