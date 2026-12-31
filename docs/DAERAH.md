# Kampung sungguhan: peta kecamatan, transportasi, bangunan

Ide pemilik 30 Des 2026: kampungnya memakai peta daerah asli, pemain bebas mencari dan mengunduh kecamatannya sendiri, lalu
"sejauh apa pun, pasti pulang kampung". Keputusan 31 Des 2026: peta awalnya buatan sendiri (Kampung 27), kecamatan asli
hanya tambahan, dan tiap kecamatan membawa penantang futsal serta misinya sendiri. Tirtamulya ikut di dalam game, sisanya diunduh.

## Peta awal: Kampung 27
- [x] `tools/daerah/rancang.py` menggambar petanya: 3 x 2,4 km, 14 desa, sungai, rel, danau, 52 km jalan, 5.235 rumah. Tidak memakai data peta asli.
- [x] Bentuk berkasnya sama dengan paket kecamatan, jadi semua yang jalan di kecamatan juga jalan di sini (angkot, ojol, Rumahku, dan lainnya).

## Kecamatan tambahan: penantang dan misi
- [x] Lapangan semen di enam desa terdekat (`tambahan_daerah.gd` mencari tanah kosongnya, `hampar.gd` membangunnya)
- [x] Tiap lapangan ada kaptennya. Urutannya: lapor ke Pak Lurah, laga desa pertama, misi dan laga berselang-seling, antar undangan, final di GOR
- [x] 11 macam misi (`cerita_daerah.gd`), dipilih dan diacak dari kode kecamatannya, tempatnya dari jalan, sekolah, dan balai di peta itu
- [x] Makin banyak kecamatan yang ditaklukkan, lawannya makin kuat. Piala dan tahapnya tampil di layar pilih kecamatan
- [x] Kemajuannya hanya di perangkat (`user://tantangan.json`), karena kecamatan pilihan bisa menunjuk tempat tinggal
- [x] Di Kampung 27 hanya ada laga antar desa; misinya sudah ada di cerita utama
- [x] `tests/tantangan.gd`: semua 31 peta diperiksa susunannya, dan robot memainkan satu kecamatan dari tamu sampai juara

## Peta kecamatan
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
- [x] Utara di atas, seperti peta di HP (peta aslinya diputar supaya pas dengan Gang 27)
- [x] Tidak ada rumah atau pagar di badan jalan (`tools/daerah/minggir.py`); 31 peta dipindai
- [x] Paket yang sudah diunduh diperbarui sendiri kalau di web ada yang baru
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
