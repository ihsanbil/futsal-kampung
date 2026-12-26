# HAQ Mail, panel email khusus IHSAN

Panel web pengelola email domain haqstudio.my.id khusus IHSAN saja.
Bukan untuk pemain dan bukan untuk pengguna lain. Tidak ada pendaftaran
kotak surat untuk umum, dan pemain tidak mendapat alamat email domain.
Pemain daftar akun game dengan email mereka sendiri, lalu menerima kode
verifikasi dari alamat pengirim domain IHSAN, contoh
`noreply@haqstudio.my.id`. Rancangan lengkap dan batas jujurnya ada di
`docs/EMAIL-WEB.md`.

Isi folder: `index.html`, `gaya.css`, `app.js`, `config.js`, `haq-ikon.svg`.
Tanpa dependensi dan tanpa langkah build. Pratinjau lokal:

```bash
cd webmail
python3 -m http.server 8791
# buka http://127.0.0.1:8791/#masuk
```

Halaman masuk khusus admin. Halaman buat admin pertama hanya untuk
membuat akun admin IHSAN sekali, lalu tertutup. Selama `API_AKUN` di
`config.js` kosong, panel mode pratinjau lokal: data contoh ditandai
Contoh, tidak ada akun admin dibuat sungguhan, tidak ada surat terkirim.
Sesudah server online di-deploy ke Altare, isi `API_AKUN` dengan alamat
HTTPS server akun dan `API_SURAT` dengan alamat API Cloud Mail.
Pembuatan admin pertama wajib endpoint admin khusus sekali pakai di
server, bukan pendaftaran akun pemain, dan server wajib menolak admin
kedua.

Tes:

```bash
node webmail/tes.mjs
```

Belum di-deploy ke mail.haqstudio.my.id. Deploy menunggu Cloud Mail aktif
di Cloudflare dan laporan ke IHSAN dulu.
