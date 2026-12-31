extends "res://scripts/layar/tim.gd"
## Ubah penampilan satu pemain: wajah, rambut, badan, perlengkapan, selebrasi.

const Rupa = preload("res://scripts/rupa.gd")
const Potret = preload("res://scripts/potret.gd")
const Selebrasi = preload("res://scripts/selebrasi.gd")
const Barang = preload("res://scripts/layar/barang.gd")
const TAB_ORANG := ["Wajah", "Rambut", "Badan", "Perlengkapan", "Selebrasi"]
const Legenda = preload("res://scripts/legenda.gd")
const KAKI := ["Sepatu", "Kaus pendek", "Nyeker", "Sandal jepit"]

static var _bab := 0

var _t: Dictionary          # tampil pemain ini
var _p: Dictionary

func isi() -> void:
	var daftar: Array = app.tim_dandan().get("pemain", [])
	var i := clampi(app.i_dandan(), 0, maxi(0, daftar.size() - 1))
	_p = daftar[i] if not daftar.is_empty() and daftar[i] is Dictionary else {}
	if app.asal_dandan() == "legenda" and Legenda.ada():
		# Yang diedit wajib pemain karier aslinya, bukan salinan di tim sisipan:
		# perubahan penampilan dan nomor langsung tersimpan ke Data.legenda.
		_p = Legenda.aku()
		if i < daftar.size():
			daftar[i] = _p
	if _p.is_empty():
		_p = {"nama": "Pemain", "nomor": 10}
	if not _p.has("tampil"):
		_p["tampil"] = {}
	_t = _p["tampil"]
	kepala("Ubah penampilan", "%s, nomor %d" % [_p["nama"], int(_p["nomor"])], null, app.asal_dandan())
	tab(TAB_ORANG, _bab, func(i: int) -> void:
		_bab = i
		Data.simpan()
		ulang())
	_model(app.i_dandan(), TEPI + 420, w - TEPI - 360, Data.tim_laga(app.tim_dandan()))
	var kiri := panel(Rect2(TEPI, 150, 420, h - 150 - 24), "", {}, 8)
	var kanan := panel(Rect2(w - TEPI - 360, 150, 360, h - 150 - 118), "", {}, 8)
	match _bab:
		0: _wajah(kiri, kanan)
		1: _rambut(kiri, kanan)
		2: _badan(kiri, kanan)
		3: _alat(kiri, kanan)
		4: _raya(kiri, kanan)
	var k := baris(10)
	for it in [["Acak", Color.WHITE, _acak_rupa], ["Selesai", UI.KUNYIT, func() -> void: app.show_screen(app.asal_dandan())]]:
		var b := UI.button(it[0], it[1], Vector2(0, 64), 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(it[2])
		k.add_child(b)
	taruh(k, Vector2(w - TEPI - 360, h - 90), Vector2(360, 64))
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["R3", "Putar pemain"], ["B", "Kembali"]])

## Bab wajah dan rambut: kepala mengisi layar. Tombol Dekat dan Jauh membalik keduanya.
func _berdiri(r: int, kiri: float, kanan: float, t: Dictionary) -> void:
	var x := (kiri + kanan) * 0.5
	if _bab == 4:
		app.pajang(0, t, r, Vector2(x, h - 64), minf(h - 230.0, 540.0), 0.0)
	elif (_bab < 2) != _dekat:
		app.pajang(0, t, r, Vector2(x, h * 0.5 + 1560.0), 1700.0, 0.0, "g/pinggang", false)
	else:
		super(r, kiri, kanan, t)

func _ambil(k: String) -> int:
	return int(_t.get(k, Rupa.TAMPIL_KOSONG[k]))

func _pakai(k: String, v: int) -> void:
	_t[k] = v
	if k == "rambut":
		_t["bandana"] = 0          # bandana dipasang di kepala cepak
	Data.simpan()
	ulang()

func _anak_judul(v: Node, t: String) -> void:
	v.add_child(tulisan(t.to_upper(), 17, UI.KAIN, true))

## Petak berisi foto kepala dengan satu hal yang berbeda.
func _petak_wajah(v: Node, kunci: String, banyak: int, kolom_: int, nama: Array, kini: int) -> void:
	var g := GridContainer.new()
	g.columns = kolom_
	g.add_theme_constant_override("h_separation", 7)
	g.add_theme_constant_override("v_separation", 7)
	var lb := (386.0 - 7.0 * (kolom_ - 1)) / kolom_
	var tl := Data.tim_laga(app.tim_dandan())
	for i in banyak:
		var kit: Dictionary = app._kit(tl, app.i_dandan()).duplicate()
		var tm: Dictionary = (kit["Tampil"] as Dictionary).duplicate()
		tm[kunci] = i
		tm["bandana"] = 0
		if kunci == "muka":        # di foto kecil yang dibandingkan hanya mukanya
			tm["rambut"] = 0
			for q in Rupa.GESER:
				tm[q] = 50
		kit["Tampil"] = {"kaki": 0}.merged(tm)
		var f := Potret.new()
		f.bulat = false
		f.latar = Color("22394f")
		f.tepi = UI.GARIS
		f.dekat = kunci == "muka"
		f.pasang(kit, app.benih_orang(tl, app.i_dandan()))
		f.size = Vector2(lb - 10, lb - 10)
		f.position = Vector2(5, 5)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b := _kotak_pilih(i == kini, Vector2(lb, lb + (18 if not nama.is_empty() else 0)), func() -> void: _pakai(kunci, i))
		b.add_child(f)
		if not nama.is_empty():
			var l := pas(tulisan(nama[i], 15), lb - 6)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size.x = lb - 6
			l.position = Vector2(3, lb - 6)
			b.add_child(l)
		g.add_child(b)
	v.add_child(g)

func _bulatan(v: Node, warna: Array, kini: int, pilih: Callable, kolom_ := 5, terkunci := Callable()) -> void:
	var g := GridContainer.new()
	g.columns = kolom_
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	for i in warna.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 46)
		b.focus_mode = Control.FOCUS_NONE
		b.add_to_group("pilihan")
		var s := StyleBoxFlat.new()
		s.bg_color = warna[i]
		s.set_corner_radius_all(23)
		s.border_color = UI.KUNYIT if i == kini else Color(1, 1, 1, 0.25)
		s.set_border_width_all(4 if i == kini else 1)
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, s)
		b.pressed.connect(func() -> void:
			Suara.main("klik", 0.5)
			if terkunci.is_valid() and terkunci.call(i):
				app.toast("Warna ini ada di Toko")
				return
			pilih.call(i))
		if terkunci.is_valid() and terkunci.call(i):
			var kn: Control = UI.icon("kunci", 24, Color.WHITE)
			kn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kn.position = Vector2(11, 10)
			b.add_child(kn)
		g.add_child(b)
	v.add_child(g)

# ------------------------------------------------------------------ wajah
func _wajah(kiri: Node, kanan: Node) -> void:
	var gulir := ScrollContainer.new()
	gulir.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gulir.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_anak_judul(kiri, "Pilih wajah")
	kiri.add_child(gulir)
	var benih: int = app.benih_orang(Data.tim_laga(app.tim_dandan()), app.i_dandan())
	var kini := _ambil("muka")
	_petak_wajah(gulir, "muka", Rupa.WAJAH.size(), 4, [], (benih * 7) % Rupa.WAJAH.size() if kini < 0 else kini)
	_anak_judul(kanan, "Warna kulit")
	_bulatan(kanan, Rupa.KULIT_NADA.map(func(n: float) -> Color: return Color("e9b896").lerp(Color("4a2d20"), n)), _ambil("kulit"), func(i: int) -> void: _pakai("kulit", i), 8)
	(kanan.get_child(-1) as GridContainer).add_theme_constant_override("h_separation", 5)
	for b in kanan.get_child(-1).get_children():
		(b as Control).custom_minimum_size = Vector2(35, 44)
	kanan.add_child(garis())
	_anak_judul(kanan, "Bentuk muka")
	for k: String in Rupa.GESER:
		var a := baris(8)
		var n := tulisan(Rupa.GESER[k], 16)
		n.custom_minimum_size.x = 100
		a.add_child(n)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 1
		s.value = _ambil(k)
		s.custom_minimum_size = Vector2(0, 28)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.add_to_group("pilihan")
		a.add_child(s)
		var l := tulisan(str(_ambil(k)), 17, UI.KUNYIT, true)
		l.custom_minimum_size.x = 34
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		a.add_child(l)
		s.value_changed.connect(func(x: float) -> void:
			_t[k] = int(x)
			l.text = str(int(x))
			if app._bg_model != null:
				app._bg_model.get_node("Rupa").bentuk_muka(benih, _t))
		s.drag_ended.connect(func(_u: bool) -> void: Data.simpan())
		kanan.add_child(a)

# ------------------------------------------------------------------ rambut
func _rambut(kiri: Node, kanan: Node) -> void:
	_anak_judul(kiri, "Model rambut")
	_petak_wajah(kiri, "rambut", Rupa.RAMBUT_PILIHAN.size(), 5, Rupa.NAMA_RAMBUT, _ambil("rambut"))
	_anak_judul(kiri, "Warna rambut")
	_bulatan(kiri, Rupa.RAMBUT_WARNA, _ambil("warna_rambut"), func(i: int) -> void: _pakai("warna_rambut", i), 7)
	_anak_judul(kanan, "Kumis dan jenggot")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	var kini := _ambil("jambang")
	if kini < 0:
		kini = Rupa.jambang_asal(app.benih_orang(Data.tim_laga(app.tim_dandan()), app.i_dandan()))
	for i in Rupa.JAMBANG.size():
		var b := _kotak_pilih(i == kini, Vector2(158, 62), func() -> void: _pakai("jambang", i))
		b.text = Rupa.JAMBANG[i][0]
		b.add_theme_font_size_override("font_size", 18)
		g.add_child(b)
	kanan.add_child(g)

# ------------------------------------------------------------------ badan dan perlengkapan
func _tombol_baris(v: Node, nama: Array, kini: int, kunci: String, kolom_ := 2, tinggi := 60, boleh := Callable(), nilai := Callable()) -> void:
	var g := GridContainer.new()
	g.columns = kolom_
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for i in nama.size():
		if boleh.is_valid() and i != kini and not boleh.call(i):
			continue
		var b := _kotak_pilih(i == kini, Vector2(0, tinggi), func() -> void: _pakai(kunci, nilai.call(i) if nilai.is_valid() else i))
		b.text = nama[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		g.add_child(b)
	v.add_child(g)

func _saklar(v: Node, kunci: String, nama: String) -> void:
	var a := baris(8)
	var l := tulisan(nama, 19)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_child(l)
	var nyala := _ambil(kunci) > 0
	var b := UI.button("Pakai" if nyala else "Tidak", UI.KUNYIT if nyala else Color.WHITE, Vector2(108, 48), 17)
	b.pressed.connect(func() -> void: _pakai(kunci, 0 if nyala else 1))
	a.add_child(b)
	v.add_child(a)

func _badan(kiri: Node, kanan: Node) -> void:
	_anak_judul(kiri, "Bentuk badan")
	_tombol_baris(kiri, ["Biasa", "Gempal", "Ramping"], _ambil("badan"), "badan", 3)
	kiri.add_child(garis())
	_anak_judul(kiri, "Alas kaki")
	_tombol_baris(kiri, KAKI, _ambil("kaki"), "kaki")
	_anak_judul(kanan, "Dipakai di badan")
	for it in [["bandana", "Bandana"], ["handuk", "Handuk di leher"], ["gelang", "Gelang"]]:
		_saklar(kanan, it[0], it[1])

func _sepatu_kunci(i: int) -> bool:
	return not Toko.warna_terbuka(i)

func _alat(kiri: Node, kanan: Node) -> void:
	var c := Rupa.ciri_sepatu(_t, _benih_kini())
	_anak_judul(kiri, "Sepatu")
	var g := GridContainer.new()
	g.columns = 5
	for k in ["h_separation", "v_separation"]:
		g.add_theme_constant_override(k, 8)
	var wakil := Toko.wakil_bentuk()
	for i in wakil.size():
		var terbuka := Toko.bentuk_terbuka(i + 1)
		var b := _kotak_pilih(i == int(c["bentuk"]), Vector2(0, 66), func() -> void:
			if terbuka:
				_pakai("pola", (i + 1) * 9 + int(c["pola"]))
			else:
				app.toast("%s ada di Toko" % Rupa.BENTUK_SEPATU[i]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var gb := Barang.new("sepatu/%d" % wakil[i])
		gb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		gb.modulate.a = 1.0 if terbuka else 0.45
		b.add_child(gb)
		if not terbuka:
			var kn: Control = UI.icon("kunci", 20, Color.WHITE)
			kn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kn.position = Vector2(6, 6)
			b.add_child(kn)
		g.add_child(b)
	kiri.add_child(g)
	_anak_judul(kiri, "Warna")
	_bulatan(kiri, Rupa.WARNA_SEPATU, _ambil("sepatu"), func(i: int) -> void: _pakai("sepatu", i), 10, _sepatu_kunci)
	_anak_judul(kiri, "Warna kedua")
	_bulatan(kiri, Rupa.WARNA_SEPATU, int(c["warna2"]), func(i: int) -> void: _pakai("sepatu2", int(c["sol"]) * 20 + i), 10, _sepatu_kunci)
	_badan_kanan(kanan)
	_anak_judul(kanan, "Sol")
	_tombol_baris(kanan, Rupa.SOL_SEPATU, int(c["sol"]), "sepatu2", 2, 46, Callable(), func(i: int) -> int: return i * 20 + maxi(0, int(c["warna2"])))
	_anak_judul(kanan, "Corak sepatu")
	_tombol_baris(kanan, Rupa.POLA_SEPATU, int(c["pola"]), "pola", 3, 46, func(i: int) -> bool: return Toko.corak_terbuka("sepatu", i), func(i: int) -> int: return (int(c["bentuk"]) + 1) * 9 + i)

## Benih pemain yang sedang didandani; bentuk sepatu yang belum dipilih mengikutinya.
func _benih_kini() -> int:
	return app.benih_orang(Data.tim_laga(app.tim_dandan()), app.i_dandan())

func _badan_kanan(kanan: Node) -> void:
	_anak_judul(kanan, "Nomor punggung")
	var a := baris(8)
	var no := tulisan(str(int(_p["nomor"])), 44, UI.KUNYIT, true)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in [-1, 1]:
		var b := UI.button("-" if s < 0 else "+", Color.WHITE, Vector2(70, 60), 26)
		b.pressed.connect(func() -> void:
			var n := int(_p["nomor"])
			while true:
				n = wrapi(n + s, 1, 100)
				if not (app.tim_dandan()["pemain"] as Array).any(func(q: Dictionary) -> bool: return q != _p and int(q["nomor"]) == n):
					break
			_p["nomor"] = n
			ulang())
		a.add_child(b)
		if s < 0:
			a.add_child(no)
	kanan.add_child(a)
	kanan.add_child(garis())
	for it in [["lutut", "Pelindung lutut"], ["sarung", "Sarung tangan"]]:
		_saklar(kanan, it[0], it[1])

# ------------------------------------------------------------------ selebrasi
func _raya(kiri: Node, kanan: Node) -> void:
	_anak_judul(kiri, "Selebrasi gol")
	if app.i_dandan() == 0:
		kiri.add_child(paragraf("Kiper merayakan gol di gawangnya sendiri."))
		return
	var kini := String(_p.get("selebrasi", ""))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for id in [""] + Selebrasi.DAFTAR.keys():
		var b := _kotak_pilih(id == kini, Vector2(188, 66), func() -> void:
			_p["selebrasi"] = id
			Data.simpan()
			ulang()
			app._peragakan(id))
		b.text = "Acak" if id == "" else Selebrasi.DAFTAR[id]["nama"]
		b.add_theme_font_size_override("font_size", 19)
		g.add_child(b)
	kiri.add_child(g)
	_anak_judul(kanan, "Kapan muncul")
	kanan.add_child(paragraf("%s melakukannya setiap habis mencetak gol. Acak berarti berganti-ganti." % _p["nama"]))
	if kini != "":
		var b := UI.button("Lihat lagi", Color.WHITE, Vector2(0, 58), 20)
		b.pressed.connect(func() -> void: app._peragakan(kini))
		kanan.add_child(b)

func _acak_rupa() -> void:
	match _bab:
		0:
			_t["muka"] = randi() % Rupa.WAJAH.size()
			_t["kulit"] = randi_range(1, 7)
			for k in Rupa.GESER:
				_t[k] = clampi(roundi(randfn(50, 14)), 10, 90)
		1:
			_t["rambut"] = randi() % Rupa.RAMBUT_PILIHAN.size()
			_t["warna_rambut"] = [0, 0, 0, 1, 1, 2, 3, 4, 5, 6, 7, 8, 9].pick_random()
			_t["jambang"] = randi() % Rupa.JAMBANG.size()
			_t["bandana"] = 0
		2:
			_t["badan"] = randi() % 3
			_t["kaki"] = randi() % 2
			for k in ["bandana", "gelang", "handuk"]:
				_t[k] = int(randf() < 0.3)
		3:
			_t["sepatu"] = randi() % Toko.SEPATU_AWAL
			_t["sepatu2"] = randi() % 4 * 20 + randi() % Toko.SEPATU_AWAL
			_t["pola"] = range(1, 11).filter(Toko.bentuk_terbuka).pick_random() * 9 + randi() % 4
		4:
			if app.i_dandan() > 0:
				_p["selebrasi"] = Selebrasi.DAFTAR.keys().pick_random()
	Data.simpan()
	ulang()
