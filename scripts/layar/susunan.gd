extends "res://scripts/layar/dasar.gd"
## Susunan pemain dan cara main, tepat sebelum kick off. Perubahan timmu sendiri langsung tersimpan.

const Skuad = preload("res://scripts/skuad.gd")
const Taktik = preload("res://scripts/taktik.gd")
const Papan = preload("res://scripts/papan_susunan.gd")

var _papan
var _kotak: VBoxContainer
var _rinci: VBoxContainer

class Enam extends Control:
	var angka := 80
	func _draw() -> void:
		var c := size * 0.5
		var p := PackedVector2Array()
		for i in 7:
			p.append(c + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * size.y * 0.48)
		draw_colored_polygon(p.slice(0, 6), Color(UI.KUNYIT, 0.14))
		draw_polyline(p, UI.KUNYIT, 2.5, true)
		draw_string(UI.JUDUL, Vector2(0, c.y + 11), str(angka), HORIZONTAL_ALIGNMENT_CENTER, size.x, 31, UI.KAIN)

class Mini extends Control:
	var formasi := "1-2-1"
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.17, 0.27, 0.6))
		draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(1, 1, 1, 0.18), 1.0)
		for i in range(1, 5):
			var v: Vector2 = Taktik.FORMASI[formasi]["jaga"][i]
			draw_circle(Vector2(size.x * (0.5 + v.y / 19.0), remap(v.x, -15.0, -2.0, size.y - 9, 9)), 4.0, UI.KUNYIT, true, -1.0, true)

func isi() -> void:
	var asli: Dictionary = app.vs_asli(0)
	var tl: Dictionary = app.vs_tim(0)
	var lw: Dictionary = app.vs_asli(1)
	kepala("Susunan pemain", "%s vs %s" % [asli["nama"], lw["nama"]], _nilai(asli), "vs")
	_papan = Papan.new()
	_papan.tim = tl
	_papan.pemain = asli["pemain"]
	_papan.formasi = tl["taktik"]["formasi"]
	_papan.pilih = clampi(app.susunan_pilih, 0, 9)
	var lk := minf(700.0, w * 0.54)
	taruh(_papan, Vector2(TEPI, 100), Vector2(lk, h - 100 - 26))
	var x := TEPI + lk + 26.0
	var lr := w - TEPI - x
	_kotak = panel(Rect2(x, 100, lr, 0), "", {}, 9)
	_taktik(tl["taktik"])
	_rinci = panel(Rect2(x, h - 292, lr, 176), "", {}, 6)
	_isi_rinci(_papan.pilih)
	pemain_di_sini()
	_papan.terpilih.connect(func(i: int) -> void:
		app.susunan_pilih = i
		_isi_rinci(i))
	_papan.berubah.connect(func() -> void:
		Data.simpan()
		ulang())
	var o := UI.button("Pilihkan terbaik", Color.WHITE, Vector2(164, 60), 18)
	o.pressed.connect(func() -> void:
		Skuad.otomatis(asli)
		Data.simpan()
		ulang()
		app.toast("Lima terbaik sudah dipasang"))
	taruh(o, Vector2(x, h - 92))
	utama("Kick off", "", app.mulai_vs, Rect2(w - TEPI - minf(300, lr - 180), h - 102, minf(300, lr - 180), 78))
	petunjuk([["A", "Pilih, lalu tukar"], ["B", "Kembali"]])

func _nilai(t: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({}).isian(16, 8))
	var b := baris(8)
	b.add_child(tulisan("Nilai tim", 18, UI.SAMAR))
	b.add_child(tulisan(str(Skuad.rata(t)), 26, UI.KUNYIT, true))
	p.add_child(b)
	return p

func _taktik(t: Dictionary) -> void:
	var asli: Dictionary = app.vs_asli(0)
	var f := baris(8)
	for n in Taktik.FORMASI:
		var b := UI.button("", UI.KUNYIT if n == t["formasi"] else Color.WHITE, Vector2(0, 92))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := kolom(2)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 8
		v.offset_right = -8
		v.offset_top = 7
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := Mini.new()
		m.formasi = n
		m.custom_minimum_size = Vector2(0, 54)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(m)
		var l := tulisan(n, 17, UI.KAIN, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		b.add_child(v)
		b.pressed.connect(func() -> void: _ubah(asli, t, "formasi", n))
		f.add_child(b)
	_kotak.add_child(f)
	for k in Taktik.PILIHAN:
		pilihan(_kotak, Taktik.NAMA[k], Taktik.PILIHAN[k], t[k], func(i: int) -> void: _ubah(asli, t, k, i), 108)

func _ubah(asli: Dictionary, t: Dictionary, k: String, isi_) -> void:
	t[k] = isi_
	asli["taktik"] = t.duplicate()
	Data.simpan()
	ulang()

func _isi_rinci(i: int) -> void:
	for c in _rinci.get_children():
		_rinci.remove_child(c)
		c.queue_free()
	var p: Dictionary = _papan.pemain[i]
	var peran: int = i if i < 5 else int(p["posisi"])
	_rinci.add_child(tulisan("%d  %s %s" % [int(p["nomor"]), p["nama"], p.get("marga", "")], 24, UI.KAIN, true))
	_rinci.add_child(tulisan("%s, %s" % [Skuad.PERAN[peran], Skuad.khas(p).to_lower()], 17, UI.KUNYIT))
	var b := baris(14)
	var e := Enam.new()
	e.angka = Skuad.nilai(p, peran)
	e.custom_minimum_size = Vector2(72, 76)
	b.add_child(e)
	for k in Skuad.MAMPU:
		var v := kolom(0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var a := tulisan("Tepis" if k == "tahan" and peran == 0 else (Skuad.MAMPU[k] if k != "tahan" else "Tahan"), 14, UI.SAMAR)
		var n := tulisan(str(int(p["mampu"][k])), 23, UI.KAIN, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(a)
		v.add_child(n)
		b.add_child(v)
	_rinci.add_child(b)
	var tl: Dictionary = _papan.tim
	app._panggung.pajang(0, _papan.kit(i), int(p["wajah"]), Vector2(w - TEPI - 50, h - 124), 205.0, -18.0, "g/pinggang", false)
