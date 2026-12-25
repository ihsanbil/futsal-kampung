extends "res://scripts/layar/dasar.gd"
## Pilih lawan sebelum laga: cara main, tim kiri dan kanan, seragam, dan aturan. Pilihannya diingat di Settings.vs.

const Skuad = preload("res://scripts/skuad.gd")
const Kartu = preload("res://scripts/layar/kartu.gd")
const Stik = preload("res://scripts/stik.gd")
const CARA := ["Lawan komputer", "Lawan teman", "Satu tim berdua"]
const LAPANGAN := ["gang", "gang_malam", "gor", "arena"]

var _siap2 := false
var _kick: Button
var _geser := 0.0

class Bidang extends Control:
	var warna := UI.KUNYIT
	var judul := ""
	var sub := ""
	func _draw() -> void:
		var g = Kaca.buat({"tepi": Color(warna, 0.85), "tebal": 2.0, "pijar": 8.0, "sudut": [22.0, 16.0, 16.0, 16.0], "atas": Color(warna.darkened(0.80), 0.80), "bawah": Color(warna.darkened(0.88), 0.74)})
		draw_style_box(g, Rect2(Vector2.ZERO, size))
		var l := 226.0
		draw_polygon(PackedVector2Array([Vector2(23, 2), Vector2(l, 2), Vector2(l - 58, 62), Vector2(2, 62), Vector2(2, 23)]), PackedColorArray([Color(warna, 0.55), Color(warna, 0.22), Color(warna, 0.12), Color(warna, 0.30), Color(warna, 0.5)]))
		draw_polyline(PackedVector2Array([Vector2(l, 2), Vector2(l - 58, 62), Vector2(2, 62)]), Color(warna, 0.9), 2.0, true)
		draw_string(UI.JUDUL, Vector2(26, 33), judul, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UI.KAIN)
		draw_string(UI.badan(600), Vector2(26, 54), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, warna.lightened(0.25))
		# siku tebal di sudut
		for p in [[Vector2(0, 90), Vector2(0, 22), Vector2(22, 0), Vector2(120, 0)], [Vector2(size.x, size.y - 90), Vector2(size.x, size.y - 16), Vector2(size.x - 16, size.y), Vector2(size.x - 110, size.y)]]:
			draw_polyline(PackedVector2Array(p), warna.lightened(0.2), 4.0, true)

class Tengah extends Control:
	func _draw() -> void:
		Kartu.lukis_vs(self, size * 0.5, 108.0)

class Bintang extends Control:
	var isi := 3.0
	var warna := UI.KUNYIT
	func _draw() -> void:
		for i in 5:
			var c := Vector2(11 + i * 25, size.y * 0.5)
			var p := PackedVector2Array()
			for k in 10:
				p.append(c + Vector2.from_angle(-PI / 2 + TAU * k / 10.0) * (11.0 if k % 2 == 0 else 4.7))
			draw_colored_polygon(p, Color(UI.GARIS, 0.55))
			if isi >= i + 1:
				draw_colored_polygon(p, warna)
			elif isi >= i + 0.5:
				draw_colored_polygon(PackedVector2Array([p[0], p[5], p[6], p[7], p[8], p[9]]), warna)

func _bebas() -> bool:
	return app.vs["jenis"] == "bebas"

func isi() -> void:
	var v: Dictionary = app.vs
	_siap2 = v.get("siap2", false)
	var b := IconButton.new()
	b.kind = "kembali"
	b.bg = UI.KAIN
	b.pressed.connect(func() -> void: app.show_screen(app.vs_asal()))
	taruh(b, Vector2(TEPI, 18), Vector2(56, 56))
	var pil := baris(6)
	for i in 3:
		if i == 1 and not _bebas():
			continue
		var t := UI.button(CARA[i], UI.KUNYIT if v["cara"] == i else Color.WHITE, Vector2(174, 44), 17)
		t.pressed.connect(func() -> void:
			v["cara"] = i
			v["siap2"] = false
			_simpan())
		pil.add_child(t)
	add_child(pil)
	pil.reset_size()
	pil.position = Vector2((w - pil.get_combined_minimum_size().x) * 0.5, 20)
	var info := tulisan(app.vs_judul(), 17, UI.SAMAR)
	add_child(info)
	info.reset_size()
	info.position = Vector2(w - TEPI - info.get_combined_minimum_size().x, 32)
	tab(["Tim", "Aturan"], v["tab"], func(i: int) -> void:
		v["tab"] = i
		_simpan(), 70.0)
	if v["tab"] == 1:
		_aturan()
	else:
		_tim()
	_bawah()

func _tim() -> void:
	var v: Dictionary = app.vs
	var cw := minf(560.0, (w - TEPI * 2.0 - 150.0) * 0.5)
	var ch := h - 132.0 - 124.0
	var kiri := Rect2(TEPI, 132, cw, ch)
	var kanan := Rect2(w - TEPI - cw, 132, cw, ch)
	var nama2: String = ["KOMPUTER", "PEMAIN 2", "KOMPUTER"][v["cara"]]
	for it in [[0, kiri, UI.KUNYIT, "PEMAIN 1" if v["cara"] != 2 else "KALIAN BERDUA", "KANDANG"], [1, kanan, UI.CABAI, nama2, "TANDANG"]]:
		var bd := Bidang.new()
		bd.warna = it[2]
		bd.judul = it[3]
		bd.sub = it[4]
		bd.mouse_filter = Control.MOUSE_FILTER_STOP
		bd.gui_input.connect(_usap.bind(it[0]))
		taruh(bd, it[1].position, it[1].size)
	var tg := Tengah.new()
	tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(tg, Vector2(w * 0.5 - 90, 132 + ch * 0.5 - 90), Vector2(180, 180))
	for s in 2:
		var r: Rect2 = [kiri, kanan][s]
		var tl: Dictionary = app.vs_tim(s)
		app.pajang(s, tl, 4, Vector2(r.end.x - 104, r.end.y + 18), ch * 1.02, 16.0 if s == 0 else -30.0)
	pemain_di_sini()
	for s in 2:
		_isi_kartu(s, [kiri, kanan][s])

func _isi_kartu(s: int, r: Rect2) -> void:
	var asli: Dictionary = app.vs_asli(s)
	var tl: Dictionary = app.vs_tim(s)
	var warna: Color = [UI.KUNYIT, UI.CABAI][s]
	var bisa: bool = app.vs_bisa_ganti(s)
	var v := kolom(8)
	var a := baris(12)
	a.add_child(app._logo(tl, 70))
	var n := kolom(1)
	var nm := tulisan(String(asli["nama"]).to_upper(), 25, UI.KAIN, true)
	nm.clip_text = true
	nm.custom_minimum_size.x = 236
	n.add_child(nm)
	var bt := Bintang.new()
	bt.warna = warna
	bt.isi = Skuad.bintang(asli)
	bt.custom_minimum_size = Vector2(130, 24)
	n.add_child(bt)
	n.add_child(tulisan(String(Data.GAYA[asli["gaya"]]["nama"]) if Data.GAYA.has(asli.get("gaya", "")) else "Tim kamu", 16, UI.SAMAR))
	a.add_child(n)
	v.add_child(a)
	v.add_child(sela(0, 2))
	var ang := Skuad.angka(asli)
	for i in 3:
		var k := kolom(3)
		var x := baris(4)
		var l := tulisan(["Laju", "Skil", "Bertahan"][i], 16, UI.SAMAR)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		x.add_child(l)
		x.add_child(tulisan(str(ang[i]), 18, UI.KAIN, true))
		k.add_child(x)
		k.add_child(batang(ang[i] / 100.0, warna, 6))
		k.custom_minimum_size.x = 226
		k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(k)
	var kt := baris(6)
	for i in 2:
		var t := UI.button(["Kandang", "Tandang"][i], (UI.KUNYIT if s == 0 else UI.CABAI) if app.vs["kit"][s] == i else Color.WHITE, Vector2(110, 42), 16)
		t.pressed.connect(func() -> void:
			app.vs["kit"][s] = i
			_simpan())
		kt.add_child(t)
	v.add_child(sela(0, 2))
	v.add_child(kt)
	if r.size.y > 430.0:
		var d: Array = asli["pemain"].slice(0, 5)
		var urut := range(5)
		urut.sort_custom(func(p: int, q: int) -> bool: return Skuad.nilai(d[p], p) > Skuad.nilai(d[q], q))
		for i in urut.slice(0, 3):
			v.add_child(tulisan("%d  %s" % [Skuad.nilai(d[i], i), d[i]["nama"]], 17))
	taruh(v, r.position + Vector2(26, 76))
	if bisa:
		for i in 2:
			var t := UI.button("‹" if i == 0 else "›", Color.WHITE, Vector2(54, 48), 30)
			t.pressed.connect(_ganti.bind(s, -1 if i == 0 else 1))
			taruh(t, Vector2(r.position.x + 236 + i * 58, r.position.y + 9), Vector2(52, 46))

func _ganti(s: int, d: int) -> void:
	app.vs_geser(s, d)
	_simpan()

func _usap(e: InputEvent, s: int) -> void:
	if e is InputEventScreenTouch:
		_geser = 0.0
	elif e is InputEventScreenDrag and app.vs_bisa_ganti(s):
		_geser += e.relative.x
		if absf(_geser) > 90.0:
			var d := -1 if _geser > 0.0 else 1
			_geser = 0.0
			_ganti(s, d)

func _aturan() -> void:
	var v: Dictionary = app.vs
	var p := panel(Rect2((w - 760) * 0.5, 146, 760, 0), "", {}, 14)
	if _bebas():
		pilihan(p, "Lapangan", LAPANGAN.map(func(x: String) -> String: return app.LAPANGAN_NAMA[x]), LAPANGAN.find(v["lapangan"]), func(i: int) -> void:
			v["lapangan"] = LAPANGAN[i]
			_simpan(), 138)
	else:
		p.add_child(tulisan("Lapangan: %s" % app.LAPANGAN_NAMA[app.vs_lapangan()], 19))
	if v["jenis"] != "babak":
		pilihan(p, "Lama satu babak", ["2 menit", "3 menit", "5 menit"], [2, 3, 5].find(Settings.half_minutes), func(i: int) -> void:
			Settings.half_minutes = [2, 3, 5][i]
			_simpan(), 138)
		if v["cara"] != 1:
			pilihan(p, "Level komputer", Settings.LEVEL, Settings.level, func(i: int) -> void:
				Settings.level = i
				_simpan(), 138)
	if _bebas():
		pilihan(p, "Kalau seri", ["Selesai", "Adu penalti"], int(v["gugur"]), func(i: int) -> void:
			v["gugur"] = i == 1
			_simpan(), 138)
	if v["cara"] == 1:
		p.add_child(paragraf("Kekuatan kedua tim disamakan, jadi yang menentukan cuma mainnya.", 17))
	var g: String = app.vs_asli(1).get("gaya", "")
	if v["cara"] != 1 and Data.GAYA.has(g):
		p.add_child(garis())
		p.add_child(paragraf("%s: %s" % [Data.GAYA[g]["nama"], Data.GAYA[g]["saran"]], 18, UI.KAIN))

func _bawah() -> void:
	var v: Dictionary = app.vs
	_kick = utama("Lanjut", "Atur susunan pemain", _lanjut, Rect2(w * 0.5 - 170, h - 106, 340, 82))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({}).isian(16, 9))
	var b := baris(22)
	p.add_child(b)
	var al: Array = app.alat_main(v["cara"] != 0)
	for i in (2 if v["cara"] != 0 else 1):
		var k := baris(10)
		k.add_child(tulisan("P%d" % (i + 1), 24, [UI.KUNYIT, UI.CABAI][i], true))
		var t := kolom(0)
		var ada: bool = i == 0 or al[1] >= 0
		t.add_child(tulisan((("Papan ketik" if PC.aktif else "Layar sentuh") if al[0] < 0 else "Stik") if i == 0 else ("Stik" if ada else "Belum ada stik"), 16))
		t.add_child(tulisan("Siap" if i == 0 or _siap2 else ("Tekan %s" % Pad.nama_tombol("A", al[1]) if ada else "Sambungkan dulu"), 15, UI.DAUN if i == 0 or _siap2 else UI.EMAS))
		k.add_child(t)
		b.add_child(k)
	taruh(p, Vector2(TEPI, h - 96))

func _lanjut() -> void:
	var v: Dictionary = app.vs
	if v["cara"] != 0 and app.alat_main(true)[1] < 0:
		app.toast("Pemain 2 perlu satu stik Bluetooth atau USB")
		return
	if v["cara"] != 0 and not _siap2:
		app.toast("Tunggu pemain 2 menekan tombol siap")
		return
	app.show_screen("susunan")

## Stik pemain 2 hanya mengatur sisinya sendiri: arah mengganti tim, bahu mengganti seragam, bawah menyatakan siap.
func _input(e: InputEvent) -> void:
	if app == null or app.vs["cara"] == 0 or not (e is InputEventJoypadButton or e is InputEventJoypadMotion) or e.device != app.alat_main(true)[1]:
		return
	get_viewport().set_input_as_handled()
	if not e is InputEventJoypadButton or not e.pressed:
		return
	match e.button_index:
		JOY_BUTTON_A:
			app.vs["siap2"] = not _siap2
			ulang()
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if app.vs["cara"] == 1:
				_ganti(1, -1 if e.button_index == JOY_BUTTON_DPAD_LEFT else 1)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if app.vs["cara"] == 1:
				app.vs["kit"][1] = 1 - int(app.vs["kit"][1])
				_simpan()

func _simpan() -> void:
	app.vs_simpan()
	ulang()
