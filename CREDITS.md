# Kredit

- Tubuh pemain: MakeHuman (base mesh hm08, target bentuk tubuh, kerangka dan bobot default), aset dirilis CC0 1.0 (https://www.makehumancommunity.org). Dibentuk dan diekspor dengan tools/mh_build.py.
- Rambut pemain: Quaternius, Universal Base Characters, lisensi CC0 (https://quaternius.com).
- Jersey, sepatu, tekstur kulit, dan efek dibuat sendiri (tools/kit_mh.py, tools/poles_glb.py).
- Gerakan pemain: sebagian dari rekaman gerak CMU (lihat bawah), sisanya dibuat sendiri (tools/bake_gerakan.gd).
- Suara dibuat sendiri dengan sintesis (tools/bikin_suara.py).
- Huruf judul: Bowlby One, Vernon Adams, SIL Open Font License 1.1 (assets/font/OFL-BowlbyOne.txt).
- Huruf isi: Plus Jakarta Sans, Tokotype, SIL Open Font License 1.1 (assets/font/OFL-PlusJakartaSans.txt).
- Engine: Godot Engine (MIT).

## Gerak pemain (`assets/gerakan.res`, `tools/rekaman.json`)

Berjalan, berlari, menggiring, mundur, bergeser, berdiri, dan mengerem dipindahkan dari rekaman gerak orang asli:
The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
Dibaca lewat versi olahan paket dm_control (Google DeepMind). Klip lain dibuat sendiri di `tools/bake_gerakan.gd`.

## Bahan permukaan dan langit (`assets/bahan/`)

Dibuat sendiri oleh `tools/bikin_bahan.py`, tanpa foto atau aset pihak lain.
