extends "res://scripts/layar/dasar.gd"
## Toko: jalur hadiah gratis, perlengkapan, dan misi harian. Koin saja.

const Toko = preload("res://scripts/toko.gd")
const Barang = preload("res://scripts/layar/barang.gd")
const Bola = preload("res://scripts/ball.gd")
const Rupa = preload("res://scripts/rupa.gd")
const TAB := ["Jalur hadiah", "Perlengkapan", "Misi harian"]

static var _kini := 0
static var _jenis := "bola"
static var _pilih := ""
static var _hal := -1
static var _kabar := ""

func isi() -> void:
	Toko.rapikan()
	kepala("Toko dan hadiah", "Semua dari bermain, cukup koin")
	tab(TAB, _kini, func(i: int) -> void:
		_kini = i
		_pilih = ""
		_hal = -1
		_kabar = ""
		ulang())
	match _kini:
		0: _jalur()
		1: _rak()
		2: _misi()
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["B", "Kembali"]])

## Pemain memakai barang yang sedang dilihat.
func _peraga(id: String, x: float) -> void:
	pemain_di_sini()
	var t := Data.tim_laga(Data.tim)
	var j := id.get_slice("/", 0)
	if j in Toko.DI_BADAN or j == "tas":
		t = Toko.busana(t, 4, {"alat%d" % Toko.nomor(id): 1} if j == "alat" else {j: Toko.nomor(id) + int(j == "sepatu")})
		if j != "tas":
			t["tampil"][4].erase("tas")
	app.pajang(0, t, 4, Vector2(x, h - 128), minf(h - 262.0 - (112.0 if _kini == 0 else 40.0) - (60.0 if _kini == 1 and _seragam(id) else 0.0), 440.0), 152.0 if j == "tas" else -10.0)
	app._bg_bola.material_override = Bola.bahan(Toko.nomor(id) if id.begins_with("bola/") else Toko.pakai("bola"))

# ------------------------------------------------------------------ jalur
func _jalur() -> void:
	var lk := 336.0
	var lb := w - TEPI * 2.0 - lk - 14.0
	var n: int = Toko.JALUR.size()
	var kini := Toko.tingkat()
	var siap := Toko.siap()
	var muat := 6
	if _hal < 0:
		_hal = clampi((int(siap[0]) if not siap.is_empty() else kini) - 1, 0, n - muat)
	var v := panel(Rect2(TEPI, 150, lb, 306), "", {}, 9)
	var a := baris(10)
	a.add_child(tulisan("JALUR HADIAH", 22, UI.KAIN, true))
	a.add_child(sela())
	a.add_child(tulisan("Tingkat %d" % kini, 18))
	a.add_child(tulisan("%d / %d XP" % [Toko.isi_tingkat(), Toko.PER_TINGKAT] if kini < n else "tamat", 18, UI.EMAS, true))
	v.add_child(a)
	v.add_child(batang(float(Toko.isi_tingkat()) / Toko.PER_TINGKAT, UI.KUNYIT, 12))
	var b := baris(8)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(b)
	b.add_child(_geser(-1, n - muat))
	for i in range(_hal, _hal + muat):
		b.add_child(_petak(i, kini))
	b.add_child(_geser(1, n - muat))
	if Toko.tamat():
		var u := UI.button("Mulai jalur baru", UI.KUNYIT, Vector2(0, 46), 19)
		u.pressed.connect(func() -> void:
			Toko.mulai_lagi()
			_hal = -1
			ulang())
		v.add_child(u)
	# paket
	var tl := tulisan("PAKET PILIHAN", 20, UI.KAIN, true)
	taruh(tl, Vector2(TEPI + 4, 466))
	var lp := (lb - 14.0) * 0.5
	for i in Toko.PAKET.size():
		_paket(i, Rect2(TEPI + i * (lp + 14.0), 500, lp, h - 500 - 24))
	# kanan: hadiah berikutnya
	var x := w - TEPI - lk
	panel(Rect2(x, 150, lk, h - 150 - 24))
	var tuju: int = int(siap[0]) if not siap.is_empty() else mini(kini, n - 1)
	var hadiah = Toko.JALUR[tuju]
	_peraga(hadiah if hadiah is String else "", x + lk * 0.5)
	var g := Barang.new(hadiah)
	taruh(g, Vector2(x + 14, 164), Vector2(84, 84))
	var nm := tulisan("Tingkat %d" % (tuju + 1), 16, UI.SAMAR)
	taruh(nm, Vector2(x + 108, 176))
	var nn := tulisan(_nama_hadiah(hadiah), 21, UI.KAIN, true)
	taruh(nn, Vector2(x + 108, 198))
	pas(nn, lk - 122)
	if _kabar != "":
		var kb := tulisan(_kabar, 18, UI.EMAS)
		kb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		taruh(kb, Vector2(x, h - 128), Vector2(lk, 26))
	var ut := utama("Ambil" if not siap.is_empty() else "%d XP lagi" % (Toko.PER_TINGKAT - Toko.isi_tingkat()), "", func() -> void: _ambil(tuju), Rect2(x + 14, h - 100, lk - 28, 62))
	ut.disabled = siap.is_empty()
	ut.modulate.a = 1.0 if not siap.is_empty() else 0.55

func _ambil(i: int) -> void:
	_kabar = Toko.ambil(i)
	if _kabar != "":
		Suara.main("naik", 0.8)
	_hal = -1
	ulang()

static func _nama_hadiah(x) -> String:
	return "%d koin" % x if x is int else (("%s %s" % [Toko.NAMA[String(x).get_slice("/", 0)].get_slice(" ", 0), Toko.nama(x)]) if not String(x).begins_with("mampu/") else Toko.nama(x))

func _geser(s: int, maks: int) -> Button:
	var b := UI.button("<" if s < 0 else ">", Color.WHITE, Vector2(44, 0), 22)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.disabled = (_hal <= 0 and s < 0) or (_hal >= maks and s > 0)
	b.modulate.a = 0.4 if b.disabled else 1.0
	b.pressed.connect(func() -> void:
		_hal = clampi(_hal + s * 5, 0, maks)
		ulang())
	return b

func _petak(i: int, kini: int) -> Button:
	var buka := i < kini
	var sudah := Toko.sudah(i)
	var b := UI.button("", UI.KUNYIT if buka and not sudah else Color.WHITE, Vector2.ZERO)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var v := kolom(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	var t := tulisan("Tingkat %d" % (i + 1), 15, UI.SAMAR)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var g := Barang.new(Toko.JALUR[i])
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.custom_minimum_size.y = 70
	g.modulate.a = 0.45 if sudah or not buka else 1.0
	v.add_child(g)
	var n := paragraf(_nama_hadiah(Toko.JALUR[i]), 15, UI.KAIN)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.custom_minimum_size.y = 40
	v.add_child(n)
	var s := tulisan("Sudah" if sudah else ("AMBIL" if buka else ""), 15, UI.DAUN if sudah else UI.EMAS, true)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not buka:
		var k: Control = UI.icon("kunci", 20, UI.SAMAR)
		k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(k)
	else:
		v.add_child(s)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in v.find_children("*", "Control", true, false):
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	if buka and not sudah:
		b.pressed.connect(func() -> void: _ambil(i))
	return b

func _paket(i: int, r: Rect2) -> void:
	var p: Array = Toko.PAKET[i]
	var hg := Toko.harga_paket(i)
	var b := UI.button("", UI.KUNYIT if i == 0 else UI.CABAI, r.size)
	taruh(b, r.position, r.size)
	var n := tulisan(p[0], 23, UI.KAIN, true)
	n.position = Vector2(18, 14)
	b.add_child(n)
	var k: Control
	if hg <= 0:
		k = tulisan("Sudah punya", 17, UI.DAUN)
	else:
		k = UI.coin_row(hg, 24, UI.EMAS if Data.koin >= hg else UI.SAMAR)
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(k)
	k.position = Vector2(18, 50)
	var u := minf(r.size.y - 30.0, 124.0)
	var m: int = p[1].size()
	for j in m:
		var g := Barang.new(p[1][j])
		g.size = Vector2(u, u) * (0.92 if m > 3 else 1.0)
		g.position = Vector2(r.size.x - (36 if m > 3 else 16) - (m - j) * u * (0.78 if m > 3 else 0.96), (r.size.y - g.size.y) * 0.5)
		b.add_child(g)
	b.pressed.connect(func() -> void:
		if hg <= 0:
			return
		if Data.koin < hg:
			app.toast("Koin kurang %d" % (hg - Data.koin))
			return
		tanya("Beli %s?" % p[0], "%s. Harganya %d koin." % [", ".join((p[1] as Array).map(_nama_hadiah)), hg], "Beli", func() -> void:
			if Toko.beli_paket(i):
				Suara.main("koin", 0.8)
			ulang()))

# ------------------------------------------------------------------ perlengkapan
func _seragam(id: String) -> bool:
	return id.get_slice("/", 0) in ["baju", "celana", "kaus"] and Toko.nomor(id) > 0 and Toko.punya(id)

func _rak() -> void:
	var lk := 336.0
	var lj := 168.0
	var lb := w - TEPI * 2.0 - lk - lj - 28.0
	var d: Array = Toko.BARANG[_jenis]
	if not _pilih.begins_with(_jenis + "/"):
		_pilih = "%s/%d" % [_jenis, 0 if _jenis == "alat" else maxi(0, Toko.pakai(_jenis) - int(_jenis == "sepatu"))]
	var a := kolom(6)
	for j: String in Toko.RAK + ["jejak", "gol"]:
		var b := UI.button("", UI.KUNYIT if j == _jenis else Color.WHITE, Vector2(lj, 0), 18)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var br := baris(10)
		br.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		br.offset_left = 14
		br.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ik := UI.icon(Toko.IKON[j], 24, UI.KAIN)
		ik.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ik.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		br.add_child(ik)
		var tx := tulisan(Toko.NAMA[j], 17)
		tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		br.add_child(tx)
		b.add_child(br)
		b.pressed.connect(func() -> void:
			_jenis = j
			_pilih = ""
			ulang())
		a.add_child(b)
	taruh(a, Vector2(TEPI, 150), Vector2(lj, h - 150 - 24))
	var g := GridContainer.new()
	g.columns = 4 if d.size() > 6 and _jenis != "sepatu" else 3 if d.size() not in [4, 40] else 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var turun := 254.0 if _jenis == "sepatu" else 0.0
	taruh(g, Vector2(TEPI + lj + 14.0, 150 + turun), Vector2(lb, h - 150 - 24 - turun))
	var dis := Toko.diskon()
	var isi_rak: Array = range(d.size())
	if _jenis == "sepatu":      # sepuluh bentuk dalam satu baris, empat warnanya di bawah
		isi_rak = Toko.sebentuk(Toko.nomor(_pilih))
		var lx := (lb - 8.0 * 4) / 5.0
		for i in 10:
			var n: int = Toko.wakil_bentuk()[i]
			var kini := n in isi_rak
			var b := UI.button("", UI.KUNYIT if kini else Color.WHITE, Vector2.ZERO)
			var gb := Barang.new(_pilih if kini else "sepatu/%d" % n)
			gb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
			gb.offset_bottom = -26
			b.add_child(gb)
			var tn := tulisan(Rupa.BENTUK_SEPATU[i], 15, UI.KAIN if kini else UI.SAMAR)
			tn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			tn.offset_top = -28
			tn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(tn)
			b.pressed.connect(func() -> void:
				_pilih = "sepatu/%d" % n
				ulang())
			taruh(b, Vector2(TEPI + lj + 14.0 + (lx + 8.0) * (i % 5), 150 + 122.0 * (i / 5)), Vector2(lx, 114))
	for i in isi_rak:
		g.add_child(_kotak("%s/%d" % [_jenis, i], dis))
	var x := w - TEPI - lk
	panel(Rect2(x, 150, lk, h - 150 - 24))
	_peraga(_pilih, x + lk * 0.5)
	var nm := tulisan(Toko.nama(_pilih), 25, UI.KAIN, true)
	taruh(nm, Vector2(x + 18, 164))
	var ada := Toko.punya(_pilih)
	var terpasang := ada and Toko.terpasang(_pilih)
	var lepas := terpasang and _jenis == "alat"
	var hg := Toko.harga(_pilih) if not ada else 0
	if not ada:
		var k: Control = UI.coin_row(hg, 22, UI.EMAS if Data.koin >= hg else UI.SAMAR)
		taruh(k, Vector2(x + 18, 200))
	elif _jenis == "sepatu":
		taruh(tulisan("Ada juga di Ubah penampilan", 16, UI.SAMAR), Vector2(x + 18, 200))
	elif _jenis in Toko.DI_BADAN or _jenis == "tas":
		taruh(tulisan("Dipakai di Jelajah" if _jenis != "sarung" else "Dipakai kiper dan di Jelajah", 16, UI.SAMAR), Vector2(x + 18, 200))
	var bisa := lepas or not terpasang and (ada or Data.koin >= hg)
	var u := utama("Lepas" if lepas else "Terpasang" if terpasang else (("Pakai semua" if _jenis == "sepatu" else "Pakai") if ada else ("Beli" if Data.koin >= hg else "Kurang %d" % (hg - Data.koin))), "", func() -> void:
		if lepas:
			Toko.copot(_pilih)
		elif ada:
			Toko.pasang(_pilih)
		elif Toko.beli(_pilih):
			Suara.main("koin", 0.8)
		ulang(), Rect2(x + 14, h - 100, lk - 28, 62))
	u.disabled = not bisa
	u.modulate.a = 1.0 if bisa else 0.55
	if _seragam(_pilih):
		var st := UI.button("Jadikan seragam tim", Color.WHITE, Vector2(lk - 28, 52), 19)
		st.pressed.connect(func() -> void:
			Toko.jadi_seragam({_jenis: Toko.nomor(_pilih)})
			Suara.main("naik", 0.6)
			app.toast("Seragam timmu sudah diganti")
			ulang())
		taruh(st, Vector2(x + 14, h - 160), Vector2(lk - 28, 52))
	if _pilih == "bola/%d" % Toko.PANDA:
		var ket := paragraf("Menggelinding meninggalkan cap kaki panda di lantai.", 16, UI.SAMAR)
		taruh(ket, Vector2(x + 18, 232), Vector2(lk - 36, 48))
		var cap := UI.button("Cap jejak: %s" % ("Nyala" if Settings.cap_panda else "Mati"), UI.KUNYIT if Settings.cap_panda else Color.WHITE, Vector2(lk - 28, 52), 19)
		cap.pressed.connect(func() -> void:
			Settings.cap_panda = not Settings.cap_panda
			Settings.save_settings()
			ulang())
		taruh(cap, Vector2(x + 14, h - 172), Vector2(lk - 28, 52))

func _kotak(id: String, dis: String) -> Button:
	var ada := Toko.punya(id)
	var b := UI.button("", UI.KUNYIT if id == _pilih else Color.WHITE, Vector2.ZERO)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := kolom(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	var g := Barang.new(id)
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(g)
	var n := tulisan(Toko.nama(id), 18)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	if ada:
		var kini := Toko.terpasang(id)
		var s := tulisan("Terpasang" if kini else "Punya", 15, UI.DAUN if kini else UI.SAMAR)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
	else:
		var k: Control = UI.coin_row(Toko.harga(id), 18)
		k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(k)
	if id == dis:
		var p := tulisan("-30% HARI INI", 14, UI.EMAS, true)
		p.position = Vector2(12, 8)
		b.add_child(p)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in v.find_children("*", "Control", true, false):
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	b.pressed.connect(func() -> void:
		_pilih = id
		ulang())
	return b

# ------------------------------------------------------------------ misi
func _misi() -> void:
	Data.segarkan_misi()
	var lb := minf(720.0, w * 0.58)
	pemain_di_sini()
	app.pajang(0, Data.tim_laga(Data.tim), 4, Vector2((TEPI + lb + w) * 0.5, h - 56), minf(h - 200.0, 540.0), -14.0)
	var daftar: Array = Data.misi.get("daftar", [])
	var tg := (h - 150.0 - 24.0 - 40.0 - 24.0) / 3.0
	for i in daftar.size():
		var m: Dictionary = daftar[i]
		var beres := int(m["progres"]) >= int(m["target"])
		var v := panel(Rect2(TEPI, 150 + i * (tg + 12.0), lb, tg), "", {"tepi": UI.KUNYIT} if beres and not m["diambil"] else {}, 10)
		var a := baris(14)
		a.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var l := paragraf(m["teks"], 21, UI.SAMAR if m["diambil"] else UI.KAIN)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		a.add_child(l)
		if m["diambil"]:
			var s := tulisan("Selesai", 19, UI.DAUN)
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			a.add_child(s)
		elif beres:
			var b := UI.button("Ambil %d" % int(m["hadiah"]), UI.KUNYIT, Vector2(160, 56), 20)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.pressed.connect(func() -> void:
				app.toast("Dapat %d koin" % Data.ambil_misi(i))
				ulang())
			a.add_child(b)
		else:
			var k: Control = UI.coin_row(int(m["hadiah"]), 22)
			k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			a.add_child(k)
		v.add_child(a)
		var c := baris(12)
		var bt := batang(float(m["progres"]) / maxf(1.0, float(m["target"])), UI.DAUN if beres else UI.KUNYIT, 10)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.add_child(bt)
		c.add_child(tulisan("%d/%d" % [int(m["progres"]), int(m["target"])], 18, UI.SAMAR))
		v.add_child(c)
	# Misi online dan Kotak hadiah pintunya di kelompok Toko beranda.
	taruh(tulisan("Misi baru setiap hari", 17, UI.SAMAR), Vector2(TEPI + 4, h - 24 - 30))
