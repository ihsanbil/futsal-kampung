extends PanelContainer
## Papan taktik: gambar formasi dan tiga pilihan cara main. Dipakai di menu dan saat jeda.

signal berubah(isi: Dictionary)
signal selesai

const UI = preload("res://scripts/ui.gd")
const Taktik = preload("res://scripts/taktik.gd")
var isi := Taktik.AWAL.duplicate()
var nama := []                 # nama pemain urut peran, untuk gambar
var nomor := []                # nomor punggung yang sama urutannya, untuk memilih penendang
var warna := UI.KUNYIT
var tombol_selesai := false

class Gambar extends Control:
	var papan
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var g := Color(UI.KAIN, 0.35)
		draw_rect(r, Color(0.05, 0.19, 0.24, 0.85))
		draw_rect(r.grow(-6), g, false, 1.5)
		draw_line(Vector2(6, 6 + 0), Vector2(size.x - 6, 6), g, 1.5)
		draw_arc(Vector2(size.x * 0.5, 6), size.x * 0.16, 0, PI, 24, g, 1.5, true)
		draw_arc(Vector2(size.x * 0.5, size.y - 6), size.x * 0.27, PI, TAU, 28, g, 1.5, true)
		var f := UI.badan(600)
		var tempat: Array = Taktik.FORMASI[papan.isi["formasi"]]["jaga"]
		for i in 5:
			var v: Vector2 = tempat[i]
			var c := Vector2(size.x * (0.5 + v.y / 20.0), remap(v.x + [-1.5, 0.0, 1.5][papan.isi["garis"]] * float(i > 0), -20.0, 1.0, size.y - 16, 22))
			draw_circle(c, 13, UI.EMAS if i == 0 else papan.warna, true, -1.0, true)
			draw_arc(c, 13, 0, TAU, 28, UI.KAIN, 2.0, true)
			if i < papan.nama.size():
				var t: String = papan.nama[i]
				var lb := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
				draw_string(f, Vector2(clampf(c.x - lb * 0.5, 4, size.x - lb - 4), c.y + (28 if i > 0 else -18)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.KAIN)

func _ready() -> void:
	add_theme_stylebox_override("panel", UI.panel().get_theme_stylebox("panel"))
	_susun()

func _pilih(k: String, v) -> void:
	isi[k] = v
	berubah.emit(isi)
	_susun()

func _susun() -> void:
	for c in get_children():
		c.queue_free()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	add_child(h)
	var g := Gambar.new()
	g.papan = self
	g.custom_minimum_size = Vector2(230, 330)
	h.add_child(g)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	h.add_child(v)
	_deret(v, "Formasi", Taktik.FORMASI.keys(), Taktik.FORMASI.keys().find(isi["formasi"]), func(i: int) -> void: _pilih("formasi", Taktik.FORMASI.keys()[i]), 90)
	var a := UI.label(Taktik.FORMASI[isi["formasi"]]["arti"], 16, UI.SAMAR)
	a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	a.custom_minimum_size = Vector2(380, 42)
	v.add_child(a)
	for k in Taktik.PILIHAN:
		_deret(v, Taktik.NAMA[k], Taktik.PILIHAN[k], isi[k], func(i: int) -> void: _pilih(k, i), 122)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 9)
	h.add_child(v2)
	for k in Taktik.MATI:
		_deret(v2, Taktik.NAMA[k], Taktik.MATI[k], isi[k], func(i: int) -> void: _pilih(k, i), 122)
	if nomor.size() >= 5:
		v2.add_child(UI.label("Penendang bebas dan penalti", 16, UI.SAMAR))
		var g2 := GridContainer.new()
		g2.columns = 3
		g2.add_theme_constant_override("h_separation", 7)
		g2.add_theme_constant_override("v_separation", 7)
		for i in 5:
			var n: int = 0 if i == 0 else int(nomor[i])
			var t := UI.button("Terbaik" if i == 0 else String(nama[i]), UI.KUNYIT if int(isi["penendang"]) == n else Color.WHITE, Vector2(122, 44), 17)
			t.clip_text = true
			t.pressed.connect(func() -> void: _pilih("penendang", n))
			g2.add_child(t)
		v2.add_child(g2)
	if tombol_selesai:
		var b := UI.button("Selesai", UI.CABAI, Vector2(0, 52), 20)
		b.pressed.connect(func() -> void: selesai.emit())
		v2.add_child(b)

func _deret(v: Node, judul: String, daftar: Array, kini: int, pilih: Callable, lebar: float) -> void:
	v.add_child(UI.label(judul, 16, UI.SAMAR))
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 7)
	for i in daftar.size():
		var t := UI.button(String(daftar[i]), UI.KUNYIT if i == kini else Color.WHITE, Vector2(lebar, 44), 17)
		t.pressed.connect(pilih.bind(i))
		b.add_child(t)
	v.add_child(b)
