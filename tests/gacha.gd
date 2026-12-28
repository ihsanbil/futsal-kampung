extends Node
## Gacha Kapsul Arena: panggung hidup ringan, peluang dan pity jelas,
## putar 1x dan 10x, koleksi terlihat, reveal hasil. FOTO_DIR untuk foto.
const App = preload("res://scripts/main.gd")
const Pusat = preload("res://scripts/layar/pusat.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _isi() -> Array:
	return [
		{"id": "seragam-biru", "nama": "Seragam Biru Kampung", "tingkat": "biasa", "jenis": "seragam"},
		{"id": "bola-bintang", "nama": "Bola Bintang", "tingkat": "biasa", "jenis": "bola"},
		{"id": "efek-konfeti", "nama": "Efek Gol Konfeti", "tingkat": "langka", "jenis": "efek gol"},
		{"id": "kartu-kiper", "nama": "Kartu Koleksi Kiper", "tingkat": "langka", "jenis": "kartu pemain"},
		{"id": "seragam-emas", "nama": "Seragam Emas Arena", "tingkat": "epik", "jenis": "seragam"},
		{"id": "bola-panda", "nama": "Bola Panda", "tingkat": "epik", "jenis": "bola"},
		{"id": "kartu-legenda", "nama": "Kartu Koleksi Legenda Gang", "tingkat": "legenda", "jenis": "kartu pemain"}]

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
		"pity": 24, "koleksi": ["seragam-biru", "bola-bintang"], "aktif": true}}
	get_viewport().disable_3d = true
	app.buka_pusat(7, "pemain_a")
	await get_tree().create_timer(1.0).timeout
	var layar = app._screen
	var teks: Array = []
	for c in layar.find_children("*", "Button", true, false):
		teks.append((c as Button).text)
	_cek(teks.any(func(t): return String(t).begins_with("Putar 1x")), "tombol putar 1x hilang: %s" % str(teks))
	_cek(teks.any(func(t): return String(t).begins_with("Putar 10x")), "tombol putar 10x hilang")
	var label: Array = []
	for c in layar.find_children("*", "Label", true, false):
		label.append((c as Label).text)
	_cek(label.any(func(t): return "jaminan Epik" in String(t)), "jarak pity tidak jelas")
	_cek(label.any(func(t): return "Legenda 3%" in String(t)), "peluang legenda tidak tampil")
	_cek(label.any(func(t): return "KOLEKSI 2 DARI 7" in String(t)), "progres koleksi tidak tampil")
	await _foto("sesudah-gacha")

	# Reveal 10 putaran: grid hasil, duplikat, dan tombol putar lagi.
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
	_cek(label.any(func(t): return String(t) == "Hasil 10 putaran"), "reveal 10x tidak tampil")
	_cek(label.any(func(t): return "Duplikat kembali 40 koin" in String(t)), "kembali duplikat 10x salah")
	await _foto("sesudah-gacha-reveal10")
	print("GACHA ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(1 if gagal else 0)
