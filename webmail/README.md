# HAQ Mail, panel email HAQ Studio

Panel web pengelola email domain haqstudio.my.id yang terintegrasi satu
akun dengan game FUTSAL 27. Rancangan lengkap dan batas jujurnya ada di
`docs/EMAIL-WEB.md`.

Isi folder: `index.html`, `gaya.css`, `app.js`, `config.js`, `haq-ikon.svg`.
Tanpa dependensi dan tanpa langkah build. Pratinjau lokal:

```bash
cd webmail
python3 -m http.server 8791
# buka http://127.0.0.1:8791/#masuk
```

Selama `API_AKUN` di `config.js` kosong, panel mode pratinjau lokal: data
contoh ditandai Contoh, tidak ada akun dibuat, tidak ada surat terkirim.
Sesudah server online di-deploy ke Altare, isi `API_AKUN` dengan alamat
HTTPS server akun dan `API_SURAT` dengan alamat API Cloud Mail. Panel
lalu memakai endpoint akun yang sama persis dengan game.

Tes:

```bash
node webmail/tes.mjs
```

Belum di-deploy ke mail.haqstudio.my.id. Deploy menunggu Cloud Mail aktif
di Cloudflare dan laporan ke IHSAN dulu.
