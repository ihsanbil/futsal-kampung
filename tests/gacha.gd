extends Node
## Gacha Kartu Arena: card pemain fiktif rating posisi negara klub
## statistik, peluang dan pity jelas, pack 1x dan 10x, koleksi card,
## reveal card. FOTO_DIR untuk foto.
const App = preload("res://scripts/main.gd")
const Pusat = preload("res://scripts/layar/pusat.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _kartu(id: String, nama: String, tingkat: String, rating: int, posisi: String,
		negara: String, kode: String, klub: String, gaya: String, st: Array) -> Dictionary:
	return {"id": id, "nama": nama, "tingkat": tingkat, "jenis": "kartu pemain",
		"rating": rating, "posisi": posisi, "negara": negara, "kodeNegara": kode,
		"klub": klub, "klubId": "univ-arunika", "julukanKlub": "Surya Gang", "gaya": gaya, "kaki": "Kanan",
		"seri": "Legenda Gang: Pahlawan", "nilai": "Berani membela yang lemah",
		"kisah": "Kapten karangan yang maju paling depan saat timnya terdesak.",
		"statistik": {"lari": st[0], "tembak": st[1], "oper": st[2],
			"gocek": st[3], "jaga": st[4], "fisik": st[5]}}

func _isi() -> Array:
	return [
		_kartu("arka-wisesa", "Dipo Wira", "legenda", 94, "PIVO", "Arunika", "ARU", "Universitas Arunika", "Raja Gang", [92, 95, 88, 94, 55, 82]),
		_kartu("damar-langit", "Damar Langit", "legenda", 91, "ALA", "Samudra", "SAM", "Universitas Samudra Raya", "Sayap Kilat", [96, 88, 90, 93, 60, 78]),
		_kartu("bimo-raksa", "Bimo Raksa", "epik", 87, "FIXO", "Arunika", "ARU", "Universitas Wira Arum", "Benteng Gang", [74, 70, 84, 78, 90, 88]),
		_kartu("cakra-nara", "Cakra Nara", "epik", 86, "ALA", "Kirana", "KIR", "Institut Kirana", "Gocek Ajaib", [90, 84, 87, 91, 58, 74]),
		_kartu("galih-panca", "Galih Panca", "epik", 84, "GK", "Samudra", "SAM", "Universitas Samudra Raya", "Tangan Petir", [62, 40, 82, 66, 91, 84]),
		_kartu("fajar-utomo", "Fajar Utomo", "langka", 79, "ALA", "Teja", "TEJ", "Universitas Teja Larik", "Lari Sayap", [88, 76, 78, 82, 55, 70]),
		_kartu("nadia-larik", "Nadia Larik", "langka", 78, "PIVO", "Larik", "LAR", "Institut Bintang Pasar", "Finisher Dingin", [80, 84, 72, 79, 48, 72]),
		_kartu("dedi-arun", "Dedi Arun", "biasa", 71, "ALA", "Arunika", "ARU", "Universitas Cakrawala Gang", "Pekerja Keras", [78, 68, 70, 74, 56, 66]),
		_kartu("agus-bima", "Agus Bima", "biasa", 70, "FIXO", "Wira", "WIR", "Universitas Wira Arum", "Jaga Ketat", [64, 58, 68, 66, 78, 76]),
		_kartu("budi-arunika", "Budi Arunika", "biasa", 62, "PIVO", "Arunika", "ARU", "Universitas Arunika", "Anak Gang", [68, 66, 60, 66, 44, 64])]

func _foto(n: String) -> void:
	var dir := OS.get_environment("FOTO_DIR")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
	print("FOTO: ", n)

func _ready() -> void:
	# Panggung diam di mutu Rendah dan Kurangi gerak, hidup di mutu lain.
	Settings.pilih_grafis(0)
	Settings.kurangi_gerak = false
	var panggung = Pusat.PanggungGacha.new()
	add_child(panggung)
	_cek(not panggung.is_processing(), "panggung gacha Rendah tetap beranimasi")
	Settings.pilih_grafis(2)
	Settings.kurangi_gerak = true
	var panggung2 = Pusat.PanggungGacha.new()
	add_child(panggung2)
	_cek(not panggung2.is_processing(), "panggung gacha Kurangi gerak tetap beranimasi")
	Settings.kurangi_gerak = false
	panggung.queue_free()
	panggung2.queue_free()

	Data.koin = 1290
	Data.level = 11
	var app = App.new()
	add_child(app)
	Data.awal_selesai = true
	app.mode = "online"
	Online.username = "pemain_a"
	Online._token = "contoh-foto"
	Online.keadaan_save = "tersinkron"
	app._pusat = {"contoh": true, "data": {
		"gacha": {"harga": 100, "pityTarget": 25,
			"peluang": {"biasa": 60, "langka": 28, "epik": 9, "legenda": 3},
			"isi": _isi()},
		"pity": 24, "koleksi": ["dedi-arun", "agus-bima", "arka-wisesa"], "aktif": true}}
	get_viewport().disable_3d = true
	app.buka_pusat(7, "pemain_a")
	await get_tree().create_timer(1.0).timeout
	var layar = app._screen
	var teks: Array = []
	for c in layar.find_children("*", "Button", true, false):
		teks.append((c as Button).text)
	_cek(teks.any(func(t): return String(t).begins_with("Buka pack 1x")), "tombol buka pack 1x hilang: %s" % str(teks))
	_cek(teks.any(func(t): return String(t).begins_with("Buka pack 10x")), "tombol buka pack 10x hilang")
	var label: Array = []
	for c in layar.find_children("*", "Label", true, false):
		label.append((c as Label).text)
	_cek(label.any(func(t): return "jaminan card Epik" in String(t)), "jarak pity tidak jelas")
	_cek(label.any(func(t): return "Legenda 3%" in String(t)), "peluang legenda tidak tampil")
	_cek(label.any(func(t): return "KOLEKSI 3 DARI 10" in String(t)), "progres koleksi tidak tampil")
	_cek(label.any(func(t): return "Kartu Pahlawan" in String(t)), "judul seri pahlawan tidak tampil")
	await _foto("sesudah-card")

	# Card lama tanpa rating dilengkapi data card fiktif yang stabil.
	var lama := Pusat._data_kartu({"id": "seragam-biru", "nama": "Seragam Biru Kampung", "tingkat": "biasa", "jenis": "seragam"})
	_cek(int(lama.get("rating", 0)) > 0 and String(lama.get("posisi", "")) != ""
		and not (lama.get("statistik", {}) as Dictionary).is_empty(), "card lama tidak dilengkapi")
	# Reveal satu card besar.
	var pusat_awal = null
	for c in layar.find_children("*", "Control", true, false):
		if c.has_method("_tampil_reveal"):
			pusat_awal = c
	if pusat_awal != null:
		pusat_awal._data["hasil_daftar"] = [{"item": _isi()[0], "duplikat": false, "kembaliKoin": 0}]
		pusat_awal._gambar()
		await get_tree().create_timer(0.9).timeout
		await _foto("sesudah-card-reveal")
		pusat_awal._data.erase("hasil_daftar")
		pusat_awal._gambar()
		await get_tree().create_timer(0.5).timeout
	# Reveal pack 10 card: grid card mini, duplikat, tombol buka lagi.
	var daftar: Array = []
	for i in 10:
		var item: Dictionary = _isi()[i % _isi().size()]
		daftar.append({"item": item, "duplikat": i < 2, "kembaliKoin": 20 if i < 2 else 0})
	var pusat = null
	for c in layar.find_children("*", "Control", true, false):
		if c.has_method("_tampil_reveal"):
			pusat = c
	_cek(pusat != null, "layar pusat tidak ditemukan")
	if pusat == null:
		print("GACHA GAGAL")
		get_tree().quit(1)
		return
	pusat._data["hasil_daftar"] = daftar
	pusat._data["pity"] = 3
	pusat._gambar()
	await get_tree().create_timer(0.8).timeout
	label = []
	for c in layar.find_children("*", "Label", true, false):
		label.append((c as Label).text)
	_cek(label.any(func(t): return String(t) == "Pack 10 card terbuka"), "reveal pack 10 tidak tampil")
	_cek(label.any(func(t): return "Card duplikat kembali 40 koin" in String(t)), "kembali duplikat 10x salah")
	await _foto("sesudah-card-reveal10")
	# Tab Komunitas: klub universitas fiktif dan komunitas pemain.
	app._pusat = {"contoh": true, "data": {
		"klubUniversitas": [
			{"id": "univ-arunika", "nama": "Universitas Arunika", "singkat": "ARU", "kota": "Kota Arunika", "julukan": "Surya Gang", "gaya": "Menekan tinggi"},
			{"id": "institut-pelita", "nama": "Institut Pelita Kota", "singkat": "PLT", "kota": "Kota Pelita", "julukan": "Lentera Lapangan", "gaya": "Sabar mengoper"}],
		"saya": {"id": "kom-1", "nama": "Gang Fajar FC", "deskripsi": "Mabar sopan tiap sore",
			"terbuka": true, "klub": {"nama": "Universitas Arunika", "julukan": "Surya Gang"},
			"jumlahAnggota": 12, "batasAnggota": 30, "anggotaSaya": true, "peranSaya": "ketua",
			"anggota": [{"username": "pemain_a", "peran": "ketua", "online": true},
				{"username": "kawan_b", "peran": "anggota", "online": false}],
			"papan": [{"username": "pemain_a", "isi": "Mabar Seru-seruan sore ini"}]},
		"komunitas": [{"id": "kom-1", "nama": "Gang Fajar FC", "anggotaSaya": true,
			"jumlahAnggota": 12, "batasAnggota": 30, "terbuka": true,
			"klub": {"nama": "Universitas Arunika", "julukan": "Surya Gang"}, "papan": []},
			{"id": "kom-2", "nama": "Pasar Bintang", "deskripsi": "Latihan gocek bareng",
			"anggotaSaya": false, "jumlahAnggota": 8, "batasAnggota": 30, "terbuka": true,
			"klub": {"nama": "Institut Bintang Pasar", "julukan": "Anak Pasar"}, "papan": []}]}}
	app.buka_pusat(8, "pemain_a")
	await get_tree().create_timer(0.9).timeout
	label = []
	for c in app._screen.find_children("*", "Label", true, false):
		label.append((c as Label).text)
	_cek(label.any(func(t): return "Gang Fajar FC" in String(t)), "komunitas saya tidak tampil")
	_cek(label.any(func(t): return "Universitas Arunika" in String(t)), "klub universitas fiktif tidak tampil")
	var tombol_kom: Array = []
	for c in app._screen.find_children("*", "Button", true, false):
		tombol_kom.append(c)
	_cek(tombol_kom.any(func(t): return t.text == "Sudah punya komunitas" and t.disabled),
		"tombol gabung komunitas lain tidak mati saat sudah punya komunitas")
	await _foto("sesudah-komunitas")
	print("GACHA ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(1 if gagal else 0)
