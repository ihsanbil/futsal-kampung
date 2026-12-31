# Bebas jadi apa saja
Ide pemilik 30 Des 2026: bisa beli kendaraan, dan pemain bebas memilih hidupnya: pemain, asisten pelatih, pelatih, punya klub. Makin tinggi kariernya, makin banyak yang kebeli. **Status 31 Des 2026: tahap 1 sampai 4 jadi di cabang kerja, menunggu dicoba pemilik. Sisanya jalan kota dan mobil.**

## Intinya
Satu orang, satu dompet, satu kampung. Pagi di kampung, siang bekerja menurut peranmu, lalu laga, lalu gajian dan belanja.

- **Koin** untuk membeli. Dari bermain, tidak ada uang asli.
- **Nama** (0 sampai 100) untuk dipercaya orang. Naik karena hasil dan janji yang ditepati, turun kalau kalah terus atau ingkar. Klub besar baru menawari kalau Namamu cukup.

Hanya dua angka itu. Semua peran memakainya, jadi pindah peran tidak mengulang dari nol.

## Peran
| Peran | Kerjanya di kampung | Saat laga | Uangnya dari |
| --- | --- | --- | --- |
| **Pemain** (sudah ada) | latihan, misi, kenal warga | mengendalikan diri sendiri | gaji, bonus gol, juara |
| **Asisten pelatih** | melatih tiga pemain tiap pekan lewat latihan pendek, mengintip lawan berikutnya | memberi saran di pinggir lapangan; pelatih memakainya kalau dia percaya kamu | gaji kecil, bonus kalau pemain didikan naik |
| **Pelatih** | memilih lima utama, formasi, latihan pekan ini, bicara dengan pemain yang kesal | berdiri di pinggir lapangan: teriak tekan, mundur, sabar, tembak; ganti pemain; time-out sekali tiap babak seperti futsal sungguhan | gaji besar, bonus juara, bisa dipecat |
| **Pemilik klub** | beli dan jual pemain, pilih pelatih, cari sponsor warung dan bengkel, perbaiki lapangan, atur harga karcis | menonton dari tribun, atau turun main sendiri | karcis, sponsor, hadiah, jual pemain |

Peran tambahan kalau yang empat sudah enak: pencari bakat, wasit, komentator, juragan usaha.

### Naiknya
```
Pemain gang > pemain kota > nasional
      |            |
      |            +--> pensiun atau cedera > asisten > pelatih > pelatih nasional
      +--> asisten pelatih gang > pelatih gang > ...
Siapa saja yang koinnya cukup > beli klub gang > naik liga > klub nasional
```
- Semua peran bisa dimulai dari hari pertama **di tingkat gang**. Tingkat atasnya dibuka oleh Nama.
- Boleh merangkap dua: pemain sambil punya klub, atau pelatih sambil punya usaha. Tidak boleh melatih dua klub.
- Pindah peran lewat orangnya, bukan menu: bicara dengan pelatih, Pak RT, atau pemilik klub.

## Supaya melatih dan punya klub tidak membosankan
Ini bagian yang paling mudah gagal: kebanyakan game manajer cuma tabel.
- Pelatih ada **di dalam laga** sebagai orang di pinggir lapangan. Perintahnya langsung terlihat di gerak pemain, memakai otak dan taktik yang sudah ada.
- Laga pelatih boleh dipercepat dua kali, dan melambat sendiri saat ada peluang.
- Di menit genting ada satu pilihan cepat, misalnya "Dodo capek, ganti atau tahan?"
- Pemain punya suasana hati. Yang dicadangkan terus akan mendatangimu di kampung.
- Keputusan pemilik terlihat di dunia: tribun bertambah, rumput diganti, spanduk sponsor terpasang, warga makin banyak yang datang.

## Kendaraan
| Kendaraan | Syarat | Gunanya |
| --- | --- | --- |
| Sepeda sendiri | koin | selalu ada di depan rumah, warna bisa dipilih |
| Sepeda balap | koin | lebih cepat, ikut balapan Mas Bejo tingkat atas |
| Motor bebek tua | koin, umur 17 | bisa membonceng, ongkos ngojek |
| Skuter | koin, umur 17 | lebih lincah, gaya |
| Motor besar | Nama 40 | paling cepat |
| Pikap | Nama 30 | usaha angkut, membawa gawang dan bola |
| Mobil keluarga | Nama 50 | membawa tiga kawan |
| Angkot sendiri | Nama 40 | ada uang masuk tiap pekan |
| Minibus tim | punya klub | tim datang bersama, tidak capek di laga tandang |
| Bus klub | klub tingkat kota | warna dan lambang klubmu |

- Dibeli di **Bengkel Jaya** (bekas) dan **dealer di Jalan Raya** (baru). Bisa dicoba dulu, dicat, dan dijual lagi.
- Kendaraan diparkir di rumah dan bisa dipanggil lewat roda tas.
- Tidak ada merek asli. Motor otomatis memakai helm. Warga selalu menghindar, tidak bisa menabrak orang.
- Bensin dan servis tidak dibuat: cuma merepotkan.
- Pemain online melihat kendaraanmu, dan temanmu bisa dibonceng.

## Barang lain yang bisa dibeli
Kontrakan > rumah sendiri > rumah besar (tempat menyimpan piala dan kendaraan), usaha kecil (warung, bengkel, lapangan sewa) yang menghasilkan tiap pekan, sepatu dan baju, lalu klub.

## Harga
Patokannya lama bermain, bukan angka kosong. Satu laga menang sekarang memberi sekitar 120 sampai 150 koin.

| Barang | Kira kira sesudah |
| --- | --- |
| Sepeda | 3 laga |
| Motor bebek | 20 laga |
| Skuter | 35 laga |
| Klub gang | 40 laga |
| Mobil keluarga | 80 laga |
| Rumah besar | 120 laga |
| Klub kota | satu karier yang sukses |

Gaji naik menurut tingkat, jadi laga ke-100 memberi jauh lebih banyak dari laga pertama. Angka pastinya diukur dengan robot yang memainkan satu karier penuh, sama seperti ujian kampung.

## Yang sudah ada dan dipakai lagi
| Kebutuhan | Sudah ada di |
| --- | --- |
| Liga lima tingkat, musim, tawaran klub, umur 16 sampai 37, timnas | `legenda.gd`, `satu_orang.gd` |
| Beli, jual, tawar pemain, 40 tim | `bursa.gd` |
| Formasi, cara main, latihan tim | `taktik.gd`, `papan_taktik.gd`, `data.gd` |
| Naik sepeda, angkot dan pikap yang jalan sendiri | `sepeda.gd`, `naik.gd`, `kendaraan.gd` |
| Misi, percakapan, tempat, pemain online | `misi.gd`, `cerita.gd`, `denah.gd`, `kampung_online.gd` |

Yang benar-benar baru: motor dan mobil yang bisa dikendarai, angka Nama, pelatih di pinggir lapangan, keuangan klub, dan jalan yang lebih panjang supaya kendaraan ada gunanya.

## Yang sudah jadi (tahap 1 dan 2)
| Bagian | Berkas |
| --- | --- |
| Nama 0 sampai 100, sebutannya, puncak tiap liga, gaji, katalog kendaraan, harga, syarat | `hidup.gd` |
| Pelatih Surya di Gang 27: pilih klub, berangkat laga liga, disambut sepulangnya | `karier_kampung.gd`, `main.gd` (`_hasil_legenda`) |
| Bengkel Jaya (sepeda, sepeda gunung, bebek bekas) dan Melati Motor di Jalan Raya (tiga skuter) | `denah.gd`, `desa.gd` (`_dealer`), `ramai.gd` |
| Etalase: dilihat dari dekat, cepat/tarikan/lincah, cat, coba satu menit, beli, jual 60 persen, cat ulang | `etalase.gd` |
| Kendaraan sendiri: menunggu di rumah, dipanggil lewat roda tas, tampil di peta | `ramai.gd` (`milik`), `roda_tas.gd`, `peta.gd` |
| Ngojek dengan motor sendiri, mulai dari Bang Togar: jemput, bonceng, ongkos menurut jarak, tip kalau halus | `ojek.gd` |
| Pemain online melihat jenis dan cat kendaraanmu | `kampung_online.gd` (lima bit di keadaan), `orang_online.gd` |

Nama naik: menang +2, terbaik +1, tugas pelatih +1, nilai 7,5 ke atas +1, juara +6. Turun: kartu merah -2, kalah tiga kali beruntun -2. Dari kampung saja paling tinggi 25. Umur mengikuti karier liga; yang belum berkarier dianggap 17. Ujiannya `tests/karier_kampung`.

Belum: membonceng teman online, sepeda balap tingkat atas, mobil dan pikap (tahap 4; model SUV ada di koleksi Asia 3D Assets).

## Tahap
Tiap tahap bisa dimainkan sendiri dan dirilis sendiri.

1. **Satu hidup.** Tokoh Jelajah dan pemain Karier jadi satu orang, satu dompet, angka Nama. Laga liga dimulai dari kampung.
2. **Kendaraan.** Sepeda sendiri, motor bebek, skuter, bengkel, parkir di rumah, bonceng. Jalan Raya disambung ke jalan kota.
3. **Asisten dan pelatih.** Latihan pekanan, pinggir lapangan, time-out, suasana hati pemain.
4. **Pemilik klub.** Beli klub gang, sponsor, karcis, lapangan yang terlihat berubah. Mobil dan minibus.
5. **Kota.** Rumah, usaha, klub besar, motor besar, bus klub.
6. **Bareng teman.** Klub berisi pemain online: satu jadi pemilik, satu pelatih, sisanya pemain.

Tahap 1 harus duluan. Tanpa itu, kendaraan dan klub akan punya dompet dan cerita sendiri-sendiri.

## Risiko
- **Terlalu luas.** Kalau empat peran dibuat sekaligus, semuanya jadi dangkal. Karena itu satu tahap baru mulai sesudah yang sebelumnya terasa seru.
- **Kampung terlalu kecil untuk motor.** Motor menyeberangi kampung dalam beberapa detik. Jalan kota dibuat bersamaan dengan motor, bukan belakangan.
- **HP 4 GB.** Jalan kota dimuat bergantian dengan kampung, tidak dua-duanya sekaligus.
- **Uang gampang.** Usaha yang menghasilkan sendiri dibatasi per laga, bukan per jam, supaya tidak bisa ditinggal tidur.
- **Curang di online.** Koin dan klub tetap di HP masing-masing. Klub bersama (tahap 6) disimpan server.

## Keputusan pemilik (30 Des 2026)
1. **Bebas dari awal.** Semua peran bisa dipilih dari hari pertama di tingkat gang, tingkat atas dibuka Nama.
2. **Sepeda dan motor dulu.** Mobil menyusul bersama jalan kota.
3. **Pelatih memberi perintah dari pinggir lapangan**, tidak mengambil alih pemain.
4. **Satu kota kecil** yang disambung jalan dari kampung: dealer, GOR, stadion klub, perumahan.

## Yang sudah jadi (tahap 3: pelatih dan asisten)
| Bagian | Berkas |
| --- | --- |
| Klub, jadwal tujuh pekan, latihan, hati pemain, kepercayaan, dipecat, tawaran akhir musim. Kompetisinya grup B, jadi boleh sambil jadi pemain | `melatih.gd` |
| Laga dari pinggir lapangan: badan pelatih yang berjalan, empat teriakan, ganti pemain sambil bola jalan, time-out, pertanyaan singkat, maju cepat 2x | `pinggir.gd` |
| Tombol di layar, foto lima pemain dengan tenaga dan hatinya | `papan_pinggir.gd` |
| Ruang pelatih: susunan, latihan pekan ini, lawan, hati pemain, klasemen, tawaran | `layar/melatih.gd` |
| Pak RT Broto memberi klub, Pelatih Surya mengajak jadi asisten, pemain yang kecewa menunggu di kampung | `karier_kampung.gd` |

- **Teriakan** berlaku 15 detik lalu pudar. Diteriaki terus, pemain makin tidak mendengar.
- **Ganti pemain** seperti futsal: yang keluar berlari dulu ke zona pergantian, baru yang masuk melangkah. Tidak menunggu bola mati.
- **Time-out** sekali tiap babak, menunggu bola mati milik sendiri. Tim berkumpul, lalu memilih satu dari tiga kalimat.
- **Asisten** hanya mengusul. Diterima atau tidak tergantung kepercayaan pelatih kepala. Kerjanya di luar laga: latihan pendek untuk tiga pemain dan mengintai lawan.
- **Hati pemain**: yang duduk terus turun, lalu ia mendatangimu. Janji main yang diingkari merusak satu tim. Tiap pemain punya watak (rajin, gengsi, setia), jadi jawaban yang mempan berbeda.
- Kedua tim digerakkan otak yang sama dengan ukuran lari yang sama. Yang membedakan kemampuan pemain, latihan, dan perintahmu.
- Ujinya `tests/pinggir.gd` (laga penuh pelatih dan asisten, satu musim, simpanan rusak) dan `tests/karier_kampung.gd` (jalur di kampung).

## Yang sudah jadi (tahap 4: pemilik klub)
| Bagian | Berkas |
| --- | --- |
| Klub, liga grup C, karcis, upah, sponsor, pelatih bayaran, bangunan, naik dan turun liga | `klubku.gd` |
| Bangunan di lapangan gang: lantai, tribun, lampu, papan skor hidup, spanduk sponsor, nama klub | `markas.gd` (dipanggil `field.gd`), lantai interlok di `shaders/semen.gdshader` |
| Kantor klub: laga, lapangan, uang, klasemen, akhir musim | `layar/klubku.gd` |
| Beli dari Pak Haji Darmo, sponsor lewat pemilik usahanya, sambutan sepulang laga | `karier_kampung.gd` |

- **Klubmu adalah Tim Saya.** Transfer, seragam, logo, dan latihan yang sudah ada langsung berlaku. Harganya 5.200 koin.
- **Tiga cara menjalani laga:** main sendiri, dari pinggir lapangan (duduk di samping pelatihmu kalau sudah punya), atau dititipkan ke pelatih dan hasilnya langsung ada.
- **Uang per laga, bukan per jam.** Karcis hanya di kandang (empat dari tujuh pekan). Jumlah penonton menurut Nama, suasana kampung, tingkat liga, bangunan, dan harga karcis. Karcis mahal menjauhkan warga pelan-pelan.
- **Sponsor** didatangi satu per satu di kampung: Bu Ratna, Mak Yati, Mas Bejo, Ko Hendra, Mbak Rani. Kontraknya lima laga dengan sasaran menang. Tercapai: bonus dan diperpanjang. Tidak: spanduknya turun.
- **Upah nunggak** tidak membuat koin minus, tetapi Nama dan suasana kampung turun.
- **Semua yang dibangun terlihat** di laga kandang dan saat berjalan di kampung, dan tribunnya padat.
- Laju uang diuji robot pemilik seratus laga: bangunan pertama sekitar laga ke-10, semuanya lengkap sesudah laga ke-80.
- Ujinya `tests/klubku.gd` (aturan, uang, seratus laga, simpanan rusak, dua laga penuh) dan `tests/karier_kampung.gd`.

Belum: mobil dan jalan kota (keputusan pemilik: sepeda dan motor dulu), minibus klub, klub bersama teman online.
