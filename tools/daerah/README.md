# Paket peta daerah

Jelajah memakai peta sungguhan. Satu kecamatan jadi satu paket `.f27` (sekitar 100 sampai 500 KB).

| Berkas | Tugas |
|---|---|
| `ambil_data.py` | mengambil bangunan, jalan, air, lahan, dan tempat umum dari Overture Maps untuk satu kotak wilayah |
| `bikin_paket.py` | mengubah data itu jadi paket yang dibaca `scripts/daerah.gd` |
| `kabupaten.py` | menjalankan keduanya untuk semua kecamatan satu kabupaten |
| `satukan.py` | menulis daftar paket yang sudah tersedia, dibaca game sebelum mengunduh |
| `daftar.py` | menulis daftar nama kecamatan yang bisa dicari di dalam game |

Sumber data: OpenStreetMap (ODbL), Microsoft dan Google (CC BY 4.0) lewat [Overture Maps](https://overturemaps.org).
Nama dan letak desa: paket npm [`geografis`](https://www.npmjs.com/package/geografis) (MIT).

```
pip install pyarrow requests shapely numpy
python tools/daerah/kabupaten.py 32.15 KERJA KELUAR
python tools/daerah/satukan.py KELUAR
cp KELUAR/*.f27 KELUAR/paket.bin web/daerah/      # tayang bersama situsnya
```
