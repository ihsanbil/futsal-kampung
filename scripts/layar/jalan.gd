extends "res://scripts/layar/dasar.gd"
## Perjalanan: jalan berliku dengan perhentian. Wajah pemainmu berdiri di perhentian berikutnya.

const Jalan = preload("res://scripts/jalan.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Latihan = preload("res://scripts/latihan.gd")
const LayarLatihan = preload("res://scripts/layar/latihan.gd")
const LK := 372.0

static var _kini := -1             # wilayah yang dibuka; -1: tempat perhentian berikutnya
static var _pilih := -1
static var _terakhir := []         # tempat wajah berdiri terakhir kali, untuk dijalankan ke tempat baru

## Satu perhentian: segi enam bernomor, kerucut latihan, atau piala.
class Titik extends Button:
	const UI = preload("res://scripts/ui.gd")
	var p := {}
	var beres := false
	var buka := true
	var kini := false              # perhentian berikutnya
	var dipilih := false
	var t := 0.0
	var gambar: Texture2D          # disimpan di sini: tekstur yang lepas sebelum digambar jadi kotak putih
	func _ready() -> void:
		if p["jenis"] != "babak":
			gambar = load("res://assets/menu/piala%d.png" % (p["isi"] - 1)) if p["jenis"] == "piala" else preload("res://assets/menu/kerucut.png")
		focus_mode = Control.FOCUS_NONE
		flat = true
		add_to_group("pilihan")
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		pressed.connect(func() -> void: Suara.main("klik", 0.6))
		set_process(kini and not Settings.kurangi_gerak)      # denyut diam saat Kurangi gerak
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _segi(r: float) -> PackedVector2Array:
		var o := PackedVector2Array()
		for i in 7:
			o.append(size * 0.5 + Vector2.from_angle(PI / 6.0 + i * PI / 3.0) * r)
		return o
	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		var jago: bool = p["jenis"] == "piala" or p["jenis"] == "babak" and Jenjang.BABAK[p["isi"]].get("jago", false)
		var col: Color = UI.GARIS if not buka else (UI.CABAI if jago else UI.KUNYIT)
		if kini:
			var d := 0.18 if Settings.kurangi_gerak else fmod(t * 0.7, 1.0)
			draw_polyline(_segi(r * (1.0 + 0.35 * d)), Color(col, 0.7 * (1.0 - d)), 3.0, true)
		draw_colored_polygon(_segi(r).slice(0, 6), Color("0a1826").lerp(col, 0.5 if dipilih else (0.28 if beres or kini else 0.12)))
		draw_polyline(_segi(r), col if buka else Color(UI.GARIS, 0.7), 4.0 if dipilih else 2.5, true)
		if not buka:
			UI.Ikon.draw(self, "kunci", c, r * 0.7, UI.SAMAR)
		elif gambar != null:
			var u := gambar.get_size() * (r * (1.35 if p["jenis"] == "piala" else 1.05) / gambar.get_size().y)
			draw_texture_rect(gambar, Rect2(c - u * 0.5, u), false)
		else:
			var s := str(int(p["isi"]) + 1)
			var z := int(r * 0.9)
			var lb := UI.JUDUL.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
			draw_string(UI.JUDUL, c + Vector2(-lb * 0.5, z * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, UI.KAIN)
		if p["jenis"] == "babak" and buka:
			for i in 3:
				UI.Ikon.draw(self, "bintang", c + Vector2((i - 1) * 21.0, r + 13.0), 20.0, UI.EMAS if Data.bintang_ke(p["isi"], i) else UI.GARIS)
		elif beres:
			UI.Ikon.draw(self, "bintang", c + Vector2(0, r + 13.0), 22.0, UI.EMAS)

## Garis jalan di belakang perhentian: yang sudah dilewati menyala.
class Garis extends Control:
	const UI = preload("res://scripts/ui.gd")
	var titik: Curve2D
	var sampai := 0.0
	func _draw() -> void:
		var pj := titik.get_baked_length()
		draw_polyline(titik.get_baked_points(), Color("0a1826", 0.9), 20.0, true)
		var s := 0.0
		while s < pj:
			var nyala := s < sampai
			draw_line(titik.sample_baked(s), titik.sample_baked(minf(s + 13.0, pj)), UI.KUNYIT if nyala else UI.GARIS, 6.0 if nyala else 4.0, true)
			s += 24.0

func isi() -> void:
	app._dari_jalan = true
	var b := Jalan.berikut()
	if _kini < 0:
		_kini = b[0] if not b.is_empty() else 0
		_pilih = b[1] if not b.is_empty() else 0
	kepala("Perjalanan", "%d%% menuju legenda" % int(Jalan.persen() * 100.0))
	tab(Jalan.WILAYAH.map(func(x: Array) -> String: return x[0]), _kini, func(i: int) -> void:
		_kini = i
		_pilih = b[1] if not b.is_empty() and b[0] == i else 0
		ulang())
	var s := Jalan.perhentian(_kini)
	_pilih = clampi(_pilih, 0, s.size() - 1)
	var r := Rect2(TEPI, 150, w - TEPI * 2.0 - LK - 14, h - 150 - 52)
	panel(r)
	_jalan(r, s, b)
	_peti(Rect2(r.position + Vector2(18, r.size.y - 78), Vector2(r.size.x - 36, 60)))
	_rincian(s[_pilih], b)
	petunjuk([["A", "Pilih"], ["L1", "Wilayah"], ["B", "Kembali"]])

func _tempat(r: Rect2, n: int, i: int) -> Vector2:
	var u := float(i) / maxf(1.0, n - 1)
	var tengah := r.position.y + (r.size.y - 78) * 0.53
	return Vector2(lerpf(r.position.x + 70, r.end.x - 80, u), tengah + (0.26 if i % 2 == 0 else -0.16) * (r.size.y - 78) * (0.55 if i == n - 1 else 1.0))

func _jalan(r: Rect2, s: Array, b: Array) -> void:
	var n := s.size()
	var k := Curve2D.new()
	var lb := (r.size.x - 150.0) / (n - 1)
	for i in n:
		k.add_point(_tempat(r, n, i), Vector2(-lb * 0.5, 0), Vector2(lb * 0.5, 0))
	var gr := Garis.new()
	gr.titik = k
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(gr, Vector2.ZERO, size)
	var kini: int = b[1] if not b.is_empty() and b[0] == _kini else -1
	gr.sampai = k.get_closest_offset(_tempat(r, n, kini)) if kini >= 0 else (k.get_baked_length() + 1.0 if Jalan.maju(_kini)[0] == n else 0.0)
	for i in n:
		var t := Titik.new()
		t.p = s[i]
		t.beres = Jalan.selesai(_kini, s[i])
		t.buka = t.beres or Jalan.terbuka(_kini, s[i])
		t.kini = i == kini
		t.dipilih = i == _pilih
		t.pressed.connect(func() -> void:
			_pilih = i
			ulang())
		var u := 104.0 if s[i]["jenis"] == "piala" else 78.0
		taruh(t, _tempat(r, n, i) - Vector2(u, u) * 0.5, Vector2(u, u))
	if kini < 0:
		return
	# wajahmu berjalan dari perhentian lama ke yang baru
	var wj: Control = app._wajah(Data.tim_laga(Data.tim), 4, 58)
	taruh(wj, Vector2.ZERO, Vector2(58, 58))
	var ke := gr.sampai
	var dari := ke
	if _terakhir.size() == 2 and _terakhir[0] == _kini and _terakhir[1] < kini:
		dari = k.get_closest_offset(_tempat(r, n, _terakhir[1]))
	_terakhir = [_kini, kini]
	var gerak := func(x: float) -> void:
		wj.position = k.sample_baked(x) - Vector2(29, 104)
		gr.sampai = x
		gr.queue_redraw()
	gerak.call(dari)
	wj.set_meta("diam", true)      # letaknya diatur di sini, bukan oleh animasi masuk layar
	if dari < ke:
		if Settings.kurangi_gerak:
			gerak.call(ke)
		else:
			create_tween().tween_method(gerak, dari, ke, 1.1).set_trans(Tween.TRANS_SINE).set_delay(0.35)

func _peti(r: Rect2) -> void:
	var m := Jalan.maju(_kini)
	var a := baris(14)
	a.alignment = BoxContainer.ALIGNMENT_BEGIN
	a.add_child(tulisan("Hadiah %s" % Jalan.WILAYAH[_kini][0], 19, UI.KAIN, true))
	a.add_child(UI.coin_row(Jalan.PETI[_kini], 20, UI.EMAS))
	var bt := batang(float(m[0]) / m[1], UI.EMAS, 10)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.add_child(bt)
	if Jalan.peti_siap(_kini):
		var u := UI.button("Ambil", UI.EMAS, Vector2(130, 52), 20)
		u.pressed.connect(func() -> void:
			var n := Jalan.ambil_peti(_kini)
			Suara.main("naik", 0.9)
			ulang()
			app.toast("+%d koin" % n))
		a.add_child(u)
	else:
		a.add_child(tulisan("Sudah diambil" if Jalan.peti_diambil(_kini) else "%d/%d" % m, 19, UI.DAUN if Jalan.peti_diambil(_kini) else UI.KAIN, true))
	taruh(a, r.position, r.size)

func _rincian(p: Dictionary, b: Array) -> void:
	var x := w - TEPI - LK
	var v := panel(Rect2(x, 150, LK, h - 150 - 110), "", {}, 10)
	var buka := Jalan.selesai(_kini, p) or Jalan.terbuka(_kini, p)
	var kini: bool = not b.is_empty() and b[0] == _kini and b[1] == _pilih
	v.add_child(tulisan("BERIKUTNYA" if kini else ("SELESAI" if Jalan.selesai(_kini, p) else ("TERBUKA" if buka else "TERKUNCI")), 16, UI.EMAS if kini else UI.SAMAR, true))
	var jd := tulisan(String(p["nama"]), 28, UI.KAIN, true)
	v.add_child(pas(jd, LK - 36))
	match String(p["jenis"]):
		"babak":
			var d: Dictionary = Jenjang.BABAK[p["isi"]]
			v.add_child(app._lawan_baris(app._lawan_babak(p["isi"]), 56, 21))
			if d["skor"] != [0, 0]:
				v.add_child(tulisan("Mulai dari %d - %d" % d["skor"], 17, UI.CABAI))
			v.add_child(garis())
			for i in 3:
				var g := baris(10)
				g.add_child(UI.icon("bintang", 26, UI.EMAS if Data.bintang_ke(p["isi"], i) else UI.GARIS))
				g.add_child(paragraf(Jenjang.teks(d["syarat"][i]), 18, UI.KAIN))
				v.add_child(g)
			v.add_child(sela())
			v.add_child(paragraf("Satu bintang cukup untuk lanjut.", 16))
		"piala":
			v.add_child(paragraf("Tiga laga grup, semifinal, lalu final. Juara di sini membuka piala berikutnya.", 18))
			v.add_child(UI.coin_row(int(Data.TINGKAT[p["isi"] - 1]["hadiah"]), 22, UI.EMAS))
		_:
			if p["isi"] == "tutorial":
				v.add_child(paragraf("Lari, oper, tembak, lalu gocek. Sebentar saja.", 18))
				v.add_child(UI.coin_row(100, 22, UI.EMAS))
			else:
				var l: Dictionary = Latihan.JENIS[p["isi"]]
				var hr: String = Jalan.WILAYAH[_kini][2]
				v.add_child(paragraf(String(l["arti"]), 18))
				v.add_child(garis())
				var pt := LayarLatihan.Peta.new()
				pt.jenis = p["isi"]
				pt.size_flags_vertical = Control.SIZE_EXPAND_FILL
				pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
				v.add_child(pt)
				v.add_child(paragraf("Raih nilai %s: %d %s" % [hr, l["batas"][Latihan.HURUF.find(hr)], l["satuan"]], 19, UI.EMAS))
	var u := utama(("Main lagi" if Jalan.selesai(_kini, p) else "Main") if buka else "Terkunci", "", _main.bind(p), Rect2(x, h - 98, LK, 74))
	u.disabled = not buka
	u.modulate.a = 1.0 if buka else 0.5

func _main(p: Dictionary) -> void:
	_kini = -1 if not Jalan.selesai(_kini, p) else _kini      # sepulang laga, buka lagi di perhentian berikutnya
	match String(p["jenis"]):
		"babak":
			app.buka_vs("babak", p["isi"])
		"latihan":
			app._main_latihan(p["isi"], {"kembali": "jalan"})
		"piala":
			var t: int = p["isi"]
			if int(Data.karier["tingkat"]) == t and not Data.karier_selesai():
				app.show_screen("karier")
			elif Data.karier_selesai():
				Data.mulai_karier(t)
				app.show_screen("karier")
			else:
				tanya("Tinggalkan turnamen sekarang?", "Hasil %s akan hilang." % Data.TINGKAT[int(Data.karier["tingkat"]) - 1]["nama"], "Mulai baru", func() -> void:
					Data.mulai_karier(t)
					app.show_screen("karier"))
