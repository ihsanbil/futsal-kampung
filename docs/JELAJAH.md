# Jelajah Kampung
Ide pemilik 30 Des 2026: tambah open world. Disetujui hari itu juga, dikerjakan sesudah rilis 1.1.8.

Satu kampung kecil yang ramai, bukan kota besar yang kosong. Ukurannya sekitar 160 x 100 meter, menyeberanginya dengan lari kira kira setengah menit. Denah: `docs/jelajah.jpg`.

## Yang membuat orang betah
Jalan > ketemu warga > ditantang > main bola 1 sampai 3 menit > dapat koin dan teman baru > tempat baru terbuka.

- **12 warga penantang**, masing-masing punya nama, wajah, dan gaya main sendiri (jago gocek, kiper, tukang tembak). Kalahkan, lalu mereka bisa masuk Tim saya.
- **Laga di lapangan gang mulai di tempat**, tanpa layar muat, karena lapangannya bagian dari kampung.
- **Bola selalu bisa dibawa**: giring di gang, juggling, tendang ke tembok, oper ke anak kampung.
- **Hadiahnya memakai yang sudah ada**: koin, XP, jersey, sepatu, pemain. Tidak ada mata uang baru dan tidak ada uang asli.

Di luar kampung ini terbentang kecamatan sungguhan dari peta: `docs/DAERAH.md`.

## Tempat
| Tempat | Gunanya | Memakai yang sudah ada |
| --- | --- | --- |
| Rumahmu | mulai di sini, ganti jersey, lihat piala | Tim saya, lemari piala |
| Lapangan gang | tantangan 1 lawan 1, 3 lawan 3, 5 lawan 5 | laga dan komentator |
| Warung | minum untuk tenaga laga berikutnya, dengar kabar siapa yang sedang mencari lawan | toko |
| Pos ronda | misi harian | misi |
| Toko sepatu | sepatu, jersey, aksesori | toko |
| Tembok coret | tembak sasaran | latihan tembak |
| Gang sempit | giring melewati orang dan jemuran, berpacu waktu | latihan giring |
| Sekolah | 3 lawan 3 lapangan kecil | laga |
| Balai RT | daftar Piala antar-RT | turnamen |
| Angkot | ke GOR dan arena, terbuka menurut karier | GOR dan arena |
| Jembatan kali | jalan ke kampung sebelah, untuk nanti | belum ada |

## Tahap
**Tahap 1, percobaan.** Rumahmu, satu gang, dan lapangan. Satu warga yang bisa diajak ngobrol dan ditantang. Kamera dari belakang, bola bisa dibawa. Dicoba pemilik di tablet dan laptop. Lanjut hanya kalau lancar, tidak burik, dan terasa seru.
**Tahap 2, kampung ramai.** Warung, pos ronda, toko, tembok coret, gang sempit, 12 warga penantang, merekrut pemain, sore dan malam.
**Tahap 3, cerita.** Sekolah, balai RT, angkot ke GOR dan arena, disambungkan ke Karier dan cerita "Dari Gang ke Arena Nasional".
**Tahap 4, bareng teman.** Jalan-jalan satu kampung dengan teman online, lalu saling menantang.

## Keputusan
- Tokohnya pemain Karier buatanmu, supaya kemajuannya satu.
- Kamera dari belakang badan dan mengikuti sendiri. Begitu laga mulai, kamera pindah ke kamera laga yang biasa.
- Masuk lewat menu sendiri dulu. Kalau sudah bagus, baru dijadikan layar pembuka Karier.

## Perjalanan (dibuat 30 Des 2026)
Permintaan pemilik: mulai dari baju paling dasar supaya kemajuannya kelihatan, perjalanannya lama dan tidak mudah, bola disimpan di tas, dan bisa berantem. Aturannya di `scripts/perjalanan.gd`.

- **4 bab, 20 lawan.** Gang 27, Antar-RT, Kelurahan, Kecamatan. Lawan makin kuat dan banyak yang syaratnya khusus (menang selisih dua, tidak kebobolan, mulai tertinggal). Kalah dua kali beruntun mundur satu lawan.
- **16 ujian.** Tiap bab ada empat, diberikan warga: juggling pas irama (Pak Haji Darmo), oper-operan (Dodo), tembak sasaran di tembok (Kang Asep), giring dikejar anak-anak (Bu Tini). Bos bab baru mau main kalau empat-empatnya lulus.
- **Baju naik tiap bab.** Kaos polos dan sandal, kaos tim, jersey bernomor, jersey lengkap, jersey juara. Dipakai saat jalan dan saat laga.
- **Tas** (`scripts/roda_tas.gd`). Bola di dalam tas sampai dikeluarkan. Isinya dipilih lewat roda ala GTA V: tombol TAS ditahan, waktu melambat, arahkan, lepas. Diketuk: rodanya tetap terbuka dan pilihannya tinggal disentuh. Enam pilihan: bola, es teh, gaya (enam gaya, warga di dekatnya menanggapi), perjalanan, baju, dan juggling. Yang dipilih selalu digerakkan badannya: bola dipungut lalu masuk lewat bahu, es diminum dari gelas, kaus ditarik lalu berganti.
- **Berantem** (`scripts/ribut.gd`). Dua preman menghadang jalan ke lapangan sekali tiap bab. Pukul, tendang, tangkis; tanda kuning ditangkis, merah dihindari. Asal pencet kalah mulai bab 3. Hanya preman yang bisa dilawan, dan yang kalah hanya terduduk pusing. Darah di muka bisa dimatikan dari menu jeda atau Pengaturan.

## Toko Olahraga Bintang

Di depan Jalan Raya, penjualnya Ko Hendra. Bicara, pilih "Lihat barang": pemainmu berdiri di depan toko dan setiap barang langsung terpasang di badannya sebelum dibeli. Geser untuk memutar badan, L1/R1 atau Q/E ganti jenis barang. Yang dibeli langsung dipakai dan ikut terlihat oleh pemain lain di kampung online. Baju cerita dipilih lagi lewat tas.

## Kendali
- HP: stik kiri untuk jalan. Tombol kanan empat: lari, bola, tas, dan satu tombol yang berubah menurut keadaan (ngobrol, tantang, hadapi). Saat berantem jadi tiga: pukul, tendang, tangkis. Letak dan ukurannya bisa diubah dari jeda, Letak tombol (`tata_jelajah.gd`), terpisah dari tombol laga.
- Stik, seperti GTA V: kiri jalan, silang atau R1 lari, segitiga bicara dan naik sepeda, kotak, lingkaran, atau R2 bola dan pukul, L2 tangkis, L1 roda tas, R3 kamera ke belakang badan, Select peta.
- Laptop: tetikus melihat sekitar tanpa ditekan, klik kiri bola dan pukul, klik kanan tangkis, WASD jalan, Shift lari, F bicara dan naik, Tab atau Q roda tas, M peta, Esc jeda.
- Dengan stik dan papan ketik layarnya bersih; petunjuk tombol hanya muncul di awal dan saat ada yang bisa dilakukan.

## Pemain online
- `server-online/src/kampung.js`: satu kampung paling banyak 16 orang, yang ada temannya didahulukan, lalu yang paling ramai. Letak dikirim 10 kali per detik dan digabung satu paket; di game ditampilkan 0,16 detik terlambat lalu dihaluskan pegas (`orang_online.gd`), jadi langkahnya mulus.
- Tidak ada teks bebas di kampung: hanya delapan kalimat siap pakai dan gaya. Penampilan disaring jadi warna dan angka. Yang saling blokir tidak saling dikirimi kabar.
- Ajakan tanding memakai ruang Main Bareng yang sudah ada; server hanya meneruskan kode ruang yang benar milik pengajak. Sesudah laga kembali ke kampung.
- Warga, misi, dan ayam tetap milik masing-masing pemain. Misi bareng belum ada.
- Tanpa akun atau internet, kampungnya jalan sendiri. Bisa dimatikan dari jeda.

- Obrolan (`obrolan.gd`) dan jeda (`jeda_jelajah.gd`) memakai satu bentuk tombol, `Obrolan.Kapsul`: kapsul gelap berikon yang menyala krem saat dipilih. Tidak ada kotak di belakang teks. Tambah pilihan berarti tambah ikonnya di `IKON`, dan masukkan ke `PENTING` kalau memulai sesuatu (ikonnya emas).
- Papan obrolan, jeda, judul, gelembung ucapan, tombol, dan koin digerakkan pegas; "Kurangi gerak" di Pengaturan mematikannya. Selama roda terbuka `Engine.time_scale` 0,16, dan wajib kembali 1 saat dijeda, diajak bicara, atau pindah ke laga (dijaga `_uji_roda` di `tests/jelajah.gd`).

## Teknis
- Sudah ada: gerakan jalan, joging, lari, sprint, melambai, dan bertolak pinggang (`gerakan.res`); model jauh yang ringan (`jauh.res`); rumah, warung, pos ronda, motor, dan pohon (`field.gd` `_kampung`); cahaya sore dan malam.
- Belum ada: rumah yang bagus dari dekat (yang sekarang dibuat untuk dilihat dari lapangan, deret belakangnya hanya atap), gerakan ngobrol, duduk, dan minum, jalur jalan warga, tabrakan dengan rumah, kamera belakang.
- Kampung dibagi petak sekitar 30 meter. Petak jauh digambar versi ringan, yang tertutup rumah tidak digambar. Sekarang seluruh kampung satu gumpalan, jadi harus dipecah dulu.
- Sasaran: 30 gambar per detik di tablet pemilik (Mali-G57) dan tetap jalan di HP RAM 4 GB. Warga bergerak penuh paling banyak 8 di dekat pemain, sisanya versi ringan.
- `player.gd` bergantung pada `match.gd` (bola, keadaan laga). Paling aman: mode baru di `match.gd` seperti latihan "santai", isinya di berkas sendiri (`jelajah.gd`), bukan menyalin pemain.
- Laga, ranked, dan mabar yang sekarang tidak boleh berubah. Tes lama harus tetap lulus.
- Warga di belakang kamera tidak digambar, kecuali yang bayangannya masih bisa jatuh ke layar (`jelajah.gd` `_cek_tampak`). Badan versi jauh jangan dipangkas otomatis lagi: jahitan kaus dan celananya bolong.

## Risiko
- Kamera dekat membuat badan dan rumah terlihat jelas. Kalau gambarnya kurang bagus, langsung terasa burik. Karena itu tahap 1 kecil tapi harus rapi.
- Pekerjaan terbesarnya rumah dan jalan yang bagus dari dekat, bukan kodenya.
- Ukuran unduhan akan naik.
