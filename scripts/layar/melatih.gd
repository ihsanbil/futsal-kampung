extends "res://scripts/layar/dasar.gd"
## Ruang pelatih: laga pekan ini, latihan, suasana hati pemain, klasemen, dan tawaran di akhir musim.
## Aturannya di melatih.gd, laganya dari pinggir lapangan di pinggir.gd.

const M = preload("res://scripts/melatih.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Taktik = preload("res://scripts/taktik.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Potret = preload("res://scripts/potret.gd")
const Papan = preload("res://scripts/papan_susunan.gd")
const Ikon = preload("res://scripts/icons.gd")
const Rupa = preload("res://scripts/rupa.gd")
const GAYA := {"keras": ["Main keras", "sepatu"], "oper": ["Oper cepat", "sabar"], "jauh": ["Tembak jauh", "sasaran"], "rapat": ["Bertahan rapat", "perisai"]}

static var _kini := 0
static var ke := "beranda"           # tombol kembali: beranda atau kampung
static var tiga := []                # nomor asli pemain yang ikut latihan pendek
static var menebak := false          # baru pulang mengintai

var _papan: Papan

## Petak bergambar: ikon besar, nama, dan titik tingkatnya.
class Petak extends Button:
	var ikon := ""
	var nama := ""
	var titik := -1
	var maks := 5
	var terpilih := false
	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		add_to_group("pilihan")
		for k in [["normal", 0.0], ["hover", 0.04], ["pressed", 0.12], ["hover_pressed", 0.12], ["disabled", 0.0]]:
			var g = Kaca.buat({"sudut": [10.0, 10.0, 10.0, 10.0], "atas": Color(0.08, 0.16, 0.24, 0.9).lightened(k[1]), "bawah": Color(0.04, 0.10, 0.17, 0.9).lightened(k[1]), "tepi": UI.KUNYIT if terpilih else Color(UI.GARIS, 0.8), "tebal": 2.5 if terpilih else 1.0})
			add_theme_stylebox_override(k[0], g)
		pressed.connect(func() -> void: Suara.main("klik", 0.6))
	func _draw() -> void:
		var redup: bool = disabled and not terpilih
		var w: Color = Color(UI.KAIN, 0.32) if redup else (UI.KUNYIT if terpilih else UI.KAIN)
		Ikon.draw(self, ikon, Vector2(size.x * 0.5, size.y * 0.36), size.y * 0.40, w)
		draw_string(UI.badan(700), Vector2(0, size.y * 0.77), nama, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color(UI.KAIN, 0.4) if redup else UI.KAIN)
		if titik >= 0:
			for i in maks:
				draw_circle(Vector2(size.x * 0.5 + (i - (maks - 1) * 0.5) * 12.0, size.y - 12), 3.6, UI.DAUN if i < titik else Color(UI.GARIS, 0.9), true, -1.0, true)

## Satu pemain di daftar: foto, nilai, tenaga hati.
class Orang extends Control:
	var kit := {}
	var p := {}
	var peran := 0
	var hati := 60.0
	var inti := false
	func _ready() -> void:
		var f := Potret.new()
		f.position = Vector2(14, 12)
		f.size = Vector2(66, 66)
		add_child(f)
		f.pasang(kit, int(p["wajah"]))
	func _draw() -> void:
		var g = Kaca.buat({"sudut": [10.0, 10.0, 10.0, 10.0], "tepi": Color(UI.KUNYIT, 0.8) if inti else Color(UI.GARIS, 0.7), "tebal": 2.0 if inti else 1.0})
		draw_style_box(g, Rect2(Vector2.ZERO, size))
		draw_string(UI.JUDUL, Vector2(94, 34), "%d  %s" % [int(p["nomor"]), p["nama"]], HORIZONTAL_ALIGNMENT_LEFT, size.x - 160, 21, UI.KAIN)
		draw_string(UI.badan(500), Vector2(94, 56), ["Kiper", "Fixo", "Ala", "Ala", "Pivo"][int(p["posisi"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.SAMAR)
		var n: int = Skuad.nilai(p, peran)
		draw_string(UI.JUDUL, Vector2(size.x - 56, 38), str(n), HORIZONTAL_ALIGNMENT_RIGHT, 42, 30, UI.EMAS if n >= 80 else UI.KAIN)
		Ikon.wajah(self, Vector2(102, 74), 9.0, M.wajah_hati(hati))
		var w: Color = [UI.CABAI, UI.EMAS, UI.DAUN][M.wajah_hati(hati)]
		draw_rect(Rect2(120, 71, size.x - 136, 6), Color(UI.GARIS, 0.7))
		draw_rect(Rect2(120, 71, (size.x - 136) * clampf(hati / 100.0, 0.0, 1.0), 6), w)

func isi() -> void:
	if not M.ada():
		_kosong()
		return
	var D := M.d()
	var t := M.timku()
	if D["fase"] == "akhir":
		_akhir(t)
		return
	kepala(t["nama"], "%s, %s, pekan %d" % [M.nama_peran(), M.nama_liga(), M.pekan()], _kepercayaan(), ke)
	if menebak:
		_tebak()
		return
	tab(["Laga", "Pemain", "Klasemen"], _kini, func(i: int) -> void:
		_kini = i
		ulang())
	match _kini:
		0: _laga(t)
		1: _pemain(t)
		2: _klasemen()

func _kepercayaan() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"sudut": [8.0, 8.0, 8.0, 8.0]}).isian(14, 7))
	var v := kolom(4)
	var b := baris(10)
	b.add_child(tulisan("Pelatih kepala percaya" if M.asisten() else "Pengurus percaya", 15, UI.SAMAR))
	b.add_child(sela(20))
	b.add_child(tulisan(str(roundi(float(M.d()["percaya"]))), 19, UI.KAIN, true))
	v.add_child(b)
	var n := float(M.d()["percaya"])
	var g := batang(n / 100.0, UI.DAUN if n >= 50.0 else (UI.EMAS if n >= 25.0 else UI.CABAI), 7)
	v.add_child(g)
	p.add_child(v)
	return p

func _kosong() -> void:
	kepala("Ruang pelatih", "", null, ke)
	var v := panel(Rect2(w * 0.5 - 300, h * 0.5 - 130, 600, 0), "", {}, 14)
	var ip := lambang("papan", 84, UI.KUNYIT)
	ip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ip)
	var l := paragraf("Belum memegang klub. Temui Pak RT Broto di balai untuk jadi pelatih, atau Pelatih Surya untuk jadi asistennya.", 20, UI.KAIN)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(tombol_utama("Ke kampung", "", app.buka_jelajah))

# ------------------------------------------------------------------ laga pekan ini
func _laga(t: Dictionary) -> void:
	var tl: Dictionary = Data.tim_laga(t)
	var lk := minf(640.0, w * 0.50)
	_papan = Papan.new()
	_papan.tim = tl
	_papan.pemain = t["pemain"]
	_papan.formasi = t["taktik"]["formasi"]
	_papan.segar = range(10).map(func(_i) -> float: return float(M.d()["segar"]))
	_papan.boleh_tukar = not M.asisten()
	_papan.pilih = -1 if M.asisten() else 4
	taruh(_papan, Vector2(TEPI, 148), Vector2(lk, h - 148 - 30))
	pemain_di_sini()
	_papan.berubah.connect(func() -> void:
		M.simpan_urutan(_papan.pemain)
		Data.simpan())
	var x := TEPI + lk + 26.0
	var lr := w - TEPI - x
	# lawan
	var lw := M.lawan_berikut()
	var a := panel(Rect2(x, 150, lr, 0), "", {}, 8)
	var b := baris(14)
	b.add_child(app._logo(Data.tim_laga(lw), 58))
	var n := kolom(0)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.add_child(tulisan(String(lw["nama"]), 25, UI.KAIN, true))
	n.add_child(tulisan("%s, nilai %d" % [app.LAPANGAN_NAMA[M.lapangan()], Skuad.rata(lw)], 16, UI.SAMAR))
	b.add_child(n)
	if M.tahu_lawan():
		var g := kolom(0)
		var gy: Array = GAYA[String(lw["gaya"])]
		var gi := lambang(gy[1], 34, UI.EMAS)
		gi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		g.add_child(gi)
		g.add_child(tulisan(gy[0], 14, UI.EMAS))
		b.add_child(g)
	elif M.asisten() and not M.sudah_intai():
		var i := UI.button("Intai", Color.WHITE, Vector2(112, 50), 18)
		i.pressed.connect(app.intai_melatih)
		b.add_child(i)
	a.add_child(b)
	# latihan
	var c := panel(Rect2(x, 262, lr, 0), "", {}, 10)
	if M.asisten():
		_dril(c, t, lr - 36)
	else:
		_latihan(c, lr - 36)
	if not M.asisten():
		var d := panel(Rect2(x, 262 + 164, lr, 0), "", {}, 8)
		var pil := baris(8)
		for k in Taktik.FORMASI:
			var f := UI.button(k, UI.KUNYIT if k == t["taktik"]["formasi"] else Color.WHITE, Vector2((lr - 36 - 8.0 * (Taktik.FORMASI.size() - 1)) / Taktik.FORMASI.size(), 46), 17)
			f.pressed.connect(func() -> void:
				M.d()["taktik"]["formasi"] = k
				Data.simpan()
				ulang())
			pil.add_child(f)
		d.add_child(pil)
	utama("Berangkat", "", func() -> void: app.main_melatih(ke), Rect2(w - TEPI - minf(320, lr), h - 104, minf(320, lr), 78))
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

func _latihan(v: Control, lebar: float) -> void:
	var sudah := M.sudah_latihan()
	var a := baris(6)
	a.add_child(tulisan("Latihan pekan ini", 17, UI.SAMAR))
	a.add_child(sela())
	if sudah:
		a.add_child(lambang("cek", 20, UI.DAUN))
	a.add_child(tulisan("Badan %d%%" % roundi(float(M.d()["segar"]) * 100.0), 17, UI.DAUN if float(M.d()["segar"]) > 0.92 else UI.EMAS))
	v.add_child(a)
	var b := baris(8)
	for k in M.LATIHAN:
		var p := Petak.new()
		p.ikon = M.LATIHAN[k]["ikon"]
		p.nama = M.LATIHAN[k]["nama"]
		p.titik = M.tingkat_latih(k) if k != "santai" else -1
		p.terpilih = sudah and String(M.d().get("latih_kini", "")) == k
		p.disabled = sudah or k != "santai" and M.tingkat_latih(k) >= M.LATIH_MAKS
		p.custom_minimum_size = Vector2((lebar - 32) / 5.0, 96)
		p.pressed.connect(func() -> void:
			if M.latih(k):
				M.d()["latih_kini"] = k
				Data.simpan()
				Suara.main("naik", 0.7)
				app.toast(M.LATIHAN[k]["arti"])
				ulang())
		b.add_child(p)
	v.add_child(b)

## Asisten memimpin latihan pendek: tiga pemain diketuk di papan, lalu latihannya dimainkan sendiri.
func _dril(v: Control, t: Dictionary, lebar: float) -> void:
	var sudah := M.sudah_dril()
	var a := baris(8)
	a.add_child(tulisan("Latihan pendek" if sudah or tiga.size() == 3 else "Ketuk tiga pemain untuk dilatih", 17, UI.SAMAR))
	a.add_child(sela())
	if sudah:
		a.add_child(lambang("cek", 20, UI.DAUN))
	v.add_child(a)
	var c := baris(10)
	var tl: Dictionary = Data.tim_laga(t)
	for n in 3:
		var f := Potret.new()
		f.custom_minimum_size = Vector2(58, 58)
		c.add_child(f)
		if n < tiga.size():
			for i in 10:
				if int(t["pemain"][i]["i"]) == int(tiga[n]):
					f.pasang(Rupa.seragam(tl, i, int(t["pemain"][i]["posisi"]) == 0), int(t["pemain"][i]["wajah"]))
	c.add_child(sela(6))
	for k in M.DRIL:
		var p := Petak.new()
		p.ikon = M.DRIL[k]["ikon"]
		p.nama = M.DRIL[k]["nama"]
		p.disabled = sudah or tiga.size() < 3
		p.custom_minimum_size = Vector2((lebar - 58 * 3 - 6 - 60) / 3.0, 88)
		p.pressed.connect(func() -> void: app.dril_melatih(k, tiga.duplicate()))
		c.add_child(p)
	v.add_child(c)
	_papan.terpilih.connect(func(i: int) -> void:
		if M.sudah_dril():
			return
		var asli := int(t["pemain"][i]["i"])
		if tiga.has(asli):
			tiga.erase(asli)
		else:
			tiga.append(asli)
			if tiga.size() > 3:
				tiga.pop_front()
		ulang())

## Pulang mengintai: gaya main mereka yang mana?
func _tebak() -> void:
	var lw := M.lawan_berikut()
	var v := panel(Rect2(w * 0.5 - 360, h * 0.5 - 150, 720, 0), "", {}, 16)
	var l := tulisan("Bagaimana cara main %s?" % lw["nama"], 25, UI.KAIN, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var b := baris(12)
	for k in GAYA:
		var p := Petak.new()
		p.ikon = GAYA[k][1]
		p.nama = GAYA[k][0]
		p.custom_minimum_size = Vector2(162, 140)
		p.pressed.connect(func() -> void:
			menebak = false
			var benar := M.intai(k)
			Data.simpan()
			Suara.main("naik" if benar else "klik", 0.8)
			app.toast("Catatanmu tepat. Coach senang." if benar else "Coach menggeleng. Mereka %s." % String(GAYA[String(lw["gaya"])][0]).to_lower())
			ulang())
		b.add_child(p)
	v.add_child(b)

# ------------------------------------------------------------------ pemain
func _pemain(t: Dictionary) -> void:
	var tl: Dictionary = Data.tim_laga(t)
	var lebar := (w - TEPI * 2.0 - 14.0) * 0.5
	var tinggi := minf(98.0, (h - 160 - 24 - 40.0) / 5.0)
	for i in 10:
		var p: Dictionary = t["pemain"][i]
		var o := Orang.new()
		o.kit = Rupa.seragam(tl, i, int(p["posisi"]) == 0)
		o.p = p
		o.peran = i if i < 5 else int(p["posisi"])
		o.hati = M.hati(int(p["i"]))
		o.inti = i < 5
		taruh(o, Vector2(TEPI + (lebar + 14) * (i / 5), 154 + (tinggi + 10) * (i % 5)), Vector2(lebar, tinggi))

# ------------------------------------------------------------------ klasemen
func _baris_tabel(isi_: Array, col: Color, i := -1) -> Control:
	var b := baris(0)
	var kiri := baris(10)
	kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var aku: bool = i >= 0 and i == int(M.d()["klub"])
	if i >= 0:
		var t := M.tim(int(M.d()["tingkat"]), i)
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
	v.add_child(_baris_tabel([M.nama_liga(), "Main", "M", "S", "K", "Gol", "Poin"], UI.SAMAR))
	v.add_child(garis())
	for o in M.klasemen():
		var b := _baris_tabel(["", o["main"], o["menang"], o["seri"], o["kalah"], "%d-%d" % [o["gm"], o["gk"]], o["poin"]], UI.KAIN, int(o["i"]))
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(b)

# ------------------------------------------------------------------ akhir musim
func _akhir(t: Dictionary) -> void:
	var D := M.d()
	var no := int(D["akhir"])
	kepala("Musim selesai", "%s, %s" % [t["nama"], M.nama_liga()], _kepercayaan(), ke)
	var o := M.tawaran()
	var v := kolom(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	taruh(v, Vector2(0, 96), Vector2(w, 180))
	var pl := lambang("piala", 86, UI.EMAS if no == 1 else (UI.KAIN if no <= 3 else UI.SAMAR))
	pl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pl)
	var j := tulisan("Juara!" if no == 1 else "Peringkat %d" % no, 40, UI.EMAS if no == 1 else UI.KAIN, true)
	j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(j)
	var n := maxi(1, o.size())
	var lebar := minf(300.0, (w - TEPI * 2.0 - 16.0 * (n - 1)) / n)
	var x := (w - lebar * n - 16.0 * (n - 1)) * 0.5
	for i in o.size():
		var k: Array = o[i]
		var tm := M.tim(int(k[1]), int(k[2]))
		var p := panel(Rect2(x + i * (lebar + 16.0), 300, lebar, 0), "", {}, 10)
		p.alignment = BoxContainer.ALIGNMENT_CENTER
		var lg: Control = app._logo(Data.tim_laga(tm), 92)
		lg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.add_child(lg)
		for s in [[tm["nama"], 23, UI.KAIN, true], ["%s, %s" % ["Pelatih" if k[0] == "pelatih" else "Asisten", M.nama_liga(int(k[1]))], 15, UI.SAMAR, false]]:
			var l := tulisan(s[0], s[1], s[2], s[3])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			p.add_child(l)
		var g := UI.coin_row(roundi(Hidup.GAJI[int(k[1]) - 1] * float(M.GAJI[k[0]]) * (1.0 + Hidup.nama() / 100.0)), 24, UI.EMAS)
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.add_child(g)
		p.add_child(tombol_utama(k[3], "", func() -> void:
			M.pilih(i)
			tiga = []
			_kini = 0
			Data.simpan()
			Suara.main("naik", 0.9)
			ulang(), 64.0))
