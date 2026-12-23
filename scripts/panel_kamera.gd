extends PanelContainer
## Papan pengaturan kamera: jenis, tinggi, jarak, sudut. Dipakai di menu dan saat jeda.

signal berubah
signal selesai

const UI = preload("res://scripts/ui.gd")
const Kamera = preload("res://scripts/kamera.gd")

class Penanda extends Control:
	var nilai := 0
	func _draw() -> void:
		var y := size.y * 0.5
		draw_line(Vector2(6, y), Vector2(size.x - 6, y), UI.GARIS, 5.0)
		var n := Kamera.GESER
		var w := (size.x - 12.0) / (n * 2)
		for i in n * 2 + 1:
			draw_circle(Vector2(6 + w * i, y), 5.0 if i == n else 3.0, UI.GARIS.lightened(0.3))
		draw_line(Vector2(6 + w * n, y), Vector2(6 + w * (n + nilai), y), UI.NYALA, 5.0)
		draw_circle(Vector2(6 + w * (n + nilai), y), 11.0, UI.NYALA, true, -1.0, true)

func _init() -> void:
	add_theme_stylebox_override("panel", UI.panel().get_theme_stylebox("panel"))

func _ready() -> void:
	_susun()

func _susun() -> void:
	for c in get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for i in Kamera.NAMA.size():
		var b := UI.button(Kamera.NAMA[i], UI.KUNYIT if i == Settings.kamera else Color.WHITE, Vector2(112, 56), 18)
		b.pressed.connect(func() -> void:
			Settings.kamera = i
			_simpan())
		h.add_child(b)
	v.add_child(h)
	var arti := UI.label(Kamera.ARTI[Settings.kamera], 16, Color(UI.TINTA, 0.75))
	arti.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	arti.custom_minimum_size = Vector2(470, 44)
	v.add_child(arti)
	for it in [["Tinggi", "kam_tinggi"], ["Jarak", "kam_jarak"], ["Sudut", "kam_sudut"]]:
		var kunci: String = it[1]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		var l := UI.label(it[0], 20)
		l.custom_minimum_size = Vector2(86, 0)
		r.add_child(l)
		r.add_child(_langkah("-", kunci, -1))
		var p := Penanda.new()
		p.nilai = Settings.get(kunci)
		p.custom_minimum_size = Vector2(236, 40)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(p)
		r.add_child(_langkah("+", kunci, 1))
		v.add_child(r)
	var bawah := HBoxContainer.new()
	bawah.add_theme_constant_override("separation", 10)
	var awal := UI.button("Kembalikan awal", Color.WHITE, Vector2(230, 56), 18)
	awal.pressed.connect(func() -> void:
		Settings.kam_tinggi = 0
		Settings.kam_jarak = 0
		Settings.kam_sudut = 0
		_simpan())
	bawah.add_child(awal)
	var ok := UI.button("Selesai", UI.DAUN, Vector2(230, 56), 20)
	ok.pressed.connect(func() -> void: selesai.emit())
	bawah.add_child(ok)
	v.add_child(bawah)

func _langkah(t: String, kunci: String, d: int) -> Button:
	var b := UI.button(t, Color.WHITE, Vector2(58, 54), 26)
	b.pressed.connect(func() -> void:
		Settings.set(kunci, clampi(Settings.get(kunci) + d, -Kamera.GESER, Kamera.GESER))
		_simpan())
	return b

func _simpan() -> void:
	Settings.save_settings()
	_susun()
	berubah.emit()
