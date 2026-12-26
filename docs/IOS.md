# FUTSAL 27 di iPhone dan iPad (iOS)

Dokumen ini mencatat keadaan iOS apa adanya per 26 Desember 2026: yang sudah
terbukti, yang belum, dan langkah yang masih butuh keputusan IHSAN. Belum ada
bukti game ini bisa dipasang atau dimainkan di iPhone asli. Jangan mengklaim
sebaliknya sebelum ada uji perangkat sungguhan.

## Yang sudah terbukti

- Preset ekspor `iOS` ada di `export_presets.cfg` (preset ketiga, sesudah
  Android dan Windows; kedua preset lama tidak diubah sama sekali).
  - Bundle identifier `com.ihsanbil.futsalkampung`, sama dengan nama paket
    Android.
  - iOS minimum 14.0, perangkat iPhone dan iPad, arsitektur arm64.
  - Versi tampil 1.0.3 dan versi bangun 1.0.3. iOS tidak menerima akhiran
    seperti `-test`, jadi versi iOS ditulis tanpa akhiran itu. Setiap unggahan
    ke TestFlight atau App Store nanti wajib menaikkan versi bangun.
  - Ikon ukuran persis dari ikon yang ada: `assets/ikon/ios-76.png`,
    `ios-120.png`, `ios-152.png`, `ios-167.png`, `ios-180.png`, dan
    `ios-1024.png` yang buram tanpa alpha untuk App Store, diratakan di atas
    warna latar pembuka. Sumbernya `icon.png` 512x512 yang diperbesar, jadi
    ikon 1024 sebaiknya diganti gambar asli 1024x1024 sebelum rilis toko.
  - Layar pembuka (launch storyboard) memakai `assets/menu/logo.png` di atas
    warna latar yang sama dengan boot splash proyek.
  - Izin jaringan lokal untuk mabar ditulis ke Info.plist lewat
    `application/additional_plist_content`: `NSLocalNetworkUsageDescription`
    berbahasa Indonesia dan `NSBonjourServices` `_futsal27._udp`. Tanpa kunci
    ini iOS memblokir lalu lintas jaringan lokal secara diam-diam.
  - Tidak ada sertifikat, provisioning profile, atau identitas tanda tangan
    siapa pun di preset. `application/app_store_team_id` berisi penampung
    `ABCDE12345` karena Godot menolak ekspor iOS tanpa Team ID, bahkan untuk
    ekspor proyek saja (galat persisnya: `App Store Team ID not specified`).
    Penampung ini bukan tim siapa pun dan wajib diganti Team ID IHSAN sebelum
    membangun untuk perangkat.
- Ekspor proyek Xcode terbukti jalan di Linux VM ini dengan Godot 4.5.1 resmi
  dan template ekspor iOS resmi 4.5.1 (`ios.zip` dari paket template rilis
  Godot). Perintahnya:
  `godot --headless --path . --export-release "iOS" build/ios/futsal-27-ios.zip`
  Keluar 0. Satu-satunya peringatan tersisa adalah batas platform itu sendiri:
  `Xcode Build: .ipa can only be built on macOS. Leaving Xcode project without
  building the package.`
- Isi proyek hasil ekspor diperiksa langsung, bukan ditebak:
  - `futsal-27-ios.xcodeproj` dengan skema `futsal-27-ios`,
    `PRODUCT_BUNDLE_IDENTIFIER = com.ihsanbil.futsalkampung`,
    `IPHONEOS_DEPLOYMENT_TARGET = 14.0`, `TARGETED_DEVICE_FAMILY = "1,2"`,
    `MARKETING_VERSION = 1.0.3`, `DEVELOPMENT_TEAM = ABCDE12345` (penampung),
    tanda tangan gaya Automatic dengan identitas generik Apple Development dan
    Apple Distribution, tanpa sertifikat terpasang.
  - Info.plist: orientasi hanya landscape kiri dan kanan untuk iPhone dan
    iPad, status bar disembunyikan, layar penuh, dan kedua kunci jaringan
    lokal mabar di atas benar-benar masuk.
  - Berkas entitlements kosong: tidak ada capability berbayar yang diminta.
  - Ikon semua ukuran terbentuk di `Images.xcassets/AppIcon.appiconset`,
    gambar layar pembuka terbentuk di `SplashImage.imageset`.
  - Mesin Godot dan MoltenVK terbawa sebagai xcframework dengan irisan
    perangkat arm64 dan simulator, jadi proyek ini siap dibangun Xcode untuk
    perangkat maupun simulator.
  - Berkas data game `futsal-27-ios.pck` sekitar 220 MB ikut terbawa.
- Penyesuaian kode untuk iOS yang sudah dikerjakan: GPU Apple kini terbaca
  kuat di `scripts/jaga.gd`, jadi anjuran mutu grafis di iPhone dan iPad adalah
  Tinggi, bukan Rendah seperti sebelumnya karena nama GPU Apple tidak dikenal
  daftar Adreno dan Mali. Dibuktikan tes `tests/jaga.tscn` (Apple A15 dan M1
  kuat, Apple A12 RAM 3 GB tetap hati-hati, anjuran Tinggi).

## Yang belum terbukti, dan sebabnya

- Kompilasi Xcode belum pernah jalan. VM ini Linux dan tidak punya Xcode;
  Godot sendiri berhenti di proyek Xcode seperti peringatan di atas. Workflow
  macOS di bawah disiapkan untuk membuktikan tahap ini, tetapi belum terpasang
  (lihat bagian workflow), jadi belum ada run dan belum ada artifact.
- Belum pernah jalan di simulator iOS, apalagi iPhone asli. Rasa tombol sentuh,
  safe area notch dan Dynamic Island, garis home indicator, bunyi saat saklar
  senyap, izin jaringan lokal mabar, dan kinerja MoltenVK semuanya belum
  teruji di perangkat Apple.
- Belum ada IPA, belum ada tanda tangan, belum ada TestFlight, belum ada
  halaman App Store. Semua itu butuh akun dan keputusan IHSAN di bawah.

## Workflow GitHub Actions macOS

Berkas siap pasang ada di `tools/ios/ios.yml`. Isinya: mesin `macos-14`,
pasang Godot 4.5.1 dan template iOS resmi, impor aset, ekspor preset iOS,
zip proyek Xcode sebagai artifact, lalu `xcodebuild` untuk perangkat dan
simulator dengan `CODE_SIGNING_ALLOWED=NO` (tanpa tanda tangan), artifact
aplikasi tak bertanda tangan dan lognya. Hasil tanpa tanda tangan hanya bukti
kompilasi; iOS menolak memasangnya di iPhone asli.

Berkas ini tidak langsung ditaruh di `.github/workflows` karena token yang
dipakai Muse tidak punya scope `workflow`. Itu sudah dibuktikan, bukan
dugaan: push commit yang menambah `.github/workflows/ios.yml` ditolak GitHub
dengan pesan persis `refusing to allow an OAuth App to create or update
workflow .github/workflows/ios.yml without workflow scope`. Commit uji itu
dibatalkan lokal dan tidak pernah masuk branch.

Cara memasangnya (butuh IHSAN atau akun dengan scope workflow):

1. Salin `tools/ios/ios.yml` menjadi `.github/workflows/ios.yml`, commit, dan
   push dari git lokal IHSAN, atau buat berkasnya lewat antarmuka web GitHub
   (Add file, Create new file, isi disalin dari `tools/ios/ios.yml`).
2. Buka tab Actions di repo, pilih workflow "Bangun iOS (tanpa tanda tangan)",
   lalu Run workflow pada branch `muse/perbaikan-kritik-tester`.
3. Unduh artifact proyek Xcode dan aplikasi tak bertanda tangan, baca log
   `xcode-build.log` bila gagal. Kegagalan pertama di tahap ini wajar dan
   justru itulah gunanya: ia menunjukkan masalah kompilasi yang tidak terlihat
   dari Linux.

Catatan biaya: runner macOS GitHub Actions untuk repo privat memakai menit
berbayar lebih mahal dari Linux; repo ini privat, jadi periksa kuota menit
akun sebelum menjadikannya rutin. Workflow disetel jalan manual dan hanya pada
push branch ini yang menyentuh preset, bukan tiap commit.

## Pemeriksaan kode khusus iOS

Sudah diperiksa, hasil dan sisanya:

- Safe area: belum ada penanganan `DisplayServer.get_display_safe_area()` di
  mana pun. Tombol HUD menempel tepi layar, jadi di iPhone berponi atau
  Dynamic Island tombol tepi bisa tertutup atau terlalu dekat garis home
  indicator. Ini pekerjaan berikutnya yang paling terasa, dan hanya bisa
  dinilai benar di perangkat atau simulator, jadi sengaja tidak diubah buta.
- Tombol sentuh: memakai InputEventScreenTouch dan tombol layar yang sama
  dengan Android, tidak ada jalur khusus Android yang menghalangi. Belum
  teruji rasa dan multitouch-nya di iOS.
- Simpan data: `user://` dan ganti nama atomik `scripts/simpan_aman.gd`
  berlaku sama di iOS karena rename POSIX menimpa berkas tujuan. Data tinggal
  di sandbox aplikasi dan ikut cadangan iCloud perangkat; menghapus aplikasi
  menghapus simpanan, sama seperti Android.
- Suara: AudioServer standar, tidak ada kode khusus Android. Perilaku saklar
  senyap iPhone terhadap musik dan efek belum teruji.
- Mabar: pencarian ruang memakai UDP broadcast. Kunci izin jaringan lokal
  sudah ditanam di preset; pemain akan diminta izin sekali oleh iOS. Apakah
  broadcast menemukan ruang di iOS, dan apakah mabar campuran Android dan
  iPhone jalan, belum teruji dan butuh dua perangkat.
- Hal khusus Android yang aman di iOS: mode aman Vulkan `jaga.gd` hanya aktif
  di Android, tombol kembali Android tidak ada padanannya dan tidak dibutuhkan,
  `pc.gd` mati di iOS, getar stik hanya untuk stik fisik. Papan ketik virtual
  sudah ditangani di `main.gd` untuk kolom nama.
- Penggambar: preset memakai renderer proyek apa adanya (Mobile dengan
  cadangan gl_compatibility). Di iOS jalur Vulkan berjalan lewat MoltenVK yang
  terbawa di proyek ekspor. Kinerja dan bayangan di iPhone belum terukur.
- Catatan di luar paket ini: `boot_splash/image` di `project.godot` menunjuk
  `res://assets/menu/pembuka.png` yang tidak ada di repo. Layar pembuka iOS
  tidak memakai berkas itu (memakai logo), tetapi boot splash platform lain
  sebaiknya diperiksa terpisah.

## Jalur memasang di iPhone asli

Semua jalur resmi butuh Mac dengan Xcode, karena hanya Xcode yang bisa
menandatangani aplikasi iOS. VM Linux ini dan runner tanpa tanda tangan tidak
bisa menggantikannya.

### Tanpa akun berbayar: Personal Team

Apple mengizinkan Apple ID gratis menandatangani aplikasi untuk perangkat
sendiri lewat Xcode, disebut Personal Team. Batas resminya menurut halaman
Apple "Developer account overview": sampai 10 App ID yang kedaluwarsa sesudah
7 hari, sampai 3 perangkat yang kedaluwarsa sesudah 7 hari, sampai 3 aplikasi
per perangkat, dan provisioning profile kedaluwarsa 7 hari sesudah diterbitkan
sehingga aplikasi harus dibangun dan dipasang ulang sesudahnya. Jalur ini
tidak bisa TestFlight dan tidak bisa App Store.
Sumber: https://developer.apple.com/support/compare-memberships/

Langkahnya bila IHSAN punya atau meminjam Mac:

1. Pasang Xcode dari Mac App Store, masuk dengan Apple ID IHSAN di Xcode
   Settings, Apple Accounts. Tanpa keanggotaan berbayar ia tampil sebagai
   Personal Team.
2. Ambil proyek Xcode hasil ekspor (artifact workflow, atau ekspor sendiri
   dengan Godot 4.5.1 dan template iOS), buka `futsal-27-ios.xcodeproj`.
3. Ganti Team ke Personal Team IHSAN dan bila bundle identifier bentrok,
   tambahkan akhiran unik. Team ID penampung `ABCDE12345` jangan dipakai.
4. Sambungkan iPhone dengan kabel, percaya komputer bila diminta, pilih
   iPhone sebagai tujuan, lalu Run. Aplikasi terpasang dan berlaku 7 hari.

### Berbayar: Apple Developer Program

Untuk TestFlight dan App Store wajib keanggotaan Apple Developer Program.
Biaya resminya 99 USD per tahun keanggotaan, dalam mata uang lokal bila
tersedia, menurut halaman pendaftaran Apple.
Sumber: https://developer.apple.com/programs/enroll/ dan
https://developer.apple.com/programs/

Sesudah terdaftar sebagai individu:

1. Team ID asli dari akun menggantikan penampung di preset
   `application/app_store_team_id`, lalu ekspor ulang proyek Xcode.
2. Daftarkan App ID `com.ihsanbil.futsalkampung` di Certificates, Identifiers
   and Profiles, atau biarkan Xcode automatic signing membuatnya.
3. Sertifikat dan provisioning profile diurus Xcode automatic signing untuk
   pengembangan dan distribusi; tidak ada berkas sertifikat yang disimpan di
   repo ini.
4. Buat rekaman aplikasi di App Store Connect dengan bundle identifier yang
   sama, arsipkan dari Xcode (Product, Archive), unggah, lalu bagikan lewat
   TestFlight ke penguji. Build TestFlight juga melewati peninjauan beta
   Apple untuk penguji eksternal.
5. Rilis App Store butuh aset toko, tangkapan layar ukuran iPhone dan iPad,
   keterangan privasi, dan lolos peninjauan Apple. Ikon 1024 asli dan
   penanganan safe area sebaiknya beres sebelum tahap ini.

## Keputusan yang menunggu IHSAN

1. Punya akses Mac atau tidak. Tanpa Mac, satu-satunya bukti yang bisa
   dikejar adalah workflow macOS tanpa tanda tangan di atas.
2. Pasang workflow `tools/ios/ios.yml` ke `.github/workflows/ios.yml` dari
   akun berscope workflow, atau biarkan siap pasang saja.
3. Cukup Personal Team gratis 7 hari untuk uji iPhone sendiri, atau daftar
   Apple Developer Program 99 USD per tahun untuk TestFlight dan App Store.
   Pendaftaran dan pembayaran hanya bisa dilakukan IHSAN sendiri.
4. Bila berbayar: nama pengembang yang tampil di toko (individu memakai nama
   pribadi), dan apakah bundle identifier tetap
   `com.ihsanbil.futsalkampung`.
5. Prioritas sesudah ada bukti kompilasi: safe area notch, ikon 1024 asli,
   lalu uji mabar campuran Android dan iPhone.
