extends "res://scripts/layar/tim.gd"
## Onboarding pemain baru: 1 buat tim, 2 buat pemain, 3 selesai.
## Sesudah selesai langsung beranda dan tidak ditanya lagi tiap buka.
## Pemain lama yang tim dan pemainnya sudah ada tidak diarahkan ke sini
## (Data.awal_selesai, lihat data.gd).

const L = preload("res://scripts/legenda.gd")
const Rupa = preload("res://scripts/rupa.gd")

static var _langkah := 0
static var _tim := {}
static var _pemain := {}
static var _pemilik_draf := ""      # username pemilik draf; ganti akun membuang draf akun lama

static func _siapkan_draf() -> void:
	if _pemilik_draf != Online.username:
		_pemilik_draf = Online.username
		_tim = {}
		_pemain = {}
		_langkah = 0
	if _tim.is_empty():
		_tim = Data.tim.duplicate(true)
		if String(_tim.get("nama", "")) == "Kampung Merah":
			_tim["nama"] = ""
	if _pemain.is_empty():
		_pemain = L.calon(4)
		_pemain["nama"] = ""
		_pemain["nomor"] = 10
		_pemain["bawaan"] = {"kaki": 0}
		_pemain["tampil"] = {"muka": 4, "kulit": 4, "rambut": 1, "warna_rambut": 1, "jambang": 0}

## Tim pratinjau: draf tim dengan draf pemain di posisinya.
static func _tim_pratinjau() -> Dictionary:
	_siapkan_draf()
	var t: Dictionary = _tim.duplicate(true)
	if String(t.get("nama", "")).strip_edges() == "":
		t["nama"] = "Tim Kamu"
		t["kode"] = "TIM"
	var d: Array = t.get("pemain", [])
	while d.size() < 5:
		d.append({"nama": "Pemain", "nomor": d.size() + 1})
	var p: Dictionary = _pemain.duplicate(true)
	if String(p.get("nama", "")).strip_edges() == "":
		p["nama"] = "Kamu"
	d[clampi(int(p.get("posisi", 4)), 1, 4)] = p
	t["pemain"] = d
	return Skuad.lengkap(t)

## Selesaikan onboarding: tim jadi Tim saya, pemain masuk skuad tim itu
## dan karier pemainnya mulai di Liga Gang. true bila tersimpan.
static func selesaikan() -> bool:
	_siapkan_draf()
	var nama_tim := String(_tim.get("nama", "")).strip_edges()
	var nama_pemain := String(_pemain.get("nama", "")).strip_edges()
	if nama_tim == "" or nama_pemain == "" or Data.nama_ditolak(nama_tim) or Data.nama_ditolak(nama_pemain):
		return false
	for k in ["nama", "kode", "jersey", "celana", "kaos", "kiper", "logo_bentuk", "logo_isi", "logo_warna", "motif"]:
		if _tim.has(k):
			Data.tim[k] = _tim[k]
	Data.tim["nama"] = nama_tim
	Data.tim["kode"] = Data.kode_dari(nama_tim)
	Skuad.lengkap(Data.tim)
	var pos := clampi(int(_pemain.get("posisi", 4)), 1, 4)
	var klub := absi(hash(nama_tim.to_lower())) % 8
	if not L.ada():
		L.baru(_pemain.duplicate(true), klub)
	# Pemain yang sama berdiri di Tim saya pada posisinya, nomornya unik.
	var aku: Dictionary = L.aku()
	var d: Array = Data.tim["pemain"]
	for i in d.size():
		if i != pos and int(d[i].get("nomor", 0)) == int(aku.get("nomor", 10)):
			d[i]["nomor"] = 30 + int(d[i]["nomor"]) % 60
	d[pos] = aku
	Data.awal_selesai = true
	Data.simpan()
	_tim = {}
	_pemain = {}
	_langkah = 0
	return true

func isi() -> void:
	_siapkan_draf()
	_kepala_mulai()
	match _langkah:
		0: _langkah_tim()
		1: _langkah_pemain()
		_: _langkah_selesai()
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])

func _kepala_mulai() -> void:
	var b := IconButton.new()
	b.kind = "kembali"
	b.bg = UI.KAIN
	b.pressed.connect(func() -> void: app._mundur())
	taruh(b, Vector2(TEPI, 22), Vector2(58, 58))
	taruh(tulisan("BUAT TIM DAN PEMAINMU", 33, UI.KAIN, true), Vector2(TEPI + 74, 18))
	taruh(tulisan("Sekali saja di awal, sesudah ini langsung main", 18, UI.SAMAR), Vector2(TEPI + 75, 56))
	var nama := ["Tim", "Pemain", "Siap"]
	var x := w - TEPI - 3 * 150.0 - 16.0
	for i in 3:
		var kini: bool = i == _langkah
		var sudah: bool = i < _langkah
		var warna := UI.KUNYIT if kini else UI.DAUN if sudah else UI.GARIS
		var pil := PanelContainer.new()
		pil.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
			"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": Color(warna, 0.9 if kini or sudah else 0.4),
			"tebal": 2.0 if kini else 1.0, "pijar": 5.0 if kini else 0.0,
			"atas": Color(warna.darkened(0.62), 0.94) if kini or sudah else Color(0.05, 0.09, 0.14, 0.88),
			"bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(10, 7))
		pil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		taruh(pil, Vector2(x + i * 158.0, 24), Vector2(150, 52))
		var pb := baris(9)
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pil.add_child(pb)
		var lingkaran := Panel.new()
		var ls := StyleBoxFlat.new()
		ls.bg_color = Color(warna, 0.95 if kini or sudah else 0.45)
		ls.set_corner_radius_all(17)
		lingkaran.add_theme_stylebox_override("panel", ls)
		lingkaran.custom_minimum_size = Vector2(34, 34)
		lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if sudah:
			var ic := UI.icon("cek", 22, Color("10222e"))
			ic.size = Vector2(22, 22)
			ic.position = Vector2(6, 6)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lingkaran.add_child(ic)
		else:
			var no := tulisan(str(i + 1), 19, Color("10222e") if kini else UI.SAMAR, true)
			no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			no.position = Vector2(0, 5)
			no.size = Vector2(34, 24)
			no.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lingkaran.add_child(no)
		pb.add_child(lingkaran)
		var lb := tulisan(nama[i], 20, UI.KAIN if kini or sudah else UI.SAMAR, true)
		lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.add_child(lb)

func _tombol_bawah(teks: String, sub: String, tekan: Callable) -> void:
	if _langkah > 0:
		var kembali := UI.button("Kembali", Color.WHITE, Vector2(210, 76), 21)
		kembali.pressed.connect(func() -> void:
			_langkah -= 1
			ulang())
		taruh(kembali, Vector2(TEPI, h - 98), Vector2(210, 76))
	utama(teks, sub, tekan, Rect2(w - TEPI - 360, h - 98, 360, 76))

func _warna_baris(v: Node, kunci: String) -> void:
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 7)
	g.add_theme_constant_override("v_separation", 7)
	for i in Data.PALETTE_FREE:
		var hex: String = Data.PALETTE[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = "%s %s" % ["Warna seragam" if kunci == "jersey" else "Warna tepi logo", ["merah", "biru", "kuning", "hijau", "putih", "hitam", "jingga", "ungu", "toska", "merah muda"][i]]
		b.focus_mode = Control.FOCUS_NONE
		b.add_to_group("pilihan")
		var s := StyleBoxFlat.new()
		s.bg_color = Color(hex)
		s.set_corner_radius_all(23)
		s.border_color = UI.KUNYIT if String(_tim.get(kunci, "")) == hex else Color(1, 1, 1, 0.25)
		s.set_border_width_all(4 if String(_tim.get(kunci, "")) == hex else 1)
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, s)
		b.pressed.connect(func() -> void:
			_tim[kunci] = hex
			if kunci == "jersey":
				_tim["kaos"] = hex
			ulang())
		g.add_child(b)
	v.add_child(g)

func _langkah_tim() -> void:
	var v := panel(Rect2(TEPI, 116, 500, h - 116 - 118), "1. Buat tim", {"tepi": Color(UI.KUNYIT, 0.55), "tebal": 1.5}, 10)
	_anak(v, "Nama tim")
	v.add_child(_isian(String(_tim.get("nama", "")), 20, func(x: String) -> void:
		_tim["nama"] = x.strip_edges()
		_tim["kode"] = Data.kode_dari(x.strip_edges()) if x.strip_edges() != "" else "TIM", 25))
	_anak(v, "Bentuk logo")
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 7)
	g.add_theme_constant_override("v_separation", 7)
	for i in 6:
		var d := Data.tim_laga(_tim_pratinjau())
		d["logo_bentuk"] = i
		d["kode"] = ""
		d["logo_isi"] = 0
		var b := _kotak_pilih(int(_tim.get("logo_bentuk", 0)) == i, Vector2(70, 62), func() -> void:
			_tim["logo_bentuk"] = i
			ulang())
		b.tooltip_text = "Bentuk logo " + ["perisai", "bulat", "bintang", "ketupat", "segi enam", "panji"][i]
		var lg: Control = app._logo(d, 48)
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lg.size = Vector2(48, 48)
		lg.position = Vector2(11, 7)
		b.add_child(lg)
		g.add_child(b)
	v.add_child(g)
	_anak(v, "Gambar logo")
	var g2 := GridContainer.new()
	g2.columns = 9
	g2.add_theme_constant_override("h_separation", 6)
	g2.add_theme_constant_override("v_separation", 6)
	for i in 9:
		var d2 := Data.tim_laga(_tim_pratinjau())
		d2["logo_isi"] = i
		var b2 := _kotak_pilih(int(_tim.get("logo_isi", 0)) == i, Vector2(48, 54), func() -> void:
			_tim["logo_isi"] = i
			ulang())
		b2.tooltip_text = "Gambar logo " + ["kode", "bola", "petir", "api", "mahkota", "gunung", "ombak", "cakar", "sayap"][i]
		var lg2: Control = app._logo(d2, 38)
		lg2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lg2.size = Vector2(38, 38)
		lg2.position = Vector2(4, 8)
		b2.add_child(lg2)
		g2.add_child(b2)
	v.add_child(g2)
	_anak(v, "Warna seragam")
	_warna_baris(v, "jersey")
	_anak(v, "Warna tepi logo")
	_warna_baris(v, "logo_warna")
	_pratinjau()
	_tombol_bawah("Lanjut buat pemain", "Langkah 2 dari 3", func() -> void:
		var nama := String(_tim.get("nama", "")).strip_edges()
		if nama == "":
			app.toast("Isi nama timmu dulu")
			return
		if Data.nama_ditolak(nama):
			app.toast("Nama tim itu tidak boleh dipakai, pilih nama lain")
			return
		_langkah = 1
		ulang())

func _pratinjau() -> void:
	var t := _tim_pratinjau()
	var q := panel(Rect2(w - TEPI - 330, 116, 330, 250), "Tim kamu", {}, 8)
	var tengah := CenterContainer.new()
	tengah.add_child(app._logo(Data.tim_laga(t), 150))
	q.add_child(tengah)
	var n := tulisan(String(t["nama"]).to_upper(), 25, UI.KAIN, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_child(n)
	var peran := tulisan("%s, nomor %d" % [Skuad.PERAN[clampi(int(_pemain.get("posisi", 4)), 1, 4)],
		int(_pemain.get("nomor", 10))], 17, UI.SAMAR)
	peran.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_child(peran)
	pemain_di_sini()
	var kiri := TEPI + 500.0
	var kanan := w - TEPI - 330.0
	app.pajang(0, Data.tim_laga(t), clampi(int(_pemain.get("posisi", 4)), 1, 4),
		Vector2((kiri + kanan) * 0.5, h - 64.0), minf(h - 210.0, 560.0), 0.0, "g/pinggang", false)

func _langkah_pemain() -> void:
	var v := panel(Rect2(TEPI, 116, 500, h - 116 - 118), "2. Buat pemain", {"tepi": Color(UI.KUNYIT, 0.55), "tebal": 1.5}, 4)
	_anak(v, "Nama pemain")
	v.add_child(_isian(String(_pemain.get("nama", "")), 14, func(x: String) -> void:
		_pemain["nama"] = x.strip_edges(), 25))
	_anak(v, "Posisi: " + L.POSISI_ARTI[int(_pemain["posisi"])])
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for r in [4, 1, 2, 3]:
		var b := UI.button(Skuad.PERAN[r], UI.KUNYIT if r == int(_pemain["posisi"]) else Color.WHITE, Vector2(0, 48), 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_pemain["posisi"] = r
			_pemain["mampu"] = L.calon(r)["mampu"]
			ulang())
		g.add_child(b)
	v.add_child(g)
	_anak(v, "Nomor punggung")
	var a := baris(8)
	for s in [-1, 0, 1]:
		if s == 0:
			var n := tulisan(str(int(_pemain["nomor"])), 38, UI.KUNYIT, true)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			a.add_child(n)
			continue
		var b := UI.button("-" if s < 0 else "+", Color.WHITE, Vector2(82, 48), 27)
		b.pressed.connect(func() -> void:
			_pemain["nomor"] = wrapi(int(_pemain["nomor"]) + s, 1, 100)
			ulang())
		a.add_child(b)
	v.add_child(a)
	_anak(v, "Penampilan: wajah, kulit, rambut")
	var tampil: Dictionary = _pemain["tampil"]
	v.add_child(_deret(["Wajah 1", "Wajah 2", "Wajah 3", "Wajah 4", "Wajah 5"],
		clampi(int(tampil.get("muka", 4)), 0, 4), func(i: int) -> void:
			tampil["muka"] = i
			ulang(), 44))
	var kulit := GridContainer.new()
	kulit.columns = 8
	kulit.add_theme_constant_override("h_separation", 7)
	for i in Rupa.KULIT_NADA.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(50, 44)
		b.tooltip_text = "Warna kulit %d" % (i + 1)
		b.focus_mode = Control.FOCUS_NONE
		b.add_to_group("pilihan")
		var s := StyleBoxFlat.new()
		s.bg_color = Color("e9b896").lerp(Color("4a2d20"), Rupa.KULIT_NADA[i])
		s.set_corner_radius_all(22)
		s.border_color = UI.KUNYIT if int(tampil.get("kulit", 4)) == i else Color(1, 1, 1, 0.25)
		s.set_border_width_all(4 if int(tampil.get("kulit", 4)) == i else 1)
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, s)
		b.pressed.connect(func() -> void:
			tampil["kulit"] = i
			ulang())
		kulit.add_child(b)
	v.add_child(kulit)
	v.add_child(_deret(Rupa.NAMA_RAMBUT.slice(0, 5), clampi(int(tampil.get("rambut", 1)), 0, 4),
		func(i: int) -> void:
			tampil["rambut"] = i
			ulang(), 44))
	_pratinjau()
	_tombol_bawah("Lanjut", "Langkah 3 dari 3", func() -> void:
		var nama := String(_pemain.get("nama", "")).strip_edges()
		if nama == "":
			app.toast("Isi nama pemainmu dulu")
			return
		if Data.nama_ditolak(nama):
			app.toast("Nama pemain itu tidak boleh dipakai, pilih nama lain")
			return
		_langkah = 2
		ulang())

func _langkah_selesai() -> void:
	var t := _tim_pratinjau()
	var v := panel(Rect2(TEPI, 116, 500, h - 116 - 118), "3. Selesai", {"tepi": Color(UI.DAUN, 0.65), "tebal": 1.5}, 8)
	var tengah := CenterContainer.new()
	tengah.add_child(app._logo(Data.tim_laga(t), 86))
	v.add_child(tengah)
	var n := tulisan(String(t["nama"]).to_upper(), 32, UI.KAIN, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var p := tulisan("%s, %s, nomor %d" % [String(_pemain.get("nama", "Kamu")),
		Skuad.PERAN[clampi(int(_pemain.get("posisi", 4)), 1, 4)], int(_pemain.get("nomor", 10))],
		23, UI.KUNYIT, true)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(p)
	v.add_child(paragraf("Tim dan pemainmu sudah jadi. Sesudah ini kamu langsung ke beranda dan tidak ditanya lagi.", 18))
	for it in [["baju", UI.DAUN, "Tim saya", String(t["nama"])],
			["akun", UI.KUNYIT, "Pemainmu", "%s, %s, nomor %d" % [String(_pemain.get("nama", "Kamu")),
				Skuad.PERAN[clampi(int(_pemain.get("posisi", 4)), 1, 4)], int(_pemain.get("nomor", 10))]],
			["piala", UI.EMAS, "Karier", "Mulai di Liga Gang"],
			["bola", Color("ff5f9e"), "Berikutnya", "Langsung main dari beranda"]]:
		var b := baris(12)
		var lingkaran := Panel.new()
		var ls := StyleBoxFlat.new()
		ls.bg_color = Color(it[1], 0.95)
		ls.set_corner_radius_all(22)
		lingkaran.add_theme_stylebox_override("panel", ls)
		lingkaran.custom_minimum_size = Vector2(40, 40)
		var ic := UI.icon(String(it[0]), 27, Color("10222e"))
		ic.size = Vector2(27, 27)
		ic.position = Vector2(6.5, 6.5)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lingkaran.add_child(ic)
		b.add_child(lingkaran)
		var teks := kolom(0)
		teks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		teks.add_child(tulisan(String(it[2]), 15, UI.SAMAR, true))
		teks.add_child(tulisan(String(it[3]), 20, UI.KAIN, true))
		b.add_child(teks)
		v.add_child(b)
	pemain_di_sini()
	app.pajang(0, Data.tim_laga(t), clampi(int(_pemain.get("posisi", 4)), 1, 4),
		Vector2(w - TEPI - 330.0, h - 110.0), minf(h - 260.0, 500.0), 0.0, "g/pinggang", false)
	_tombol_bawah("Mulai main", "Ke beranda", func() -> void:
		if not selesaikan():
			app.toast("Nama tim atau pemain belum boleh dipakai")
			_langkah = 0
			ulang()
			return
		if Online.sudah_masuk():
			Online.unggah_sekarang()
		app.show_screen("beranda")
		app.toast("Tim dan pemainmu sudah jadi. Selamat main!"))
