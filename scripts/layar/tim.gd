extends "res://scripts/layar/dasar.gd"
## Tim Saya: logo, seragam, pemain, latihan tim, jurus, gocekan, dan taktik.

const Toko = preload("res://scripts/toko.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Gaya = preload("res://scripts/gaya.gd")
const Taktik = preload("res://scripts/taktik.gd")
const PapanTaktik = preload("res://scripts/papan_taktik.gd")
const Pemain = preload("res://scripts/player.gd")
const Enam = preload("res://scripts/layar/enam.gd")
const Inventori = preload("res://scripts/inventori.gd")
const KartuPemain = preload("res://scripts/kartu_pemain.gd")
const MOTIF := preload("res://shaders/motif.gdshader")
const Cetak = preload("res://scripts/cetak.gd")
const TAB := ["Logo & nama", "Seragam", "Pemain", "Latih", "Jurus", "Gocekan", "Taktik"]
const BAGIAN := [["utama", "Utama"], ["aksen", "Motif"], ["celana", "Celana"], ["kaos", "Kaus kaki"]]

static var _kini := 1
static var _kit := 0            # 0 kandang, 1 tandang, 2 kiper
static var _bagian := "utama"
static var _dekat := false
static var _isyarat := "depan"
static var _inv := -1           # pemain inventori yang sedang dipilih, -1: pemain skuad
static var _cari_kartu := ""    # id kartu yang diminta layar lain untuk dipilih
static var _tanya_server := ""  # akun yang kartunya sudah diselaraskan

## Dipanggil layar gacha: buka tab Pemain dengan kartu ini terpilih.
static func pilih_kartu(id: String) -> void:
	_kini = 2
	_inv = -1
	_cari_kartu = id

func isi() -> void:
	kepala("Tim saya", String(Data.tim["nama"]))
	tab(TAB, _kini, func(i: int) -> void:
		_kini = i
		Data.simpan()
		ulang())
	match _kini:
		0: _tab_logo()
		1: _tab_seragam()
		2: _tab_pemain()
		3: _tab_latih()
		4: _tab_jurus()
		5: _tab_gocekan()
		6: _tab_taktik()
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["R3", "Putar pemain"], ["B", "Kembali"]])

# ------------------------------------------------------------------ pemain 3D di tengah
## Pemain di antara dua panel; digeser untuk memutar, tombol kaca untuk mendekat.
func _model(r: int, kiri: float, kanan: float, t := {}) -> void:
	if t.is_empty():
		t = Data.tim_laga(Data.tim)
	pemain_di_sini()
	_berdiri(r, kiri, kanan, t)
	var g := Control.new()
	g.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventScreenDrag:
			app._putar += e.relative.x * 0.012)
	taruh(g, Vector2(kiri, 140), Vector2(kanan - kiri, h - 140))
	var b := UI.button("Jauh" if _dekat else "Dekat", Color.WHITE, Vector2(92, 46), 17)
	b.pressed.connect(func() -> void:
		_dekat = not _dekat
		ulang())
	taruh(b, Vector2(kanan - 104, h - 66))

func _berdiri(r: int, kiri: float, kanan: float, t: Dictionary) -> void:
	app.pajang(0, t, r, Vector2((kiri + kanan) * 0.5, h + 400.0 if _dekat else h - 64.0), 980.0 if _dekat else minf(h - 210.0, 560.0), 0.0, "g/pinggang", false)

func _process(dt: float) -> void:
	super(dt)
	if app != null and Pad.aktif and Pad.alat() >= 0:
		var x := Input.get_joy_axis(Pad.alat(), JOY_AXIS_RIGHT_X)
		if absf(x) > 0.25:
			app._putar += x * dt * 3.0

func _isian(t: String, maks: int, ubah: Callable, ukuran := 21) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.max_length = maks
	e.custom_minimum_size = Vector2(0, 48)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.isian(e, ukuran)
	e.text_changed.connect(ubah)
	return e

## Nama yang tampil ke lawan (tim, kode, pemain, tulisan dada) melewati
## saringan yang sama dengan onboarding. Diperiksa saat selesai mengetik
## supaya huruf di tengah kata tidak memicu penolakan; yang ditolak
## dikembalikan ke nama sebelumnya, bukan tersimpan dan terunggah.
func _jaga_nama(e: LineEdit, semula: String, pulih: Callable) -> void:
	var periksa := func() -> void:
		if Data.nama_ditolak(e.text):
			pulih.call()
			e.text = semula
			if app != null:
				app.toast("Nama itu tidak boleh dipakai, pilih nama lain")
	e.focus_exited.connect(periksa)
	e.text_submitted.connect(func(_t: String) -> void: periksa.call())

func _anak(v: Node, t: String) -> void:
	v.add_child(tulisan(t, 16, UI.SAMAR))

# ------------------------------------------------------------------ logo
func _tab_logo() -> void:
	var v := panel(Rect2(TEPI, 150, 400, h - 150 - 24), "", {}, 8)
	var logo: Control = app._logo(Data.tim_laga(Data.tim), 210)
	var segar := func() -> void:
		logo.data = Data.tim_laga(Data.tim)
		logo.queue_redraw()
	var semula: Array = [Data.tim["nama"], Data.tim["kode"]]      # dipakai lagi kalau kolomnya dikosongkan
	var kode := _isian(String(Data.tim["kode"]), 3, func(x: String) -> void:
		Data.tim["kode"] = semula[1] if x.strip_edges() == "" else x.strip_edges().to_upper()
		segar.call())
	kode.size_flags_horizontal = Control.SIZE_FILL
	kode.custom_minimum_size.x = 92
	var nama := _isian(String(Data.tim["nama"]), 20, func(x: String) -> void:
		var kosong := x.strip_edges() == ""
		Data.tim["nama"] = semula[0] if kosong else x.strip_edges()
		Data.tim["kode"] = semula[1] if kosong else Data.kode_dari(x)
		kode.text = Data.tim["kode"]
		segar.call())
	_anak(v, "Nama tim dan kodenya")
	_jaga_nama(nama, String(semula[0]), func() -> void:
		Data.tim["nama"] = semula[0]
		Data.tim["kode"] = semula[1]
		kode.text = String(semula[1])
		segar.call())
	_jaga_nama(kode, String(semula[1]), func() -> void:
		Data.tim["kode"] = semula[1]
		segar.call())
	var a := baris(8)
	a.add_child(nama)
	a.add_child(kode)
	v.add_child(a)
	for it in [["Bentuk", "logo_bentuk", 6, 6], ["Gambar", "logo_isi", 9, 5]]:
		_anak(v, it[0])
		var g := GridContainer.new()
		g.columns = it[3]
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		for i: int in it[2]:
			var d := Data.tim_laga(Data.tim)
			d[it[1]] = i
			if it[1] == "logo_bentuk":
				d["kode"] = ""
				d["logo_isi"] = 0
			var b := _kotak_pilih(int(Data.tim.get(it[1], 0)) == i, Vector2(54 if it[3] == 6 else 66, 58), func() -> void:
				Data.tim[it[1]] = i
				ulang())
			var lg: Control = app._logo(d, 44)
			lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lg.size = Vector2(44, 44)
			lg.position = Vector2((b.custom_minimum_size.x - 44) * 0.5, 7)
			b.add_child(lg)
			g.add_child(b)
		v.add_child(g)
	var q := panel(Rect2(w - TEPI - 380, 150, 380, h - 150 - 24), "", {}, 10)
	var tengah := CenterContainer.new()
	tengah.add_child(logo)
	q.add_child(tengah)
	_anak(q, "Warna tepi logo")
	q.add_child(_warna(Data.tim, "logo_warna"))
	_anak(q, "Logo di dada")
	pilihan(q, "", ["Pakai", "Tidak"], 1 - int(_hias().get("logo", 1)), func(i: int) -> void:
		_hias()["logo"] = 1 - i
		ulang(), 126)
	_model(4, TEPI + 400, w - TEPI - 380)

func _kotak_pilih(kini: bool, ukuran: Vector2, tekan: Callable) -> Button:
	var b := UI.button("", UI.KUNYIT if kini else Color.WHITE, ukuran)
	b.pressed.connect(tekan)
	return b

func _hias() -> Dictionary:
	if not Data.tim.has("hias"):
		Data.tim["hias"] = {}
	return Data.tim["hias"]

# ------------------------------------------------------------------ seragam
## Kamus tempat warna seragam yang sedang diatur disimpan, dan nama kuncinya.
func _tempat(bagian: String) -> Array:
	if _kit == 1:
		if not Data.tim.has("tandang"):
			var o := Data.berseragam(Data.tim, 1)
			Data.tim["tandang"] = {"jersey": o["jersey"], "kaos": o["kaos"], "celana": o["celana"], "motif": int(Data.tim.get("motif", 0)), "aksen": Data.tim.get("aksen", Data.tim["logo_warna"])}
		return [Data.tim["tandang"], {"utama": "jersey"}.get(bagian, bagian)]
	if _kit == 2:
		return [Data.tim, {"utama": "kiper", "motif": "kiper_motif", "celana": "kiper_celana", "kaos": "kiper_kaos"}.get(bagian, bagian)]
	return [Data.tim, {"utama": "jersey"}.get(bagian, bagian)]

func _isi_kit(bagian: String):
	var t := Data.tim_laga(Data.berseragam(Data.tim, 1 if _kit == 1 else 0))
	if _kit == 2:
		return t[{"utama": "gk", "motif": "gk_motif", "celana": "gk_celana", "kaos": "gk_kaos"}.get(bagian, bagian)]
	return t[{"utama": "jersey"}.get(bagian, bagian)]

func _tab_seragam() -> void:
	var v := panel(Rect2(TEPI, 150, 400, h - 150 - 24), "", {}, 8)
	var a := baris(6)
	for i in 3:
		var b := UI.button(["Kandang", "Tandang", "Kiper"][i], UI.KUNYIT if i == _kit else Color.WHITE, Vector2(0, 46), 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_kit = i
			ulang())
		a.add_child(b)
	v.add_child(a)
	_anak(v, "Motif")
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var kini := int(_isi_kit("motif"))
	for i in Data.MOTIF_NAMA.size():
		if i != kini and not Toko.corak_terbuka("baju", i):
			continue
		var b := _kotak_pilih(i == kini, Vector2(68, 82), func() -> void:
			var t := _tempat("motif")
			t[0][t[1]] = i
			ulang())
		var c := ColorRect.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = MOTIF
		m.set_shader_parameter("warna", _isi_kit("utama"))
		m.set_shader_parameter("aksen", _isi_kit("aksen"))
		m.set_shader_parameter("motif", i)
		c.material = m
		c.position = Vector2(8, 8)
		c.size = Vector2(52, 48)
		b.add_child(c)
		var l := pas(tulisan(Data.MOTIF_NAMA[i], 13), 64)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(2, 58)
		b.add_child(l)
		g.add_child(b)
	v.add_child(g)
	_anak(v, "Warna")
	var c := baris(6)
	for it in BAGIAN:
		var b := UI.button(it[1], UI.KUNYIT if it[0] == _bagian else Color.WHITE, Vector2(0, 44), 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_bagian = it[0]
			ulang())
		c.add_child(b)
	v.add_child(c)
	var t := _tempat(_bagian)
	v.add_child(_warna(t[0], t[1], (_isi_kit(_bagian) as Color).to_html(false)))
	_kanan_seragam()
	var tl := Data.tim_laga(Data.berseragam(Data.tim, 1 if _kit == 1 else 0))
	_model(0 if _kit == 2 else 4, TEPI + 400, w - TEPI - 360, tl)

func _kanan_seragam() -> void:
	var x := w - TEPI - 360
	var v := panel(Rect2(x, 150, 360, h - 150 - 118), "", {}, 7)
	var hs := _hias()
	for it in [["Celana", "celana", ["Bergaris", "Polos"]], ["Kaus kaki", "kaus", ["Pita", "Polos", "Cincin"]], ["Kain", "kilap", ["Biasa", "Mengilap"]]]:
		_anak(v, it[0])
		v.add_child(_deret(it[2], int(hs.get(it[1], 0)), func(i: int) -> void:
			hs[it[1]] = i
			ulang()))
	_anak(v, "Nomor punggung")
	var b := _deret(["10", "10", "10"], int(hs.get("huruf", 0)), func(i: int) -> void:
		hs["huruf"] = i
		ulang(), 62)
	for i in 3:
		(b.get_child(i) as Button).add_theme_font_override("font", Cetak.HURUF[i])
		(b.get_child(i) as Button).add_theme_font_size_override("font_size", 30)
	v.add_child(b)
	_anak(v, "Tulisan di dada")
	var teks_semula := [String(hs.get("teks", ""))]
	var tulisan_dada := _isian(teks_semula[0], 14, func(s: String) -> void:
		hs["teks"] = s.strip_edges()
		_berdiri(0 if _kit == 2 else 4, TEPI + 400, w - TEPI - 360, Data.tim_laga(Data.berseragam(Data.tim, 1 if _kit == 1 else 0))))
	_jaga_nama(tulisan_dada, teks_semula[0], func() -> void:
		hs["teks"] = teks_semula[0]
		ulang())
	v.add_child(tulisan_dada)
	var k := baris(10)
	for it in [["Acak", UI.KUNYIT, _acak], ["Kembalikan awal", Color.WHITE, _awal]]:
		var t := UI.button(it[0], it[1], Vector2(0, 64), 19)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.pressed.connect(it[2])
		k.add_child(t)
	taruh(k, Vector2(x, h - 90), Vector2(360, 64))

func _deret(nama: Array, kini: int, pilih: Callable, tinggi := 46) -> HBoxContainer:
	var b := baris(6)
	for i in nama.size():
		var t := UI.button(nama[i], UI.KUNYIT if i == kini else Color.WHITE, Vector2(0, tinggi), 17)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.pressed.connect(func() -> void: pilih.call(i))
		b.add_child(t)
	return b

func _acak() -> void:
	var punya := []
	for i in Data.PALETTE.size():
		if i < Data.PALETTE_FREE or Data.warna_terbuka.has(i):
			punya.append(Data.PALETTE[i])
	punya.shuffle()
	for it in [["utama", punya[0]], ["aksen", punya[1]], ["celana", punya[[0, 1, 2].pick_random()]], ["kaos", punya[[0, 0, 1].pick_random()]], ["motif", randi() % Data.MOTIF_GRATIS]]:
		var t := _tempat(it[0])
		t[0][t[1]] = it[1]
	var hs := _hias()
	hs["celana"] = randi() % 2
	hs["kaus"] = randi() % 3
	hs["kilap"] = randi() % 2
	ulang()

func _awal() -> void:
	tanya("Kembalikan seragam awal?", "Warna, motif, dan hiasan kembali seperti pertama kali. Nama dan logo tetap.", "Kembalikan", func() -> void:
		var a := Data.tim_awal()
		for k in ["jersey", "celana", "kaos", "kiper", "motif"]:
			Data.tim[k] = a[k]
		for k in ["tandang", "aksen", "hias", "kiper_motif", "kiper_celana", "kiper_kaos"]:
			Data.tim.erase(k)
		ulang())

## Petak warna. Yang terkunci bisa dibeli dengan koin.
func _warna(tempat: Dictionary, kunci: String, kini := "") -> GridContainer:
	if kini == "":
		kini = String(tempat.get(kunci, ""))
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for i in Data.PALETTE.size():
		var hex: String = Data.PALETTE[i]
		var kunci_: bool = i >= Data.PALETTE_FREE and not Data.warna_terbuka.has(i)
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = "Warna " + ["merah", "biru", "kuning", "hijau", "putih", "hitam", "jingga", "ungu", "toska", "merah muda", "merah tua", "biru tua", "perak", "cokelat", "hijau zamrud", "emas"][i] + (" (terkunci, %d koin)" % Data.COLOR_PRICE if kunci_ else "")
		b.focus_mode = Control.FOCUS_NONE
		b.add_to_group("pilihan")
		var s := StyleBoxFlat.new()
		s.bg_color = Color(hex) if not kunci_ else Color(hex).darkened(0.35)
		s.set_corner_radius_all(23)
		s.border_color = UI.KUNYIT if hex == kini else Color(1, 1, 1, 0.22)
		s.set_border_width_all(4 if hex == kini else 1)
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, s)
		if kunci_:
			var ik: Control = UI.icon("kunci", 20, UI.KAIN)
			ik.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ik.position = Vector2(13, 13)
			b.add_child(ik)
		b.pressed.connect(func() -> void:
			Suara.main("klik", 0.5)
			var pakai := func() -> void:
				tempat[kunci] = hex
				if kunci == "jersey":
					tempat["kaos"] = hex
				ulang()
			if not kunci_:
				pakai.call()
			elif Data.koin < Data.COLOR_PRICE:
				app.toast("Warna ini %d koin, kurang %d" % [Data.COLOR_PRICE, Data.COLOR_PRICE - Data.koin])
			else:
				tanya("Beli warna ini?", "%d koin, bisa dipakai di mana saja." % Data.COLOR_PRICE, "Beli", func() -> void:
					Data.koin -= Data.COLOR_PRICE
					Data.warna_terbuka.append(i)
					pakai.call()))
		g.add_child(b)
	return g

# ------------------------------------------------------------------ pemain
func _tab_pemain() -> void:
	_selaras_kartu()
	var tl := Data.tim_laga(Data.tim)
	var d: Array = Data.tim["pemain"]
	var inv: Array = Inventori.daftar()
	if _cari_kartu != "":
		for a in [d, inv]:
			for i in a.size():
				if String(a[i].get("kartu", "")) == _cari_kartu:
					_inv = i if a == inv else -1
					app._orang = i if a == d else app._orang
		_cari_kartu = ""
	app._orang = clampi(app._orang, 0, d.size() - 1)
	_inv = clampi(_inv, -1, inv.size() - 1)
	var v := panel(Rect2(TEPI, 150, 420, h - 150 - 24), "", {}, 6)
	var atas := baris(8)
	for it in [["Nama tim", func() -> void:
			_kini = 0
			ulang()], ["Pilihkan terbaik", _pilihkan]]:
		var t := UI.button(it[0], Color.WHITE, Vector2(0, 50), 18)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.pressed.connect(it[1])
		atas.add_child(t)
	v.add_child(atas)
	var gulir := ScrollContainer.new()
	gulir.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gulir.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gulir.follow_focus = true
	v.add_child(gulir)
	var k := kolom(6)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gulir.add_child(k)
	var terpilih: Control
	for i in d.size():
		if i == 0 or i == 5:
			_anak(k, "Inti" if i == 0 else "Cadangan")
		var b := _baris_orang(d[i], i if i < 5 else int(d[i]["posisi"]), _inv < 0 and i == app._orang, func() -> void:
			_inv = -1
			app._orang = i
			ulang())
		_muka(b, tl, i)
		k.add_child(b)
		if _inv < 0 and i == app._orang:
			terpilih = b
	_anak(k, "Inventori, %d pemain" % inv.size())
	if inv.is_empty():
		k.add_child(paragraf("Kosong. Pemain dari Kartu Pahlawan masuk ke sini kalau skuadmu penuh.", 15))
	var tunggu := []      # wajah baris inventori baru dipotret saat terlihat
	for i in inv.size():
		var b := _baris_orang(inv[i], int(inv[i]["posisi"]), i == _inv, func() -> void:
			_inv = i
			ulang())
		k.add_child(b)
		tunggu.append([b, inv[i]])
		if i == _inv:
			terpilih = b
	var isi_muka := func() -> void:
		for t in tunggu.duplicate():
			if gulir.get_global_rect().intersects(t[0].get_global_rect()):
				tunggu.erase(t)
				_muka(t[0], _tim_dengan(t[1]), _tempat_dengan(t[1]))
	gulir.get_v_scroll_bar().value_changed.connect(func(_x: float) -> void: isi_muka.call())
	_gulirkan(gulir, terpilih, isi_muka)
	var orang: Dictionary = d[app._orang] if _inv < 0 else inv[_inv]
	_rinci(Rect2(w - TEPI - 380, 150, 380, h - 150 - 118), orang, app._orang if _inv < 0 else 99)
	if _inv < 0:
		utama("Ubah penampilan", "", func() -> void: app.show_screen("orang"), Rect2(w - TEPI - 380, h - 98, 380, 74))
		_model(app._orang, TEPI + 420, w - TEPI - 380, tl)
	else:
		utama("Jadikan inti", "", _masukkan.bind(true), Rect2(w - TEPI - 380, h - 98, 380, 74))
		_model(_tempat_dengan(orang), TEPI + 420, w - TEPI - 380, _tim_dengan(orang))

## Daftar menggulir ke orang yang terpilih begitu tata letaknya jadi.
func _gulirkan(gulir: ScrollContainer, ke: Control, sesudah: Callable) -> void:
	if not is_inside_tree():
		await tree_entered
	for i in 4:
		await get_tree().process_frame
		if not is_instance_valid(gulir) or not is_instance_valid(ke) or not is_inside_tree():
			return
		gulir.scroll_vertical = maxi(0, int(ke.position.y) - 170)
	sesudah.call()

## Timmu dengan orang ini di dalamnya, untuk memotret dan memajang pemain inventori.
func _tim_dengan(p: Dictionary) -> Dictionary:
	var t: Dictionary = Data.tim.duplicate()
	t["pemain"] = (Data.tim["pemain"] as Array).duplicate()
	t["pemain"][_tempat_dengan(p)] = p
	return Data.tim_laga(t)

static func _tempat_dengan(p: Dictionary) -> int:
	return 0 if int(p.get("posisi", 4)) == 0 else 4

## Kartu yang sudah dimiliki sebelum pembaruan ini ikut masuk, sekali per akun.
func _selaras_kartu() -> void:
	if app.mode != "online" or not Online.sudah_masuk() or _tanya_server == Online.username:
		return
	_tanya_server = Online.username
	var n := await Inventori.segarkan()
	if n > 0 and is_instance_valid(self) and is_inside_tree() and _kini == 2:
		ulang()
		app.toast("%d pemain dari kartumu masuk Tim saya" % n)

func _pilihkan() -> void:
	var n := Inventori.terbaik()
	_inv = -1
	app._orang = 0
	Suara.main("naik", 0.8)
	ulang()
	app.toast("Skuadmu sudah yang terbaik" if n == 0 else "%d pemain inti diganti yang lebih bagus" % n)

func _masukkan(inti: bool) -> void:
	var p: Dictionary = Inventori.daftar()[_inv]
	var lama: Dictionary = Data.tim["pemain"][Inventori.tempat_inti(p)]
	var keluar := Inventori.masukkan(_inv, inti)
	_pilih_orang(p)
	Suara.main("naik", 0.8)
	ulang()
	var kabar := "%s jadi inti, %s ke cadangan" % [p["nama"], lama["nama"]] if inti else "%s masuk cadangan" % p["nama"]
	if not keluar.is_empty():
		kabar = "%s %s, %s ke inventori" % [p["nama"], "jadi inti" if inti else "masuk cadangan", keluar["nama"]]
	app.toast(kabar)

func _pilih_orang(p: Dictionary) -> void:
	_inv = -1
	for a in [Data.tim["pemain"], Inventori.daftar()]:
		for i in a.size():
			if is_same(a[i], p):
				if is_same(a, Data.tim["pemain"]):
					app._orang = i
				else:
					_inv = i

func _muka(b: Control, tl: Dictionary, i: int) -> void:
	var f: Control = app._wajah(tl, i, 50)
	f.position = Vector2(6, 4)
	f.size = Vector2(50, 50)
	b.add_child(f)

func _baris_orang(p: Dictionary, peran: int, kini: bool, tekan: Callable) -> Button:
	var b := _kotak_pilih(kini, Vector2(376, 58), tekan)
	if String(p.get("kartu", "")) != "":      # pita warna tingkat kartunya
		var pita := Panel.new()
		pita.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pita.position = Vector2(366, 10)
		pita.size = Vector2(5, 38)
		pita.add_theme_stylebox_override("panel", UI.style(KartuPemain.RUPA.get(String(p.get("tingkat", "biasa")), KartuPemain.RUPA["biasa"])[4], 2, 0))
		b.add_child(pita)
	for it in [[str(int(p["nomor"])), 62, 22, UI.SAMAR, true, 15], [p["nama"], 98, 20, UI.KAIN, false, 8], [Skuad.PERAN[peran], 98, 14, UI.SAMAR, false, 32], [str(Skuad.nilai(p, peran)), 326, 25, UI.KUNYIT, true, 12]]:
		var l := tulisan(it[0], it[2], it[3], it[4])
		l.position = Vector2(it[1], it[5])
		b.add_child(l)
	return b

func _rinci(r: Rect2, p: Dictionary, i: int) -> void:
	var peran: int = i if i < 5 else int(p["posisi"])
	var v := panel(r, "", {}, 7)
	var a := baris(8)
	var semula := String(p["nama"])
	var isian_nama := _isian(semula, 14, func(x: String) -> void: p["nama"] = semula if x.strip_edges() == "" else x.strip_edges())
	_jaga_nama(isian_nama, semula, func() -> void: p["nama"] = semula)
	a.add_child(isian_nama)
	var no := tulisan(str(int(p["nomor"])), 27, UI.KAIN, true)
	no.custom_minimum_size.x = 44
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in [-1, 1]:
		var b := UI.button("-" if s < 0 else "+", Color.WHITE, Vector2(46, 48), 24)
		b.pressed.connect(func() -> void:
			var n := int(p["nomor"])
			while true:
				n = wrapi(n + s, 1, 100)
				if not (Data.tim["pemain"] as Array).any(func(q: Dictionary) -> bool: return q != p and int(q["nomor"]) == n):
					break
			p["nomor"] = n
			no.text = str(n))
		a.add_child(b)
		if s < 0:
			a.add_child(no)
	v.add_child(a)
	v.add_child(tulisan("%s, %d tahun, dari %s" % [Skuad.PERAN[peran], int(p.get("umur", 20)), p.get("asal", "")], 16, UI.SAMAR))
	var e := Enam.new()
	e.orang = p
	e.custom_minimum_size = Vector2(0, 190)
	e.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(e)
	v.add_child(tulisan("Andalan: " + Skuad.khas(p).to_lower(), 17, UI.KUNYIT))
	var rp: Dictionary = p.get("rapor", {})
	var n := int(rp.get("laga", 0))
	v.add_child(tulisan("Belum main" if n == 0 else "%d laga  %d gol  %d umpan  nilai %.1f" % [n, int(rp["gol"]), int(rp["umpan"]), float(rp["nilai"]) / n], 16, UI.SAMAR))
	var aksi := baris(8)
	if _inv >= 0:
		_aksi_orang(aksi, "Masukkan ke cadangan", _masukkan.bind(false))
	else:
		var j: int = app._orang
		if j >= 5:
			_aksi_orang(aksi, "Jadikan inti", func() -> void:
				var lama := Inventori.jadikan_inti(j)
				_pilih_orang(p)
				ulang()
				app.toast("%s jadi inti, %s ke cadangan" % [p["nama"], lama["nama"]]))
		_aksi_orang(aksi, "Ke inventori", func() -> void:
			var alasan := Inventori.alasan_tidak_simpan(j)
			if alasan != "":
				app.toast(alasan)
				return
			Inventori.simpan(j)
			_pilih_orang(p)
			ulang()
			app.toast("%s disimpan di inventori" % p["nama"]))
	v.add_child(aksi)

func _aksi_orang(b: Control, t: String, tekan: Callable) -> void:
	var x := UI.button(t, Color.WHITE, Vector2(0, 50), 18)
	x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	x.pressed.connect(tekan)
	b.add_child(x)

# ------------------------------------------------------------------ latih
func _tab_latih() -> void:
	var lb := minf(620.0, w * 0.5)
	var v := panel(Rect2(TEPI, 150, lb, h - 150 - 24), "Latih tim", {}, 12)
	var ikon := {"lari": "lari", "tembak": "bola", "rebut": "sepatu", "kiper": "latihan"}
	for jenis in Data.LATIH:
		var d: Dictionary = Data.LATIH[jenis]
		var n: int = Data.tingkat_latih(jenis)
		var b := baris(14)
		b.add_child(UI.icon(ikon[jenis], 50, UI.KUNYIT))
		var k := kolom(3)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.add_child(tulisan(d["nama"], 23, UI.KAIN, true))
		k.add_child(tulisan(d["arti"], 16, UI.SAMAR))
		var petak := baris(5)
		for i in Data.LATIH_MAKS:
			var c := ColorRect.new()
			c.color = UI.KUNYIT if i < n else Color(UI.GARIS, 0.45)
			c.custom_minimum_size = Vector2(0, 8)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			petak.add_child(c)
		k.add_child(petak)
		b.add_child(k)
		if n >= Data.LATIH_MAKS:
			var pn := tulisan("Penuh", 20, UI.DAUN)
			pn.custom_minimum_size = Vector2(150, 64)
			pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			b.add_child(pn)
		else:
			var harga: int = Data.harga_latih(jenis)
			var t := UI.button("Latih  %d" % harga, UI.KUNYIT if Data.koin >= harga else UI.REDUP, Vector2(150, 64), 20)
			t.pressed.connect(func() -> void:
				if Data.beli_latih(jenis):
					ulang()
					app.toast("%s naik ke tingkat %d" % [d["nama"], n + 1])
				else:
					app.toast("Koin kurang %d" % (harga - Data.koin)))
			b.add_child(t)
		v.add_child(b)
		v.add_child(garis())
	_model(4, TEPI + lb, w - TEPI)

# ------------------------------------------------------------------ jurus
func _tab_jurus() -> void:
	var lb := minf(720.0, w * 0.57)
	var petak := Jenjang.petak(Data.level)
	var v := panel(Rect2(TEPI, 150, lb, h - 150 - 24), "", {}, 10)
	var a := baris(10)
	a.add_child(tulisan("JURUS", 21, UI.KAIN, true))
	a.add_child(sela())
	a.add_child(tulisan("%d dari %d terpasang" % [Data.jurus.size(), petak] if petak > 0 else "Terbuka di level %d" % Jenjang.PETAK[0], 17, UI.SAMAR))
	v.add_child(a)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 9)
	v.add_child(g)
	for j in Jenjang.JURUS:
		var d: Dictionary = Jenjang.JURUS[j]
		var buka := Data.jurus_terbuka(j)
		var pakai: bool = Data.jurus.has(j)
		var b := UI.button("", UI.KUNYIT if pakai else (Color.WHITE if buka else UI.REDUP), Vector2(0, 82), 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ik: Control = UI.icon(d["ikon"] if buka else "kunci", 38, UI.KAIN if buka else UI.SAMAR)
		ik.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ik.position = Vector2(14, 22)
		b.add_child(ik)
		var k := kolom(-2)
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		k.position = Vector2(64, 14)
		k.add_child(tulisan(d["nama"], 20, UI.KAIN if buka else UI.SAMAR, true))
		var l := paragraf(d["arti"] if buka else "Terbuka di level %d" % int(d["level"]), 15)
		l.custom_minimum_size.x = (lb - 46) * 0.5 - 76
		k.add_child(l)
		b.add_child(k)
		b.pressed.connect(func() -> void:
			if Data.pasang_jurus(j):
				ulang()
			else:
				app.toast("Lepas satu jurus dulu" if buka and petak > 0 else "Terbuka di level %d" % maxi(int(d["level"]), Jenjang.PETAK[0])))
		g.add_child(b)
	_model(4, TEPI + lb, w - TEPI)

# ------------------------------------------------------------------ gocekan
## Gambar isyarat: stik (lingkaran dengan titik), geseran (panah), atau ketukan beruntun (titik).
class Isyarat extends Control:
	var jenis := "depan"
	func _draw() -> void:
		var c := size * 0.5
		match jenis:
			"depan", "samping", "belakang":
				draw_arc(c, 19.0, 0.0, TAU, 40, UI.KAIN, 3.0, true)
				draw_circle(c + {"depan": Vector2(12, 0), "samping": Vector2(0, -12), "belakang": Vector2(-12, 0)}[jenis], 9.0, UI.KAIN, true, -1.0, true)
			"dua", "tiga":
				var n := 2 if jenis == "dua" else 3
				for i in n:
					draw_circle(c + Vector2((i - (n - 1) * 0.5) * 17.0, 0), 6.5, UI.KAIN, true, -1.0, true)
			_:
				for a in ({"atas": [Vector2.UP], "bawah": [Vector2.DOWN], "geser": [Vector2.LEFT, Vector2.RIGHT]}[jenis] as Array):
					var s := Vector2(-a.y, a.x)
					var u: Vector2 = c + a * 20.0
					draw_line(c - (a * 16.0 if jenis != "geser" else Vector2.ZERO), u - a * 8.0, UI.KAIN, 6.0, true)
					draw_colored_polygon(PackedVector2Array([u, u - a * 14.0 + s * 11.0, u - a * 14.0 - s * 11.0]), UI.KAIN)

## Pilih isyaratnya di atas, lalu gocekannya. Pemain di kanan langsung memperagakannya.
func _tab_gocekan() -> void:
	var lb := minf(700.0, w * 0.56)
	var pilih: Dictionary = Gaya.sah(Data.tim.get("gocekan"))
	var v := panel(Rect2(TEPI, 150, lb, h - 150 - 24), "", {}, 10)
	var a := baris(6)
	for t in Gaya.TEMPAT:
		var b := _kotak_pilih(t == _isyarat, Vector2(0, 66), func() -> void:
			_isyarat = t
			ulang()
			app._mulai_contoh(pilih[t]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var i := Isyarat.new()
		i.jenis = t
		i.set_anchors_preset(Control.PRESET_FULL_RECT)
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(i)
		a.add_child(b)
	v.add_child(a)
	var gulir := ScrollContainer.new()
	gulir.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gulir.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gulir)
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 7)
	g.add_theme_constant_override("v_separation", 7)
	gulir.add_child(g)
	for id in Gaya.DAFTAR:
		var b := UI.button(String(Gaya.DAFTAR[id]["nama"]).get_slice(" (", 0), UI.KUNYIT if pilih[_isyarat] == id else Color.WHITE, Vector2(0, 50), 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(func() -> void:
			pilih[_isyarat] = id
			Data.tim["gocekan"] = pilih
			var y := gulir.scroll_vertical
			for q in g.get_children():
				(q as Button).add_theme_stylebox_override("normal", UI._tombol_sb(UI.KUNYIT if q == b else Color.WHITE, false))
			gulir.scroll_vertical = y
			app._mulai_contoh(id))
		g.add_child(b)
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2((TEPI + lb + w - TEPI) * 0.5, h - 64), minf(h - 210.0, 540.0), -14.0)
	pemain_di_sini()

# ------------------------------------------------------------------ taktik
func _tab_taktik() -> void:
	var pt := PapanTaktik.new()
	pt.isi = Taktik.sah(Data.tim.get("taktik"))
	pt.nama = (Data.tim["pemain"] as Array).map(func(x: Dictionary) -> String: return String(x["nama"]))
	pt.nomor = (Data.tim["pemain"] as Array).map(func(x: Dictionary) -> int: return int(x["nomor"]))
	pt.berubah.connect(func(isi_: Dictionary) -> void:
		Data.tim["taktik"] = isi_.duplicate()
		Data.simpan())
	taruh(pt, Vector2((w - pt.get_combined_minimum_size().x) * 0.5, 160))
