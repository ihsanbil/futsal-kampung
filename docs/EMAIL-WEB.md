# Email dan web HAQ Studio: satu integrasi

Arahan IHSAN 26 Desember 2026: web pengelola email wajib modern, bagus,
fungsional, profesional, tidak kaku, menarik, mudah dipahami, berikon, ada
login dan daftar, dan databasenya satu integrasi untuk domain
haqstudio.my.id. Dokumen ini rancangan dan keadaan nyatanya, jujur soal
bagian yang belum jalan.

## Satu akun, satu database akun

- Database akun tunggal adalah PostgreSQL di Altare, dipakai server online
  di `server-online/`. Satu baris akun memegang username, email daftar,
  hash kata sandi atau PIN, status verifikasi email, save awan, teman,
  blokir, poin ranked per platform, dan sesi.
- Web panel email di `webmail/`, game FUTSAL 27, dan web haqstudio.my.id
  masuk memakai akun yang sama dan endpoint yang sama persis:
  `/v1/auth/register`, `/v1/auth/login`, `/v1/auth/verify`,
  `/v1/auth/forgot`, `/v1/auth/reset`, `/v1/me`, `/v1/auth/change-pin`,
  `/v1/auth/logout`, `/v1/auth/logout-all`. Tidak ada akun kedua untuk
  email dan tidak ada kata sandi kedua.
- Alamat email domain pemain adalah username akunnya di domain kita,
  contoh `pemain_a@haqstudio.my.id`. Alamat itu diturunkan dari username,
  bukan akun terpisah, jadi tidak ada pendaftaran email kedua.
- Email daftar yang asli tetap wajib dan terverifikasi kepemilikannya,
  sesuai keputusan IHSAN. Email itu untuk kode verifikasi dan lupa kata
  sandi, tidak tampil ke pemain lain, tidak untuk promosi, ikut terhapus
  saat akun dihapus.

## Batas jujur: isi surat tersimpan terpisah secara teknis

Satu integrasi berarti satu akun dan satu pintu izin, bukan satu berkas
database untuk segalanya. Isi surat yang diterima dan dikirim lewat domain
dikelola Cloud Mail (maillab/cloud-mail, open source lisensi MIT) di
Cloudflare IHSAN, dan Cloud Mail menyimpan suratnya di D1 dan lampiran di
R2 akun Cloudflare itu. Itu terpisah secara teknis dari PostgreSQL akun di
Altare, dan dokumen ini tidak mengklaim sebaliknya.

Pembagian tugasnya:

- PostgreSQL Altare: siapa penggunanya, boleh masuk atau tidak, save,
  teman, ranked, sesi, status verifikasi.
- Cloudflare D1 dan R2 lewat Cloud Mail: isi kotak surat domain, surat
  masuk, surat terkirim, lampiran.
- Panel `webmail/` adalah wajahnya: masuk dan daftar lewat server akun,
  lalu membaca dan mengirim surat lewat API Cloud Mail sesudah API itu
  disambungkan dan izinnya diikat ke sesi akun yang sama. Token API surat
  tidak pernah tampil di panel dan tidak masuk repo.

## Pengirim surat verifikasi

Keputusan IHSAN 26 Desember 2026 malam: kata sandi aplikasi Google untuk
haqstudioofficialid@gmail.com diblokir Google, jadi jalur email domain
sendiri lewat Cloud Mail yang dipilih. Pengirim verifikasi dan lupa kata
sandi diarahkan dari alamat domain haqstudio.my.id, contoh
`noreply@haqstudio.my.id`, lewat Cloudflare Email atau Resend sesuai
batas paket yang terbukti di akun Cloudflare IHSAN. Di paket Cloudflare
gratis Worker hanya bisa mengirim ke alamat tujuan terverifikasi, jadi
mengirim kode ke email pemain mana pun kemungkinan butuh Workers berbayar
atau Resend gratis. Itu keputusan biaya IHSAN, belum dibeli apa pun.

Konfigurasi SMTP Gmail di `server-online/` tetap ada sebagai cadangan
tertulis, bukan jalur utama, dan tidak ada surat sungguhan terkirim dari
jalur mana pun sampai kredensialnya diisi IHSAN sendiri di panel server.

## Panel webmail/

- Halaman: masuk, daftar, verifikasi kode, lupa kata sandi, kotak masuk,
  surat terkirim, tulis surat, detail surat, alamat email saya,
  pengaturan akun. Bahasa Indonesia jelas, ikon konsisten, mode terang
  dan gelap, responsif HP dan desktop.
- `webmail/config.js` memegang alamat server akun dan API surat. Keduanya
  kosong sekarang, jadi panel berjalan mode pratinjau lokal: bilah kuning
  di atas, data contoh ditandai Contoh, tidak ada akun dibuat, tidak ada
  surat terkirim, dan panel menyebut itu terus terang.
- Sesudah server di-deploy ke Altare, isi `API_AKUN` dengan alamat HTTPS
  server akun. Server perlu mengizinkan asal panel (CORS) hanya untuk
  subdomain panel, contoh mail.haqstudio.my.id, bukan semua asal. Itu
  perubahan server yang dikerjakan saat deploy, bukan sekarang, supaya
  tidak bentrok dengan pekerjaan mode online yang sedang berjalan.
- Sesi panel disimpan di sessionStorage perangkat, kata sandi tidak pernah
  tampil atau disimpan panel, galat masuk tidak membocorkan username atau
  email terdaftar, batas percobaan ditegakkan server.

## Urutan menghidupkan

1. Cloud Mail terpasang di Cloudflare IHSAN untuk haqstudio.my.id, panel
   di mail.haqstudio.my.id, catatan MX dan SPF tidak mengganggu web
   futsal27 di domain utama.
2. Jalur kirim keluar terbukti ke alamat uji di luar akun, termasuk batas
   paket gratis dan keputusan Workers berbayar atau Resend.
3. Server online di-deploy ke Altare dengan PostgreSQL, variabel
   lingkungan diisi IHSAN sendiri, CORS panel dibatasi subdomain panel.
4. `API_AKUN` dan `API_SURAT` diisi, daftar dan masuk di panel terbukti
   memakai akun yang sama dengan game, surat verifikasi sampai.
5. Uji dua HP jaringan berbeda untuk ruang teman, baru ranked dibuka,
   sesuai tahapan di docs/ONLINE.md.

Sampai langkah itu terbukti, jangan klaim email atau akun online sudah
jalan untuk pemain. Yang sudah ada sekarang panelnya dan rancangannya.
