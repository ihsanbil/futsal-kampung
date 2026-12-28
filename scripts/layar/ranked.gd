extends "res://scripts/layar/dasar.gd"
## Menu Ranked sendiri, terpisah dari Main Bareng atas arahan IHSAN
## 27 Des 2026. Poin, tingkat, cari lawan sesama platform, aturan
## poin, dan papan peringkat terpisah PC dan HP. Seru-seruan tetap
## santai di Main Bareng. Keadaannya di app._ranked.
## Tampilan mengikuti kartu berikon beranda: kartu berwarna miring,
## ikon besar dalam lingkaran, judul dan keterangan rata kiri.

const ATAS := 104.0

func isi() -> void:
	var r: Dictionary = app._ranked
	# Sudah berpasangan dari antrean Ranked: lobi tinggal di menu
	# Ranked sendiri, bukan diarahkan ke Main Bareng Seru-seruan.
	if String(app._mabar.get("mode_online", "")) == "ranked" \
			and String(app._mabar.get("langkah", "")) in ["tuan", "tamu"]:
		kepala("Ranked", "Tanding berjenjang sesama %s, poin dipertaruhkan"
			% Online.nama_platform(Online.platform()))
		_lobi(String(app._mabar["langkah"]) == "tuan")
		petunjuk([["A", "Pilih"], ["B", "Kembali"]])
		return
	if String(r.get("akun", "")) != Online.username:
		r["akun"] = Online.username
		r["dimuat"] = false
		r["papan"] = []
		r["saya"] = {}
		r["profil"] = {}
		r["musim"] = {}
	if String(r.get("platform", "")) == "":
		r["platform"] = Online.platform()
	kepala("Ranked", "Tanding berjenjang sesama %s, biar adil" % Online.nama_platform(Online.platform()))
	# L1 dan R1 di stik tetap menggeser papan HP dan PC.
	_tab = [2, 0 if String(r["platform"]) == "mobile" else 1, func(i: int) -> void:
		r["platform"] = "mobile" if i == 0 else "pc"
		r["dimuat"] = false
		r["papan"] = []
		r["saya"] = {}
		r["pesan"] = ""
		ulang()]
	_kiri(r)
	_papan(r)
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])
	if not bool(r.get("dimuat", false)) and not bool(r.get("contoh", false)):
		r["dimuat"] = true
		_muat()

# ------------------------------------------------------------------ bahan kartu
## Lingkaran warna berisi ikon tinta, sama seperti kartu kelompok beranda.
func _lingkaran(warna: Color, ikon: String, ukuran: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(ukuran, ukuran)
	c.size = Vector2(ukuran, ukuran)
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.94)
	ls.set_corner_radius_all(int(ukuran * 0.5))
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.size = Vector2(ukuran, ukuran)
	c.add_child(lingkaran)
	if ikon != "":
		var ic := UI.icon(ikon, int(ukuran * 0.62), UI.TINTA)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(ukuran * 0.19, ukuran * 0.19)
		c.add_child(ic)
	return c

## Panel kartu berwarna di rect tetap, isi ditaruh manual oleh pemanggil.
func _kartu(r: Rect2, warna: Color, kuat := false) -> Panel:
	# Panel biasa, bukan PanelContainer: isi ditaruh manual per posisi.
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({
		"miring": 10.0, "sudut": [16.0, 16.0, 16.0, 16.0],
		"tepi": Color(warna, 0.9 if kuat else 0.55), "tebal": 2.0 if kuat else 1.5,
		"pijar": 5.0 if kuat else 0.0,
		"atas": Color(warna.darkened(0.62), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)}))
	taruh(p, r.position, r.size)
	return p

func _teks(induk: Control, t: String, ukuran: int, warna: Color, pos: Vector2,
		lebar: float, judul := false) -> Label:
	var l := tulisan(t, ukuran, warna, judul)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	l.size = Vector2(lebar, ukuran + 10)
	l.clip_text = true
	induk.add_child(l)
	return l

# ------------------------------------------------------------------ kolom kiri
func _kiri(r: Dictionary) -> void:
	var lb := clampf((w - TEPI * 2.0 - 16.0) * 0.34, 340.0, 430.0)
	var bawah := h - 38.0
	var plat := Online.nama_platform(Online.platform())
	var saya: Dictionary = r.get("saya", {})
	var profil: Dictionary = r.get("profil", {})
	var poin := int(profil.get("poin", saya.get("poin", 1000)))
	var tingkat := String(profil.get("tingkat", saya.get("tingkat", "Gang")))
	var ada_pesan := String(r.get("pesan", "")) != ""
	var perlu_masuk := not Online.sudah_masuk()
	# Tinggi dasar tiap kartu; sisa ruang layar dibagi ke kartu tingkat
	# dan statistik supaya tidak ada panel kosong raksasa.
	var sisa := (bawah - ATAS) - (120.0 + 84.0 + 72.0 + 36.0
		+ (56.0 if ada_pesan else 0.0) + (76.0 if perlu_masuk else 0.0) + 308.0)
	var hero_h := 120.0 + maxf(0.0, sisa) * 0.35
	var stat_h := 84.0 + maxf(0.0, sisa) * 0.2
	var y := ATAS
	# Kartu tingkat: ikon piala besar, tingkat dan poin rata kiri.
	var hero := _kartu(Rect2(TEPI, y, lb, hero_h), UI.EMAS, true)
	var ling := _lingkaran(UI.EMAS, "piala", 86.0)
	ling.position = Vector2(24, (hero_h - 86.0) * 0.5)
	hero.add_child(ling)
	var tx := 130.0
	_teks(hero, "RANKED %s" % plat.to_upper(), 17, UI.EMAS, Vector2(tx, hero_h * 0.5 - 52), lb - tx - 18, true)
	_teks(hero, tingkat.to_upper(), 42, UI.KAIN, Vector2(tx, hero_h * 0.5 - 30), lb - tx - 18, true)
	var peringkat = saya.get("peringkat", null)
	_teks(hero, "%d poin%s" % [poin, ", peringkat #%d" % int(peringkat) if peringkat != null else ""],
		23, UI.EMAS, Vector2(tx, hero_h * 0.5 + 22), lb - tx - 18, true)
	y += hero_h + 12.0
	# Statistik menang, kalah, seri sebagai tiga kartu berwarna.
	var stats := [["Menang", int(profil.get("menang", saya.get("menang", 0))), UI.DAUN, "cek"],
		["Kalah", int(profil.get("kalah", saya.get("kalah", 0))), UI.CABAI, "silang"],
		["Seri", int(profil.get("seri", saya.get("seri", 0))), UI.LANGIT, "jeda"]]
	var sw := (lb - 20.0) / 3.0
	for i in stats.size():
		var s: Array = stats[i]
		var kartu := _kartu(Rect2(TEPI + i * (sw + 10.0), y, sw, stat_h), s[2])
		var ic := _lingkaran(s[2], String(s[3]), 40.0)
		ic.position = Vector2(sw - 54, 12)
		kartu.add_child(ic)
		_teks(kartu, str(int(s[1])), 38, UI.KAIN, Vector2(16, stat_h - 78), sw - 70, true)
		_teks(kartu, String(s[0]).to_upper(), 16, s[2], Vector2(17, stat_h - 34), sw - 30, true)
	y += stat_h + 12.0
	# Aksi utama paling menonjol, sesudahnya masuk bila belum masuk.
	var b := tombol_utama("Cari lawan sesama %s" % plat, "Ranked dipisah per platform, biar adil", _antre, 72.0)
	b.tooltip_text = "Ranked dipisah per platform: PC lawan PC, HP lawan HP"
	b.disabled = bool(r.get("sibuk", false)) or perlu_masuk
	taruh(b, Vector2(TEPI, y), Vector2(lb, 72))
	y += 84.0
	if perlu_masuk:
		var masuk := UI.button("Masuk / Daftar", UI.KUNYIT, Vector2(lb - 48, 58), 21)
		masuk.pressed.connect(func() -> void: app.buka_akun("ranked"))
		taruh(masuk, Vector2(TEPI, y), Vector2(lb, 58))
		y += 70.0
	if ada_pesan:
		var strip := _kartu(Rect2(TEPI, y, lb, 50), Color("ff8a70"))
		var p := paragraf(String(r["pesan"]), 16, Color("ffb59f"))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.position = Vector2(18, 6)
		p.size = Vector2(lb - 36, 40)
		strip.add_child(p)
		y += 62.0
	_aturan(r, Rect2(TEPI, y, lb, bawah - y))

func _aturan(r: Dictionary, rect: Rect2) -> void:
	var kartu := _kartu(rect, UI.KUNYIT)
	var v := kolom(9)
	v.position = Vector2(20, 14)
	v.size = Vector2(rect.size.x - 40, rect.size.y - 26)
	kartu.add_child(v)
	var kepala_baris := baris(10)
	kepala_baris.add_child(_lingkaran(UI.KUNYIT, "aturan", 42.0))
	var jt := tulisan("ATURAN POIN", 21, UI.KAIN, true)
	jt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala_baris.add_child(jt)
	v.add_child(kepala_baris)
	# Chip poin menang, kalah, seri sejajar supaya cepat dibaca.
	var chips := baris(8)
	for c in [["+25 Menang", UI.DAUN], ["-20 Kalah", UI.CABAI], ["+5 Seri", UI.LANGIT]]:
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", Kaca.buat({
			"sudut": [8.0, 8.0, 8.0, 8.0], "tepi": Color(c[1], 0.7), "tebal": 1.5,
			"atas": Color(c[1].darkened(0.68), 0.9), "bawah": Color(0.02, 0.05, 0.09, 0.9)}).isian(6, 7))
		var l := tulisan(String(c[0]), 17, UI.KAIN, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(l)
		chips.add_child(chip)
	v.add_child(chips)
	v.add_child(paragraf("Tingkat naik dari Gang, Kampung, Kecamatan, Kota, sampai Nusantara. Putus di tengah laga berarti kalah.", 16, UI.SAMAR))
	var musim: Dictionary = r.get("musim", {})
	if not musim.is_empty():
		v.add_child(garis())
		var mb := baris(10)
		mb.add_child(_lingkaran(UI.EMAS, "kalender", 42.0))
		var mv := kolom(2)
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.add_child(tulisan(String(musim.get("nama", "Musim ranked")), 19, UI.EMAS, true))
		mv.add_child(paragraf("%s sampai %s. Hadiah tingkatmu %d koin masuk kotak hadiah sesudah musim selesai." % [
			Time.get_date_string_from_unix_time(int(int(musim.get("mulai", 0)) / 1000)),
			Time.get_date_string_from_unix_time(int(int(musim.get("selesai", 0)) / 1000)),
			int(r.get("hadiah_musim", 0))], 15, UI.SAMAR))
		mb.add_child(mv)
		v.add_child(mb)
		if bool(r.get("bisa_klaim_musim", false)):
			var klaim := UI.button("Ambil hadiah musim", UI.EMAS, Vector2(0, 50), 19)
			klaim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			klaim.pressed.connect(_klaim_musim)
			v.add_child(klaim)

# ------------------------------------------------------------------ papan peringkat
func _papan(r: Dictionary) -> void:
	var lb := clampf((w - TEPI * 2.0 - 16.0) * 0.34, 340.0, 430.0)
	var x := TEPI + lb + 16.0
	var lebar := w - TEPI - x
	var bawah := h - 38.0
	var v := panel(Rect2(x, ATAS, lebar, bawah - ATAS), "", {"tepi": Color(UI.KUNYIT, 0.45)}, 10)
	# Kepala papan: judul rata kiri, pilihan papan HP dan PC di kanan.
	var kepala_baris := baris(12)
	kepala_baris.add_child(_lingkaran(UI.KUNYIT, "piala", 48.0))
	var jv := kolom(0)
	jv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	jv.add_child(tulisan("PAPAN PERINGKAT", 25, UI.KAIN, true))
	jv.add_child(tulisan("Papan %s, terpisah dari platform lain" % Online.nama_platform(String(r["platform"])), 15, UI.SAMAR))
	kepala_baris.add_child(jv)
	kepala_baris.add_child(sela())
	for it in [["HP", "hp", "mobile"], ["PC", "pc", "pc"]]:
		kepala_baris.add_child(_segmen(it[0], it[1], String(r["platform"]) == it[2], func() -> void:
			r["platform"] = it[2]
			r["dimuat"] = false
			ulang()))
	v.add_child(kepala_baris)
	v.add_child(garis())
	var papan: Array = r.get("papan", [])
	var saya: Dictionary = r.get("saya", {})
	var strip: Control = _strip_saya(r, saya) if not saya.is_empty() else null
	if papan.is_empty():
		var tengah := kolom(12)
		tengah.alignment = BoxContainer.ALIGNMENT_CENTER
		tengah.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var ic := _lingkaran(UI.EMAS, "piala", 84.0)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tengah.add_child(ic)
		var kosong := paragraf("Belum ada pemain berperingkat di papan ini. Main ranked pertamamu, namamu tampil di sini." if bool(r.get("dimuat", false)) else "Memuat papan peringkat...", 18, UI.SAMAR)
		kosong.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tengah.add_child(kosong)
		v.add_child(tengah)
	else:
		var gulung := ScrollContainer.new()
		gulung.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gulung.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		# Bilah gulir kunyit yang jelas: penanda masih ada baris di bawah.
		var bilah := gulung.get_v_scroll_bar()
		bilah.custom_minimum_size.x = 10.0
		var bilah_gaya := StyleBoxFlat.new()
		bilah_gaya.bg_color = Color(UI.KUNYIT, 0.75)
		bilah_gaya.set_corner_radius_all(5)
		bilah.add_theme_stylebox_override("grabber", bilah_gaya)
		bilah.add_theme_stylebox_override("grabber_highlight", bilah_gaya)
		bilah.add_theme_stylebox_override("grabber_pressed", bilah_gaya)
		var rel_gaya := StyleBoxFlat.new()
		rel_gaya.bg_color = Color(1, 1, 1, 0.07)
		rel_gaya.set_corner_radius_all(5)
		bilah.add_theme_stylebox_override("scroll", rel_gaya)
		v.add_child(gulung)
		# Jalur 14px di kanan khusus bilah gulir, baris tidak menutupinya.
		var wadah := baris(0)
		wadah.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gulung.add_child(wadah)
		var daftar := kolom(8)
		daftar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wadah.add_child(daftar)
		wadah.add_child(sela(14.0, 0.0))
		# Tinggi baris dihitung dari ruang gulir sebenarnya (panel dikurangi
		# padding, kepala, garis, jarak, dan strip Peringkatku), supaya
		# baris yang terlihat selalu utuh, tidak ada yang terpotong strip.
		var strip_h := strip.get_combined_minimum_size().y if strip != null else 0.0
		var tersedia := (bawah - ATAS) - 28.0 - kepala_baris.get_combined_minimum_size().y \
			- 1.0 - 10.0 * (3.0 if not saya.is_empty() else 2.0) - strip_h
		var n := papan.size()
		var terlihat := clampi(int((tersedia + 8.0) / 64.0), 1, n)
		var baris_h := clampf((tersedia - 8.0 * (terlihat - 1)) / terlihat, 56.0, 94.0)
		for baris_data in papan:
			daftar.add_child(_baris(baris_data, lebar - 70.0, baris_h))
		daftar.add_child(sela(0.0, 4.0))
	if strip != null:
		v.add_child(strip)

## Tombol pilihan papan HP dan PC, aktif berwarna kunyit menyala.
func _segmen(teks: String, ikon: String, aktif: bool, tekan: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("pilihan")
	b.custom_minimum_size = Vector2(116, 50)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		var g = Kaca.buat({"miring": 8.0, "sudut": [10.0, 10.0, 10.0, 10.0],
			"tepi": Color(UI.KUNYIT, 0.95 if aktif else 0.35), "tebal": 2.0 if aktif else 1.5,
			"pijar": 5.0 if aktif else 0.0,
			"atas": Color(UI.KUNYIT.darkened(0.45), 0.95) if aktif else Color(0.05, 0.09, 0.14, 0.9),
			"bawah": Color(UI.KUNYIT.darkened(0.72), 0.95) if aktif else Color(0.02, 0.05, 0.09, 0.9)})
		if k in ["pressed", "hover"]:
			g.atas = g.atas.lightened(0.14)
			g.bawah = g.bawah.lightened(0.14)
		b.add_theme_stylebox_override(k, g)
	var ic := UI.icon(ikon, 30, UI.KAIN if aktif else UI.SAMAR)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(16, 10)
	b.add_child(ic)
	var l := tulisan("PAPAN " + teks, 18, UI.KAIN if aktif else UI.SAMAR, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(52, 13)
	b.add_child(l)
	b.pressed.connect(func() -> void:
		Suara.main("klik", 0.5)
		tekan.call())
	return b

func _strip_saya(r: Dictionary, saya: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({
		"miring": 8.0, "sudut": [10.0, 10.0, 10.0, 10.0],
		"tepi": UI.EMAS, "tebal": 2.0, "pijar": 4.0,
		"atas": Color(UI.EMAS.darkened(0.68), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(16, 10))
	var b := baris(12)
	p.add_child(b)
	b.add_child(_lingkaran(UI.EMAS, "bintang", 44.0))
	var peringkat = saya.get("peringkat", null)
	var v := kolom(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(tulisan("Peringkatku #%d" % int(peringkat) if peringkat != null
		else "Peringkatku belum ada di papan %s" % Online.nama_platform(String(r["platform"])), 21, UI.KAIN, true))
	v.add_child(tulisan("Tingkat %s, menang %d, kalah %d" % [String(saya.get("tingkat", "Gang")),
		int(saya.get("menang", 0)), int(saya.get("kalah", 0))], 15, UI.SAMAR))
	b.add_child(v)
	var poin_b := baris(6)
	poin_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	poin_b.add_child(tulisan(str(int(saya.get("poin", 1000))), 30, UI.EMAS, true))
	var pl := tulisan("poin", 16, UI.SAMAR, true)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	poin_b.add_child(pl)
	b.add_child(poin_b)
	return p

func _baris(d: Dictionary, lebar: float, tinggi := 66.0) -> Control:
	var p := PanelContainer.new()
	var saya := bool(d.get("saya", false))
	var peringkat := int(d.get("peringkat", 0))
	var warna_badge: Color = [UI.EMAS, Color("c9d6e2"), Color("e08a4c")][peringkat - 1] \
		if peringkat >= 1 and peringkat <= 3 else UI.REDUP
	p.add_theme_stylebox_override("panel", Kaca.buat({
		"miring": 8.0, "sudut": [12.0, 12.0, 12.0, 12.0],
		"tepi": UI.EMAS if saya else Color(UI.GARIS, 0.35),
		"tebal": 2.0 if saya else 1.0, "pijar": 4.0 if saya else 0.0,
		"atas": Color(UI.EMAS.darkened(0.72), 0.92) if saya else Color(1, 1, 1, 0.05),
		"bawah": Color(0.02, 0.05, 0.09, 0.92)}).isian(14, 6))
	p.custom_minimum_size = Vector2(lebar, tinggi)
	var b := baris(12)
	p.add_child(b)
	# Badge peringkat: emas, perak, perunggu untuk tiga teratas.
	var badge_d := clampf(tinggi - 16.0, 40.0, 46.0)
	var badge := _lingkaran(warna_badge, "", badge_d)
	var no := tulisan(str(peringkat), 21, UI.TINTA if peringkat <= 3 else UI.KAIN, true)
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no.position = Vector2(0, (badge_d - 28.0) * 0.5)
	no.size = Vector2(badge_d, 28)
	badge.add_child(no)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(badge)
	var plat_ikon := _lingkaran(UI.KUNYIT if String(d.get("platform", "")) == "mobile" else UI.LANGIT,
		Online.ikon_platform(String(d.get("platform", ""))) if Online.ikon_platform(String(d.get("platform", ""))) != "" else "hp", badge_d - 4.0)
	plat_ikon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(plat_ikon)
	var v := kolom(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nama := tulisan(String(d.get("username", "")), 21, UI.KAIN, true)
	nama.clip_text = true
	v.add_child(nama)
	v.add_child(tulisan("%s, menang %d, kalah %d, seri %d" % [String(d.get("tingkat", "")),
		int(d.get("menang", 0)), int(d.get("kalah", 0)), int(d.get("seri", 0))], 15, UI.SAMAR))
	b.add_child(v)
	var poin_b := baris(6)
	poin_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	poin_b.add_child(tulisan(str(int(d.get("poin", 0))), 27, UI.EMAS, true))
	var pl := tulisan("poin", 15, UI.SAMAR, true)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	poin_b.add_child(pl)
	b.add_child(poin_b)
	return p

# ------------------------------------------------------------------ lobi ranked
## Lobi sesudah berpasangan: saling lawan, Arena nasional, poin
## +25/-20/+5. Tidak ada pilihan cara main atau lapangan seperti
## Main Bareng, dan lawan selalu sesama platform dari server.
func _lobi(tuan: bool) -> void:
	var teman: bool = Mabar.ada_teman()
	var lawan: Dictionary = app._mabar.get("lawan", {})
	var lawan_nama := String(lawan.get("username", Mabar.lawan_username))
	var lawan_plat := String(lawan.get("platform", Mabar.lawan_platform))
	var lb := minf(520.0, (w - TEPI * 2.0 - 130.0) * 0.5)
	var ta := maxf(180.0, h - 404.0)      # sisa untuk strip info dan chat ruang
	var tim: Array = [Data.tim_laga(Data.tim), Mabar.teman_tim if tuan else {}]
	for s in 2:
		var rect := Rect2(TEPI if s == 0 else w - TEPI - lb, 104, lb, ta)
		var v := panel(rect, ["Kamu", "Lawanmu"][s],
			{"tepi": UI.EMAS if s == 0 else UI.CABAI, "tebal": 2.0}, 8)
		var ada: bool = s == 0 or (tuan and teman)
		if ada:
			var a := baris(14)
			a.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var lg: Control = app._logo(tim[s], minf(110, ta * 0.42))
			lg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			a.add_child(lg)
			var k := kolom(4)
			k.alignment = BoxContainer.ALIGNMENT_CENTER
			var n := tulisan(String(tim[s].get("nama", "")).to_upper(), 27, UI.KAIN, true)
			k.add_child(n)
			pas(n, lb - 190.0)
			if s == 1 and lawan_nama != "":
				var pb := baris(6)
				if Online.ikon_platform(lawan_plat) != "":
					pb.add_child(UI.icon(Online.ikon_platform(lawan_plat), 24, UI.KAIN))
				pb.add_child(tulisan("%s main di %s" % [lawan_nama,
					Online.nama_platform(lawan_plat)], 17, UI.SAMAR))
				k.add_child(pb)
			k.add_child(tulisan("Siap", 19, UI.DAUN))
			a.add_child(k)
			v.add_child(a)
		else:
			v.add_child(sela())
			var ling := _lingkaran(UI.CABAI, "wifi", 92.0)
			ling.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(ling)
			var l := tulisan(("Sudah masuk. Tunggu tuan rumah menekan MAIN." if teman
				else "Menyambung ke lawanmu...") if not tuan
				else "Menunggu lawanmu masuk...", 20, UI.DAUN if teman else UI.KAIN)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
			if lawan_nama != "":
				var l2 := tulisan("%s main di %s" % [lawan_nama,
					Online.nama_platform(lawan_plat)], 17, UI.SAMAR)
				l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(l2)
			v.add_child(sela())
	var vs := tulisan("VS", 46, UI.KAIN, true)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taruh(vs, Vector2(w * 0.5 - 60, 104 + ta * 0.5 - 34), Vector2(120, 60))
	var y := 104.0 + ta + 14.0
	var info := panel(Rect2(TEPI, y, w - TEPI * 2.0 - (316.0 if tuan else 0.0), 82.0), "", {}, 6)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	var ib := baris(12)
	ib.add_child(_lingkaran(UI.EMAS, "tangga", 48.0))
	var iv := kolom(2)
	iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	iv.add_child(tulisan("Saling lawan di Arena nasional", 21, UI.KAIN, true))
	iv.add_child(tulisan("Menang +25 poin, kalah -20, seri +5. Putus sesudah laga mulai berarti kalah.",
		16, UI.SAMAR))
	ib.add_child(iv)
	info.add_child(ib)
	if tuan:
		var go := utama("MAIN", "", app._mulai_mabar,
			Rect2(w - TEPI - 300.0, y + (82.0 - 76.0) * 0.5, 300, 76))
		go.disabled = not teman
		if not teman:
			go.modulate.a = 0.45
	_chat_ruang(Rect2(TEPI, y + 96.0, w - TEPI * 2.0, h - y - 96.0 - 40.0))

## Chat ruang ranked: saringan server sama dengan chat global.
func _chat_ruang(rect: Rect2) -> void:
	var v := panel(rect, "Chat ruang", {}, 6)
	var daftar: Array = app._mabar.get("chat", [])
	var baris_teks: Array = []
	for m in daftar.slice(maxi(0, daftar.size() - 3)):
		var plat := Online.nama_platform(String(m.get("platform", "")))
		baris_teks.append(("%s (%s): %s" % [m["username"], plat, m["teks"]]
			if plat != "" else "%s: %s" % [m["username"], m["teks"]])
			if String(m["username"]) != "" else String(m["teks"]))
	var l := paragraf("\n".join(baris_teks) if not baris_teks.is_empty()
		else "Sapa lawanmu dengan sopan. Jangan kirim tautan, nomor HP, atau email.", 17, UI.SAMAR)
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(l)
	var baris_ := baris(8)
	var e: LineEdit = app._isian("", 200, 0.0, 19)
	e.placeholder_text = "Tulis pesan yang sopan..."
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris_.add_child(e)
	var kirim := UI.button("Kirim", UI.KUNYIT, Vector2(110, 48), 18)
	kirim.pressed.connect(func() -> void:
		if Mabar.kirim_chat(e.text):
			e.text = "")
	e.text_submitted.connect(func(_t: String) -> void: kirim.pressed.emit())
	baris_.add_child(kirim)
	var terakhir_lawan := {}
	for m in daftar:
		if String(m["username"]) != "" and String(m["username"]) != Online.username \
				and String(m["id"]) != "":
			terakhir_lawan = m
	if not terakhir_lawan.is_empty():
		var lapor := UI.button("Lapor", Color.WHITE, Vector2(96, 48), 16)
		lapor.pressed.connect(func() -> void:
			var hasil := await Online.lapor_pesan(String(terakhir_lawan["id"]))
			app.toast("Laporan terkirim ke pengelola." if hasil["ok"]
				else Online.pesan_galat(String(hasil["error"]))))
		baris_.add_child(lapor)
		var blokir := UI.button("Blokir", Color.WHITE, Vector2(96, 48), 16)
		blokir.pressed.connect(func() -> void:
			await Online.blokir_pemain(String(terakhir_lawan["username"]))
			app.toast("%s diblokir." % terakhir_lawan["username"]))
		baris_.add_child(blokir)
	v.add_child(baris_)

func _muat() -> void:
	var r: Dictionary = app._ranked
	var platform_diminta := String(r["platform"])
	if Online.sudah_masuk():
		var profil := await Online.profil_ranked()
		if is_instance_valid(self) and profil["ok"]:
			r["profil"] = profil["data"]
		var musim_r := await Online.musim_ranked()
		if is_instance_valid(self) and musim_r["ok"]:
			r["musim"] = musim_r["data"].get("musim", {})
			r["hadiah_musim"] = int(musim_r["data"].get("hadiahSaya", 0))
			r["bisa_klaim_musim"] = bool(musim_r["data"].get("bisaKlaim", false))
		var papan := await Online.papan_ranked(platform_diminta)
		if not is_instance_valid(self) or String(r["platform"]) != platform_diminta:
			r["sibuk"] = false
			return      # respons platform lama tidak menimpa papan baru
		if papan["ok"]:
			r["papan"] = papan["data"].get("papan", [])
			r["saya"] = papan["data"].get("saya", {})
		else:
			r["dimuat"] = false
			r["pesan"] = Online.pesan_galat(String(papan["error"]))
	ulang()

func _antre() -> void:
	app.antre_online("ranked")


var _klaim_sibuk := false
func _klaim_musim() -> void:
	if _klaim_sibuk:
		return
	_klaim_sibuk = true
	var r := await Online.ambil_hadiah_musim()
	_klaim_sibuk = false
	if is_instance_valid(self):
		app.toast("Hadiah musim masuk kotak hadiah" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
