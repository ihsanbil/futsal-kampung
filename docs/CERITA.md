# Cerita dan misi Jelajah Kampung
Permintaan pemilik 30 Des 2026: cerita dan misi diperbanyak supaya tidak cepat tamat, alurnya jelas, dan kampungnya bebas dijelajahi. Isinya di `scripts/cerita.gd`, mesinnya di `scripts/misi.gd`.

## Alur satu bab
```
Cerita 1 > usir preman > Laga 1 > Cerita 2 > Laga 2 > Cerita 3 > Laga 3 > Cerita 4 > Laga 4 > Cerita 5 + 4 ujian > Bos > baju baru > bab berikutnya
```
- Laga ke-n baru terbuka kalau cerita ke-n selesai. Jadi selalu ada satu tujuan yang jelas, tertulis di layar dan ditunjuk radar.
- Semuanya boleh ditinggal kapan saja: jalan-jalan, kerja sampingan, cari kartu, naik sepeda.
- Enam bab, 30 misi cerita, 30 laga, 24 ujian.

## Alur satu misi
1. **Mulai** dari satu orang bertanda huruf C di peta. Ia bilang masalahnya dalam dua atau tiga kalimat.
2. **Langkah** satu per satu. Tiap langkah: satu tujuan, satu tempat yang ditunjuk radar, satu cara gagal kalau ada.
3. **Gagal** mengulang dari langkah itu, bukan dari awal.
4. **Selesai** dengan satu hal yang berubah: orang baru di tim, barang baru, atau keadaan lapangan.

Aturan menulis misi baru:
- Tiap misi punya alasan dari cerita. Tidak ada misi yang hanya "ambil 10 barang".
- Dua misi berurutan tidak memakai permainan utama yang sama.
- Kalimat paling panjang dua baris di layar HP. Bahasa sehari-hari.
- Langkah yang berwaktu dihitung dari jarak jalan sungguhan, bukan angka karangan.

## Jenis langkah
`temui` orang, `tanya` beberapa orang, `ke` tempat, `ambil` barang, `ayam` ditangkap, `balap` sepeda, `keliling` titik berwaktu, `ikuti` tanpa ketahuan, `buru` orang yang lari, `kawal`, `sasaran` ditendang bola, `juggling`, `oper`, `lawan` berantem, `adegan`, `gelap` (waktu berlalu).

## Mesinnya (`misi.gd`)
- `mulai(jelajah, isi)` menerima satu misi dari `cerita.gd`, lalu menjalankan `isi["langkah"]` berurutan. Tiap langkah satu Dictionary; `"j"` jenisnya, `"o"` orangnya, `"t"` kalimat tujuan, `"k"` percakapan, `"taruh"` memindah orang untuk adegan berikutnya.
- Menambah misi cukup di `cerita.gd`. Menambah jenis langkah berarti mengisi tiga tempat di `misi.gd`: persiapan (`_mulai`), jalannya tiap saat (`langkah`), dan kalimat tujuannya.
- Yang diburu lari lagi sampai dua kali saat hampir tertangkap; pembalap menyesuaikan jarak, jadi balapannya tidak pernah selesai di awal.
- Diuji `tests/misi.gd`: robot menamatkan semua misi seperti pemain, tanpa jalan pintas. `BAGIAN=2` satu bab, `NOMOR=1` satu misi, `BAGIAN=kerja` kerja sampingan, `BAGIAN=alur` urutan enam bab.

## Garis cerita
| Bab | Soalnya | Misi |
| --- | --- | --- |
| 1 Gang 27 | Tim gang belum lengkap, kaptennya cedera | Bola Dodo, Lutut Bang Ujang, Kurang Satu Orang, Jaring Bolong, Foto Lama Pak Haji |
| 2 Antar-RT | Lapangan mau dijual Juragan Tohir | Papan Merah, Patungan, Kas Hilang, Utang Jono, Dodo Hilang |
| 3 Kelurahan | Tim diganggu orang suruhan Juragan | Sepatu Hilang, Video Neng Ayu, Angkot Mogok, Codet, Ronda Malam |
| 4 Kecamatan | Mencari bukti lapangan milik warga | Surat Tua, Separuh Lagi, Tanda Tangan, Musyawarah, Pelatih dari Kota |
| 5 Kota | Tim hampir pecah menjelang GOR | Ongkos, Kapten Lama, Sepatu Dodo, Amplop, Nobar |
| 6 Nasional | Menepati janji Pak Haji di arena | Bus yang Tidak Dinaiki, Latihan Subuh, Juragan, Surat Dodo, Pamit |

## Kerja sampingan (bisa diulang, sepuluh tingkat)
Antar pesanan (Mak Yati), balap sepeda (Mas Bejo), tangkap ayam (Mang Karta), ngamen juggling (Bu Lastri), ronda (Hansip Udin), duel (Codet). Ditambah 27 kartu emas yang tersebar.

## Pemain online
Satu kampung diisi sampai 16 pemain. Misi tetap milik masing-masing: yang lain melihat pemainnya, bukan misinya. Lihat bagian Pemain online di `docs/JELAJAH.md`.

## Kecamatan tambahan
Tiap kecamatan yang diunduh punya cerita pendeknya sendiri, dua belas tahap, disusun dari petanya (`cerita_daerah.gd`, dijalankan `tantangan.gd`).
Tokohnya tetap: Bu Wati, Pak Lurah Hadi, Pak Guru Hendra, Lilis, Kakek Min, dan enam kapten desa. Cerita Gang 27 tidak ikut maju di sini.
Penandanya di peta hijau toska: M untuk misi, L untuk laga.
