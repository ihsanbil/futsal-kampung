# Kepala dari Humanoit

Skrip pembuat `assets/kepala/` (tidak ada di GitHub, lihat CREDITS.md). Yang ada di sini hanya kodenya, bukan data MetaHuman.

Urutan (Python dengan bpy, numpy, scipy, Pillow, meshoptimizer; `HUMANOIT` = folder data hasil Humanoit, `GAME` = folder proyek ini):

1. `kepala.py` resep wajah (`resep.py`) ditaruh di leher dan tengkorak pemain, 27 geseran bernama sama dengan kepala lama
2. `urai.py`, `susun_uv.py` membuka jaring jadi peta gambar, muka dapat bagian terbesar
3. `kepala_letak.py`, `panggang.py`, `masker.py`, `gigi.py`, `ringan.py`, `normal.py`, `bulumata.py` gambar kulit, alis, kumis, pori, gigi, dan jaring ringan
4. `rambut_kartu.py` 8 gaya rambut dari kartu helai, masing-masing dengan versi jauh (kartunya seperempat); garis rambutnya di `garisrambut.py`
5. `tulis.py kepala.glb`, `pasang.py`, lalu impor Godot dan `tools/bake_kepala.tscn` untuk versi jauh

Kalau folder `assets/kepala/` tidak ada, permainan memakai kepala lama dari `pemain.glb`. `KEPALA_LAMA=1` memaksa kepala lama untuk membandingkan.

Sesudah isi `assets/kepala/` berubah, jalankan `KUNCI_RILIS=... tools/kepala/kunci.sh tutup` lalu commit `kepala.terkunci`. Rakitan GitHub membukanya dengan rahasia `KUNCI_RILIS`. Folder aslinya tidak boleh di-commit.
