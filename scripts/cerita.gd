extends RefCounted
## Naskah Jelajah Kampung: 30 misi cerita dan kerja sampingan. Hanya isi; yang menjalankannya misi.gd.
## Alur dan aturan menulisnya ada di docs/CERITA.md.
##
## Satu langkah: {"j": jenis, ...}. Kunci yang dipakai bersama:
##   o orang, k kata-kata [[siapa, kalimat], ...], t tulisan tujuan, laju batas waktu dihitung dari jarak / laju (m/detik),
##   sepeda pinjaman ditaruh di dekat pemain, detik batas waktu langsung, bawa barang di tangan, taruh {nama: [tempat, arah]} memindahkan orang.
## Di dalam k: ["?", [[tulisan tombol, kunci], ...], {kunci: k lain}] berarti pemain memilih.

const Denah = preload("res://scripts/denah.gd")
const AKU := "Aku"

const MISI := [
	# ============================================================== bab 1
	[
		{"judul": "Bola Dodo", "dari": "Dodo", "langkah": [
			{"j": "temui", "o": "Dodo", "k": [["Dodo", "Bang! Bolaku masuk kebun Pak Haji. Aku takut, ada yang jaga."], [AKU, "Siapa yang jaga?"], ["Dodo", "Mang Karta. Galak. Ambilin, ya, Bang?"]]},
			{"j": "temui", "o": "Mang Karta", "k": [["Mang Karta", "Oh, jadi itu bola temanmu? Pagar bambuku jebol, ayamku keluar semua!"], [AKU, "Maaf, Mang. Biar saya tangkapkan."], ["Mang Karta", "Tiga ekor. Kalau balik semua, bolanya boleh kamu bawa."]]},
			{"j": "ayam", "n": 3},
			{"j": "temui", "o": "Mang Karta", "k": [["Mang Karta", "Gesit juga kamu. Nih, bolanya. Lain kali tendangnya ke gawang, jangan ke bayam."]]},
			{"j": "temui", "o": "Dodo", "bawa": "bola", "k": [["Dodo", "Bolaku! Makasih, Bang!"], ["Dodo", "Bang Ujang lagi cari orang buat main di lapangan. Abang ikut, dong."], ["Dodo", "Kalau Abang menang, aku yang pertama sorak."]]},
		]},
		{"judul": "Lutut Bang Ujang", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Aduh, lututku kumat. Bengkak lagi."], [AKU, "Perlu es, Bang?"], ["Bang Ujang", "Mak Yati punya es batu. Panas begini cepat cair, jadi larinya yang benar."]]},
			{"j": "temui", "o": "Mak Yati", "k": [["Mak Yati", "Es buat Ujang? Dari dulu anak itu tidak mau istirahat."], ["Mak Yati", "Nih. Lari, ya, nanti keburu jadi air."]]},
			{"j": "temui", "o": "Bang Ujang", "t": "Antar es ke Bang Ujang", "bawa": "kresek", "laju": 4.7, "gagal": "Esnya keburu cair", "k": [["Bang Ujang", "Ah, enak. Makasih."], ["Bang Ujang", "Dulu aku kapten di sini. Sekarang lari sepuluh langkah saja sudah pincang."], ["Bang Ujang", "Tim ini butuh kaki yang masih sehat. Mau pegang ban kaptennya?"],
				["?", [["Mau, Bang", "a"], ["Aku belum pantas", "b"]], {"a": [["Bang Ujang", "Nah, begitu. Jangan bikin malu, ya."]], "b": [["Bang Ujang", "Dulu aku juga bilang begitu. Pakai saja."]]}]]},
		]},
		{"judul": "Kurang Satu Orang", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Tim kita baru empat. Lawan berikutnya mainnya keras, kita butuh orang."], ["Bang Ujang", "Coba tanya Kang Dadang. Badannya besar, tapi susah dibujuk."]]},
			{"j": "temui", "o": "Kang Dadang", "k": [["Kang Dadang", "Main futsal? Boleh. Tapi aku cuma mau setim sama orang yang bolanya lengket."], ["Kang Dadang", "Juggling dua belas kali. Aku yang hitung."]]},
			{"j": "juggling", "n": 12, "pas": 0.19, "o": "Kang Dadang"},
			{"j": "adegan", "o": "Kang Dadang", "k": [["Kang Dadang", "Dua belas. Oke, aku jaga belakang."], ["Kang Dadang", "Buat sayapnya, ajak Andre. Anak sepeda itu larinya kencang."]]},
			{"j": "temui", "o": "Andre", "k": [["Andre", "Ikut tim kamu? Hmm. Kalahkan aku balap dulu, baru aku percaya."]]},
			{"j": "balap", "o": "Andre", "jalur": "kali", "kuat": 0.25},
			{"j": "adegan", "o": "Andre", "k": [["Andre", "Kakimu kuat juga. Oke, aku ikut. Tapi jangan suruh aku jadi kiper."]]},
		]},
		{"judul": "Jaring Bolong", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Lihat gawang itu. Jaringnya bolong, gol saja jadi bahan debat."], ["Bang Ujang", "Pak Slamet di sawah punya jaring bekas. Jauh, pakai sepeda saja."]]},
			{"j": "temui", "o": "Pak Slamet", "k": [["Pak Slamet", "Jaring ada, Nak. Tapi burung-burung itu makan padiku terus."], ["Pak Slamet", "Kamu jago nendang, kan? Kenai kaleng-kaleng itu. Suaranya bikin burung kabur."]]},
			{"j": "sasaran", "t": "Tendang bola ke kaleng", "benda": "kaleng", "di": [Vector3(1.2, 0.95, -90.5), Vector3(7.0, 0.95, -94.0), Vector3(3.2, 0.95, -98.5)]},
			{"j": "temui", "o": "Pak Slamet", "k": [["Pak Slamet", "Hahaha, kabur semua! Ini jaringnya. Ikat yang kencang."]]},
			{"j": "ke", "t": "Pasang jaring di gawang", "ke": Vector2(-18.4, 1.6), "r": 1.6, "bawa": "jaring", "gerak": "pungut"},
			{"j": "adegan", "o": "Bang Ujang", "k": [["Bang Ujang", "Nah, sekarang kelihatan seperti lapangan sungguhan."]]},
		]},
		{"judul": "Foto Lama Pak Haji", "dari": "Pak Haji Darmo", "langkah": [
			{"j": "temui", "o": "Pak Haji Darmo", "k": [["Pak Haji Darmo", "Nak, tolong. Map fotoku jatuh, isinya terbang ke mana-mana."], ["Pak Haji Darmo", "Lima lembar. Anginnya tadi ke arah Gang Kenanga."]]},
			{"j": "ambil", "t": "Kumpulkan foto", "benda": "foto", "di": [Vector3(-54.3, 0, -3.4), Vector3(-55.8, 0, -13.2), Vector3(-53.9, 0, -23.6), Vector3(-45.0, 0, -28.4), Vector3(-55.6, 0, -35.5)],
				"kata": ["Anak-anak main bola di tanah kosong", "Warga mengaduk semen pakai ember", "Lapangan gang waktu baru jadi", "Tim gang berbaju seragam", "Pak Haji muda, memegang bola"]},
			{"j": "temui", "o": "Pak Haji Darmo", "bawa": "kertas", "k": [["Pak Haji Darmo", "Lengkap. Yang memegang bola itu aku, empat puluh tahun lalu."], [AKU, "Pak Haji dulu pemain?"], ["Pak Haji Darmo", "Hampir sampai nasional. Kurang satu pertandingan."], ["Pak Haji Darmo", "Soal Sahabat Ujang, umpannya cepat. Jangan kejar bolanya, tutup jalurnya."]]},
		]},
	],
	# ============================================================== bab 2
	[
		{"judul": "Papan Merah", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Semalaman aku tidak tidur gara-gara papan itu. 'Tanah ini dijual.'"], ["Bang Ujang", "Kita harus tanya Pak RT. Beliau pasti tahu."]]},
			{"j": "temui", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Bapak juga baru dengar. Suratnya atas nama Juragan Tohir. Mau dijadikan gudang."], [AKU, "Tidak bisa dibatalkan, Pak?"], ["Pak RT Broto", "Bicaralah baik-baik. Orangnya sedang di Jalan Balai Warga."]]},
			{"j": "temui", "o": "Juragan Tohir", "k": [["Juragan Tohir", "Lapangan itu tidak menghasilkan apa-apa, Dik. Gudang menghasilkan."],
				["?", [["Itu lapangan warga", "a"], ["Beri kami waktu", "b"]], {"a": [["Juragan Tohir", "Punya warga? Mana suratnya?"]], "b": [["Juragan Tohir", "Waktu itu uang."]]}],
				["Juragan Tohir", "Begini saja. Bulan ini lomba antar-RT. Kalau RT-mu juara, kutunda tiga bulan."], ["Juragan Tohir", "Kalau kalah, besoknya alat beratku datang."]]},
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Juara antar-RT? Kita belum pernah lewat babak pertama."], [AKU, "Dulu belum pernah, Bang."], ["Bang Ujang", "Hah. Ya sudah. Kita latihan malam ini."]]},
		]},
		{"judul": "Patungan", "dari": "Bu Tini", "langkah": [
			{"j": "temui", "o": "Bu Tini", "k": [["Bu Tini", "Masa mau lomba kaosnya beda-beda? Ibu-ibu sepakat patungan jersey."], ["Bu Tini", "Tolong keliling, ya. Semua sudah janji."]]},
			{"j": "tanya", "t": "Kumpulkan patungan", "o": ["Bu Ratna", "Kang Asep", "Mak Yati", "Teh Rina", "Pak Joko"], "k": {
				"Bu Ratna": [["Bu Ratna", "Ini hasil jualan es minggu ini. Jangan kalah, ya."]], "Kang Asep": [["Kang Asep", "Segini dulu. Sisanya doa."]], "Mak Yati": [["Mak Yati", "Buat Dodo juga. Cucuku itu bangga sekali sama kalian."]],
				"Teh Rina": [["Teh Rina", "Nih, sisa uang belanja. Suamiku tidak usah tahu."]], "Pak Joko": [["Pak Joko", "Uang rokokku. Dokter suruh berhenti, jadi pas."]]}},
			{"j": "temui", "o": "Ko Hendra", "k": [["Ko Hendra", "Segini buat lima jersey? Kurang banyak, Dik."], [AKU, "..."], ["Ko Hendra", "Ya sudah. Aku juga warga sini. Bilang saja sisanya dari Bintang."]]},
			{"j": "temui", "o": "Bang Ujang", "bawa": "kresek", "k": [["Bang Ujang", "Seragam beneran? Lima belas tahun aku main, baru kali ini."], ["Bang Ujang", "Sini, aku mau nomor yang lama."]]},
		]},
		{"judul": "Kas Hilang", "dari": "Pak RT Broto", "langkah": [
			{"j": "temui", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Kas lomba hilang dari laci balai. Baru Bapak tinggal salat."], ["Pak RT Broto", "Jangan ramai dulu. Cari jejaknya di sekitar sini."]]},
			{"j": "ambil", "t": "Cari jejak di sekitar balai", "benda": "jejak", "di": [Vector3(50.4, 0, 9.3), Vector3(58.6, 0, 5.6), Vector3(64.6, 0, 13.0)], "kata": ["Bungkus permen jahe, masih baru", "Bekas ban sepeda, arah Gang Melati", "Nota bengkel atas nama Jono"]},
			{"j": "temui", "o": "Hansip Udin", "taruh": {"Jono": [Vector2(-62.0, 28.0), Vector2(1, 0)]}, "k": [["Hansip Udin", "Jono? Barusan lewat, mukanya pucat."], ["Hansip Udin", "Jangan ditegur. Ikuti saja, lihat dia ke mana."]]},
			{"j": "ikuti", "o": "Jono", "jalur": [Vector2(-62, 28), Vector2(-20, 28), Vector2(-4, 28), Vector2(35.5, 27.6)], "laju": 2.1},
			{"j": "adegan", "o": "Jono", "lihat": "Codet", "k": [["Jono", "Ini uangnya. Tolong, jangan datang ke rumah ibuku lagi."], ["Codet", "Kurang. Eh, siapa itu di belakangmu?"]]},
			{"j": "lawan", "o": ["Codet"], "kuat": 1},
			{"j": "adegan", "o": "Jono", "k": [["Jono", "Maaf. Aku pinjam buat obat ibu. Bunganya naik terus, aku panik."], [AKU, "Kita bilang baik-baik ke Pak RT."]]},
			{"j": "temui", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Jono... kenapa tidak bilang dari awal?"], ["Pak RT Broto", "Uangnya kembali, urusannya selesai. Obat ibumu, warga yang urus."]]},
		]},
		{"judul": "Utang Jono", "dari": "Jono", "langkah": [
			{"j": "temui", "o": "Jono", "k": [["Jono", "Aku mau ganti uang warga. Mak Yati punya banyak pesanan, aku kewalahan."], ["Jono", "Bantu antar tiga, ya? Habis itu aku main buat tim kita."]]},
			{"j": "temui", "o": "Mak Yati", "k": [["Mak Yati", "Tiga bungkus, tiga rumah. Jangan sampai dingin!"]]},
			{"j": "tanya", "t": "Antar pesanan", "bawa": "kresek", "laju": 5.6, "gagal": "Pesanannya keburu dingin", "o": ["Pak Guru Wahyu", "Pak Joko", "Neng Ayu"], "k": {
				"Pak Guru Wahyu": [["Pak Guru Wahyu", "Tepat waktu. Nilaimu seratus."]], "Pak Joko": [["Pak Joko", "Gorengan? Jangan bilang dokterku."]], "Neng Ayu": [["Neng Ayu", "Yes, seblakku!"]]}},
			{"j": "temui", "o": "Jono", "k": [["Jono", "Lunas. Makasih, ya."], ["Jono", "Taruh aku di sayap. Lari dari masalah saja aku kencang, apalagi ngejar bola."]]},
		]},
		{"judul": "Dodo Hilang", "dari": "Mak Yati", "langkah": [
			{"j": "temui", "o": "Mak Yati", "taruh": {"Dodo": [Vector2(8.3, -84.3), Vector2(0, -1)]}, "k": [["Mak Yati", "Dodo belum pulang dari siang! Kamu lihat tidak?"], [AKU, "Tenang, Mak. Saya cari."]]},
			{"j": "tanya", "t": "Tanya teman-teman Dodo", "o": ["Rian", "Sari"], "k": {"Rian": [["Rian", "Tadi dia bilang mau cari uang."]], "Sari": [["Sari", "Katanya mau beli sepatu. Bukan buat dia, buat Abang."]]}},
			{"j": "temui", "o": "Neng Ayu", "k": [["Neng Ayu", "Anak kecil kaus kuning? Lewat jembatan, bawa pancing."]]},
			{"j": "temui", "o": "Dodo", "t": "Cari Dodo di seberang kali", "area": true, "k": [["Dodo", "Bang? Jangan marah. Aku mau jual ikan buat beli sepatu Abang."], [AKU, "Sepatuku masih bisa dipakai, Do."], ["Dodo", "Tapi jebol. Nanti Abang kepeleset."], [AKU, "Ayo pulang. Nenekmu menangis."]]},
			{"j": "kawal", "o": "Dodo", "ke": "Mak Yati", "t": "Antar Dodo pulang ke warung"},
			{"j": "adegan", "o": "Mak Yati", "k": [["Mak Yati", "Dodo! Kamu ini bikin jantung Mak copot."], ["Mak Yati", "Kamu makan di sini dulu. Tidak usah bayar."], ["Dodo", "Besok juara, ya, Bang."]]},
		]},
	],
	# ============================================================== bab 3
	[
		{"judul": "Sepatu Hilang", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Sepatu satu tim kujemur di pos ronda. Sekarang tinggal talinya."], ["Bang Ujang", "Tanya Udin. Dia yang jaga."]]},
			{"j": "temui", "o": "Hansip Udin", "taruh": {"Bolang": [Vector2(-9.0, 28.2), Vector2(-1, 0)]}, "k": [["Hansip Udin", "Aku cuma merem lima menit! Ada yang lari ke arah Gang Pasar, bawa karung."]]},
			{"j": "temui", "o": "Bolang", "k": [["Bolang", "Eh. Ini... cucian, Bang."], [AKU, "Cucian kok ada pulnya?"]]},
			{"j": "buru", "o": "Bolang", "jalur": [Vector2(-4, 28), Vector2(-4, 47), Vector2(30, 47.4), Vector2(65.5, 47.0), Vector2(66, 28), Vector2(66, 7), Vector2(66, -28), Vector2(4, -28)], "laju": 5.9},
			{"j": "adegan", "o": "Bolang", "k": [["Bolang", "Ampun! Aku disuruh. Juragan bayar lima puluh ribu."], [AKU, "Buat sepatu bekas?"], ["Bolang", "Biar kalian tidak bisa main. Nih, utuh semua."]]},
			{"j": "temui", "o": "Bang Ujang", "bawa": "karung", "k": [["Bang Ujang", "Juragan sampai begitu? Berarti dia takut sama kita."]]},
		]},
		{"judul": "Video Neng Ayu", "dari": "Neng Ayu", "langkah": [
			{"j": "temui", "o": "Neng Ayu", "k": [["Neng Ayu", "Aku mau bikin video kampung kita. Kamu bintangnya."], ["Neng Ayu", "Kalau yang nonton banyak, Juragan tidak berani macam-macam."], ["Neng Ayu", "Mulai dari yang gampang. Juggling dua puluh kali, sungainya jadi latar."]]},
			{"j": "juggling", "n": 20, "pas": 0.16, "o": "Neng Ayu"},
			{"j": "adegan", "o": "Neng Ayu", "k": [["Neng Ayu", "Dapat! Sekarang adegan tembakan. Aku tunggu di halaman sekolah."]], "taruh": {"Neng Ayu": [Vector2(45.0, -2.0), Vector2(1, -0.4)]}},
			{"j": "temui", "o": "Neng Ayu", "k": [["Neng Ayu", "Kalengnya sudah kutata. Satu kali rekam, ya. Bercanda. Berapa kali juga boleh."]]},
			{"j": "sasaran", "t": "Tendang bola ke kaleng", "benda": "kaleng", "di": [Vector3(42.0, 0.95, -13.8), Vector3(47.0, 1.35, -13.8), Vector3(53.0, 0.95, -13.8), Vector3(58.0, 1.35, -13.8)]},
			{"j": "adegan", "o": "Neng Ayu", "k": [["Neng Ayu", "Terakhir, ngebut keliling pakai sepeda. Aku ikuti dari kamera."]]},
			{"j": "balap", "o": "", "jalur": "sekolah", "laju": 6.7},
			{"j": "adegan", "o": "Neng Ayu", "k": [["Neng Ayu", "Baru sejam, yang nonton sudah tiga ribu!"], ["Neng Ayu", "Komentar paling atas: 'Itu lapangan jangan digusur.'"]]},
		]},
		{"judul": "Angkot Mogok", "dari": "Bang Togar", "langkah": [
			{"j": "temui", "o": "Bang Togar", "k": [["Bang Togar", "Mogok! Penumpangku sudah nunggu di pasar."], ["Bang Togar", "Businya mati. Bejo punya, tapi orangnya pelupa."]]},
			{"j": "temui", "o": "Mas Bejo", "k": [["Mas Bejo", "Busi? Ada. Tadi kutaruh... di mana, ya."], ["Mas Bejo", "Coba cari di sekitar bengkel. Aku ingatnya di bawah."]]},
			{"j": "ambil", "t": "Cari busi di sekitar bengkel", "benda": "kunci", "di": [Vector3(-13.4, 0, 47.4), Vector3(-6.6, 0, 47.2), Vector3(-2.7, 0, 40.4), Vector3(-1.4, 0, 47.6)], "kata": ["Obeng, sudah karatan", "Baut, entah punya siapa", "Kunci inggris Mas Bejo", "Nah, ini businya!"]},
			{"j": "temui", "o": "Bang Togar", "laju": 4.8, "gagal": "Penumpangnya keburu bubar", "bawa": "kertas", "k": [["Bang Togar", "Hidup! Dengar itu suaranya!"], ["Bang Togar", "Mulai sekarang kamu naik angkotku gratis. Bilang saja mau ke mana."]]},
		], "buka": "angkot"},
		{"judul": "Codet", "dari": "Codet", "langkah": [
			{"j": "temui", "o": "Codet", "k": [["Codet", "Tenang. Aku tidak mau ribut. Aku mau bicara."], ["Codet", "Juragan menyuruhku mematahkan kakimu. Kutolak. Sekarang orangnya mencariku."],
				["?", [["Aku bantu", "a"], ["Kenapa kutolong?", "b"]], {"a": [["Codet", "...Kamu aneh. Tapi makasih."]], "b": [["Codet", "Dodo itu keponakanku. Aku malu dilihat dia begini terus."]]}], ["Codet", "Itu mereka datang."]], "taruh": {"Barok": [Vector2(45.0, 27.4), Vector2(-1, 0)], "Tegar": [Vector2(46.2, 28.6), Vector2(-1, 0)]}},
			{"j": "lawan", "o": ["Barok", "Tegar"], "kuat": 2},
			{"j": "adegan", "o": "Codet", "k": [["Codet", "Pukulanmu boleh juga."], ["Codet", "Dulu aku kiper, tahu. Sebelum semuanya berantakan."], [AKU, "Tim kami belum punya kiper tetap."], ["Codet", "...Sarung tanganku dititip di Mak Yati. Kalau belum dibuang."]]},
			{"j": "temui", "o": "Mak Yati", "k": [["Mak Yati", "Sarung tangan Codet? Kusimpan sepuluh tahun."], ["Mak Yati", "Kukira anakku itu tidak akan pernah memintanya."]]},
			{"j": "temui", "o": "Codet", "bawa": "kresek", "k": [["Codet", "Masih muat."], ["Codet", "Besok aku latihan. Kalau ada yang nyetak gol, itu karena aku mengalah."]]},
		]},
		{"judul": "Ronda Malam", "dari": "Hansip Udin", "langkah": [
			{"j": "temui", "o": "Hansip Udin", "k": [["Hansip Udin", "Aku dengar di warung. Ada yang mau merusak lapangan malam ini."], ["Hansip Udin", "Keliling kampung, pukul kentongan di tiap titik. Biar warga bangun semua."]]},
			{"j": "keliling", "t": "Pukul kentongan di tiap titik", "titik": [Vector2(-79.0, 7), Vector2(-54.9, -28), Vector2(4, -30), Vector2(26.0, 7)], "laju": 5.0, "bunyi": "kentongan", "gagal": "Warga belum bangun"},
			{"j": "ke", "t": "Cegat mereka di lapangan", "ke": Vector2(-18.0, 7.0), "r": 2.6, "taruh": {"Barok": [Vector2(-14.0, 5.6), Vector2(-1, 0)], "Tegar": [Vector2(-14.0, 8.2), Vector2(-1, 0)]}},
			{"j": "adegan", "o": "Barok", "k": [["Barok", "Cepat, cabut gawangnya sebelum... Hei!"], [AKU, "Satu kampung sudah bangun. Kalian mau lari ke mana?"]]},
			{"j": "lawan", "o": ["Barok", "Tegar"], "kuat": 2},
			{"j": "temui", "o": "Hansip Udin", "k": [["Hansip Udin", "Mereka lari sampai lupa sandalnya! Lapangan aman."], ["Hansip Udin", "Tidurlah. Besok kalian lawan tim Juragan sendiri."]]},
		]},
	],
	# ============================================================== bab 4
	[
		{"judul": "Surat Tua", "dari": "Pak Haji Darmo", "langkah": [
			{"j": "temui", "o": "Pak Haji Darmo", "k": [["Pak Haji Darmo", "Sertifikat Juragan itu janggal. Tanah lapangan dulu diwakafkan kakeknya Slamet."], ["Pak Haji Darmo", "Ada suratnya. Arsip lama kampung disimpan di sekolah."]]},
			{"j": "temui", "o": "Pak Guru Wahyu", "k": [["Pak Guru Wahyu", "Arsip? Kardusnya kebanjiran, kemarin kujemur di halaman. Lalu ada angin."], ["Pak Guru Wahyu", "Kalau ketemu kertas kuning bercap, itu dia."]]},
			{"j": "ambil", "t": "Cari surat di halaman sekolah", "benda": "kertas", "di": [Vector3(40.0, 0, -4.0), Vector3(47.5, 0, -11.0), Vector3(55.0, 0, -8.6), Vector3(60.6, 0, -13.2), Vector3(59.4, 0, -1.4), Vector3(39.4, 0, -13.6)],
				"kata": ["Rapor Pak RT. Matematikanya lima", "Daftar piket kelas empat", "Gambar dua gunung dan matahari", "Surat cinta, tidak ada namanya", "Resep opor", "Kertas kuning bercap. Tapi cuma separuh!"]},
			{"j": "temui", "o": "Pak Haji Darmo", "bawa": "kertas", "k": [["Pak Haji Darmo", "Ini dia! Tapi sobek. Nama pemberinya ada di separuh lagi."], ["Pak Haji Darmo", "Slamet pasti tahu di mana."]]},
		]},
		{"judul": "Separuh Lagi", "dari": "Pak Slamet", "langkah": [
			{"j": "temui", "o": "Pak Slamet", "k": [["Pak Slamet", "Kakekku menyimpannya di kaleng biskuit. Dikubur di pinggir sawah, dekat gundukan."], ["Pak Slamet", "Gundukannya ada tiga. Aku lupa yang mana."]]},
			{"j": "ambil", "t": "Gali gundukan", "benda": "gundukan", "di": [Vector3(-14.0, 0, -84.2), Vector3(24.0, 0, -83.8), Vector3(4.2, 0, -101.5)], "kata": ["Cuma cacing", "Kaleng, isinya jarum dan benang", "Kaleng biskuit! Ada kertas kuningnya"], "gerak": "pungut"},
			{"j": "ke", "t": "Bawa surat pulang lewat jembatan", "ke": Vector2(4, -52.5), "r": 2.4, "taruh": {"Barok": [Vector2(2.8, -48.6), Vector2(0, -1)], "Tegar": [Vector2(5.4, -48.4), Vector2(0, -1)]}},
			{"j": "adegan", "o": "Barok", "k": [["Barok", "Berhenti. Serahkan kertasnya."], ["Tegar", "Kali ini tidak ada kentongan."]]},
			{"j": "lawan", "o": ["Barok", "Tegar"], "kuat": 3},
			{"j": "temui", "o": "Pak Haji Darmo", "bawa": "kertas", "k": [["Pak Haji Darmo", "Sobekannya pas. 'Diserahkan untuk warga, selamanya.'"], ["Pak Haji Darmo", "Selamanya, Nak. Bukan sampai ada yang butuh gudang."]]},
		]},
		{"judul": "Tanda Tangan", "dari": "Pak RT Broto", "langkah": [
			{"j": "temui", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Suratnya kuat, tapi perlu saksi. Tujuh tanda tangan."], ["Pak RT Broto", "Kantor kelurahan tutup sebentar lagi. Pakai sepeda!"]]},
			{"j": "tanya", "t": "Minta tanda tangan", "bawa": "kertas", "laju": 5.4, "sepeda": true, "gagal": "Kantornya keburu tutup", "o": ["Teh Rina", "Bu Lastri", "Ko Hendra", "Mas Bejo", "Mak Yati", "Kang Dadang", "Bu Tini"], "k": {
				"Teh Rina": [["Teh Rina", "Lapangan itu tempat anakku belajar jalan. Mana pulpennya?"]], "Bu Lastri": [["Bu Lastri", "Tanganku bau ikan, tidak apa-apa, ya?"]], "Ko Hendra": [["Ko Hendra", "Capnya sekalian? Biar meyakinkan."]], "Mas Bejo": [["Mas Bejo", "Sudah. Eh, tadi aku tanda tangan apa?"]],
				"Mak Yati": [["Mak Yati", "Namaku ditulis lengkap, ya. Suhartiyati."]], "Kang Dadang": [["Kang Dadang", "Istriku juga boleh? Dia tulisannya lebih bagus."]], "Bu Tini": [["Bu Tini", "Dari tadi Ibu tunggu. Sini."]]}},
			{"j": "temui", "o": "Pak RT Broto", "bawa": "kertas", "k": [["Pak RT Broto", "Tujuh! Bapak yang kedelapan."], ["Pak RT Broto", "Besok musyawarah. Juragan pasti datang."]]},
		]},
		{"judul": "Musyawarah", "dari": "Pak RT Broto", "langkah": [
			{"j": "temui", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Warga sudah kumpul. Tinggal Pak Haji, saksi yang paling tua."], ["Pak RT Broto", "Jemput beliau, ya. Jalannya jangan dibuat cepat."]]},
			{"j": "temui", "o": "Pak Haji Darmo", "k": [["Pak Haji Darmo", "Pelan-pelan saja, Nak. Aku sudah menunggu hari ini lama sekali."]]},
			{"j": "kawal", "o": "Pak Haji Darmo", "ke": "Pak RT Broto", "t": "Temani Pak Haji ke balai", "laju": 2.3, "taruh": {"Juragan Tohir": [Vector2(58.0, 9.4), Vector2(-1, 0)]}},
			{"j": "adegan", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Silakan, Juragan. Sertifikatnya."], ["Juragan Tohir", "Resmi. Kubeli dari ahli warisnya."], ["Pak Haji Darmo", "Ahli waris yang mana? Tanah wakaf tidak bisa dijual."],
				["?", [["Tunjukkan suratnya", "a"], ["Tunjukkan tanda tangan", "b"]], {"a": [["Pak RT Broto", "Capnya asli. Tanda tangan ini tulisan kakek Bapak sendiri."]], "b": [["Pak RT Broto", "Delapan warga. Dan yang berdiri di luar itu semuanya mau jadi saksi."]]}],
				["Juragan Tohir", "..."], ["Juragan Tohir", "Baik. Lapangannya punya kalian."], ["Juragan Tohir", "Tapi lapangan tanpa juara itu cuma semen."]]},
		]},
		{"judul": "Pelatih dari Kota", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Jangan menoleh. Ada orang kota memperhatikan kita dari tadi. Pakai topi."], ["Bang Ujang", "Temui dia. Sikapnya yang sopan."]]},
			{"j": "temui", "o": "Pelatih Rahmat", "k": [["Pelatih Rahmat", "Nama saya Rahmat. Saya melatih tim kota. Saya cari pemain, bukan artis video."], ["Pelatih Rahmat", "Tiga ujian. Gagal, ulangi. Saya tidak buru-buru."]]},
			{"j": "keliling", "t": "Lari melewati semua titik", "titik": [Vector2(14, -6), Vector2(-14, -6), Vector2(-14, 6), Vector2(0, 0), Vector2(14, 6), Vector2(22, 7)], "laju": 5.7, "bunyi": "peluit", "gagal": "Kurang kencang"},
			{"j": "sasaran", "t": "Tendang ke sasaran", "benda": "sasaran", "detik": 75, "gagal": "Kelamaan", "di": [Vector3(19.6, 0.5, -1.1), Vector3(19.6, 1.55, 1.1), Vector3(19.6, 1.55, -1.1), Vector3(19.6, 0.5, 1.1)]},
			{"j": "juggling", "n": 30, "pas": 0.14, "o": "Pelatih Rahmat"},
			{"j": "adegan", "o": "Pelatih Rahmat", "k": [["Pelatih Rahmat", "Teknikmu masih kasar. Tapi kamu tidak berhenti waktu capek."], ["Pelatih Rahmat", "Kalahkan Raja Kecamatan. Setelah itu kita bicara lagi."]]},
		]},
	],
	# ============================================================== bab 5
	[
		{"judul": "Ongkos", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "GOR itu jauh. Bensin, makan, uang daftar. Kas kita tinggal receh."], ["Bang Ujang", "Jangan minta warga lagi. Kita cari sendiri."]]},
			{"j": "temui", "o": "Bu Lastri", "k": [["Bu Lastri", "Ngamen saja di sini! Kamu juggling, aku yang edarkan topi."]]},
			{"j": "juggling", "n": 30, "pas": 0.14, "o": "Bu Lastri"},
			{"j": "adegan", "o": "Bu Lastri", "k": [["Bu Lastri", "Penuh topinya! Yang nonton sampai ke seberang jalan."], ["Bu Lastri", "Bejo juga lagi cari pembalap. Hadiahnya lumayan."]]},
			{"j": "temui", "o": "Mas Bejo", "k": [["Mas Bejo", "Dua putaran keliling kampung timur. Andre sudah pemanasan dari pagi."]]},
			{"j": "balap", "o": "Andre", "jalur": "timur", "kuat": 0.8},
			{"j": "temui", "o": "Bang Togar", "k": [["Bang Togar", "Uangnya pas. Simpan separuh, itu buat makan kalian."], ["Bang Togar", "Naik angkotku saja. Aku belum pernah masuk GOR."]]},
		]},
		{"judul": "Kapten Lama", "dari": "Dodo", "langkah": [
			{"j": "temui", "o": "Dodo", "taruh": {"Bang Ujang": [Vector2(4.0, -47.0), Vector2(0, -1)]}, "k": [["Dodo", "Bang Ujang aneh. Dari pagi diam saja, terus pergi ke arah kali."], ["Dodo", "Jangan bilang aku yang kasih tahu, ya."]]},
			{"j": "ke", "t": "Cari Bang Ujang di dekat kali", "ke": Vector2(4, -36), "r": 3.0},
			{"j": "ikuti", "o": "Bang Ujang", "jalur": [Vector2(4, -47), Vector2(4, -84), Vector2(8.0, -84.2)], "laju": 1.7},
			{"j": "adegan", "o": "Bang Ujang", "k": [["Bang Ujang", "Kamu mengikutiku?"], ["Bang Ujang", "Pelatih itu tidak pernah tanya namaku. Lima belas tahun aku di lapangan itu."],
				["?", [["Tanpa Abang tidak ada tim", "a"], ["Abang mau menyerah?", "b"]], {"a": [["Bang Ujang", "Tim itu ada karena kalian yang lari. Aku cuma teriak-teriak."]], "b": [["Bang Ujang", "Lututku yang menyerah duluan."]]}],
				[AKU, "Abang tahu cara main semua lawan. Kami butuh pelatih."], ["Bang Ujang", "...Pelatih?"]]},
			{"j": "temui", "o": "Pelatih Rahmat", "k": [["Pelatih Rahmat", "Asisten pelatih? Yang teriak dari pinggir lapangan itu?"], ["Pelatih Rahmat", "Saya kira dia memang pelatihmu. Kursinya kosong. Suruh datang."]]},
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Dia bilang begitu? Sungguh?"], ["Bang Ujang", "...Ngapain bengong. Ayo latihan!"]]},
		]},
		{"judul": "Sepatu Dodo", "dari": "Mak Yati", "langkah": [
			{"j": "temui", "o": "Mak Yati", "k": [["Mak Yati", "Besok Dodo ulang tahun. Sepatunya sudah menganga, tapi dia tidak pernah minta."], ["Mak Yati", "Mak punya uang segini. Belikan, ya. Jangan sampai dia tahu."]]},
			{"j": "temui", "o": "Ko Hendra", "k": [["Ko Hendra", "Ukurannya berapa? Kalau salah tidak bisa tukar."]]},
			{"j": "tanya", "t": "Tanya ukuran sepatu Dodo", "o": ["Rian", "Sari"], "k": {"Rian": [["Rian", "Sama kayak aku. Tiga puluh dua."]], "Sari": [["Sari", "Bohong! Rian saja tiga puluh dua. Dodo tiga puluh satu."]]}},
			{"j": "temui", "o": "Ko Hendra", "k": [["Ko Hendra", "Nah, jadi berapa ukurannya?"], ["?", [["Tiga puluh satu", "a"], ["Tiga puluh dua", "b"]], {"a": [["Ko Hendra", "Warna kuning tinggal satu. Talinya kubonusi."]], "b": [["Ko Hendra", "Yakin? Kata Sari tadi tiga puluh satu. Kuberi yang itu saja."]]}]]},
			{"j": "tanya", "t": "Ajak yang lain ke lapangan", "bawa": "kresek", "o": ["Bu Ratna", "Kang Asep", "Pak Haji Darmo"], "k": {"Bu Ratna": [["Bu Ratna", "Kue? Beres. Lilinnya sembilan, kan?"]], "Kang Asep": [["Kang Asep", "Balon bagianku. Paru-paruku kuat."]], "Pak Haji Darmo": [["Pak Haji Darmo", "Aku bawa doa. Itu paling awet."]]}},
			{"j": "temui", "o": "Dodo", "bawa": "kresek", "k": [["Dodo", "Ini... buat aku?"], ["Dodo", "Kok ukurannya pas?"], [AKU, "Selamat ulang tahun, Do."], ["Dodo", "Aku mau coba sekarang! Oper, Bang!"]]},
			{"j": "oper", "n": 8, "detik": 8.0},
			{"j": "adegan", "o": "Dodo", "k": [["Dodo", "Nanti kalau aku besar, aku yang belikan sepatu Abang."]]},
		]},
		{"judul": "Amplop", "dari": "Juragan Tohir", "langkah": [
			{"j": "temui", "o": "Juragan Tohir", "taruh": {"Barok": [Vector2(63.8, 21.4), Vector2(0, 1)], "Tegar": [Vector2(66.4, 21.2), Vector2(0, 1)], "Neng Ayu": [Vector2(63.4, 30.6), Vector2(0.4, -1)]}, "k": [["Juragan Tohir", "Aku pasang uang besar di final kota. Bukan buat kalian."], ["Juragan Tohir", "Amplop ini lima juta. Kalahlah. Satu pertandingan saja."],
				["?", [["Tidak", "a"], ["Coba lihat isinya", "b"]], {"a": [["Juragan Tohir", "Sombong. Barok! Tegar!"]], "b": [["Juragan Tohir", "Nah, begitu... Hei, kenapa disobek? Barok! Tegar!"]]}]]},
			{"j": "lawan", "o": ["Barok", "Tegar"], "kuat": 3},
			{"j": "temui", "o": "Neng Ayu", "k": [["Neng Ayu", "Aku rekam semuanya dari balik pagar. Suaranya jelas!"], ["Neng Ayu", "Mereka pasti kejar HP-ku. Temani aku ke balai."]]},
			{"j": "kawal", "o": "Neng Ayu", "ke": "Pak RT Broto", "t": "Temani Neng Ayu ke balai", "laju": 4.0, "detik": 40, "gagal": "Kalian terkejar"},
			{"j": "adegan", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Astaga. Ini sudah urusan polisi."], ["Pak RT Broto", "Kamu pikirkan bolanya saja. Sisanya biar orang tua yang bereskan."]]},
		]},
		{"judul": "Nobar", "dari": "Pak RT Broto", "langkah": [
			{"j": "temui", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Sekampung mau nonton finalmu dari balai. Proyektor ada di sekolah."], ["Pak RT Broto", "Layarnya pakai apa, ya..."]]},
			{"j": "temui", "o": "Bu Tini", "k": [["Bu Tini", "Sprei pengantinku. Putih, belum pernah dipakai."], ["Bu Tini", "Kalau kena noda, kamu yang cuci."]]},
			{"j": "temui", "o": "Pak Guru Wahyu", "bawa": "kresek", "k": [["Pak Guru Wahyu", "Ini proyektornya. Lampunya cuma kuat sebentar, langsung antar ke balai."]]},
			{"j": "temui", "o": "Pak RT Broto", "bawa": "kotak", "laju": 4.4, "gagal": "Proyektornya kepanasan", "k": [["Pak RT Broto", "Pas! Coba nyalakan... Yah, listriknya jeglek."], ["Pak RT Broto", "Sakelarnya di papan itu, ketinggian. Kamu kan jago nendang."]]},
			{"j": "sasaran", "t": "Tendang bola ke sakelar", "benda": "sakelar", "di": [Vector3(48.2, 2.1, 11.6)]},
			{"j": "adegan", "o": "Pak RT Broto", "k": [["Pak RT Broto", "Nyala! Hahaha, sakelar ditendang pakai bola."], ["Pak RT Broto", "Berangkatlah. Kami semua nonton dari sini."]]},
		]},
	],
	# ============================================================== bab 6
	[
		{"judul": "Bus yang Tidak Dinaiki", "dari": "Bu Tini", "langkah": [
			{"j": "temui", "o": "Bu Tini", "k": [["Bu Tini", "Pak Haji jatuh di depan rumahnya! Panggil Togar, cepat!"]]},
			{"j": "temui", "o": "Bang Togar", "laju": 5.0, "gagal": "Terlalu lama", "k": [["Bang Togar", "Naik! Eh, kunciku... tadi kupinjamkan ke Bejo."]]},
			{"j": "ambil", "t": "Cari kunci angkot di bengkel", "benda": "kunci", "detik": 40, "gagal": "Terlalu lama", "di": [Vector3(-6.4, 0, 47.4), Vector3(-13.6, 0, 47.2)], "kata": ["Kunci lemari", "Ini kunci angkotnya!"]},
			{"j": "temui", "o": "Bang Togar", "detik": 25, "gagal": "Terlalu lama", "k": [["Bang Togar", "Ayo! Pegangan yang kuat!"]]},
			{"j": "gelap", "t": "Dua jam kemudian", "aku": [Vector2(-60.4, 7.6), Vector2(0.4, 1)]},
			{"j": "adegan", "o": "Pak Haji Darmo", "k": [["Pak Haji Darmo", "Cuma kurang makan. Jangan dibesar-besarkan."], ["Pak Haji Darmo", "Dengar. Dulu aku sampai semifinal nasional. Tapi aku tidak naik busnya. Aku takut."], ["Pak Haji Darmo", "Sampai sekarang aku masih mimpi bus itu berangkat tanpa aku."], ["Pak Haji Darmo", "Kamu naik, ya."]]},
		]},
		{"judul": "Latihan Subuh", "dari": "Pelatih Rahmat", "langkah": [
			{"j": "temui", "o": "Pelatih Rahmat", "k": [["Pelatih Rahmat", "Besok jam lima pagi. Kalau telat, tidak usah datang."]]},
			{"j": "gelap", "t": "Jam lima pagi", "aku": [Vector2(-22.6, 7.0), Vector2(1, 0)]},
			{"j": "keliling", "t": "Lari keliling kampung", "titik": [Vector2(-46, 7), Vector2(-54.9, 3), Vector2(-54.9, -28), Vector2(4, -28), Vector2(46, -28), Vector2(66, -28), Vector2(66, 7), Vector2(22, 7)], "laju": 5.7, "bunyi": "peluit", "gagal": "Kurang kencang"},
			{"j": "sasaran", "t": "Tendang ke sasaran", "benda": "sasaran", "dari": Vector3(0, 0, 0), "detik": 70, "gagal": "Kelamaan", "di": [Vector3(19.6, 0.4, -1.2), Vector3(19.6, 1.7, 1.2), Vector3(19.6, 1.7, -1.2), Vector3(19.6, 0.4, 1.2), Vector3(19.6, 1.0, 0.0)]},
			{"j": "juggling", "n": 40, "pas": 0.125, "o": "Pelatih Rahmat"},
			{"j": "adegan", "o": "Pelatih Rahmat", "k": [["Pelatih Rahmat", "Dua tahun saya keliling mencari orang yang masih senyum sesudah latihan begini."], ["Pelatih Rahmat", "Ternyata di gang yang bahkan tidak ada di peta."]]},
		]},
		{"judul": "Juragan", "dari": "Juragan Tohir", "langkah": [
			{"j": "temui", "o": "Juragan Tohir", "k": [["Juragan Tohir", "Kamu lagi. Duduklah. Aku sudah tidak punya anak buah."], ["Juragan Tohir", "Waktu kecil aku tidak boleh main di lapangan itu. Kata mereka sepatuku terlalu bagus."], ["Juragan Tohir", "Jadi kubeli saja lapangannya. Bodoh, ya?"],
				["?", [["Ayo main sekarang", "a"], ["Iya, bodoh", "b"]], {"a": [["Juragan Tohir", "Sekarang? Aku enam puluh dua tahun!"]], "b": [["Juragan Tohir", "Hah! Akhirnya ada yang jujur."]]}], [AKU, "Lapangannya belum tutup, Juragan."]]},
			{"j": "kawal", "o": "Juragan Tohir", "ke": Vector2(-14.0, 7.0), "t": "Ajak Juragan ke lapangan", "laju": 2.6},
			{"j": "oper", "n": 10, "detik": 7.0},
			{"j": "adegan", "o": "Juragan Tohir", "k": [["Juragan Tohir", "Lututku sakit. Napasku habis."], ["Juragan Tohir", "...Enak sekali."], ["Juragan Tohir", "Lampu lapangan biar aku yang bayar. Anggap iuran telat lima puluh tahun."]]},
		]},
		{"judul": "Surat Dodo", "dari": "Sari", "langkah": [
			{"j": "temui", "o": "Sari", "taruh": {"Dodo": [Vector2(-12.0, 4.0), Vector2(-1, 0.3)]}, "k": [["Sari", "Dodo menitip ini buat Abang. Katanya teka-teki."], ["Sari", "Aku sudah tahu jawabannya. Tapi aku janji diam."]]},
			{"j": "ambil", "urut": true, "sembunyi": true, "t": "Pecahkan teka-teki Dodo", "benda": "kertas", "di": [Vector3(-12.8, 0, 31.0), Vector3(4.0, 0, -61.5), Vector3(-71.2, 0, 30.6), Vector3(-52.4, 0, -8.6)],
				"soal": ["Perutku kenyang di sini, padahal yang jualan nenekku", "Aku menyeberangkan orang, tapi tidak pernah pindah", "Aku dipukul tiap malam, tapi semua berterima kasih", "Di sini bolaku pernah hilang"],
				"kata": ["Betul! Lanjut ke surat kedua", "Betul! Lanjut ke surat ketiga", "Betul! Satu lagi", "Surat terakhir: 'Kalau sudah, ke lapangan, ya.'"]},
			{"j": "temui", "o": "Dodo", "k": [["Dodo", "Lama banget, Bang. Aku sampai ngantuk."], ["Dodo", "Aku cuma mau bilang satu. Kalau nanti Abang terkenal..."], ["Dodo", "Jangan lupa pulang."],
				["?", [["Janji", "a"], ["Memangnya aku ke mana?", "b"]], {"a": [["Dodo", "Jari kelingking dulu."]], "b": [["Dodo", "Ke tivi!"]]}]]},
		]},
		{"judul": "Pamit", "dari": "Bang Ujang", "langkah": [
			{"j": "temui", "o": "Bang Ujang", "k": [["Bang Ujang", "Angkotnya berangkat sebentar lagi. Pamit dulu sama warga."], ["Bang Ujang", "Sana. Aku tidak ke mana-mana."]]},
			{"j": "tanya", "t": "Pamit ke warga", "o": ["Pak Haji Darmo", "Bu Tini", "Mang Karta", "Mak Yati", "Codet", "Pak RT Broto"], "k": {
				"Pak Haji Darmo": [["Pak Haji Darmo", "Ini jersey lamaku. Tidak pernah masuk arena. Bawalah."]], "Bu Tini": [["Bu Tini", "Bekalnya di tas. Dua, satu lagi buat lawanmu. Kasihan."]], "Mang Karta": [["Mang Karta", "Ayamku kunamai pakai namamu. Yang paling susah ditangkap."]],
				"Mak Yati": [["Mak Yati", "Pulang jam berapa pun, warung Mak buka."]], "Codet": [["Codet", "Aku duluan ke angkot. Kipernya jangan ditinggal."]], "Pak RT Broto": [["Pak RT Broto", "Layar sudah terpasang. Sprei Bu Tini masih putih."]]}},
			{"j": "temui", "o": "Bang Togar", "laju": 4.6, "gagal": "Angkotnya keburu berangkat", "k": [["Bang Togar", "Semua sudah naik? Hitung lagi!"], ["Bang Togar", "Satu, dua, tiga... Pak Haji juga ikut?"], ["Pak Haji Darmo", "Bus yang ini tidak akan kulewatkan."]], "taruh": {"Pak Haji Darmo": [Vector2(-19.0, 46.8), Vector2(1, 0)]}},
		]},
	],
]

## Sesudah bosnya kalah.
const TUTUP := [
	[["Bang Ujang", "Gila. Mantan timku sendiri kalah!"], ["Bang Ujang", "Tapi lihat. Ada orang memasang papan merah di pagar."], [AKU, "'Tanah ini dijual. Hubungi Juragan Tohir.'"], ["Bang Ujang", "Lapangan kita... mau dijual?"]],
	[["Bang Ujang", "JUARA ANTAR-RT! Tiga bulan, Juragan sudah janji."], ["Bang Ujang", "Tadi dia lewat. Katanya, di tingkat kelurahan timnya sendiri yang main."], [AKU, "Putra Kelurahan itu timnya Juragan?"], ["Bang Ujang", "Dan mereka belum pernah kalah."]],
	[["Bang Ujang", "Tim Juragan kita kalahkan. Di depan orangnya!"], ["Bang Ujang", "Tapi tadi dia melambaikan sertifikat. Sesudah tiga bulan, lapangan tetap digusur."], ["Bang Ujang", "Kecuali kita bisa buktikan tanahnya punya warga."]],
	[["Bang Ujang", "JUARA KECAMATAN! Lapangan ini punya kita, dan sekarang ada pialanya!"], ["Bang Ujang", "Pelatih Rahmat titip undangan. Turnamen kota, di GOR."], ["Bang Ujang", "Gang 27. Di GOR. Coba bayangkan."]],
	[["Bang Ujang", "JUARA KOTA. Aku sudah tidak punya suara."], ["Bang Ujang", "Pelatih Rahmat bilang, berikutnya nasional. Di arena. Masuk tivi."], ["Bang Ujang", "Dari semen retak ini, Nak. Dari sini."]],
	[["Bang Ujang", "Juara nasional."], ["Bang Ujang", "Pak Haji di bus tadi tidak bicara apa-apa. Cuma pegang pialanya sampai rumah."], ["Bang Ujang", "Anak-anak sudah nunggu di lapangan. Katanya mau jadi kamu."], [AKU, "Ayo, Bang. Satu pertandingan lagi."]],
]

# ------------------------------------------------------------------ jalur balap
## Titik-titik balapan; yang pertama garis mulainya.
const JALUR := {
	"kali": [Vector2(-50, -50), Vector2(-24, -50), Vector2(4, -50), Vector2(4, -29), Vector2(-24, -28), Vector2(-53.6, -28), Vector2(-54.9, -48.6), Vector2(-24, -50), Vector2(0, -50)],
	"sekolah": [Vector2(40, 7), Vector2(65.4, 7), Vector2(66, -27), Vector2(36, -28), Vector2(5, -28), Vector2(4, -49), Vector2(36, -50), Vector2(65.4, -50), Vector2(66, -10), Vector2(65.4, 6.4), Vector2(46, 7)],
	"timur": [Vector2(-1, 47.6), Vector2(30, 47.6), Vector2(65.4, 47.2), Vector2(66, 8), Vector2(66, -27.4), Vector2(36, -28), Vector2(4.6, -28.6), Vector2(5, -49.4), Vector2(36, -50), Vector2(65.4, -49.6), Vector2(66, -10), Vector2(66, 27.4), Vector2(30, 28), Vector2(-3.4, 28.4), Vector2(-4, 46)],
	"barat": [Vector2(-8, 28), Vector2(-40, 28), Vector2(-79.4, 28), Vector2(-80, -8), Vector2(-79.4, -49.4), Vector2(-55.4, -49.8), Vector2(-54.9, -29), Vector2(-24, -28), Vector2(3.6, -28.6), Vector2(4, -49.4), Vector2(-24, -50), Vector2(-54.4, -49.8), Vector2(-54.9, -4), Vector2(-54.0, 6.4), Vector2(-38, 7)],
}

# ------------------------------------------------------------------ mencari
static func bab_isi(b: int) -> Array:
	return MISI[b] if b < MISI.size() else []

# ------------------------------------------------------------------ kerja sampingan
const KERJA := {
	"antar": ["Antar pesanan", "Mak Yati"], "balap": ["Balap sepeda", "Mas Bejo"], "ayam": ["Tangkap ayam", "Mang Karta"],
	"ngamen": ["Ngamen juggling", "Bu Lastri"], "ronda": ["Ronda", "Hansip Udin"], "duel": ["Duel", "Codet"],
}
const PELANGGAN := ["Pak Guru Wahyu", "Pak Joko", "Neng Ayu", "Teh Rina", "Pak RT Broto", "Bu Ratna", "Kang Asep", "Pak Haji Darmo", "Bang Togar", "Ko Hendra", "Mang Karta", "Hansip Udin", "Pak Slamet", "Bu Lastri"]
const TERIMA := ["Wah, masih hangat. Makasih!", "Cepat juga kamu.", "Pas lagi lapar.", "Taruh situ saja. Makasih, ya.", "Nah, ini yang ditunggu-tunggu.", "Uangnya sudah kutitip ke Mak Yati."]
const POS := [Vector2(-79.4, 6), Vector2(-54.9, -28), Vector2(-24, -49), Vector2(4, -28), Vector2(42, -29), Vector2(65, 6), Vector2(27, 7), Vector2(44, 28), Vector2(-4, 40), Vector2(-46, 14)]

## Misi buatan dari kerja sampingan; tingkat 0 sampai 9 makin berat.
static func kerja(jenis: String, tingkat: int, r: RandomNumberGenerator) -> Dictionary:
	var t := clampi(tingkat, 0, 9)
	var o: String = KERJA[jenis][1]
	var isi := []
	match jenis:
		"antar":
			var nama := PELANGGAN.duplicate()
			var pilih := []
			for i in 2 + t / 3:
				pilih.append(nama.pop_at(r.randi() % nama.size()))
			var k := {}
			for i in pilih.size():
				k[pilih[i]] = [[pilih[i], TERIMA[(r.randi() + i) % TERIMA.size()]]]
			isi = [{"j": "tanya", "t": "Antar pesanan", "bawa": "kresek", "laju": 4.7 + 0.14 * t, "gagal": "Pesanannya keburu dingin", "o": pilih, "k": k}, {"j": "temui", "o": o, "k": [[o, "Beres semua? Ini bagianmu."]]}]
		"balap":
			isi = [{"j": "balap", "o": ["Andre", "Jono"][t % 2], "jalur": ["kali", "sekolah", "barat", "timur"][t % 4], "kuat": 0.2 + 0.085 * t}]
		"ayam":
			isi = [{"j": "ayam", "n": mini(5, 2 + t / 2), "detik": 80.0 - 4.0 * t + 8.0 * mini(5, 2 + t / 2)}, {"j": "temui", "o": o, "k": [[o, "Lengkap! Tapi besok pasti kabur lagi."]]}]
		"ngamen":
			isi = [{"j": "juggling", "n": 14 + 4 * t, "pas": 0.19 - 0.007 * t, "o": o}]
		"ronda":
			var p := POS.duplicate()
			var urut := [p.pop_at(r.randi() % p.size())]
			for i in 3 + t / 3:      # titik berikutnya selalu yang agak dekat, supaya rutenya masuk akal
				p.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(urut[-1]) < b.distance_to(urut[-1]))
				urut.append(p.pop_at(r.randi() % mini(3, p.size())))
			isi = [{"j": "keliling", "t": "Pukul kentongan di tiap titik", "titik": urut, "laju": 4.9 + 0.12 * t, "bunyi": "kentongan", "gagal": "Kamu ketiduran di jalan"}]
		"duel":
			isi = [{"j": "lawan", "o": ["Codet"] if t < 5 else ["Codet", "Bolang"], "kuat": mini(3, 1 + t / 3)}]
	return {"judul": KERJA[jenis][0], "dari": o, "kerja": jenis, "tingkat": t, "langkah": isi}

# ------------------------------------------------------------------ kartu emas
## 27 kartu di sudut kampung. Letaknya tetap; yang sudah diambil disimpan nomornya.
const KARTU := [Vector2(-65.8, 9.0), Vector2(-46.2, 20.5), Vector2(-79.2, 27.2), Vector2(-72.0, 29.4), Vector2(-81.8, -22.0), Vector2(-78.4, -48.8), Vector2(-54.0, -46.0), Vector2(-51.0, -10.4), Vector2(-56.0, -22.4),
	Vector2(-30.0, -28.9), Vector2(-12.0, -26.9), Vector2(-22.0, -51.8), Vector2(2.6, -40.0), Vector2(4.9, -66.0), Vector2(-20.0, -84.5), Vector2(38.0, -83.6), Vector2(3.6, -103.0), Vector2(34.0, -48.4),
	Vector2(64.4, -48.0), Vector2(61.8, -15.4), Vector2(38.0, 1.8), Vector2(57.8, 8.6), Vector2(67.8, 26.0), Vector2(27.0, 29.2), Vector2(-5.2, 38.0), Vector2(33.6, 46.2), Vector2(-18.6, 47.7)]
