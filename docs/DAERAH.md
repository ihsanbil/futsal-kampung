# Kampung sungguhan: peta kecamatan, transportasi, bangunan

Ide pemilik 30 Des 2026: kampungnya memakai peta daerah asli, pemain bebas mencari dan mengunduh kecamatannya sendiri, lalu
"sejauh apa pun, pasti pulang kampung". Tirtamulya (Karawang) ikut di dalam game, kecamatan lain diunduh.

## Peta
- Sumber: Overture Maps (OpenStreetMap, Microsoft, Google). Nama wilayah dari paket `geografis`. Kredit di `CREDITS.md`.
- Alatnya `tools/daerah/`. Hasilnya satu berkas `.f27` per kecamatan di `web/daerah/`, diunduh game dari haqstudio.my.id/daerah/. `web/uji/daerah.test.js` memeriksa daftar dan sidiknya.
- `daerah.gd` membaca, `hampar.gd` membangun petak 64 m di sekitar pemain (tiga tingkat rincian, dirakit di benang lain).
- Gang 27 tempat cerita sama di semua kecamatan; peta dikosongkan di `Daerah.GANG`.
- "Rumahku": ketuk rumah di peta besar, lalu "Jadikan rumahku". Hanya tersimpan di perangkat pemain, tidak pernah dikirim.
- [x] Layar cari dan unduh kecamatan (`cari_daerah.gd`, `unduh_daerah.gd`)
- [x] 30 kecamatan Karawang sudah jadi (14,6 MB)
- [x] Tempat umum: situs sendiri (dipilih pemilik 30 Des 2026). Batas Cloudflare 25 MB per berkas dan 20.000 berkas; se-Indonesia perlu tempat lain karena ukurannya
- [ ] Kecamatan lain se-Indonesia (perkiraan 3 sampai 3,5 GB, dibuat bertahap)
- [x] Kredit peta tampil di pojok peta besar
- [x] `tests/kecamatan.gd`: cari, unduh, batal, berkas rusak, pindah, dan Rumahku, dengan pelayan kecil di dalam tesnya

## Transportasi
- [x] Ojol dan taksi dipesan dari peta besar, datang menjemput, bisa dilewati (`tumpangan.gd`)
- [x] Angkot disetop di pinggir jalan, turun dengan "Kiri, Bang"
- [x] Motor pinjaman, helm terpasang sendiri; suara mesin ikut laju (`deru.gd`)
- [x] Pindah kecamatan (`merantau.gd`): sekabupaten naik angkot, sepulau naik bus, beda provinsi di Jawa naik kereta kalau ada rel, beda pulau naik pesawat. Adegan 5 sampai 6 detik, ketuk untuk melewati. Yang punya rumah di tujuan langsung tiba di rumahnya.
- Nama dan warna kendaraan buatan sendiri, bukan merek sungguhan. Uji: `tests/tumpangan.gd`.
- [ ] Bangunan bandara dan terminal yang bisa didatangi

## Bangunan
- [x] Rumah, ruko, warung, kios, swalayan, masjid menurut denah asli; cetakan dari Asia 3D Assets (CC BY 4.0, `tools/aset_asia.py`)
- [x] Sekolah dengan halaman upacara dan gerbang, pendopo balai desa, puskesmas, stasiun dengan peron
- [x] Pos ronda, saung sawah, pom bensin, gerobak bakso, becak ditaruh di tanah kosong (`tambahan_daerah.gd`)
- [x] Warga: petani, anak bermain, orang di depan rumah, pemotor, ojol

## Meringankan gambar
Diukur di mesin tanpa kartu grafis, milidetik per gambar. Angkanya bukan angka HP, yang berlaku perbandingannya.

| Tempat | Sebelum | Sesudah |
| --- | --- | --- |
| Tengah sawah, 960x540 | 23.332 | 2.087 |
| Jalan desa, 960x540 | 9.088 | 5.330 |
| Gang 27, 640x360 | 17.187 | 3.968 |

- Tembok (`bangunan.gdshader`) membaca tekstur 3 kali per piksel, tadinya sampai 9. Dipakai juga di stadion.
- Padi punya shader sendiri (`padi.gdshader`), semua hitungannya di titik; sekaligus bergoyang kena angin.
- Dari luar kampung, benda Gang 27 yang sudah tertutup kabut tidak digambar.
- Warga lebih dari sekitar 10 m memakai versi jauh yang dijahit jadi satu (`tools/bake_warga_jauh.gd`): titik badan yang dihitung tiap gambar 575 ribu jadi 47 ribu untuk sepuluh orang, panggilan gambarnya 73 jadi 16. Rupanya sama.
- [ ] Penghalang pandang (occluder), rincian bertingkat untuk barang kecil
- [ ] Dicoba di tablet dan laptop pemilik
