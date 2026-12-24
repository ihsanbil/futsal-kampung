extends Node
## Perjalanan dari simpanan kosong sampai tamat: urutan, kunci, peti, dan pulangnya ke layar yang benar.
## godot --headless --fixed-fps 60 --path . res://tests/jalan.tscn
const Jalan = preload("res://scripts/jalan.gd")
const App = preload("res://scripts/main.gd")
var salah := 0

func _cek(ok: bool, t: String) -> void:
	print("JALAN: ", "" if ok else "GAGAL ", t)
	salah += int(not ok)

func _tombol(akar: Node, teks: String) -> Button:
	for b in akar.find_children("*", "Button", true, false):
		if b.text == teks or b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.to_lower() == teks.to_lower()):
			return b
	return null

func _ready() -> void:
	seed(4)
	Data.tim = Data.Skuad.lengkap(Data.tim_awal())
	Data.bintang = {}
	Data.juara = []
	Data.klub = Data.Klub.kosong()
	Data.level = 1
	Data.xp = 0
	Data.tingkat_terbuka = 1
	Data.mulai_karier(1)
	var app = App.new()
	add_child(app)
	await get_tree().process_frame
	_cek(Jalan.berikut() == [0, 0] and Jalan.nama_berikut() == "Belajar main", "pemain baru mulai dari belajar")
	app.show_screen("jalan")
	await get_tree().process_frame
	_tombol(app._screen, "main").pressed.emit()
	await get_tree().process_frame
	_cek(app._match != null and app._match.cfg["mode"] == "tutorial", "tombol Main membuka belajar main")
	Data.hasil_latihan("tutorial", 6, 0)
	app._on_keluar("lanjut")
	await get_tree().process_frame
	_cek(app._last_screen == "jalan" and Jalan.berikut() == [0, 1], "pulang ke Perjalanan, lanjut ke perhentian kedua")
	# tantangan: lewat layar VS, main, lalu pulang
	_tombol(app._screen, "main").pressed.emit()
	await get_tree().process_frame
	_cek(app._last_screen == "vs" and app.vs["babak"] == 0 and app.vs_asal() == "jalan", "tantangan pertama lewat layar pilih lawan")
	app.mulai_vs()
	await get_tree().process_frame
	_cek(app._last_cfg.get("babak", -1) == 0 and app._last_cfg["kembali"] == "jalan", "sepulang tantangan kembali ke Perjalanan")
	app.show_screen("beranda")
	await get_tree().process_frame
	app.buka_vs("babak", 0)
	_cek(app.vs_asal() == "latihan", "dari menu Latihan pulangnya tetap ke Latihan")
	# 42 perhentian, belajar main sudah selesai di atas.
	# jalan sampai tamat: yang berikutnya tidak pernah terkunci, dan hanya itu yang perlu diselesaikan
	var macet := ""
	var n := 0
	var peti := 0
	while not Jalan.berikut().is_empty() and n < 60:
		var b := Jalan.berikut()
		var p: Dictionary = Jalan.perhentian(b[0])[b[1]]
		n += 1
		if not Jalan.terbuka(b[0], p):
			macet = "%s terkunci" % p["nama"]
			break
		if Jalan.peti_siap(b[0]) or Jalan.ambil_peti(b[0]) > 0:
			macet = "peti %d terbuka sebelum waktunya" % b[0]
			break
		match String(p["jenis"]):
			"babak":
				Data.hasil_babak(p["isi"], [true, false, false])
			"latihan":
				Data.hasil_latihan(p["isi"], 40, 0)
			"piala":
				var r := RandomNumberGenerator.new()
				Data.mulai_karier(p["isi"])
				while not Data.karier_selesai():
					Data.siapkan_ronde()
					Data.hasil_karier(5 + r.randi_range(0, 2), 0)
		if Jalan.peti_siap(b[0]):
			var k: int = Data.koin
			peti += int(Jalan.ambil_peti(b[0]) == Data.koin - k and Data.koin > k and Jalan.ambil_peti(b[0]) == 0)
	_cek(macet == "" and Jalan.berikut().is_empty() and n == 41, "tamat setelah %d perhentian %s" % [n, macet])
	_cek(peti == 6 and is_equal_approx(Jalan.persen(), 1.0), "enam hadiah wilayah, masing-masing sekali (%d)" % peti)
	Data.simpan()
	Data.muat()
	_cek(range(6).all(func(w: int) -> bool: return Jalan.peti_diambil(w)) and Jalan.berikut().is_empty(), "tetap tamat sesudah dimuat ulang")
	for l in ["beranda", "jalan"]:
		app.show_screen(l)
		await get_tree().process_frame
	for i in 6:
		app._screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == String(Jalan.WILAYAH[i][0]).to_upper())[0].pressed.emit()
		await get_tree().process_frame
	_cek(app._last_screen == "jalan", "semua wilayah bisa dibuka setelah tamat")
	print("JALAN: selesai, salah %d" % salah)
	get_tree().quit(int(salah > 0))
