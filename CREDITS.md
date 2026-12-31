# Kredit

**FUTSAL 27 dibuat oleh Bilhaqtech.**

- Tubuh pemain: MakeHuman (base mesh hm08, target bentuk tubuh, kerangka dan bobot default), aset dirilis CC0 1.0 (https://www.makehumancommunity.org). Dibentuk dan diekspor dengan tools/mh_build.py.
- Foto kulit, rambut, alis, bulu mata, mata, gigi, kaos, dan celana, serta bentuk dasar kaki dan sepatu: MakeHuman, CC0 1.0, lewat paket npm ara3d-data
  (Data Collection AB, Joel Palmius, Jonas Hauquier). Dirakit jadi pemain futsal dengan tools/bikin_pemain.py.
- Ekspresi wajah dan target bentuk badan: MakeHuman/MPFB, CC0 1.0, lewat paket pip anny (NAVER, Apache 2.0).
- Motif jersey dan efek dibuat sendiri.
- Gerakan pemain: sebagian dari rekaman gerak CMU (lihat bawah), sisanya dibuat sendiri (tools/bake_gerakan.gd).
- Efek suara, penonton, dan musik: dirakit dari rekaman CC0, lihat daftar di bawah.
- Komentator Gilang dibuat dengan ElevenLabs (https://elevenlabs.io), suara "Gilang - Punchy and Raspy". Dibuat dengan akun gratis: hanya untuk pemakaian nonkomersial.
- Komentator kedua dibacakan mesin suara Supertonic 3 (Supertone Inc., kode berlisensi MIT, model Open RAIL-M) lewat sherpa-onnx (Apache 2.0), dari naskah tools/komentar/naskah.py.
- Huruf judul: Bowlby One, Vernon Adams, SIL Open Font License 1.1 (assets/font/OFL-BowlbyOne.txt).
- Logo Haq Studio di web milik pembuat game ini; tulisannya digambar dari huruf Inter, Copyright 2016 The Inter Project Authors, lisensi SIL OFL 1.1.
- Ikon di web: Phosphor Icons, Copyright (c) 2023 Phosphor Icons, lisensi MIT. Lambang TikTok, Instagram, YouTube, dan GitHub: Simple Icons, CC0 1.0; mereknya milik masing-masing.
- Huruf kapur di web: Kalam, Indian Type Foundry, SIL Open Font License 1.1. Huruf isi di web dan game: Barlow, Jeremy Tribby, SIL Open Font License 1.1.
- Huruf isi: Plus Jakarta Sans, Tokotype, SIL Open Font License 1.1 (assets/font/OFL-PlusJakartaSans.txt).
- Gerak jari tangan: Handcraft, Copyright (c) 2026 Kevin Ngo, lisensi MIT (assets/LISENSI-Handcraft.txt, https://github.com/kevintngo/handcraft).
  Dipindahkan ke kerangka pemain dengan tools/bake_tangan.gd.
- Pembuat video gol (`native/`, `assets/video/`): OpenH264 2.4.1, Copyright (c) 2013 Cisco Systems, lisensi BSD dua pasal (assets/LISENSI-OpenH264.txt),
  dan vo-aacenc 0.1.3, Copyright 2003-2010 VisualOn, lisensi Apache 2.0 (assets/LISENSI-vo-aacenc.txt). Sumbernya tidak diubah, dirakit dengan native/bangun.sh.
  Suara komentator di video itu hanya dari komentator kedua; rekaman ElevenLabs tidak dipakai karena videonya bisa saja menghasilkan uang.
- Engine: Godot Engine (MIT).

## Suara dan musik (`assets/suara/`, `assets/musik/`)

Suara membuka pack (`sobek`, `kartu`) dibuat dari derau oleh `tools/bikin_suara_kartu.py`, tanpa rekaman.
Bahan lainnya rekaman CC0 1.0 (domain publik), dirakit dengan `tools/bikin_suara.py` dan `tools/bikin_musik.py`:

- Alat musik: Versilian Community Sample Library (https://github.com/sgossner/VCSL) dan VSCO 2 Community Edition (https://github.com/sgossner/VSCO-2-CE), Versilian Studios
- Tendangan, bola, dan badan dari freesound.org: 515908 (padpad), 521825 (purchasing102), 816823 (Luisa_Sanchez), 543179 (1skyland), 514989 (ToastHatter), 504617 (NeoSpica), 514640, 543167 (1skyland), 445673 (CrownieYT), 346694 (deleted_user_2104797), 395331 (ihitokage), 264378 (HowardV)
- Penonton dari freesound.org: 829456 (Philipp Feit), 528799 (D.jones), 494362 (Sandermotions), 324892 (deleted_user_2104797), 264291 (joedeshon), 484513 (neilraouf), 488472 (IENBA), 678540 (mglennsound)
- Suara kampung (`tools/bikin_suara_desa.py`) dari freesound.org, semuanya CC0: bel sepeda 536554 (gis_sweden) dan 188032 (AntumDeluge), ayam 233098 (JarredGibb), klakson 329612 (LOVEBURD), cebur 807962 (Logicogonist)
- Dari opengameart.org: "100 CC0 metal and wood SFX" (rubberduck), "Footsteps" (GboxMikeFozzy), "Applause in a large hall or church" (eXpl0it3r)
- Decit sepatu dan desir jaring dibuat dengan sintesis

## Gerak pemain (`assets/gerakan.res`, `tools/rekaman.json`)

Berjalan, berlari, menggiring, mundur, bergeser, berdiri, dan mengerem dipindahkan dari rekaman gerak orang asli:
The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
Dibaca lewat versi olahan paket dm_control (Google DeepMind). Klip lain dibuat sendiri di `tools/bake_gerakan.gd`.

## Wajah pemain dan warga (`assets/kepala/`, di GitHub hanya ada versi terkunci)

FUTSAL 27 uses Unreal® Engine. Unreal® is a trademark or registered trademark of Epic Games, Inc. in the United States of America and elsewhere.

Unreal® Engine, Copyright 1998 - 2026, Epic Games, Inc. All rights reserved.

Bentuk, mata, gigi, dan warna kulit wajah berasal dari data karakter MetaHuman (Epic Games), disusun dengan Humanoit (kode MIT, https://github.com/azakhary/humanoit) dan diolah `tools/kepala/`.
Rambut, alis, kumis, dan bulu mata dibuat sendiri. Berkasnya hanya ikut di dalam game yang sudah jadi, tidak dibagikan terpisah, dan tidak boleh dikeluarkan dari game.
Komponen Epic Games diberikan apa adanya, tanpa pernyataan, jaminan, syarat, atau tanggung jawab apa pun sejauh dibolehkan hukum.
Orang yang merakit dari kode di sini tanpa berkas itu mendapat wajah MakeHuman (CC0).

## Bahan permukaan dan langit (`assets/bahan/`)

Dibuat sendiri oleh `tools/bikin_bahan.py`, tanpa foto atau aset pihak lain.

## Barang kampung dan pinggir lapangan (`assets/barang/`)

Sepeda, skuter, kursi, ember, sayur, dan barang lain dari "NVIDIA PhysicalAI SimReady Assets", NVIDIA Corporation, lisensi CC BY 4.0
(https://huggingface.co/datasets/nvidia/simready-assets). Diringankan dan diubah bahannya dengan `tools/aset_simready.py`; rinciannya di `assets/LISENSI-SimReady.txt`.

## Kendaraan, bangunan, dan helm (`assets/asia/`)

Angkot, pikap, mobil, bus, becak, motor bebek, gerobak bakso, helm, tas antaran, rumah, ruko, masjid, warung, kios, pos ronda, saung, lapak, joglo, dan pom bensin
dari "Asia 3D Assets" karya Pandhu Wibowo dan para penyumbangnya, lisensi CC BY 4.0 (https://github.com/PandhuWibowo/asia-3d-assets).
Diubah dengan `tools/aset_asia.py`: bahan polos digabung, warna cat diganti, dan bangunannya memakai bahan tembok game ini. Rinciannya di `assets/LISENSI-Asia3D.txt`.
Foto kayu dan genteng di dalamnya dari Poly Haven (CC0).

## Gerobak, warung, pohon, dan perabot kampung (`assets/kampung/`)

Aset 3D oleh chalidade, https://github.com/chalidade/character-3d

Sudah diubah: disederhanakan, gambar bahannya digabung jadi satu lembar, dan tulisan papannya diganti, semua lewat `tools/aset_kampung.py`.
Boleh dipakai dan dibagikan gratis termasuk di karya komersial asal kreditnya ikut; aset 3D-nya sendiri tidak boleh dijual. Teks lengkapnya di `assets/LISENSI-chalidade.txt`.

## Peta daerah (`assets/daerah/`)

Letak jalan, rumah, sawah, kali, rel, dan tempat umum: Data peta (c) kontributor OpenStreetMap (ODbL, https://www.openstreetmap.org/copyright),
Microsoft, dan Google (CC BY 4.0), lewat Overture Maps Foundation (https://overturemaps.org). Tempat umum dari Overture Places (CDLA Permissive 2.0 dan Apache 2.0, https://docs.overturemaps.org/attribution).
Diolah `tools/daerah/`; isi berkasnya tetap di bawah ODbL.
Nama desa dan kecamatan: paket npm `geografis` 1.3.2 (MIT).
