# Rencana Besar Futsal 27: Card Pahlawan, Klub Universitas, Komunitas, Ranked 5 lawan 5

Dokumen rencana matang sebelum eksekusi, disusun 28 Desember 2026 atas
perintah IHSAN: plan sematang mungkin baru eksekusi, gunakan semua skill
relevan semaksimal mungkin. Pembaruan 28 Desember 2026 malam: IHSAN memberi lampu hijau eksekusi tanpa 5 lawan 5. Card pahlawan, klub universitas fiktif, dan komunitas tahap aman dieksekusi. Bagian 5 lawan 5 tidak dikerjakan atas keputusan IHSAN karena biaya server.

Skill yang dipakai menyusun rencana ini: UI UX Pro Max dan frontend design
untuk arah tampilan card, klub, dan lobi; audit anti design slop dan no AI
design slop untuk pagar kualitas visual; better UI untuk detail interaksi;
code review dan security defensif untuk audit arsitektur dan ancaman;
diagnosing bugs untuk membaca akar batas performa dan netcode sekarang.

## 1. Visi dalam satu kalimat

Futsal 27 naik kelas dari game futsal 1 lawan 1 menjadi game futsal
komunitas: pemain mengumpulkan card legenda terinspirasi pahlawan dunia,
bergabung ke klub universitas fiktif, membentuk komunitas dan regu, lalu
bertanding Ranked 5 lawan 5 dengan satu orang mengendalikan satu pemain,
seperti rasa Mobile Legends tetapi tetap futsal.

## 2. Keadaan nyata sekarang, hasil audit arsitektur

Fakta dari repo dan server produksi per 28 Desember 2026, bukan janji:

- Klien Godot 4, rilis resmi 1.1.2 Android dan PC Windows. Perbaikan
  sesudahnya, termasuk optimasi RAM 4 GB, kiper powerplay, audit bug
  TikTok, dan gacha card, sudah terpush ke branch
  muse/perbaikan-kritik-tester dan belum build rilis.
- Gacha sekarang Kartu Arena: pool server 20 card pemain fiktif rating 62
  sampai 94, posisi GK, FIXO, ALA, PIVO, negara dan klub karangan, enam
  statistik, peluang 60, 28, 9, 3 persen, pity Epik atau Legenda putaran
  ke 25, duplikat kembali koin, koin hanya hasil main, GM 999999 hanya
  akun IHSAN. Card koleksi saja, tidak mengubah kekuatan laga.
- Server online satu proses Node.js di Altare Always Free Singapore,
  RAM 4 GiB, Postgres 1 GB. Akun email asli terverifikasi, PIN hash,
  save awan berversi, teman, blokir, lapor, chat global dan chat ruang
  tersaring server, aturan chat persetujuan sekali per akun, bisu
  bertahap.
- Laga online sekarang 2 pemain: ruang kode enam digit, antre
  Seru-seruan lintas platform, antre Ranked terpisah PC dan mobile.
  Server hanya perantara: tuan rumah menghitung laga di perangkatnya,
  mengirim potret biner sekitar 201 bait, tamu mengirim input. Batas
  biner 1024 bait, batas laju WebSocket 90 pesan per detik per koneksi.
- Ruang, antrean, undangan, dan laporan hasil hidup di memori satu
  proses. Restart server memutus ruang berjalan. Akun dan save aman di
  Postgres. Server belum bisa diskalakan jadi banyak proses tanpa
  memindahkan ruang ke penyimpanan bersama.
- Hasil Ranked dipercaya dari laporan dua pemain yang harus cocok,
  putus sesudah laga mulai berarti kalah, anti win trading lawan sama
  maksimal 3 laga berpoin per 24 jam. Belum ada simulasi server, jadi
  tuan rumah yang curang secara teknis masih mungkin mengubah laga.
- Skema Postgres sekarang: accounts, sessions, saves, friendships,
  blocks, reports, ranked_points, dan feature_rows generik JSONB untuk
  riwayat, hadiah, misi, turnamen, musim, gacha. Belum ada tabel klub,
  komunitas, regu, lobi 5 orang, atau peringkat regu.
- Yang belum terbukti: laga dua HP jaringan berbeda, vonis HP lemah asli
  sesudah optimasi, force close Redmi Note 14 5G sembuh. Ini fondasi
  yang wajib beres sebelum fitur besar ditumpuk.

Kesimpulan audit: fondasi akun, chat aman, teman, dan Ranked 1 lawan 1
sudah ada. Lompatan ke komunitas dan 5 lawan 5 bukan sekadar tambah
menu, melainkan tiga pekerjaan besar: konten card dan klub yang aman
secara hukum, sistem sosial komunitas yang aman untuk anak, dan netcode
baru 10 pemain yang adil. Urutannya tidak boleh dibalik.

## 3. Prinsip yang tidak boleh dilanggar

- Semua perangkat harus bisa main, grafis menyesuaikan perangkat.
  HP RAM 4 GB tidak lag, optimasi tidak merusak jadi glitch, animasi
  pemain smooth per bingkai layar.
- Anak aman: email asli terverifikasi, tanpa chat pribadi orang asing,
  chat tersaring server, lapor dan blokir selalu ada, tanpa nama asli,
  nomor HP, atau tanggal lahir.
- Koin gacha hanya hasil main, anak tidak pernah membayar, tanpa iklan
  ke anak. Card tidak menjual kekuatan laga.
- Ranked PC dan mobile tidak dipertemukan karena tidak adil.
- Satu pintu masuk per fitur, menu duplikat dihapus, ikon untuk aksi,
  tampilan rapi dan bagus, tidak asal jadi, tidak kaku.
- Diam bukan persetujuan. Build dan rilis keputusan IHSAN. Vonis akhir
  HP asli IHSAN dan uji dua HP jaringan berbeda.

## 4. Bagian A: Card terinspirasi pahlawan dunia, jalan aman

### 4.1 Risiko nama pahlawan persis

Memakai nama dan wajah pahlawan asli persis berisiko: keluarga atau
keturunan bisa keberatan, negara asal bisa sensitif, tokoh agama dan
tokoh yang masih dipuja bisa memicu protes, dan rating rendah atau gaya
main lucu bisa terasa merendahkan. Risiko makin besar bila card dijual
atau jadi bahan promosi. Karena pemain kita banyak anak, rasa hormat
adalah syarat, bukan hiasan.

### 4.2 Jalan yang disarankan: terinspirasi, bukan meniru

- Nama card adalah nama fiktif yang terinspirasi, bukan nama persis.
  Contoh pola: Pangeran Dipo terinspirasi Diponegoro, Rara Kartika
  terinspirasi Kartini, Bung Karna terinspirasi Soekarno. Contoh ini
  pola, daftar final wajib ditinjau IHSAN satu per satu.
- Wajah dan figur selalu karangan Futsal 27, tidak mirip foto atau
  lukisan tokoh asli, tidak memakai lambang negara, partai, atau agama.
- Kisah card satu dua kalimat berisi nilai baik tokoh inspirasinya,
  misalnya berani, cerdik, pantang menyerah, membela yang lemah.
  Pemain belajar sejarah sekalian tanpa mengklaim itu tokoh aslinya.
- Rating dan statistik mengikuti karakter nilai, bukan menghakimi
  tokoh: pejuang cepat jadi ALA, pemimpin tenang jadi FIXO, penjaga
  teguh jadi GK, penyerang berani jadi PIVO.
- Hindari tokoh agama, tokoh yang masih hidup, tokoh kontroversial,
  dan tokoh yang keluarganya aktif menjaga nama. Mulai dari pahlawan
  sejarah yang sudah lama wafat dan dikenal luas.
- Seri card diberi nama merek sendiri, misalnya Legenda Gang seri
  Pahlawan, supaya jadi identitas Futsal 27, bukan tempelan nama besar.
- Setiap card baru melewati daftar periksa: nama tidak persis, wajah
  tidak mirip, kisah sopan, negara dan klub fiktif, tidak ada lambang
  sensitif, ditinjau IHSAN sebelum masuk pool.

### 4.3 Rancangan card dan gacha tahap berikut

- Pool diperluas bertahap dari 20 menjadi 40 lalu 60 card, tiap card
  punya seri, posisi, gaya main, kisah singkat, dan klub universitas
  fiktifnya. Koleksi bisa disaring per posisi, seri, dan klub.
- Card tetap koleksi dan identitas, tidak mengubah kekuatan laga
  Ranked. Bila nanti card dipakai menyusun regu impian, itu mode
  terpisah yang tidak menyentuh keadilan Ranked 5 lawan 5.
- Tampilan card mengikuti arah Kartu Arena sekarang: rating besar,
  posisi, perisai klub, figur berseragam, enam statistik, warna tingkat
  Biasa biru, Langka cyan, Epik ungu, Legenda emas. Reveal pack tetap
  ringan untuk HP lemah, vektor tanpa tekstur berat.
- Peluang, pity, dan duplikat tetap tampil jelas di muka. Tidak ada
  mekanik gelap, tidak ada hitung mundur menekan anak, tidak ada uang
  asli.

## 5. Bagian B: Klub universitas fiktif

### 5.1 Risiko dan jalan aman

Nama dan logo universitas asli adalah merek kampus, memakai tanpa izin
berisiko, apalagi bila ada donasi atau promosi. Jalan aman: universitas
fiktif terinspirasi kota, sungai, gunung, dan semangat kampus, dengan
nama, perisai, warna, dan maskot karangan sendiri. Contoh pola nama:
Universitas Arunika, Universitas Cakrawala Gang, Institut Pelita Kota.
Daftar final keputusan IHSAN.

### 5.2 Rancangan klub

- Tiap klub universitas fiktif punya perisai, warna seragam, kota
  fiktif, julukan, dan gaya main khas, misalnya menekan tinggi, sabar
  mengoper, atau serangan balik cepat.
- Card pahlawan terikat ke klub, jadi koleksi terasa punya rumah.
  Pemain memilih klub favorit untuk identitas profil, bukan untuk
  kekuatan tambahan.
- Liga universitas fiktif bisa jadi mode karier dan turnamen berkala
  melawan AI dulu, sebelum klub pemain sungguhan dibuka.
- Logo klub digambar vektor ringan di klien, tidak mengunduh gambar
  dari internet, aman untuk HP lemah dan aman hak cipta.

## 6. Bagian C: Komunitas

### 6.1 Arti komunitas di Futsal 27

Komunitas adalah rumah sosial pemain: klub komunitas yang dibuat
pemain, berisi anggota, pengurus, papan pengumuman, jadwal mabar, dan
regu tetap. Ini berbeda dari klub universitas fiktif yang merupakan
identitas dunia game. Pemain bisa punya satu klub universitas favorit
dan bergabung ke satu komunitas pemain, supaya tidak membingungkan.

### 6.2 Fitur bertahap, dari yang paling aman

Tahap komunitas 1, papan dan anggota:
- Buat komunitas dengan nama tersaring, perisai pilihan, deskripsi
  tersaring, terbuka atau undangan saja.
- Peran: ketua, wakil, anggota. Ketua bisa mengundang, mengeluarkan,
  dan menunjuk wakil. Semua tindakan tercatat.
- Daftar anggota dengan username, platform, tingkat Ranked, status
  online. Tanpa email, tanpa data pribadi.
- Papan pengumuman komunitas dari ketua, tersaring server.

Tahap komunitas 2, mabar dan regu:
- Jadwal mabar komunitas, tombol gabung ruang kode dari papan.
- Regu tetap 5 orang plus cadangan, posisi tiap anggota, kapten regu.
- Chat komunitas memakai saringan, aturan, lapor, blokir, dan bisu
  yang sama dengan chat global. Tidak ada chat pribadi orang asing.
- Tantangan antar komunitas mode Seru-seruan dulu, tanpa poin.

Tahap komunitas 3, liga komunitas:
- Klasemen komunitas dari hasil laga yang terverifikasi server.
- Musim komunitas, hadiah koin hasil main, lencana profil.
- Moderasi: laporan komunitas masuk panel admin, ketua yang membiarkan
  pelanggaran bisa dibatasi.

### 6.3 Kebutuhan data dan keamanan

- Tabel baru Postgres: communities, community_members, community_posts,
  squads, squad_members. Feature_rows generik tidak cukup untuk relasi
  dan izin peran, jadi tabel sungguhan wajib.
- Nama dan deskripsi komunitas melewati saringan yang sama dengan
  username dan chat, termasuk larangan menyamar admin dan HAQ Studio.
- Batas buat komunitas per akun, jeda ganti nama, dan batas anggota
  awal kecil, misalnya 30, naik sesudah terbukti aman.
- Hapus akun menghapus keanggotaan dan memindahkan ketua bila perlu,
  sesuai aturan hapus akun yang sudah ada.

## 7. Bagian D: Ranked 5 lawan 5, satu orang satu pemain

Ini bagian tersulit dan tidak boleh dikerjakan asal. Rasa Mobile
Legends berarti 10 manusia, tiap orang mengendalikan satu pemain,
posisi GK, FIXO, dua ALA, PIVO, kerja sama tim menentukan menang.

### 7.1 Mengapa arsitektur sekarang tidak cukup

- Sekarang tuan rumah menghitung laga dan 1 tamu mengirim input.
  Untuk 10 pemain, tuan rumah HP lemah menghitung fisika dan AI untuk
  semua, mengirim potret ke 9 orang, dan punya keunggulan ping nol
  serta kuasa curang. Itu tidak adil untuk Ranked.
- Potret sekarang sekitar 201 bait untuk laga 1 lawan 1. Laga 5 lawan 5
  butuh keadaan 10 pemain, bola, skor, waktu, stamina, dan kejadian,
  perkiraan 400 sampai 800 bait per potret sebelum pemampatan.
- Ruang di memori satu proses Altare cukup untuk uji kecil, tetapi
  10 koneksi per laga, rekoneksi, dan penonton nanti menuntut proses
  laga terpisah dari proses akun dan chat.

### 7.2 Pilihan arsitektur netcode

Pilihan 1, relay tuan rumah diperluas. Paling cepat dibuat, paling
tidak adil, tuan rumah curang dan HP tuan rumah lag merusak 9 orang.
Hanya layak untuk Seru-seruan komunitas antar teman yang saling kenal,
tidak layak Ranked.

Pilihan 2, server otoritatif. Server menghitung laga, klien mengirim
input, server mengirim potret keadaan. Paling adil dan anti curang,
tetapi server harus menjalankan simulasi futsal yang sama persis
dengan klien, beban prosesor server nyata, dan perlu prediksi input
di klien supaya gerakan tidak terasa berat. Ini tujuan akhir Ranked
5 lawan 5.

Pilihan 3, jalan tengah bertahap. Seru-seruan 5 lawan 5 memakai relay
tuan rumah untuk membuktikan rasa main dan kebutuhan pemain, sambil
simulasi server dibangun dan diuji terpisah. Ranked 5 lawan 5 hanya
dibuka sesudah server otoritatif terbukti. Ini yang disarankan.

### 7.3 Rancangan laga 5 lawan 5

- Lobi regu: 5 slot posisi GK, FIXO, ALA kiri, ALA kanan, PIVO.
  Pemain memilih posisi utama dan cadangan, kapten mengatur, semua
  menekan siap, baru antre.
- Antrean memisahkan platform PC dan mobile seperti Ranked sekarang.
  Regu penuh bertemu regu penuh lebih dulu, pemain solo mengisi slot
  kosong sesudahnya, supaya adil dan antre tidak terlalu lama.
- Durasi laga lebih pendek dari laga biasa supaya antre dan main
  seimbang, misalnya 2 babak singkat. Angka final dari uji rasa.
- Kendali satu pemain: stik virtual dan tombol aksi sama seperti
  sekarang, ditambah tombol minta bola, oper cepat ke rekan yang
  ditunjuk, dan isyarat sederhana berikon, bukan chat bebas di tengah
  laga. Kiper manusia punya kendali powerplay sendiri.
- Putus koneksi: pemain yang putus digantikan AI sementara dengan
  kekuatan dibatasi, bisa masuk lagi dalam jendela waktu, putus sampai
  akhir kena hukuman poin dan jeda antre bertahap. Laga tidak langsung
  bubar karena satu orang putus.
- AFK dan troll: deteksi diam, peringatan, AI mengambil alih, laporan
  sesudah laga, hukuman bertahap. Skor dan statistik individu tidak
  mengalahkan kemenangan tim sebagai penentu poin utama.
- Poin Ranked 5 lawan 5 terpisah dari Ranked 1 lawan 1, mulai 1000,
  tingkat Gang sampai Nusantara, penempatan awal beberapa laga,
  papan per platform dan papan regu komunitas.
- Anti curang: server otoritatif untuk Ranked, input divalidasi
  kecepatan dan kewajaran, hasil hanya dari server, pola menang
  mencurigakan dan akun ganda dipantau panel admin.

### 7.4 Kebutuhan pemain, hitungan jujur

Ranked 5 lawan 5 butuh 10 pemain platform sama, tingkat mirip, online
pada menit yang sama. Itu jauh lebih berat daripada 1 lawan 1 yang
butuh 2 orang.

- Di bawah sekitar 100 pemain online bersamaan per platform, antre
  5 lawan 5 akan lama dan tingkat lawan timpang. Mode ini akan terasa
  mati walau kodenya benar.
- Sekitar 300 sampai 500 online bersamaan per platform, antre mulai
  masuk akal pada jam ramai, apalagi dibantu regu komunitas yang janjian.
- Karena itu urutan benar adalah komunitas dan regu dulu, jadwal mabar
  dan jam ramai dulu, baru Ranked 5 lawan 5. Komunitas menciptakan
  pemain yang datang bersamaan, bukan sekadar fitur sosial.
- Pengisi AI hanya untuk Seru-seruan dan latihan, tidak untuk Ranked,
  supaya peringkat tetap jujur.

### 7.5 Kebutuhan server dan biaya, perkiraan kasar

Angka berikut perkiraan perencanaan, wajib diukur pada uji beban
sebelum janji apa pun:

- Lalu lintas: potret 600 bait, 20 kali per detik, ke 10 pemain,
  berarti sekitar 120 KiB per detik keluar per laga sebelum overhead
  TLS dan WebSocket, kira kira 0,5 GiB per laga satu jam penuh.
  Sepuluh laga bersamaan sekitar 5 GiB per jam. Batas bandwidth
  layanan gratis akan habis jauh sebelum prosesor habis.
- Prosesor simulasi server: satu laga futsal ringan diperkirakan
  memakai sebagian kecil satu inti bila simulasi ditulis hemat dan
  tick 20 per detik. Puluhan laga bersamaan butuh proses laga
  terpisah dan pengukuran nyata, bukan tebakan dokumen.
- Altare Always Free sekarang cukup untuk akun, chat, dan Ranked
  1 lawan 1 skala awal. Untuk 5 lawan 5 publik, siapkan keputusan
  biaya: naik kelas Altare, server VPS Singapore dekat pemain, atau
  batasi jam dan jumlah laga Ranked 5 lawan 5 pada musim uji.
- Biaya tidak boleh ditutup dari anak. Sumber biaya yang sejalan:
  donasi sukarela orang dewasa, lisensi guru dan sekolah Qbit yang
  terpisah, atau sponsor yang tidak menyasar anak. Keputusan IHSAN.
- Pemantauan wajib: pemain online, lama antre, laga bersamaan,
  bandwidth, prosesor, memori, putus koneksi, laporan, dan biaya per
  laga. Tanpa angka ini, membuka 5 lawan 5 adalah berjudi.

## 8. Tahapan besar dan syarat masuk serta berhenti

### Tahap 0: fondasi beres dulu

Isi: build dan rilis perbaikan yang sudah terpush atas keputusan
IHSAN, vonis HP asli, uji dua HP jaringan berbeda, performa RAM 4 GB,
force close Redmi Note 14 5G, Ranked 1 lawan 1 terbukti rasa mainnya.
Syarat berhenti: lag dan force close masih jadi keluhan utama.
Jangan tumpuk fitur besar di atas fondasi yang belum terbukti.

### Tahap 1: card pahlawan dan klub universitas fiktif

Isi: daftar card seri Pahlawan dan klub universitas fiktif ditinjau
IHSAN, pool card diperluas, kisah card, saringan koleksi, klub favorit
profil, liga universitas AI. Ini konten, risiko teknis kecil, dampak
rasa besar.
Syarat masuk: tahap 0 lulus, daftar nama lulus daftar periksa aman.
Syarat berhenti: ada keberatan wajar soal nama atau kisah, tarik card
itu tanpa drama.

### Tahap 2: komunitas dan regu

Isi: tabel komunitas, peran, papan pengumuman, chat komunitas
tersaring, jadwal mabar, regu 5 orang plus cadangan, tantangan
Seru-seruan antar komunitas.
Syarat masuk: moderasi panel admin siap, aturan komunitas tertulis,
batas anggota kecil.
Syarat berhenti: laporan perilaku buruk tidak tertangani, atau chat
komunitas dipakai mengajak anak pindah aplikasi lain tanpa tertahan.

### Tahap 3: Seru-seruan 5 lawan 5 relay tuan rumah

Isi: lobi 5 slot posisi, kendali satu pemain, isyarat berikon,
pengganti AI saat putus, uji komunitas terjadwal pada jam ramai.
Tujuan membuktikan rasa main, lama antre, dan beban jaringan.
Syarat masuk: komunitas aktif dan regu terbentuk, uji dua HP lulus.
Syarat berhenti: ping dan putus membuat laga tidak layak di jaringan
seluler biasa, atau HP tuan rumah lemah merusak laga untuk semua.

### Tahap 4: simulasi server otoritatif

Isi: simulasi futsal di server, input klien divalidasi, potret delta,
prediksi dan koreksi halus di klien, rekoneksi, uji beban bertahap
10, 50, 100 laga bersamaan di lingkungan uji.
Syarat masuk: tahap 3 membuktikan pemain benar datang dan betah.
Syarat berhenti: biaya per laga atau bandwidth melewati batas yang
disetujui IHSAN, atau koreksi posisi terasa glitch di HP lemah.

### Tahap 5: Ranked 5 lawan 5

Isi: poin dan tingkat terpisah, penempatan, papan platform dan regu,
hukuman putus dan AFK, musim, hadiah koin hasil main.
Syarat masuk: server otoritatif terbukti adil, pemain online jam ramai
cukup untuk antre masuk akal, moderasi dan anti curang siap, keputusan
biaya server jelas.
Syarat berhenti: antre terlalu lama sampai pemain pergi, kecurangan
tidak bisa dibedakan dari main jujur, atau biaya membengkak tanpa
keputusan IHSAN.

## 9. Risiko utama dan penangkalnya

- Hukum nama pahlawan dan universitas: nama terinspirasi, wajah
  karangan, klub fiktif, daftar periksa, tinjauan IHSAN, tarik cepat
  bila ada keberatan wajar.
- Keamanan anak di komunitas: chat tersaring, tanpa chat pribadi orang
  asing, peran dan catatan tindakan, lapor blokir bisu, panel admin,
  batas anggota awal kecil.
- Antre 5 lawan 5 sepi: komunitas dan jadwal jam ramai dulu, regu
  penuh, musim uji terbatas, jangan buka Ranked sebelum pemain cukup.
- Lag dan glitch: tick hemat, potret delta, prediksi halus, grafis
  adaptif tidak disentuh, vonis HP lemah asli tiap tahap.
- Curang: Ranked hanya server otoritatif, validasi input, hasil dari
  server, pantau pola akun ganda dan win trading.
- Biaya server: ukur bandwidth dan biaya per laga sejak tahap 3,
  batasi laga bersamaan pada musim uji, keputusan bayar di tangan
  IHSAN, anak tidak pernah membayar.
- Lingkup membengkak: satu tahap selesai dan terbukti dulu, fitur unik
  tidak dihapus, menu duplikat tidak dibuat, tidak ada fitur baru di
  tengah tahap berjalan tanpa keputusan IHSAN.

## 10. Keputusan yang menunggu IHSAN

1. Nama seri card pahlawan dan daftar card pertama yang boleh dibuat.
2. Daftar klub universitas fiktif dan kota fiktifnya.
3. Batas anggota komunitas awal dan siapa moderator selain IHSAN.
4. Durasi laga 5 lawan 5 dan aturan hukuman putus serta AFK.
5. Batas biaya server per bulan yang boleh dipakai untuk 5 lawan 5.
6. Kapan tahap 0 dianggap lulus dan build berikutnya dirilis.

## 11. Rekomendasi urutan kerja

Selesaikan tahap 0, lalu tahap 1 card pahlawan dan klub universitas
karena dampaknya besar dan risikonya kecil, lanjut tahap 2 komunitas
dan regu untuk mengumpulkan pemain yang datang bersamaan, buktikan
rasa 5 lawan 5 di Seru-seruan tahap 3, bangun server otoritatif tahap
4, dan buka Ranked 5 lawan 5 tahap 5 hanya bila pemain, keadilan, dan
biaya terbukti. Melompat langsung ke Ranked 5 lawan 5 sekarang akan
menghasilkan mode sepi, lag, dan tidak adil, persis asal jadi yang
IHSAN larang.
