# Server online FUTSAL 27

Satu proses Node.js, pustaka bawaan. Dependensi luar hanya `pg`, dan itu pun
hanya dimuat bila `DATABASE_URL` terisi. Tanpa `DATABASE_URL` server memakai
berkas lokal `data/db.json` untuk tes dan pengembangan.

Jalan lokal:

```bash
cd server-online
npm test
PORT=3000 npm start
```

Di Altare: root directory `server-online`, perintah start `npm start`
(atau Procfile `web: node src/server.js`). Server dengar di `0.0.0.0:$PORT`.
Isi variabel lingkungan di panel Altare, jangan di repo:

- `DATABASE_URL`: alamat Postgres Altare. Wajib untuk produksi.
- `TRUST_PROXY=1`: hanya bila di belakang proxy HTTPS Altare, supaya batas
  percobaan per alamat membaca `X-Forwarded-For`. Alamat hanya di-hash di
  memori untuk batas laju, tidak pernah ditulis ke log.
- `DATA_FILE`: jalur berkas lokal bila tanpa Postgres.
- `MAIL_API_URL`, `MAIL_API_KEY`, `MAIL_FROM`: pengirim surat generik HTTPS.
  Untuk Resend isi `MAIL_API_URL=https://api.resend.com/emails`,
  `MAIL_FROM=FUTSAL 27 <akun@haqstudio.my.id>` sesudah domain terverifikasi
  DNS di Resend, dan kunci API Resend sebagai `MAIL_API_KEY`. Tanpa ketiganya
  surat tidak terkirim dan daftar menjawab `mailSent:false`, akun tetap
  belum aktif. `MAIL_MODE=capture` hanya penangkap uji lokal dan ditolak
  bila `NODE_ENV=production`.

## Protokol HTTP

Semua badan JSON. Galat berbentuk `{"error": "kode"}`. Endpoint sesudah
masuk memakai header `Authorization: Bearer <sessionToken>`. Token sesi
berlaku 30 hari, disimpan server hanya sebagai hash SHA-256.

| Metode dan jalur | Badan kirim | Jawaban sukses | Galat penting |
|---|---|---|---|
| `GET /healthz` | - | `200 {"ok":true}` | - |
| `POST /v1/auth/register` | `{"username":"pemain_a","email":"a@contoh.id","pin":"84729163"}` | `201 {"username","emailVerified":false,"mailSent":bool}` tanpa sesi | `400 username_tidak_sah`, `400 email_tidak_sah`, `400 pin_tidak_sah`, `409 username_atau_email_sudah_dipakai` (generik), `429` batas daftar per alamat |
| `POST /v1/auth/verify` | `{"username","code":"123456"}` | `200 {"username","emailVerified":true,"sessionToken","expiresAt"}` | `401 kode_tidak_sah`, `429` |
| `POST /v1/auth/resend-verification` | `{"username"}` | `200 {"ok":true}` selalu, ada akunnya atau tidak | - |
| `POST /v1/auth/login` | `{"username","pin"}` | `200 {"username","sessionToken","expiresAt"}` | `401 username_atau_pin_salah` (sama untuk akun tidak ada dan PIN salah), `403 email_belum_terverifikasi` hanya sesudah PIN benar, `429` |
| `POST /v1/auth/forgot` | `{"email"}` | `200 {"ok":true}` selalu, email terdaftar atau tidak | - |
| `POST /v1/auth/reset` | `{"email","code":"123456","newPin"}` | `200 {"username","sessionToken","expiresAt"}` sesi lama dicabut | `401 kode_tidak_sah`, `429` |
| `POST /v1/auth/change-pin` | `{"oldPin","newPin"}` wajib masuk | `200 {"ok":true}` | `401 pin_salah` |
| `POST /v1/auth/logout` | - | `200 {"ok":true}` | `401 belum_masuk` |
| `POST /v1/auth/logout-all` | - | `200 {"ok":true}` | `401 belum_masuk` |
| `GET /v1/me` | - | `200 {"username","createdAt"}` | `401 belum_masuk` |
| `GET /v1/save` | - | `200 {"version":N,"save":{...}\|null,"updatedAt":ms\|null}` | `401 belum_masuk` |
| `PUT /v1/save` | `{"baseVersion":N,"save":{...}}` | `200 {"version":N+1,"updatedAt":ms}` | `409 save_bentrok` plus `serverVersion`, `413 save_terlalu_besar`, `422 save_tidak_sah` |
| `POST /v1/rooms` | - | `201 {"code":"123456","roomToken","role":"host","expiresAt":ms}` | `401 belum_masuk`, `503 ruang_penuh` |
| `POST /v1/rooms/join` | `{"code":"123456"}` | `200 {"roomToken","role":"guest"}` | `404 kode_tidak_ditemukan` (sama untuk kode salah, kedaluwarsa, sudah berpasangan), `429` |
| `POST /v1/account/delete` | `{"pin":"..."}` | `200 {"ok":true}` | `401 pin_salah` |

Aturan akun dan save:

- Username 3 sampai 20 karakter, hanya `a-z 0-9 _`, disimpan huruf kecil.
  Nama cadangan seperti `admin` ditolak. Tidak ada email, nomor HP, nama
  asli, atau tanggal lahir. Tidak ada chat bebas.
- PIN 6 sampai 12 digit, bukan urutan lurus dan bukan digit sama semua,
  atau kata sandi 8 sampai 64 karakter tanpa spasi dengan minimal satu
  huruf dan satu digit. Kolom kirim tetap bernama `pin`. Di-hash scrypt
  N=32768 r=8 p=1 dengan salt acak 16 bait per akun.
- Akun murni di server kita sendiri dengan email wajib. Email harus asli
  dan terverifikasi kepemilikannya: akun belum aktif dan belum bisa masuk
  sebelum kode enam digit yang dikirim ke email itu dipakai. Kode berlaku
  15 menit, sekali pakai, hanya hash scryptnya disimpan, percobaan salah
  dibatasi 5 kali dengan jeda bertambah, kirim ulang maksimal 3 kali per
  jam per akun dengan jeda 60 detik. Akun belum terverifikasi lebih dari
  7 hari dibersihkan supaya username dan emailnya bisa didaftarkan ulang.
- Lupa PIN dipulihkan lewat kode yang sama bentuknya ke email terverifikasi.
  Sesudah reset semua sesi lama dicabut dan PIN lama tidak berlaku.
- Email disimpan hanya untuk akun dan pemulihan, tidak ditampilkan ke
  pemain lain, tidak dipakai promosi, dan ikut terhapus saat akun dihapus.
  Galat daftar, masuk, kirim ulang, dan lupa PIN tidak membocorkan username
  atau email mana yang terdaftar.
- Ganti PIN sesudah masuk wajib PIN lama dan mencabut sesi perangkat lain.
- Save maksimal 64 KiB JSON. Kunci atas hanya yang dikenal game: `versi`,
  `tim`, `koin`, `karier`, `misi`, `rekor`, `warna_terbuka`,
  `tingkat_terbuka`, `juara`, `level`, `xp`, `runtun`, `jurus`, `bintang`,
  `klub`, `legenda`, `pengaturan`, `liga`, `koleksi`. Angka, teks, daftar,
  dan kedalaman dibatasi. `koin` 0 sampai 10.000.000, save pertama maksimal
  100.000 koin, kenaikan koin per kiriman maksimal 5.000.
- Bentrok dua perangkat: klien mengirim `baseVersion` versi terakhir yang
  ia pegang. Bila versi server sudah lain, server menolak 409 dan tidak
  menimpa apa pun. Klien wajib memuat ulang save server dan memberi tahu
  pemain, bukan mencoba menimpa diam diam.

## Protokol WebSocket ruang kode

Sambung ke `wss://<host>/v1/ws`. Pesan pertama wajib kendali JSON auth,
dalam 5 detik, supaya token tidak pernah masuk URL:

```json
{"type":"auth","sessionToken":"...","roomToken":"..."}
```

Server menjawab `{"type":"hello","role":"host"|"guest","paired":bool}` lalu
`{"type":"paired","role":...}` begitu pasangan lengkap. Sesudah itu:

- Biner laga diteruskan apa adanya ke pasangan saja, maksimal 1024 bait per
  pesan. Potret tuan rumah sekitar 201 bait dan kiriman stik tamu masuk
  jalur ini. Server tidak menyimpan dan tidak membaca isi biner.
- Kendali JSON dari klien yang dikenal hanya `{"type":"ping"}` dijawab
  `{"type":"pong"}`, `{"type":"ready"}` diteruskan ke pasangan, dan
  `{"type":"bye"}` diteruskan lalu ruang ditutup. Format lain menutup
  koneksi dengan kode 1003.
- Server bisa mengirim `{"type":"peer_left"}`, `{"type":"room_expired"}`,
  dan `{"type":"room_closed"}`.
- Batas laju 90 pesan per detik, ledakan awal 180. Lewat batas koneksi
  ditutup 1008, pesan terlalu besar ditutup 1009.
- Kode ruang enam digit, acak, sekali pakai, kedaluwarsa 5 menit bila belum
  berpasangan. Laga berpasangan maksimal 2 jam, diam 90 detik diputus.
  Satu akun satu ruang aktif, maksimal 500 ruang dan 10 koneksi per alamat.
  Orang ketiga selalu ditolak karena kode hangus begitu berpasangan.
- Putus di tengah laga menutup ruang pada tahap ini. Sambung ulang laga
  adalah tahap berikutnya di `docs/ONLINE.md`, bukan perilaku diam diam.

## Tes

`npm test` menjalankan 14 tes lokal: daftar belum aktif tidak bisa masuk,
kode verifikasi penangkap surat uji mengaktifkan, kode salah, kedaluwarsa,
dan dipakai ulang ditolak, batas kirim ulang, masuk, PIN salah dengan jeda
bertambah dan batas percobaan, sesi dan keluar, simpan muat, klien kedua
membaca save yang sama, bentrok versi, save terlalu besar dan nilai tidak
masuk akal, ruang kode berpasangan, kode salah, orang ketiga, pesan hanya
ke pasangan, batas ukuran dan laju, format tak dikenal, ruang kedaluwarsa,
lupa PIN lewat kode email uji dengan PIN lama mati dan sesi lama dicabut,
ganti PIN, hapus akun uji sesudahnya, dan bukti PIN serta token mentah tidak
ada di berkas simpanan.

Jalur Postgres dibuktikan terhadap Postgres lokal sementara pada
26 Desember 2026: daftar 201 tanpa sesi, masuk sebelum verifikasi 403,
verifikasi kode penangkap uji 200, simpan versi 1, kiriman basi 409, reset
PIN lewat kode uji 200 dengan sesi lama 401, hapus akun 200. Surat sungguhan
belum pernah terkirim karena kredensial layanan surat belum dibuat IHSAN. Postgres Altare sendiri belum dicoba karena deploy belum diperintahkan.
