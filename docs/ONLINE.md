# FUTSAL 27 online: akun, save awan, seru-seruan, ranked, dan chat tersaring

Dokumen rencana dan keadaan nyata per 27 Desember 2026. Server produksi
live di https://futsal-kampung.go.altare.global pada Altare Singapore
Always Free dengan Postgres terhubung, `GET /healthz` menjawab ok, dan
konstanta `SERVER` game menunjuk alamat itu. Uji akun produksi memakai
email IHSAN sendiri membuktikan daftar, kode verifikasi dari
noreply@haqstudio.my.id masuk Gmail, verifikasi, masuk, unggah dan muat
save versi 1, lalu akun uji dihapus dan masuk sesudah hapus ditolak.
Yang belum terbukti adalah laga dua HP jaringan berbeda di tangan pemain,
jadi jangan mengklaim rasa online dan ranked sudah final sebelum uji itu.

Keputusan yang berlaku dari IHSAN: online memakai akun supaya save pemain
tersimpan, akun di server kita sendiri bukan penyedia login luar, dan email
wajib asli terverifikasi kepemilikannya. Pemain harus aman: chat global dan
chat ruang teman disaring server, tanpa chat pribadi antar orang asing,
tanpa nama asli, tanpa nomor HP, tanpa tanggal lahir.

## Pilihan awal: Mode Offline atau Mode Online

Keputusan IHSAN 27 Desember 2026: layar pertama sesudah pembuka ada dua
pilihan besar berikon. **Mode Offline** langsung beranda dan main tanpa
akun, karier, liga, toko, dan laga jalan dengan save lokal di HP.
**Mode Online** diarahkan ke login atau daftar, wajib masuk akun sebelum
beranda online, chat, teman, Seru-seruan, dan Ranked. Pemain yang sesinya
tersimpan dan masih berlaku memilih Online langsung lanjut tanpa login
ulang. Keluar akun kembali ke pilihan Offline atau Online. Save lokal
Mode Offline tetap bisa diunggah sesudah daftar dan verifikasi online,
bentrok save ditanya memilih, tidak ditimpa diam diam. Tanpa internet,
pilihan Online menjelaskan butuh internet untuk masuk atau daftar, Mode
Offline tetap jalan.

## Dua mode online yang jelas berbeda

Aturan tetap IHSAN 26 Desember 2026: mode online cuma dua, seru-seruan
dan ranked, dan keduanya harus beda tetap, tidak dicampur.

- **Seru-seruan**: main online santai. Ruang kode, undang teman, dan cari
  lawan acak santai boleh lintas platform PC dan mobile. Tidak ada poin
  peringkat, tidak ada hukuman kalah, putus koneksi tidak mengurangi apa
  pun. Ikon dunia dan warna hijau santai di kartu kiri layar Main Bareng.
- **Ranked**: tanding berjenjang. PC hanya ketemu PC, mobile hanya ketemu
  mobile, karena stik dan papan ketik tidak adil lawan sentuh. Poin dan
  tingkat peringkat tersimpan per akun dan per platform, mulai 1000 poin
  tingkat Gang, naik ke Kampung, Kecamatan, Kota, Nusantara. Menang
  tambah 25, kalah kurang 20, seri tambah 5, dan poin hanya berubah bila
  dua pemain melaporkan pemenang yang sama. Putus koneksi sesudah laga
  mulai berarti kalah dan lawan menang, poin berubah sekali; putus
  sebelum dua duanya tersambung tidak mengubah poin. Ikon piala dan warna
  emas serius di kartu kanan.
- Antrean keduanya terpisah di server dan tidak pernah dicampur. Laga
  seru-seruan tidak pernah mengubah poin ranked, dibuktikan tes server.
- Tahapan membukanya: seru-seruan ruang teman dibuka lebih dulu sesudah
  deploy dan email terbukti. Ranked dibuka sesudah ruang teman terbukti
  di dua HP jaringan berbeda, bukan sebelumnya.

## Tahapan dan syarat masuk serta berhenti

### Tahap 1: akun dan save awan

Isi: daftar username, email, PIN atau kata sandi; verifikasi email dengan
kode enam digit; masuk; save awan berversi; lupa PIN lewat email; ganti PIN;
keluar semua perangkat; hapus akun dan save.

Syarat masuk tahap ini: layanan kirim email dipilih dan kredensialnya dibuat
IHSAN sendiri, domain pengirim terverifikasi DNS, kebijakan privasi terbit,
dan layar akun di game selesai. Syarat berhenti dan tidak lanjut ke tahap
berikutnya: surat verifikasi tidak sampai ke kotak masuk uji Gmail dan
penyedia lain yang umum, atau save bentrok pernah menghilangkan progres pada
uji dua perangkat. Perbaiki dulu, jangan ditambal janji.

### Tahap 2: ruang kode

Isi: pemain yang sudah masuk membuat ruang kode enam digit sekali pakai,
temannya memasukkan kode, lalu laga berjalan lewat WebSocket dengan tuan
rumah menghitung laga seperti mabar LAN sekarang. Protokol laga versi 10
wajib sama di kedua HP. Chat ruang teman berjalan di kendali teks WebSocket
yang sama dan kena saringan yang sama dengan chat global.

Syarat masuk: tahap 1 terbukti di dua HP jaringan berbeda, dan integrasi
Godot memakai protokol persis di `server-online/README.md`. Syarat berhenti:
ping dan putus sambung membuat laga tidak layak dimainkan pada jaringan
seluler biasa, atau tuan rumah bisa curang dengan cara yang merusak
kepercayaan pemain. Ruang kode antar teman yang saling kenal risikonya lebih
kecil daripada matchmaking orang asing, jadi tahap ini duluan.

### Fondasi chat global bersama tahap 1 dan 2

Keputusan IHSAN 26 Desember 2026: chat global dibangun fondasinya bersama
akun dan ruang online supaya pemain bisa berinteraksi, dengan keamanan anak
sebagai syarat utama. Ini bukan chat bebas tanpa pagar:

- Hanya akun email terverifikasi yang sudah masuk yang bisa membaca dan
  menulis. Nama tampil username saja; email tidak pernah tampil atau
  dikirim ke klien lain.
- Aturan chat tertulis di `docs/ATURAN-CHAT.md`, dibuat 27 Desember 2026.
  Panel aturan tampil di chat global sebelum pertama kali menulis,
  pemain menyetujui sekali, persetujuan tercatat di server per akun
  beserta versi aturannya, dan tombol Aturan berikon membuka aturan lagi
  kapan pun. Belum menyetujui versi yang berlaku berarti belum bisa
  menulis di chat mana pun.
- Server menyaring kata kasar Bahasa Indonesia dan variasinya (huruf
  berulang, pemisah antar huruf, leet sederhana), hinaan, perundungan,
  SARA, konten dewasa, ancaman, tautan, nomor HP Indonesia, alamat
  email, data pribadi, ajakan pindah aplikasi chat lain, jual beli akun
  atau koin, curang dan exploit, serta menyamar jadi admin atau HAQ
  Studio. Bahasa daerah yang sopan boleh. Pesan
  kena saring tidak tampil ke pemain lain dan tidak disimpan; pengirim
  diberi tahu pesannya ditahan tanpa menyebut kata atau pola persis yang
  kena, supaya saringan tidak gampang diakali dari umpan baliknya.
- Batas panjang 200 karakter, jeda antar pesan, batas per menit, pesan
  berulang sama ditahan, dan bisu sementara otomatis bertahap untuk spam
  atau pesan tertahan berulang: 5 menit, 30 menit, 2 jam, 24 jam.
  Pelanggaran berat berulang membatasi akun dari chat dan ranked 7 hari;
  mode Seru-seruan tetap bisa dimainkan, chatnya tertutup.
- Tiap pesan bisa dilaporkan dan pengirimnya diblokir dari layar chat.
  Blokir berlaku chat global, chat ruang, dan undangan ruang: yang
  diblokir tidak bisa gabung ruang pembuat yang memblokirnya dan
  sebaliknya sejauh server tahu.
- Moderasi dipegang IHSAN sendiri pada tahap ini, lewat alat admin
  sederhana membisukan, membuka bisu, menonaktifkan, dan mengaktifkan
  akun, dilindungi token admin dari variabel lingkungan. Belum ada
  moderator lain dan belum ada janji jam tanggap; itu keputusan IHSAN
  sebelum chat dibuka ke pemain sungguhan.
- Tidak ada chat pribadi antar orang asing, dan itu keputusan keamanan
  anak yang disengaja. Fondasi teman dibangun 26 Desember 2026: tambah
  teman pakai username, undangan harus diterima dulu, tolak dan blokir
  tersedia, blokir memutus pertemanan dan undangan. Chat teman hanya
  antar teman yang saling menerima dengan saringan, lapor, dan blokir
  yang sama seperti chat global; riwayatnya maksimal 20 pesan terakhir
  per pasangan hanya di memori server. Teman online bisa diundang ke
  ruang kode dari layar ruang, menerima kartu undangan kecil di game,
  dan kode ruang manual tetap jalan sebagai jalur lain.
- Saringan kata tidak pernah sempurna. Karena itu lapor, blokir, bisu
  otomatis, dan alat admin adalah bagian fondasi, bukan tambahan nanti.
  Daftar kata saringan awal wajib ditinjau IHSAN sebelum dibuka.

Syarat membuka chat ke pemain sungguhan: aturan komunitas tertulis di
`docs/ATURAN-CHAT.md` dan tertanam di game serta server, kebijakan privasi
menyebut chat, token admin terpasang di lingkungan server, dan ada
kebiasaan memeriksa laporan. Syarat berhenti:
laporan tidak diperiksa, saringan bocor berulang untuk kata yang sama, atau
chat dipakai mengajak anak pindah aplikasi lain tanpa tertahan.

### Tahap 3: uji tertutup

Isi: kelompok kecil pemain sungguhan, misalnya kelas atau komunitas yang
dikenal, memakai akun dan ruang kode dalam waktu terbatas dengan kanal
laporan yang jelas.

Syarat masuk: tahap 2 stabil, pemantauan dan cadangan jalan, dan ada cara
menghapus akun serta menangani laporan penyalahgunaan. Syarat berhenti:
lonjakan gagal verifikasi email, keluhan save hilang, atau biaya dan batas
layanan gratis terlampaui tanpa keputusan IHSAN soal membayar.

### Tahap 4: matchmaking

Isi: cari lawan otomatis tanpa kode. Ini tahap paling berisiko untuk anak
karena mempertemukan orang asing, jadi chat tetap hanya yang tersaring
server, tidak ada chat pribadi orang asing, tidak ada nama asli, username
disaring, dan lapor serta blokir yang sudah ada wajib terbukti dipakai
sebelum tahap ini dibuka.

Syarat masuk: uji tertutup bersih, aturan main adil dan putus sambung sudah
diputuskan, kapasitas server terbukti pada beban uji, dan IHSAN menyetujui
secara khusus. Syarat berhenti: laporan perilaku buruk tidak tertangani,
atau kecurangan tuan rumah membuat hasil tidak dipercaya.

### Tahap 5: peringkat

Isi: papan peringkat dari hasil laga online. Peringkat hanya masuk akal bila
hasil laga bisa dipercaya, padahal tuan rumah menghitung laga di HPnya.

Yang berlaku: hasil yang dilaporkan sama oleh kedua pemain langsung
dihitung. Kalau hanya satu yang melapor, atau lawan meninggalkan laga,
server memutuskannya sendiri sesudah batas waktu.

Syarat masuk: ada cara memeriksa hasil yang cukup kuat, misalnya kedua
klien mengirim ringkasan hasil yang harus cocok dan laga yang tidak cocok
tidak dihitung, plus batas hadiah koin dari laga online. Syarat berhenti:
peringkat dimanipulasi dan tidak bisa dibedakan dari hasil jujur. Peringkat
lokal dan antar teman bisa lebih dulu daripada peringkat global.

## Arsitektur Altare dan Postgres

Rancangan awal satu proses Node.js di Altare Always Free Singapore, RAM
4 GiB, disk 15 GiB, satu slot app, deploy dari GitHub dengan root directory
`server-online`, dengar di `0.0.0.0:$PORT`, HTTPS dan `wss` di belakang
Altare. Postgres terkelola Altare 1 GB storage dan 256 MB memory menurut
catatan konsol 12 Desember 2026. Server memakai pustaka bawaan Node;
dependensi luar hanya `pg` dan hanya dimuat bila `DATABASE_URL` terisi.
Tanpa Postgres ada penyimpanan berkas lokal untuk tes dan pengembangan
dengan antarmuka yang sama, bukan untuk produksi.

Ruang kode hidup di memori satu proses. Itu cukup untuk skala awal dan
membuat server tidak bisa jadi perantara umum: hanya pasangan ruang yang
sudah masuk akun yang saling menerima biner laga maksimal 1024 bait, isi
laga tidak disimpan. Konsekuensinya server tidak bisa diskalakan jadi banyak
proses tanpa memindahkan ruang ke penyimpanan bersama, dan restart server
memutus ruang yang sedang berjalan. Save dan akun tetap aman di Postgres.

### Kapasitas dengan hitungan jujur

Save dibatasi 64 KiB JSON per pemain. Ukuran wajar save game ini diperkirakan
5 sampai 20 KiB karena isinya tim, karier, misi, rekor, dan koleksi, tetapi
angka itu perkiraan sampai save pemain sungguhan diukur. Di Postgres 1 GB:

- Pada save 20 KiB, ruang kasar untuk 50.000 save sebelum overhead baris,
  indeks, dan cadangan. Dengan menyisakan separuh untuk overhead dan
  pertumbuhan, anggap aman sekitar 20.000 pemain terdaftar.
- Pada save maksimum 64 KiB untuk semua pemain, batas kasarnya sekitar
  16.000 save, dan anggap aman sekitar 8.000 pemain.
- Baris akun, sesi, dan kode kecil dibanding save, di bawah 1 KiB per akun.
- Memory Postgres 256 MB cukup untuk kueri akun dan save yang kecil dan
  jarang. Yang lebih dulu sesak adalah storage dan batas layanan gratis
  lain, bukan memory.

Lalu lintas laga: potret tuan rumah sekitar 201 bait. Pada 30 potret per
detik itu sekitar 6 KiB per detik satu arah, ditambah bingkai WebSocket dan
TLS menjadi kira kira 10 KiB per detik per pemain. Seratus laga bersamaan
berarti 200 pemain dan sekitar 2 MiB per detik atau 7 GiB per jam bila penuh
terus. Angka itu menunjukkan bandwidth dan batas Altare harus diperiksa pada
uji tertutup sebelum matchmaking dibuka. Frekuensi potret sebenarnya
mengikuti integrasi Godot dan wajib diukur, bukan ditebak dari dokumen ini.

### Kapan pindah VPS

Pindah atau naik paket bila salah satu terjadi: pemain terdaftar mendekati
8.000 dengan save besar, laga bersamaan rutin ratusan, Postgres mendekati
batas 1 GB, Altare membatasi Always Free, atau butuh banyak proses server.
Biaya VPS tidak ditulis di sini karena belum ada penawaran yang diperiksa;
jangan mengarang angka. Yang wajib dibandingkan saat itu: RAM, bandwidth
keluar, lokasi Singapore atau Jakarta, cadangan otomatis, dan kemudahan
mengelola Postgres.

### Cadangan bila Altare membatasi sesudah 8 Januari 2027

Altare Always Free IHSAN wajib verifikasi sebelum 8 Januari 2027 atau akun
dibatasi. Bila itu terjadi sebelum online dibuka, jangan membuka pendaftaran
publik. Server ini portabel: satu proses Node dan Postgres standar, jadi
jalan keluarnya adalah memindahkan app dan dump Postgres ke VPS atau layanan
lain tanpa mengubah protokol game. Syaratnya cadangan dump Postgres rutin di
luar Altare sejak hari pertama produksi, diuji pulihnya, bukan hanya dibuat.

## Akun, email, dan keamanan

- Daftar: username bebas 2 sampai 24 karakter, boleh nama sendiri apa
  adanya dengan spasi, huruf besar kecil, angka, dan simbol wajar;
  yang ditolak hanya kata kasar, menyamar admin atau HAQ Studio, dan
  nama yang sudah dipakai. Email asli wajib terverifikasi, itu gerbang
  utamanya; PIN enam sampai dua belas digit atau kata sandi
  delapan sampai 64 karakter. Akun belum aktif sebelum kode verifikasi
  enam digit dari email dipakai. Kode berlaku 15 menit, sekali pakai, hanya
  hash scryptnya disimpan, percobaan salah dibatasi, kirim ulang maksimal
  tiga kali per jam per akun dengan jeda 60 detik. Akun belum terverifikasi
  lebih dari tujuh hari dibersihkan.
- PIN dan kata sandi di-hash scrypt N=32768, r=8, p=1, salt acak per akun.
  Masuk gagal diberi jeda bertambah dan batas per akun serta per alamat.
  Galat masuk, daftar, kirim ulang, dan lupa PIN tidak membocorkan username
  atau email mana yang terdaftar.
- Sesi: token acak 32 bait, server hanya menyimpan hash SHA-256, berlaku
  30 hari, bisa keluar per perangkat dan keluar semua perangkat. Token,
  PIN, kode surat, dan alamat IP mentah tidak ditulis ke log.
- Lupa PIN: kode ke email terverifikasi, sekali pakai, kedaluwarsa
  15 menit, sesudah reset PIN lama mati dan semua sesi lama dicabut.
- Ganti PIN sesudah masuk wajib PIN lama dan mencabut sesi perangkat lain.
- Hapus akun sesudah masuk dengan konfirmasi PIN menghapus akun, email,
  sesi, dan save.
- Tidak ada kolom nama asli, nomor HP, atau tanggal lahir. Username adalah
  satu satunya identitas yang terlihat pemain lain, jadi layar daftar wajib
  mengingatkan jangan memakai nama asli. Chat global dan chat ruang
  disaring server; tidak ada chat pribadi antar orang asing.

### Pengiriman email: Cloud Mail khusus IHSAN lewat Resend

Keputusan dan keadaan terbukti 26 Desember 2026 malam: kata sandi
aplikasi Google untuk haqstudioofficialid@gmail.com diblokir Google,
jadi jalur itu ditinggalkan. Cloud Mail open source khusus IHSAN
terpasang di https://mail.haqstudio.my.id dengan admin
admin@haqstudio.my.id, pendaftaran kotak surat umum tertutup, dan
pengiriman keluar lewat Resend domain haqstudio.my.id berstatus
Verified. Uji kirim dari domain dan uji terima ke admin berhasil.
Mail ini hanya untuk IHSAN, pemain tidak diberi kotak surat domain dan
tetap daftar akun game dengan email pribadi mereka sendiri.

Server game mengirim kode verifikasi dan lupa PIN dari
noreply@haqstudio.my.id lewat API Cloud Mail dari sisi server saja:
POST /api/login untuk token, lalu POST /api/email/send dengan
accountId alamat pengirim, receiveEmail email pemain, subject, dan
content. Token dan kata sandi panel tidak pernah masuk klien pemain,
repo, APK, atau log.

Konfigurasi di panel Altare, nilai rahasia hanya di sana:

- `MAIL_MODE=cloudmail`
- `CLOUD_MAIL_BASE_URL=https://mail.haqstudio.my.id`
- `CLOUD_MAIL_EMAIL=admin@haqstudio.my.id`
- `CLOUD_MAIL_PASSWORD` kata sandi panel Cloud Mail IHSAN
- `MAIL_FROM=noreply@haqstudio.my.id`
- `CLOUD_MAIL_ACCOUNT_ID` boleh kosong

Tanpa kredensial itu surat tidak terkirim dan daftar menjawab
`mailSent:false`, akun tetap belum aktif. Batas kirim mengikuti paket
Resend IHSAN dan belum diperiksa kuotanya. Penangkap surat uji lokal
ditandai jelas, tidak mengirim ke mana pun, dan dilarang di produksi.

Alamat noreply@haqstudio.my.id adalah alamat sistem milik IHSAN di
Cloud Mail dan wajib sudah ada sebelum server mengirim, karena
pendaftaran serta penambahan alamat umum ditutup demi mail khusus IHSAN.
Pada 27 Desember 2026 alamat itu dibuat sekali oleh pengelola lalu
pengaturan tambah alamat ditutup lagi. Sesudah itu kirim ulang kode akun
uji produksi sampai ke Gmail IHSAN dari noreply@haqstudio.my.id,
verifikasi dan save terbukti, akun uji dihapus. Kuota Resend tetap belum
diperiksa.

## Save awan: milik server, milik lokal, dan bentrok

Save awan berisi progres karier dan liga, koin, koleksi, dan pengaturan,
mengikuti kunci save lokal game sekarang. Server menyimpan satu save per
akun dengan nomor versi yang naik tiap kiriman diterima.

- Milik server: save terakhir yang diterima beserta versinya. Inilah yang
  dimuat HP lain sesudah masuk akun yang sama.
- Milik lokal: save di HP untuk main luring dan cadangan terakhir. Game
  tetap bisa dimainkan tanpa internet; sinkron terjadi saat ada jaringan.
- Pertama masuk: bila server belum punya save dan HP punya progres lokal,
  klien mengunggah save lokal sebagai versi pertama supaya progres tidak
  hilang. Bila server sudah punya save dan lokal juga punya progres,
  klien wajib bertanya pemain memilih yang mana dengan ringkasan yang bisa
  dibandingkan, misalnya level, koin, dan musim karier. Jangan menggabung
  diam diam dan jangan menimpa diam diam.
- Bentrok dua perangkat: klien mengirim nomor versi dasar yang ia pegang.
  Bila versi server sudah lebih baru, server menolak dengan galat bentrok
  dan tidak menimpa apa pun. Klien memuat save server, memberi tahu pemain,
  dan hanya mengunggah lagi sesudah pemain memilih. Aturan ini berarti versi
  server menang sampai pemain memutuskan, dan tidak ada progres yang hilang
  tanpa sepengetahuan pemain.
- Validasi server: save maksimal 64 KiB, kunci hanya yang dikenal game,
  angka dan teks dibatasi, koin total maksimal 10.000.000, save pertama
  maksimal 100.000 koin. Kenaikan yang diterima mengikuti lama waktu sejak
  save terakhir (`jatahSave` di server), jadi progres sesudah lama main
  offline tetap masuk. Ini menahan lonjakan tidak masuk akal dari satu kiriman, tetapi bukan bukti
  anti curang penuh karena klien yang diubah tetap bisa naik perlahan.
  Hadiah laga online nanti wajib dibatasi server per hari bila peringkat
  atau ekonomi koin dianggap serius.
- HP hilang: masuk akun di HP baru dengan username dan PIN, atau pulihkan
  PIN lewat email, lalu muat save server. Tanpa akses email dan lupa PIN,
  akun tidak bisa dipulihkan.
- Cadangan: dump Postgres rutin di luar Altare dan uji pulih. Save pemain
  adalah data yang paling menyakitkan bila hilang, jadi cadangan bukan
  pekerjaan nanti.

## Ruang kode, keadilan, dan putus sambung

Tuan rumah menghitung seluruh laga dan tamu mengirim stik serta tombol,
sama seperti mabar LAN. Kelebihannya sederhana dan cocok dengan kode yang
ada. Kekurangannya tuan rumah punya keuntungan ping karena laganya dihitung
di HPnya sendiri, dan tuan rumah yang curang bisa mengubah hasil. Untuk
ruang kode antar teman risiko itu diterima dengan sadar. Untuk matchmaking
dan peringkat risiko itu harus dijawab dulu, misalnya hasil hanya dihitung
bila ringkasan kedua klien cocok, hadiah dibatasi, dan pemain bisa
melaporkan laga mencurigakan.

Ping: server di Singapore dan pemain Indonesia memberi jarak jaringan yang
wajar, tetapi WiFi rumah dan seluler tetap menentukan. Tamu akan merasakan
jeda kiriman stik dan potret. Integrasi Godot wajib menghaluskan gerakan
tamu dan tidak membekukan laga saat potret berhenti, mengikuti perilaku
tersendat yang sudah ada di mabar LAN.

Putus sambung: pada prototipe ini putus di tengah laga menutup ruang dan
pasangan diberi tahu. Sambung ulang laga adalah pekerjaan tahap ruang kode
berikutnya: token ruang tetap berlaku selama laga, jendela sambung ulang
misalnya 60 detik, tuan rumah menahan keadaan laga, dan laga yang tidak
tersambung lagi dinyatakan selesai tanpa menghukum pemain yang putus karena
jaringan. Aturan menang kalah saat putus wajib diputuskan IHSAN sebelum
matchmaking, karena aturan itu akan disalahgunakan bila menguntungkan yang
memutus sambungan.

Versi wajib sama: kedua HP wajib versi protokol laga yang sama, sekarang
versi 10. Server ruang kode menolak format kendali tidak dikenal, dan
integrasi Godot wajib menolak pasangan beda versi dengan pesan jelas
menyuruh memperbarui game.

## Privasi, anak, dan penyalahgunaan

Data yang disimpan server: username, email, hash PIN, status verifikasi
email, hash kode verifikasi dan reset yang belum dipakai, hash token sesi,
save permainan, waktu pembuatan akun serta pembaruan save, daftar blokir,
status bisu dan nonaktif, dan laporan moderasi terbatas. Tidak ada nama
asli, nomor HP, tanggal lahir, lokasi, atau kontak. Isi chat global hanya
50 pesan terakhir di memori server untuk pemain yang baru masuk, tidak
ditulis ke basis data dan hilang saat server restart; chat ruang tidak
disimpan sama sekali. Pesan yang dilaporkan disalin ke laporan moderasi
supaya pengelola bisa menilai, disimpan maksimal 30 hari dan maksimal 500
laporan terbaru, lalu dipangkas otomatis. Itu bukan arsip chat selamanya.
Pesan kena saringan tidak diteruskan dan tidak disimpan. Email
hanya untuk verifikasi dan pemulihan PIN, tidak ditampilkan pemain lain,
tidak untuk promosi, dan ikut terhapus saat akun dihapus. Sesi kedaluwarsa
30 hari. Kode surat kedaluwarsa 15 menit dan hangus sesudah dipakai. Akun
belum terverifikasi dibersihkan sesudah tujuh hari. Log server hanya metode,
jalur, status, dan lama proses, tanpa data pribadi.

Karena game dimainkan anak, kebijakan privasi wajib terbit sebelum
pendaftaran publik dan menjelaskan dengan bahasa sederhana data di atas,
tujuan email, cara menghapus akun, dan kontak pengelola. Deklarasi Data
safety Google Play dan label privasi Apple harus berubah dari keadaan tanpa
akun sekarang menjadi mengumpulkan email dan data permainan yang tersimpan
di server. Itu pekerjaan rilis yang menunggu keputusan IHSAN, dicatat di
`docs/PLAYSTORE.md` dan `docs/IOS.md` sebagai keadaan sebelum online.

Penyalahgunaan yang ditahan: tebak PIN dan kode dengan batas dan jeda,
panen username dan email dengan galat generik dan batas daftar, ruang kode
ditebak dengan kode sekali pakai dan batas gabung, orang ketiga ditolak,
pesan besar dan terlalu cepat diputus, save raksasa dan koin melonjak
ditolak, kata kasar dan kontak pribadi di chat ditahan saringan, spam chat
dibatasi dan dibisukan otomatis, pemain bisa lapor dan blokir, dan endpoint
admin hanya hidup bila token admin terpasang di variabel lingkungan. Yang
belum ditahan: username kasar yang lolos pola huruf, akun ganda dengan
banyak email, kata kasar baru yang belum ada di daftar saringan, dan
kecurangan tuan rumah. Saringan kata username, daftar kata chat, dan aturan
akun ganda wajib diputuskan sebelum uji tertutup yang lebih luas.

## Operasional dan biaya

Pemantauan minimal: `GET /healthz` menjawab ok, log status HTTP tanpa data
pribadi, dan pemeriksaan berkala jumlah akun, ukuran Postgres, serta surat
gagal kirim. Pembaruan server lewat deploy GitHub Altare sesudah tes lulus;
restart memutus ruang berjalan, jadi deploy jangan saat jam ramai uji
tertutup dan beri tahu penguji. Cadangan dump Postgres di luar Altare dan
uji pulih berkala. Kunci API surat dan `DATABASE_URL` hanya di variabel
lingkungan Altare, diganti bila bocor, tidak pernah di repo.

Biaya yang sudah ada sumbernya di dokumen lain: Google Play US$25 sekali
bayar dan Apple Developer Program 99 USD per tahun, lihat
`docs/PLAYSTORE.md` dan `docs/IOS.md`. Altare Always Free dan Resend Free
0 dolar untuk skala awal dengan batas di atas. Biaya VPS belum diperiksa
dan tidak dikarang di sini. Bila pendaftaran melewati 100 verifikasi per
hari, pilihan berikutnya adalah paket berbayar layanan surat atau Altare
Plus dengan 3.000 email per bulan, keputusannya milik IHSAN dengan harga
resmi saat itu.

## Pengujian yang wajib sebelum dibuka

Langkah uji dua HP berikutnya, sesudah APK test tersambung produksi
dipasang di dua HP dengan versi sama:

1. HP pertama WiFi rumah, HP kedua data seluler. Masing masing daftar
   akun sendiri dengan email sendiri, verifikasi kode dari
   noreply@haqstudio.my.id, masuk, dan pastikan save tersinkron.
2. Di Seru-seruan, HP pertama buat ruang kode atau undang teman, HP kedua
   gabung, main satu laga penuh sampai selesai, catat ping terasa, putus
   sambung, dan siapa tuan rumahnya.
3. Ulangi bergantian tuan rumah. Sesudah ruang teman stabil, baru uji
   Ranked sesama HP, lalu PC lawan PC bila tersedia. Ranked PC lawan HP
   wajib tetap tidak pernah berpasangan.
4. Uji save berpindah HP memakai akun yang sama dan pilihan bentrok,
   jangan menimpa progres sungguhan tanpa cadangan lokal.

Daftar pengujian lanjutan:

1. Dua HP jaringan berbeda, satu WiFi rumah dan satu seluler, daftar,
   verifikasi email sungguhan, masuk, save berpindah HP, ruang kode, laga
   penuh selesai.
2. WiFi dan seluler bergantian, termasuk hotspot, sinyal lemah, dan pindah
   jaringan di tengah laga.
3. HP lemah yang jadi sasaran game ini, sebagai tuan rumah dan sebagai tamu.
4. Putus tengah laga dari kedua sisi, aplikasi ditutup paksa, dan baterai
   atau mode hemat daya yang membunuh proses.
5. Bentrok save dua perangkat yang dimainkan bergantian dan bersamaan.
6. Beban: banyak ruang bersamaan dan banyak daftar bersamaan sampai batas
   layanan gratis terlihat, diukur bukan ditebak.
7. Surat verifikasi dan reset ke penyedia email umum, periksa spam, waktu
   sampai, dan kode kedaluwarsa.

## Keputusan menunggu IHSAN

1. Layanan kirim email sudah diputuskan dan terbukti produksi: Cloud
   Mail khusus IHSAN lewat Resend, pengirim noreply@haqstudio.my.id,
   kode akun uji sampai dan terverifikasi 27 Desember 2026.
2. Kapan tahap akun dan save dibuka, dan untuk siapa dulu: uji tertutup
   kelas, komunitas, atau langsung publik.
3. Aturan putus sambung: laga batal, tuan rumah menang, atau tunggu sambung
   ulang berapa lama.
4. Saringan kata username dan aturan akun ganda.
5. Kebijakan privasi: teks final dan tempat terbitnya, serta perubahan
   deklarasi toko sesudah online.
6. Verifikasi Altare sebelum 8 Januari 2027 supaya Always Free tidak
   dibatasi.
8. Batas hadiah koin laga online dan syarat peringkat, sebelum matchmaking
   dan peringkat dibuka.
9. Aturan komunitas chat: kata dan perilaku yang dilarang, hukuman
   bertingkat dari bisu sementara sampai nonaktif permanen, siapa
   memoderasi selain IHSAN, jam memeriksa laporan, dan usia minimum
   pemain chat. Fondasi teknisnya sudah jalan lokal, aturan mainnya belum
   diputuskan dan chat belum dibuka ke pemain sungguhan.

## Platform PC dan mobile

Keputusan IHSAN 26 Desember 2026: pemain PC dan pemain mobile dibedakan dengan ikon. Klien menyebut platformnya sekali saat masuk, server menyimpannya melekat pada sesi akun itu dan hanya meneruskan platform sesi tersebut bersama username di chat global, chat teman, daftar teman, kartu undangan, dan ruang. Klien tidak bisa mengklaim platform orang lain karena tidak ada jalur yang menerima platform untuk akun lain. Ikon PC dan HP tampil di samping username, dan profil akun menampilkan platform yang sedang dipakai.

Crossplay diizinkan di seru-seruan, ruang teman, dan ruang kode: platform lawan terlihat sebelum laga mulai supaya adil, pemain stik atau papan ketik di PC tidak disangka pemain sentuh. Matchmaking dan peringkat dipisah per platform sebagai aturan tetap IHSAN 26 Desember 2026: pemain online PC dan mobile tidak bisa dipertemukan di ranked, PC hanya ketemu PC dan mobile hanya ketemu mobile, karena kontrol stik dan papan ketik beda rasa dengan sentuh. Aturan ini diterapkan di server, antrean ranked ada dua dan tidak pernah dicampur, platform diambil dari sesi akun bukan dari badan permintaan, dan tes server membuktikan PC dan mobile tidak pernah dipasangkan di ranked. Ruang teman dan undang teman tetap boleh lintas platform.
