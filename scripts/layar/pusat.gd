extends "res://scripts/layar/dasar.gd"
## Pusat online: pengumuman dari panel web, riwayat laga, kotak hadiah,
## misi harian online, turnamen terjadwal, profil pemain, event, gacha.
## Tampilan mengikuti kartu kelompok beranda: grid kartu berikon lingkaran
## besar berwarna beda di atas latar stadion, tanpa panel balok raksasa.
## Tab pil delapan muat selebar layar di 1280 maupun ukuran HP.

const Bahasa = preload("res://scripts/bahasa.gd")
const TAB := ["Pengumuman", "Riwayat", "Kotak hadiah", "Misi online", "Turnamen online", "Profil", "Event", "Gacha", "Komunitas"]
const TAB_PENDEK := ["Pengumuman", "Riwayat", "Hadiah", "Misi", "Turnamen", "Profil", "Event", "Gacha", "Klub"]
const TAB_IKON := ["lonceng", "riwayat", "hadiah", "bintang", "piala", "akun", "kalender", "gacha", "teman"]
const WARNA := [Color("35d98a"), Color("2fd6ff"), Color("ff6a2b"), Color("b478ff"),
	Color("ff5f9e"), Color("2b8fe0"), Color("ffc545"), Color("2ee6c8"), Color("ff8a5c")]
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
		var lb := tulisan(TAB_PENDEK[i].to_upper(), 16 if w >= 1150.0 else 14,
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
		8: r = await Online.komunitas_online()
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
			8: _komunitas()
	_muncul()

## Kartu masuk berurutan: memudar dan membesar halus dari tengahnya.
func _muncul() -> void:
	# HP mutu Rendah dan Kurangi gerak langsung tampil. Koleksi 40 card
	# tidak boleh menunggu giliran animasi sampai dua detik atau membuat
	# 40 tween menggambar ulang card vektor bersamaan di HP lemah.
	if Settings.kurangi_gerak or Settings.grafis == 0:
		return
	for i in _kartu_semua.size():
		var c: Control = _kartu_semua[i]
		if not is_instance_valid(c):
			continue
		var jeda := minf(0.04 * i, 0.32)
		c.modulate.a = 0.0
		c.scale = Vector2(0.96, 0.96)
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(jeda)
		tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_delay(jeda) \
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

func _nama_tingkat(tingkat: String) -> String:
	return {"legenda": "Legenda", "epik": "Epik", "langka": "Langka"}.get(tingkat, "Biasa")

func _ikon_item(item: Dictionary) -> String:
	var jenis := String(item.get("jenis", "")).to_lower()
	if "seragam" in jenis or "baju" in jenis:
		return "baju"
	if "bola" in jenis:
		return "bola"
	if "kartu" in jenis or "pemain" in jenis:
		return "akun"
	if "efek" in jenis or "gol" in jenis:
		return "bintang"
	if "sepatu" in jenis:
		return "sepatu"
	return "hadiah"

## Panggung latar pack: sorot lampu arena dan bola warna tingkat di
## belakang kipas card. Card-nya sendiri digambar KartuPemain.
## Semua digambar vektor ringan tanpa tekstur. Mutu Rendah dan Kurangi
## gerak menggambar sekali diam, mutu Sedang 30 bingkai per detik.
class PanggungGacha extends Control:
	var t := 0.0
	var putar := 0.0        # 0 diam santai, 1 sedang memutar
	var sorot := Color("ffc545")
	var _sisa := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(not Settings.kurangi_gerak and Settings.grafis > 0)
	func _process(delta: float) -> void:
		_sisa += delta
		var jeda := 1.0 / 30.0 if Settings.grafis == 1 else 0.0
		if _sisa < jeda:
			return
		t += _sisa * (1.0 + putar * 7.0)
		_sisa = 0.0
		queue_redraw()
	func _bintang(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 8:
			var a := TAU * float(i) / 8.0 + t * 0.6
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.32))
		draw_colored_polygon(pts, col)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.015, 0.05, 0.09, 0.92))
		var tengah := Vector2(size.x * 0.5, size.y * 0.52)
		# Sinar sorot berputar sangat pelan di belakang kubah.
		for i in 12:
			var a := t * 0.12 + TAU * float(i) / 12.0
			var jauh := maxf(size.x, size.y) * 0.72
			var lebar := 0.11
			draw_colored_polygon(PackedVector2Array([tengah,
				tengah + Vector2(cos(a - lebar), sin(a - lebar)) * jauh,
				tengah + Vector2(cos(a + lebar), sin(a + lebar)) * jauh]),
				Color(sorot, 0.05 + putar * 0.05))
		# Lantai arena dan lingkaran tengah futsal.
		var lantai_y := size.y * 0.88
		draw_rect(Rect2(0, lantai_y, size.x, size.y - lantai_y), Color(0.02, 0.16, 0.13, 0.95))
		draw_line(Vector2(0, lantai_y), Vector2(size.x, lantai_y), Color(UI.DAUN, 0.65), 3.0, true)
		var el := PackedVector2Array()
		for i in 41:
			var a := TAU * float(i) / 40.0
			el.append(Vector2(tengah.x + cos(a) * size.x * 0.34, lantai_y + 14.0 + sin(a) * 13.0))
		draw_polyline(el, Color(1, 1, 1, 0.35), 2.5, true)
		# Kubah kaca mesin kapsul.
		var rad := minf(size.x, size.y) * 0.36
		var pusat := Vector2(tengah.x, lantai_y - rad - 26.0)
		draw_circle(pusat + Vector2(0, rad * 0.92), rad * 0.98, Color(0, 0, 0, 0.35))
		var warna_bola := [UI.LANGIT, UI.KUNYIT, Color("b478ff"), UI.EMAS, UI.DAUN,
			Color("ff5f9e"), UI.LANGIT, Color("b478ff"), UI.KUNYIT, UI.EMAS]
		for i in warna_bola.size():
			var sudut := t * (0.25 + putar * 2.4) + TAU * float(i) / warna_bola.size()
			var jarak := rad * (0.52 + 0.2 * sin(float(i) * 2.7))
			var pos := pusat + Vector2(cos(sudut) * jarak,
				sin(sudut) * jarak * 0.72 + rad * 0.34 + sin(t * 2.2 + float(i) * 1.7) * (3.0 + putar * 9.0))
			var br := rad * 0.17
			draw_circle(pos, br, warna_bola[i])
			draw_circle(pos + Vector2(-br * 0.35, -br * 0.4), br * 0.32, Color(1, 1, 1, 0.75))
		# Kapsul emas utama memantul di tengah kubah.
		var pantul := sin(t * (2.0 + putar * 6.0)) * (5.0 + putar * 12.0)
		var kp := pusat + Vector2(0, -rad * 0.08 + pantul)
		var kr := rad * 0.34
		draw_circle(kp, kr, UI.EMAS)
		draw_arc(kp, kr, 0.15 * PI, 0.85 * PI, 24, Color.WHITE, kr * 0.34, true)
		draw_circle(kp, kr * 0.34, Color.WHITE)
		draw_circle(kp, kr * 0.2, UI.TINTA)
		draw_circle(kp + Vector2(-kr * 0.38, -kr * 0.45), kr * 0.2, Color(1, 1, 1, 0.9))
		# Kaca kubah dan alas mesin.
		draw_arc(pusat, rad, PI, TAU, 48, Color(0.75, 0.95, 1.0, 0.85), 4.0, true)
		draw_line(pusat + Vector2(-rad, 0), pusat + Vector2(-rad, rad * 0.72), Color(0.75, 0.95, 1.0, 0.5), 4.0, true)
		draw_line(pusat + Vector2(rad, 0), pusat + Vector2(rad, rad * 0.72), Color(0.75, 0.95, 1.0, 0.5), 4.0, true)
		draw_arc(pusat + Vector2(-rad * 0.42, -rad * 0.3), rad * 0.5, PI * 1.05, PI * 1.55, 20, Color(1, 1, 1, 0.55), 6.0, true)
		var alas := Rect2(pusat.x - rad * 1.08, lantai_y - 30.0, rad * 2.16, 32.0)
		draw_rect(alas, Color(0.05, 0.1, 0.16, 0.98))
		draw_rect(alas, Color(sorot, 0.9), false, 3.0)
		for i in 5:
			var lx := alas.position.x + alas.size.x * (0.14 + 0.18 * float(i))
			var nyala := 0.35 + 0.65 * absf(sin(t * 3.0 + float(i) * 1.25))
			draw_circle(Vector2(lx, alas.position.y + 16.0), 6.0, Color(sorot, nyala))
		# Kilau bintang kecil, hanya beberapa supaya HP lemah tetap ringan.
		for i in 6:
			var pos := Vector2(size.x * (0.1 + 0.16 * float(i)),
				size.y * (0.14 + 0.1 * fmod(float(i) * 0.37, 1.0)))
			_bintang(pos, 7.0 + 3.0 * sin(t * 2.4 + float(i) * 2.1), Color(1, 1, 1, 0.5))

static func _benih(teks: String) -> int:
	var n := 7
	for i in teks.length():
		n = (n * 31 + teks.unicode_at(i)) % 1000003
	return n

## Lengkapi data card. Item server baru sudah lengkap; item lama tanpa
## rating tetap tampil sebagai card fiktif yang sama tiap dibuka.
static func _data_kartu(item: Dictionary) -> Dictionary:
	var d := item.duplicate(true)
	var tingkat := String(d.get("tingkat", "biasa"))
	var benih := _benih(String(d.get("id", d.get("nama", "kartu"))))
	if int(d.get("rating", 0)) <= 0:
		d["rating"] = {"legenda": 90, "epik": 83, "langka": 75}.get(tingkat, 66) + benih % 5
	if String(d.get("posisi", "")) not in ["GK", "FIXO", "ALA", "PIVO"]:
		d["posisi"] = ["ALA", "PIVO", "FIXO", "GK"][benih % 4]
	if String(d.get("negara", "")) == "":
		var negara: Array = [["Arunika", "ARU"], ["Samudra", "SAM"], ["Kirana", "KIR"],
			["Teja", "TEJ"], ["Wira", "WIR"], ["Larik", "LAR"]][benih % 6]
		d["negara"] = negara[0]
		d["kodeNegara"] = negara[1]
	if String(d.get("klub", "")) == "":
		d["klub"] = ["Kampung United", "Gang Emas", "Bintang Pasar", "Elang Gang",
			"Banteng Kota", "Samudra FC"][benih % 6]
	if String(d.get("gaya", "")) == "":
		d["gaya"] = ["Pekerja Keras", "Gocek Kampung", "Lari Sayap", "Pemburu Gol"][benih % 4]
	var st: Dictionary = d.get("statistik", {})
	if st.is_empty():
		var r := int(d["rating"])
		var geser: Array = {"GK": [-24, -44, -4, -18, 8, 2], "FIXO": [-8, -14, 2, -6, 8, 6],
			"ALA": [6, -4, 4, 6, -18, -6], "PIVO": [2, 8, -4, 4, -26, 0]}[String(d["posisi"])]
		var kunci := ["lari", "tembak", "oper", "gocek", "jaga", "fisik"]
		st = {}
		for i in kunci.size():
			st[kunci[i]] = clampi(r + int(geser[i]) + (benih >> (i * 2)) % 5 - 2, 30, 99)
		d["statistik"] = st
	return d

## Card pemain ala pack FIFA/eFootball, digambar vektor ringan tanpa
## tekstur dan tanpa proses per bingkai, jadi HP lemah tetap ringan.
## Rating dan posisi besar di kiri, kode negara dan perisai klub di
## bawahnya, figur pemain fiktif di kanan, nama, gaya, enam statistik.
class KartuPemain extends Control:
	var item := {}
	var dimiliki := true
	var ringkas := false
	var pameran := false   # card unggulan hero: tanpa tanda punya atau belum
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func atur(p_item: Dictionary, p_dimiliki := true, p_ringkas := false) -> void:
		item = p_item
		dimiliki = p_dimiliki
		ringkas = p_ringkas
		queue_redraw()
	func _bentuk(r: Rect2, skala := 1.0) -> PackedVector2Array:
		var c := r.get_center()
		var pts := PackedVector2Array()
		for p in [Vector2(0.09, 0.0), Vector2(0.91, 0.0), Vector2(1.0, 0.07),
				Vector2(1.0, 0.93), Vector2(0.91, 1.0), Vector2(0.09, 1.0),
				Vector2(0.0, 0.93), Vector2(0.0, 0.07)]:
			pts.append(c + (r.position + Vector2(p.x * r.size.x, p.y * r.size.y) - c) * skala)
		return pts
	func _teks(font: Font, pos: Vector2, teks: String, ukuran: float, warna: Color,
			rata := HORIZONTAL_ALIGNMENT_LEFT, lebar := -1.0) -> void:
		draw_string(font, pos, teks, rata, lebar, int(round(ukuran)), warna)
	func _draw() -> void:
		if item.is_empty() or size.x < 40.0:
			return
		var tingkat := String(item.get("tingkat", "biasa"))
		var aksen: Color = {"legenda": UI.EMAS, "epik": Color("b478ff"),
			"langka": UI.KUNYIT}.get(tingkat, UI.LANGIT)
		var dasar: Color = {"legenda": Color(0.23, 0.15, 0.02), "epik": Color(0.15, 0.05, 0.27),
			"langka": Color(0.02, 0.19, 0.25)}.get(tingkat, Color(0.04, 0.15, 0.29))
		var s := minf(size.x / 300.0, size.y / 420.0)
		var r := Rect2((size - Vector2(300, 420) * s) * 0.5, Vector2(300, 420) * s)
		var o := r.position
		# Badan card: dasar tingkat, cahaya atas, gelap bawah, bingkai dalam.
		draw_colored_polygon(_bentuk(r), dasar)
		draw_colored_polygon(PackedVector2Array([o + Vector2(27, 0) * s, o + Vector2(273, 0) * s,
			o + Vector2(300, 29) * s, o + Vector2(300, 150) * s, o + Vector2(0, 210) * s,
			o + Vector2(0, 29) * s]), Color(aksen, 0.20))
		draw_colored_polygon(PackedVector2Array([o + Vector2(0, 250) * s, o + Vector2(300, 205) * s,
			o + Vector2(300, 391) * s, o + Vector2(273, 420) * s, o + Vector2(27, 420) * s,
			o + Vector2(0, 391) * s]),
			Color(0, 0, 0, 0.34))
		for skala in [0.955, 0.90]:
			var garis_dalam := _bentuk(r, skala)
			garis_dalam.append(garis_dalam[0])
			draw_polyline(garis_dalam, Color(aksen, 0.45 if skala > 0.93 else 0.18), 2.0 * s, true)
		# Sinar arena di belakang figur, ujungnya tetap di dalam card.
		var pusat_fig := o + Vector2(196, 168) * s
		for i in 9:
			var a := -PI * 0.92 + PI * 0.84 * float(i) / 8.0
			draw_line(pusat_fig, pusat_fig + Vector2(cos(a), sin(a)) * 150.0 * s,
				Color(aksen, 0.13), 7.0 * s, true)
		var benih := PusatBenih.hitung(String(item.get("id", item.get("nama", "kartu"))))
		_figur(o, s, aksen, benih)
		# Rating, posisi, negara, klub: kolom kiri khas card pack.
		_teks(UI.JUDUL, o + Vector2(26, 80) * s, str(int(item.get("rating", 0))), 64 * s, UI.KAIN)
		_teks(UI.JUDUL, o + Vector2(28, 114) * s, String(item.get("posisi", "ALA")), 31 * s, aksen)
		draw_line(o + Vector2(28, 126) * s, o + Vector2(86, 126) * s, Color(aksen, 0.8), 3.0 * s, true)
		var chip_negara := Rect2(o + Vector2(28, 136) * s, Vector2(58, 28) * s)
		draw_rect(chip_negara, Color(0, 0, 0, 0.42))
		draw_rect(chip_negara, Color(UI.KAIN, 0.55), false, 1.5 * s)
		_teks(UI.badan(700), chip_negara.position + Vector2(0, 21) * s,
			String(item.get("kodeNegara", "ARU")), 19 * s, UI.KAIN,
			HORIZONTAL_ALIGNMENT_CENTER, chip_negara.size.x)
		# Perisai klub fiktif dengan inisial klub.
		var perisai := PackedVector2Array([o + Vector2(34, 176) * s, o + Vector2(80, 176) * s,
			o + Vector2(80, 208) * s, o + Vector2(57, 228) * s, o + Vector2(34, 208) * s])
		draw_colored_polygon(perisai, Color(aksen, 0.92))
		var inisial := ""
		for kata in String(item.get("julukanKlub", item.get("klub", "Kampung United"))).split(" "):
			if kata.length() > 0 and inisial.length() < 2:
				inisial += kata.left(1)
		_teks(UI.JUDUL, o + Vector2(34, 205) * s, inisial.to_upper(), 24 * s, UI.TINTA,
			HORIZONTAL_ALIGNMENT_CENTER, 46 * s)
		_teks(UI.badan(700), o + Vector2(14, 250) * s, String(item.get("negara", "")).to_upper(),
			15 * s, Color(UI.KAIN, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 86 * s)
		# Tingkat di kanan atas dan tanda punya.
		_teks(UI.badan(700), o + Vector2(150, 40) * s,
			String({"legenda": "LEGENDA", "epik": "EPIK", "langka": "LANGKA"}.get(tingkat, "BIASA")),
			19 * s, aksen, HORIZONTAL_ALIGNMENT_RIGHT, 128 * s)
		if dimiliki and not pameran:
			var c := o + Vector2(262, 66) * s
			draw_circle(c, 15 * s, UI.DAUN)
			draw_polyline(PackedVector2Array([c + Vector2(-7, 0) * s, c + Vector2(-2, 6) * s,
				c + Vector2(8, -6) * s]), UI.TINTA, 4.0 * s, true)
		# Nama dan gaya di pita tengah.
		draw_line(o + Vector2(30, 288) * s, o + Vector2(270, 288) * s, Color(aksen, 0.85), 2.5 * s, true)
		var nama := String(item.get("nama", "")).to_upper()
		var ukuran_nama := 34.0 if nama.length() <= 15 else (29.0 if nama.length() <= 19 else 24.0)
		_teks(UI.JUDUL, o + Vector2(15, 322) * s, nama, ukuran_nama * s, UI.KAIN,
			HORIZONTAL_ALIGNMENT_CENTER, 270 * s)
		var sub_kartu := String(item.get("nilai", ""))
		if sub_kartu == "":
			sub_kartu = String(item.get("gaya", ""))
		_teks(UI.badan(700), o + Vector2(15, 344) * s,
			sub_kartu, 15 * s, aksen, HORIZONTAL_ALIGNMENT_CENTER, 270 * s)
		if ringkas:
			_bintang(o, s, aksen, tingkat, 382.0)
		else:
			# Enam statistik dua kolom seperti card FIFA.
			var st: Dictionary = item.get("statistik", {})
			var baris_stat := [["lari", "LARI"], ["gocek", "GOCEK"], ["tembak", "TEMBAK"],
				["jaga", "JAGA"], ["oper", "OPER"], ["fisik", "FISIK"]]
			for i in baris_stat.size():
				var x := 52.0 if i % 2 == 0 else 168.0
				var y := 368.0 + 25.0 * float(i / 2)
				_teks(UI.JUDUL, o + Vector2(x, y) * s, str(int(st.get(baris_stat[i][0], 60))),
					25 * s, UI.KAIN)
				_teks(UI.badan(700), o + Vector2(x + 40, y) * s, baris_stat[i][1], 18 * s,
					Color(UI.KAIN, 0.82))
		# Bingkai luar paling akhir supaya tepi bersih.
		var tepi := _bentuk(r)
		tepi.append(tepi[0])
		draw_polyline(tepi, aksen, 3.5 * s, true)
		if not dimiliki and not pameran:
			draw_colored_polygon(_bentuk(r), Color(0.01, 0.02, 0.05, 0.52))
			var pita := Rect2(o + Vector2(0, 188) * s, Vector2(300, 40) * s)
			draw_rect(pita, Color(UI.CABAI, 0.92))
			_teks(UI.JUDUL, pita.position + Vector2(0, 29) * s, "BELUM PUNYA", 26 * s, UI.KAIN,
				HORIZONTAL_ALIGNMENT_CENTER, pita.size.x)
	func _bintang(o: Vector2, s: float, aksen: Color, tingkat: String, y: float) -> void:
		var banyak: int = {"biasa": 2, "langka": 3, "epik": 4, "legenda": 5}.get(tingkat, 2)
		for i in banyak:
			var c := o + Vector2(150 + (float(i) - float(banyak - 1) * 0.5) * 30.0, y) * s
			var pts := PackedVector2Array()
			for j in 10:
				var a := -PI * 0.5 + TAU * float(j) / 10.0
				pts.append(c + Vector2(cos(a), sin(a)) * (13.0 if j % 2 == 0 else 5.5) * s)
			draw_colored_polygon(pts, aksen)
	func _figur(o: Vector2, s: float, aksen: Color, benih: int) -> void:
		var kulit: Color = [Color("f2c49b"), Color("d99a68"), Color("a96a42"), Color("7a4a2b")][benih % 4]
		var rambut: Color = [Color("16100c"), Color("2c1c10"), Color("4a2c14"), Color("0d0d12")][(benih / 4) % 4]
		var seragam: Color = [Color("e33b3b"), Color("2477e0"), Color("1fae62"), Color("ff7a1a"),
			Color("7c4dff"), Color("00a8a8"), Color("e84393"), Color("f2b705")][(benih / 16) % 8]
		if String(item.get("posisi", "")) == "GK":
			seragam = Color("111827")
		var cx := 196.0
		# Kaki dan sepatu lebih dulu, badan menutup pangkalnya.
		draw_line(o + Vector2(cx - 24, 248) * s, o + Vector2(cx - 38, 286) * s, kulit, 17 * s, true)
		draw_line(o + Vector2(cx + 24, 248) * s, o + Vector2(cx + 52, 278) * s, kulit, 17 * s, true)
		draw_line(o + Vector2(cx - 33, 272) * s, o + Vector2(cx - 38, 286) * s, seragam, 15 * s, true)
		draw_line(o + Vector2(cx + 43, 266) * s, o + Vector2(cx + 52, 278) * s, seragam, 15 * s, true)
		draw_circle(o + Vector2(cx - 42, 289) * s, 10 * s, UI.KAIN)
		draw_circle(o + Vector2(cx + 58, 281) * s, 10 * s, UI.KAIN)
		# Lengan: kiper tangan naik, pemain lain pose lari.
		var kiper := String(item.get("posisi", "")) == "GK"
		var tangan_kiri := Vector2(cx - 78, 132) if kiper else Vector2(cx - 72, 218)
		var tangan_kanan := Vector2(cx + 82, 124) if kiper else Vector2(cx + 74, 178)
		draw_line(o + Vector2(cx - 42, 148) * s, o + tangan_kiri * s, kulit, 16 * s, true)
		draw_line(o + Vector2(cx + 42, 148) * s, o + tangan_kanan * s, kulit, 16 * s, true)
		draw_circle(o + Vector2(cx - 46, 150) * s, 19 * s, seragam)
		draw_circle(o + Vector2(cx + 46, 150) * s, 19 * s, seragam)
		if kiper:
			draw_circle(o + tangan_kiri * s, 16 * s, aksen)
			draw_circle(o + tangan_kanan * s, 16 * s, aksen)
		else:
			draw_circle(o + tangan_kiri * s, 10 * s, kulit)
			draw_circle(o + tangan_kanan * s, 10 * s, kulit)
		# Seragam, garis dada, celana, nomor punggung depan.
		draw_colored_polygon(PackedVector2Array([o + Vector2(cx - 48, 132) * s,
			o + Vector2(cx + 48, 132) * s, o + Vector2(cx + 40, 222) * s,
			o + Vector2(cx - 40, 222) * s]), seragam)
		draw_colored_polygon(PackedVector2Array([o + Vector2(cx - 48, 132) * s,
			o + Vector2(cx - 12, 132) * s, o + Vector2(cx + 18, 222) * s,
			o + Vector2(cx - 18, 222) * s]), Color(1, 1, 1, 0.20))
		draw_line(o + Vector2(cx - 44, 162) * s, o + Vector2(cx + 44, 162) * s,
			Color(1, 1, 1, 0.85), 6 * s, true)
		_teks(UI.JUDUL, o + Vector2(cx - 30, 208) * s, str(benih % 89 + 2),
			42 * s, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER, 60 * s)
		draw_colored_polygon(PackedVector2Array([o + Vector2(cx - 40, 222) * s,
			o + Vector2(cx + 40, 222) * s, o + Vector2(cx + 44, 260) * s,
			o + Vector2(cx + 8, 260) * s, o + Vector2(cx, 240) * s,
			o + Vector2(cx - 8, 260) * s, o + Vector2(cx - 44, 260) * s]), Color("101820"))
		# Kepala dan rambut fiktif, gaya rambut berganti menurut benih.
		var kepala := o + Vector2(cx, 96) * s
		draw_rect(Rect2(o + Vector2(cx - 11, 116) * s, Vector2(22, 20) * s), kulit)
		draw_circle(kepala, 27 * s, kulit)
		match (benih / 128) % 4:
			0:
				draw_arc(kepala + Vector2(0, -4) * s, 26 * s, PI, TAU, 24, rambut, 15 * s, true)
			1:
				draw_rect(Rect2(kepala + Vector2(-9, -42) * s, Vector2(18, 24) * s), rambut)
				draw_arc(kepala + Vector2(0, -4) * s, 26 * s, PI * 1.05, PI * 1.95, 20, rambut, 10 * s, true)
			2:
				draw_arc(kepala + Vector2(0, -2) * s, 27 * s, PI * 0.95, PI * 2.05, 24, rambut, 18 * s, true)
				draw_line(kepala + Vector2(-25, 0) * s, kepala + Vector2(-25, 30) * s, rambut, 11 * s, true)
				draw_line(kepala + Vector2(25, 0) * s, kepala + Vector2(25, 30) * s, rambut, 11 * s, true)
			_:
				draw_arc(kepala + Vector2(0, -8) * s, 24 * s, PI * 1.1, PI * 1.9, 18, rambut, 8 * s, true)
		draw_circle(kepala + Vector2(-9, 2) * s, 2.6 * s, UI.TINTA)
		draw_circle(kepala + Vector2(9, 2) * s, 2.6 * s, UI.TINTA)
		draw_arc(kepala + Vector2(0, 8) * s, 9 * s, PI * 0.15, PI * 0.85, 12, Color("7a3b2e"), 3 * s, true)
		# Bola futsal di kaki kanan.
		var bola := o + Vector2(cx + 76, 282) * s
		draw_circle(bola, 19 * s, UI.KAIN)
		draw_circle(bola, 7 * s, UI.TINTA)
		for i in 5:
			var a := TAU * float(i) / 5.0
			draw_circle(bola + Vector2(cos(a), sin(a)) * 13 * s, 3.4 * s, UI.TINTA)

## Pembantu benih untuk kelas dalam, satu rumus dengan _benih.
class PusatBenih:
	static func hitung(teks: String) -> int:
		var n := 7
		for i in teks.length():
			n = (n * 31 + teks.unicode_at(i)) % 1000003
		return n

var _panggung: PanggungGacha
var _tombol_putar: Array = []

func _gacha() -> void:
	var g: Dictionary = _data.get("gacha", {})
	if g.is_empty():
		_kosong("gacha", "Gacha belum dibuka", "Isi gacha diatur dari panel admin HAQ Studio.")
		return
	var peluang: Dictionary = g.get("peluang", {})
	var harga := int(g.get("harga", 100))
	var aktif := bool(_data.get("aktif", true))
	var pity := int(_data.get("pity", 0))
	var pity_target := maxi(int(g.get("pityTarget", 25)), 1)
	var sisa_pity := maxi(pity_target - pity, 0)
	var isi_gacha: Array = g.get("isi", [])
	var koleksi: Array = _data.get("koleksi", [])
	var punya := 0
	for item in isi_gacha:
		if String(item.get("id", "")) in koleksi:
			punya += 1

	# Panggung utama: kipas tiga card unggulan di kiri, buka pack di kanan.
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", Kaca.buat({"miring": 10.0,
		"sudut": [18.0, 18.0, 18.0, 18.0], "tepi": Color(UI.EMAS, 0.9), "tebal": 2.0,
		"pijar": 6.0, "atas": Color(0.05, 0.14, 0.16, 0.96),
		"bawah": Color(0.015, 0.04, 0.08, 0.97)}).isian(0, 0))
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.clip_contents = true
	_isi.add_child(hero)
	_kartu_semua.append(hero)
	var sempit := w < 980.0
	var susun: BoxContainer = kolom(0) if sempit else baris(0)
	hero.add_child(susun)
	var wadah_kipas := Control.new()
	wadah_kipas.custom_minimum_size = Vector2(0, 300) if sempit else Vector2(470, 386)
	wadah_kipas.size_flags_horizontal = Control.SIZE_EXPAND_FILL if sempit else Control.SIZE_FILL
	wadah_kipas.clip_contents = true
	susun.add_child(wadah_kipas)
	_panggung = PanggungGacha.new()
	_panggung.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panggung.modulate.a = 0.5
	wadah_kipas.add_child(_panggung)
	# Card unggulan rating tertinggi tiap tingkat atas, dikipas seperti
	# pack dibuka. Card tengah legenda paling depan dan paling besar.
	var unggulan: Array = []
	for tingkat in ["langka", "legenda", "epik"]:
		var terbaik := {}
		for item in isi_gacha:
			var data_item := _data_kartu(item)
			if String(data_item.get("tingkat", "")) == tingkat and \
					int(data_item.get("rating", 0)) > int(terbaik.get("rating", 0)):
				terbaik = data_item
		if not terbaik.is_empty():
			unggulan.append(terbaik)
	var lebar_card := 160.0 if sempit else 192.0
	var tinggi_card := lebar_card * 1.4
	for i in ([0, 2, 1] if unggulan.size() == 3 else range(unggulan.size())):
		var card := KartuPemain.new()
		card.atur(unggulan[i], String(unggulan[i].get("id", "")) in koleksi)
		card.pameran = true
		card.size = Vector2(lebar_card, tinggi_card)
		var geser := float(i - 1) * lebar_card * 0.64
		card.position = Vector2(300.0 + geser - lebar_card * 0.5,
			(386.0 - tinggi_card) * 0.5 + (0.0 if i == 1 else 22.0)) if not sempit else \
			Vector2(w * 0.5 + geser - lebar_card * 0.5, 28.0 + (0.0 if i == 1 else 18.0))
		card.pivot_offset = card.size * 0.5
		card.rotation = float(i - 1) * 0.13
		wadah_kipas.add_child(card)
	var kanan := kolom(12)
	kanan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kanan.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bungkus_kanan := MarginContainer.new()
	bungkus_kanan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sisi in ["left", "right"]:
		bungkus_kanan.add_theme_constant_override("margin_" + sisi, 24)
	bungkus_kanan.add_theme_constant_override("margin_top", 20)
	bungkus_kanan.add_theme_constant_override("margin_bottom", 20)
	bungkus_kanan.add_child(kanan)
	susun.add_child(bungkus_kanan)

	var chip_baris := baris(8)
	chip_baris.add_child(_chip("LEGENDA GANG: PAHLAWAN", UI.DAUN))
	chip_baris.add_child(_chip("KOLEKSI %d DARI %d" % [punya, isi_gacha.size()], UI.KUNYIT))
	chip_baris.add_child(sela())
	var saldo := baris(7)
	var koin_ikon := UI.CoinIcon.new()
	koin_ikon.custom_minimum_size = Vector2(30, 30)
	koin_ikon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	saldo.add_child(koin_ikon)
	saldo.add_child(tulisan(_format_koin(Data.koin), 28, UI.EMAS, true))
	chip_baris.add_child(saldo)
	kanan.add_child(chip_baris)
	kanan.add_child(tulisan("Kartu Pahlawan", 44, UI.KAIN, true))
	kanan.add_child(paragraf(
		"Buka pack, kumpulkan card karangan terinspirasi nilai pahlawan dunia. Nama dan wajahnya fiktif, klubnya universitas fiktif. Koin hanya dari hasil main, card koleksi saja dan tidak mengubah kekuatan laga.", 17, UI.SAMAR))

	# Peluang sebagai batang sebanding, bukan empat kotak kaku.
	var batang_peluang := baris(3)
	batang_peluang.custom_minimum_size.y = 16
	for tingkat in ["biasa", "langka", "epik", "legenda"]:
		var seg := ColorRect.new()
		seg.color = _warna_tingkat(tingkat)
		seg.custom_minimum_size = Vector2(6, 16)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.size_flags_stretch_ratio = maxf(float(peluang.get(tingkat, 0)), 1.0)
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		batang_peluang.add_child(seg)
	kanan.add_child(batang_peluang)
	var legenda := baris(14)
	for tingkat in ["biasa", "langka", "epik", "legenda"]:
		var satu := baris(6)
		var titik := ColorRect.new()
		titik.color = _warna_tingkat(tingkat)
		titik.custom_minimum_size = Vector2(12, 12)
		titik.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		satu.add_child(titik)
		satu.add_child(tulisan("%s %d%%" % [_nama_tingkat(tingkat),
			int(peluang.get(tingkat, 0))], 16, UI.KAIN, true))
		legenda.add_child(satu)
	kanan.add_child(legenda)

	# Pity dibaca sebagai jarak menuju jaminan, bukan angka mentah.
	var pity_baris := baris(10)
	var pity_ikon := UI.icon("bintang", 26, UI.EMAS)
	pity_ikon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pity_baris.add_child(pity_ikon)
	var pity_teks := tulisan(
		"Pack berikut jaminan card Epik atau Legenda" if sisa_pity <= 1 else
		"%d pack lagi menuju jaminan card Epik atau Legenda" % sisa_pity, 18, UI.EMAS, true)
	pity_teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pity_teks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pity_baris.add_child(pity_teks)
	pity_baris.add_child(tulisan("%d/%d" % [pity, pity_target], 17, UI.SAMAR, true))
	kanan.add_child(pity_baris)
	var batang_pity := batang(clampf(float(pity) / float(pity_target), 0.0, 1.0), UI.EMAS, 10)
	kanan.add_child(batang_pity)
	kanan.add_child(paragraf(
		"Card duplikat kembali %d koin (20%% harga). Pity kembali ke nol sesudah dapat card Epik atau Legenda." % int(harga * 0.2),
		15, UI.SAMAR))

	_tombol_putar = []
	var tombol_baris := baris(12)
	var bisa_satu := aktif and (Online.gm or Data.koin >= harga)
	var bisa_sepuluh := aktif and (Online.gm or Data.koin >= harga * 10)
	var t1 := UI.button("Buka pack 1x  %d koin" % harga,
		UI.EMAS if bisa_satu else UI.REDUP, Vector2(240, 64), 21)
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t1.disabled = not bisa_satu
	t1.pressed.connect(func() -> void: _putar_gacha(1))
	tombol_baris.add_child(t1)
	var t10 := UI.button("Buka pack 10x  %d koin" % (harga * 10),
		UI.KUNYIT if bisa_sepuluh else UI.REDUP, Vector2(240, 64), 21)
	t10.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t10.disabled = not bisa_sepuluh
	t10.pressed.connect(func() -> void: _putar_gacha(10))
	tombol_baris.add_child(t10)
	_tombol_putar = [t1, t10]
	kanan.add_child(tombol_baris)
	if not aktif:
		kanan.add_child(paragraf("Gacha sedang tutup. Isinya diatur dari panel admin HAQ Studio.", 16, UI.CABAI))
	elif not bisa_satu:
		kanan.add_child(paragraf("Koin hasil main belum cukup. Main laga, misi, dan event untuk menambah koin.", 16, UI.CABAI))

	if not isi_gacha.is_empty():
		_judul_bagian("Koleksi card, %d dari %d terkumpul" % [punya, isi_gacha.size()], "gacha", UI.EMAS)
		var urut: Array = []
		for item in isi_gacha:
			urut.append(_data_kartu(item))
		urut.sort_custom(func(a, b): return int(a.get("rating", 0)) > int(b.get("rating", 0)))
		var gr := GridContainer.new()
		gr.columns = 4 if w >= 980.0 else 3
		gr.add_theme_constant_override("h_separation", 14)
		gr.add_theme_constant_override("v_separation", 14)
		gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_isi.add_child(gr)
		for item in urut:
			var dimiliki := String(item.get("id", "")) in koleksi
			var card := KartuPemain.new()
			card.atur(item, dimiliki)
			card.custom_minimum_size = Vector2(0, 330) if w >= 980.0 else Vector2(0, 300)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gr.add_child(card)
			_kartu_semua.append(card)

	# Hasil putaran terakhir tampil sebagai panggung reveal, bukan kartu teks.
	var daftar_hasil: Array = _data.get("hasil_daftar", [])
	if daftar_hasil.is_empty() and not (_data.get("hasil", {}) as Dictionary).is_empty():
		daftar_hasil = [_data["hasil"]]
	if not daftar_hasil.is_empty():
		_tampil_reveal(daftar_hasil, harga)

## Komunitas tahap aman: klub universitas fiktif sebagai identitas,
## komunitas pemain maksimal 30, papan pengumuman pengurus tersaring
## server, tanpa chat bebas baru dan tanpa data pribadi.
func _komunitas() -> void:
	var daftar: Array = _data.get("komunitas", [])
	var saya: Dictionary = _data.get("saya", {}) if _data.get("saya", {}) is Dictionary else {}
	var klub_daftar: Array = _data.get("klubUniversitas", [])
	_judul_bagian("Komunitas dan klub kampus fiktif", "teman", UI.KUNYIT)
	if saya.is_empty():
		_isi.add_child(_kartu("teman", UI.DAUN, "Belum punya komunitas",
			"Gabung komunitas terbuka atau buat komunitasmu sendiri. Maksimal 30 anggota, nama dan pengumuman tersaring aman anak, tanpa chat pribadi orang asing.",
			{"besar": true, "lencana": "AMAN ANAK"}))
	else:
		_isi.add_child(_kartu_komunitas(saya, true))
	if not klub_daftar.is_empty():
		_judul_bagian("Klub universitas fiktif", "piala", UI.EMAS)
		var gk := _grid()
		for i in klub_daftar.size():
			var k: Dictionary = klub_daftar[i]
			gk.add_child(_kartu("piala", WARNA[i % WARNA.size()],
				String(k.get("nama", "")), "%s, %s. Gaya: %s." % [
					String(k.get("julukan", "")), String(k.get("kota", "")),
					String(k.get("gaya", ""))],
				{"lencana": String(k.get("singkat", ""))}))
	if saya.is_empty():
		_judul_bagian("Buat komunitas", "bintang", UI.DAUN)
		_isi.add_child(_form_komunitas(klub_daftar))
	_judul_bagian("Komunitas pemain", "dunia", UI.LANGIT)
	var lain: Array = daftar.filter(func(k): return not bool(k.get("anggotaSaya", false)))
	if lain.is_empty():
		_isi.add_child(_kartu("dunia", UI.LANGIT,
			"Belum ada komunitas lain" if not saya.is_empty() else "Belum ada komunitas",
			"Komunitas terbuka pemain lain akan tampil di sini." if not saya.is_empty()
			else "Jadi yang pertama membuat komunitas untuk kawan mabar dan jadwal main bareng."))
	else:
		var g := _grid()
		for k in lain:
			g.add_child(_kartu_komunitas(k, false, not saya.is_empty()))

func _kartu_komunitas(k: Dictionary, milik_saya: bool, sudah_punya := false) -> PanelContainer:
	var klub: Dictionary = k.get("klub", {}) if k.get("klub", {}) is Dictionary else {}
	var id_kom := String(k.get("id", ""))
	var peran := String(k.get("peranSaya", ""))
	var isi_teks := String(k.get("deskripsi", ""))
	if isi_teks == "":
		isi_teks = "Komunitas mabar yang sopan dan aman."
	isi_teks += "\n%s, %s." % [String(klub.get("nama", "Klub kampus fiktif")),
		String(klub.get("julukan", ""))]
	var papan: Array = k.get("papan", [])
	if not papan.is_empty():
		isi_teks += "\nPapan: " + String((papan[0] as Dictionary).get("isi", ""))
	var opsi := {"lencana": "%d/%d ANGGOTA" % [int(k.get("jumlahAnggota", 0)),
			int(k.get("batasAnggota", 30))],
		"besar": milik_saya,
		"progres": Vector2(int(k.get("jumlahAnggota", 0)), int(k.get("batasAnggota", 30))),
		"progres_teks": "Terbuka" if bool(k.get("terbuka", true)) else "Tertutup"}
	if milik_saya:
		var semua_anggota: Array = k.get("anggota", [])
		var nama_anggota: Array = []
		for a in semua_anggota.slice(0, 12):
			nama_anggota.append("%s (%s%s)" % [String(a.get("username", "")),
				String(a.get("peran", "anggota")),
				", online" if bool(a.get("online", false)) else ""])
		isi_teks += "\nAnggota: " + ", ".join(nama_anggota)
		if semua_anggota.size() > 12:
			isi_teks += ", dan %d kawan lain" % (semua_anggota.size() - 12)
		opsi["tombol"] = "Keluar komunitas"
		opsi["warna_tombol"] = UI.CABAI
		opsi["tekan"] = func() -> void: _aksi_komunitas("keluar", id_kom)
	else:
		var penuh := int(k.get("jumlahAnggota", 0)) >= int(k.get("batasAnggota", 30))
		opsi["tombol"] = "Sudah punya komunitas" if sudah_punya else \
			"Penuh" if penuh else "Gabung" if bool(k.get("terbuka", true)) else "Tertutup"
		opsi["mati"] = sudah_punya or penuh or not bool(k.get("terbuka", true))
		opsi["warna_tombol"] = UI.DAUN
		opsi["tekan"] = func() -> void: _aksi_komunitas("gabung", id_kom)
	var kartu := _kartu("teman", UI.DAUN if milik_saya else UI.LANGIT,
		String(k.get("nama", "Komunitas")), isi_teks, opsi)
	if milik_saya and peran == "ketua":
		var v_atur := kartu.get_child(0) as VBoxContainer
		var b_atur := UI.button("Tutup gabung" if bool(k.get("terbuka", true)) else "Buka gabung",
			Color.WHITE, Vector2(190, 50), 17)
		b_atur.pressed.connect(func() -> void: _atur_komunitas(id_kom, not bool(k.get("terbuka", true))))
		var baris_atur := baris(0)
		baris_atur.alignment = BoxContainer.ALIGNMENT_END
		baris_atur.add_child(b_atur)
		v_atur.add_child(baris_atur)
	if milik_saya and peran in ["ketua", "wakil"]:
		var v := kartu.get_child(0) as VBoxContainer
		var e := LineEdit.new()
		e.placeholder_text = "Tulis pengumuman sopan untuk anggota"
		e.max_length = 240
		e.custom_minimum_size = Vector2(0, 54)
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.isian(e, 19)
		v.add_child(e)
		var b := UI.button("Kirim ke papan", UI.EMAS, Vector2(220, 52), 18)
		b.pressed.connect(func() -> void: _aksi_komunitas("papan", id_kom, e.text))
		var baris_t := baris(0)
		baris_t.alignment = BoxContainer.ALIGNMENT_END
		baris_t.add_child(b)
		v.add_child(baris_t)
	elif not milik_saya:
		var v := kartu.get_child(0) as VBoxContainer
		var b := UI.button("Lapor", Color.WHITE, Vector2(130, 48), 17)
		b.pressed.connect(func() -> void: _aksi_komunitas("lapor", id_kom))
		var baris_t := baris(0)
		baris_t.alignment = BoxContainer.ALIGNMENT_END
		baris_t.add_child(b)
		v.add_child(baris_t)
	return kartu

func _form_komunitas(klub_daftar: Array) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 10.0,
		"sudut": [16.0, 16.0, 16.0, 16.0], "tepi": Color(UI.DAUN, 0.85), "tebal": 2.0,
		"pijar": 4.0, "atas": Color(UI.DAUN.darkened(0.62), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(18, 16))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := kolom(10)
	p.add_child(v)
	var nama := LineEdit.new()
	nama.placeholder_text = "Nama komunitas, contoh Gang Fajar FC"
	nama.max_length = 32
	nama.custom_minimum_size = Vector2(0, 56)
	UI.isian(nama, 20)
	v.add_child(nama)
	var deskripsi := LineEdit.new()
	deskripsi.placeholder_text = "Deskripsi singkat, tanpa kontak atau tautan"
	deskripsi.max_length = 160
	deskripsi.custom_minimum_size = Vector2(0, 56)
	UI.isian(deskripsi, 19)
	v.add_child(deskripsi)
	var pilih := OptionButton.new()
	pilih.custom_minimum_size = Vector2(0, 56)
	pilih.add_theme_font_size_override("font_size", 19)
	for k in klub_daftar:
		pilih.add_item(String(k.get("nama", "Klub kampus fiktif")))
	v.add_child(pilih)
	var terbuka := CheckBox.new()
	terbuka.text = "Terbuka, pemain lain boleh gabung"
	terbuka.button_pressed = true
	terbuka.add_theme_font_size_override("font_size", 18)
	terbuka.add_theme_color_override("font_color", UI.KAIN)
	v.add_child(terbuka)
	var b := UI.button("Buat komunitas", UI.DAUN, Vector2(240, 58), 20)
	b.pressed.connect(func() -> void:
		var klub_id := ""
		if pilih.selected >= 0 and pilih.selected < klub_daftar.size():
			klub_id = String((klub_daftar[pilih.selected] as Dictionary).get("id", ""))
		_buat_komunitas(nama.text, deskripsi.text, klub_id, terbuka.button_pressed))
	var baris_t := baris(0)
	baris_t.alignment = BoxContainer.ALIGNMENT_END
	baris_t.add_child(b)
	v.add_child(baris_t)
	_kartu_semua.append(p)
	return p

func _buat_komunitas(nama: String, deskripsi: String, klub_id: String, terbuka: bool) -> void:
	if nama.strip_edges().length() < 3:
		app.toast("Nama komunitas minimal 3 huruf")
		return
	if not _mulai_aksi():
		return
	var r := await Online.buat_komunitas(nama.strip_edges(), deskripsi.strip_edges(), klub_id, terbuka)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	app.toast("Komunitas dibuat, selamat datang ketua" if bool(r.get("ok", false))
		else Online.pesan_galat(String(r.get("error", ""))))
	if bool(r.get("ok", false)):
		_muat()

func _atur_komunitas(id_kom: String, terbuka: bool) -> void:
	if not _mulai_aksi():
		return
	var r := await Online.atur_komunitas(id_kom, terbuka)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	app.toast("Komunitas dibuka untuk gabung" if terbuka else "Komunitas ditutup untuk gabung baru"
		if bool(r.get("ok", false)) else Online.pesan_galat(String(r.get("error", ""))))
	if bool(r.get("ok", false)):
		_muat()

func _aksi_komunitas(aksi: String, id_kom: String, isi := "") -> void:
	if not _mulai_aksi():
		return
	var r: Dictionary
	match aksi:
		"gabung": r = await Online.gabung_komunitas(id_kom)
		"keluar": r = await Online.keluar_komunitas(id_kom)
		"papan": r = await Online.papan_komunitas(id_kom, isi.strip_edges())
		_: r = await Online.lapor_komunitas(id_kom)
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	var pesan: String = {"gabung": "Kamu bergabung ke komunitas",
		"keluar": "Kamu keluar dari komunitas",
		"papan": "Pengumuman tampil di papan komunitas",
		"lapor": "Laporan terkirim, terima kasih"}.get(aksi, "Berhasil")
	app.toast(pesan if bool(r.get("ok", false))
		else Online.pesan_galat(String(r.get("error", ""))))
	if bool(r.get("ok", false)) and aksi != "lapor":
		_muat()


func _format_koin(n: int) -> String:
	var s := str(absi(n))
	var hasil := ""
	while s.length() > 3:
		hasil = "." + s.right(3) + hasil
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + hasil

## Reveal pack: layar gelap, card besar membalik dan membesar memantul,
## kilau di belakangnya. Kurangi gerak cukup memudar tanpa membesar.
func _tampil_reveal(daftar: Array, harga: int) -> void:
	var terbaik := "biasa"
	var peringkat := {"biasa": 0, "langka": 1, "epik": 2, "legenda": 3}
	var total_kembali := 0
	for h in daftar:
		var tingkat := String((h.get("item", {}) as Dictionary).get("tingkat", "biasa"))
		if int(peringkat.get(tingkat, 0)) > int(peringkat.get(terbaik, 0)):
			terbaik = tingkat
		total_kembali += int(h.get("kembaliKoin", 0))
	var warna := _warna_tingkat(terbaik)
	var lapis := Control.new()
	lapis.set_anchors_preset(Control.PRESET_FULL_RECT)
	lapis.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(lapis)
	var gelap := ColorRect.new()
	gelap.color = Color(0.01, 0.02, 0.05, 0.82)
	gelap.set_anchors_preset(Control.PRESET_FULL_RECT)
	lapis.add_child(gelap)
	var panggung := PanggungGacha.new()
	panggung.sorot = warna
	panggung.putar = 0.35
	panggung.set_anchors_preset(Control.PRESET_FULL_RECT)
	panggung.modulate.a = 0.55
	lapis.add_child(panggung)

	var lebar := minf(560.0, w - 64.0) if daftar.size() == 1 else minf(920.0, w - 64.0)
	var kartu := PanelContainer.new()
	kartu.add_theme_stylebox_override("panel", Kaca.buat({"miring": 10.0,
		"sudut": [20.0, 20.0, 20.0, 20.0], "tepi": Color(warna, 0.95), "tebal": 2.5,
		"pijar": 8.0, "atas": Color(warna.darkened(0.68), 0.97),
		"bawah": Color(0.015, 0.04, 0.08, 0.98)}).isian(28, 24))
	var tinggi_kartu := 640.0 if daftar.size() == 1 else 620.0
	tinggi_kartu = minf(tinggi_kartu, h - 32.0)
	kartu.custom_minimum_size = Vector2(lebar, tinggi_kartu)
	kartu.size = Vector2(lebar, tinggi_kartu)
	kartu.position = Vector2((w - lebar) * 0.5, (h - tinggi_kartu) * 0.5)
	kartu.pivot_offset = kartu.size * 0.5
	lapis.add_child(kartu)
	var v := kolom(10)
	kartu.add_child(v)
	var card_besar: KartuPemain = null
	if daftar.size() == 1:
		var h: Dictionary = daftar[0]
		var item := _data_kartu(h.get("item", {}))
		var lencana_baris := baris(8)
		lencana_baris.alignment = BoxContainer.ALIGNMENT_CENTER
		lencana_baris.add_child(_chip(
			"DUPLIKAT, KEMBALI %d KOIN" % int(h.get("kembaliKoin", 0))
			if bool(h.get("duplikat", false)) else "CARD BARU DI KOLEKSIMU",
			UI.CABAI if bool(h.get("duplikat", false)) else UI.DAUN))
		v.add_child(lencana_baris)
		card_besar = KartuPemain.new()
		card_besar.atur(item, true)
		card_besar.custom_minimum_size = Vector2(300, 420)
		card_besar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(card_besar)
		if String(item.get("kisah", "")) != "":
			var kisah := paragraf(String(item["kisah"]) + " Klub: " + String(item.get("klub", "")) + ".", 16, UI.SAMAR)
			kisah.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(kisah)
	else:
		var judul := tulisan("Pack 10 card terbuka", 36, UI.KAIN, true)
		judul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(judul)
		var urut_hasil := daftar.duplicate()
		urut_hasil.sort_custom(func(a, b): return int(_data_kartu(a.get("item", {})).get("rating", 0)) \
			> int(_data_kartu(b.get("item", {})).get("rating", 0)))
		var gr := GridContainer.new()
		gr.columns = 5
		gr.add_theme_constant_override("h_separation", 10)
		gr.add_theme_constant_override("v_separation", 8)
		v.add_child(gr)
		for h in urut_hasil:
			var item := _data_kartu(h.get("item", {}))
			var sel := kolom(2)
			sel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var card := KartuPemain.new()
			card.atur(item, true, true)
			card.custom_minimum_size = Vector2(0, 196)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sel.add_child(card)
			var tg := tulisan("DUPLIKAT +%d" % int(h.get("kembaliKoin", 0))
				if bool(h.get("duplikat", false)) else "BARU", 13,
				UI.CABAI if bool(h.get("duplikat", false)) else UI.DAUN, true)
			tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sel.add_child(tg)
			gr.add_child(sel)
		if total_kembali > 0:
			var kembali := tulisan("Card duplikat kembali %d koin" % total_kembali, 17, UI.EMAS, true)
			kembali.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(kembali)
	var pity_kini := int(_data.get("pity", 0))
	var info := tulisan("Saldo %s koin, pity %d" % [_format_koin(Data.koin), pity_kini],
		16, UI.SAMAR, true)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var tombol_baris := baris(12)
	var lagi := UI.button("Buka pack lagi %d koin" % harga, UI.EMAS, Vector2(250, 60), 20)
	lagi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lagi.disabled = not Online.gm and Data.koin < harga
	lagi.pressed.connect(func() -> void:
		lapis.queue_free()
		_putar_gacha(1))
	tombol_baris.add_child(lagi)
	var tutup := UI.button("Tutup", Color.WHITE, Vector2(180, 60), 20)
	tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutup.pressed.connect(func() -> void:
		_data.erase("hasil")
		_data.erase("hasil_daftar")
		_gambar())
	tombol_baris.add_child(tutup)
	v.add_child(tombol_baris)
	# Kartu sudah di tengah dengan ukuran tetap, tinggal animasikan masuk.
	if Settings.kurangi_gerak:
		kartu.modulate.a = 0.0
		kartu.create_tween().tween_property(kartu, "modulate:a", 1.0, 0.15)
	else:
		kartu.modulate.a = 0.0
		kartu.scale = Vector2(0.72, 0.72)
		kartu.rotation = -0.035
		var tw := kartu.create_tween().set_parallel(true)
		tw.tween_property(kartu, "modulate:a", 1.0, 0.16)
		tw.tween_property(kartu, "scale", Vector2.ONE, 0.42) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(kartu, "rotation", 0.0, 0.42) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if card_besar != null and not Settings.kurangi_gerak:
		card_besar.pivot_offset = Vector2(150, 210)
		card_besar.scale = Vector2(0.02, 1.0)
		card_besar.create_tween().tween_property(card_besar, "scale", Vector2.ONE, 0.5) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
	Suara.main("naik" if terbaik in ["epik", "legenda"] else "koin", 0.8)

func _putar_gacha(jumlah := 1) -> void:
	var g: Dictionary = _data.get("gacha", {})
	var harga := int(g.get("harga", 100))
	if not bool(_data.get("aktif", true)):
		app.toast("Gacha sedang tutup. Coba lagi saat gacha dibuka.")
		return
	if not Online.gm and Data.koin < harga * jumlah:
		app.toast("Koin hasil main belum cukup untuk buka pack")
		return
	if not _mulai_aksi():
		return
	_data.erase("hasil")
	_data.erase("hasil_daftar")
	if is_instance_valid(_panggung):
		_panggung.putar = 1.0
	for t in _tombol_putar:
		if is_instance_valid(t):
			(t as Button).disabled = true
			(t as Button).text = "Membuka pack..."
	Suara.main("koin", 0.6)
	var daftar: Array = []
	var galat := ""
	for i in jumlah:
		var r := await Online.putar_gacha()
		if not is_instance_valid(self):
			_aksi_sibuk = false
			return
		if not bool(r.get("ok", false)):
			galat = String(r.get("error", ""))
			break
		if r["data"].has("saldoKoin"):
			Data.koin = int(r["data"]["saldoKoin"])
			Online.catat_versi_save(int(r["data"].get("saveVersion", Online.base_version)))
		else:
			Data.koin = Data.koin - harga + int(r["data"].get("kembaliKoin", 0))
		_data["pity"] = int(r["data"].get("pity", 0))
		_data["koleksi"] = r["data"].get("koleksi", [])
		daftar.append(r["data"])
	_aksi_sibuk = false
	if not is_instance_valid(self):
		return
	if daftar.is_empty():
		if is_instance_valid(_panggung):
			_panggung.putar = 0.0
		app.toast(Online.pesan_galat(galat))
		_gambar()
		return
	Data.simpan()
	Online.unggah_sekarang()
	_data["hasil_daftar"] = daftar
	_data["hasil"] = daftar[daftar.size() - 1]
	if galat != "":
		app.toast("Putaran berhenti di tengah: " + Online.pesan_galat(galat))
	_gambar()
