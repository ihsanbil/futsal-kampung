# Futsal Kampung

Game futsal 3D 5 lawan 5 untuk Android, dibuat dengan Godot 4.

## Isi MVP

- Arena indoor 40 x 20 m: lantai biru bergaris, gawang dengan jaring, tribun penonton.
- Dua tim 5 lawan 5 termasuk kiper. Tim merah dikendalikan kamu, tim biru oleh komputer.
- Kontrol sentuh: stik di kiri, empat tombol ikon di kanan.
- Bola memantul dan menggelinding, kiper menangkap dan menepis.
- Skor, waktu 2 x 5 menit, tendangan ke dalam, tendangan sudut, tendangan gawang.
- Menu ikon: Main, Latihan menembak, Atur (bantuan bidik, ukuran tombol, grafis).

## Kontrol

| Tombol | Pegang bola | Bertahan |
| --- | --- | --- |
| Stik kiri | Gerak dan giring | Gerak |
| Bola (merah) | Tahan untuk isi tenaga, lepas untuk menembak | Rebut bola |
| Panah (biru) | Oper ke arah stik | Ganti pemain |
| Panah ganda (ungu) | Umpan terobosan, tahan untuk umpan lambung | Tekel sapu |
| Petir (kuning) | Lari cepat | Lari cepat |

Di komputer: WASD atau panah untuk gerak, J tendang, K oper, L terobos, Shift lari, Esc jeda.

## Membangun APK

Setiap push ke `main` menjalankan GitHub Actions: Godot dipasang, tes pertandingan tanpa layar dijalankan,
lalu APK debug dibuat dan diterbitkan di Releases. Kunci `android/debug.keystore` hanya untuk APK uji;
rilis Play Store nanti memakai kunci rahasia terpisah.

## Lisensi aset

- Model pemain: Quaternius Universal Base Characters (CC0), gerakan dan kit dibuat sendiri.
- Kode: milik pemilik repo.
