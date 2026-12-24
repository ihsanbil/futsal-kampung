extends "res://scripts/layar/dasar.gd"
## Latihan: enam menu latihan bernilai, 30 babak tantangan, main bebas, belajar main, dan rekor.

const Latihan = preload("res://scripts/latihan.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Gaya = preload("res://scripts/gaya.gd")
const TAB := ["Latihan", "Tantangan", "Main bebas", "Belajar", "Rekor"]

static var _kini := 0
static var _pilih := "giring"
static var _sulit := 0

func isi() -> void:
	kepala("Latihan", "Asah kaki, naikkan kemampuan")
	tab(TAB, _kini, func(i: int) -> void:
		_kini = i
		ulang())
	match _kini:
		0: _menu()
		1: _tantangan()
		2: _bebas()
		3: _belajar()
		4: _rekor()
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["B", "Kembali"]])

static func catatan(jenis: String) -> Dictionary:
	return (Data.klub.get("latih", {}) as Dictionary).get(jenis, {})

## Segi enam berisi huruf nilai, dengan daun di kiri dan kanan untuk A dan S.
class Lencana extends Control:
	var huruf := "-"
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		var col: Color = Latihan.WARNA[huruf]
		if huruf in ["A", "S"]:
			for s in [-1.0, 1.0]:
				for i in 5:
					var a: float = PI * 0.5 + s * (0.55 + i * 0.36)
					var p := c + Vector2.from_angle(a) * r * 1.22
					var d := Vector2.from_angle(a + float(s) * 1.25) * r * 0.24
					draw_colored_polygon(PackedVector2Array([p - d, p + d.orthogonal() * 0.42, p + d, p - d.orthogonal() * 0.42]), Color(col, 0.85))
		for it in [[1.0, col], [0.86, Color(0.03, 0.08, 0.13)], [0.76, Color(col, 0.55)], [0.72, Color(0.05, 0.11, 0.17)]]:
			var q := PackedVector2Array()
			for i in 6:
				q.append(c + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * r * float(it[0]))
			draw_colored_polygon(q, it[1])
		var u := int(r * 1.0)
		var f := UI.JUDUL
		var l := f.get_string_size(huruf, HORIZONTAL_ALIGNMENT_LEFT, -1, u).x
		draw_string(f, c + Vector2(-l * 0.5, u * 0.36), huruf, HORIZONTAL_ALIGNMENT_LEFT, -1, u, col)

## Lapangan kecil miring dengan gambar jalannya latihan.
class Peta extends Control:
	var jenis := "giring"
	func _t(u: float, v: float) -> Vector2:
		var x := u * 0.5 + v * 0.22
		var y := v * 0.5 - u * 0.16
		return size * 0.5 + Vector2(x * size.x * 0.68, y * size.y * 0.66)
	func _garis(p: Array, col: Color, tebal := 1.5) -> void:
		var q := PackedVector2Array()
		for i in p:
			q.append(_t(i.x, i.y))
		draw_polyline(q, col, tebal, true)
	func _kerucut(u: float, v: float) -> void:
		var p := _t(u, v)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 2), p + Vector2(0, -13), p + Vector2(6, 2)]), Color("ff7a2a"))
	func _orang(u: float, v: float, col: Color) -> void:
		var p := _t(u, v)
		draw_circle(p + Vector2(0, -15), 4.0, col, true, -1.0, true)
		draw_line(p + Vector2(0, -11), p + Vector2(0, -4), col, 5.0, true)
		draw_line(p + Vector2(0, -5), p + Vector2(-3, 1), col, 2.5, true)
		draw_line(p + Vector2(0, -5), p + Vector2(3, 1), col, 2.5, true)
	func _panah(a: Vector2, b: Vector2, col: Color) -> void:
		var p := _t(a.x, a.y)
		var q := _t(b.x, b.y)
		var d := (q - p).normalized()
		draw_line(p, q - d * 6.0, col, 2.5, true)
		draw_colored_polygon(PackedVector2Array([q, q - d * 10.0 + d.orthogonal() * 5.0, q - d * 10.0 - d.orthogonal() * 5.0]), col)
	func _draw() -> void:
		var g := Color(UI.KUNYIT, 0.55)
		draw_colored_polygon(PackedVector2Array([_t(-1, -1), _t(1, -1), _t(1, 1), _t(-1, 1)]), Color(0.05, 0.22, 0.30, 0.85))
		_garis([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)], UI.KUNYIT, 2.0)
		_garis([Vector2(0, -1), Vector2(0, 1)], g)
		var b := []
		for i in 25:
			b.append(Vector2(cos(TAU * i / 24.0) * 0.15, sin(TAU * i / 24.0) * 0.3))
		_garis(b, g)
		for s in [-1.0, 1.0]:
			var a := []
			for i in 13:
				var k := -PI / 2 + PI * i / 12.0
				a.append(Vector2(s - s * cos(k) * 0.3, sin(k) * 0.6))
			_garis(a, g)
			var p := [_t(s, -0.18), _t(s, 0.18)]
			draw_polyline(PackedVector2Array([p[0], p[0] + Vector2(0, -20), p[1] + Vector2(0, -20), p[1]]), Color.WHITE, 2.5, true)
		var o := Color("ffa04a")
		match jenis:
			"giring":
				var q := []
				for i in 41:
					var u := -0.8 + 1.5 * i / 40.0
					q.append(Vector2(u, sin((u + 0.8) * 13.0) * 0.34))
				_garis(q, o, 2.5)
				for i in 6:
					_kerucut(-0.68 + i * 0.242, 0.0)
				_orang(-0.88, 0.0, UI.KUNYIT)
			"tembak":
				for k in [Vector2(0.5, -0.5), Vector2(0.55, 0.0), Vector2(0.5, 0.5)]:
					_panah(k, Vector2(0.97, k.y * 0.25), o)
				_orang(0.42, 0.0, UI.KUNYIT)
				_orang(0.95, 0.0, Color("ff6a5a"))
			"bebas":
				_orang(0.3, 0.45, UI.KUNYIT)
				for i in 3:
					_orang(0.6 + i * 0.03, 0.12 + i * 0.13, Color("ff6a5a"))
				_orang(0.95, 0.0, Color("ff6a5a"))
				_panah(Vector2(0.34, 0.4), Vector2(0.97, -0.12), o)
			"penalti":
				_orang(0.6, 0.0, UI.KUNYIT)
				_orang(0.95, 0.0, Color("ff6a5a"))
				_panah(Vector2(0.66, 0.0), Vector2(0.98, -0.14), o)
			"rondo":
				var s := [Vector2(-0.6, 0), Vector2(0, -0.7), Vector2(0.6, 0), Vector2(0, 0.7)]
				for i in 4:
					_panah(s[i], s[(i + 1) % 4], o)
				for i in s:
					_orang(i.x, i.y, UI.KUNYIT)
				_orang(0.0, 0.0, Color("ff6a5a"))
			"gocek":
				var q := []
				for i in 33:
					q.append(Vector2(-0.3 + 0.7 * i / 32.0, sin(i / 32.0 * TAU) * 0.4))
				_garis(q, o, 2.5)
				_orang(-0.36, 0.0, UI.KUNYIT)
				_orang(0.05, 0.0, Color("ff6a5a"))

# ------------------------------------------------------------------ enam latihan
func _menu() -> void:
	var lk := 380.0
	var lb := (w - TEPI * 2.0 - lk - 14.0 - 24.0) / 3.0
	var tg := (h - 150.0 - 24.0 - 12.0) / 2.0
	var i := 0
	for j: String in Latihan.JENIS:
		var r := Rect2(TEPI + (i % 3) * (lb + 12.0), 150 + (i / 3) * (tg + 12.0), lb, tg)
		_kartu(j, r)
		i += 1
	_rincian(Rect2(w - TEPI - lk, 150, lk, h - 150 - 110))
	utama("Mulai", "", func() -> void: app._main_latihan(_pilih, {"sulit": _sulit}), Rect2(w - TEPI - lk, h - 98, lk, 74))

func _kartu(j: String, r: Rect2) -> void:
	var d: Dictionary = Latihan.JENIS[j]
	var c := catatan(j)
	var b := UI.button("", UI.KUNYIT if j == _pilih else Color.WHITE, r.size)
	b.pressed.connect(func() -> void:
		_pilih = j
		ulang())
	taruh(b, r.position, r.size)
	var n := tulisan(d["nama"], 22, UI.KAIN, true)
	b.add_child(n)
	n.position = Vector2(18, 14)
	pas(n, r.size.x - 36)
	var ik := Peta.new()
	ik.jenis = j
	ik.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ik)
	ik.size = Vector2(r.size.x - 116, r.size.y - 100)
	ik.position = Vector2(6, 46)
	var l := Lencana.new()
	l.huruf = c.get("huruf", "-")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(92, 92)
	l.position = Vector2(r.size.x - 108, r.size.y * 0.5 - 52)
	b.add_child(l)
	var t1 := tulisan("Rekor", 14, UI.SAMAR)
	var t2 := tulisan(_ribu(int(c.get("poin", 0))) if c.has("poin") else "Belum main", 21, UI.KAIN, true)
	t1.position = Vector2(18, r.size.y - 58)
	t2.position = Vector2(18, r.size.y - 40)
	b.add_child(t1)
	b.add_child(t2)

static func _ribu(n: int) -> String:
	return str(n) if n < 1000 else "%d.%03d" % [n / 1000, n % 1000]

func _rincian(r: Rect2) -> void:
	var d: Dictionary = Latihan.JENIS[_pilih]
	var c := catatan(_pilih)
	var v := panel(r, "", {}, 7)
	v.add_child(tulisan(d["nama"], 26, UI.KAIN, true))
	v.add_child(paragraf(d["arti"], 17))
	var p := Peta.new()
	p.jenis = _pilih
	p.custom_minimum_size = Vector2(0, 120)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(p)
	var a := baris(6)
	for i in 3:
		var b := UI.button(Latihan.TINGKAT[i], UI.KUNYIT if i == _sulit else Color.WHITE, Vector2(0, 44), 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_sulit = i
			ulang())
		a.add_child(b)
	v.add_child(a)
	# nilai yang bisa diraih, dengan hadiah sekali untuk tiap nilai
	var sudah: int = int(c.get("hadiah", 0))
	var g := baris(6)
	for i in 4:
		var k := kolom(0)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hr := tulisan("%s  %s" % [Latihan.HURUF[i], _ribu(int(d["batas"][i]) * 100)], 18, Latihan.WARNA[Latihan.HURUF[i]], true)
		hr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(hr)
		var hd := tulisan("sudah" if i < sudah else "+%d koin" % Latihan.HADIAH[i], 14, UI.SAMAR if i < sudah else UI.EMAS)
		hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(hd)
		g.add_child(k)
	v.add_child(g)
	var nm: Array = (d["naik"] as Array).map(func(x: String) -> String: return Skuad.MAMPU[x])
	var n := int(c.get("naik", 0))
	v.add_child(paragraf("Nilai %s pertama: %s +1 untuk pemain inti" % ["A" if n == 0 else "S", " dan ".join(nm)] if n < 2 else "%s sudah naik penuh dari latihan ini" % " dan ".join(nm), 15, UI.KUNYIT))

# ------------------------------------------------------------------ tantangan
func _tantangan() -> void:
	if app._babak < 0:
		app._babak = Data.babak_berikut()
	var n: int = Jenjang.BABAK.size()
	var hal: int = app._babak / 10
	var lk := 400.0
	var v := panel(Rect2(TEPI, 150, w - TEPI * 2.0 - lk - 14, h - 150 - 24), "", {}, 14)
	var a := baris(8)
	for g in 3:
		var b := UI.button(["Gang", "GOR", "Arena"][g], UI.KUNYIT if g == hal else Color.WHITE, Vector2(130, 50), 19)
		b.pressed.connect(func() -> void:
			app._babak = clampi(Data.babak_berikut() if Data.babak_berikut() / 10 == g else g * 10, 0, n - 1)
			ulang())
		a.add_child(b)
	a.add_child(sela())
	a.add_child(UI.icon("bintang", 30, UI.EMAS))
	a.add_child(tulisan("%d/%d" % [Data.total_bintang(), n * 3], 23, UI.KAIN, true))
	v.add_child(a)
	var kisi := GridContainer.new()
	kisi.columns = 5
	kisi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kisi.add_theme_constant_override("h_separation", 12)
	kisi.add_theme_constant_override("v_separation", 12)
	for i in range(hal * 10, hal * 10 + 10):
		kisi.add_child(_petak(i))
	v.add_child(kisi)
	var d: Dictionary = Jenjang.BABAK[app._babak]
	var opp: Dictionary = app._lawan_babak(app._babak)
	var q := panel(Rect2(w - TEPI - lk, 150, lk, h - 150 - 110), "", {}, 10)
	q.add_child(tulisan(String(d["nama"]), 26, UI.CABAI if d.get("jago", false) else UI.KAIN, true))
	q.add_child(app._lawan_baris(opp, 60, 22))
	var kr := baris(10)
	kr.add_child(tulisan("Kekuatan", 16, UI.SAMAR))
	var kb := batang(float(d["kuat"]), UI.CABAI, 10)
	kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kr.add_child(kb)
	kr.add_child(tulisan("%d:%02d" % [int(d["detik"]) / 60, int(d["detik"]) % 60], 17))
	q.add_child(kr)
	if d["skor"] != [0, 0]:
		q.add_child(tulisan("Mulai dari %d - %d" % d["skor"], 17, UI.CABAI))
	q.add_child(garis())
	for k in 3:
		var b := baris(10)
		b.add_child(UI.icon("bintang", 28, UI.EMAS if Data.bintang_babak(app._babak) > k else UI.GARIS))
		b.add_child(paragraf(Jenjang.teks(d["syarat"][k]), 18, UI.KAIN))
		q.add_child(b)
	var hd := baris(8)
	hd.add_child(tulisan("Tiap bintang baru", 16, UI.SAMAR))
	hd.add_child(UI.coin_row(Jenjang.hadiah_bintang(app._babak), 20))
	q.add_child(hd)
	var buka := Data.babak_terbuka(app._babak)
	var u := utama("Main" if buka else "Terkunci", "", func() -> void: app.buka_vs("babak", app._babak), Rect2(w - TEPI - lk, h - 98, lk, 74))
	u.disabled = not buka
	u.modulate.a = 1.0 if buka else 0.5

func _petak(i: int) -> Button:
	var d: Dictionary = Jenjang.BABAK[i]
	var buka := Data.babak_terbuka(i)
	var kini: bool = i == app._babak
	var b := UI.button("", UI.KUNYIT if kini else (UI.REDUP if not buka else (UI.CABAI if d.get("jago", false) else Color.WHITE)), Vector2(0, 0))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := kolom(4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	if buka:
		var l := tulisan(str(i + 1), 34, UI.KAIN, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	else:
		var ik: Control = UI.icon("kunci", 36, UI.SAMAR)
		ik.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ik)
	var s := baris(2)
	s.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in 3:
		s.add_child(UI.icon("bintang", 24, UI.EMAS if Data.bintang_babak(i) > k else Color(UI.GARIS, 0.8)))
	v.add_child(s)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in v.find_children("*", "Control", true, false):
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	b.pressed.connect(func() -> void:
		app._babak = i
		ulang())
	return b

# ------------------------------------------------------------------ main bebas, belajar, rekor
func _dua_sisi(judul: String, teks: String, tombol: String, tekan: Callable, isi_: Callable) -> void:
	var lb := minf(600.0, w * 0.48)
	pemain_di_sini()
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2((TEPI + lb + w) * 0.5, h - 60), minf(h - 200.0, 560.0), -14.0)
	var v := panel(Rect2(TEPI, 150, lb, h - 150 - 110), "", {}, 10)
	v.add_child(tulisan(judul, 28, UI.KAIN, true))
	v.add_child(paragraf(teks, 18))
	isi_.call(v)
	utama(tombol, "", tekan, Rect2(TEPI, h - 98, lb, 74))

func _bebas() -> void:
	_dua_sisi("Main bebas", "Kamu, tiga teman, dan satu kiper lawan. Tidak ada waktu dan tidak ada nilai. Tekan jeda untuk selesai.", "Mulai",
		func() -> void: app._main_latihan("santai"), func(v: Control) -> void:
			var pt := Peta.new()
			pt.jenis = ""
			pt.custom_minimum_size = Vector2(0, 150)
			pt.size_flags_vertical = Control.SIZE_EXPAND_FILL
			v.add_child(pt)
			for t in ["Coba gocekan dan juggling", "Coba umpan terobosan dan salto", "Coba letak tombolmu"]:
				var b := baris(10)
				b.add_child(UI.icon("bola", 24, UI.KUNYIT))
				b.add_child(tulisan(t, 19))
				v.add_child(b))

func _belajar() -> void:
	var tahu: Dictionary = Data.klub.get("gocek", {})
	_dua_sisi("Belajar main", "Delapan langkah pendek, dari gerak sampai merebut bola. Boleh dilewati.", "Mulai" if not catatan("tutorial").has("poin") else "Ulangi",
		func() -> void: app._main_latihan("tutorial"), func(v: Control) -> void:
			var g := GridContainer.new()
			g.columns = 2
			g.add_theme_constant_override("h_separation", 30)
			g.add_theme_constant_override("v_separation", 8)
			for i in Latihan.TUTORIAL.size():
				g.add_child(tulisan("%d  %s" % [i + 1, Latihan.TUTORIAL[i][1]], 19, UI.DAUN if catatan("tutorial").has("poin") else UI.KAIN))
			v.add_child(g)
			if not catatan("tutorial").has("poin"):
				var a := baris(8)
				a.add_child(tulisan("Hadiah", 17, UI.SAMAR))
				a.add_child(UI.coin_row(100, 22))
				v.add_child(a)
			v.add_child(garis())
			var b := baris(10)
			b.add_child(tulisan("Gocekan yang sudah dikuasai", 18))
			b.add_child(sela())
			b.add_child(tulisan("%d/%d" % [tahu.size(), Gaya.DAFTAR.size()], 21, UI.KUNYIT, true))
			v.add_child(b)
			v.add_child(batang(float(tahu.size()) / Gaya.DAFTAR.size(), UI.KUNYIT, 10))
			var t := UI.button("Belajar gocekan", Color.WHITE, Vector2(0, 52), 19)
			t.pressed.connect(func() -> void: app._main_latihan("gocek", {"sulit": 0}))
			v.add_child(t))

func _rekor() -> void:
	var v := panel(Rect2(TEPI, 150, w - TEPI * 2.0, h - 150 - 24), "", {}, 6)
	var total := 0
	var beres := 0
	for j: String in Latihan.JENIS:
		var c := catatan(j)
		total += int(c.get("poin", 0))
		beres += int(c.has("poin"))
		var b := baris(18)
		var l := Lencana.new()
		l.huruf = c.get("huruf", "-")
		l.custom_minimum_size = Vector2(62, 62)
		b.add_child(l)
		var n := tulisan(Latihan.JENIS[j]["nama"], 22, UI.KAIN, true)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(n)
		for t in [[Latihan.TINGKAT[int(c.get("sulit", 0))] if c.has("poin") else "", UI.SAMAR, 110, 18], ["%d kali main" % int(c.get("main", 0)), UI.SAMAR, 140, 18], [_ribu(int(c.get("poin", 0))), UI.KUNYIT, 120, 26]]:
			var x := tulisan(t[0], t[3], t[1], t[3] > 20)
			x.custom_minimum_size.x = t[2]
			x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.add_child(x)
		v.add_child(b)
	v.add_child(garis())
	var a := baris(10)
	a.add_child(tulisan("%d dari %d latihan pernah dimainkan" % [beres, Latihan.JENIS.size()], 18, UI.SAMAR))
	a.add_child(sela())
	a.add_child(tulisan("Total  %s" % _ribu(total), 26, UI.EMAS, true))
	v.add_child(a)
