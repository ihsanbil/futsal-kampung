# Catatan serah terima

Baca ini dulu kalau melanjutkan pekerjaan. Rencana lengkapnya, dengan kotak centang, ada di [docs/RENCANA.md](docs/RENCANA.md).
Cara kerja kode ada di [docs/PENGEMBANGAN.md](docs/PENGEMBANGAN.md).

## Tujuan sekarang: versi 1.0 "FUTSAL 27"
Pemilik mengirim 15 gambar rancangan layar dan minta semuanya dibuat mirip. Tidak ada APK kecil di tengah jalan: APK berikutnya
langsung 1.0 dan berisi layar-layar itu. Kalau gambarnya tidak ada di percakapan, minta lagi ke pemilik.

| Layar | Berkas | Keadaan |
| --- | --- | --- |
| Grafis | `scripts/layar/grafis.gd` | jadi |
| Kontrol, Stik | `scripts/layar/kontrol.gd`, `stik.gd` | jadi |
| Menu utama | `scripts/layar/beranda.gd` | jadi, difoto |
| Pilih lawan (VS) | `scripts/layar/vs.gd` | jadi, difoto |
| Susunan pemain | `scripts/layar/susunan.gd`, `scripts/papan_susunan.gd` | jadi, difoto |
| Main berdua satu HP | `match.gd` (`berdua`, `orang2`), `hud.gd` (`pad2`) | jadi, dites (`tests/berdua`) |
| Kemampuan, tenaga, ganti pemain di laga | `match.gd` (`beda`, `mutu`, `lelah`, `pasang_susunan`) | jadi, dites (`tests/berdua`) |
| Jeda, turun minum, hasil laga | `scripts/papan_laga.gd` | jadi, difoto |
| Masuk lapangan (lorong) | `scripts/masuk.gd` | jadi, difoto |
| Turnamen | `scripts/layar/turnamen.gd`; catatan klub `scripts/klub.gd` | jadi, difoto |
| Tim Saya | `scripts/layar/tim.gd`, `logo.gd`, `shaders/kain.gdshaderinc`, `Rupa.seragam` | jadi, difoto |
| Ubah penampilan (20 wajah, rambut, jenggot, geseran muka) | `scripts/layar/orang.gd`, `rupa.gd` (`WAJAH`, `GESER`, `JAMBANG`), `tools/bikin_pemain.py`, `tools/bake_jauh.gd` | jadi, difoto |
| Latihan, Tantangan, main bebas, tutorial | `layar/latihan.gd`, aturannya di `scripts/latihan.gd`, tes `tests/latihan.tscn` | selesai |
| Transfer | `layar/transfer.gd`, aturannya di `scripts/bursa.gd`, tes `tests/bursa.tscn` | selesai |
| Toko, jalur hadiah, misi | `layar/toko.gd`, `layar/barang.gd` (gambarnya), aturannya di `scripts/toko.gd`, corak bola `tools/bikin_bola.py` | selesai, tes di `tests/bursa.tscn` |
| Taktik bola mati, penendang pilihan, kamera tendangan bebas | `scripts/taktik.gd` (`MATI`, `TEMPAT`), `match.gd` (`_susunan_mati`, `_penendang`, `_kamera_bebas`) | selesai, tes di `tests/aturan.tscn` |
| Mabar WiFi (layar baru, wajah dan kemampuan ikut dikirim) | `layar/mabar.gd`, `Mabar.rapikan`, versi mabar 4 | selesai, tes `tools/uji/mabar.sh` |
| Nama FUTSAL 27, ikon, papan, latar menu | `tools/bikin_ikon.py`, `tools/bikin_papan.py`, `assets/ikon/` | selesai |
| Ikon, logo, layar pembuka dengan bilah pemuatan (gambar dari pemilik) | `tools/ikon_asli.jpg`, `logo_asli.jpg`, `muat_asli.jpg`, diolah `tools/bikin_ikon.py` dan `bikin_logo.py`; `scripts/pembuka.gd` (adegan pertama) | selesai, tes `tests/pembuka.tscn` |
| Lemari piala, target, riwayat, pemain hebat | `layar/lemari.gd`, data di `scripts/klub.gd` | selesai |

| Gerak pemain dari rekaman orang asli (motion matching) | `scripts/padan.gd` memilih, `lembut.gd` menghaluskan, data `tools/ambil_gerak.py` lalu `tools/bake_gerakan.gd` | selesai, tes `padan`, `mulus`, `tapak` |
| Kaki kena bola saat menggiring, menerima, menendang, merebut; tangan menahan lawan | `ball.gd` (`_pilih_sentuh`, `colek`), `player.gd` (`_atur_giring`, `_jemput`, `_atur_tahan`), `lembut.gd` | selesai, film `KAMERA=giring` dan `ikut` |
| Tangan kiper mengejar, mendekap, dan melempar bola | `scripts/raih.gd`, `player.gd` (`_atur_raih`, `titik_pegang`) | selesai, film `KAMERA=sarung` |
| Semua pemain bersepatu | `data.gd` (`tampil_tim`, `TAMPIL_KAMU`) | selesai, difilmkan |
| Kiper bisa digerakkan, 4 detik, backpass, jarak kick off, kursor ikut penerima umpan | `match.gd` (`umpan_balik`, `langgar_kiper`, `hitung_kiper`, `_serahkan`, `_jemput_umpan`, `tempat_kickoff`) | selesai, tes `tests/aturan` |
| Letak tombol seperti game bola lain, yang lama tetap bisa dipilih | `hud.gd` (`SUSUNAN`), `tata_tombol.gd` | selesai |
| Lutut dan siku tidak lagi menyentak | `lembut.gd` (`_lutut`, `_ik`, lantai lunak), `raih.gd` (`_lengan`, `_luwes`) | selesai, tes `tests/mulus` (hentakan terbesar 103 jadi 34) |
| Pemain komputer tidak mondar-mandir, senggolan mengalir, tikungan wajar | `otak.gd` (`_menetap`, `_menyerang`), `match.gd` (`_senggol`), `player.gd` (`sentak`, `_putar_badan`, `CENGKERAM`) | selesai, tes `otak`, `mulus` (percepatan terbesar 465 jadi sekitar 150 m/s2, balik arah 19 jadi 12-13 kali per menit) |
| Gambar versi PC: tajam di semua mutu, bayangan bangunan, pantulan lantai gedung | `settings.gd` (`ISI_PC`), `lancar.gd` (`TANGGA_PC`), `field.gd` (`bayangan_dunia`), `rupa.gd` (`cermin`), `shaders/pantul*.gdshader`, `bayang_lampu.gdshader` | selesai, tes `lancar`; daftar sisanya di RENCANA Tahap 1 |
| Kain pemain: lipatan dari simulasi, ujung kaus menggantung dan terdorong paha | `tools/kain_sim.py`, `tools/bikin_pemain.py`, `kain.gdshaderinc`, `rupa.gd` (`_kaus_terdorong`); letak kain saat diam ikut di model (CUSTOM0) | selesai di cabang; belum dilihat pemilik |
| Celana tidak lagi menembus kaus saat menendang, mengoper, dan menyapu bola; paha tidak terpuntir lewat batas sendi | `kain.gdshaderinc` (`dorong_paha`, `tahan_celana`), `lembut.gd` (`_puntir`), diukur `tests/periksa` (`puntir`) | selesai di cabang; belum dilihat pemilik |
| Penonton difoto ulang: 16 orang berpakaian sehari-hari, 8 sikap, bertepuk tangan dan bersorak bergantian | `tools/foto_warga.gd`, `assets/penonton/`, `shaders/penonton.gdshader` | selesai di cabang; belum dilihat pemilik |
| Rambut berhelai dengan cukuran yang menipis, mata cokelat berpantulan, kulit lebih halus | `tools/rambut.py` (dipanggil `tools/bikin_pemain.py`), `shaders/rambut.gdshader`, `rupa.gd` (`_pasang_rambut`: dua lapis helai tambahan di Tinggi dan Ultra) | selesai di cabang; belum dilihat pemilik |
| Telapak tidak tersentak di tengah ayunan | `lembut.gd` (`_lutut`, `_ikuti_bola`, `_pisahkan`, `_sambut`), diukur `tests/periksa` (`sentak`) | selesai di cabang; belum dilihat pemilik |
| Menendang dengan dua kaki: dipilih dari langkahnya, kaki tumpu menancap, kaki penendang tepat di bola | `player.gd` (`_pilih_kaki`, `_akhiri`), `lembut.gd` (`_sambut`, `_tancap`), `padan.gd` (`sambung`), `tools/bake_gerakan.gd` (klip `_l`) | selesai di cabang; belum dilihat pemilik |
| Kaki tumpu menancap saat menendang sambil lari; gang malam bermain bayangan empat lampu; pemain di menu diterangi seperti di arena | `lembut.gd` (`_tancap`), `bayang.gd` (`_empat_tiang`), `shaders/bayang_sorot.gdshader`, `panggung.gd` | selesai di cabang; belum dilihat pemilik |
| Gerakan aneh dicari otomatis di laga sungguhan (badan tembus, melayang, kangkang, berputar mendadak, lari mundur) | `tests/periksa.tscn`; `STIK=1` untuk pemain yang dipegang stik, `FOTO=` memotret momennya | selesai |
| Gerak semulus FC/eFootball: niat lari berganti bertahap, belok lewat langkah, kawan tidak mengerumuni bola | `player.gd` (`_mau`, `HALUS_*`, `PUTAR_*`, `membumi`), `match.gd` (`go_to`), `otak.gd` (`_beri_ruang`), `padan.gd` (`meleset`), `lembut.gd` (`_momentum`, `_angkat`) | selesai, tes `padan`, `mulus`, `tapak`, `periksa` |
| Gambar tidak pecah: penghalus tepi dilepas paling akhir, pemain dari jauh lebih rapat, rambut kena cahaya, bentuk penuh di Tinggi dan Ultra, Ultra digambar lebih besar dari layar | `lancar.gd` (`TANGGA`, `RAPAT`), `rupa.gd` (`MUTU`, `hemat`), `tools/bake_jauh.gd` (`_buang_tertutup`), `kain.gdshaderinc`, `rambut.gdshader`, `lantai.gdshader` | selesai, belum dicoba di HP pemilik |
| Perjalanan: satu jalan dari gang sampai legenda | aturannya `scripts/jalan.gd`, layarnya `scripts/layar/jalan.gd`, kartu di `beranda.gd` | selesai, tes `tests/jalan` |
| Bentuk badan atletis dan simetris menurut ukuran dari pemilik | ukurannya di `tools/proporsi.json`, dibentuk `tools/bikin_pemain.py` (`proporsi`, `sikap_a`, `pindah`); sikap berdiri `tools/bake_gerakan.gd` (`_santai`, `_tegakkan`) | selesai, difoto dari 4 sisi |
| Bahu berisi dan lengan tidak terpelintir saat tangan diangkat | tulang bantu `otot_*`, diputar `scripts/otot.gd` (harus pengubah kerangka terakhir) | selesai, tes `tapak` |
| Nomor, nama, logo, dan sponsor menyatu dengan kain | `scripts/cetak.gd`, `shaders/cetak.gdshaderinc` | selesai, difoto |
| Kiper terbang: dua tangan menjulur lurus ke bola, empat jenis terbang menurut tinggi bola, tangan tidak sampai kalau bolanya lolos | `kiper.gd` (`BAHU`, `_terbang`, `_jangkauan_terbang`), `raih.gd` (`terbang_t`, `kurang`, `_batasi`), klip `_k_terbang` di `tools/bake_gerakan.gd` | selesai, tes `terbang` |
| Dua wasit di lapangan dan kartu kuning/merah menurut aturan futsal (kuning kedua, empat orang dua menit atau sampai kebobolan, batas 5 pelanggaran) | aturannya `scripts/kartu.gd`, orangnya `scripts/wasit.gd`, tampilannya `hud.gd` dan `papan_laga.gd` | selesai, tes `tests/kartu`, difoto |
| Wasit membawa bola di lorong: bola di depan pinggul, tiap jari menekuk sampai menyentuh bola | `scripts/jinjing.gd`, dipasang `masuk.gd`; sikap jari "Lemas" dan "Kartu" dari `tools/bake_jepit.gd` | selesai, difoto |
| Ayunan tangan kiri dan kanan sama saat jalan dan lari; badan yang rebah tidak menembus lantai | `tools/bake_gerakan.gd` (`_setangkup`, `_rapatkan_lengan`), `lembut.gd` (`_tahan_lantai`) | selesai, tes `terbang`, `tapak` |
| Tendangan naik kadang menyusur tanah di lapangan gang (daya naiknya tertimpa retakan semen) | `ball.gd` (`_semen_kasar`) | dibetulkan, tes `aturan` |
| Suara tendangan, operan, pantulan, tiang, jaring, sepatu, penonton, dan musik latar; volumenya diatur sendiri-sendiri | `scripts/suara.gd`, layar `scripts/layar/bunyi.gd`; dirakit `tools/bikin_suara.py` dan `tools/bikin_musik.py` dari rekaman CC0 (daftarnya di CREDITS) | selesai, tes `tests/suara`; belum didengar pemilik |
| Dua komentator yang saling menyahut: nama pemain, gocekan, skor, waktu, arti gol, saran sesuai cara main | memilih kalimat: `scripts/pengamat.gd`; memutar: `scripts/komentar.gd`; naskah dan perekamnya `tools/komentar/` | selesai, tes `tests/komentar`; belum didengar pemilik |
| Karier pemain: bikin satu orang, main hanya sebagai dia, minta bola, dinilai tiap laga, naik dari cadangan ke andalan, tawaran klub, musim, penghargaan, timnas, pensiun | aturan musimnya `scripts/legenda.gd`, laganya `scripts/satu_orang.gd` (dibuat bila cfg punya `satu`), layarnya `layar/legenda.gd` dan `legenda_baru.gd` | selesai, tes `tests/legenda`, difoto; belum dicoba pemilik |
| Video cuplikan 1 menit dari game sungguhan, potongannya mengikuti ketukan musik | `web/aset/cuplikan.mp4`, sampulnya `cuplikan.jpg` | selesai, dikirim ke pemilik |
| Tayangan ulang: pemain yang tadinya di luar kamera terekam patah-patah; gerak lambat antarfoto kini melengkung mulus | `player.gd` (`_process`), `ulangan.gd` (`memotret`, `_pasang`) | dibetulkan, tes `tests/ulangan` |
| Bawah nomor punggung kadang ikut tercetak di dada | `cetak.gd` (`BATAS`), `shaders/cetak.gdshaderinc` | dibetulkan, tes `tests/jauh` |
| Web resmi FUTSAL 27, digambar sebagai lapangan semen kampung dari gamenya: trailer, empat lapangan, main penalti, 29 gocekan diperagakan, seragam, cara pasang | folder `web/`; lembar gocekan dan ubin semennya dari `tools/web/` | selesai, dicek di lebar 360 sampai 1920; proyek Vercel `futsal27`, tayang sendiri tiap `main` berubah |
| Donasi di web: menu, modal, dan papan donatur yang terisi sendiri dari Saweria | halaman `web/donasi.js`; server `web/server/index.js`, aturannya `web/server/donasi.js`, datanya `web/server/gudang.js` | kode selesai, diuji; **belum dibuka**, lihat "Menayangkan web di Cloudflare" |
| Panel admin `/admin`: donasi, kunci Saweria, donatur, teks, bagian yang tampil, pengumuman, media sosial, tautan unduh, pilihan awal penalti dan seragam, dengan pratinjau langsung; daftar donatur per halaman 200 terbaru dengan tombol yang lebih lama, papan tetap dihitung dari semua donasi | layar `web/admin/`; pintu `web/server/pintu.js`, penyaring setelan `web/server/atur.js`; dipasang di halaman oleh `web/atur.js` | kode selesai; tes server (mesin Cloudflare asli) dan tes peramban lulus; terbuka di haqstudio.my.id/admin |
| Logo Haq Studio di kepala, kaki, tab peramban, dan panel web; kepala dan kaki halaman jadi biru malam (`--malam`) supaya menyatu dengan logo, trailer, dan logo FUTSAL 27 | vektornya dibuat `tools/web/haq.py` ke `web/aset/haq.svg` dan `haq-ikon.svg` | selesai |
| Pengumuman jadi modal (atau baris atas), realtime, muncul sekali untuk tiap pengumuman, tidak menyela orang yang sedang mengetik. Tombolnya bisa menutup, mengunduh, membuka donasi, atau ke tautan lain. Diatur di `/admin` tab Pengumuman | `web/umumkan.js`, `web/server/atur.js`, `web/admin/panel.js` | selesai; tes di `web/uji/pengumuman.test.js` |
| Jumlah unduhan realtime di web dan panel. Tombol Unduh lewat `/api/unduh`, dihitung, lalu diteruskan ke APK terbaru. Satu perangkat sekali: kue di perangkat, ditambah sidik IP + tipe HP (diingat 30 hari); baris perangkat dilupakan sesudah 400 hari, seumur kue penandanya; satu IP paling banyak 5 perangkat baru sehari; bot, pusat data, dan tautan dari luar tidak dihitung. Mulai dari 5.227 (permintaan pemilik), yaitu unduhan 0.7.1 yang tercatat di GitHub sebelum 25 Des 2026; karena itu jumlah permintaan berkas, tulisannya "kali diunduh", bukan jumlah orang. Panel memisahkan yang dari web. Bisa disembunyikan di `/admin`, Halaman, Pembuka | `web/server/unduhan.js`, `web/server/gudang.js`, `web/langsung.js`, `web/utama.js` | selesai; tes di `web/uji/unduhan.test.js` |
| Tautan APK 0.7.1 yang sudah tersebar sekarang berisi 1.0.2 (seizin pemilik, 25 Des 2026). Sebelum ditukar tercatat 5.227 unduhan di GitHub; itu jumlah permintaan berkas, bukan jumlah orang. Berkas aslinya disimpan 90 hari di GitHub Actions, alur "Tukar APK tautan lama". Kalau rilis baru keluar, isi tautan ini perlu ditukar lagi | rilis `v0.7.1` di GitHub | selesai |
| Saran dan kritik di web, realtime: komentar, balasan "Haq Studio", dan papan donatur sampai ke semua halaman yang terbuka lewat WebSocket. Tautan, nomor HP, promosi judi, kata kasar, dan nama pembuat ditolak; paling banyak 5 komentar per 10 menit dari satu alamat. Diurus di `/admin` tab Komentar | `web/saran.js`, `web/server/komentar.js`, `web/server/gudang.js`, `web/admin/` | selesai; tes di `web/uji/komentar.test.js` |
| Donasi mulai Rp1.000 dan alasannya tertulis: untuk mengembangkan fitur berikutnya | `web/donasi.js`, `web/index.html` | selesai; donasi sungguhan pertama (Rp1.000) masuk papan sendiri, 25 Des 2026 |
| Menu atas web hanya yang penting: Cara pasang, Donatur, Saran, Unduh, Donasi (permintaan pemilik, 24 Des 2026); penalti, gocekan, dan seragam tetap ada di halaman | `web/index.html` | selesai |
| Web pindah dari Vercel ke Cloudflare, domain haqstudio.my.id (24 Des 2026) | `web/wrangler.jsonc`, `web/_headers`, `web/.assetsignore` (daftar berkas yang boleh tayang) | selesai, tayang di haqstudio.my.id |
| Ikon di web dan panel (suara, unduh, menu, media sosial, syarat HP, medali) menggantikan teks | disisipkan `tools/web/ikon.py` ke dua berkas HTML; jalankan lagi kalau menambah ikon | selesai |

Kalau klip `terbang_*` berubah, ukur lagi letak bahunya untuk `BAHU` dan `PANGGUL` di `kiper.gd`.
Sesudah `pemain.glb` berubah: impor, jalankan `tools/bake_gerakan.tscn` (kalau kerangkanya berubah), lalu `tools/bake_jauh.tscn`, `tools/bake_warga.tscn`, dan `tools/bake_warga_jauh.tscn`.

## Web di Cloudflare
Kenapa di sini: paket gratis Vercel hanya untuk nonkomersial dan meminta donasi bisa dihitung komersial. Domain, web, dan data jadi satu tempat.
- Tayang sendiri: tiap perubahan `web/` di `main` dirakit Cloudflare (Workers Builds, proyek `futsal27`, root directory `web`). Domainnya diatur di `routes` pada `web/wrangler.jsonc`.
- Sandi panel: rahasia `ADMIN_SANDI` di dasbor Cloudflare, dipasang pemilik (24 Des 2026). Tidak pernah ditulis di chat atau repo.
- futsal27.vercel.app hanya mengalihkan ke haqstudio.my.id (`web/vercel.json`), supaya tautan yang sudah tersebar tetap hidup.
- Saweria sudah tersambung dan terbukti dengan donasi sungguhan (25 Des 2026).
- Komentar tidak menyimpan alamat internet pengirimnya; untuk membatasi laju dipakai sidik acak yang dibuang setelah 10 menit.

Data ada di satu Durable Object (SQLite) bernama `utama`, dibuat sendiri saat pertama dipakai. Gudang Blob `futsal27-data` di Vercel kosong dan tidak dipakai.
Mencoba di komputer sendiri: `cd web && npm install && npm run lokal`, buka `http://localhost:8127/admin`. Tes: `npm test`.
Versi wajib Online dan Ranked selalu sama dengan rilis terbaru (`WAJIB_TERBARU` di `server/unduhan.js`), tidak ada lagi angka minimum yang diisi. Main Offline tetap bisa.
Bagian "Dimainkan kreator" (`server/video.js`): pemilik menempel tautan di panel, atau web mencari sendiri tiap 3 jam lewat YouTube Data API sesudah pemilik mengisi kuncinya di panel. Video yang dibuang tidak masuk lagi.
Teks baru di halaman: beri `data-teks="nama"`, otomatis muncul di panel. Bagian baru: `data-bagian`, daftarkan di `BAGIAN` pada `server/atur.js` dan `admin/panel.js`. Berkas baru di akar `web/` harus didaftar di `.assetsignore`.
Suara Gilang dibuat dengan akun ElevenLabs gratis (nonkomersial). Pemilik sudah diberi tahu risikonya dan memilih tetap memakainya (24 Des 2026).

## Audit Android 31 Des 2026 (versi 1.3.0)

Hasil di `docs/AUDIT-ANDROID.md`. Kelima perbaikannya disetujui pemilik ("Gasss") dan jadi 1.3.1 di bawah. iPhone ditunda dulu.

## 1.3.1 (kode 42, 31 Des 2026): dirilis dengan izin pemilik ("Gass lanjut")

- [x] Pencarian langkah pemain memakai pohon pencari (`scripts/padan.gd`): 83 jadi 23 mikrodetik per bingkai, satu pencarian biasa tiap bingkai
- [x] HUD dan peta kecil Jelajah hanya menggambar yang berubah
- [x] Tombol dan tulisan menu dibesarkan, ada batas terkecil huruf (`UI.huruf_min`)
- [x] Siku kiper saat mendarat (`_luwes_kiper`, `_engsel`, `_di_atas_lantai` di `scripts/raih.gd`): sentakan di atas 20 derajat turun dari 169 jadi 41 dalam 16 laga, jangkauan tangan tetap (`tests/terbang`)
- [x] Tombol laga memudar saat menutupi pemain, petunjuk tombol di laga pertama
- [x] Kirim laporan (tipe HP dan fps, atas persetujuan pemain); dibaca di panel, tab "Laporan HP"
- [x] Cungkilan dari dekat (6 m) tidak lagi kena mistar: hambatan udara ikut dihitung di `match.gd`. Bug ini ada sejak 1.3.0 (`tests/stik`)
- [x] Bayangan pemain sore hari satu bentuk utuh (`shaders/bayang_utuh.gdshader`), tanpa garis sambungan dan segitiga hitam, 0,17 jadi 0,11 ms di Jelajah

- [ ] Sisa kecil: `tests/foto.tscn` (skrip foto, bukan tes) masih memanggil `start_match` cara lama dan tertahan di lorong pemain; hentakan kaki di `langkah` 25-36 derajat masih sama dengan 1.3.0
- [x] Uji pasang APK 1.3.1 (run 53002711966): Android 11, 12, 14, 15, 16 terpasang bersih dan bisa menimpa 1.0.2. Android 7, 9, 10, 13 tidak bisa dipastikan di HP tiruan (tiruannya tidak menjalankan ARM; yang 7 dan 9 macet sampai batas waktu), jadi hanya tanda tangannya yang dicocokkan dengan 1.3.0: sama. Perlu dicoba di HP asli

## Rencana: repo ini jadi privat (pemilik, 1 Jan 2027, belum dikerjakan)

Jangan diprivat sebelum unduhan dipindah. Yang bergantung pada repo publik:

- [ ] Semua tombol unduh web dan `versiTerbaru` (`web/server/unduhan.js`, `web/server/index.js`, `web/utama.js`, `web/index.html`) mengambil dari GitHub Releases repo ini. Usulan: satu repo publik kecil khusus unduhan
- [ ] Tautan kredit aset di web menuju `CREDITS.md` di sini, padahal lisensi CC BY dan chalidade mewajibkan kreditnya terlihat
- [ ] Artefak Actions sudah lebih dari 7 GB, batas akun gratis untuk repo privat 500 MB; satu AAB saja 338 MB. Hapus yang lama dan perpendek masa simpannya
- [ ] Menit Actions tidak lagi tanpa batas (macOS paling mahal, jadi iOS dan video iOS jarang dijalankan)
- [ ] Cek sambungan Altare dan Cloudflare ke GitHub sesudah diprivat
- Kunci lama `android/debug.keystore` tetap dianggap bocor walau repo diprivat

## Google Play (game pertama pemilik di Play Console)

Keadaan 1 Jan 2027:
- [x] Nama lama `com.ihsanbil.futsalkampung` terdaftar, kunci FA:53 dan CA:55 terverifikasi (dikerjakan pemilik)
- [x] Aplikasi `com.haqstudio.futsal27` dibuat, kunci dari Google. Secret `PLAY_KUNCI` terpasang dan bekerja
- [x] Halaman toko: teks, ikon, gambar fitur, dan 7 foto tersimpan lewat `tools/play/kelola.py`
- [x] Versi 1.3.1 (42) jadi draf di uji tertutup (`alpha`)
- [x] Pemilik: App content, kategori, negara uji, dan akun peninjau diisi. 16 perubahan termasuk uji tertutup 1.3.1 dikirim untuk ditinjau Google 1 Jan 2027. Selama ditinjau JANGAN menyimpan apa pun ke Play Console
- [x] Web: pengumuman open beta, halaman `/beta/` (cara ikut, syarat dan ketentuan), tombol di beranda. Kabarnya `KABAR_BETA` di `web/server/unduhan.js`; isi null kalau betanya selesai
- [x] Email ajakan ke pemain terdaftar: server `server-online/src/surat.js`, panel tab Game, halaman `/berhenti/`, kebijakan privasi. Diuji lokal, belum ada email yang dikirim
- [x] Kode server itu masuk `main` 1 Jan 2027 atas izin pemilik
- [x] Pemilik redeploy Altare 1 Jan 2027; kode baru terbukti jalan (`/v1/kabar/berhenti` menjawab `tautan_tidak_dikenal`)
- [x] Grup Telegram komunitas di web: bawah kolom saran, kaki halaman, `/beta/`, dan teks awal email. Alamatnya diganti dari panel (Halaman, Kaki), kecuali di `/beta/` yang ditulis langsung di `web/beta/index.html`
- [x] Panel admin dan panel email jadi satu: tab Email (Masuk, Terkirim, Sampah, Ke semua pemain) untuk baca, balas, tulis, cari, hapus. Jalurnya panel, Worker, server game (`server-online/src/kotak.js`), lalu Cloud Mail dengan akun yang sudah ada di Altare. Surat kode pemain tidak ditampilkan, isi email tidak bisa menjalankan skrip, gambar pelacak ditahan
- [x] Panel admin ditata ulang jadi panel kerja biasa, tidak lagi memakai gaya webnya (permintaan pemilik 1 Jan): menu samping bernama, di HP jadi tombol menu, kartu putih, tabel, dan tab Server game dibagi empat bagian. Pratinjau web hanya di Pengumuman, Donasi, dan Halaman
- [x] Kode server tab Email masuk main dan panel baru tayang di /admin/ (1d42153, izin pemilik 1 Jan)
- [x] Panel: tab Pemain (1 Jan 2027). Cari username atau email, lihat level, koin, tim, laga; kirim kode PIN atau verifikasi, tulis email, kirim hadiah, bisukan, keluarkan dari semua perangkat, blokir. Server: `server-online/src/pemain.js` (`/v1/admin/game/akun`)
- [x] Panel: tab Rilis. Tahap Play Store dan tautan update; halaman beta, tombol depan, dan pengumuman otomatis ikut
- [x] Panel: tombol Redeploy di tab Server game lewat deploy hook Altare (`web/server/pasang.js`). Alamat hook disimpan di server web, tidak pernah dikirim balik. Selesai atau belum dilihat dari `mulai` di `/healthz`
- [x] Panel: pintasan "Layanan lain" di Ringkasan untuk yang hanya bisa dari akun pemiliknya (Play Console, Altare, Cloudflare, GitHub, Saweria, grup penguji)
- [x] Tayang 1 Jan 2027 (main 2cea786). Server menyala ulang dengan kode baru 45 detik sesudah push, jadi Altare tampaknya memasang sendiri tiap ada kode baru di `main`; tombol Redeploy untuk menyalakan ulang atau kalau pemasangan otomatisnya dimatikan
- [ ] Redeploy tersambung: pemilik membuat deploy hook cabang `main` di Altare, menempelnya di tab Server game, lalu mencoba tombolnya (belum pernah dicoba ke Altare asli)
- [ ] Tab Email tersambung: pemilik Redeploy di Altare, lalu buka tab Email dan coba baca satu email
- [x] Tes `JAUH` di GitHub gagal sekali (53099590136) bukan karena kode server: bola memantul dari mistar, jatuh di belakang kiper, lalu dipungut lewat punggung. Betul di `match.gd` (`_di_punggung`): kiper komputer berbalik dulu. Diulang 15 kali: dulu 4 dari 2.094, sekarang 1 dari 2.078, dan yang satu itu bola melebar yang disambar ke samping. Tes tetapnya di `tests/aturan.gd`. Ikut rilis berikutnya, belum di `main`
- [ ] Pemilik: cek grup bisa langsung digabung, kirim contoh, lalu kirim ke semua dari panel
- [ ] Lolos tinjauan: minta tautan ikut uji ke pemilik, ganti langkah di `/beta/` dengan tautannya, dan tambah "Developer communications" untuk Email di Data safety
- [x] Grup penguji `futsal-27@googlegroups.com` terpasang di uji tertutup; ajakan di web dipasang sesudah drafnya lolos tinjauan
- [ ] 12 penguji atau lebih selama 14 hari berturut-turut, lalu ajukan akses produksi

Uji di HP tiruan (31 Des 2026, `tools/play/pasang.sh`): Android 12, 14, dan 16 lulus sampai masuk lapangan. API 30 dan 33 tidak bisa dipakai karena HP tiruannya tidak menjalankan ARM dengan benar.
AAB 1.3.1 untuk diunggah: hasil workflow "Bangun Google Play" 53079454538 (`com.haqstudio.futsal27`, lulus di Android 12, 14, 16). Yang 52996730004 memakai nama paket lama, JANGAN diunggah. Sejak 1 Jan 2027 versi Play memakai `com.haqstudio.futsal27` (pilihan pemilik) dengan kunci buatan Google; versi web tetap `com.ihsanbil.futsalkampung` dan sudah didaftarkan di Android developer verification (`tools/play/bukti.sh`).

Panduan, isi formulir, dan teks halaman tokonya di `docs/PLAYSTORE.md`, gambarnya di `docs/foto/play/`. Dirakit `.github/workflows/play.yml` jadi AAB.
Alat urus Play Console: `tools/play/kelola.py` dan workflow "Urus Play Console" (1 Jan 2027, sudah diuji dengan Google tiruan, secret `PLAY_KUNCI` dari pemilik sudah ada). Kata sandi akun Google tidak pernah diminta.
Versi pertama tanpa iklan dan tanpa jualan. Konsep penghasilan sesudahnya di `docs/PENGHASILAN.md` (untuk dibahas, belum disetujui).
Tahap Play Store (ditinjau, beta dibuka, sudah rilis) diganti pemilik di panel admin, tab Rilis. Kunci masuk Play dilakukan pemilik; jangan minta atau mencetak sandi.

## Audit 29 Des 2026 (versi 1.1.3)

Dikerjakan 29 Des 2026 atas izin pemilik. Yang di game baru sampai ke pemain lewat rilis berikutnya, yang di server sesudah Altare dipasang ulang.

- [x] Save awan macet sesudah lama main offline: batas kenaikan sekarang mengikuti lama waktu sejak save terakhir (`jatahSave` di `server-online/src/server.js`), dan game mengirim ulang sendiri.
- [x] Halaman kebijakan privasi: https://haqstudio.my.id/privasi/ (tayang), ditautkan dari kaki web, halaman masuk, form daftar, dan profil di game.
- [x] Kunci APK rilis: `android/tandatangan.sh` menandatangani dengan kunci lama dan kunci baru sekaligus, jadi pemain tidak perlu pasang ulang. Rahasia `KUNCI_RILIS` dan `KUNCI_RILIS_SANDI` sudah dipasang pemilik (29 Des 2026). APK wajib lewat skrip ini, jangan diekspor langsung dengan kunci rilis (lihat `docs/PENGEMBANGAN.md`).
- [x] Ranked: laga yang hanya dilaporkan satu pemain, atau ditinggal lawan, sekarang ada keputusannya.
- [x] Getar HP: izin `VIBRATE` dinyalakan.
- [x] Tombol laga dikecilkan dan dirapatkan ke pojok, berikon, pemain terlihat.
- [x] Menu satu gaya: main cepat satu ketuk, kartu netral, warna hanya untuk arti (biru pilihan, jingga tombol utama, emas hadiah). Bantuannya di `scripts/layar/dasar.gd`: `kartu_kaca`, `lambang`, `warna_arti`, `tanggal`.
- [x] Gerakan: lari mundur 1,7% jadi 0,2% waktu, badan berputar terlalu cepat 0,57% jadi 0,04%, kaki terlalu lebar 2,0% jadi 1,2% (`tests/periksa.tscn`, benih 7, 11, 23). Pemain yang berhenti tidak lagi mematung: siku menekuk, bahu dan berat badan bergerak (`lembut.gd` `_hidupkan`). Telapak pembawa bola yang berjalan pelan tidak lagi melayang 4 cm.
- [x] `undefined/`, `webmail/`, dan `server-online/` tidak ikut terbungkus di game.
- [x] Tes server `turnamen bagan` tidak lagi bergantung pada tes sebelumnya.
- [x] Build Cloudflare: pasang terakhir (23bac98) berhasil. Yang gagal sebelumnya tidak mengubah isi web; sebabnya hanya terlihat di dasbor Cloudflare.
- [ ] Pemilik: pasang ulang server di Altare, verifikasi akun Altare sebelum 8 Januari 2027.
- [ ] Pemilik: cadangan database save pemain di luar Altare, dan uji memulihkannya.
- [x] Rilis 1.1.4 (kode 34) untuk Android dan Windows, izin pemilik 29 Des 2026. `apk.yml` sekarang merakit dan menerbitkan keduanya.

## Gacha dan menu Online baru (29 Des 2026, dirilis di 1.1.5)
Pemilik: "Gacha nya jelek banget tampilannya", "Tampilan ui menu online pun jelek banget", "apakah ada duplikat menu?"
- [x] Kartu pemain memakai potret 3D dari mesin game, seragam dan logo tiap klub: `scripts/kartu_pemain.gd`, `scripts/foto_kartu.gd`, potretnya di `assets/kartu/`
- [x] Buka pack: bungkus robek, kartu terbang dan dibalik dari nilai terendah ke tertinggi, ketuk untuk melewati: `scripts/buka_kartu.gd`
- [x] Layar gacha: peluang, sisa menuju jaminan, dan koleksi (yang belum punya berupa bayangan). Ketuk kartu untuk melihat dari dekat
- [x] Diperbaiki: tombol tutup di layar hasil 1.1.4 tidak menutup hasilnya
- [x] Menu Online, Tim, dan Toko: satu kartu utama besar berfoto, pendamping, lalu petak kecil (`layar/kartu_foto.gd`, `layar/beranda.gd`). Kartu Ranked memuat piala, poin, dan sisa poin ke tingkat berikutnya
- [x] Duplikat: kartu Chat global dihapus (sudah ada di bilah bawah), ikon Komunitas beda dari Teman, koin gacha tampil sekali
- [x] Diperbaiki: kartu Akun dan kelompok menu tertinggal 22 piksel dari tempatnya sesudah animasi masuk, sampai menimpa bilah chat
- [x] Rilis 1.1.5 (kode 35) untuk Android dan Windows, izin pemilik 29 Des 2026

## Gol palsu dari bola yang sudah keluar (30 Des 2026, dirilis di 1.1.7)
Pemilik: "ketika bola melambung kebelakang, tiba tiba bolanya menggelinding dan menyentuh jaringnya, tiba tiba goal, padahal udah out".
- [x] Sebab: di tendangan gawang bola tidak diganti, kiper diberi bola yang masih di belakang jaring, dan begitu main lagi letaknya terhitung gol
- [x] Bola tendangan gawang sekarang diletakkan di depan kiper seperti bola mati lain (`match.gd` `_ambil_bola_mati`)
- [x] Gol hanya dihitung saat bola melewati garis dari dalam lapangan, di antara tiang dan di bawah mistar (`_cek_gol`, `_bola_lalu`)
- [x] Uji `tests/keluar` (60 lambungan ke belakang gawang, 12 gol sungguhan, 4 bola meleset), ikut dijalankan sebelum APK dirakit
- [x] Rilis 1.1.7 (kode 37) untuk Android dan Windows, izin pemilik 30 Des 2026
- [x] Versi di bawah 1.1.7 wajib update untuk main online (permintaan pemilik). Diatur `web/server/unduhan.js`: tiap rilis naikkan `TEST`, `CATATAN`, dan `KABAR_RILIS` (pengumuman); naikkan `WAJIB` hanya kalau versi lama harus dikunci. Isian panel dipakai kalau "Versi terbaru"-nya sudah sama atau lebih baru dari `TEST`

## Ranked SIAP dan pemain gacha masuk tim (29 Des 2026, dirilis di 1.1.6)
Pemilik: "Mode ranked GK bisa di play, harusnya pemain 1 ada tombol ready dan pemain juga sama ada ready, langsung otomatis main. Lalu ketika gacha percuma dapat pemain bagus kalo pemain dan lainnya GK masuk tim saya/inventori".
- [x] Sebab ranked macet di "Menyambung ke lawanmu": tamu masuk ruang duluan dan salamnya hilang karena tuan rumah belum tersambung. Tamu sekarang mengulang salam sampai dijawab (`mabar.gd` `_menunggu_lawan`); lawan dari antrean yang tidak jadi masuk dilepas sesudah 25 detik
- [x] Tombol SIAP di dua pemain, keadaan siap keduanya tampil, laga mulai sendiri (`layar/ranked.gd` `_lobi`, `mabar.gd` `nyatakan_siap`). Lawan yang masih memakai game 1.1.5 tidak ditunggu tombolnya
- [x] Server: tamu baru dikabari berpasangan sesudah tuan rumah tersambung, jadi game 1.1.5 pun ikut beres (`server-online/src/server.js`). Sudah di main; dipasang ulang pemilik di Altare 30 Des 2026 (server sehat, WebSocket tersambung; perilaku barunya butuh dua akun untuk dilihat)
- [x] Pemain kartu masuk Tim saya; skuad penuh (12) masuk inventori (`scripts/inventori.gd`, `layar/tim.gd` tab Pemain). Kartu lama ikut masuk. Tombol: Pilihkan terbaik, Jadikan inti, Masukkan ke cadangan, Ke inventori
- [x] Pemain kartu tidak bisa dijual (kartunya tetap milik akun, jadi koinnya akan tidak habis habis)
- [x] Uji: `tests/inventori`, `tests/ranked_lobi`, dan `tools/uji/ranked.sh [satu]` (dua game sungguhan lewat server di komputer sendiri, dari antrean sampai poin berubah)
- [x] Rilis 1.1.6 (kode 36) untuk Android dan Windows, izin pemilik 29 Des 2026

## Gacha 3D (29 Des 2026, dirilis di 1.1.6)
Pemilik, sesudah 1.1.5: "gacha masih kaku". Penyebabnya desain geraknya: bungkus digetarkan cepat, kartu digepengkan, lalu diam.
- [x] `scripts/pentas_kartu.gd`: panggung 3D kecil dengan kamera sungguhan. Semua benda digerakkan pegas, naskahnya hanya memindahkan tujuan, jadi dilewati pun tidak patah. Shader `kartu3d`, `bungkus3d`, `sinar_kartu`
- [x] `scripts/buka_kartu.gd`: bungkus terbang dari toko, disobek dengan jari (ketuk, tombol A, atau diam 2,8 detik juga bisa), strip foilnya menggulung, kartu naik dari dalam lalu berbalik. Kartu Epik dan Legenda maju ke kamera dulu
- [x] Sesudahnya kartu tetap hidup: miringkan dengan jari, dari sepuluh kartu ketuk satu untuk mendekatkan. Toko dan kartu dari dekat memakai panggung yang sama
- [x] Foto dibuka di belakang, layar toko digambar ulang sesudah ditutup, supaya adegannya tidak tersendat
- [x] Layar 4:3: sepuluh kartu tidak lagi terpotong di tepi
- [x] Suara `sobek` dan `kartu` dari `tools/bikin_suara_kartu.py`
- [x] `tests/gacha`: mengukur lompatan letak, putaran, dan ukuran tiap bingkai. Satu kartu paling lama 3,2 detik, sepuluh kartu lazim 6 detik
- [x] Rilis 1.1.6
- [ ] Pemilik mencoba kelancarannya di tablet dan laptop

## Masuk di web (29 Des 2026)
Pemilik: "harusnya bisa login di web".
- [x] Jatah baca harian Cloudflare (5 juta baris) habis, jadi panel admin, komentar, dan papan donatur mati sampai 07.00 WIB. Tiap klik unduh membaca seluruh daftar perangkat; sekarang lewat indeks (308 jadi di bawah 20 baris untuk 300 perangkat), dijaga `web/uji/unduhan.test.js`
- [x] Tombol Masuk selalu terlihat di kepala web, dulu tersembunyi di menu garis tiga sebagai "Akun". Sesudah masuk tertulis namanya
- [x] Akun belum verifikasi langsung dibawa ke isian kode; donasi tetap bisa saat server web mati
- [x] Kode server: masuk boleh pakai email (`server-online/src/server.js`)
- [x] Kode server itu masuk `main`, pemilik memasang ulang Altare 29 Des
- [x] Pemilik berhasil masuk di web pakai email 29 Des; label isian jadi "Username atau email". Di game masuk masih memakai username
- [x] Sesudah 07.00 WIB: cek `/api/kabar` 200 dan panel admin terbuka. Pulih, dicek 30 Des 2026 00.06 UTC: kabar, halaman, komentar 200, papan donatur dan sambungan langsung jalan

## Lupa PIN tidak mengirim kode (29 Des 2026)
Pemilik: "lupa kata sandi kok gk berfungsi". Di Gmail pemilik hanya ada satu surat dari game, 26 Des.
- [x] Sebab di kode: izin (token) Cloud Mail yang mati dijawab HTTP 200 dengan kode 401 di badan, jadi server tidak pernah masuk ulang dan semua surat gagal diam-diam. Sekarang masuk ulang sendiri (`server-online/src/mailer.js`)
- [x] Akun yang belum verifikasi email juga bisa memakai lupa PIN; dulu suratnya diam-diam tidak dikirim
- [x] Game dan web memberi tahu bila surat sedang mati atau harus menunggu berapa detik, dan ada tombol Kirim ulang kode di layar PIN baru
- [x] `GET /healthz` menyebut keadaan surat: `siap`, `gagal`, `belum_dipasang`
- [x] Server Altare dipasang ulang pemilik 29 Des 2026; `/healthz` menjawab `"surat":"siap"`
- [x] Terbukti di server asli: email dari game sampai ke Gmail pemilik 29 Des 17:43 UTC, pertama sejak 26 Des
- [ ] Belum bisa diukur di sini: kelancaran HP asli, dua HP beda jaringan.

## 1.1.8 (kode 38, 30 Des 2026): dirilis dengan izin pemilik
| Bagian | Berkas |
| --- | --- |
| Video gol yang dibagikan | `scripts/cuplikan.gd` menggambar rekaman ulangan satu per satu, `native/video.cpp` merakit MP4 (OpenH264 + vo-aacenc), hasil rakitan di `assets/video/`. Membangun ulang: `native/bangun.sh linux`, `windows`, `android`. Nama berkas Android wajib berawalan `lib`; di zip Windows DLL-nya harus satu folder dengan game (`apk.yml` memeriksa keduanya). Kalau pembuat videonya tidak ada, layar hanya menawarkan gambar |
| Gambar gol dan skor, menu bagikan | `scripts/bagikan.gd`, tes `tests/bagikan` (dengan layar virtual ikut membuat video; `VIDEO=1080x1920` ukuran penuh) |
| 2 lawan 2 online | server `server-online/src/regu.js`, game `mabar.gd` (`regu`, `kursi`), `match.gd` (`Rekan`, `orang_kursi`), layar `layar/mabar.gd`; tes `tools/uji/regu.sh` (jalankan sendirian) dan `server-online/test/regu.test.js` |
| Tawaran belajar main | `layar/mulai.gd` langkah 3 |
| Jaring menahan bola | `field.gd` (`static_box`) |

Kode server ikut naik ke `main`. 2 lawan 2 online baru jalan sesudah pemilik memasang ulang server di Altare.

## 1.1.9 (kode 39, 30 Des 2026): dirilis dengan izin pemilik ("Tapi build dulu")

Isi: Jelajah Kampung lengkap (cerita, peta, sepeda, kerja sampingan, pemain online), gerakan semua pemain, obrolan gaya baru, suara jaring. Kampung online butuh pemilik redeploy server di Altare.

**Berikutnya, pilihan pemilik:** wajah dan tokoh dibuat dengan Humanoit, bukan buatan sendiri ("buatanmu jelek banget"). Kodenya dibaca dari `github.com/azakhary/humanoit`; periksa `LICENSES.md`, tokoh dan tekstur bawaannya tidak ikut MIT.

## Jelajah Kampung tahap 1 (30 Des 2026, dirilis di 1.1.9)
Lengkapnya di `docs/JELAJAH.md`. Yang sudah jadi:
- Satu gang yang bisa dijalani, 10 warga dengan muka dan baju berbeda, tiga di antaranya anak-anak berbadan anak. Laga mulai di lapangan yang sama tanpa layar muat.
- Perjalanan 4 bab: 20 lawan dan 16 ujian (juggling pas irama, oper-operan, sasaran tembok, giring dikejar). Bos menunggu semua ujian lulus.
- Baju mulai dari kaos polos dan sandal, naik tiap bab. Tas punggung berisi bola, baju, dan es teh.
- Berantem dengan preman yang menghadang tiap bab, lengkap dengan darah yang bisa dimatikan.
- Isi tas dipilih lewat roda ala GTA V (`roda_tas.gd`): tahan, waktu melambat, arahkan, lepas; atau ketuk lalu sentuh. Ada enam gaya yang ditanggapi warga, juggling, ganti baju, dan minum es, semuanya dengan gerakan badan. Papan obrolan dan jeda ikut bergerak seperti pegas (permintaan pemilik: jangan kaku).
- Berkas: `scripts/jelajah.gd`, `roda_tas.gd`, `hud_jelajah.gd`, `tetangga.gd`, `warga.gd`, `kampung.gd`, `perjalanan.gd`, `ujian.gd`, `ribut.gd`, `tas.gd`. Tesnya `tests/jelajah.tscn`, bisa per bagian dengan `BAGIAN=jalan|ujian|ribut|laga`.
- Berikutnya: dicoba pemilik di tablet dan laptop, baru tahap 2.

## 1.3.0 (kode 41, 31 Des 2026): dirilis dengan izin pemilik ("Gass rilis")
Isinya: karier bebas sampai punya klub, kendaraan milik sendiri, peta awal Kampung 27, penantang dan misi tiap kecamatan, toko olahraga komplit, aset chalidade, gerak lari yang lebih menapak, dan perbaikan bug (daftar di bawah dan `docs/RILIS.md`).
Sesudah rilis pemilik perlu redeploy sekali di Altare supaya simpanan akun online yang memuat Jelajah diterima lagi.

## 1.2.0 (kode 40, 30 Des 2026): dirilis dengan izin pemilik ("Gass peta Karawang sama Humanoit, rilis 1.2 tunggu wajahnya jadi")
Isi: wajah baru, peta kecamatan asli, transportasi, bangunan dan warga kampung, Rumahku, gambar lebih ringan. Nomornya wajib tiga angka karena tautan unduh di web (`alamatApk`) memeriksanya. Unduhan peta dari dalam game sudah dicoba ke situs yang tayang.

## Kampung sungguhan: peta kecamatan dan transportasi (30 Des 2026, dirilis di 1.2.0)
Lengkapnya `docs/DAERAH.md`.
- [x] Tirtamulya (Karawang) dari peta asli, mengelilingi Gang 27; kecamatan lain dicari dan diunduh dari dalam game.
- [x] Ojol, taksi, angkot, motor pinjaman; pindah kecamatan naik angkot, bus, kereta, atau pesawat.
- [x] Sekolah, pendopo desa, puskesmas, stasiun, pom bensin, pos ronda, saung, gerobak bakso, becak, dan warganya.
- [x] Gambar kampung 2 sampai 11 kali lebih ringan (tabelnya di `docs/DAERAH.md`).
- [x] 30 paket kecamatan Karawang untuk umum di situs sendiri (`web/daerah/`, dipilih pemilik).
- [x] Humanoit untuk wajah: aturan Epic sudah disetujui pemilik, lihat bagian berikutnya.

## Wajah baru dari Humanoit (30 Des 2026, dirilis di 1.2.0)
Pemilik setuju aturan Epic dan meminta 1.2 menunggu wajah ini. Skrip dan urutannya di `tools/kepala/BACA.md`.
- [x] 20 wajah, 27 geseran dan ekspresi (nama sama dengan kepala lama), anak, orang tua, kerudung, gigi dan lidah.
- [x] 8 gaya rambut dari kartu helai, masing-masing dengan versi jauh. Sepuluh pemain: 1,80 juta segitiga, kepala lama 1,89 juta.
- [x] Tab Kredit di Atur > Bantuan memuat kalimat wajib dari Epic.
- [x] Lulus: `tes`, `jauh`, `aturan`, `legenda`, `kampung`, `mabar`, `ranked`, `regu`, juga dengan `KEPALA_LAMA=1`.
- Isi `assets/kepala/` **dilarang masuk GitHub** (aturan Epic: hanya boleh di dalam game jadi). Tanpa folder itu game memakai kepala lama.
- [x] Rakitan GitHub mendapat folder itu dari `tools/kepala/kepala.terkunci` (dipilih pemilik). Dibuka `tools/kepala/kunci.sh buka` dengan rahasia `KUNCI_RILIS`; sesudah isinya berubah jalankan `kunci.sh tutup`.
- Peta pori di shader kepala dihitung sendiri (`berpori()` di `warna.gdshaderinc`), jangan kembali ke `NORMAL_MAP`: di jaring berbentuk campuran ada titik yang kehilangan arah dan segitiganya jadi abu-abu.
- Kalau game mulai berpenghasilan, isi formulir rilis di situs Unreal dulu. Donasi tanpa imbalan di dalam game tidak dihitung.

## Urutan berikutnya
**Versi PC (Windows)**: disetujui pemilik 25 Des 2026, urutannya di `docs/RENCANA.md`. Semua yang khusus komputer ada di `scripts/pc.gd` (autoload `PC`, hanya hidup di Windows; `UJI_PC=1` menyalakannya di Linux). Tes: `tests/pc.tscn`, `tests/stik.tscn`. Alur "Coba di Windows" membukanya di Windows sungguhan (tanpa kartu grafis) dan memotretnya.

**Versi test 1.0.3** (25 Des 2026, permintaan pemilik): APK dan Windows ada di pra-rilis `v1.0.3-test`, 1.0.2 tetap yang stabil dan bertanda Latest. Diterbitkan `.github/workflows/rilis_test.yml`, yang jalan kalau `docs/RILIS_TEST.md` berubah di cabang `claude/**`. Kode versi Android tetap 21 supaya orang bisa kembali ke 1.0.2. Kalau versinya ganti, ubah juga `web/server/unduhan.js` (`TEST`) dan tautan serta ukurannya di `web/index.html`; tesnya menjaga supaya cocok. Sesudah pemilik puas: hapus akhiran `-test`, naikkan kode versi, baru ke `main`.

1. APK 1.0.2 (kode 21): dirilis ke publik dengan izin pemilik (24 Des 2026).
2. Dengarkan tanggapan pemain soal 1.0.2 (suara, karier pemain, kelancaran di HP 4 GB).
3. Ditunda: dokumen teknis grafis.

Tiap bagian yang selesai langsung dicatat di tabel ini dan dicentang di RENCANA.

## Aturan yang tidak boleh dilanggar
- Kode aplikasi tetap `com.ihsanbil.futsalkampung`, supaya progres pemain tidak hilang.
- Push ke `main` otomatis membuat rilis publik. Jangan lakukan tanpa izin jelas dari pemilik untuk versi itu.
- Jangan memakai wajah atau isi dari PES, pemain asli, atau merek asli. Tidak ada uang asli.
- Jangan memakai `instance uniform` di shader (layar hitam di sebagian HP). Android memakai OpenGL, jadi cek foto dengan OpenGL.
- Harus lancar di HP RAM 4 GB. Teks di layar pendek dan bahasanya biasa.
- Balas pemilik dalam bahasa Indonesia yang singkat.

## Cara mengetes
Perlu Godot 4.5.1. Isi `GODOT` dengan letaknya, lalu:
```
tools/uji/tes.sh jauh jaga lancar atur otak tapak mulus tangan komentar ulangan terbang
tools/uji/tes.sh aksi aturan gaya tes berdua latihan bursa pembuka padan jalan kartu legenda
tools/uji/macet.sh 1
tools/uji/mabar.sh 0      # selesai dulu, baru mabar.sh 1
R=1920x864 tools/uji/menu.sh beranda vs susunan
```

## Video cuplikan di web (31 Des 2026)
Satu menit, direkam dari versi 1.3.0. Rinciannya di "Video cuplikan di web" di `docs/RENCANA.md`.
Cara membuat ulang: rekam tiap adegan dengan `tools/film/babak.tscn` (variabel `APA`, `N`, `KE`, ditulis di kepala `babak.gd`),
lalu `python tools/film/susun.py FOLDER KELUAR.mp4`. Tanpa kartu grafis satu gambar butuh 0,1 sampai 0,4 detik.

### Gerakan pemain dirombak (30 Des, dirilis di 1.1.9)
- [x] `siklus.gd`: jalan sampai sprint memakai putaran langkah utuh yang fase kakinya sama; tidak lagi menyambung potongan dari orang berbeda. Berlaku juga di laga.
- [x] Jelajah: kaki tidak lagi menyambut bola yang tersimpan di tas (dulu membuat badan setengah jongkok dan kepala menunduk).
- [x] Jelajah: laju, belok, dan berhenti berbobot (`_laju_luwes`), badan rebah saat menikung, kepala dan bahu memimpin belokan.
- [x] Menggiring: mata bergantian ke bola dan ke depan.
- [x] Semua pemain di laga berbobot saat menikung dan mengerem (`player.gd` `CENGKERAM_ORANG`, `_condong`).
- [x] Kiper: klip geser, siap, loncat siap, terbang atas/bawah/dekat, blok lutut, tepis, tinju, tangkap, lempar, dan bangun ditulis ulang.
- [x] Tendangan, operan, umpan lambung, kontrol, rebut, tekel, dan tersandung ditulis ulang: 6 sampai 12 pose, bukan 3 sampai 7. Tembakan dan operan punya dua ragam bergantian; kontrol bola ada kaki dalam, sol, paha, dan dada menurut tinggi bola (`player.gd` `kontrol`); rebut dan tekel memakai kaki yang lebih dekat ke bola (`julur`).
- [x] Punggung, lengan, dan siku menyusul gerak panggul seperti pegas (`bake_gerakan.gd` `_lenturkan`).
- [x] Semua gerak yang ditulis sendiri 60 gambar per detik. Rekaman orang (lari, jalan) aslinya 33 per detik, disambung lengkung jadi 60 di layar.
- [x] Tayangan ulang direkam 60 kali per detik.
- [x] Lengan tidak meloncat lagi saat berhenti lari (`siklus.gd`, laju dihaluskan sampai klipnya hilang).

### Bebas jadi apa saja (ide pemilik, 30 Des; tahap 1 sampai 3 jadi 31 Des, belum dirilis)
Satu dompet dan angka Nama untuk semua peran. Rencana, keputusan pemilik, dan daftar berkasnya: `docs/KARIER-BEBAS.md`.
- [x] Tahap 1: Nama dan gaji (`hidup.gd`), laga liga berangkat dari kampung lewat Pelatih Surya (`karier_kampung.gd`).
- [x] Tahap 2: beli, coba, cat, jual, dan panggil sepeda serta motor (`etalase.gd`, `ramai.gd`), dealer Melati Motor, ngojek (`ojek.gd`), kendaraan terlihat pemain online. Tes `tests/karier_kampung`.
- [x] Tahap 3: pelatih dan asisten (`melatih.gd`, `pinggir.gd`, `papan_pinggir.gd`, `layar/melatih.gd`): teriak, ganti pemain sambil jalan, time-out, latihan pekanan, hati pemain, intai lawan, dipecat atau naik tingkat
- [x] Tahap 4: pemilik klub (`klubku.gd`, `markas.gd`, `layar/klubku.gd`): beli klub gang, karcis, sponsor, pelatih bayaran, lapangan yang berubah, naik dan turun liga
- [ ] Lanjutan: jalan kota dan mobil, klub bersama teman online

### Bug di 1.2.0 yang dibetulkan di 1.3.0
- [x] Rumahku dan kecamatan pilihan lupa sesudah game ditutup (`rumah.gd` menyimpan sendiri di perangkat).
- [x] Simpanan akun online ditolak server sejak ada Jelajah: kuncinya belum dikenal server. Butuh `server-online/` ke main lalu pemilik menekan redeploy di Altare.
- [x] Peta kecil hilang selagi naik kendaraan.
- [x] Laporan pemilik 31 Des: warga luar gang dan motornya menumpuk di tengah lapangan. Kalau mulai dari dalam gang mereka belum dapat tempat dan tertinggal di titik nol; sekarang belum hadir sampai ada tempatnya (`lalu_lintas.gd` `_tempatkan`).
- [x] Laporan pemilik 31 Des: taksi menembus motor. Mobil dan motor sekarang saling melihat: menyalip dari kanan kalau lega, mengikuti kalau tidak (`lalu_lintas.gd` `berbagi`, ujiannya `tests/tumpangan` `_salip`).
- [x] Garis cokelat di cakrawala: gambar langit disambung halus ke tanah (`tools/langit_kaki.py`).
- [x] Permintaan pemilik 31 Des: peta awal buatan sendiri (Kampung 27, `tools/daerah/rancang.py`), kecamatan asli jadi tambahan yang membawa enam penantang futsal, misi, dan final kecamatan (`tantangan.gd`, `cerita_daerah.gd`, `docs/DAERAH.md`).
- [x] Laporan pemilik 31 Des: rumah menghalangi jalan (`tools/daerah/minggir.py`, paket baru sudah di web), jalan tidak sesuai peta (petanya sekarang utara di atas), dan tombol TURUN.
- [x] Bola di kiper sendiri: kawan menyebar mencari ruang, tidak lagi berkerumun di depannya (`otak.gd` `_keluar_dari_kiper`)

- [x] Ojol yang habis berputar arah lalu berhadapan dengan taksi: dua-duanya menunggu selamanya. Motornya sekarang menyelip ke lajurnya sendiri sesudah 1,2 detik (`tetangga.gd` `BUNTU`, ujiannya `tests/tumpangan` `_berhadapan`).
- [x] Mutu Ringan: orang di belakang kamera tetap digambar penuh (pelatih yang berdiri di belakang pemain saja 63 ribu segitiga). Sekarang tidak digambar (`_cek_tampak` di `jelajah.gd` dan `match.gd`), dan di tayangan ulang semuanya tampak lagi (`tests/ulangan`). Gang utama 448 jadi 367 ribu segitiga; sasaran 280 ribu belum tercapai, yang terbesar sekarang bangunan kampung (112 ribu). Meringankan badan jauh dengan memangkas separuh sudah dicoba dan DIBATALKAN: kaus dan celana jadi bolong.

### Aset NVIDIA SimReady (usul pemilik, 30 Des, dirilis di 1.1.9)
- [x] Lisensi CC BY 4.0, boleh dipakai asal disebut (`CREDITS.md`, `assets/LISENSI-SimReady.txt`). Ukuran aslinya sekitar 107 GB, 3.285 barang; 95 yang cocok dipilih.
- [x] Diringankan `tools/aset_simready.py`. Anyaman dan radio yang tetap berat (70 sampai 250 ribu segitiga) diganti bentuk sederhana dengan rincian dipanggang ke tekstur oleh `tools/aset_panggang.py` (300 sampai 1.900 segitiga). Semuanya 94 barang, 30 MB. Barang bermerek dibuat polos (`barang.gd` `POLOS`).
- [x] Beban gambar kampung dipotong lebih dari separuh (613 ribu jadi 280 ribu segitiga di gang utama, mutu Ringan). Badan warga dijahit sekali di `tools/bake_warga.gd` lengkap dengan versi jauhnya (316 ribu jadi 65 ribu), barang berkeping banyak diberi versi jauh saat diimpor oleh `tools/impor_barang.gd` (102 ribu jadi 21 ribu), padi jauh cukup dua lembar.
- [x] Dipasang di teras rumah, warung, pasar, toko, bengkel, pos ronda, sekolah, balai, musholla, kebun, dan pinggir jalan (`barang.gd`), juga di pinggir lapangan GOR dan arena.
- [ ] Dicoba di HP RAM 4 GB dan tablet pemilik: lancar dan memorinya cukup.

### Layar obrolan dan jeda Jelajah (30 Des, dirilis di 1.1.9)

Pemilik: empat tombol kotak "Sapa, Ajak tanding, Berteman, Tutup" jelek dan terasa AI slop; maunya seperti Genshin Impact, dan ikon wajib dipakai.

- [x] `scripts/obrolan.gd`: nama emas dan ucapan di tengah bawah tanpa kotak, pilihan berupa kapsul berikon di kanan, dunia tetap terlihat penuh. Dipakai semua obrolan: warga, cerita, misi gagal, pemain online.
- [x] Cerita lurus cukup diketuk di mana saja; "Lewati" kecil di kiri atas. Keyboard: F/Enter, panah atau W/S, angka 1 sampai 9, Tab melewati. Stik: A, dan Y melewati.
- [x] Tombol mengobrol jadi kapsul bertuliskan nama orangnya. Tujuan misi dan ajakan berwarna emas.
- [x] `scripts/jeda_jelajah.gd`: layar jeda dengan bahasa gambar yang sama, enam bab sebagai jalan dari atas ke bawah.
- Pilihan baru wajib diberi ikon di `obrolan.gd` `IKON`; `tests/jelajah.gd` memeriksanya.

### Toko olahraga komplit (31 Des, belum dirilis)

- [x] `scripts/toko.gd` `BARANG`: sepatu 40 (10 bentuk), baju 13, celana 8, kaus kaki 8, topi 12, sarung tangan 5, aksesori 3, tas 8, bola 11, jejak 6, perayaan gol 4. Semua rancangan sendiri, tanpa merek asli.
- [x] `busana()` memakaikan barang ke satu pemain untuk Jelajah dan layar toko tanpa mengubah timnya; `jadi_seragam()` menjadikannya seragam tim. Baju cerita tetap bisa dipilih lagi dari tas (`pakai.ganti`).
- [x] `scripts/toko_olahraga.gd`: toko Ko Hendra. Dunianya tidak dijeda, pemain diputar dengan geseran, kamera mendekat ke bagian badan yang sedang dilihat.
- [x] Sepuluh bentuk sepatu rancangan sendiri: Klasik, Rajut, Kilat, Kanvas, Kanvas tinggi, Lari, Basket, Selop, Kawung, Skate. Dibuat `tools/bikin_sepatu.py` (lidah, tali, jahitan, sol, tiga kerapatan) ke `assets/sepatu.glb` dan `assets/pemain/sepatu_isi.png` + `sepatu_lekuk.png`; digambar `shaders/sepatu.gdshader`. Bentuk, corak, dan sol disimpan di `tampil` lewat `Rupa.ciri_sepatu`, tanpa mengubah kiriman Mabar dan kampung online. Sesudah mengubah bentuk: jalankan `bikin_sepatu.py`, `--import`, `bake_jauh.tscn`, `bake_toko.tscn`, `--import`.
- [x] Diperbaiki: ujung celana tertarik angin sampai paha menembusnya waktu lari (tampak sobek). Kain sekarang hanya boleh menjauh dari paha (`ayun_celana` di `shaders/kain.gdshaderinc`)
- [x] Diperbaiki: di gang, trotoar, dan teras toko telapak semua orang tenggelam 2 sampai 5 cm dan bayangannya hilang. Tinggi lantai kampung dibaca `tools/bake_tanah.gd` ke `assets/kampung/tinggi.res`; orang, bola, ayam, sepeda, dan motor berdiri di atasnya (`medan.gd`). Jalankan lagi alatnya kalau lantai di `desa.gd` atau `kampung.gd` diubah
- [x] Corak kain baru di `shaders/kain.gdshaderinc` (kawung, mega mendung, catur, api, bintang, garis halus) dan enam corak sepatu; terbuka di layar tim sesudah barangnya dibeli.
- [x] Topi dijahit dari ukuran kepala yang sebenarnya (`scripts/topi.gd`), jadi pas dan tidak tembus.
- [x] Gambar rak dipotret dari benda 3D yang sama: `tools/bake_toko.tscn` ke `assets/toko/rak.png`. **Jalankan lagi setiap menambah barang**; `tests/belanja.gd` menolak kalau gambarnya tidak cocok.

### 16 alat 3D usulan pemilik (30 Des, sebagian sudah dicoba)

- **Dipakai:** Asia 3D Assets (rumah, ruko, masjid, joglo, pos ronda, saung, pom, angkot, bus, bebek, becak, gerobak, helm) dan peta Overture sebagai ganti Blosm, karena datanya bisa dipaketkan per kecamatan.
- **Dicoba, tidak dipakai:** Mesh2Motion. Lisensinya bagus (CC0), tetapi anjingnya bergaya kartun, tidak cocok dengan kampung yang realistis (baru dilihat dari foto diam; kuda dan burungnya belum dicoba).
- **Dipakai juga:** Humanoit untuk kepala semua orang (lihat "Wajah baru").
- **Belum dicoba:** Material Maker, Infinigen, Kimodo.
- **Sudah dipakai sumbernya:** MPFB2 satu keluarga dengan MakeHuman, asal badan semua pemain (CREDITS.md). Blender MCP tidak perlu, Blender sudah dijalankan langsung lewat Python.
- **Mungkin:** Infinigen untuk tanaman dan batu, tetapi hasilnya sangat berat dan harus diringankan dulu.
- **Tidak bisa di mesin kerja ini:** TRELLIS.2 (kartu NVIDIA 24 GB). TripoSG, PartCrafter, Dream Textures juga model AI yang butuh kartu grafis; syaratnya belum diperiksa.
- **Bukan untuk Godot:** Filament, MoonRay, Three Geospatial. Itu mesin gambar lain; idenya (jalan basah, awan, senja) dibuat dengan shader sendiri.
- **Tidak perlu:** ArmorPaint (dilukis tangan).
- **Humanoit dan Kimodo (pemilik suka, mau untuk wajah):** Kimodo hanya membuat gerakan badan dari tulisan, 30 fps, bukan wajah. Modelnya kecil (282 juta parameter) dan NVIDIA menyebutnya siap pakai komersial; dibuat untuk kartu NVIDIA, tanpa kartu grafis belum diketahui bisa atau tidak. Humanoit memang membuat wajah, rambut, dan baju dengan geseran di browser, kodenya MIT, tetapi tokoh dan tekstur bawaannya tidak ikut MIT dan rambut dari fotonya hanya untuk riset non-komersial. Pemilik tetap memilih Humanoit untuk wajah. Kimodo belum dicoba: petunjuknya meminta sekitar 17 GB memori kartu NVIDIA (sebagian bisa dipindah ke prosesor), sedangkan mesin kerja ini tanpa kartu grafis.
- **Suasana dari video pemilik:** percobaan senja sudah difoto dan bagus. Matahari (-11, 72) `ff9d52` 3,0; isi `b48cc0` 0,34; kabut `e79a78` 14 sampai 150 m; ambien `a890b4` 0,62; saturasi 1,04; langit dari `tools/langit_senja.py`. Belum: bayangan sederhana (`Bayang`) harus ikut arah matahari, jalan basah, lampu malam, pergantian waktu.
- Periksa lisensi tiap aset sebelum dipasang, dan catat di CREDITS.md.

### Cerita Jelajah Kampung (30 Des, dirilis di 1.1.9)
- [x] 6 bab, 30 misi cerita, 30 lawan (`cerita.gd`, `perjalanan.gd`). Laga ke-n terbuka sesudah cerita ke-n. Bab Kota main di GOR, bab Nasional di arena.
- [x] Mesin misi (`misi.gd`): temui, tanya, antar berwaktu, pungut, tangkap ayam, balap sepeda, ikuti diam-diam, kejar, kawal, tembak sasaran, juggling, oper, berantem, keliling, adegan dengan pilihan. Gagal mengulang dari langkah itu, bukan dari awal.
- [x] Kerja sampingan 6 macam yang tingkatnya naik terus, 27 kartu emas, dan tumpangan angkot sesudah misi Angkot Mogok.
- [x] `tests/misi.gd`: robot menamatkan semua misi dan kerja sampingan lewat stik.
- [x] Sepeda tidak tersangkut lagi di tembok: setangnya mengikuti arah tembok, dan mundur sedikit kalau terhenti.
- [x] Ketemu pemain online di kampung (`server-online/src/kampung.js`, `kampung_online.gd`, `orang_online.gd`): sampai 16 orang per kampung, terlihat berjalan, bersepeda, membawa bola, dan bergaya; menyapa dengan kalimat siap pakai, berteman, dan mengajak tanding 1 lawan 1. Yang saling blokir tidak saling terlihat. Diuji `tools/uji/kampung.sh`.
- [ ] Server online diperbarui di Altare (kode server masuk main dulu, butuh izin pemilik, lalu pemilik menekan redeploy). Sebelum itu kampung online belum tersambung, sisanya tetap jalan.
- [x] Tombol ala GTA V: stik (A lari, Y bicara dan naik, X/B/R2 bola dan pukul, L1 tas, L2 tangkis, R3 kamera), papan ketik dan tetikus (tetikus melihat sekitar, klik bola, F bicara, Shift lari, Tab tas, M peta), dan letak tombol layar bisa digeser dari menu jeda.
