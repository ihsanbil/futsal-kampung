extends Control
## Dasar semua layar menu: kepala dengan judul dan tab, panel kaca, tombol utama di kanan bawah, dan petunjuk stik di kaki.
## Ukuran rancangan 1280x720; di HP lebar ruang tambahannya ada di kanan.

const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const Logo = preload("res://scripts/logo.gd")
const Poni = preload("res://scripts/poni.gd")
const TEPI := 40.0

var app                       # main.gd
var w := 1280.0
var h := 720.0
var _tab := []                # [banyaknya, sekarang, panggilan]
var _kaki: Control

## Diisi tiap layar.
func isi() -> void:
	pass

func siapkan(aplikasi) -> void:
	app = aplikasi
	size = app._vs()
	w = size.x
	h = size.y
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi()

func ulang() -> void:
	app.show_screen(app._last_screen)

## Pemain 3D digambar di urutan ini: di atas yang sudah ditambahkan, di bawah yang sesudahnya.
func pemain_di_sini() -> void:
	if app._gambar3d != null:
		app._gambar3d.get_parent().remove_child(app._gambar3d)
		add_child(app._gambar3d)

# ------------------------------------------------------------------ susunan
func taruh(c: Control, pos: Vector2, ukuran := Vector2.ZERO) -> Control:
	c.position = pos
	if ukuran != Vector2.ZERO:
		c.custom_minimum_size = ukuran
		c.size = ukuran
	add_child(c)
	return c

static func kolom(jarak := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", jarak)
	return v

static func baris(jarak := 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", jarak)
	return b

static func sela(lebar := 0.0, tinggi := 0.0) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if lebar == 0.0 and tinggi == 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(lebar, tinggi)
	return c

static func tulisan(t: String, ukuran := 18, col := UI.KAIN, judul := false) -> Label:
	var l := UI.label(t, ukuran, col, false)
	if judul:
		l.add_theme_font_override("font", UI.JUDUL)
	return l

static func paragraf(t: String, ukuran := 17, col := UI.SAMAR) -> Label:
	var l := tulisan(t, ukuran, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## Kecilkan hurufnya sampai muat di lebar ini.
static func pas(l: Label, lebar: float) -> Label:
	var f := l.get_theme_font("font") if not l.has_theme_font_override("font") else l.get("theme_override_fonts/font") as Font
	var u := l.get_theme_font_size("font_size")
	while u > 11 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, u).x > lebar:
		u -= 1
	l.add_theme_font_size_override("font_size", u)
	l.custom_minimum_size.x = lebar
	l.clip_text = true
	return l

## Bilah isi 0 sampai 1.
static func batang(isi_: float, col := UI.KUNYIT, tinggi := 6) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.0
	b.value = isi_
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, tinggi)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", UI.style(Color(UI.GARIS, 0.45), 0, 0))
	b.add_theme_stylebox_override("fill", UI.style(col, 0, 0))
	return b

static func garis() -> Control:
	var c := ColorRect.new()
	c.color = Color(UI.GARIS, 0.45)
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Satu rupa untuk semua kartu menu: kaca gelap bertepi tipis. Warna hanya dipakai kalau berarti sesuatu:
## biru sedang dipilih atau milikmu, jingga tombol utama dan lawan, emas koin dan hadiah, merah masalah.
## Jangan memberi tiap kartu warna sendiri; dulu begitu dan layarnya jadi ramai tanpa arti.
static func kartu_kaca(menyala := false, terang := 0.0) -> StyleBox:
	var g = Kaca.buat({"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": Color(UI.GARIS, 0.6), "tebal": 1.5,
		"atas": Color(0.060, 0.112, 0.172, 0.94), "bawah": Color(0.030, 0.062, 0.104, 0.95)})
	if menyala:
		g.tepi = Color(UI.KUNYIT, 0.9)
		g.tebal = 2.0
		g.pijar = 4.0
		g.atas = Color(0.045, 0.155, 0.230, 0.94)
	g.atas = g.atas.lightened(terang)
	g.bawah = g.bawah.lightened(terang)
	return g

static func warna_arti(c: Color) -> Color:
	for a in [UI.EMAS, UI.KUNYIT, Color("ff8a70")]:
		if c.is_equal_approx(a):
			return a
	return UI.KAIN

## Ikon di atas bulatan gelap, dipakai di kiri kartu.
static func lambang(ikon: String, ukuran: float, warna := UI.KAIN) -> Control:
	var c := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.12)
	ls.set_corner_radius_all(int(ukuran * 0.5))
	c.add_theme_stylebox_override("panel", ls)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(ukuran, ukuran)
	c.size = c.custom_minimum_size
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if ikon != "":
		var ic := UI.icon(ikon, int(ukuran * 0.6), warna)
		ic.size = Vector2(ukuran, ukuran) * 0.6
		ic.position = Vector2(ukuran, ukuran) * 0.2
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ic)
	return c

const BULAN := ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"]
## Tanggal waktu setempat yang enak dibaca: 1 Jan 2027.
static func tanggal(ms: int, tahun := true) -> String:
	var geser := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(ms / 1000.0) + geser)
	return "%d %s" % [d["day"], BULAN[int(d["month"]) - 1]] + (" %d" % d["year"] if tahun else "")

## Panel di tempat tetap; isinya dimasukkan ke kolom yang dikembalikan.
func panel(r: Rect2, judul := "", gaya := {}, jarak := 10) -> VBoxContainer:
	var p := PanelContainer.new()
	var g := {"sudut": [16.0, 16.0, 16.0, 16.0]}
	g.merge(gaya, true)
	p.add_theme_stylebox_override("panel", Kaca.buat(g).isian(18, 14))
	taruh(p, r.position, r.size)
	var v := kolom(jarak)
	p.add_child(v)
	if judul != "":
		v.add_child(tulisan(judul.to_upper(), 21, UI.KAIN, true))
	return v

func kepala(judul: String, sub := "", kanan: Control = null, ke := "beranda") -> void:
	var b := IconButton.new()
	b.kind = "kembali"
	b.bg = UI.KAIN
	b.pressed.connect(func() -> void: app.show_screen(ke))
	taruh(b, Vector2(TEPI, 22), Vector2(58, 58))
	taruh(tulisan(judul.to_upper(), 33, UI.KAIN, true), Vector2(TEPI + 74, 18 if sub != "" else 29))
	if sub != "":
		taruh(tulisan(sub, 18, UI.SAMAR), Vector2(TEPI + 75, 56))
	if kanan == null:
		kanan = koin()
	add_child(kanan)
	kanan.reset_size()
	# Panel koin digeser dari pojok kanan atas: indikator lokasi sistem
	# Android (pil hijau) tampil di pojok itu dan menimpa koin.
	kanan.position = Vector2(w - TEPI - 72.0 - kanan.get_combined_minimum_size().x, 24)

func koin() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"sudut": [8.0, 8.0, 8.0, 8.0]}).isian(14, 6))
	var b := baris(14)
	b.add_child(UI.coin_row(Data.koin, 22, UI.EMAS))
	b.add_child(tulisan("LV %d" % Data.level, 20, UI.KAIN, true))
	p.add_child(b)
	return p

## Deretan tab di bawah kepala; L1 dan R1 di stik juga menggesernya.
func tab(nama: Array, kini: int, pilih: Callable, y := 92.0) -> void:
	_tab = [nama.size(), kini, pilih]
	var b := baris(4)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	var ramai := nama.size() >= 6      # tujuh tab berikon harus tetap muat di HP 960
	for i in nama.size():
		var t := Button.new()
		t.text = String(nama[i]).to_upper()
		var kind_tab := UI.ikon_untuk(String(nama[i]))
		if kind_tab != "":
			var uk_tab := 20 if ramai else 26
			var ic_tab := UI.icon(kind_tab, uk_tab, UI.KAIN if i == kini else UI.SAMAR)
			ic_tab.position = Vector2(8 if ramai else 10, (44 - uk_tab) * 0.5)
			t.add_child(ic_tab)
		t.focus_mode = Control.FOCUS_NONE
		t.add_to_group("pilihan")
		t.custom_minimum_size = Vector2(0, 44)
		t.add_theme_font_override("font", UI.JUDUL)
		t.add_theme_font_size_override("font_size", int(round((18.0 if ramai else 20.0) * UI.skala_huruf())))
		for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			t.add_theme_color_override(k, UI.KAIN if i == kini else UI.SAMAR)
		var g = Kaca.buat({"atas": Color(UI.KUNYIT, 0.10), "bawah": Color(UI.KUNYIT, 0.34), "tepi": Color(UI.KUNYIT, 0.0), "tebal": 0.0, "sudut": [0.0, 0.0, 0.0, 0.0], "miring": 8.0} if i == kini else {"atas": Color(0.03, 0.07, 0.12, 0.78), "bawah": Color(0.02, 0.05, 0.09, 0.78), "tepi": Color(UI.GARIS, 0.35), "tebal": 1.0, "sudut": [8.0, 8.0, 8.0, 8.0], "miring": 8.0})
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			var sb_tab = g.isian(20, 6)
			if kind_tab != "":
				sb_tab.content_margin_left = 34 if ramai else 44
			t.add_theme_stylebox_override(k, sb_tab)
		t.pressed.connect(func() -> void:
			Suara.main("klik", 0.5)
			pilih.call(i))
		b.add_child(t)
	add_child(b)
	b.reset_size()
	b.position = Vector2(maxf(TEPI, (w - b.get_combined_minimum_size().x) * 0.5), y)
	var gr := garis()
	taruh(gr, Vector2(TEPI, y + 45), Vector2(w - TEPI * 2.0, 1))
	move_child(gr, 0)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.pressed and not _tab.is_empty() and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		get_viewport().set_input_as_handled()
		_tab[2].call(wrapi(_tab[1] + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), 0, _tab[0]))

## Tombol besar di kanan bawah: tepi biru ke jingga.
func utama(t: String, sub: String, tekan: Callable, r := Rect2()) -> Button:
	if r.size == Vector2.ZERO:
		r = Rect2(w - TEPI - 310, h - 98, 310, 76)
	var b := tombol_utama(t, sub, tekan)
	taruh(b, r.position, r.size)
	return b

static func tombol_utama(t: String, sub: String, tekan: Callable, tinggi := 76.0) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("pilihan")
	b.custom_minimum_size = Vector2(0, tinggi)
	for k in [["normal", 0.0], ["hover", 0.0], ["pressed", 0.12], ["hover_pressed", 0.12], ["disabled", 0.0]]:
		var g = Kaca.buat({"atas": Color("2a2430").lightened(k[1]), "bawah": Color("4a2016").lightened(k[1]), "tepi": UI.KUNYIT, "tepi2": UI.CABAI, "tebal": 3.0, "pijar": 7.0, "miring": 18.0, "sudut": [6.0, 6.0, 6.0, 6.0]})
		if k[0] == "disabled":
			g.tepi = UI.GARIS
			g.tepi2 = UI.GARIS
			g.pijar = 0.0
			g.bawah = g.atas
		b.add_theme_stylebox_override(k[0], g)
	var kind_utama := UI.ikon_untuk(t)
	if kind_utama != "":
		var ic_utama := UI.icon(kind_utama, 40, UI.KAIN)
		ic_utama.position = Vector2(18, (tinggi - 40) * 0.5)
		b.add_child(ic_utama)
		b.resized.connect(func() -> void: ic_utama.position.y = (b.size.y - 40) * 0.5)
	var v := kolom(-4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	if kind_utama != "":
		v.offset_left = 52
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in [[t.to_upper(), 28, UI.KAIN, true], [sub, 16, UI.SAMAR, false]]:
		if x[0] != "":
			var l := tulisan(x[0], x[1], x[2], x[3])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
	b.add_child(v)
	b.pressed.connect(func() -> void: Suara.main("klik", 0.6))
	b.pressed.connect(tekan)
	return b

## Satu baris pilihan: nama di kiri, kotak pilihan di kanan.
func pilihan(induk: Node, nama: String, isi_: Array, kini: int, pilih: Callable, lebar := 104.0, lebar_nama := 0.0) -> void:
	var b := baris(8)
	var l := tulisan(nama, 19)
	if lebar_nama > 0.0:
		l.custom_minimum_size.x = lebar_nama
	else:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(l)
	for i in isi_.size():
		var t := UI.button(String(isi_[i]), UI.KUNYIT if i == kini else Color.WHITE, Vector2(lebar, 44), 17)
		t.pressed.connect(func() -> void: pilih.call(i))
		b.add_child(t)
	induk.add_child(b)

## Pertanyaan ya atau tidak di tengah layar.
func tanya(judul: String, teks: String, ya: String, panggil: Callable) -> void:
	var tutup := Control.new()
	tutup.add_to_group("lapis")
	tutup.set_meta("mundur", func() -> void: tutup.queue_free())      # kembali = batal, bukan pindah layar
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.62)
	g.size = Vector2(w, h)
	Poni.lebarkan(g, app._penuh())
	tutup.add_child(g)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"tepi": UI.KUNYIT, "tebal": 2.0, "sudut": [16.0, 16.0, 16.0, 16.0]}).isian(26, 22))
	var v := kolom(14)
	v.custom_minimum_size.x = 430
	v.add_child(tulisan(judul, 25, UI.KAIN, true))
	if teks != "":
		var t := paragraf(teks, 19)
		t.custom_minimum_size.x = 430
		v.add_child(t)
	var b := baris(12)
	for it in [["Batal", Color.WHITE, Callable()], [ya, UI.KUNYIT, panggil]]:
		var k := UI.button(it[0], it[1], Vector2(0, 58), 21)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.pressed.connect(func() -> void:
			tutup.queue_free()
			if (it[2] as Callable).is_valid():
				it[2].call())
		b.add_child(k)
	v.add_child(b)
	p.add_child(v)
	tutup.add_child(p)
	taruh(tutup, Vector2.ZERO, Vector2(w, h))
	p.reset_size()
	p.position = (Vector2(w, h) - p.get_combined_minimum_size()) * 0.5

## Petunjuk tombol di kaki layar, hanya selama stik dipakai: [[tombol, arti], ...].
func petunjuk(isi_: Array) -> void:
	_kaki = Control.new()
	_kaki.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taruh(_kaki, Vector2(0, h - 46), Vector2(w, 46))
	_kaki.draw.connect(func() -> void:
		if not Pad.aktif:
			return
		var x := TEPI
		for it in isi_:
			var f := UI.badan(600)
			var lb := f.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			Pad.lambang(_kaki, it[0], Vector2(x + 13, 24), 13)
			_kaki.draw_string(f, Vector2(x + 34, 30), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.KAIN)
			x += lb + 62)

var _pad_lalu := false
func _process(_dt: float) -> void:
	if _kaki != null and Pad.aktif != _pad_lalu:
		_pad_lalu = Pad.aktif
		_kaki.queue_redraw()
