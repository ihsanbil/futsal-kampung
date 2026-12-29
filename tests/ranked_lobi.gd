extends Node
## Regresi: berpasangan dari antrean Ranked wajib mendarat di lobi
## menu Ranked sendiri, bukan Main Bareng Seru-seruan (foto IHSAN
## 28 Des 2026). Ranked saling lawan di Arena nasional, tanpa
## pilihan Satu tim.
const App = preload("res://scripts/main.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _teks(n: Node, keluar: Array) -> void:
	if n is Label:
		keluar.append((n as Label).text)
	if n is Button:
		keluar.append((n as Button).text)
	for c in n.get_children():
		_teks(c, keluar)

func _isi(n: Node) -> Array:
	var k: Array = []
	_teks(n, k)
	return k

func _siap(n: Node) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "SIAP"):
			return b
	return null

func _ready() -> void:
	get_viewport().disable_3d = true
	var app = App.new()
	add_child(app)
	await get_tree().process_frame
	Data.awal_selesai = true
	app.mode = "offline"
	app._mabar["mode_online"] = "ranked"
	app._mabar["langkah"] = "tuan"
	app._mabar["jenis"] = 1          # sisa pilihan santai tidak boleh bocor
	app._mabar["lapangan"] = 0
	app._mabar["lawan"] = {"username": "lawan_uji", "platform": "mobile"}
	app._mabar["chat"] = []
	app.show_screen("ranked")
	await get_tree().process_frame
	_cek(app._last_screen == "ranked", "layar tujuan bukan ranked")
	_cek(String(app._mabar.get("langkah", "")) == "tuan",
		"lobi ranked ditutup show_screen")
	_cek(String(app._mabar.get("mode_online", "")) == "ranked",
		"mode ranked hilang di lobi")
	var teks: Array = []
	_teks(app, teks)
	var semua := "\n".join(teks)
	_cek(semua.contains("RANKED"), "judul Ranked tidak tampil")
	_cek(semua.contains("LAWANMU"), "label Lawanmu tidak tampil")
	_cek(semua.contains("Arena nasional"), "Arena nasional tidak tampil")
	_cek(semua.contains("lawan_uji"), "username lawan tidak tampil")
	_cek(not semua.contains("MAIN BARENG"), "masih berjudul Main Bareng")
	_cek(not semua.contains("Seru-seruan"), "masih disebut Seru-seruan")
	_cek(not semua.contains("Satu tim"), "pilihan Satu tim bocor ke Ranked")
	_cek(not semua.contains("TEMANMU"), "lawan masih disebut Temanmu")
	# Dua pemain punya tombol SIAP yang sama, tuan rumah maupun tamu.
	for peran in ["tuan", "tamu"]:
		app._mabar["langkah"] = peran
		Mabar._lepas()
		Mabar.peran = peran
		Mabar.jalur = "online"
		app.show_screen("ranked")
		await get_tree().process_frame
		_cek(_siap(app) != null and _siap(app).disabled, peran + ": SIAP bisa ditekan sebelum lawan tersambung")
		_cek(not "\n".join(_isi(app)).contains("MAIN"), peran + ": masih ada tombol MAIN")
		Mabar._teman = 1
		Mabar.teman_tim = Mabar.rapikan(Data.tim_laga(Data.tim))
		app.show_screen("ranked")
		await get_tree().process_frame
		_cek(_siap(app) != null and not _siap(app).disabled, peran + ": SIAP mati padahal lawan sudah tersambung")
		_cek("\n".join(_isi(app)).count("Belum siap") == 2, peran + ": keadaan siap dua pemain tidak tampil")
	# Laga dimulai tuan rumah hanya kalau dua duanya siap.
	var mulai := [0]
	Mabar.dua_siap.disconnect(Mabar.dua_siap.get_connections()[0]["callable"])
	Mabar.dua_siap.connect(func() -> void: mulai[0] += 1)
	Mabar.peran = "tuan"
	Mabar._lawan_punya_siap = true
	Mabar.siap_saya = true
	Mabar._periksa_siap()
	_cek(mulai[0] == 0, "laga mulai padahal lawan belum siap")
	Mabar._terima_kendali(JSON.stringify({"type": "ready"}))
	_cek(mulai[0] == 1 and Mabar.siap_lawan, "laga tidak mulai padahal dua duanya siap")
	Mabar.siap_lawan = false
	Mabar._lawan_punya_siap = false      # game lama tidak punya tombol SIAP
	Mabar._periksa_siap()
	_cek(mulai[0] == 2, "lawan dengan game lama ditunggu selamanya")
	Mabar._lepas()
	app._mabar["langkah"] = "tuan"
	app._mabar["mode_online"] = "ranked"
	# Keluar lobi membersihkan mode, ruang kode berikutnya tidak
	# mewarisi Ranked.
	app.show_screen("beranda")
	_cek(String(app._mabar.get("mode_online", "")) == "",
		"mode ranked tidak dibersihkan sesudah keluar lobi")
	print("RANKED LOBI ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(1 if gagal > 0 else 0)
