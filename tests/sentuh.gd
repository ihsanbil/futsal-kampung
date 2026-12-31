extends Node
## Sentuhan yang meleset sedikit tetap mengenai tombolnya, tanpa mencuri sentuhan milik tombol atau kolom sebelahnya.
const UI = preload("res://scripts/ui.gd")
var salah := 0
var kena := ""

func _cek(ok: bool, n: String) -> void:
	print("LULUS " if ok else "GAGAL ", n)
	salah += int(not ok)

func _tombol(n: String, r: Rect2) -> Button:
	var b := UI.button(n, Color.WHITE, r.size, 18)
	b.position = r.position
	add_child(b)
	b.size = r.size
	b.pressed.connect(func() -> void: kena = n)
	return b

func _ketuk(p: Vector2, geser := Vector2.ZERO) -> String:
	kena = ""
	for tekan in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = get_viewport().get_final_transform() * (p + (Vector2.ZERO if tekan else geser))
		e.pressed = tekan
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
	return kena

func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	var atas := _tombol("Satu", Rect2(300, 200, 200, 44))
	_tombol("Dua", Rect2(300, 254, 200, 44))
	var kolom := LineEdit.new()
	kolom.position = Vector2(300, 320)
	kolom.size = Vector2(200, 40)
	kolom.add_to_group("pilihan")
	add_child(kolom)
	await get_tree().process_frame
	_cek(await _ketuk(Vector2(400, 222)) == "Satu", "ketuk tepat di tengah")
	_cek(await _ketuk(Vector2(400, 184)) == "Satu", "meleset 16 satuan di atas tombol tetap kena")
	_cek(await _ketuk(Vector2(400, 184), Vector2(0, -6)) == "Satu", "jari bergeser sedikit sebelum diangkat tetap kena")
	_cek(await _ketuk(Vector2(400, 247)) == "Satu", "di sela dua tombol, yang terdekat yang kena")
	_cek(await _ketuk(Vector2(400, 252)) == "Dua", "di sela dua tombol, yang terdekat yang kena (bawah)")
	_cek(await _ketuk(Vector2(400, 170)) == "", "meleset 30 satuan tidak menekan apa pun")
	_cek(await _ketuk(Vector2(400, 322)) == "", "sentuhan di kolom isian tidak dicuri tombol di atasnya")
	atas.disabled = true
	_cek(await _ketuk(Vector2(400, 184)) == "", "tombol mati tidak menarik sentuhan")
	# daftar yang digulir: tombol yang tersembunyi di luar bingkainya tidak ikut
	var gulir := ScrollContainer.new()
	gulir.position = Vector2(700, 200)
	gulir.size = Vector2(300, 100)
	add_child(gulir)
	var v := VBoxContainer.new()
	gulir.add_child(v)
	for i in 5:
		var b := UI.button("Baris %d" % i, Color.WHITE, Vector2(280, 60), 18)
		b.pressed.connect(func() -> void: kena = "Baris %d" % i)
		v.add_child(b)
	await get_tree().process_frame
	await get_tree().process_frame
	_cek(await _ketuk(Vector2(800, 340)) == "", "tombol di luar bingkai gulir tidak ikut")
	_cek(await _ketuk(Vector2(800, 230)) == "Baris 0", "tombol di dalam gulir normal")
	# lapis di atas menutup tombol di belakangnya
	var lapis := Control.new()
	lapis.add_to_group("lapis")
	lapis.size = Vector2(1280, 720)
	add_child(lapis)
	_cek(await _ketuk(Vector2(400, 300)) == "", "tombol di belakang jendela tidak ikut")
	print("SENTUH: SELESAI, salah %d" % salah)
	get_tree().quit(int(salah > 0))
