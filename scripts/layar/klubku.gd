extends "res://scripts/layar/dasar.gd"
## Kantor klub: laga liga berikutnya, membangun lapangan, uang dan sponsor, klasemen, dan akhir musim.
## Aturannya di klubku.gd, bangunannya di markas.gd.

const K = preload("res://scripts/klubku.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Ikon = preload("res://scripts/icons.gd")

static var _kini := 0
static var ke := "beranda"           # tombol kembali: beranda atau kampung
static var _lapor := {}              # hasil laga yang dititipkan, ditampilkan sekali

## Denah lapangan dari samping: yang digambar persis yang sudah dibangun.
class Denah extends Control:
	var n := {}
	var isi := 0.5
	var spanduk := []
	var warna := Color("c8102e")
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var g = Kaca.buat({"sudut": [12.0, 12.0, 12.0, 12.0], "atas": Color("f0b56a"), "bawah": Color("e9cf9f"), "tepi": Color(1, 1, 1, 0.25), "tebal": 1.0})
		draw_style_box(g, Rect2(Vector2.ZERO, size))
		var u := size.x / 100.0
		var tanah := size.y - 21.0 * u
		# rumah di belakang
		for i in 6:
			var x := (2.0 + i * 16.4) * u
			draw_rect(Rect2(x, tanah - 17.0 * u, 14.4 * u, 17.0 * u), [Color("d9c6a0"), Color("c5cdbd"), Color("dccbb0")][i % 3])
			draw_colored_polygon(PackedVector2Array([Vector2(x - 1.2 * u, tanah - 16.0 * u), Vector2(x + 15.6 * u, tanah - 16.0 * u), Vector2(x + 12.6 * u, tanah - 22.0 * u), Vector2(x + 1.8 * u, tanah - 22.0 * u)]), Color("a9552f").lerp(Color("8a4730"), i % 2))
		draw_rect(Rect2(1, tanah - 3.0 * u, size.x - 2, 5.0 * u), Color("b99a68"))
		# tribun kiri dan kanan
		var t := int(n.get("tribun", 0))
		for s in 2:
			var x0 := (6.0 if s == 0 else 66.0) * u
			var lb := 28.0 * u
			var baris: int = [0, 2, 3, 4][t]
			var acak := RandomNumberGenerator.new()
			acak.seed = 5 + s
			if baris == 0:
				for i in 9:
					_orang(Vector2(x0 + (i + 0.5) * lb / 9.0, tanah), u, acak, acak.randf() < isi)
				_pagar(x0, lb, tanah, u)
				continue
			var besi := t == 3
			for b in range(baris - 1, -1, -1):
				var y := tanah - (b + 1) * 2.5 * u
				draw_rect(Rect2(x0 + b * 0.8 * u, y, lb - b * 1.6 * u, 2.6 * u), (Color("8b9299") if besi else Color("a97f4f")).darkened(0.08 * b))
				for i in 13:
					var p := Vector2(x0 + b * 0.8 * u + (i + 0.5) * (lb - b * 1.6 * u) / 13.0, y)
					if besi:
						draw_rect(Rect2(p.x - 0.7 * u, p.y - 1.0 * u, 1.4 * u, 1.0 * u), warna)
					_orang(p, u * 0.86, acak, acak.randf() < isi)
			if t >= 2:
				var ya := tanah - (baris * 2.5 + 9.5) * u
				for x in [x0 + 1.0 * u, x0 + lb - 1.0 * u]:
					draw_rect(Rect2(x - 0.3 * u, ya, 0.6 * u, tanah - ya), Color("59626a") if besi else Color("7d5b38"))
				draw_rect(Rect2(x0 - 1.2 * u, ya - 1.0 * u, lb + 2.4 * u, 2.6 * u), warna.darkened(0.1))
				draw_rect(Rect2(x0 - 1.2 * u, ya - 1.8 * u, lb + 2.4 * u, 1.0 * u), Color("4f7f93") if besi else Color("b9bfc1"))
		# papan skor di tengah
		if int(n.get("papan", 0)) > 0:
			for x in [44.0, 56.0]:
				draw_rect(Rect2((x - 0.4) * u, tanah - 16.0 * u, 0.8 * u, 16.0 * u), Color("59626a"))
			draw_rect(Rect2(41.0 * u, tanah - 18.0 * u, 18.0 * u, 9.6 * u), Color("14181d"))
			draw_rect(Rect2(41.0 * u, tanah - 18.0 * u, 18.0 * u, 0.9 * u), warna)
			draw_string(UI.JUDUL, Vector2(41.0 * u, tanah - 10.4 * u), "2  1", HORIZONTAL_ALIGNMENT_CENTER, 18.0 * u, int(6.4 * u), Color("ffb02e"))
		# spanduk sponsor di pagar
		for i in spanduk.size():
			var x := [7.0, 21.0, 66.0, 80.0, 43.0][i] * u as float
			draw_rect(Rect2(x, tanah - 2.2 * u, 13.0 * u, 3.6 * u), Color(String(spanduk[i][1])))
			draw_string(UI.JUDUL, Vector2(x, tanah + 0.4 * u), String(spanduk[i][0]), HORIZONTAL_ALIGNMENT_CENTER, 13.0 * u, int(clampf(20.0 / String(spanduk[i][0]).length(), 1.0, 2.2) * u), Color(String(spanduk[i][2])))
		# lantai
		var L := int(n.get("lantai", 0))
		var dasar: Color = [Color("a39c8e"), Color("c9c5ba"), Color("27678c")][L]
		var a := [Vector2(1.5, tanah + 2.0 * u), Vector2(size.x - 1.5, tanah + 2.0 * u), Vector2(size.x - 1.5, size.y - 12), Vector2(size.x - 12, size.y - 1.5), Vector2(12, size.y - 1.5), Vector2(1.5, size.y - 12)]
		draw_colored_polygon(PackedVector2Array(a), dasar)
		var garis_ := Color("f4f1e6") if L > 0 else Color("d9a23a", 0.65)
		var y0 := tanah + 4.4 * u
		var y1 := size.y - 3.0 * u
		if L == 2:
			for i in 34:
				draw_line(Vector2(i * 3.0 * u, tanah + 2.0 * u), Vector2((i * 3.0 - 50.0) * u * 1.16 + 50.0 * u, size.y - 2), Color(0, 0, 0, 0.13), 1.0)
			for i in 6:
				var y := lerpf(tanah + 2.0 * u, size.y, i / 6.0)
				draw_line(Vector2(2, y), Vector2(size.x - 2, y), Color(0, 0, 0, 0.13), 1.0)
		if L == 0:
			var acak := RandomNumberGenerator.new()
			acak.seed = 9
			for x in [12.0, 27.0, 35.0, 66.0, 78.0, 90.0]:      # retak bercabang, tidak pernah lurus
				var p := Vector2(x * u, y0 + acak.randf_range(0.5, 2.0) * u)
				var jalur := PackedVector2Array([p])
				for i in 7:
					p += Vector2(acak.randf_range(-1.6, 2.6), acak.randf_range(0.9, 1.9)) * u
					if p.y > y1:
						break
					jalur.append(p)
				draw_polyline(jalur, Color("5f584d"), 0.26 * u, true)
				if jalur.size() > 3:
					draw_line(jalur[2], jalur[2] + Vector2(acak.randf_range(2.0, 4.4), acak.randf_range(-0.4, 1.4)) * u, Color("5f584d"), 0.2 * u, true)
		draw_line(Vector2(4.0 * u, y0), Vector2(size.x - 4.0 * u, y0), garis_, 0.55 * u, true)
		draw_line(Vector2(50.0 * u, y0), Vector2(50.0 * u, size.y - 2), garis_, 0.55 * u, true)
		var elips := PackedVector2Array()
		for i in 41:
			elips.append(Vector2(50.0 * u, (y0 + y1) * 0.5 + 0.6 * u) + Vector2(cos(TAU * i / 40.0) * 11.0, sin(TAU * i / 40.0) * 4.4) * u)
		draw_polyline(elips, garis_, 0.5 * u, true)
		# tiang lampu paling depan
		if int(n.get("lampu", 0)) > 0:
			for x in [3.0, 97.0]:
				draw_rect(Rect2((x - 0.45) * u, 4.0 * u, 0.9 * u, size.y - 9.0 * u), Color("8d969d"))
				for i in 3:
					draw_rect(Rect2((x - 2.6 + i * 1.9) * u + (1.2 * u if x < 50.0 else -1.2 * u), 2.6 * u, 1.6 * u, 1.8 * u), Color("fff1c2"))
	func _pagar(x0: float, lb: float, y: float, u: float) -> void:
		for i in 26:
			draw_rect(Rect2(x0 + i * lb / 26.0, y - 1.8 * u, 0.45 * u, 3.2 * u), Color("b98f4a"))
	func _orang(p: Vector2, u: float, acak: RandomNumberGenerator, ada: bool) -> void:
		var baju: Color = [warna, Color("33486b"), Color("e6dfd0"), Color("4f7a4d"), Color("caa23c"), Color("6b4a6e")][acak.randi_range(0, 5)]
		var kulit := Color("8a5a3a").lerp(Color("c99468"), acak.randf())
		if not ada:
			return
		draw_circle(p + Vector2(0, -3.7 * u), 0.78 * u, kulit, true, -1.0, true)
		draw_rect(Rect2(p.x - 0.95 * u, p.y - 3.0 * u, 1.9 * u, 2.4 * u), baju)

## Satu hal yang bisa dibangun: gambar, tahapnya sekarang, tahap berikutnya, dan harganya.
class Bangunan extends Button:
	var k := ""
	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		add_to_group("pilihan")
		var t: Array = K.tahap(k)
		disabled = t.is_empty() or Data.koin < int(t[1])
		for s in [["normal", 0.0], ["hover", 0.05], ["pressed", 0.12], ["hover_pressed", 0.12], ["disabled", 0.0]]:
			var g = Kaca.buat({"sudut": [12.0, 12.0, 12.0, 12.0], "atas": Color(0.08, 0.16, 0.24, 0.92).lightened(s[1]), "bawah": Color(0.04, 0.10, 0.17, 0.92).lightened(s[1]), "tepi": Color(UI.GARIS, 0.8) if disabled else UI.KUNYIT, "tebal": 1.0 if disabled else 2.0})
			add_theme_stylebox_override(s[0], g)
	func _draw() -> void:
		var t: Array = K.tahap(k)
		var n: int = K.bangunan(k)
		var maks: int = (K.BANGUN[k]["tahap"] as Array).size()
		Ikon.draw(self, K.BANGUN[k]["ikon"], Vector2(44, size.y * 0.5 - 8), 46, UI.KUNYIT if n > 0 else UI.SAMAR)
		for i in maks:
			draw_circle(Vector2(44 + (i - (maks - 1) * 0.5) * 13.0, size.y - 15), 4.0, UI.DAUN if i < n else Color(UI.GARIS, 0.9), true, -1.0, true)
		draw_string(UI.badan(500), Vector2(88, size.y * 0.5 - 16), K.nama_bangunan(k), HORIZONTAL_ALIGNMENT_LEFT, size.x - 100, 15, UI.SAMAR)
		if t.is_empty():
			draw_string(UI.JUDUL, Vector2(88, size.y * 0.5 + 12), "Sudah yang terbaik", HORIZONTAL_ALIGNMENT_LEFT, size.x - 100, 19, UI.DAUN)
			return
		draw_string(UI.JUDUL, Vector2(88, size.y * 0.5 + 9), String(t[0]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 100, 21, UI.KAIN)
		var bisa: bool = Data.koin >= int(t[1])
		draw_circle(Vector2(97, size.y * 0.5 + 30), 8.0, UI.EMAS if bisa else UI.SAMAR, true, -1.0, true)
		draw_string(UI.JUDUL, Vector2(112, size.y * 0.5 + 37), UI.ribuan(int(t[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.EMAS if bisa else UI.CABAI)

func isi() -> void:
	if not K.ada():
		_kosong()
		return
	if K.d()["fase"] == "akhir":
		_akhir()
		return
	kepala(String(Data.tim["nama"]), "%s, pekan %d" % [K.nama_liga(), K.pekan()], koin(), ke)
	tab(["Laga", "Lapangan", "Uang", "Klasemen"], _kini, func(i: int) -> void:
		_kini = i
		ulang())
	match _kini:
		0: _laga()
		1: _lapangan()
		2: _uang()
		3: _klasemen()

func _kosong() -> void:
	kepala("Kantor klub", "", koin(), ke)
	var v := panel(Rect2(w * 0.5 - 300, h * 0.5 - 130, 600, 0), "", {}, 14)
	var ip := lambang("tribun", 84, UI.KUNYIT)
	ip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ip)
	var l := paragraf("Kamu belum punya klub. Pak Haji Darmo di Gang 27 mau melepas klubnya seharga %s koin." % UI.ribuan(K.HARGA_KLUB), 20, UI.KAIN)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(tombol_utama("Ke kampung", "", app.buka_jelajah))

func _denah(r: Rect2) -> void:
	var g := Denah.new()
	var x := K.rupa()
	g.n = x
	g.isi = float(x["isi"])
	g.spanduk = x["spanduk"]
	g.warna = Data.warna(x["warna"])
	taruh(g, r.position, r.size)

func _angka(ikon: String, isi_: String, ket: String, col := UI.KAIN) -> Control:
	var b := baris(10)
	b.add_child(lambang(ikon, 32, UI.KUNYIT))
	var k := kolom(-3)
	k.add_child(tulisan(isi_, 24, col, true))
	k.add_child(tulisan(ket, 14, UI.SAMAR))
	b.add_child(k)
	return b

# ------------------------------------------------------------------ laga
## Gambar lapangan dan empat angkanya, sama di tab Laga dan Lapangan.
func _kiri() -> float:
	var lk := minf(620.0, w * 0.49)
	_denah(Rect2(TEPI, 152, lk, lk * 0.52))
	var s := panel(Rect2(TEPI, 152 + lk * 0.52 + 14, lk, 0), "", {}, 8)
	var b := baris(26)
	b.add_child(_angka("penonton", "%d / %d" % [K.penonton(), K.kapasitas()], "Penonton"))
	b.add_child(_angka("belanja", str(int(K.d()["karcis"])), "Karcis"))
	b.add_child(_angka("piala", "%d dari 8" % K.peringkat(), "Peringkat"))
	b.add_child(_angka("bintang", str(Skuad.rata(Data.tim)), "Nilai tim"))
	s.add_child(b)
	return lk

func _laga() -> void:
	var lw := K.lawan_berikut()
	var lk := _kiri()
	var x := TEPI + lk + 26.0
	var lr := w - TEPI - x
	var a := panel(Rect2(x, 152, lr, 0), "", {}, 8)
	var q := baris(14)
	q.add_child(app._logo(Data.tim_laga(lw), 62))
	var n := kolom(0)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.add_child(tulisan(String(lw["nama"]), 25, UI.KAIN, true))
	n.add_child(tulisan("%s, nilai %d" % [app.LAPANGAN_NAMA[K.lapangan()], Skuad.rata(lw)], 16, UI.SAMAR))
	q.add_child(n)
	q.add_child(tulisan("Kandang" if K.kandang() else "Tandang", 19, UI.DAUN if K.kandang() else UI.EMAS, true))
	a.add_child(q)
	var c := kolom(12)
	taruh(c, Vector2(x, 262), Vector2(lr, 0))
	c.add_child(tombol_utama("Main sendiri", "", func() -> void: app.main_klubku("main", _pulang()), 72.0))
	var pelatih: String = K.d()["pelatih"]
	for it in [["Dari pinggir lapangan", func() -> void: app.main_klubku("pinggir", _pulang())], ["Titip ke %s" % K.PELATIH[pelatih]["nama"] if pelatih != "" else "", _titip]]:
		if it[0] == "":
			continue
		var t := UI.button(it[0], Color.WHITE, Vector2(lr - 40.0, 58), 21)
		t.pressed.connect(it[1])
		c.add_child(t)
	if not _lapor.is_empty():
		_laporan.call_deferred(_lapor)
		_lapor = {}
	pemain_di_sini()
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

func _pulang() -> String:
	return "jelajah" if ke == "jelajah" else "klubku"

func _titip() -> void:
	_lapor = app.titip_klubku()
	Suara.main("naik" if _lapor["skor"][0] > _lapor["skor"][1] else "klik", 0.9)
	if K.d()["fase"] == "akhir":
		_lapor = {}
	ulang()

## Kabar laga yang dititipkan: skor dan uangnya.
func _laporan(o: Dictionary) -> void:
	var s: Array = o["skor"]
	app.toast("%s %d - %d %s. Kas %+d koin" % [Data.tim["kode"], s[0], s[1], o["lawan"], int(o["bersih"])])

# ------------------------------------------------------------------ lapangan
func _lapangan() -> void:
	var lk := _kiri()
	var x := TEPI + lk + 26.0
	var lr := w - TEPI - x
	var tinggi := minf(120.0, (h - 152 - 30 - 36.0) / 4.0)
	var i := 0
	for k in K.BANGUN:
		var b := Bangunan.new()
		b.k = k
		b.pressed.connect(func() -> void:
			var t := K.tahap(k)
			tanya("%s, %s koin" % [t[0], UI.ribuan(int(t[1]))], "Dikerjakan hari ini juga, dan langsung terlihat di lapangan.", "Bangun", func() -> void:
				if K.bangun(k):
					Data.simpan()
					Suara.main("koin", 0.9)
					Suara.main("naik", 0.7)
				ulang()))
		taruh(b, Vector2(x, 152 + i * (tinggi + 12.0)), Vector2(lr, tinggi))
		i += 1

# ------------------------------------------------------------------ uang
func _uang() -> void:
	var lb := (w - TEPI * 2.0 - 26.0) * 0.5
	var a := panel(Rect2(TEPI, 152, lb, 0), "", {}, 10)
	var pk := K.perkiraan()
	var b := baris(24)
	b.add_child(_angka("koin", "+%d" % int(pk[0]), "Masuk", UI.DAUN))
	b.add_child(_angka("baju", "-%d" % int(pk[1]), "Upah", UI.CABAI))
	b.add_child(_angka("penonton", "%d / %d" % [K.penonton(), K.kapasitas()], "Penonton"))
	a.add_child(b)
	a.add_child(garis())
	pilihan(a, "Karcis", K.KARCIS.map(func(n: int) -> String: return str(n)), int(K.d()["karcis"]) - 1, func(i: int) -> void:
		K.d()["karcis"] = i + 1
		Data.simpan()
		ulang(), 62.0, 92.0)
	var c := panel(Rect2(TEPI, 330, lb, 0), "", {}, 8)
	var kas: Array = (K.d()["kas"] as Array).slice(-4)
	kas.reverse()
	if kas.is_empty():
		c.add_child(tulisan("Belum ada laga", 18, UI.SAMAR))
	for o in kas:
		var q := baris(10)
		q.add_child(lambang("rumah" if o["kandang"] else "lari", 22, UI.SAMAR))
		q.add_child(pas(tulisan("%d - %d  %s" % [o["skor"][0], o["skor"][1], o["lawan"]], 18, UI.KAIN), lb - 190))
		q.add_child(sela())
		var n := int(o["masuk"]) - int(o["keluar"])
		q.add_child(tulisan("%+d" % n, 20, UI.DAUN if n >= 0 else UI.CABAI, true))
		c.add_child(q)
	var x := TEPI + lb + 26.0
	var d := panel(Rect2(x, 152, lb, 0), "", {}, 8)
	for k in K.SPONSOR:
		var s: Dictionary = K.SPONSOR[k]
		var q := baris(10)
		q.add_child(lambang("spanduk", 24, UI.KUNYIT if K.bersponsor(k) else Color(UI.SAMAR, 0.5)))
		q.add_child(tulisan(s["nama"], 18, UI.KAIN if K.bersponsor(k) else UI.SAMAR))
		q.add_child(sela())
		if K.bersponsor(k):
			var z: Dictionary = K.d()["sponsor"][k]
			q.add_child(tulisan("Menang %d/%d, sisa %d laga" % [int(z["menang"]), int(s["menang"]), int(z["sisa"])], 15, UI.DAUN if int(z["menang"]) >= int(s["menang"]) else UI.EMAS))
		elif K.alasan_tidak_sponsor(k) != "":
			q.add_child(lambang("kunci", 16, UI.SAMAR))
			q.add_child(tulisan(K.alasan_tidak_sponsor(k), 15, UI.SAMAR))
		else:
			q.add_child(tulisan("Temui %s" % s["orang"], 15, UI.KUNYIT))
		q.custom_minimum_size.y = 32
		d.add_child(q)
	var e := panel(Rect2(x, 396, lb, 0), "", {}, 8)
	var r := baris(8)
	for id in K.PELATIH:
		var s: Dictionary = K.PELATIH[id]
		var kini: bool = K.d()["pelatih"] == id
		var t := UI.button(String(s["nama"]).trim_prefix("Coach "), UI.KUNYIT if kini else Color.WHITE, Vector2((lb - 36 - 16) / 3.0, 52), 19)
		t.disabled = Hidup.nama() < int(s["syarat"])
		t.pressed.connect(func() -> void:
			K.gaji_pelatih("" if kini else id)
			Data.simpan()
			ulang())
		r.add_child(t)
	e.add_child(r)
	var f := baris(8)
	for id in K.PELATIH:
		var s: Dictionary = K.PELATIH[id]
		var t := tulisan("%d koin, melatih %d" % [int(s["upah"]), int(s["latih"])] if Hidup.nama() >= int(s["syarat"]) else "Nama %d" % int(s["syarat"]), 14, UI.SAMAR)
		t.custom_minimum_size.x = (lb - 36 - 16) / 3.0
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		f.add_child(t)
	e.add_child(f)

# ------------------------------------------------------------------ klasemen
func _baris_tabel(isi_: Array, col: Color, i := -1) -> Control:
	var b := baris(0)
	var kiri := baris(10)
	kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var aku := i == K.AKU
	if i >= 0:
		var t := K.tim(int(K.d()["tingkat"]), i)
		kiri.add_child(app._logo(Data.tim_laga(t), 34))
		kiri.add_child(tulisan(String(t["nama"]), 20, UI.KUNYIT if aku else UI.KAIN))
	else:
		kiri.add_child(tulisan(String(isi_[0]), 20, UI.KAIN, true))
	b.add_child(kiri)
	for n in range(1, isi_.size()):
		var l := tulisan(str(isi_[n]), 21 if n == isi_.size() - 1 and i >= 0 else 17, UI.KUNYIT if aku else col)
		l.custom_minimum_size.x = [0, 74, 60, 60, 60, 96, 74][n]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
	return b

func _klasemen() -> void:
	var v := panel(Rect2(TEPI, 150, w - TEPI * 2.0, h - 150 - 24), "", {}, 6)
	v.add_child(_baris_tabel([K.nama_liga(), "Main", "M", "S", "K", "Gol", "Poin"], UI.SAMAR))
	v.add_child(garis())
	for o in K.klasemen():
		var b := _baris_tabel(["", o["main"], o["menang"], o["seri"], o["kalah"], "%d-%d" % [o["gm"], o["gk"]], o["poin"]], UI.KAIN, int(o["i"]))
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(b)

# ------------------------------------------------------------------ akhir musim
func _akhir() -> void:
	var D := K.d()
	var no := int(D["akhir"])
	kepala("Musim selesai", "%s, %s" % [Data.tim["nama"], K.nama_liga()], koin(), ke)
	var v := panel(Rect2(w * 0.5 - 300, 150, 600, 0), "", {}, 8)
	var pl := lambang("piala", 96, UI.EMAS if no == 1 else (UI.KAIN if no <= 3 else UI.SAMAR))
	pl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pl)
	var arah := K.arah()
	for s in [["Juara!" if no == 1 else "Peringkat %d" % no, 42, UI.EMAS if no == 1 else UI.KAIN, true],
			["Naik ke %s" % K.nama_liga(int(D["tingkat"]) + 1) if arah > 0 else ("Turun ke %s" % K.nama_liga(int(D["tingkat"]) - 1) if arah < 0 else "Bertahan di %s" % K.nama_liga()), 20, UI.DAUN if arah > 0 else (UI.CABAI if arah < 0 else UI.SAMAR), false]]:
		var l := tulisan(s[0], s[1], s[2], s[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var b := baris(30)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	var aku: Dictionary = K.klasemen()[no - 1]
	b.add_child(_angka("bola", "%d-%d" % [int(aku["gm"]), int(aku["gk"])], "Gol"))
	b.add_child(_angka("cek", str(int(aku["menang"])), "Menang"))
	b.add_child(_angka("koin", UI.ribuan(int(K.HADIAH[no - 1]) * int(D["tingkat"])), "Hadiah"))
	v.add_child(b)
	v.add_child(sela(0, 6))
	v.add_child(tombol_utama("Musim baru", "", func() -> void:
		K.musim_baru()
		_kini = 0
		Data.simpan()
		Suara.main("naik", 0.9)
		ulang(), 70.0))
