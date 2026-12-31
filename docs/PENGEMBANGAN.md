# Pengembangan

Dibuat dengan Godot 4.5.1. Buka `project.godot` lalu jalankan.

## Cara kerja gerakan

Berjalan, berlari, mengerem, belok, dan bertahan tidak memakai satu siklus lari. `scripts/padan.gd` mencari bingkai
yang paling cocok di satu klip panjang ("bebas", 15.530 bingkai rekaman CMU termasuk cerminannya), beberapa kali tiap detik.
Di atasnya: `lembut.gd` (peralihan, telapak terkunci, kaki dituntun ke bola), `lirik.gd` (kepala), `raih.gd` (lengan).
Jalan dan lari yang sudah ajek tidak dicari di rekaman bebas: `scripts/siklus.gd` memutar empat klip berulang (jalan, joging, lari, sprint)
yang fase kakinya sama dan dicampur menurut laju. Rekaman bebas dipakai untuk mulai, berhenti, dan putar balik. Perpindahannya di fase kaki yang sama.
Di Jelajah Kampung semua orang memakai `pakai_luwes()` di `player.gd`: laju dan belokannya punya berat (`_laju_luwes`), badan rebah ke dalam tikungan.
Mengganti rekaman: `tools/ambil_gerak.py cmu.h5 tools/gerak_bebas.bin`, lalu bake ulang.
Melihat hasilnya: `KAMERA=ikut|rute|giring|sarung POLOS=1` dengan `tests/film.tscn`.


1. `tools/bake_gerakan.gd` membuat semua klip dari pose IK dan menyimpannya di `assets/gerakan.res`.
   Ubah pose di sana, lalu jalankan `godot --headless --path . -s tools/bake_gerakan.gd`.
   Menghitung sebagian saja: `TAMBAH=nama,nama` hanya klip itu, `TAMBAH=kunci` semua klip yang ditulis sendiri (sekitar 3 detik), `TAMBAH=bebas` hanya rekaman gerak bebas, `TAMBAH=1` hanya klip Jelajah.
   Saat kena bola pada klip menendang harus tetap: tembak 0,13, oper 0,10, lambung 0,12 detik (`TUMPU` di `player.gd`, `AYUN` di `match.gd`).
2. `scripts/player.gd` mencampur klip langkah menurut kecepatan terhadap arah badan, jadi pemain bisa
   mundur dan bergeser sambil menghadap bola.
3. `scripts/lembut.gd` meneruskan momentum badan saat klip berganti dan mengunci telapak di lantai.
4. `scripts/lirik.gd` membuat kepala dan bahu mengikuti bola.

Memeriksa hasilnya:

| Perintah | Isi |
| --- | --- |
| `godot --headless --fixed-fps 60 --path . res://tests/mulus.tscn` | Angka sentakan pose dan selip telapak selama laga |
| `BENIH=11 DETIK=60 godot --headless --fixed-fps 60 --path . res://tests/periksa.tscn` | Mencari gerakan aneh di laga: tembus, melayang, kangkang, putar, mundur, puntir paha, telapak tersentak. `STIK=1` mengukur pemain yang dipegang stik, `FOTO="12.5:3" KE=/tmp/nama` memotretnya (perlu layar) |
| `godot --headless --fixed-fps 60 --path . res://tests/tapak.tscn` | Selip telapak pada laju tetap |
| `KLIP=lari,tembak SISI=samping FOTO_DIR=/folder godot --path . res://tests/klip.tscn` | Deret pose tiap klip |
| `KAMERA=dekat DETIK=10 godot --write-movie a.avi --fixed-fps 60 --path . res://tests/film.tscn` | Video laga |

Memeriksa laganya:

| Perintah | Isi |
| --- | --- |
| `godot --headless --fixed-fps 60 --path . res://tests/tes.tscn` | Semua layar, karier, adu penalti, latihan |
| `godot --headless --fixed-fps 60 --path . res://tests/gaya.tscn` | 29 gocekan, juggling, salto, dan sudut leher semua gerakan |
| `godot --headless --fixed-fps 60 --path . res://tests/aksi.tscn` | Operan gaya, adu bahu, potong operan, dan selebrasi |
| `godot --headless --path . res://tests/lancar.tscn` | Pengatur kelancaran, dengan meniru HP lemah |
| `godot --headless --path . res://tests/audit_tiktok.tscn` | Bug TikTok: panggung menu HP lemah, foto wajah satu per satu, badan tidak hilang tinggal rambut |
| `godot --headless --fixed-fps 60 --path . res://tests/powerplay.tscn` | Kiper powerplay: tombol, titik dukung, pengaman bola hilang, AI tertinggal |
| `godot --headless --path . res://tests/audit_lanjut.tscn` | POWER tamu dan stik, menu HP lemah tanpa MSAA |
| `godot --headless --path . res://tests/rapi.tscn` | Ikon tab unik, grafis menu ikut mutu, huruf besar, Kurangi gerak |
| `FOTO_DIR=/folder godot --path . res://tests/gacha.tscn` | Gacha Kartu Pahlawan: potret tiap kartu, peluang, jaminan, koleksi, buka 1 dan 10, melewati animasi, tutup hasil, tab Komunitas aman anak |
| `godot --headless --path . res://tests/tangan.tscn` | Jari tidak meloncat atau menekuk berlebihan |
| `godot --headless --fixed-fps 60 --path . res://tests/ulangan.tscn` | Tayangan ulang gol, selebrasi pilihan, nilai pemain |
| `godot --headless --fixed-fps 60 --path . res://tests/komentar.tscn` | Rekaman komentator, dan kalimat apa yang keluar di tiap keadaan |
| `godot --headless --fixed-fps 60 --path . res://tests/suara.tscn` | Suara tiap kejadian, musik, dan volumenya |
| `godot --headless --fixed-fps 60 --path . res://tests/atur.tscn` | Mengetik nama, menata tombol, dan stik sungguhan |
| `godot --headless --fixed-fps 60 --path . res://tests/aturan.tscn` | Rebut, sapu, pelanggaran, gocek, geledek, kiper |
| `godot --headless --fixed-fps 60 --path . res://tests/jurus.tscn` | Jurus tombol JURUS: Sodok Lewat (ketuk) dan Congkel Putar (tahan), jeda dan napas anti spam, bola lepas pada timing buruk, pemain kedua dan protokol mabar versi 9 |
| `godot --headless --fixed-fps 60 --path . res://tests/kartu.tscn` | Kartu kuning, kuning kedua, merah, main empat orang, dan masuk lagi |
| `godot --headless --fixed-fps 60 --path . res://tests/legenda.tscn` | Karier pemain: jadwal, 22 musim, tawaran, simpanan, dan laga yang hanya mengendalikan satu orang |
| `BAGIAN=ujian godot --headless --fixed-fps 60 --path . res://tests/jelajah.tscn` | Jelajah Kampung; bagiannya `jalan`, `ujian`, `ribut`, `laga`, `sepeda`, `tombol`, atau kosong untuk semuanya |
| `BAGIAN=2 godot --headless --fixed-fps 60 --path . res://tests/misi.tscn` | Misi cerita bab 3 dimainkan robot sampai tamat; `0` sampai `5`, `kerja`, `alur`; `NOMOR=1` satu misi |
| `GODOT=/path/godot tools/uji/kampung.sh` | Dua pemain bertemu di kampung online: gerak mulus, sepeda, bola, sapaan, ajakan tanding, pulang lagi |
| `... res://tests/latihan.tscn`, `bursa.tscn`, `jalan.tscn`, `berdua.tscn`, `otak.tscn` | Latihan; transfer dan toko; Perjalanan; dua orang satu layar; otak pemain dan formasi |
| `ROBOT=wajar TINGKAT=3 LAGA=4 godot --headless --fixed-fps 60 --path . res://tests/ukur_laga.tscn` | Statistik laga; robot: wajar, gocek, curang, serbu, sapu, diam, kosong untuk komputer lawan komputer |
| `MODE=penalti godot --headless --fixed-fps 60 --path . res://tests/ukur_tembak.tscn` | Berapa tembakan masuk per arah dan tenaga |
| `MOMEN=bebas,penalti,gocek FOTO_DIR=/folder godot --path . res://tests/momen.tscn` | Foto momen tertentu |

Badan warga (celana panjang, rok, kerudung) dijahit oleh `tools/bake_warga.tscn` ke `assets/warga.res`; jalankan lagi kalau `pemain.glb`, `perlengkapan.glb`, atau jahitan di `warga.gd` berubah. Barang baru di `assets/barang/` harus memakai `tools/impor_barang.gd` sebagai skrip impornya supaya punya versi jauh.

Gambar barang toko dipotret oleh `tools/bake_toko.tscn` (perlu layar, misalnya `xvfb-run`). Foto penonton dibuat oleh `tools/foto_warga.gd`. Potret kartu gacha dibuat oleh `tools/foto_kartu.tscn` (`DAFTAR=kartu.json KE=/folder`, isinya `isi` dari `gachaBawaan()` di `server-online`), bungkusnya oleh `tools/bungkus_kartu.py`; kartu baru dari admin yang belum punya potret difoto sendiri di perangkat. Ikon dibuat oleh `tools/bikin_ikon.py`, corak bola oleh `tools/bikin_bola.py`. Suara dirakit oleh `tools/bikin_suara.py` dan `tools/bikin_musik.py`, kalimat komentator kedua oleh `tools/komentar/rekam.py` dari `naskah.py`. Model pemain dibangun `tools/bikin_pemain.py`; lipatan kainnya dari `tools/kain_sim.py` (perlu `numba`), dijalankan lagi kalau bentuk kaus atau celana berubah; helai rambutnya dari `tools/rambut.py`, lalu `tools/bake_jauh.tscn`.

## Membangun APK

Setiap push ke `main` menjalankan GitHub Actions: Godot dipasang, tes pertandingan tanpa layar dijalankan,
lalu APK dibuat. Kalau `config/version` di `project.godot` naik, rilis baru terbit dengan catatan dari `docs/RILIS.md`. APK di Releases ditandatangani dengan `android/debug.keystore`; versi Play Store memakai kunci terpisah.

**Kunci rilis.** `android/debug.keystore` terbuka untuk umum, jadi `android/tandatangan.sh` menambahkan kunci pribadi lewat rotasi kunci Android: Android 9 ke atas mengenali kunci baru, Android 7 dan 8 tetap memakai yang lama, dan pemasangan lama bisa ditimpa. Alur APK membaca dua rahasia GitHub Actions: `KUNCI_RILIS` (isi berkas `.p12` dalam base64) dan `KUNCI_RILIS_SANDI`. Tanpa keduanya rakitan sengaja gagal. Jangan mengekspor langsung dengan kunci rilis tanpa skrip itu: tanpa bukti pindah kunci, pemain lama tidak bisa menimpa versinya. Berkas kuncinya disimpan pemilik, jangan pernah dimasukkan ke repo; kalau hilang, pemain Android 9 ke atas harus pasang ulang.

## Patokan ikon antarmuka

Keputusan IHSAN 26 Desember 2026: biasakan pakai ikon. Aksi memakai ikon yang konsisten dengan gaya game, teks hanya label yang memang perlu dibaca. Tombol kecil teks polos melayang dilarang. Tombol besar utama boleh ikon plus teks, aksi yang sudah jelas dari gambarnya boleh ikon saja dengan keterangan singkat, aksi yang bisa membingungkan ikon plus label pendek. Pilihan murni seperti nama tim, tingkat, dan angka tidak diberi ikon karena teksnya sendiri isinya.

Ikon digambar dengan kode di `scripts/icons.gd`, satu gaya garis dan bidang, jangan ambil ikon berhak cipta dari internet. Pemetaan teks aksi ke ikon satu tempat di `UI.ikon_untuk` pada `scripts/ui.gd`, dipakai `UI.button`, tombol utama, dan tab, supaya semua layar seragam. Ukuran sentuh tetap besar, ikon tidak gepeng dan tidak terpotong, keadaan tertekan dan mati harus terlihat beda.

Platform pemain juga ditandai ikon: PC dan HP kecil di samping username di chat global, chat teman, daftar teman, kartu undangan, dan ruang. Platform melekat pada sesi akun di server, bukan klaim klien.

## Catatan bahan konten

Video cara membelokkan bola saat shooting, permintaan pemain @andra.alf_ di Threads yang dijawab IHSAN akan dibuatkan videonya, adalah bahan konten chat sosmed @haqstudioid. Bukan pekerjaan kode game, cukup dicatat di sini supaya tidak hilang.
