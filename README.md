# Futsal Kampung

Game futsal 3D 5 lawan 5 untuk Android, dibuat dengan Godot 4.

**Pembuat: Bilhaqtech** · TikTok, Instagram, YouTube: **Bilhaqtv**

**Dari gang ke arena nasional.** Kamu memegang tim kampung, mulai dari Piala antar-RT di gang belakang
rumah sampai Piala nasional di arena. Warga yang menonton ikut menentukan: makin bagus mainmu, makin
ramai mereka, dan dukungan penuh membuka tendangan geledek.

## Yang membuatnya beda

- **Semangat warga.** Operan yang sampai, rebutan bola, dan tepisan mengisi cincin di sekeliling tombol
  TEMBAK. Kalau penuh, tahan tombol itu lebih dari setengah tenaga untuk tendangan geledek, sekali tiap laga.
- **Gocek.** Geser bola ke samping, langkah gunting, atau tarik lalu berbalik. Lawan yang terlanjur
  menyerbu akan kecele; lawan yang sabar tidak.
- **Lawan punya gaya main.** Main keras, oper cepat, tembak jauh, atau bertahan rapat. Layar karier
  memberi tahu gayanya dan cara menghadapinya.
- **Naik level.** Setiap laga memberi XP. Level membuka gelar dan sembilan jurus; petaknya hanya sampai tiga, jadi harus memilih.
- **Tantangan.** Tiga puluh babak dengan tiga bintang masing-masing, dan jagoan di tiap babak kelima.
- **Latih tim.** Koin dari laga dan misi dipakai menaikkan lari, tembakan, rebutan, dan kiper.
- **Seragam sendiri.** Warna, enam motif jersey, logo, nama, dan nomor punggung.
- **Mabar.** Dua tablet atau HP di WiFi atau hotspot yang sama: saling lawan atau satu tim. Tanpa internet dan tanpa akun.
- Empat lapangan: gang kampung sore dan malam, GOR berlantai kayu, arena nasional.
- Karier 5 tingkat, tanding cepat, tiga latihan, dan misi harian.

## Kontrol

| Tombol | Pegang bola | Bertahan |
| --- | --- | --- |
| Stik kiri | Gerak dan giring | Gerak |
| TEMBAK (merah) | Tahan untuk isi tenaga, lepas untuk menembak | REBUT |
| OPER (biru) | Oper ke arah stik | GANTI pemain |
| TEROBOS (hijau) | Umpan terobosan, tahan untuk umpan lambung | SAPU |
| LARI (kuning) | Lari cepat | Lari cepat |
| GOCEK (ungu) | Stik ke samping: geser bola. Stik ke depan atau dilepas: gunting. Stik ke belakang: tarik dan berbalik | |

### Gaya bola

| Gaya | Caranya |
| --- | --- |
| Elastico | GOCEK dengan stik ke samping saat berlari |
| Roulette, lalu pelangi | Ketuk GOCEK lagi tepat sesudah gocekan pertama, lalu sekali lagi. Tulisan di tombol memberi tahu gaya berikutnya |
| Juggling | Berdiri atau berjalan, tahan GOCEK. Kaki kanan, kaki kiri, paha, kepala, terus selama ditahan |
| Tendangan salto | Saat juggling, tahan lalu lepas TEMBAK. Umpan lambung yang masih melayang juga bisa disambar dengan TEMBAK |
| Lewat atas | Lepas GOCEK sambil mendorong stik saat juggling: bola dicungkil melewati lawan |

Tiap gaya memakai napas dan menambah sorakan warga. Pencetak gol merayakan dengan salto atau joget.

Di komputer: WASD atau panah untuk gerak, J tendang, K oper, L terobos, I gocek, Shift lari, Esc jeda.

## Aturan laga

- **Menembak.** Lingkaran di gawang menunjukkan arah (stik) dan tinggi (tenaga). Tenaga lewat garis putih
  melambung di atas mistar.
- **REBUT** berhasil bila bola terjangkau dan tidak tertutup badan lawan. Tombolnya menyala kuning saat bola
  bisa direbut bersih, jingga saat hanya bisa dicolek, dan bertulisan TERTUTUP saat terhalang badan.
- **SAPU** bersih kalau kaki lebih dulu kena bola. Dari belakang (tombol bertulisan RAWAN) berarti pelanggaran.
- **Pelanggaran** dihitung per babak dengan titik merah di bawah papan skor. Di kotak sendiri: penalti. Yang keempat
  dan seterusnya: tendangan bebas dari titik 10 meter.
- **Penalti lawan.** Tahan stik ke arah yang kamu pilih; kipermu terbang ke sana.
- **Gocek** memakai napas. Jenis yang sama tiga kali berturut-turut akan terbaca lawan.

Kiper dan rebutan dihitung dari posisi, jarak, dan waktu bereaksi (`scripts/kiper.gd`, `scripts/match.gd`);
keputusan pemain komputer ada di `scripts/otak.gd`.

## Cara kerja gerakan

1. `tools/bake_gerakan.gd` membuat semua klip dari pose IK dan menyimpannya di `assets/gerakan.res`.
   Ubah pose di sana, lalu jalankan `godot --headless --path . -s tools/bake_gerakan.gd`.
2. `scripts/player.gd` mencampur klip langkah menurut kecepatan terhadap arah badan, jadi pemain bisa
   mundur dan bergeser sambil menghadap bola.
3. `scripts/lembut.gd` meneruskan momentum badan saat klip berganti dan mengunci telapak di lantai.
4. `scripts/lirik.gd` membuat kepala dan bahu mengikuti bola.

Memeriksa hasilnya:

| Perintah | Isi |
| --- | --- |
| `godot --headless --fixed-fps 60 --path . res://tests/mulus.tscn` | Angka sentakan pose dan selip telapak selama laga |
| `godot --headless --fixed-fps 60 --path . res://tests/tapak.tscn` | Selip telapak pada laju tetap |
| `KLIP=lari,tembak SISI=samping FOTO_DIR=/folder godot --path . res://tests/klip.tscn` | Deret pose tiap klip |
| `KAMERA=dekat DETIK=10 godot --write-movie a.avi --fixed-fps 60 --path . res://tests/film.tscn` | Video laga |

Memeriksa laganya:

| Perintah | Isi |
| --- | --- |
| `godot --headless --fixed-fps 60 --path . res://tests/tes.tscn` | Semua layar, karier, adu penalti, latihan |
| `godot --headless --fixed-fps 60 --path . res://tests/aturan.tscn` | Rebut, sapu, pelanggaran, gocek, geledek, kiper |
| `ROBOT=wajar TINGKAT=3 LAGA=4 godot --headless --fixed-fps 60 --path . res://tests/ukur_laga.tscn` | Statistik laga; robot: wajar, gocek, curang, serbu, sapu, diam, kosong untuk komputer lawan komputer |
| `MODE=penalti godot --headless --fixed-fps 60 --path . res://tests/ukur_tembak.tscn` | Berapa tembakan masuk per arah dan tenaga |
| `MOMEN=bebas,penalti,gocek FOTO_DIR=/folder godot --path . res://tests/momen.tscn` | Foto momen tertentu |

Suara dibuat oleh `tools/bikin_suara.py`. Model pemain dirapikan dan wajahnya dilukis oleh `tools/poles_glb.py`.

## Membangun APK

Setiap push ke `main` menjalankan GitHub Actions: Godot dipasang, tes pertandingan tanpa layar dijalankan,
lalu APK debug dibuat dan diterbitkan di Releases. Kunci `android/debug.keystore` hanya untuk APK uji;
rilis Play Store nanti memakai kunci rahasia terpisah.

## Lisensi aset

- Lihat CREDITS.md.
- Kode: milik pemilik repo.
