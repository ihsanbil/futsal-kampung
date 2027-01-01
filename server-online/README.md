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

Di Altare: satu slot app Singapore RAM 4 GiB disk 15 GiB, bukan VM
penuh. Root directory `server-online`. Dua jalur jalan yang sama:
Dockerfile di folder ini (perintah jalan bawaan `node src/server.js`,
pemeriksaan kesehatan `GET /healthz`), atau perintah start `npm start`
sesudah `npm ci --omit=dev` (Procfile `web: node src/server.js` sama).
Server dengar di `0.0.0.0:$PORT`, HTTPS dan wss di belakang Altare.
Migrasi database jalan sendiri saat server mulai: `schema.sql` yang
idempoten diterapkan ke Postgres, jadi tidak ada langkah migrasi manual.
Postgres itu database akun tunggal untuk web, email, dan game. Isi
surat Cloud Mail tetap di D1 dan R2 Cloudflare khusus IHSAN, akun dan
izinnya satu pintu lewat server ini.

Variabel lingkungan yang diisi di panel Altare, jangan di repo:

- `NODE_ENV=production`
- `PORT`: port dari Altare bila disediakan panel, bila tidak isi `3000`.
- `DATABASE_URL`: alamat Postgres terkelola Altare 1 GB. Wajib produksi.
- `TRUST_PROXY=1`: hanya bila di belakang proxy HTTPS Altare, supaya batas
  percobaan per alamat membaca `X-Forwarded-For`. Yang dibaca entri
  sejauh `TRUST_PROXY_HOPS` (bawaan 1) dari kanan, yaitu alamat yang
  ditambahkan proxy tepercaya terdekat; entri kiri adalah klaim klien
  dan bisa dipalsukan, jadi tidak pernah dipakai. Alamat hanya di-hash
  di memori untuk batas laju, tidak pernah ditulis ke log. Wajib
  diverifikasi di produksi Altare sesudah deploy, karena tidak bisa
  dibuktikan dari repo: variabel ini benar terpasang di panel, proxy
  Altare benar menambahkan atau menimpa `X-Forwarded-For` dengan alamat
  asli pemain (bila ada dua proxy berurutan, isi `TRUST_PROXY_HOPS=2`),
  dan port server tidak bisa dijangkau langsung dari internet selain
  lewat proxy itu. Tanpa tiga hal itu batas per alamat bisa dilewati
  atau malah menyatukan semua pemain dalam satu alamat proxy.
- `GM_USERNAMES`: username akun GM pemilik game, pisah koma bila
  lebih dari satu. Hanya akun yang ditandai di server ini yang koinnya
  selalu 999999 dan belanja gacha/toko tidak menguranginya. Username
  bukan rahasia, tetapi jangan diumumkan ke pemain. Kosong berarti
  tidak ada akun GM.
- `ADMIN_TOKEN`: token alat admin chat dan moderasi, nilai acak panjang
  hanya di panel lingkungan server. Tanpa variabel ini endpoint admin
  menjawab 404 seolah tidak ada. Tidak pernah di repo, APK, atau log.
- `MAIL_MODE=cloudmail`
- `CLOUD_MAIL_BASE_URL=https://mail.haqstudio.my.id`
- `CLOUD_MAIL_EMAIL=admin@haqstudio.my.id`
- `CLOUD_MAIL_PASSWORD`: kata sandi panel Cloud Mail IHSAN, hanya di
  panel Altare, tidak pernah di repo, APK, chat, atau log.
- `MAIL_FROM=noreply@haqstudio.my.id`: pengirim surat verifikasi dan
  lupa PIN ke email pribadi pemain. Alamat itu milik IHSAN di Cloud
  Mail, dibuat server sekali bila belum ada. Pemain tidak diberi kotak
  surat domain, pendaftaran kotak surat umum tertutup.
- `CLOUD_MAIL_ACCOUNT_ID`: boleh kosong, server mencari alamat pengirim
  sendiri. Isi hanya bila pencarian alamat perlu dipatok.
- `DATA_FILE`: hanya jalur berkas lokal tanpa Postgres, jangan di produksi.

Pengiriman keluar Cloud Mail lewat Resend domain haqstudio.my.id yang
sudah Verified, uji kirim dan terima berhasil 26 Desember 2026. Tanpa
kredensial Cloud Mail surat tidak terkirim dan daftar menjawab
`mailSent:false`. `MAIL_MODE=capture` hanya penangkap uji lokal yang
ditandai jelas dan ditolak bila `NODE_ENV=production`.

Pemeriksaan sesudah deploy: `GET /healthz` menjawab `"ok":true` dan, sesudah
beberapa detik, `"surat":"siap"`. `"gagal"` berarti kode verifikasi dan lupa PIN
sedang tidak terkirim (sebabnya di log, baris `surat tidak siap` atau `kirim surat
gagal`), `"belum_dipasang"` berarti kredensial Cloud Mail belum diisi,
lalu daftar akun uji dengan email IHSAN sendiri dan pastikan kode dari
noreply@haqstudio.my.id sampai, sebelum pendaftaran dibuka ke pemain.

## Protokol HTTP

Semua badan JSON. Galat berbentuk `{"error": "kode"}`. Endpoint sesudah
masuk memakai header `Authorization: Bearer <sessionToken>`. Token sesi
berlaku 30 hari, disimpan server hanya sebagai hash SHA-256.

| Metode dan jalur | Badan kirim | Jawaban sukses | Galat penting |
|---|---|---|---|
| `GET /healthz` | - | `200 {"ok":true,"mulai":<waktu menyala, ms>}` | - |
| `GET/POST /v1/admin/game/surat` | token admin; `{"aksi":"contoh\|mulai\|berhenti\|lanjut", "judul", "isi", "tombol", "tautan", "sehari", "username"}` | keadaan kiriman tanpa email pemain | `409 surat_masih_jalan`, `422 surat_kosong`, `422 tautan_tidak_sah`. Dikirim satu per 20 detik, paling banyak `sehari` (bawaan 50) |
| `POST /v1/admin/game/kotak` | token admin; `{"aksi":"daftar\|baca\|kirim\|hapus\|pulih\|musnah\|belum", "kotak":"masuk\|terkirim\|sampah", "id", "cari", "alamat", "kepada", "judul", "isi", "balas"}` | kotak surat pengelola lewat akun Cloud Mail yang sama dengan pengirim kode; surat kode pemain tidak pernah ditampilkan | `400 alamat_tujuan_salah`, `400 surat_kosong`, `404 email_tidak_ada`, `502 email_ditolak`, `502 email_ragu` (mungkin sudah terkirim), `502 kotak_gagal` |
| `POST /v1/admin/game/akun` | `{aksi: daftar\|lihat\|kode\|keluarkan, username?, cari?, saring?, sesudah?}` | `200 {ok, pemain}` | 404 akun_tidak_ditemukan, 429 kode_tunggu, 502 kode_gagal |
| `POST /v1/kabar/berhenti` | `{"kunci"}` dari tautan di email | `200 {"ok"}` | `404 tautan_tidak_dikenal` |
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
| `POST /v1/chat/report` | `{"messageId":"..."}` wajib masuk | `200 {"ok":true}` | `404 pesan_tidak_ditemukan`, `429` |
| `GET /v1/chat/blocks` | - wajib masuk | `200 {"blocked":[username]}` | `401 belum_masuk` |
| `POST /v1/chat/block` | `{"username":"..."}` wajib masuk | `200 {"ok":true}` selalu | `401 belum_masuk` |
| `POST /v1/chat/unblock` | `{"username":"..."}` wajib masuk | `200 {"ok":true}` selalu | `401 belum_masuk` |
| `GET /v1/friends` | - wajib masuk | `200 {"teman":[{"username","online"}],"undanganMasuk":[{"username"}],"undanganKeluar":[{"username"}]}` | `401 belum_masuk` |
| `POST /v1/friends/request` | `{"username":"..."}` wajib masuk | `200 {"ok":true,"status":"menunggu"\|"teman"}` | `400 tidak_bisa_undang` generik, `429` |
| `POST /v1/friends/respond` | `{"username":"...","terima":true}` wajib masuk | `200 {"ok":true}` | `404 undangan_tidak_ditemukan` |
| `POST /v1/friends/remove` | `{"username":"..."}` wajib masuk | `200 {"ok":true}` selalu, hapus teman atau batal undangan | `401 belum_masuk` |
| `POST /v1/rooms/invite` | `{"username":"...","code":"123456"}` wajib masuk | `200 {"ok":true,"id","kedaluwarsa":ms}` | `403 bukan_teman`, `404 kode_tidak_ditemukan`, `409 teman_tidak_online` atau `ruang_penuh` |
| `POST /v1/rooms/invite/respond` | `{"id":"...","terima":true}` wajib masuk | `200 {"ok":true,"code":"123456"}` bila diterima | `404 undangan_kedaluwarsa` atau `kode_tidak_ditemukan` |
| `GET /v1/admin/reports` | header `Authorization: Bearer <ADMIN_TOKEN>` | `200 {"reports":[...]}` | `404` bila token admin tidak terpasang, `401 admin_tidak_sah`, `429` |
| `POST /v1/admin/mute` | `{"username":"...","menit":60}` token admin | `200 {"ok":true,"mutedUntil":ms}` | sama seperti di atas |
| `POST /v1/admin/unmute` | `{"username":"..."}` token admin | `200 {"ok":true}` | sama seperti di atas |
| `POST /v1/admin/disable` | `{"username":"..."}` token admin | `200 {"ok":true}` sesi dicabut | sama seperti di atas |
| `POST /v1/admin/enable` | `{"username":"..."}` token admin | `200 {"ok":true}` | sama seperti di atas |

Aturan akun dan save:

- Username 3 sampai 20 karakter, hanya `a-z 0-9 _`, disimpan huruf kecil.
  Nama cadangan seperti `admin` ditolak. Tidak ada email, nomor HP, nama
  asli, atau tanggal lahir. Chat global dan chat ruang disaring server,
  tidak ada chat pribadi antar orang asing.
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
  `klub`, `legenda`, `jelajah`, `pengaturan`, `liga`, `koleksi`, `awal`. Angka, teks, daftar,
  dan kedalaman dibatasi. `koin` 0 sampai 10.000.000, save pertama maksimal
  100.000 koin, kenaikan koin per kiriman maksimal 5.000 dan per jam
  maksimal 5.000. Bentuk progres mengikuti aturan game: level maksimal
  40, XP tidak melebihi kebutuhan levelnya, tingkat karier maksimal 5,
  bintang hanya 30 babak, jurus hanya yang terbuka di level itu,
  latihan tim maksimal 5 per jenis, dan `koleksi` hanya boleh menyebut
  isi gacha yang benar sudah dimenangkan akun itu menurut catatan
  server. Lonjakan antar kiriman juga dibatasi: XP total maksimal
  naik 3.000, bintang baru maksimal 9, juara baru maksimal 1, tingkat
  terbuka naik maksimal 1, latihan naik total maksimal 8. Save pertama
  yang bentuknya masuk akal tetap dipercaya sampai batas koin awal
  karena progres offline tidak bisa dibuktikan server; itu batas
  rancangan unggahan save offline, bukan bukti progres.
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
  `{"type":"pong"}`, `{"type":"ready"}` diteruskan ke pasangan,
  `{"type":"bye"}` diteruskan lalu ruang ditutup, dan chat ruang
  `{"type":"chat","teks":"..."}` yang disaring server sama seperti chat
  global. Chat ruang yang lolos diteruskan ke pasangan sebagai
  `{"type":"chat","id","username","teks","waktu","ruang":"ruang"}` dan
  pengirim menerima `{"type":"chat_terkirim","id"}`. Yang ditahan hanya
  menerima `{"type":"chat_ditahan"}`, terlalu cepat menerima
  `{"type":"chat_terlalu_cepat","tungguDetik":N}`, dan yang dibisukan
  menerima `{"type":"chat_dibisukan","sampai":ms}`. Format lain menutup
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

## Protokol WebSocket chat global

Sambung ke `wss://<host>/v1/ws/chat`. Pesan pertama wajib kendali JSON auth
dalam 5 detik, token tidak masuk URL:

```json
{"type":"auth","sessionToken":"..."}
```

Hanya akun email terverifikasi yang sudah masuk dan tidak dinonaktifkan
yang diterima; selain itu koneksi ditutup 1008. Server mengirim
`{"type":"riwayat","pesan":[...],"aturan":{"versi":1,"disetujui":bool}}`
berisi maksimal 50 pesan global terakhir
dari memori, tanpa pesan dari pemain yang diblokir salah satu arah. Klien
mengirim `{"type":"chat","teks":"..."}` maksimal 200 karakter atau
`{"type":"ping"}`. Pesan lolos disiarkan ke semua pemain chat yang tidak
saling memblokir sebagai
`{"type":"chat","id","username","teks","waktu","ruang":"global"}`.
Nama tampil hanya username; email tidak pernah dikirim ke klien lain.

Aturan chat lengkap ada di `docs/ATURAN-CHAT.md`. Persetujuan aturan
tercatat per akun: `GET /v1/chat/rules` memberi versi dan status,
`POST /v1/chat/rules/accept` dengan `{"version":1}` mencatat persetujuan.
Akun yang belum menyetujui versi berlaku menerima
`chat_aturan_belum_disetujui` dan tidak bisa menulis di chat mana pun.

Saringan server menahan kata kasar Bahasa Indonesia dan variasinya (huruf
berulang, pemisah antar huruf, leet sederhana), hinaan, perundungan, SARA,
konten dewasa, ancaman, tautan, nomor HP Indonesia, alamat email, data
pribadi, ajakan pindah aplikasi chat lain, jual beli akun atau koin,
curang dan exploit, serta menyamar jadi admin atau HAQ Studio. Pesan
tertahan tidak disiarkan, tidak disimpan, dan pengirim hanya menerima
pemberitahuan generik `chat_ditahan` tanpa kata atau pola yang kena.
Batas laju jeda 1,5 detik antar pesan dan maksimal 6 pesan per menit,
pesan berulang sama dalam 60 detik ditahan, dan tiga pelanggaran dalam
5 menit memicu bisu otomatis bertahap 5 menit, 30 menit, 2 jam, 24 jam
yang berlaku chat global, chat teman, dan chat ruang. Pelanggaran berat
langsung mencapai ambang bisu; pelanggaran berat berulang membatasi akun
dari chat dan ranked 7 hari (`chat_dibatasi`, antrean ranked menjawab
403 `ranked_dibatasi`), mode Seru-seruan tetap bisa. Laporan dibatasi
10 per jam per akun. Blokir
menyembunyikan pesan dua arah dan menolak gabung ruang kode dua arah dengan
galat generik `kode_tidak_ditemukan`.

Sambungan yang sama juga kanal sosial teman selama akun masuk. Server
mengirim `undangan_teman`, `undangan_teman_dijawab`, `teman_berubah`,
`teman_status` berisi username dan online, `undangan_ruang` berisi id dan
username pengundang tanpa kode ruang, serta `undangan_ruang_dijawab`.
Klien mengirim chat teman `{"type":"chat_teman","ke":"username","teks":"..."}`
yang hanya diteruskan bila dua akun sudah saling menerima undangan teman
dan tidak saling memblokir; selain itu dijawab `chat_teman_ditolak`.
Saringan, batas laju, bisu otomatis, lapor, dan blokirnya sama dengan chat
global. Riwayat chat teman sesingkat mungkin: maksimal 20 pesan terakhir
per pasangan hanya di memori, diminta dengan
`{"type":"riwayat_teman","username":"..."}`, hilang saat server restart,
blokir, atau putus teman. Blokir memutus pertemanan dan undangan dua arah.
Undang ke ruang hanya untuk teman yang sedang online; kode ruang baru
diberikan server sesudah undangan diterima, lalu gabung memakai jalur kode
biasa. Kode ruang manual tetap jalan seperti sebelumnya.

Riwayat chat global hanya di memori dan hilang saat server restart.
Laporan moderasi menyimpan salinan pesan yang dilaporkan, username
pelapor dan terlapor, dan waktunya, dipangkas otomatis sesudah 30 hari dan
maksimal 500 laporan. Akun yang dihapus ikut menghapus blokir dan laporan
yang melibatkannya.

## Alat admin dari terminal

Token admin dibuat IHSAN sendiri, diisi sebagai `ADMIN_TOKEN` di panel
lingkungan Altare, dan tidak dikirim lewat chat atau commit. Dari terminal
IHSAN sendiri, dengan token dibaca dari variabel lingkungan shell supaya
tidak tertulis di riwayat perintah sebagai teks biasa bila shell diatur
begitu:

```bash
export FUTSAL_ADMIN_TOKEN='isi token admin dari tempat simpan rahasia IHSAN'
export FUTSAL_SERVER='https://alamat-server-online'
# Lihat laporan moderasi terbaru
curl -s -H "Authorization: Bearer $FUTSAL_ADMIN_TOKEN" "$FUTSAL_SERVER/v1/admin/reports"
# Bisukan 60 menit, lalu buka lagi
curl -s -X POST -H "Authorization: Bearer $FUTSAL_ADMIN_TOKEN" -H 'Content-Type: application/json' -d '{"username":"pemain_a","menit":60}' "$FUTSAL_SERVER/v1/admin/mute"
curl -s -X POST -H "Authorization: Bearer $FUTSAL_ADMIN_TOKEN" -H 'Content-Type: application/json' -d '{"username":"pemain_a"}' "$FUTSAL_SERVER/v1/admin/unmute"
# Nonaktifkan akun melanggar (sesi dicabut), lalu aktifkan lagi bila keliru
curl -s -X POST -H "Authorization: Bearer $FUTSAL_ADMIN_TOKEN" -H 'Content-Type: application/json' -d '{"username":"pemain_a"}' "$FUTSAL_SERVER/v1/admin/disable"
curl -s -X POST -H "Authorization: Bearer $FUTSAL_ADMIN_TOKEN" -H 'Content-Type: application/json' -d '{"username":"pemain_a"}' "$FUTSAL_SERVER/v1/admin/enable"
```

Token dibandingkan di server sebagai hash dengan perbandingan waktu tetap,
percobaan salah dibatasi per alamat, dan token tidak ditulis ke log.

## Tes

`npm test` menjalankan 21 tes lokal: daftar belum aktif tidak bisa masuk,
kode verifikasi penangkap surat uji mengaktifkan, kode salah, kedaluwarsa,
dan dipakai ulang ditolak, batas kirim ulang, masuk, PIN salah dengan jeda
bertambah dan batas percobaan, sesi dan keluar, simpan muat, klien kedua
membaca save yang sama, bentrok versi, save terlalu besar dan nilai tidak
masuk akal, ruang kode berpasangan, kode salah, orang ketiga, pesan hanya
ke pasangan, batas ukuran dan laju, format tak dikenal, ruang kedaluwarsa,
lupa PIN lewat kode email uji dengan PIN lama mati dan sesi lama dicabut,
ganti PIN, hapus akun uji sesudahnya, bukti PIN serta token mentah tidak
ada di berkas simpanan, saringan chat kata kasar variasi tautan nomor HP
email dan ajakan pindah aplikasi, pesan normal tampil hanya dengan
username, pesan tertahan tidak tampil ke pemain lain, lapor tercatat,
blokir menyembunyikan dan menolak gabung ruang, spam dibatasi dan bisu
otomatis, pesan berulang ditahan, admin token salah ditolak dan benar bisa
membisukan serta menonaktifkan, dan akun belum terverifikasi tidak bisa
menulis chat.

Jalur Postgres dibuktikan terhadap Postgres lokal sementara pada
26 Desember 2026: daftar 201 tanpa sesi, masuk sebelum verifikasi 403,
verifikasi kode penangkap uji 200, simpan versi 1, kiriman basi 409, reset
PIN lewat kode uji 200 dengan sesi lama 401, hapus akun 200. Cloud Mail khusus IHSAN dan Resend domain terverifikasi sudah terbukti
kirim terima 26 Desember 2026, tetapi surat kode dari server ini belum
terbukti sampai server terpasang di Altare dengan kredensial Cloud Mail
di variabel lingkungannya dan uji daftar email IHSAN sendiri lulus.
Postgres Altare sendiri belum dicoba karena deploy belum jalan.


## Dua mode online

Seru-seruan dan ranked terpisah tetap. `POST /v1/casual/queue` cari
lawan acak santai boleh lintas platform tanpa poin. `POST
/v1/ranked/queue` hanya sesama platform, `GET /v1/ranked/me` poin dan
tingkat akun di platform sesi, `POST /v1/ranked/result` dengan
`{"code","pemenang"}` dan poin hanya berubah bila dua pemain melaporkan
pemenang yang sama. Putus sesudah laga ranked mulai berarti kalah.
Anti win-trading akun sendiri: hanya 3 laga ranked pertama melawan
lawan yang sama di platform yang sama dalam 24 jam bergulir yang
mengubah poin. Laga berikutnya melawan lawan itu tetap tercatat
menang, kalah, atau seri di riwayat dengan penanda `poinDibatasi`,
tetapi poin dua pemain tidak berubah, jadi menang bergantian dan seri
berulang melawan akun kedua sendiri tidak memanen poin. Melawan pemain
lain tetap berpoin penuh. Batas jujurnya: banyak akun kedua yang
berbeda tetap bisa memberi poin masing masing sampai batas per lawan,
karena server tidak bisa membuktikan dua akun dimiliki orang yang sama
tanpa data perangkat atau pembayaran.

Platform sesi ditentukan server: User-Agent yang dikenal mengalahkan
klaim klien, dan jawaban sesi menyatakan sumbernya di
`platformSumber` (`user-agent` atau `klaim-klien`) serta
`platformBerubah` bila platform sesi ini beda dari sesi sebelumnya.
Riwayat platform 20 sesi terakhir per akun dicatat dan perubahan
terakhir per akun tampil sebagai `platformBerubah` di ringkasan admin
beserta sumber dan jumlah perubahannya, tanpa menghukum pemain yang
sah punya PC dan HP. Batas jujurnya: ini konsistensi, bukan atestasi
perangkat. Klien Godot tidak menyebut sistem operasi di User-Agent
sehingga klaimnya masih dipakai di jalur itu, dan User-Agent sendiri
bisa dipalsukan klien buatan sendiri. Membuktikan platform butuh
atestasi sistem operasi atau layanan eksternal, yang belum ada;
flag hanya membantu admin melihat pola ganti platform yang tidak
wajar.


## Catatan audit server 27 Desember 2026

- Badan JSON yang bukan objek ditolak `400 json_tidak_sah`; galat
  penangan admin tidak lagi bisa mematikan proses server.
- Kabur dari laga ranked yang sudah mulai lewat logout, ganti PIN,
  reset PIN, hapus akun, nonaktif admin, atau buat dan gabung ruang
  lain tetap kalah seperti putus sambungan. Antre mode lain di tengah
  laga berjalan ditolak `409 laga_berjalan`.
- Operasi ruang, antrean, dan kiriman save diserialkan supaya cek ke
  database tidak membuka balapan dobel. Username dan email unik tanpa
  peduli huruf besar kecil di Postgres lewat indeks unik
  `lower(username)` dan `lower(email)` yang dipasang satu per satu di
  luar transaksi skema dan gagal-lembut: duplikat beda huruf lama
  tidak lagi mematikan server saat migrasi. Indeks yang gagal
  dilaporkan ke log beserta id akun yang bertabrakan (email tidak
  ditulis ke log), server jalan tanpa indeks itu, dan pemasangan
  dicoba lagi pada restart berikut sesudah duplikat dibersihkan
  manual. Selama indeks belum terpasang, keunikan hanya dijaga cek
  aplikasi, jadi duplikatnya tetap wajib dibersihkan. Indeks bernama
  sama yang sudah ada tidak lagi dilewati diam diam oleh
  `CREATE UNIQUE INDEX IF NOT EXISTS`: sesudah pemasangan keadaan dan
  definisinya diperiksa di `pg_index` (`indisunique`, `indisvalid`,
  `indisready`, ekspresi, jumlah kolom kunci, predikat parsial,
  kolasi, dan operator class). Indeks yang non-unik, invalid, belum
  siap, atau unik-valid tetapi definisinya beda (mengindeks kolom
  lain, tanpa `lower()`, komposit, parsial ber-`WHERE`, kolasi atau
  opclass lain) dilaporkan sebagai peringatan migrasi beserta
  duplikat yang sudah telanjur ada, karena indeks seperti itu tidak
  melindungi keunikan `lower(username)`/`lower(email)`. Alat
  `tools/diagnosis-duplikat.js` memakai penilaian yang sama persis
  (`src/indeks-unik.js`), jadi vonisnya tidak bisa berbeda dari
  peringatan server. Indeks itu tidak pernah di-drop otomatis,
  perbaikannya manual (drop lalu buat ulang sesudah duplikat
  dibersihkan) lalu restart.
- Gacha wajib koin penuh sebelum putar; klaim hadiah di saldo maksimum
  menjawab `409 saldo_penuh` dan hadiah tetap di kotak.
- Surat lupa PIN dan kirim ulang verifikasi dibatasi gabungan 10 per
  alamat per jam. Username akun yang dihapus dicadangkan 30 hari.
- Frame WebSocket tidak sah ditutup dengan kode protokol, total
  WebSocket dibatasi 1000, dan peta memori server disapu berkala.
- Sesi aktif dibatasi 20 per akun.
- Riwayat laga per akun dipangkas oportunistik setiap laga baru
  tercatat: hanya 1000 baris terbaru dan yang belum melewati 180 hari
  yang dipertahankan. Baris yang dibuang dilipat ke agregat statistik,
  jadi statistik seumur akun tidak menyusut; unduh data akun hanya
  memuat riwayat yang masih dipertahankan. Kotak hadiah dipangkas
  sesudah klaim: hadiah yang sudah diambil dibuang sesudah 90 hari
  atau bila melebihi 200 terambil terbaru. Hadiah belum diambil tidak
  pernah dipangkas berapa pun umurnya. Akun yang tidak main atau tidak
  mengklaim lagi tidak dipangkas sampai ia aktif lagi, jadi tumpukan
  lama akun pasif berhenti tumbuh tetapi baru menyusut saat aktif.

## Kampung online

`GET /v1/ws/kampung` (WebSocket): pemain yang sedang di Jelajah Kampung saling terlihat. Kodenya di `src/kampung.js`, ujinya `test/kampung.test.js`. Semua di memori; restart server berarti pemain tersambung ulang sendiri. Pesan pertama `{"type":"auth","sessionToken","versi","rupa"}`. Batasnya di `DEFAULTS`: `kampungMaks` 16 orang, `kampungDetakMs` 100. Jumlah orangnya terlihat di `/healthz` bagian `kampung`.
