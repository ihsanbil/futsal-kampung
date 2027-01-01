# Konsep penghasilan FUTSAL 27

Untuk dibahas dulu. Belum ada yang disetujui atau dikerjakan. Dikerjakan sesudah game lolos di Google Play.
Versi pertama di Play tetap tanpa iklan dan tanpa jualan, supaya pemeriksaannya sederhana.

## Aturan main kita
1. Yang dijual cuma penampilan. Tidak ada yang membuat pemain lebih kuat, jadi Ranked tetap adil.
2. Gacha tetap dari koin hasil main, tidak pernah dibayar uang.
3. Tidak ada iklan saat laga berjalan.
4. Yang tidak bayar tetap bisa menamatkan semua isi game.

## Sumbernya

| Urutan | Apa | Isinya | Usulan harga |
| --- | --- | --- | --- |
| 1 | Iklan berhadiah | Pemain memilih sendiri menonton iklan: koin laga jadi dua kali, atau satu hadiah harian tambahan. Paling banyak 5 sehari, tidak muncul di 3 laga pertama | gratis |
| 2 | Paket Pendukung | Sekali beli: iklan hilang tapi hadiahnya tetap bisa diambil, lencana "Pendukung" di nama, satu seragam khusus | Rp25.000 |
| 3 | Pass Musim | Jalur hadiah 30 tingkat yang sudah ada ditambah jalur kedua: seragam, sepatu, selebrasi, bingkai nama, cat motor. Jalur gratis tetap ada. Satu musim 6 minggu | Rp29.000 |
| 4 | Langganan "FUTSAL 27 Plus" (permintaan pemilik, 1 Jan 2027) | Selama berlangganan: tanpa iklan, Pass Musim ikut terbuka, satu seragam khusus tiap bulan. Seragam yang sudah didapat tidak ditarik saat berhenti | Rp25.000 sebulan |
| 5 | Barang satuan di Toko Olahraga Bintang | Seragam atau sepatu khusus, bisa dicoba dulu di badan | Rp5.000 sampai Rp20.000 |
| 6 | Papan sponsor asli | Papan pinggir lapangan dan warung di kampung disewa usaha sungguhan. Bukan judi, rokok, atau minuman keras | nego |
| 7 | Donasi Saweria | Tetap di web saja | bebas |

Saran: mulai dari 1 dan 2, ukur sebulan, baru Pass Musim, dan langganan paling akhir. Langganan menagih tiap bulan, jadi isinya harus rutin bertambah.

## Hitungan kasar
Ini perkiraan, bukan janji. Angka yang diandaikan: 1.000 pemain aktif sehari, 30% menonton 3 iklan, kurs Rp16.500.

| Sumber | Hitungan | Kira-kira |
| --- | --- | --- |
| Iklan | 900 tontonan sehari, bayaran $1 sampai $3 per 1.000 tontonan | Rp15.000 sampai Rp45.000 sehari |
| Pass Musim | 5.000 pemain sebulan, 1% beli, dipotong Google 15% | Rp1,2 juta semusim |
| Paket Pendukung | 5.000 pemain, 1% beli, dipotong Google 15% | Rp1,1 juta sekali |

Bayaran iklan $1 sampai $3 itu perkiraan umum untuk Indonesia dari satu tulisan ([sumber](https://coreloopsconsulting.substack.com/p/ad-revenue-in-mobile-games)). Angka pastinya baru ketahuan dari akun iklan kita sendiri.
Jadi penghasilannya baru terasa kalau pemainnya puluhan ribu. Menambah pemain lebih penting daripada menambah jualan.

## Yang wajib dari Google
- Barang digital di versi Play harus dibayar lewat Google Play, tidak boleh diarahkan ke Saweria atau transfer ([aturan pembayaran](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en)).
- Potongan Google 15% untuk $1 juta pertama setahun. Tarif baru mulai 10% sedang diterapkan bertahap per negara, tanggal untuk Indonesia belum saya temukan ([potongan](https://support.google.com/googleplay/android-developer/answer/112622?hl=en), [tarif baru](https://support.google.com/googleplay/android-developer/answer/16954621?hl=en)).
- Barang acak yang dibeli dengan uang wajib menampilkan peluangnya sebelum dibeli ([pembayaran](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en)). Kita hindari: gacha tidak dijual.
- Umur sasaran kita 13 tahun ke atas. Iklan untuk remaja disetel tidak mengikuti data pribadi ([AdMob, perlakuan umur](https://support.google.com/admob/answer/6219315?hl=en)). Kalau anak di bawah 13 ikut jadi sasaran, aturannya jauh lebih ketat ([Families](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en)).
- Label umur Indonesia (IGRS) masih dalam penundaan menurut berita terakhir, akan aktif lagi ([Metro TV](https://www.metrotvnews.com/read/k8oCQjr0-kemkomdigi-pastikan-reaktivasi-igrs-rampung-2026)). Cek lagi sebelum mulai berjualan.

## Izin aset
- Aset 3D chalidade boleh dipakai di game komersial, tapi asetnya sendiri tidak boleh dijual. Jadi jangan jadi barang jualan.
- Wajah dari MetaHuman gratis selama penghasilan di bawah $1 juta ([lisensi MetaHuman](https://www.metahuman.com/license)). Pemilik tetap perlu mengecek formulir rilis Epic sebelum mulai berjualan.
- Suara Gilang dibuat dengan akun ElevenLabs gratis, yang tidak boleh dipakai untuk mencari uang. Naik paket sesudahnya tidak cukup: rekamannya harus dibuat ulang selama paketnya berbayar ([ElevenLabs](https://elevenlabs.io/docs/help-center/legal/can-i-publish-the-content-i-generate-on-the-platform)). **Wajib beres sebelum ada iklan atau jualan.** Pilihan gratisnya: pakai suara komentator kedua saja.
- Aset CC BY tetap harus dicantumkan (`CREDITS.md`).

## Pekerjaan kalau disetujui
1. Beres dulu: suara komentator, formulir Epic, akun pembayaran di Play Console dan akun AdMob (dibuat pemilik).
2. Pembelian diperiksa server kita ke Google, barang masuk ke akun. Ganti HP tidak hilang, pembelian palsu ditolak.
3. Iklan berhadiah dan Paket Pendukung, hanya di versi Play. APK dari web tetap tanpa iklan.
4. Ganti teks yang sudah tidak cocok: "gratis dan tanpa iklan" di web, "tidak ada yang dijual dengan uang" di Bantuan, "tidak memasang iklan" di kebijakan privasi, juga formulir Data safety dan "Contains ads" di Play Console.
5. Uji dengan akun penguji Google, baru dibuka untuk semua.

## Yang perlu dipilih pemilik
1. Setuju cuma menjual penampilan, tidak menjual kekuatan?
2. Harga di atas cocok atau mau diubah?
3. APK dari web tetap tanpa iklan, atau disamakan?
