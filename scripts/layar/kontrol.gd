extends "res://scripts/layar/dasar.gd"
## Atur, bagian Tombol: tombol layar sentuh. Menggeser letaknya ada di tata_tombol.gd.

const SUSUNAN := {
	"Bawaan": {},
	"Rapat": {"tendang": Vector2(0.905, 0.80), "oper": Vector2(0.795, 0.87), "terobos": Vector2(0.810, 0.665), "lari": Vector2(0.925, 0.565), "gocek": Vector2(0.722, 0.72), "stik": Vector2(0.115, 0.76)},
	"Lebar": {"tendang": Vector2(0.905, 0.80), "oper": Vector2(0.755, 0.885), "terobos": Vector2(0.775, 0.62), "lari": Vector2(0.925, 0.50), "gocek": Vector2(0.655, 0.755), "stik": Vector2(0.15, 0.72)},
	"Kidal": {"tendang": Vector2(0.095, 0.80), "oper": Vector2(0.225, 0.88), "terobos": Vector2(0.210, 0.66), "lari": Vector2(0.080, 0.54), "gocek": Vector2(0.310, 0.74), "stik": Vector2(0.87, 0.75)},
}

class Contoh extends "res://scripts/tata_tombol.gd":
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_dt: float) -> void:
		pass
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.19, 0.24, 0.85))
		_ci.draw_set_transform(Vector2.ZERO)
		var a := Color(1, 1, 1, Settings.tembus)
		for n in NAMA:
			var c := pusat(n)
			_kaca_bulat(c, jari(n), k(), Color(BTN[n]["col"] if n != "stik" else UI.GARIS, 1.0), 0.35 * a.a)
			_tengah(NAMA[n], c, int(jari(n) * 0.34), Color(1, 1, 1, Settings.tembus))

func isi() -> void:
	kepala("Atur", "Tombol layar sentuh")
	tab(app.TAB_ATUR, 1, app.buka_atur)
	var v := panel(Rect2(TEPI, 152, 560, 0), "", {}, 10)
	_angka(v, "Ukuran semua tombol", roundi(Settings.button_scale * 100), func(d: int) -> void: Settings.button_scale = clampf(snappedf(Settings.button_scale + d * 0.1, 0.1), 0.7, 1.4))
	_angka(v, "Terang tombol", roundi(Settings.tembus * 100), func(d: int) -> void: Settings.tembus = clampf(snappedf(Settings.tembus + d * 0.1, 0.1), 0.3, 1.0))
	pilihan(v, "Stik layar", ["Ikut jempol", "Diam"], int(Settings.stik_diam), func(i: int) -> void:
		Settings.stik_diam = i == 1
		_simpan(), 122)
	v.add_child(tulisan("Susunan", 19))
	var b := baris(8)
	for n in SUSUNAN:
		var t := UI.button(n, UI.KUNYIT if Settings.letak == SUSUNAN[n] else Color.WHITE, Vector2(122, 48), 17)
		t.pressed.connect(func() -> void:
			Settings.letak = SUSUNAN[n].duplicate()
			Settings.besar = {}
			_simpan())
		b.add_child(t)
	v.add_child(b)
	var g := UI.button("Geser sendiri satu per satu", Color.WHITE, Vector2(0, 52), 19)
	g.pressed.connect(func() -> void: app.show_screen("tombol"))
	v.add_child(g)
	var c := UI.button("Coba di lapangan", UI.CABAI, Vector2(0, 56), 20)
	c.pressed.connect(func() -> void: app.coba_kontrol("kontrol"))
	v.add_child(c)
	# contoh kecil dengan perbandingan layar ini
	var x := TEPI + 580.0
	var lebar := w - TEPI - x
	var ct := Contoh.new()
	ct.size = Vector2(w, h)
	ct.scale = Vector2.ONE * (lebar / w)
	ct.set_meta("diam", true)
	ct.position = Vector2(x, 152)
	add_child(ct)
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])

func _angka(v: Node, nama: String, nilai: int, ubah: Callable) -> void:
	var b := baris(8)
	var l := tulisan(nama, 19)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(l)
	for d in [-1, 0, 1]:
		if d == 0:
			var a := tulisan("%d%%" % nilai, 20, UI.KAIN, true)
			a.custom_minimum_size = Vector2(76, 0)
			a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_child(a)
			continue
		var t := UI.button("-" if d < 0 else "+", Color.WHITE, Vector2(58, 46), 24)
		t.pressed.connect(func() -> void:
			ubah.call(d)
			_simpan())
		b.add_child(t)
	v.add_child(b)

func _simpan() -> void:
	Settings.save_settings()
	ulang()
