# Email dan web HAQ Studio: khusus IHSAN, satu integrasi akun game

Arahan IHSAN 26 Desember 2026: web pengelola email wajib modern, bagus,
fungsional, profesional, tidak kaku, menarik, mudah dipahami, dan
berikon, untuk domain haqstudio.my.id. Koreksi IHSAN malam yang sama:
mail hanya untuk dia sendiri, bukan untuk pengguna lain, khusus dia.
Dokumen ini rancangan dan keadaan nyatanya, jujur soal bagian yang belum
jalan.

## Kotak surat domain hanya milik IHSAN

- Panel `webmail/` adalah panel pengelola email khusus IHSAN. Hanya
  IHSAN yang boleh masuk dan mengelola kotak surat domain.
- Tidak ada pendaftaran kotak surat untuk umum. Pemain dan pengguna
  lain tidak bisa daftar panel ini dan tidak mendapat alamat email
  domain.
- Alamat kotak surat domain adalah alamat IHSAN sendiri, contoh
  `ihsan@haqstudio.my.id` dan `halo@haqstudio.my.id`.
- Halaman masuk panel khusus admin. Halaman pembuatan akun hanya untuk
  membuat akun admin pertama IHSAN sekali, lalu tertutup. Pembuatan
  admin pertama wajib endpoint admin khusus sekali pakai di server,
  bukan pendaftaran akun pemain, dan server wajib menolak pembuatan
  admin kedua walaupun panel diubah dari sisi klien.
- Teks panel menyebut jelas khusus pengelola dan khusus IHSAN.

## Pemain tetap daftar game dengan email mereka sendiri

- Pemain daftar akun FUTSAL 27 dengan username, email pribadi mereka
  sendiri, dan PIN atau kata sandi. Email pribadi itu wajib asli dan
  terverifikasi kepemilikannya, sesuai keputusan IHSAN.
- Kode verifikasi dan kode lupa kata sandi pemain dikirim ke email
  pribadi pemain dari alamat pengirim domain IHSAN, contoh
  `noreply@haqstudio.my.id`. Alamat itu alamat pengirim sistem, bukan
  kotak surat pemain.
- Email pribadi pemain tidak tampil ke pemain lain, tidak untuk
  promosi, dan ikut terhapus saat akun game dihapus.
- Akun game dan database akun tetap satu integrasi. Yang tidak dibagi
  ke pemain adalah kotak surat domain, itu hanya milik IHSAN.

## Satu database akun game, kotak surat terpisah secara teknis

- Database akun tunggal adalah PostgreSQL di Altare, dipakai server
  online di `server-online/`. Satu baris akun pemain memegang username,
  email pribadi pemain, hash kata sandi atau PIN, status verifikasi
  email, save awan, teman, blokir, poin ranked per platform, dan sesi.
- Game FUTSAL 27 memakai endpoint akun pemain di server itu, termasuk
  pendaftaran, masuk, verifikasi, lupa kata sandi, dan ganti PIN.
- Panel email khusus IHSAN memakai peran admin di server akun yang
  sama untuk masuk dan pemulihan, tetapi tidak memakai pendaftaran
  akun pemain untuk membuat kotak surat.
- Isi surat yang diterima dan dikirim lewat domain dikelola Cloud Mail
  (maillab/cloud-mail, open source lisensi MIT) di Cloudflare IHSAN.
  Cloud Mail menyimpan surat di D1 dan lampiran di R2 akun Cloudflare
  itu. Itu terpisah secara teknis dari PostgreSQL akun di Altare, dan
  dokumen ini tidak mengklaim sebaliknya.
- Pembagian tugasnya: PostgreSQL Altare menentukan siapa pemainnya,
  siapa adminnya, boleh masuk atau tidak, save, teman, ranked, sesi,
  dan status verifikasi. Cloudflare D1 dan R2 lewat Cloud Mail
  menyimpan isi kotak surat IHSAN, surat masuk, surat terkirim, dan
  lampiran. Token API surat tidak pernah tampil di panel dan tidak
  masuk repo.

## Pengirim surat verifikasi

Keputusan IHSAN 26 Desember 2026 malam: kata sandi aplikasi Google untuk
haqstudioofficialid@gmail.com diblokir Google, jadi jalur email domain
sendiri lewat Cloud Mail yang dipilih. Pengirim verifikasi dan lupa kata
sandi pemain diarahkan dari alamat domain haqstudio.my.id, contoh
`noreply@haqstudio.my.id`, lewat Cloudflare Email atau Resend sesuai
batas paket yang terbukti di akun Cloudflare IHSAN. Di paket Cloudflare
gratis Worker hanya bisa mengirim ke alamat tujuan terverifikasi, jadi
mengirim kode ke email pemain mana pun kemungkinan butuh Workers berbayar
atau Resend gratis. Itu keputusan biaya IHSAN, belum dibeli apa pun.

Konfigurasi SMTP Gmail di `server-online/` tetap ada sebagai cadangan
tertulis, bukan jalur utama, dan tidak ada surat sungguhan terkirim dari
jalur mana pun sampai kredensialnya diisi IHSAN sendiri di panel server.

## Panel webmail/

- Halaman: masuk khusus admin, buat admin pertama sekali lalu tertutup,
  verifikasi admin, lupa kata sandi admin, kotak masuk IHSAN, surat
  terkirim, tulis surat, detail surat, alamat email saya, pengaturan
  admin. Bahasa Indonesia jelas, ikon konsisten, mode terang dan gelap,
  responsif HP dan desktop.
- `webmail/config.js` memegang alamat server akun, API surat, domain,
  dan penanda admin sudah dibuat. Alamat API kosong sekarang, jadi
  panel berjalan mode pratinjau lokal: bilah kuning di atas, data
  contoh ditandai Contoh, tidak ada akun admin dibuat sungguhan, tidak
  ada surat terkirim, dan panel menyebut itu terus terang.
- Sesudah server di-deploy ke Altare, isi `API_AKUN` dengan alamat HTTPS
  server akun. Server perlu mengizinkan asal panel (CORS) hanya untuk
  subdomain panel, contoh mail.haqstudio.my.id, bukan semua asal.
  Endpoint admin pertama sekali pakai dan penolakan admin kedua
  dikerjakan di server saat deploy, bukan sekarang, supaya tidak
  bentrok dengan pekerjaan mode online yang sedang berjalan.
- Sesi panel disimpan di sessionStorage perangkat, kata sandi admin
  tidak pernah tampil atau disimpan panel, galat masuk tidak
  membocorkan username atau email terdaftar, batas percobaan
  ditegakkan server.

## Urutan menghidupkan

1. Cloud Mail terpasang di Cloudflare IHSAN untuk haqstudio.my.id,
   panel di mail.haqstudio.my.id, catatan MX dan SPF tidak mengganggu
   web futsal27 di domain utama.
2. Jalur kirim keluar terbukti ke alamat uji di luar akun, termasuk
   batas paket gratis dan keputusan Workers berbayar atau Resend.
3. Server online di-deploy ke Altare dengan PostgreSQL, variabel
   lingkungan diisi IHSAN sendiri, CORS panel dibatasi subdomain
   panel, endpoint admin pertama sekali pakai aktif dan admin kedua
   ditolak server.
4. `API_AKUN` dan `API_SURAT` diisi, IHSAN membuat akun admin pertama
   lalu halaman pembuatan tertutup, masuk panel khusus IHSAN terbukti,
   pemain daftar game dengan email pribadi mereka dan surat verifikasi
   dari `noreply@haqstudio.my.id` sampai.
5. Uji dua HP jaringan berbeda untuk ruang teman, baru ranked dibuka,
   sesuai tahapan di docs/ONLINE.md.

Sampai langkah itu terbukti, jangan klaim email atau akun online sudah
jalan untuk pemain. Yang sudah ada sekarang panel khusus IHSAN dan
rancangannya.
