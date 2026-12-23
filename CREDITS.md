# Kredit

**Futsal Kampung dibuat oleh Bilhaqtech.**

- Tubuh pemain: MakeHuman (base mesh hm08, target bentuk tubuh, kerangka dan bobot default), aset dirilis CC0 1.0 (https://www.makehumancommunity.org). Dibentuk dan diekspor dengan tools/mh_build.py.
- Foto kulit, rambut, alis, bulu mata, mata, gigi, kaos, celana, dan sepatu: MakeHuman, CC0 1.0, lewat paket npm ara3d-data
  (Data Collection AB, Joel Palmius, Jonas Hauquier). Dirakit jadi pemain futsal dengan tools/bikin_pemain.py.
- Ekspresi wajah dan target bentuk badan: MakeHuman/MPFB, CC0 1.0, lewat paket pip anny (NAVER, Apache 2.0).
- Motif jersey dan efek dibuat sendiri.
- Gerakan pemain: sebagian dari rekaman gerak CMU (lihat bawah), sisanya dibuat sendiri (tools/bake_gerakan.gd).
- Efek suara dibuat sendiri dengan sintesis (tools/bikin_suara.py).
- Suara komentator dibuat dengan ElevenLabs (https://elevenlabs.io), suara "Gilang - Punchy and Raspy". Dibuat dengan akun gratis: hanya untuk pemakaian nonkomersial.
- Huruf judul: Bowlby One, Vernon Adams, SIL Open Font License 1.1 (assets/font/OFL-BowlbyOne.txt).
- Huruf isi: Plus Jakarta Sans, Tokotype, SIL Open Font License 1.1 (assets/font/OFL-PlusJakartaSans.txt).
- Gerak jari tangan: Handcraft, Copyright (c) 2026 Kevin Ngo, lisensi MIT (assets/LISENSI-Handcraft.txt, https://github.com/kevintngo/handcraft).
  Dipindahkan ke kerangka pemain dengan tools/bake_tangan.gd.
- Engine: Godot Engine (MIT).

## Gerak pemain (`assets/gerakan.res`, `tools/rekaman.json`)

Berjalan, berlari, menggiring, mundur, bergeser, berdiri, dan mengerem dipindahkan dari rekaman gerak orang asli:
The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
Dibaca lewat versi olahan paket dm_control (Google DeepMind). Klip lain dibuat sendiri di `tools/bake_gerakan.gd`.

## Bahan permukaan dan langit (`assets/bahan/`)

Dibuat sendiri oleh `tools/bikin_bahan.py`, tanpa foto atau aset pihak lain.
