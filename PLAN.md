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
| Lemari piala, target, riwayat, pemain hebat | `layar/lemari.gd`, data di `scripts/klub.gd` | selesai |

## Urutan berikutnya
1. Taktik bola mati, tendangan bebas, mabar ikut mengirim wajah dan kemampuan (`Mabar.rapikan`).
2. Contoh foto wajah baru sudah dikirim ke pemilik; ubah kalau ada masukan.
3. Ganti nama jadi FUTSAL 27: `project.godot`, `export_presets.cfg` (nama saja), `tools/bikin_papan.py`, ikon, README, judul di `.github/workflows/apk.yml`,
   lalu gambar ulang `assets/menu/latar.jpg` (`tools/bake_latar.tscn`, `tools/olah_latar.py`).
4. `tests/foto.gd` dan `tests/tes.gd` masih menyebut layar lama "cepat"; ganti ke "vs" dan "susunan".
5. Versi 1.0 / kode 18, semua tes, APK, centang RENCANA, tulis `docs/RILIS.md`.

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
tools/uji/tes.sh jauh jaga lancar atur otak tapak mulus tangan komentar ulangan
tools/uji/tes.sh aksi aturan gaya tes
tools/uji/macet.sh 1
tools/uji/mabar.sh 0      # selesai dulu, baru mabar.sh 1
R=1920x864 tools/uji/menu.sh beranda vs susunan
```
