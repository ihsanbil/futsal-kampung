extends RefCounted
## Orang-orang di luar gang pertama. Yang punya "urusan" memberi pekerjaan, berjualan, atau mengantar: lihat jelajah.gd.

const Warga = preload("res://scripts/warga.gd")
const SD := Color("a81f26")

static func _bu(n: int, lebih := {}) -> Dictionary:
	return {"tudung": true, "kerudung": Warga.SETELAN[n][0], "baju": Warga.SETELAN[n][1], "celana": Warga.SETELAN[n][2]}.merged(lebih, true)

static func daftar(nm: String) -> Array:
	return [
		{"nama": "Mak Yati", "jenis": "tetangga", "urusan": "warung", "di": Vector3(-11.6, 0, 31.6), "arah": Vector3(0.2, 0, -1), "benih": 41, "baju": _bu(3, {"rok": true, "tua": true}),
			"sapaan": ["Mampir, Nak %s!" % nm, "Es tehnya baru dibuat, lho."], "obrolan": ["Pesanan numpuk, kakiku sudah tidak kuat keliling.", "Kemarin anak RT sebelah makan tidak bayar.", "Main bola boleh, makan jangan lupa."]},
		{"nama": "Mas Bejo", "jenis": "tetangga", "urusan": "bengkel", "di": Vector3(-8.0, 0, 46.2), "arah": Vector3(0.2, 0, 1), "benih": 34,
			"baju": {"baju": Color("33506b"), "celana": Color("23262d"), "badan": 0, "rambut": 6},
			"sapaan": ["Bannya aman, Bro?", "Berani adu sepeda?"], "obrolan": ["Keliling kampung satu putaran, siapa cepat dia menang.", "Tikungan dekat sekolah itu licin, awas.", "Sepedanya pakai saja, asal balik utuh."]},
		{"nama": "Ko Hendra", "jenis": "tetangga", "urusan": "toko", "di": Vector3(1.0, 0, 46.2), "arah": Vector3(0, 0, 1), "benih": 29,
			"baju": {"baju": Color("a5262c"), "aksen": Color("f4f1ea"), "motif": 4, "celana": Color("5a5142"), "badan": 1, "rambut": 2},
			"sapaan": ["Sepatu baru, Dik?", "Lihat-lihat dulu boleh."], "obrolan": ["Pemain bagus itu kakinya, bukan sepatunya. Tapi sepatu bagus membantu.", "Ada 27 kartu emas tersebar di kampung ini. Percaya, tidak?"]},
		{"nama": "Bu Lastri", "jenis": "tetangga", "urusan": "pasar", "di": Vector3(15.0, 0, 46.6), "arah": Vector3(-0.2, 0, 1), "benih": 18, "teman": 1, "baju": _bu(0),
			"sapaan": ["Tomatnya segar, Nak!", "Ramai ya, sore ini."], "obrolan": ["Kalau kamu juggling di sini, pasti banyak yang nonton.", "Cabai naik lagi, pusing saya."]},
		{"nama": "Bu Yuni", "jenis": "tetangga", "di": Vector3(16.2, 0, 46.8), "arah": Vector3(0.6, 0, -1), "benih": 22, "teman": -1, "baju": _bu(4, {"rok": true}),
			"sapaan": ["Belanja apa, Nak?"], "obrolan": ["Saya cuma mampir, eh malah ngobrol dua jam."]},
		{"nama": "Bang Togar", "jenis": "tetangga", "urusan": "angkot", "di": Vector3(-17.4, 0, 47.1), "arah": Vector3(-0.3, 0, 1), "benih": 46,
			"baju": {"baju": Color("2f62a8"), "aksen": Color("f2c230"), "motif": 1, "celana": Color("33456a"), "badan": 1, "rambut": 4, "muka": 11},
			"sapaan": ["Angkot, angkot! Masih kosong!", "Mau ke mana, Dik?"], "obrolan": ["Jauh dekat sama saja, lima koin.", "Jalan raya ini jangan dipakai main bola, ya."]},
		{"nama": "Hansip Udin", "jenis": "tetangga", "urusan": "ronda", "di": Vector3(-70.0, 0, 30.9), "arah": Vector3(-0.2, 0, -1), "benih": 52,
			"baju": {"lengan": true, "baju": Color("4d5a3a"), "celana": Color("3a4430"), "badan": 0, "rambut": 0, "tua": true},
			"sapaan": ["Aman terkendali!", "Malam ini giliranmu ronda, lho."], "obrolan": ["Kentongan itu jangan dipukul sembarangan. Tapi kalau mau coba, sekali saja.", "Codet dan temannya suka nongkrong di ujung Gang Melati."]},
		{"nama": "Pak RT Broto", "jenis": "tetangga", "urusan": "rt", "di": Vector3(53.0, 0, 9.9), "arah": Vector3(0.1, 0, -1), "benih": 27,
			"baju": {"lengan": true, "baju": Color("8a5a2c"), "aksen": Color("3a2616"), "motif": 6, "celana": Color("1c1c20"), "badan": 1, "rambut": 0, "tua": true},
			"sapaan": ["Eh, jagoan gang kita!", "Baik-baik sama tetangga, ya."], "obrolan": ["Kampung ini aman karena semua saling kenal.", "Lapangan itu patungan warga. Jaga baik-baik."]},
		{"nama": "Pak Guru Wahyu", "jenis": "tetangga", "di": Vector3(47.6, 0, 0.6), "arah": Vector3(0.5, 0, 1), "benih": 36,
			"baju": {"lengan": true, "baju": Color("c9b48a"), "celana": Color("4a3d2c"), "badan": 0, "rambut": 2},
			"sapaan": ["PR sudah dikerjakan, %s?" % nm, "Halo, juara!"], "obrolan": ["Main bola sore, belajar malam. Dua-duanya harus jalan.", "Lapangan sekolah boleh dipakai siapa saja."]},
		{"nama": "Ucup", "jenis": "anak", "di": Vector3(50.0, 0, -5.0), "arah": Vector3(1, 0, 0), "benih": 14,
			"baju": {"anak": true, "pendek": true, "baju": Color("f0ede4"), "celana": SD, "rambut": 5, "tinggi": 0.78}},
		{"nama": "Nina", "jenis": "anak", "di": Vector3(52.0, 0, -6.0), "arah": Vector3(-1, 0, 0), "benih": 17,
			"baju": {"anak": true, "wanita": true, "pendek": true, "baju": Color("f0ede4"), "celana": SD, "rambut": 8, "tinggi": 0.74}},
		{"nama": "Mang Karta", "jenis": "tetangga", "urusan": "kebun", "di": Vector3(-51.0, 0, -7.4), "arah": Vector3(-1, 0, 0.1), "benih": 44,
			"baju": {"baju": Color("6f6a4e"), "celana": Color("4a3d2c"), "pendek": true, "badan": 0, "rambut": 0, "tua": true},
			"sapaan": ["Lihat ayam lewat, tidak?", "Awas, bayamnya jangan diinjak."], "obrolan": ["Ayam-ayam itu pintar cari celah pagar.", "Kebun ini punya Pak Darmo, aku yang jaga."]},
		{"nama": "Pak Slamet", "jenis": "tetangga", "di": Vector3(6.8, 0, -82.7), "arah": Vector3(-1, 0, 0.3), "benih": 48,
			"baju": {"lengan": true, "baju": Color("3c5a4a"), "celana": Color("5a5142"), "badan": 0, "rambut": 0, "tua": true},
			"sapaan": ["Jauh juga mainmu, Nak.", "Anginnya enak, ya."], "obrolan": ["Dua minggu lagi panen. Datang, ya, ada makan-makan.", "Konon ada kartu emas di dekat orang-orangan sawah."]},
		{"nama": "Codet", "jenis": "jagoan", "urusan": "duel", "di": Vector3(38.6, 0, 26.9), "arah": Vector3(-1, 0, 0.3), "benih": 33, "teman": 1,
			"baju": {"baju": Color("26272c"), "aksen": Color("a81f26"), "motif": 2, "celana": Color("33456a"), "badan": 1, "rambut": 7, "muka": 14},
			"sapaan": ["Apa lihat-lihat?"], "obrolan": ["Yang menang dua puluh koin. Berani?", "Tanganku gatal, sudah lama tidak ada lawan."]},
		{"nama": "Bolang", "jenis": "jagoan", "di": Vector3(39.9, 0, 27.5), "arah": Vector3(-0.8, 0, -0.5), "benih": 39, "teman": -1,
			"baju": {"baju": Color("4a4d55"), "aksen": Color("1b1c20"), "motif": 0, "celana": Color("23262d"), "badan": 0, "rambut": 1, "muka": 9},
			"sapaan": ["Lewat, ya lewat saja."], "obrolan": ["Codet itu galak, tapi kalau kalah dia bayar."]},
		{"nama": "Teh Rina", "jenis": "jalan", "di": Vector3(65.0, 0, 20.0), "arah": Vector3(0, 0, -1), "benih": 20, "baju": _bu(2),
			"rute": [Vector3(64.8, 0, 26.8), Vector3(64.8, 0, 8.4), Vector3(46.0, 0, 8.2), Vector3(64.6, 0, 5.6), Vector3(64.6, 0, -26.6), Vector3(67.4, 0, 0.0)],
			"sapaan": ["Permisi.", "Sore, %s!" % nm], "obrolan": ["Jalan sore itu obat, lho.", "Di balai warga ada piala lama, coba lihat."]},
		{"nama": "Pak Joko", "jenis": "jalan", "di": Vector3(-78.6, 0, 10.0), "arah": Vector3(0, 0, -1), "benih": 31,
			"baju": {"baju": Color("7a8f5a"), "celana": Color("3a4a5e"), "badan": 1, "rambut": 0, "tua": true},
			"rute": [Vector3(-78.6, 0, 26.6), Vector3(-78.6, 0, -20.0), Vector3(-78.8, 0, -48.6), Vector3(-56.4, 0, -48.6), Vector3(-78.6, 0, -47.0), Vector3(-81.2, 0, 0.0)],
			"sapaan": ["Olahraga, Nak?", "Mari."], "obrolan": ["Dokter suruh jalan sepuluh ribu langkah.", "Kali itu dulu bersih, bisa buat berenang."]},
		{"nama": "Neng Ayu", "jenis": "jalan", "di": Vector3(-20.0, 0, -48.4), "arah": Vector3(1, 0, 0), "benih": 11,
			"baju": {"wanita": true, "baju": Color("d8b04c"), "celana": Color("33456a"), "rambut": 8},
			"rute": [Vector3(-46.0, 0, -48.6), Vector3(2.2, 0, -48.6), Vector3(2.6, 0, -29.6), Vector3(5.2, 0, -48.0), Vector3(38.0, 0, -48.6), Vector3(5.0, 0, -51.6)],
			"sapaan": ["Hai!", "Wah, pemain bola ya?"], "obrolan": ["Dari jembatan, sawahnya kelihatan semua.", "Adikku nge-fans sama kamu."]},
		{"nama": "Kang Dadang", "jenis": "jalan", "di": Vector3(-30.0, 0, 29.4), "arah": Vector3(1, 0, 0), "benih": 37,
			"baju": {"baju": Color("b8b2a4"), "aksen": Color("4a4d55"), "motif": 3, "celana": Color("23262d"), "badan": 0, "rambut": 3},
			"rute": [Vector3(-62.0, 0, 29.4), Vector3(-16.0, 0, 29.4), Vector3(-2.8, 0, 32.0), Vector3(-2.8, 0, 45.0), Vector3(-5.4, 0, 31.0), Vector3(30.0, 0, 26.7), Vector3(-7.0, 0, 26.7)],
			"sapaan": ["Oi, Bro!"], "obrolan": ["Baru dari pasar, titipan istri.", "Warung Mak Yati paling enak gorengannya."]},
	]

## Pengendara sepeda: Andre keliling sendiri, dan ikut balapan.
static func pesepeda() -> Array:
	return [
		{"nama": "Andre", "jenis": "tetangga", "di": Vector3(20.0, 0, -49.0), "arah": Vector3(1, 0, 0), "benih": 25, "cat": Color("2f6fb8"),
			"baju": {"baju": Color("e8e4da"), "aksen": Color("2f6fb8"), "motif": 5, "celana": Color("23262d"), "pendek": true, "badan": 0, "rambut": 2},
			"sapaan": ["Kring kring!", "Awas, minggir!"], "obrolan": ["Sepedaku baru diservis Mas Bejo."]},
		{"nama": "Jono", "jenis": "tetangga", "di": Vector3(-12.6, 0, 46.9), "arah": Vector3(1, 0, 0), "benih": 47, "cat": Color("e2b22c"),
			"baju": {"baju": Color("e0a02c"), "aksen": Color("23262d"), "motif": 2, "celana": Color("33456a"), "pendek": true, "badan": 0, "rambut": 9, "muka": 6},
			"sapaan": ["Tunggu lampu hijau!"], "obrolan": ["Aku belum pernah kalah balapan. Kecuali tiga kali."]},
	]
