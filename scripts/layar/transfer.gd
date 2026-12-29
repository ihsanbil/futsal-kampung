extends "res://scripts/layar/dasar.gd"
## Transfer: pasar 40 tim, pemain muda, incaran, dan menjual pemain sendiri.

const Bursa = preload("res://scripts/bursa.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Enam = preload("res://scripts/layar/enam.gd")
const TAB := ["Pasar", "Pemain muda", "Incaran", "Jual"]
const SARING := {
	"posisi": ["Semua posisi", "Kiper", "Fixo", "Ala", "Pivo"],
	"nilai": ["Semua nilai", "55+", "65+", "75+"],
	"umur": ["Semua umur", "Di bawah 22", "Di bawah 27"],
	"harga": ["Semua harga", "Terbeli"],
}
const TINGGI := 74.0

static var _kini := 0
static var _saring := {"posisi": 0, "nilai": 0, "umur": 0, "harga": 0}
static var _hal := 0
static var _pilih := ""
static var _angka := 0           # tawaran yang sedang disusun, 0: belum menawar
static var _kabar := ""

func isi() -> void:
	kepala("Transfer", "Cari pemain untuk timmu")
	tab(TAB, _kini, func(i: int) -> void:
		_kini = i
		_hal = 0
		_angka = 0
		_kabar = ""
		ulang())
	var lk := 372.0
	var lb := minf(690.0, w - TEPI * 2.0 - lk - 240.0)
	var d := _daftar()
	var y := 150.0
	if _kini == 0:
		_saringan(Rect2(TEPI, y, lb, 50))
		y += 60.0
	elif _kini == 1:
		_cari(Rect2(TEPI, y, lb, 50))
		y += 60.0
	var muat := maxi(1, int((h - y - 24.0 - 56.0) / (TINGGI + 6.0)))
	var n_hal := maxi(1, ceili(float(d.size()) / muat))
	_hal = clampi(_hal, 0, n_hal - 1)
	if d.is_empty():
		var kosong := tulisan({0: "Tidak ada yang cocok dengan saringan ini", 2: "Belum ada incaran. Tekan Incar di pemain yang kamu suka."}.get(_kini, "Kosong"), 19, UI.SAMAR)
		taruh(kosong, Vector2(TEPI + 8, y + 30))
		return
	if not d.any(func(o: Dictionary) -> bool: return o["kunci"] == _pilih):
		_pilih = d[_hal * muat]["kunci"]
	var o: Dictionary = d.filter(func(x: Dictionary) -> bool: return x["kunci"] == _pilih)[0]
	pemain_di_sini()
	var tl := _tim(o)
	app.pajang(0, tl, _indeks(o), Vector2((TEPI + lb + w - TEPI - lk) * 0.5, h - 56), minf(h - 190.0, 540.0), -10.0)
	for i in range(_hal * muat, mini(d.size(), (_hal + 1) * muat)):
		_baris(d[i], Rect2(TEPI, y + (i - _hal * muat) * (TINGGI + 6.0), lb, TINGGI))
	if n_hal > 1:
		_halaman(Rect2(TEPI, h - 24 - 48, lb, 48), n_hal, d.size())
	_rinci(o, Rect2(w - TEPI - lk, 150, lk, h - 150 - 24))
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["B", "Kembali"]])

# ------------------------------------------------------------------ isi daftar
func _daftar() -> Array:
	match _kini:
		1:
			return Bursa.muda().map(func(p: Dictionary) -> Dictionary: return {"p": p, "kunci": p["kunci"]})
		3:
			var out := []
			for i in Data.tim["pemain"].size():
				out.append({"p": Data.tim["pemain"][i], "i": i, "kunci": "kamu/%d" % i, "milik": true})
			return out
	var a := Bursa.pasar(app.semua_tim())
	if _kini == 2:
		return a.filter(func(o: Dictionary) -> bool: return Bursa.data()["incaran"].has(o["kunci"]))
	var bawah: int = [0, 55, 65, 75][_saring["nilai"]]
	var tua: int = [99, 22, 27][_saring["umur"]]
	a = a.filter(func(o: Dictionary) -> bool:
		var p: Dictionary = o["p"]
		var r := Bursa.peran(p)
		o["n"] = Skuad.nilai(p, r)
		return (_saring["posisi"] == 0 or [0, 1, 2, 2, 3][r] == _saring["posisi"] - 1) and o["n"] >= bawah and int(p["umur"]) < tua and (_saring["harga"] == 0 or _harga(o) <= Data.koin))
	a.sort_custom(func(x: Dictionary, z: Dictionary) -> bool: return x["n"] > z["n"] if x["n"] != z["n"] else x["kunci"] < z["kunci"])
	return a

func _harga(o: Dictionary) -> int:
	if o.has("milik"):
		return Bursa.harga_jual(o["p"])
	return Bursa.harga_beli(o["p"], o["t"]["id"] if o.has("t") else "")

## Pemain muda dan pemainmu dipajang dengan seragam timmu.
func _tim(o: Dictionary) -> Dictionary:
	if o.has("t"):
		return Data.tim_laga(o["t"])
	if o.has("milik"):
		return Data.tim_laga(Data.tim)
	var t: Dictionary = Data.tim.duplicate()
	t["pemain"] = (Data.tim["pemain"] as Array).duplicate()
	t["pemain"][4 if Bursa.peran(o["p"]) != 0 else 0] = o["p"].merged({"nomor": 20})
	return Data.tim_laga(t)

func _indeks(o: Dictionary) -> int:
	return int(o["i"]) if o.has("i") else (4 if Bursa.peran(o["p"]) != 0 else 0)

func _saringan(r: Rect2) -> void:
	var b := baris(8)
	for k in SARING:
		var t := UI.button(SARING[k][_saring[k]], UI.KUNYIT if _saring[k] > 0 else Color.WHITE, Vector2((r.size.x - 24) / 4.0, r.size.y), 17)
		t.pressed.connect(func() -> void:
			_saring[k] = (int(_saring[k]) + 1) % (SARING[k] as Array).size()
			_hal = 0
			ulang())
		b.add_child(t)
	taruh(b, r.position, r.size)

func _cari(r: Rect2) -> void:
	var b := baris(12)
	var pr := paragraf("Wajah baru setiap hari. Mereka naik kalau dimainkan dan bermain bagus.", 17)
	pr.custom_minimum_size.x = r.size.x - 222
	b.add_child(pr)
	var t := UI.button("Cari lagi  %d koin" % Bursa.biaya_cari(), Color.WHITE, Vector2(210, r.size.y), 17)
	t.disabled = Data.koin < Bursa.biaya_cari()
	t.pressed.connect(func() -> void:
		Bursa.muda()
		Bursa.cari_lagi()
		ulang())
	b.add_child(t)
	taruh(b, r.position, r.size)

func _halaman(r: Rect2, n: int, banyak: int) -> void:
	var b := baris(10)
	for s in [-1, 1]:
		var t := UI.button("<" if s < 0 else ">", Color.WHITE, Vector2(64, r.size.y), 22)
		t.pressed.connect(func() -> void:
			_hal = wrapi(_hal + s, 0, n)
			_pilih = ""
			_angka = 0
			ulang())
		b.add_child(t)
		if s < 0:
			var l := tulisan("%d / %d" % [_hal + 1, n], 19)
			l.custom_minimum_size.x = 90
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_child(l)
	b.add_child(sela())
	b.add_child(tulisan("%d pemain" % banyak, 17, UI.SAMAR))
	taruh(b, r.position, r.size)

## Segi enam kecil berisi nilai.
class Nilai extends Control:
	var n := 50
	func _draw() -> void:
		var c := size * 0.5
		var r := size.y * 0.5
		var col: Color = UI.EMAS if n >= 80 else (UI.DAUN if n >= 65 else UI.KUNYIT)
		var q := PackedVector2Array()
		for i in 7:
			q.append(c + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * (r - 2.0))
		draw_colored_polygon(q.slice(0, 6), Color(0.03, 0.09, 0.14, 0.9))
		draw_polyline(q, col, 2.5, true)
		draw_string(UI.JUDUL, c + Vector2(-30, 8), str(n), HORIZONTAL_ALIGNMENT_CENTER, 60, 23, UI.KAIN)

func _baris(o: Dictionary, r: Rect2) -> void:
	var p: Dictionary = o["p"]
	var kini: bool = o["kunci"] == _pilih
	var b := UI.button("", UI.KUNYIT if kini else Color.WHITE, r.size)
	b.pressed.connect(func() -> void:
		_pilih = o["kunci"]
		_angka = 0
		_kabar = ""
		ulang())
	taruh(b, r.position, r.size)
	var f: Control = app._wajah(_tim(o), _indeks(o), 60)
	f.position = Vector2(8, 7)
	f.size = Vector2(60, 60)
	b.add_child(f)
	var lb := r.size.x
	var isi_ := [[_nama(p), 82, 22, UI.KAIN, true, 12, lb * 0.36], ["%s, %d tahun" % [Skuad.PERAN[Bursa.peran(p)], int(p["umur"])], 82, 16, UI.SAMAR, false, 42, lb * 0.36]]
	if o.has("t"):
		var lg: Control = app._logo(o["t"], 40)
		lg.position = Vector2(lb * 0.62, 17)
		lg.size = Vector2(40, 40)
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(lg)
		if Bursa.data()["incaran"].has(o["kunci"]):
			var s: Control = UI.icon("bintang", 22, UI.EMAS)
			s.position = Vector2(lb * 0.62 + 48, 26)
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(s)
	elif p.has("potensi"):
		isi_.append(["Bisa sampai %d" % int(p["potensi"]), lb * 0.6, 17, UI.DAUN, false, 26, 150])
	elif o.has("milik"):
		isi_.append(["Inti" if int(o["i"]) < 5 else "Cadangan", lb * 0.62, 17, UI.SAMAR, false, 26, 110])
	for it in isi_:
		var l := tulisan(it[0], it[2], it[3], it[4])
		l.position = Vector2(it[1], it[5])
		b.add_child(l)
		pas(l, it[6])
	var n := Nilai.new()
	n.n = Skuad.nilai(p, Bursa.peran(p))
	n.size = Vector2(54, 54)
	n.position = Vector2(lb * 0.5, 10)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(n)
	var k: Control
	if o.has("milik") and String(p.get("kartu", "")) != "":
		k = tulisan("Pemain kartu", 17, UI.SAMAR)      # tidak bisa dijual, jadi tanpa harga
	else:
		k = UI.coin_row(_harga(o), 22, UI.EMAS if _harga(o) <= Data.koin or o.has("milik") else UI.SAMAR)
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(k)
	k.position = Vector2(lb - 122, 22)

static func _nama(p: Dictionary) -> String:
	return ("%s %s" % [p["nama"], p.get("marga", "")]).strip_edges()

# ------------------------------------------------------------------ rincian dan tawar-menawar
func _rinci(o: Dictionary, r: Rect2) -> void:
	var p: Dictionary = o["p"]
	var v := panel(r, "", {}, 7)
	var a := baris(10)
	var nm := tulisan(_nama(p), 25, UI.KAIN, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_child(nm)
	pas(nm, r.size.x - 110)
	if o.has("t"):
		a.add_child(app._logo(o["t"], 48))
	v.add_child(a)
	v.add_child(tulisan("%s, %d tahun, dari %s" % [Skuad.PERAN[Bursa.peran(p)], int(p["umur"]), p.get("asal", "")], 16, UI.SAMAR))
	var e := Enam.new()
	e.orang = p
	# bandingkan dengan pemain inti di posisi yang sama
	if not o.has("milik"):
		e.banding = Data.tim["pemain"][Bursa.peran(p)]
	e.custom_minimum_size = Vector2(0, 190)
	e.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(e)
	if not o.has("milik"):
		var bn: Dictionary = Data.tim["pemain"][Bursa.peran(p)]
		var beda := Skuad.nilai(p, Bursa.peran(p)) - Skuad.nilai(bn, Bursa.peran(p))
		v.add_child(paragraf("%s %s dari %s" % ["Lebih bagus" if beda > 0 else ("Sama" if beda == 0 else "Di bawah"), str(absi(beda)) if beda != 0 else "", bn["nama"]], 16, UI.DAUN if beda > 0 else UI.SAMAR))
	v.add_child(tulisan("Andalan: " + Skuad.khas(p).to_lower(), 16, UI.KUNYIT))
	if _kabar != "":
		v.add_child(paragraf(_kabar, 17, UI.EMAS))
	if o.has("milik"):
		_jual(v, o)
	else:
		_beli(v, o)

func _jual(v: Control, o: Dictionary) -> void:
	var p: Dictionary = o["p"]
	var alasan := Bursa.alasan_tidak_jual(int(o["i"]))
	if alasan != "":
		v.add_child(paragraf(alasan, 17, UI.CABAI))
		return
	var h := Bursa.harga_jual(p)
	v.add_child(tombol_utama("Jual  +%d" % h, "", func() -> void:
		tanya("Jual %s?" % p["nama"], "Kamu dapat %d koin. Pemain yang sudah dijual tidak bisa kembali." % h, "Jual", func() -> void:
			Bursa.jual(int(o["i"]))
			_kabar = "%s sudah dijual" % p["nama"]
			ulang()), 66))

func _beli(v: Control, o: Dictionary) -> void:
	var p: Dictionary = o["p"]
	var asal := _harga(o)
	var h := Bursa.minta(o["kunci"], asal) if o.has("t") else asal
	if o.has("t") and Bursa.data()["kalah"].has(o["t"]["id"]):
		v.add_child(tulisan("Lebih murah, timnya pernah kamu kalahkan", 15, UI.DAUN))
	if _angka > 0:
		_menawar(v, o, asal, h)
		return
	var alasan := Bursa.alasan_tidak_beli(h)
	var bl := tombol_utama("Beli  %d" % h, "", func() -> void:
		tanya("Beli %s?" % p["nama"], "Harganya %d koin. Koinmu tinggal %d." % [h, Data.koin - h], "Beli", func() -> void: _jadi(o, h)), 66)
	bl.disabled = alasan != ""
	bl.modulate.a = 0.5 if alasan != "" else 1.0
	if alasan != "":
		v.add_child(tulisan(alasan, 16, UI.CABAI))
	v.add_child(bl)
	if not o.has("t"):
		return
	var a := baris(8)
	var sisa := Bursa.sisa_tawar(o["kunci"])
	var tw := UI.button("Tawar (%d)" % sisa if sisa > 0 else "Besok lagi", Color.WHITE, Vector2(0, 50), 18)
	tw.disabled = sisa <= 0
	tw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tw.pressed.connect(func() -> void:
		_angka = int(roundf(h * 0.85 / 10.0)) * 10
		_kabar = ""
		ulang())
	a.add_child(tw)
	var ada: bool = Bursa.data()["incaran"].has(o["kunci"])
	var inc := UI.button("Hapus incaran" if ada else "Incar", UI.KUNYIT if ada else Color.WHITE, Vector2(0, 50), 18)
	inc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inc.pressed.connect(func() -> void:
		Bursa.incar(o["kunci"])
		ulang())
	a.add_child(inc)
	v.add_child(a)

func _menawar(v: Control, o: Dictionary, asal: int, h: int) -> void:
	v.add_child(tulisan("Mereka minta %d, sisa %d tawaran" % [h, Bursa.sisa_tawar(o["kunci"])], 16, UI.SAMAR))
	var a := baris(8)
	var l := tulisan(str(_angka), 32, UI.EMAS, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in [-1, 1]:
		var b := UI.button("-" if s < 0 else "+", Color.WHITE, Vector2(70, 52), 26)
		b.pressed.connect(func() -> void:
			_angka = clampi(_angka + s * maxi(10, int(asal * 0.03 / 10.0) * 10), int(asal * 0.4 / 10.0) * 10, h)
			l.text = str(_angka))
		a.add_child(b)
		if s < 0:
			a.add_child(l)
	v.add_child(a)
	var c := baris(8)
	var btl := UI.button("Batal", Color.WHITE, Vector2(110, 56), 18)
	btl.pressed.connect(func() -> void:
		_angka = 0
		ulang())
	c.add_child(btl)
	var kr := UI.button("Kirim tawaran", UI.KUNYIT, Vector2(0, 56), 20)
	kr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kr.pressed.connect(func() -> void:
		var n := _angka
		var hasil := Bursa.tawar(o, asal, n)
		_angka = 0
		match hasil:
			"setuju":
				_kabar = "Mereka setuju %d koin!" % n
				Suara.main("koin", 0.7)
			"tawar":
				_kabar = "Belum cukup. Mereka mau %d." % Bursa.minta(o["kunci"], asal)
			_:
				_kabar = "Ditolak, terlalu murah."
		ulang())
	c.add_child(kr)
	v.add_child(c)

func _jadi(o: Dictionary, h: int) -> void:
	if Bursa.beli(o, h):
		_kabar = ""
		_pilih = ""
		Suara.main("naik", 0.9)
		app._orang = Data.tim["pemain"].size() - 1
		ulang()
		tanya("%s bergabung!" % o["p"]["nama"], "Dia masuk cadangan. Atur tempatnya di Susunan atau Tim saya.", "Lihat", func() -> void:
			app.LAYAR["tim"]._kini = 2
			app.show_screen("tim"))
	else:
		ulang()
