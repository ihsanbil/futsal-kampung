extends RefCounted
## Bahan antarmuka bersama: kaca gelap bergaris neon (kaca.gd). Yang terpilih biru menyala, yang utama jingga.
## Tulisan biasa memakai Barlow, judul Barlow Semi Condensed.

const Ikon = preload("res://scripts/icons.gd")
const Kaca = preload("res://scripts/kaca.gd")
const JUDUL := preload("res://assets/font/barlow-semi-condensed-latin-700-normal.woff2")
const SERUAN := preload("res://assets/font/barlow-semi-condensed-latin-800-italic.woff2")      # teriakan di laga dan logo
const BADAN := {500: preload("res://assets/font/barlow-latin-500-normal.woff2"), 600: preload("res://assets/font/barlow-latin-600-normal.woff2"),
	700: preload("res://assets/font/barlow-latin-700-normal.woff2")}

const TINTA := Color("08111c")
const KAIN := Color("f2f8ff")
const CABAI := Color("ff6a2b")        # jingga: tombol utama, lawan
const KUNYIT := Color("2fd6ff")       # biru neon: terpilih, tim kamu
const DAUN := Color("35d98a")
const LANGIT := Color("2b8fe0")
const EMAS := Color("ffc545")
const REDUP := Color("34475a")
const SAMAR := Color("9fb6c9")        # tulisan kedua

const PAPAN := Color(0.043, 0.082, 0.130, 0.88)      # dasar panel
const GARIS := Color("4d6b85")
const NYALA := KUNYIT

## Warna tulisan dan ikon di atas papan gelap.
static func terang(col: Color) -> Color:
	if absf(col.r - TINTA.r) + absf(col.g - TINTA.g) + absf(col.b - TINTA.b) < 0.02:
		return Color("eef6ff") if col.a > 0.95 else Color(SAMAR, minf(1.0, col.a + 0.25))
	return col

static func badan(tebal := 600) -> Font:
	return BADAN[500 if tebal < 550 else (600 if tebal < 750 else 700)]

## Tulisan. Warna terang otomatis diberi tepi tinta supaya terbaca di atas lapangan.
static func skala_huruf() -> float:
	return [1.0, 1.12, 1.25][clampi(Settings.huruf_besar, 0, 2)]

## Ukuran huruf jadi: setelan pemain, lalu batas bawah supaya terbaca di layar HP (21 satuan kira-kira 12 sp di HP 6,7 inci).
static var huruf_min := -1.0
static func ukuran(s: float) -> int:
	if huruf_min < 0.0:
		var tinggi := DisplayServer.screen_get_size().y / maxf(1.0, DisplayServer.screen_get_dpi())      # inci, layar rebah
		huruf_min = 21.0 if OS.has_feature("mobile") and tinggi < 3.6 else 0.0
	return int(round(maxf(s * skala_huruf(), huruf_min)))

static func label(t: String, size := 24, col := TINTA, outline := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", badan())
	l.add_theme_font_size_override("font_size", ukuran(size))
	if Settings.kontras_tinggi and col == SAMAR:
		col = KAIN
	l.add_theme_color_override("font_color", terang(col))
	if outline and col.get_luminance() > 0.6:
		l.add_theme_color_override("font_outline_color", Color(TINTA, 0.55))
		l.add_theme_constant_override("outline_size", maxi(3, int(size * 0.14)))
	return l

static func judul(t: String, size := 40, col := TINTA) -> Label:
	var l := label(t, size, col)
	l.add_theme_font_override("font", JUDUL)
	return l

static func style(col: Color, radius := 3, pad := 16, tepi := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if tepi > 0:
		sb.border_color = TINTA
		sb.set_border_width_all(tepi)
	return sb

static func panel(col := KAIN, _radius := 3, pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var k = Kaca.buat({"sudut": [14.0, 14.0, 14.0, 14.0]})
	if col != KAIN and col != Color.WHITE:
		k.tepi = Color(col, 0.75)
	p.add_theme_stylebox_override("panel", k.isian(pad))
	return p

static func _tombol_sb(col: Color, tekan: bool) -> StyleBox:
	var k = Kaca.buat({"sudut": [7.0, 7.0, 7.0, 7.0]})
	if col == KAIN or col == Color.WHITE:
		k.atas = Color(0.10, 0.17, 0.25, 0.85)
		k.bawah = Color(0.06, 0.11, 0.17, 0.85)
	elif col == REDUP:
		k.atas = Color(0.08, 0.11, 0.15, 0.7)
		k.bawah = k.atas
		k.tepi = Color(GARIS, 0.3)
	else:
		k.atas = Color(col.darkened(0.42), 0.95)
		k.bawah = Color(col.darkened(0.74), 0.95)
		k.tepi = col.lightened(0.15)
		k.tebal = 2.0
		k.pijar = 5.0
	if tekan:
		k.atas = k.atas.lightened(0.18)
		k.bawah = k.bawah.lightened(0.14)
	return k.isian(10, 8)


## Patokan ikon: aksi pakai ikon konsisten gaya game, teks hanya label
## yang perlu dibaca. Tombol kecil teks polos melayang dilarang; tombol
## besar utama boleh ikon plus teks. Pemetaan ini satu tempat supaya
## semua layar seragam. Pilihan murni (nama tim, tingkat, angka) tidak
## diberi ikon karena teksnya sendiri isinya.
static func ikon_untuk(t: String) -> String:
	var x := t.to_lower().strip_edges()
	if x == "" or x in ["-", "+", "<", ">", "‹", "›"]:
		return ""
	var aturan := [
		["kembali ke", "kembali"], ["tutup karier", "silang"], ["buka blokir", "cek"],
		["sembunyi", "mata_tutup"], ["lihat", "mata"], ["tayangan ulang", "kamera"], ["pilih gol", "bola"], ["isi video", "kamera"], ["bagikan", "kirim"], ["buat ruang", "mabar"],
		["seru-seruan", "mabar"], ["main bareng", "mabar"], ["masuk online", "wifi"], ["perjalanan", "gocek"], ["karier", "karier"], ["latihan", "latihan"], ["perlengkapan", "sepatu"], ["tim saya", "baju"], ["transfer", "ganti"], ["misi & toko", "toko"], ["gacha", "gacha"], ["turnamen", "piala"], ["piala", "piala"], ["cari lawan santai", "cari"], ["ranked", "tangga"], ["chat dan teman", "chat"], ["chat global", "chat"], ["chat", "chat"],
		["undang", "undang"], ["teman", "teman"], ["global", "dunia"],
		["event", "kalender"], ["kredit", "bintang"], ["pengumuman", "lonceng"], ["kotak hadiah", "hadiah"], ["hadiah", "hadiah"], ["riwayat", "riwayat"], ["misi", "bintang"], ["turnamen online", "piala"], ["profil pemain", "akun"], ["profil", "akun"], ["saya setuju", "cek"], ["pilihkan terbaik", "bintang"], ["terbaik", "bintang"], ["statistik", "taktik"], ["unduh data", "unduh"], ["ganti username", "atur"], ["bantuan", "aturan"], ["cara main", "bola"], ["keamanan", "kunci"], ["privasi", "mata_tutup"], ["aturan", "aturan"], ["lapor", "lapor"], ["blokir", "blokir"], ["kirim", "kirim"],
		["verifikasi", "surat"], ["kode verifikasi", "surat"], ["kirim ulang", "ulang"],
		["lupa pin", "kunci"], ["ganti pin", "kunci"], ["pin baru", "kunci"],
		["masuk / daftar", "akun"], ["daftar", "tambah"], ["masuk", "akun"],
		["keluar", "keluar"], ["hapus", "sampah"], ["simpan", "simpan"],
		["pilih save", "simpan"], ["pakai yang ini", "cek"], ["sinkron", "ulang"],
		["ruang kode", "kode"], ["buat kode", "kode"], ["gabung", "teman"],
		["batalkan ruang", "silang"], ["batal", "silang"], ["tolak", "silang"],
		["terima", "cek"], ["tutup", "silang"], ["selesai", "cek"],
		["kembali", "kembali"], ["nanti saja", "kembali"], ["ingat pin", "kunci"],
		["sudah punya akun", "akun"], ["main lagi", "ulang"], ["mulai ulang", "ulang"],
		["kembalikan awal", "ulang"], ["cari lagi", "cari"], ["cari", "cari"],
		["buat", "tambah"], ["tambah", "tambah"], ["unduh", "unduh"], ["ambil", "unduh"],
		["mode offline", "bola"], ["mode online", "dunia"], ["main offline", "bola"], ["masuk online", "dunia"], ["coba lagi", "ulang"], ["online", "dunia"], ["wifi", "wifi"], ["pakai", "cek"], ["tidak ada tombol", "silang"], ["tidak", "silang"],
		["coba di lapangan", "main"], ["belajar gocekan", "gocek"],
		["geser sendiri", "atur"], ["susunan lain", "ganti"], ["letak tombol", "atur"], ["nama tim", "teman"], ["atur tombol", "atur"],
		["taktik", "taktik"], ["kamera", "kamera"], ["atur", "atur"],
		["ubah", "atur"], ["pensiun", "keluar"], ["bertahan", "sapu"],
		["pindah", "ganti"], ["latih", "latihan"], ["incar", "bintang"],
		["tawar", "ganti"], ["jual", "ganti"], ["beli", "tambah"],
		["cap jejak", "bola"], ["jalur baru", "tambah"], ["kenal", "atur"],
		["berangkat", "lari"], ["pinggir lapangan", "papan"], ["titip ke", "teman"], ["musim baru", "ulang"], ["bangun", "tribun"], ["main sendiri", "bola"], ["lapangan", "tribun"], ["uang", "koin"], ["intai", "cari"], ["klasemen", "piala"], ["laga", "bola"], ["ke kampung", "gocek"], ["pegang klub", "papan"], ["naik tingkat", "bintang"],
		["lewati", "terobos"], ["lanjut", "terobos"], ["kick off", "bola"],
		["permainan", "main"], ["tombol", "susun"], ["stik", "gocek"], ["grafis", "kamera"],
		["suara", "lonceng"], ["aksesibilitas", "mata"], ["tantangan", "bintang"],
		["belajar", "aturan"], ["rekor", "piala"], ["target klub", "bintang"],
		["pemain hebat", "akun"], ["wajah", "mata"], ["rambut", "atur"], ["badan", "baju"],
		["selebrasi", "bintang"], ["pasar", "toko"], ["pemain muda", "tambah"],
		["logo", "bintang"], ["seragam", "baju"], ["pemain", "teman"], ["jurus", "gocek"],
		["gocekan", "terobos"],
		["main", "main"], ["mulai", "main"], ["wifi", "wifi"], ["online", "dunia"],
	]
	for a in aturan:
		if x.begins_with(a[0]) or (" " + a[0]) in (" " + x):
			return a[1]
	return ""

## KAIN atau putih: biasa. KUNYIT: terpilih atau disarankan. CABAI: tombol utama. REDUP: terkunci. Lainnya: warnanya sendiri.
static func button(t: String, col: Color, size := Vector2(180, 64), font := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("pilihan")
	b.custom_minimum_size = size
	b.add_theme_font_override("font", badan(700))
	b.add_theme_font_size_override("font_size", ukuran(font))
	for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, KAIN if col != REDUP else SAMAR)
	b.add_theme_color_override("font_disabled_color", Color(KAIN, 0.4))
	var biasa := _tombol_sb(col, false)
	var tekan := _tombol_sb(col, true)
	var mati := _tombol_sb(REDUP, false)
	var kind := ikon_untuk(t)
	if kind != "":
		# Ikon di kiri, label bergeser lewat margin isi supaya tidak
		# tertimpa ikon walau teks diganti sesudah tombol dibuat.
		var geser := float(font) + 26.0
		for sb in [biasa, tekan, mati]:
			sb.content_margin_left = geser
			sb.content_margin_right = geser
			if size.x > 0.0:
				b.custom_minimum_size.x = size.x + geser - 10.0
		var ic := IconDraw.new()
		ic.kind = kind
		ic.ikut_teks = true
		ic.huruf = ukuran(font)
		ic.font_tombol = badan(700)
		ic.pemeta = ikon_untuk
		ic.col = KAIN if col != REDUP else SAMAR
		var uk := float(font) + 8.0
		ic.custom_minimum_size = Vector2(uk, uk)
		ic.size = Vector2(uk, uk)
		ic.position = Vector2(12, maxf(4.0, (size.y - uk) * 0.5) if size.y > 0.0 else 8.0)
		b.add_child(ic)
		# Weakref: panggilan tertunda bisa datang sesudah layar berganti
		# dan tombol dibebaskan; tangkapan langsung jadi Nil dan galat.
		var b_lemah: WeakRef = weakref(b)
		var ic_lemah: WeakRef = weakref(ic)
		var atur_ikon := func() -> void:
			var bb: Button = b_lemah.get_ref()
			var ii: Control = ic_lemah.get_ref()
			if bb == null or ii == null:
				return
			if bb.alignment != HORIZONTAL_ALIGNMENT_CENTER:
				ii.position = Vector2(12, maxf(4.0, (bb.size.y - uk) * 0.5))
				return
			var lebar_teks := badan(700).get_string_size(bb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ukuran(font)).x
			ii.position = Vector2(maxf(12.0, (bb.size.x - lebar_teks) * 0.5 - uk - 12.0), maxf(4.0, (bb.size.y - uk) * 0.5))
		b.resized.connect(atur_ikon)
		atur_ikon.call_deferred()
		if b.tooltip_text == "":
			b.tooltip_text = t
	b.add_theme_stylebox_override("normal", biasa)
	b.add_theme_stylebox_override("hover", biasa)
	b.add_theme_stylebox_override("pressed", tekan)
	b.add_theme_stylebox_override("hover_pressed", tekan)
	b.add_theme_stylebox_override("disabled", mati)
	b.pressed.connect(func() -> void: Suara.main("klik", 0.5))
	kenyal(b)
	return b

## Tombol mengempis saat ditekan, membal saat dilepas, dan sedikit membesar saat ditunjuk tetikus atau stik.
static func kenyal(b: BaseButton) -> void:
	var ke := func(skala: float, lama: float) -> void:
		if Settings.kurangi_gerak or not b.is_inside_tree() or b.disabled:
			return
		if b.has_meta("kenyal") and (b.get_meta("kenyal") as Tween).is_valid():
			(b.get_meta("kenyal") as Tween).kill()
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween().set_ignore_time_scale(true)
		tw.tween_property(b, "scale", Vector2.ONE * skala, lama).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		b.set_meta("kenyal", tw)
	b.button_down.connect(ke.bind(0.94, 0.09))
	b.button_up.connect(ke.bind(1.0, 0.28))
	b.mouse_entered.connect(ke.bind(1.03, 0.2))
	b.mouse_exited.connect(ke.bind(1.0, 0.2))
	b.focus_entered.connect(ke.bind(1.03, 0.2))
	b.focus_exited.connect(ke.bind(1.0, 0.2))

## Isian teks bergaya sama.
static func isian(e: LineEdit, size := 24) -> void:
	var sb := style(Color(0.03, 0.06, 0.10, 0.9), 5, 10, 2)
	sb.border_color = GARIS
	e.add_theme_stylebox_override("normal", sb)
	var f := style(Color(0.03, 0.06, 0.10, 0.9), 5, 10, 2)
	f.border_color = NYALA
	e.add_theme_stylebox_override("focus", f)
	e.add_theme_color_override("font_color", KAIN)
	e.add_theme_color_override("caret_color", NYALA)
	e.add_theme_font_override("font", badan())
	e.add_theme_font_size_override("font_size", ukuran(size))
	e.add_to_group("pilihan")

class CoinIcon extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.46
		draw_circle(c, r, TINTA)
		draw_circle(c, r * 0.84, EMAS)
		draw_circle(c, r * 0.5, Color("e39a00"))
		draw_circle(c, r * 0.36, EMAS)

## 12500 menjadi 12.500.
static func ribuan(n: int) -> String:
	var s := str(absi(n))
	var o := ""
	while s.length() > 3:
		o = "." + s.right(3) + o
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + o

static func coin_row(n: int, size := 28, col := TINTA) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var ic := CoinIcon.new()
	ic.custom_minimum_size = Vector2(size, size) * 1.1
	h.add_child(ic)
	h.add_child(label(ribuan(n), size, col))
	return h

class IconDraw extends Control:
	var kind := "bola"
	var col := Color.WHITE
	var ikut_teks := false    # ikon dari UI.button: ikut teks tombolnya
	var huruf := 24
	var font_tombol: Font
	var pemeta := Callable()  # ikon_untuk; kelas dalam tidak bisa memanggil fungsi statis luarnya
	var _mati := false
	var _teks := "\u0000"
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Ikon lepas tidak berubah sendiri; hanya ikon di dalam tombol yang
		# perlu memantau keadaan mati dan teks tombolnya. Dulu semua ikon
		# di menu menjalankan _process tiap bingkai walau diam.
		set_process(get_parent() is Button)
	func _process(_d: float) -> void:
		var induk := get_parent() as Button
		if induk == null:
			set_process(false)
			return
		if induk.disabled != _mati:
			_mati = induk.disabled
			modulate.a = 0.4 if _mati else 1.0
		if not ikut_teks or induk.text == _teks:
			return
		_teks = induk.text
		# Teks kosong berarti tombol ikon saja (mis. Aturan dan Tutup di
		# chat): ikonnya tetap. Teks tanpa pemetaan (mis. "Mengirim...")
		# juga tetap, hanya letaknya mengikuti panjang teks baru. Teks
		# yang berlawanan arti (Lihat menjadi Sembunyi) mengganti ikon.
		if _teks != "" and pemeta.is_valid():
			var baru: String = pemeta.call(_teks)
			if baru != "" and baru != kind:
				kind = baru
				queue_redraw()
		if induk.alignment == HORIZONTAL_ALIGNMENT_CENTER and induk.size.x > 0.0 and font_tombol != null:
			var lebar_teks := font_tombol.get_string_size(_teks, HORIZONTAL_ALIGNMENT_LEFT, -1, huruf).x
			position = Vector2(maxf(12.0, (induk.size.x - lebar_teks) * 0.5 - size.x - 12.0), maxf(4.0, (induk.size.y - size.y) * 0.5))
	func _draw() -> void:
		Ikon.draw(self, kind, size / 2.0, minf(size.x, size.y), col)

static func icon(kind: String, s := 40, col := TINTA) -> Control:
	var c := IconDraw.new()
	c.kind = kind
	c.col = terang(col)
	c.custom_minimum_size = Vector2(s, s)
	return c

## Bentuk spanduk: kain yang melendut dengan empat tali di sudut.
static func gambar_spanduk(ci: CanvasItem, r: Rect2, kain: Color, lendut := 10.0, goyang := 0.0, tali := 60.0) -> void:
	var atas := PackedVector2Array()
	var bawah := PackedVector2Array()
	var n := 18
	for i in n + 1:
		var t := float(i) / n
		var turun := 4.0 * t * (1.0 - t)
		var g := sin(t * 9.0 + goyang) * 2.0
		atas.append(Vector2(r.position.x + r.size.x * t, r.position.y + lendut * turun + g))
		bawah.append(Vector2(r.position.x + r.size.x * t, r.end.y + lendut * 1.25 * turun + g))
	for s in [[atas[0], Vector2(-0.35, -1.0)], [atas[n], Vector2(0.35, -1.0)]]:
		ci.draw_line(s[0], s[0] + s[1] * tali, TINTA, 4.0, true)
	var pts := atas.duplicate()
	var bl := bawah.duplicate()
	bl.reverse()
	pts.append_array(bl)
	var bayang := PackedVector2Array()
	for p in pts:
		bayang.append(p + Vector2(0, 7))
	ci.draw_colored_polygon(bayang, Color(TINTA, 0.4))
	ci.draw_colored_polygon(pts, kain)
	pts.append(pts[0])
	ci.draw_polyline(pts, TINTA, 4.0, true)
	for p in [atas[0] + Vector2(12, 12), atas[n] + Vector2(-12, 12), bawah[0] + Vector2(12, -12), bawah[n] + Vector2(-12, -12)]:
		ci.draw_circle(p, 4.5, TINTA)

## Tulisan spanduk: tepi tebal dan bayangan jatuh.
static func tulis_judul(ci: CanvasItem, t: String, pos: Vector2, lebar: float, ukuran: int, isi: Color, tepi := TINTA) -> void:
	var tb := int(ukuran * 0.24)
	ci.draw_string_outline(JUDUL, pos + Vector2(0, ukuran * 0.07), t, HORIZONTAL_ALIGNMENT_CENTER, lebar, ukuran, tb, tepi)
	ci.draw_string_outline(JUDUL, pos, t, HORIZONTAL_ALIGNMENT_CENTER, lebar, ukuran, tb, tepi)
	ci.draw_string(JUDUL, pos, t, HORIZONTAL_ALIGNMENT_CENTER, lebar, ukuran, isi)

## Isi layar masuk bergantian dari bawah. Kurangi gerak: langsung tampil
## di tempatnya, tanpa meluncur dan tanpa memudar.
static func masuk(nodes: Array, dari := Vector2(0, 34)) -> void:
	if Settings.kurangi_gerak:
		return
	var i := 0
	for n in nodes:
		var c: Control = n
		# Dipanggil dua kali untuk benda yang sama (layar dan isinya sendiri): yang lama
		# dihentikan dan tujuannya dipakai lagi, supaya kartunya tidak tertinggal melenceng.
		var p: Vector2 = c.get_meta("masuk_ke", c.position)
		if c.has_meta("masuk_tween") and is_instance_valid(c.get_meta("masuk_tween")):
			(c.get_meta("masuk_tween") as Tween).kill()
		c.modulate.a = 0.0
		c.position = p + dari
		var tw := c.create_tween().set_parallel(true)
		c.set_meta("masuk_ke", p)
		c.set_meta("masuk_tween", tw)
		tw.tween_property(c, "modulate:a", 1.0, 0.18).set_delay(0.05 * i)
		tw.tween_property(c, "position", p, 0.34).set_delay(0.05 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.finished.connect(func() -> void:
			c.remove_meta("masuk_ke")
			c.remove_meta("masuk_tween"))
		i += 1
