# Futsal Kampung

Game futsal 3D 5 lawan 5 untuk Android, dibuat dengan Godot 4.

**Dari gang ke arena nasional.** Kamu memegang tim kampung, mulai dari Piala antar-RT di gang belakang
rumah sampai Piala nasional di arena. Warga yang menonton ikut menentukan: makin bagus mainmu, makin
ramai mereka, dan dukungan penuh membuka tendangan geledek.

## Yang membuatnya beda

- **Semangat warga.** Operan yang sampai, rebutan bola, dan tepisan mengisi cincin di sekeliling tombol
  TEMBAK. Kalau penuh, tahan tombol itu lebih dari setengah tenaga untuk tendangan geledek.
- **Lawan punya gaya main.** Main keras, oper cepat, tembak jauh, atau bertahan rapat. Layar karier
  memberi tahu gayanya dan cara menghadapinya.
- **Latih tim.** Koin dari laga dan misi dipakai menaikkan lari, tembakan, rebutan, dan kiper.
- **Seragam sendiri.** Warna, lima motif jersey, logo, nama, dan nomor punggung.
- Tiga lapangan: gang kampung saat sore, GOR berlantai kayu, arena nasional.
- Karier 5 tingkat, tanding cepat, tiga latihan, dan misi harian.

## Kontrol

| Tombol | Pegang bola | Bertahan |
| --- | --- | --- |
| Stik kiri | Gerak dan giring | Gerak |
| TEMBAK (merah) | Tahan untuk isi tenaga, lepas untuk menembak | REBUT |
| OPER (biru) | Oper ke arah stik | GANTI pemain |
| TEROBOS (hijau) | Umpan terobosan, tahan untuk umpan lambung | SAPU |
| LARI (kuning) | Lari cepat | Lari cepat |

Di komputer: WASD atau panah untuk gerak, J tendang, K oper, L terobos, Shift lari, Esc jeda.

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

Suara dibuat oleh `tools/bikin_suara.py`. Model pemain dirapikan dan wajahnya dilukis oleh `tools/poles_glb.py`.

## Membangun APK

Setiap push ke `main` menjalankan GitHub Actions: Godot dipasang, tes pertandingan tanpa layar dijalankan,
lalu APK debug dibuat dan diterbitkan di Releases. Kunci `android/debug.keystore` hanya untuk APK uji;
rilis Play Store nanti memakai kunci rahasia terpisah.

## Lisensi aset

- Lihat CREDITS.md.
- Kode: milik pemilik repo.
