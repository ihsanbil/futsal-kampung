extends "res://scripts/layar/dasar.gd"
## Pusat online: pengumuman dari panel web, riwayat laga, kotak hadiah,
## misi harian online, turnamen terjadwal, profil pemain, event, gacha.
## Tampilan mengikuti kartu kelompok beranda: grid kartu berikon lingkaran
## besar berwarna beda di atas latar stadion, tanpa panel balok raksasa.
## Tab pil delapan muat selebar layar di 1280 maupun ukuran HP.

const Bahasa = preload("res://scripts/bahasa.gd")
const TAB := ["Pengumuman", "Riwayat", "Kotak hadiah", "Misi online", "Turnamen online", "Profil", "Event", "Gacha"]
const TAB_PENDEK := ["Pengumuman", "Riwayat", "Hadiah", "Misi", "Turnamen", "Profil", "Event", "Gacha"]
const TAB_IKON := ["lonceng", "riwayat", "hadiah", "bintang", "piala", "akun", "kalender", "gacha"]
const WARNA := [Color("35d98a"), Color("2fd6ff"), Color("ff6a2b"), Color("b478ff"),
	Color("ff5f9e"), Color("2b8fe0"), Color("ffc545"), Color("2ee6c8")]
static var _kini := 0
static var profil_nama := ""
var _isi: VBoxContainer
var _data := {}
var _kartu_semua: Array = []
var _skor_lapor := {}      # "id:ronde:lawan" -> [skor saya, skor lawan] yang sedang diisi
static var _aksi_sibuk := false    # satu aksi server sekali jalan: ketuk ganda tidak menggandakan klaim atau gacha

func _mulai_aksi() -> bool:
	if _aksi_sibuk:
		return false
	_aksi_sibuk = true
	return true

func isi() -> void:
	var gelap := ColorRect.new()
	gelap.color = Color(0.01, 0.03, 0.06, 0.38)
	gelap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(gelap, Vector2.ZERO, Vector2(w, h))
	kepala(Bahasa.t(TAB[_kini]), "Dari HAQ Studio, untuk pemain online", null,
		String(app._pusat.get("asal", "beranda")))
	_tab_pusat()
	var gl := ScrollContainer.new()
	gl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var sb := gl.get_v_scroll_bar()
	sb.add_theme_stylebox_override("scroll", UI.style(Color(0, 0, 0, 0), 4, 0))
	sb.add_theme_stylebox_override("grabber", UI.style(Color(UI.KUNYIT, 0.5), 4, 0))
	sb.add_theme_stylebox_override("grabber_highlight", UI.style(Color(UI.KUNYIT, 0.8), 4, 0))
	taruh(gl, Vector2(TEPI, 164), Vector2(w - TEPI * 2.0, h - 188))
	_isi = kolom(14)
	_isi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_isi.custom_minimum_size.y = h - 196.0
	_isi.alignment = BoxContainer.ALIGNMENT_BEGIN
	gl.add_child(_isi)
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])
	_kartu_semua = []
	if bool(app._pusat.get("contoh", false)):
		_data = app._pusat.get("data", {})
		_gambar()
	elif _kini == 0:
		_kosong("lonceng", "Memuat pengumuman", "Mengambil kabar terbaru dari haqstudio.my.id...")
		_muncul()
		_muat_pengumuman()
	elif not Online.sudah_masuk():
		_kosong("akun", "Masuk Mode Online dulu", "Menu ini memakai akunmu supaya riwayat, hadiah, dan misimu ikut tersimpan.")
		_muncul()
	else:
		_kosong(TAB_IKON[_kini], "Memuat " + TAB[_kini].to_lower(), "Sebentar, mengambil data akunmu...")
		_muncul()
		_muat()

## Delapan tab pil selebar layar: lebar dibagi rata, ikon dan label
## pendek selalu muat, warna tiap bagian beda seperti kartu beranda.
func _tab_pusat() -> void:
	_tab = [TAB.size(), _kini, func(i: int) -> void:
		_kini = i
		ulang()]
	var b := baris(8)
	taruh(b, Vector2(TEPI, 94), Vector2(w - TEPI * 2.0, 54))
	for i in TAB.size():
		var c: Color = WARNA[i]
		var aktif := i == _kini
		var t := Button.new()
		t.focus_mode = Control.FOCUS_NONE
		t.add_to_group("pilihan")
		t.tooltip_text = TAB[i]
		t.custom_minimum_size = Vector2(0, 54)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			var g = Kaca.buat({"miring": 8.0, "sudut": [10.0, 10.0, 10.0, 10.0],
				"tepi": Color(c, 0.95) if aktif else Color(UI.GARIS, 0.4),
				"tebal": 2.0 if aktif else 1.5, "pijar": 5.0 if aktif else 0.0,
				"atas": Color(c.darkened(0.55), 0.95) if aktif else Color(0.03, 0.07, 0.12, 0.72),
				"bawah": Color(0.02, 0.05, 0.09, 0.95) if aktif else Color(0.02, 0.05, 0.09, 0.72)})
			if k == "hover" and not aktif:
				g.atas = Color(c.darkened(0.72), 0.9)
				g.tepi = Color(c, 0.7)
			t.add_theme_stylebox_override(k, g)
		var dalam := baris(7)
		dalam.alignment = BoxContainer.ALIGNMENT_CENTER
		dalam.set_anchors_preset(Control.PRESET_FULL_RECT)
		dalam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := UI.icon(TAB_IKON[i], 27, c if aktif else Color(c, 0.75))
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dalam.add_child(ic)
		var lb := tulisan(TAB_PENDEK[i].to_upper(), 18 if w >= 1150.0 else 16,
			UI.KAIN if aktif else UI.SAMAR, true)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dalam.add_child(lb)
		t.add_child(dalam)
		t.pressed.connect(func() -> void:
			Suara.main("klik", 0.5)
			_kini = i
			ulang())
		b.add_child(t)

func _muat_pengumuman() -> void:
	var r := await Online.muat_pengumuman()
	if not is_instance_valid(_isi):
		return
	_data = {"pengumuman": r.get("data", {})}
	_gambar()
	if r["ok"]:
		Online.tandai_pengumuman_dibaca()

func _muat() -> void:
	var r: Dictionary
	match _kini:
		1: r = await Online.riwayat_laga()
		2: r = await Online.kotak_hadiah()
		3: r = await Online.misi_online()
		4: r = await Online.turnamen_online()
		5: r = await Online.profil_pemain(profil_nama if profil_nama != "" else Online.username)
		6: r = await Online.event_online()
		7: r = await Online.gacha_online()
		_: r = {"ok": true, "data": {}}
	if not is_instance_valid(_isi):
		return
	if not bool(r.get("ok", false)):
		_data = {"galat": Online.pesan_galat(String(r.get("error", "")))}
	else:
		_data = r.get("data", {})
		if _kini == 7 and _data.has("saldoKoin"):
			# Saldo server yang benar: koin lokal bisa tertinggal dari
			# belanja perangkat lain, tombol gacha jangan menipu.
			if bool(_data.get("gm", false)):
				Online.gm = true
			Data.koin = int(_data["saldoKoin"])
			Data.simpan()
	_gambar()

func _gambar() -> void:
	for c in _isi.get_children():
		c.queue_free()
	_kartu_semua = []
	if String(_data.get("galat", "")) != "":
		_kosong("wifi", "Belum bisa dimuat", String(_data["galat"]))
	else:
		match _kini:
			0: _pengumuman()
			1: _riwayat()
			2: _hadiah()
			3: _misi()
			4: _turnamen()
			5: _profil()
			6: _event()
			7: _gacha()
	_muncul()

## Kartu masuk berurutan: memudar dan membesar halus dari tengahnya.
func _muncul() -> void:
	if Settings.kurangi_gerak:      # kartu langsung tampil di tempatnya
		return
	for i in _kartu_semua.size():
		var c: Control = _kartu_semua[i]
		if not is_instance_valid(c):
			continue
		c.modulate.a = 0.0
		c.scale = Vector2(0.96, 0.96)
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(0.05 * i)
		tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_delay(0.05 * i) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2 if w >= 980.0 else 1
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_isi.add_child(g)
	return g

func _judul_bagian(teks: String, ikon: String, warna: Color) -> void:
	var b := baris(10)
	var ic := UI.icon(ikon, 28, warna)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(ic)
	var lb := tulisan(teks.to_upper(), 20, UI.KAIN, true)
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(lb)
	var gr := garis()
	gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(gr)
	_isi.add_child(b)
	_kartu_semua.append(b)

func _chip(teks: String, warna: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(warna, 0.16)
	sb.border_color = Color(warna, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(tulisan(teks, 15, warna, true))
	return p

## Kartu angka kecil untuk ringkasan: nilai besar di atas, arti di bawah.
func _angka(nilai: String, arti: String, warna: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
		"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": Color(warna, 0.7), "tebal": 1.5,
		"atas": Color(warna.darkened(0.7), 0.9), "bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(10, 10))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := kolom(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var n := tulisan(nilai, 30, warna, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var a := tulisan(arti.to_upper(), 14, UI.SAMAR, true)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	p.add_child(v)
	_kartu_semua.append(p)
	return p

## Satu kartu isi. opsi: lencana, progres (Vector2 nilai,target),
## progres_teks, tombol, tekan, mati, warna_tombol, besar, tambahan
## (Callable menerima kolom isi untuk baris ekstra di bawah keterangan).
func _kartu(ikon: String, warna: Color, judul: String, isi_teks: String,
		opsi := {}) -> PanelContainer:
	var besar := bool(opsi.get("besar", false))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 10.0,
		"sudut": [16.0, 16.0, 16.0, 16.0], "tepi": Color(warna, 0.85), "tebal": 2.0,
		"pijar": 4.0, "atas": Color(warna.darkened(0.62), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(18, 16))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := kolom(10)
	p.add_child(v)
	var atas := baris(16)
	v.add_child(atas)
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.92)
	ls.set_corner_radius_all(42 if besar else 34)
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.custom_minimum_size = Vector2(84, 84) if besar else Vector2(68, 68)
	lingkaran.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ic := UI.icon(ikon, 54 if besar else 44, UI.TINTA)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(15, 15) if besar else Vector2(12, 12)
	ic.size = Vector2(54, 54) if besar else Vector2(44, 44)
	lingkaran.add_child(ic)
	atas.add_child(lingkaran)
	var teks := kolom(3)
	teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var baris_judul := baris(10)
	var jt := tulisan(judul, 29 if besar else 24, UI.KAIN, true)
	jt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jt.clip_text = true
	baris_judul.add_child(jt)
	if String(opsi.get("lencana", "")) != "":
		baris_judul.add_child(_chip(String(opsi["lencana"]), warna))
	teks.add_child(baris_judul)
	if isi_teks != "":
		teks.add_child(paragraf(isi_teks, 18 if besar else 17, UI.SAMAR))
	atas.add_child(teks)
	if opsi.has("progres"):
		var pr: Vector2 = opsi["progres"]
		var bp := baris(12)
		var batang_ := batang(clampf(pr.x / maxf(pr.y, 1.0), 0.0, 1.0), warna, 10)
		batang_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bp.add_child(batang_)
		bp.add_child(tulisan(String(opsi.get("progres_teks",
			"%d dari %d" % [int(pr.x), int(pr.y)])), 16, UI.KAIN, true))
		v.add_child(bp)
	if opsi.has("tambahan"):
		(opsi["tambahan"] as Callable).call(v)
	if String(opsi.get("tombol", "")) != "":
		var mati := bool(opsi.get("mati", false))
		var tb := baris(0)
		tb.alignment = BoxContainer.ALIGNMENT_END
		var t := UI.button(String(opsi["tombol"]),
			UI.REDUP if mati else opsi.get("warna_tombol", UI.KUNYIT), Vector2(210, 52), 18)
		t.disabled = mati
		var tekan: Callable = opsi.get("tekan", Callable())
		if tekan.is_valid():
			t.pressed.connect(tekan)
		tb.add_child(t)
		v.add_child(tb)
	_kartu_semua.append(p)
	return p

func _kosong(ikon: String, judul: String, isi_teks: String) -> void:
	_isi.add_child(_kartu(ikon, WARNA[_kini], judul, isi_teks, {"besar": true}))

func _pengumuman() -> void:
	var p: Dictionary = _data.get("pengumuman", {}) if _data.get("pengumuman", {}) is Dictionary else {}
	if not bool(p.get("tampil", false)):
		_kosong("lonceng", "Belum ada pengumuman", "Pengumuman dari panel admin haqstudio.my.id akan muncul di sini dan di web sekaligus.")
		return
	var penting := String(p.get("bentuk", "modal")) == "modal"
	_isi.add_child(_kartu("lonceng", UI.EMAS if penting else UI.KUNYIT,
		String(p.get("judul", "Pengumuman")) if String(p.get("judul", "")) != "" else "Pengumuman",
		String(p.get("teks", "")) + ("\n\nPengumuman penting dari HAQ Studio." if penting else ""),
		{"besar": true, "lencana": "PENTING" if penting else "KABAR"}))
	var g := _grid()
	g.add_child(_kartu("dunia", UI.DAUN, "Juga ada di web",
		"Kabar yang sama juga tampil di haqstudio.my.id."))
	g.add_child(_kartu("teman", UI.LANGIT, "Untuk pemain online",
		"Kabar turnamen, event, dan hadiah musim diumumkan di sini lebih dulu."))

func _riwayat() -> void:
	var daftar: Array = _data.get("riwayat", [])
	if daftar.is_empty():
		_kosong("riwayat", "Belum ada laga online", "Hasil Seru-seruan dan Ranked akan tercatat di sini sesudah laga selesai.")
		return
	var hitung := {"menang": 0, "kalah": 0, "seri": 0}
	for r in daftar:
		if hitung.has(String(r.get("hasil", ""))):
			hitung[String(r["hasil"])] += 1
	var ringkas := baris(14)
	ringkas.add_child(_angka(str(daftar.size()), "Laga tercatat", UI.KUNYIT))
	ringkas.add_child(_angka(str(hitung["menang"]), "Menang", UI.DAUN))
	ringkas.add_child(_angka(str(hitung["seri"]), "Seri", UI.LANGIT))
	ringkas.add_child(_angka(str(hitung["kalah"]), "Kalah", UI.CABAI))
	_isi.add_child(ringkas)
	var g := _grid()
	for r in daftar:
		var hasil := String(r.get("hasil", ""))
		var warna := UI.DAUN if hasil == "menang" else UI.CABAI if hasil == "kalah" else UI.LANGIT
		var poin := int(r.get("poin", 0))
		g.add_child(_kartu("tangga" if String(r.get("mode", "")) == "ranked" else "dunia", warna,
			"%s lawan %s" % [hasil.capitalize() if hasil != "" else "Laga", String(r.get("lawan", ""))],
			"%s, lawan main di %s\nPoin %s" % [
				"Ranked" if String(r.get("mode", "")) == "ranked" else "Seru-seruan",
				Online.nama_platform(String(r.get("platformLawan", ""))),
				("+" if poin > 0 else "") + str(poin)],
			{"lencana": "%s - %s" % [str(r.get("skorSaya", "-")), str(r.get("skorLawan", "-"))]}))

func _hadiah() -> void:
	var daftar: Array = _data.get("hadiah", [])
	if daftar.is_empty():
		_kosong("hadiah", "Kotak hadiah kosong", "Hadiah misi, musim ranked, dan kiriman HAQ Studio terkumpul di sini.")
		return
	var belum := 0
	for h in daftar:
		belum += int(not bool(h.get("diambil", false)))
	_judul_bagian("%d hadiah, %d belum diambil" % [daftar.size(), belum], "hadiah", UI.EMAS)
	var g := _grid()
	for i in daftar.size():
		var h: Dictionary = daftar[i]
		var diambil := bool(h.get("diambil", false))
		var id_h := String(h.get("id", ""))
		g.add_child(_kartu("hadiah", UI.SAMAR if diambil else WARNA[i % WARNA.size()],
			String(h.get("judul", "Hadiah")), String(h.get("isi", "")),
			{"lencana": "%d koin" % int(h.get("koin", 0)),
			"tombol": "Sudah diambil" if diambil else "Ambil hadiah",
			"tekan": func() -> void: _ambil_hadiah(id_h), "mati": diambil,
			"warna_tombol": UI.EMAS}))

func _ambil_hadiah(id_h: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.ambil_hadiah(id_h)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		if r["data"].has("saldoKoin"):
			Data.koin = int(r["data"]["saldoKoin"])
			Online.catat_versi_save(int(r["data"].get("saveVersion", Online.base_version)))
		else:
			Data.koin += int(r["data"].get("koin", 0))
		Data.simpan()
		Online.unggah_sekarang()
		app.toast("Hadiah masuk, koin bertambah")
		_muat()
	else:
		app.toast(Online.pesan_galat(String(r.get("error", ""))))

func _misi() -> void:
	var daftar: Array = _data.get("misi", [])
	if daftar.is_empty():
		_kosong("bintang", "Misi hari ini belum ada", "Misi online diatur dari panel admin HAQ Studio.")
		return
	_judul_bagian("Misi hari ini", "bintang", UI.EMAS)
	var g := _grid()
	for i in daftar.size():
		var m: Dictionary = daftar[i]
		var selesai := bool(m.get("selesai", false))
		var diambil := bool(m.get("diambil", false))
		var id_m := String(m.get("id", ""))
		g.add_child(_kartu("bintang",
			UI.SAMAR if diambil else UI.EMAS if selesai else WARNA[i % WARNA.size()],
			String(m.get("judul", "Misi")), "Hadiah masuk kotak hadiah sesudah diambil.",
			{"lencana": "%d koin" % int(m.get("koin", 0)),
			"progres": Vector2(int(m.get("progres", 0)), int(m.get("target", 1))),
			"tombol": "Sudah diambil" if diambil else "Ambil misi" if selesai else "Belum selesai",
			"tekan": func() -> void: _ambil_misi(id_m), "mati": diambil or not selesai,
			"warna_tombol": UI.EMAS}))

func _ambil_misi(id_m: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.ambil_misi(id_m)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Hadiah misi masuk kotak hadiah" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

func _turnamen() -> void:
	var daftar: Array = _data.get("turnamen", [])
	if not daftar.is_empty():
		var ringkas := baris(14)
		ringkas.add_child(_angka(str(daftar.size()), "Turnamen", UI.KUNYIT))
		ringkas.add_child(_angka(str(daftar.reduce(func(n, t): return n + int(t.get("jumlahPeserta", 0)), 0)), "Peserta", UI.DAUN))
		ringkas.add_child(_angka(str(daftar.reduce(func(n, t): return n + int(t.get("hadiahKoin", 0)), 0)), "Koin hadiah", UI.EMAS))
		_isi.add_child(ringkas)
	if daftar.is_empty():
		_kosong("piala", "Belum ada turnamen online", "Jadwal turnamen diatur dari panel admin HAQ Studio dan tampil di sini.")
		return
	for i in daftar.size():
		var t: Dictionary = daftar[i]
		var status := String(t.get("status", "daftar"))
		var teks_status: String = {"daftar": "Pendaftaran dibuka", "ditunda": "Ditunda, peserta kurang dari 4",
			"berjalan": "Bagan sudah dibuat", "selesai": "Selesai, juara " + String(t.get("juara", ""))}.get(status, status)
		var bagan: Array = t.get("bagan", [])
		var id_t := String(t.get("id", ""))
		var warna: Color = WARNA[(i + 6) % WARNA.size()]
		var laga_saya := _laga_saya(t, status)
		var mulai := ""
		if int(t.get("mulai", 0)) > 0:
			mulai = ", mulai " + _tanggal(int(t["mulai"]))
		_isi.add_child(_kartu("piala", warna,
			String(t.get("nama", "Turnamen online")),
			"%s%s\n%d peserta, hadiah %d koin" % [teks_status, mulai,
				int(t.get("jumlahPeserta", 0)), int(t.get("hadiahKoin", 0))],
			{"besar": true, "lencana": teks_status.to_upper(),
			"tombol": "Sudah daftar" if bool(t.get("terdaftar", false)) else "Daftar turnamen",
			"tekan": func() -> void: _daftar_turnamen(id_t),
			"mati": bool(t.get("terdaftar", false)) or status != "daftar",
			"tambahan": func(v: VBoxContainer) -> void:
				for pasangan in bagan:
					var bp := baris(10)
					bp.add_child(sela(100, 0))
					var ic := UI.icon("teman", 24, UI.KUNYIT)
					ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					bp.add_child(ic)
					var skor := ""
					if pasangan.get("skorKiri") != null:
						skor = "  %d-%d" % [int(pasangan["skorKiri"]), int(pasangan["skorKanan"])]
					if String(pasangan.get("pemenang", "")) != "":
						skor += "  menang " + String(pasangan["pemenang"])
					bp.add_child(tulisan("Ronde %d: %s lawan %s%s" % [int(pasangan.get("ronde", 1)),
						String(pasangan.get("kiri", "")),
						String(pasangan.get("kanan", "bye")) if pasangan.get("kanan") != null else "bye", skor],
						17, UI.KAIN))
					v.add_child(bp)
				if not laga_saya.is_empty():
					_panel_lapor(v, id_t, laga_saya, warna)}))

## Laga bagan yang wajib kulaporkan: turnamen berjalan, aku terdaftar,
## belum ada pemenang, dan lawannya jelas. Kosong bila tidak ada.
## "awal" berisi laporanku yang sudah masuk server ([saya, lawan]) bila ada.
func _laga_saya(t: Dictionary, status: String) -> Dictionary:
	if status != "berjalan" or not bool(t.get("terdaftar", false)) \
			or Online.username == "":
		return {}
	for pasangan in t.get("bagan", []):
		if not (pasangan is Dictionary):
			continue
		if String(pasangan.get("pemenang", "")) != "":
			continue
		var kiri := String(pasangan.get("kiri", ""))
		var kanan := String(pasangan.get("kanan", "")) \
			if pasangan.get("kanan") != null else ""
		if Online.username != kiri and Online.username != kanan:
			continue
		var lawan := kanan if kiri == Online.username else kiri
		if lawan == "" or lawan == "bye":
			continue
		var laporan: Dictionary = pasangan.get("laporan", {}) \
			if pasangan.get("laporan", {}) is Dictionary else {}
		var punya: Array = laporan.get(Online.username, []) \
			if laporan.get(Online.username, []) is Array else []
		var awal := []
		if punya.size() == 2:
			awal = [int(punya[0]), int(punya[1])] if kiri == Online.username \
				else [int(punya[1]), int(punya[0])]
		return {"lawan": lawan, "ronde": int(pasangan.get("ronde", 1)),
			"awal": awal}
	return {}

## Panel lapor hasil di dalam kartu turnamen, sejajar kolom teks kartu.
## Skor diisi stepper besar; isian disimpan di _skor_lapor supaya tidak
## hilang bila pengiriman gagal atau kartu digambar ulang.
func _panel_lapor(v: VBoxContainer, id_t: String, laga: Dictionary,
		warna: Color) -> void:
	var lawan := String(laga["lawan"])
	var kunci := "%s:%d:%s" % [id_t, int(laga["ronde"]), lawan]
	if not _skor_lapor.has(kunci):
		var awal: Array = laga.get("awal", [])
		_skor_lapor[kunci] = awal.duplicate() if awal.size() == 2 else [0, 0]
	var sudah: bool = (laga.get("awal", []) as Array).size() == 2
	var bungkus := baris(0)
	if w >= 980.0:
		bungkus.add_child(sela(100, 0))
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
		"sudut": [14.0, 14.0, 14.0, 14.0], "tepi": Color(warna, 0.6),
		"tebal": 1.5, "atas": Color(0.02, 0.05, 0.09, 0.72),
		"bawah": Color(0.02, 0.05, 0.09, 0.88)}).isian(16, 14))
	bungkus.add_child(p)
	v.add_child(bungkus)
	var isi_p := kolom(10)
	p.add_child(isi_p)
	var kepala_p := baris(10)
	var ic := UI.icon("lapor", 26, warna)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala_p.add_child(ic)
	var judul := tulisan("Lapor hasil ronde %d lawan %s" % [int(laga["ronde"]), lawan],
		21, UI.KAIN, true)
	judul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	judul.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	judul.clip_text = true
	kepala_p.add_child(judul)
	isi_p.add_child(kepala_p)
	isi_p.add_child(paragraf(
		"Kamu sudah melaporkan skor ini, menunggu lawan. Ubah lalu lapor lagi bila keliru." if sudah else
		"Isi skor akhir lagamu. Hasil dicatat sesudah lawan melaporkan skor yang sama.",
		15, UI.SAMAR))
	var label_skor: Array = []
	var tombol_kurang: Array = []
	var tombol_tambah: Array = []
	var pesan := tulisan("", 15, UI.SAMAR)
	pesan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pesan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pesan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var segarkan := func() -> void:
		var skor: Array = _skor_lapor[kunci]
		for sisi in 2:
			(label_skor[sisi] as Label).text = str(int(skor[sisi]))
			(tombol_kurang[sisi] as Button).disabled = int(skor[sisi]) <= 0
			(tombol_tambah[sisi] as Button).disabled = int(skor[sisi]) >= 99
		if int(skor[0]) == int(skor[1]):
			pesan.text = "Skor seri. Laga turnamen harus ada pemenangnya."
			pesan.add_theme_color_override("font_color", UI.CABAI)
		else:
			pesan.text = "%s %d-%d, tercatat sesudah lawan lapor skor sama." % [
				"Kamu menang" if int(skor[0]) > int(skor[1]) else "Kamu kalah",
				int(skor[0]), int(skor[1])]
			pesan.add_theme_color_override("font_color", UI.SAMAR)
	for sisi in 2:
		var sisi_i := sisi
		var aksen := UI.KUNYIT if sisi == 0 else UI.CABAI
		var bp := baris(10)
		var nama := kolom(0)
		nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nama.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm := tulisan(Online.username if sisi == 0 else lawan, 20, UI.KAIN, true)
		nm.clip_text = true
		nama.add_child(nm)
		nama.add_child(tulisan("Skor kamu" if sisi == 0 else "Skor lawan", 14, aksen, true))
		bp.add_child(nama)
		var kurang := UI.button("-", Color.WHITE, Vector2(56, 52), 26)
		kurang.tooltip_text = "Kurangi skor kamu" if sisi == 0 else "Kurangi skor lawan"
		kurang.pressed.connect(func() -> void:
			_skor_lapor[kunci][sisi_i] = clampi(int(_skor_lapor[kunci][sisi_i]) - 1, 0, 99)
			segarkan.call())
		bp.add_child(kurang)
		tombol_kurang.append(kurang)
		var angka := tulisan("0", 36, aksen, true)
		angka.custom_minimum_size = Vector2(64, 52)
		angka.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		angka.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bp.add_child(angka)
		label_skor.append(angka)
		var tambah := UI.button("+", Color.WHITE, Vector2(56, 52), 26)
		tambah.tooltip_text = "Tambah skor kamu" if sisi == 0 else "Tambah skor lawan"
		tambah.pressed.connect(func() -> void:
			_skor_lapor[kunci][sisi_i] = clampi(int(_skor_lapor[kunci][sisi_i]) + 1, 0, 99)
			segarkan.call())
		bp.add_child(tambah)
		tombol_tambah.append(tambah)
		isi_p.add_child(bp)
	var kaki := baris(12)
	kaki.add_child(pesan)
	var kirim := UI.button("Lapor hasil", UI.EMAS, Vector2(220, 56), 19)
	kirim.pressed.connect(func() -> void: _kirim_lapor(id_t, kunci, kirim))
	kaki.add_child(kirim)
	isi_p.add_child(kaki)
	segarkan.call()

func _kirim_lapor(id_t: String, kunci: String, tombol: Button) -> void:
	var skor: Array = _skor_lapor.get(kunci, [0, 0])
	if int(skor[0]) == int(skor[1]):
		app.toast("Skor seri tidak bisa dilaporkan. Laga turnamen harus ada pemenangnya.")
		return
	tombol.disabled = true
	tombol.text = "Mengirim..."
	var r := await Online.lapor_hasil_turnamen(id_t, int(skor[0]), int(skor[1]))
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		var st := String((r.get("data", {}) as Dictionary).get("status", ""))
		app.toast("Hasil dicatat, bagan diperbarui." if st == "dicatat"
			else "Hasil terkirim, menunggu laporan lawan yang sama.")
		_skor_lapor.erase(kunci)
		_muat()
	else:
		app.toast(Online.pesan_galat(String(r.get("error", ""))))
		if is_instance_valid(tombol):
			tombol.disabled = false
			tombol.text = "Lapor hasil"

func _tanggal(ms: int) -> String:
	if ms <= 0:
		return "tanggal menyusul"
	var d := Time.get_datetime_dict_from_unix_time(ms / 1000 + 7 * 3600)
	var bulan := ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli",
		"Agustus", "September", "Oktober", "November", "Desember"]
	return "%d %s %d" % [int(d["day"]), bulan[clampi(int(d["month"]) - 1, 0, 11)], int(d["year"])]

func _daftar_turnamen(id_t: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.daftar_turnamen(id_t)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Kamu terdaftar di turnamen" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

func _profil() -> void:
	if String(_data.get("username", "")) == "":
		_kosong("akun", "Profil belum dimuat", "Ketuk username di chat atau daftar teman untuk melihat profil pemain.")
		return
	var st: Dictionary = _data.get("statistik", {})
	var rk: Dictionary = _data.get("ranked", {})
	var plat := String(_data.get("platform", ""))
	var daring := bool(_data.get("online", false))
	_isi.add_child(_kartu(Online.ikon_platform(plat) if plat != "" else "akun", UI.KUNYIT,
		String(_data["username"]),
		"%s%s" % ["Online, main di " + Online.nama_platform(plat) if daring else "Sedang offline",
			", sejak " + Time.get_date_string_from_unix_time(int(int(_data.get("sejak", 0)) / 1000)) if int(_data.get("sejak", 0)) > 0 else ""],
		{"besar": true, "lencana": "ONLINE" if daring else "OFFLINE"}))
	var g := _grid()
	for plat_r in ["mobile", "pc"]:
		var p: Dictionary = rk.get(plat_r, {})
		g.add_child(_kartu("hp" if plat_r == "mobile" else "pc",
			UI.DAUN if plat_r == "mobile" else UI.LANGIT,
			"Ranked " + Online.nama_platform(plat_r),
			"Menang %d, kalah %d, seri %d" % [int(p.get("menang", 0)),
				int(p.get("kalah", 0)), int(p.get("seri", 0))],
			{"lencana": String(p.get("tingkat", "Gang")).to_upper(),
			"tambahan": func(v: VBoxContainer) -> void:
				var bp := baris(0)
				bp.add_child(sela(84, 0))
				bp.add_child(tulisan("%d poin" % int(p.get("poin", 1000)), 30, UI.EMAS, true))
				v.add_child(bp)}))
	g.add_child(_kartu("taktik", Color("b478ff"), "Statistik online",
		"%d gol, menang %d, kalah %d, seri %d" % [int(st.get("gol", 0)),
			int(st.get("menang", 0)), int(st.get("kalah", 0)), int(st.get("seri", 0))],
		{"lencana": "%d LAGA" % int(st.get("lagaOnline", 0))}))
	if String(_data["username"]) != Online.username:
		var nama := String(_data["username"])
		g.add_child(_kartu("teman", Color("ff5f9e"), "Jadi teman",
			"Undang " + nama + " jadi teman. Undangan harus diterima dulu.",
			{"tombol": "Undang teman", "tekan": func() -> void: _undang(nama)}))

func _undang(nama: String) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.undang_teman(nama)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Undangan teman terkirim" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))

func _event() -> void:
	var daftar: Array = _data.get("event", [])
	if not daftar.is_empty():
		var ringkas := baris(14)
		ringkas.add_child(_angka(str(daftar.size()), "Event", UI.KUNYIT))
		ringkas.add_child(_angka(str(daftar.filter(func(e): return String(e.get("status", "")) == "berjalan").size()), "Berjalan", UI.DAUN))
		ringkas.add_child(_angka(str(daftar.reduce(func(n, e): return n + int(e.get("hadiahKoin", 0)), 0)), "Koin hadiah", UI.EMAS))
		_isi.add_child(ringkas)
	if daftar.is_empty():
		_kosong("kalender", "Belum ada event", "Event dari panel admin HAQ Studio akan tampil di sini.")
		return
	for i in daftar.size():
		var e: Dictionary = daftar[i]
		var status := String(e.get("status", "berjalan"))
		var teks_status: String = {"berjalan": "Berjalan", "akan_datang": "Akan datang", "selesai": "Selesai"}.get(status, status)
		var id_e := String(e.get("id", ""))
		var progres := int(e.get("progres", 0))
		var target := int(e.get("target", 1))
		var tombol := "Ikut event"
		var mati := status == "selesai"
		if bool(e.get("terdaftar", false)):
			tombol = "Klaim hadiah" if progres >= target else "Sedang ikut"
			mati = progres < target
		var hadiah := "Hadiah %d koin" % int(e.get("hadiahKoin", 0))
		if String(e.get("hadiahPerlengkapan", "")) != "":
			hadiah += " dan " + String(e["hadiahPerlengkapan"])
		_isi.add_child(_kartu("kalender",
			UI.SAMAR if status == "selesai" else WARNA[(i + 6) % WARNA.size()],
			String(e.get("judul", "Event")),
			"%s sampai %s\n%s\n%s" % [
				_tanggal(int(e.get("mulai", 0))), _tanggal(int(e.get("selesai", 0))),
				String(e.get("syarat", "")) if String(e.get("syarat", "")) != "" else "Syarat tampil di sini saat event dibuka.", hadiah],
			{"besar": true, "lencana": teks_status.to_upper(),
			"progres": Vector2(progres, target),
			"progres_teks": "Target %d dari %d" % [progres, target],
			"tombol": tombol,
			"tekan": func() -> void: _aksi_event(id_e, bool(e.get("terdaftar", false))),
			"mati": mati, "warna_tombol": UI.EMAS}))

func _aksi_event(id_e: String, sudah_ikut: bool) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.klaim_event(id_e) if sudah_ikut else await Online.ikut_event(id_e)
	_aksi_sibuk = false
	if is_instance_valid(self):
		app.toast("Hadiah event masuk kotak hadiah" if sudah_ikut and bool(r.get("ok", false)) else "Kamu ikut event" if bool(r.get("ok", false)) else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

func _warna_tingkat(tingkat: String) -> Color:
	return {"legenda": UI.EMAS, "epik": Color("b478ff"),
		"langka": UI.KUNYIT}.get(tingkat, UI.LANGIT)

func _gacha() -> void:
	var g: Dictionary = _data.get("gacha", {})
	if g.is_empty():
		_kosong("gacha", "Gacha belum dibuka", "Isi gacha diatur dari panel admin HAQ Studio.")
		return
	var peluang: Dictionary = g.get("peluang", {})
	var hasil: Dictionary = _data.get("hasil", {})
	if not hasil.is_empty():
		var item: Dictionary = hasil.get("item", {})
		_isi.add_child(_kartu("hadiah", _warna_tingkat(String(item.get("tingkat", ""))),
			"Dapat: " + String(item.get("nama", "")),
			"Tingkat %s, %s.%s" % [String(item.get("tingkat", "")), String(item.get("jenis", "")),
				" Duplikat, kembali %d koin." % int(hasil.get("kembaliKoin", 0)) if bool(hasil.get("duplikat", false)) else ""],
			{"besar": true, "lencana": String(item.get("tingkat", "")).to_upper()}))
	var harga := int(g.get("harga", 100))
	var aktif := bool(_data.get("aktif", true))
	var pity := int(_data.get("pity", 0))
	var pity_target := int(g.get("pityTarget", 25))
	_isi.add_child(_kartu("gacha", UI.KUNYIT, "Gacha kosmetik",
		"Harga %d koin hasil main. Tidak ada uang asli, tidak ada pembelian koin. Isinya kosmetik dan koleksi, tidak mengubah kekuatan laga." % harga,
		{"besar": true, "lencana": "%d KOIN" % harga,
		"progres": Vector2(pity, pity_target),
		"progres_teks": "Pity %d dari %d" % [pity, pity_target],
		"tombol": "Putar %d koin" % harga, "tekan": _putar_gacha,
		"mati": Data.koin < harga or not aktif, "warna_tombol": UI.EMAS,
		"tambahan": func(v: VBoxContainer) -> void:
			var bp := baris(12)
			bp.add_child(_angka("%d%%" % int(peluang.get("biasa", 60)), "Biasa", UI.LANGIT))
			bp.add_child(_angka("%d%%" % int(peluang.get("langka", 28)), "Langka", UI.KUNYIT))
			bp.add_child(_angka("%d%%" % int(peluang.get("epik", 9)), "Epik", Color("b478ff")))
			bp.add_child(_angka("%d%%" % int(peluang.get("legenda", 3)), "Legenda", UI.EMAS))
			v.add_child(bp)
			v.add_child(paragraf(
				"Pity: Epik atau Legenda dijamin pada putaran ke-%d, sekarang %d. Duplikat kembali 20%% koin." % [pity_target, pity],
				16, UI.SAMAR))}))
	var isi_gacha: Array = g.get("isi", [])
	if not isi_gacha.is_empty():
		_judul_bagian("Isi gacha", "gacha", UI.EMAS)
		var gr := _grid()
		for item in isi_gacha:
			var jenis := String(item.get("jenis", ""))
			var ikon := "baju" if "seragam" in jenis else "bola" if "bola" in jenis else "bintang"
			gr.add_child(_kartu(ikon, _warna_tingkat(String(item.get("tingkat", ""))),
				String(item.get("nama", "")), "Jenis: " + jenis,
				{"lencana": String(item.get("tingkat", "")).to_upper()}))

func _putar_gacha() -> void:
	var g: Dictionary = _data.get("gacha", {})
	var harga := int(g.get("harga", 100))
	if not bool(_data.get("aktif", true)):
		app.toast("Gacha sedang tutup. Coba lagi saat gacha dibuka.")
		return
	if not Online.gm and Data.koin < harga:
		app.toast("Koin hasil main belum cukup untuk putar gacha")
		return
	if not _mulai_aksi():
		return
	var r := await Online.putar_gacha()
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		if r["data"].has("saldoKoin"):
			Data.koin = int(r["data"]["saldoKoin"])
			Online.catat_versi_save(int(r["data"].get("saveVersion", Online.base_version)))
		else:
			Data.koin = Data.koin - harga + int(r["data"].get("kembaliKoin", 0))
		Data.simpan()
		Online.unggah_sekarang()
		_data["hasil"] = r["data"]
		_data["pity"] = int(r["data"].get("pity", 0))
		_data["koleksi"] = r["data"].get("koleksi", [])
		_gambar()
	else:
		app.toast(Online.pesan_galat(String(r.get("error", ""))))
