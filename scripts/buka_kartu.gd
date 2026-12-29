extends Control
## Buka pack: bungkus foil bergetar selagi server mengundi, robek, lalu kartunya keluar dan dibalik.
## Seluruh adegan satu Tween; ketuk layar untuk langsung ke hasilnya.

signal lagi
signal tutup

const UI = preload("res://scripts/ui.gd")
const Dasar = preload("res://scripts/layar/dasar.gd")
const Kartu = preload("res://scripts/kartu_pemain.gd")
const BUNGKUS := preload("res://assets/kartu/bungkus.webp")
const SOBEK := 0.082              # letak robekan, bagian dari tinggi bungkus
const URUT := {"biasa": 0, "langka": 1, "epik": 2, "legenda": 3}

var w := 1280.0
var h := 720.0
var daftar := []
var harga := 100
var bisa_lagi := true
var terbuka := false              # semua kartu sudah kelihatan

var _tunggu := 0.0
var _cahaya: TextureRect
var _sinar: Sinar
var _kilat: ColorRect
var _bungkus: Control
var _atas: TextureRect
var _bawah: TextureRect
var _kata: Label
var _kaki: Control
var _tw: Tween

func _ready() -> void:
	size = Vector2(w, h)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var gelap := ColorRect.new()
	gelap.color = Color(0.008, 0.022, 0.045, 0.96)
	gelap.size = size
	gelap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gelap)
	_sinar = Sinar.new()
	_sinar.position = Vector2(w * 0.5, h * 0.42)
	_sinar.modulate.a = 0.0
	add_child(_sinar)
	_cahaya = TextureRect.new()
	_cahaya.texture = bulatan()
	_cahaya.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cahaya.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cahaya.size = Vector2.ONE * h * 1.5
	_cahaya.position = Vector2(w * 0.5, h * 0.42) - _cahaya.size * 0.5
	_cahaya.pivot_offset = _cahaya.size * 0.5
	_cahaya.modulate = Color(0.25, 0.7, 0.95, 0.35)
	add_child(_cahaya)
	_buat_bungkus()
	_kata = Dasar.tulisan("", 24, UI.KAIN, true)
	_kata.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kata.position = Vector2(0, h - 150.0)
	_kata.size = Vector2(w, 34)
	_kata.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kata)
	_kilat = ColorRect.new()
	_kilat.color = Color(1, 1, 1, 0)
	_kilat.size = size
	_kilat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kilat)
	if not daftar.is_empty():
		_mulai()

func _buat_bungkus() -> void:
	var t := h * 0.66
	var ukuran := Vector2(t * BUNGKUS.get_width() / BUNGKUS.get_height(), t)
	_bungkus = Control.new()
	_bungkus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bungkus.size = ukuran
	_bungkus.pivot_offset = ukuran * 0.5
	_bungkus.position = Vector2(w * 0.5, h * 0.42) - ukuran * 0.5
	add_child(_bungkus)
	var asli := Vector2(BUNGKUS.get_size())
	for i in 2:
		var g := AtlasTexture.new()
		g.atlas = BUNGKUS
		g.region = Rect2(0, 0, asli.x, asli.y * SOBEK) if i == 0 else Rect2(0, asli.y * SOBEK, asli.x, asli.y * (1.0 - SOBEK))
		var r := TextureRect.new()
		r.texture = g
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2(0, 0 if i == 0 else ukuran.y * SOBEK)
		r.size = Vector2(ukuran.x, ukuran.y * (SOBEK if i == 0 else 1.0 - SOBEK))
		_bungkus.add_child(r)
		if i == 0:
			_atas = r
		else:
			_bawah = r

static func bulatan() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

## Selagi menunggu server: bungkus bernapas dan sesekali bergetar.
func _process(dt: float) -> void:
	if not daftar.is_empty() or Settings.kurangi_gerak:
		return
	_tunggu += dt
	var getar := pow(maxf(0.0, sin(_tunggu * 3.1)), 6.0)
	_bungkus.rotation = sin(_tunggu * 46.0) * 0.022 * getar
	_bungkus.scale = Vector2.ONE * (1.0 + 0.012 * sin(_tunggu * 3.1))

func kabar(ke: int, dari: int) -> void:
	_kata.text = "" if dari < 2 else "Mengundi kartu %d dari %d" % [ke, dari]

func hasil(p_daftar: Array) -> void:
	daftar = p_daftar
	_mulai()

func _terbaik() -> String:
	var t := "biasa"
	for x in daftar:
		var n := String((x["item"] as Dictionary).get("tingkat", "biasa"))
		if int(URUT.get(n, 0)) > int(URUT[t]):
			t = n
	return t

func _mulai() -> void:
	_kata.text = ""
	var terbaik := _terbaik()
	var warna: Color = Kartu.RUPA[terbaik][4]
	var istimewa: bool = URUT[terbaik] >= 2
	daftar.sort_custom(func(a, b) -> bool: return int(a["item"].get("rating", 0)) > int(b["item"].get("rating", 0)))
	var kartu := _tata()
	var n := kartu.size()
	_buat_kaki()
	if Settings.kurangi_gerak:
		_bungkus.visible = false
		_cahaya.modulate = Color(warna, 0.4)
		for k in kartu:
			k.terbalik = false
		_selesai(kartu, istimewa)
		return
	_tw = create_tween().set_parallel(true)
	var t := 0.0
	# getaran makin kencang, cahayanya mulai membocorkan tingkat kartu terbaik
	_tw.tween_method(func(x: float) -> void:
		_bungkus.rotation = sin(x * 60.0) * 0.045 * x
		_bungkus.scale = Vector2.ONE * (1.0 + 0.07 * x), 0.0, 1.0, 0.6)
	_tw.tween_property(_cahaya, "modulate", Color(warna, 0.75), 0.6)
	t = 0.6
	_tw.tween_callback(Suara.main.bind("jaring", 0.8, 1.25)).set_delay(t)
	_tw.tween_property(_kilat, "color:a", 0.85, 0.05).set_delay(t)
	_tw.tween_property(_kilat, "color:a", 0.0, 0.35).set_delay(t + 0.05)
	_atas.pivot_offset = Vector2(0, _atas.size.y)
	_tw.tween_property(_atas, "position", Vector2(90, -h * 0.34), 0.5).set_delay(t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_atas, "rotation", 0.9, 0.5).set_delay(t)
	_tw.tween_property(_atas, "modulate:a", 0.0, 0.3).set_delay(t + 0.2)
	_tw.tween_property(_bungkus, "rotation", 0.0, 0.1).set_delay(t)
	_tw.tween_property(_bungkus, "position:y", h * 1.05, 0.5).set_delay(t + 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for i in n:
		var k: Control = kartu[i]
		var tuju := k.position
		k.position = Vector2(w * 0.5, h * 0.42) - k.size * 0.5
		k.scale = Vector2.ONE * 0.35
		k.modulate.a = 0.0
		var d := t + 0.05 + 0.045 * i
		_tw.tween_property(k, "modulate:a", 1.0, 0.1).set_delay(d)
		_tw.tween_property(k, "position", tuju, 0.45).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_property(k, "scale", Vector2.ONE, 0.45).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# yang terbaik di kiri atas, dibalik paling akhir
	t += 0.65 + 0.045 * n
	for i in range(n - 1, -1, -1):
		var k: Control = kartu[i]
		var besar: int = URUT.get(String(k.item.get("tingkat", "biasa")), 0)
		if besar >= 2:
			t += 0.30 if n > 1 else 0.45      # tahan napas sebelum kartu istimewa
			_tw.tween_property(_sinar, "modulate", Color(Kartu.RUPA[k.tingkat()][4], 0.55), 0.35).set_delay(t - 0.3)
		_tw.tween_property(k, "scale:x", 0.0, 0.11).set_delay(t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tw.tween_callback(func() -> void:
			k.terbalik = false
			if besar >= 2:
				_percik(k)).set_delay(t + 0.11)
		_tw.tween_callback(Suara.main.bind("naik" if besar >= 2 else "koin", 0.8 if besar >= 2 else 0.4, 1.0 + 0.04 * (n - i))).set_delay(t + 0.11)
		_tw.tween_property(k, "scale:x", 1.0, 0.24).set_delay(t + 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t += 0.13
	_tw.chain().tween_callback(_selesai.bind(kartu, istimewa))

## Letak akhir kartu: satu besar di tengah, atau dua baris berisi lima.
func _tata() -> Array:
	var n := daftar.size()
	var kolom := mini(n, 5)
	var baris := ceili(n / float(kolom))
	var tersisa := h - 186.0
	var t := minf(tersisa, 512.0) if n == 1 else (tersisa - 22.0 * (baris - 1)) / baris
	var ukuran := Vector2(t / Kartu.RASIO, t)
	var jarak := 18.0
	var out := []
	for i in n:
		var k := Kartu.new()
		k.atur(daftar[i]["item"], true, n > 1)
		k.terbalik = true
		k.size = ukuran
		k.pivot_offset = ukuran * 0.5
		var di_baris := mini(kolom, n - int(i / kolom) * kolom)
		k.position = Vector2(w * 0.5 - (di_baris * (ukuran.x + jarak) - jarak) * 0.5 + (i % kolom) * (ukuran.x + jarak), 28.0 + int(i / kolom) * (t + 22.0))
		add_child(k)
		out.append(k)
	move_child(_kilat, -1)
	return out

func _selesai(kartu: Array, istimewa: bool) -> void:
	if terbuka:
		return
	terbuka = true
	var baru := 0
	var kembali := 0
	for i in kartu.size():
		var dobel := bool(daftar[i].get("duplikat", false))
		baru += int(not dobel)
		kembali += int(daftar[i].get("kembaliKoin", 0))
		kartu[i].berkilau()
		if kartu.size() > 1:
			_tanda(kartu[i], dobel, int(daftar[i].get("kembaliKoin", 0)))
	if kartu.size() == 1:
		_kata.text = "Kartu baru untuk koleksimu" if baru == 1 else "Sudah punya, %d koin kembali" % kembali
	else:
		_kata.text = "%d kartu baru" % baru + (", %d koin kembali dari yang dobel" % kembali if kembali > 0 else "")
	if istimewa:
		Suara.main("sorak", 0.5)
	_kaki.visible = true
	_kaki.modulate.a = 0.0
	_kaki.create_tween().tween_property(_kaki, "modulate:a", 1.0, 0.18)

## Tanda kecil di tepi bawah kartu: baru, atau koin yang kembali.
func _tanda(k: Control, dobel: bool, koin: int) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("0a1826") if dobel else UI.KUNYIT
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 5)
	p.add_child(b)
	if dobel:
		var c := UI.CoinIcon.new()
		c.custom_minimum_size = Vector2(17, 17)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(c)
	var l := Dasar.tulisan("+%d" % koin if dobel else "Baru", 16, UI.EMAS if dobel else UI.KAIN, true)
	if not dobel:
		l.add_theme_color_override("font_color", UI.TINTA)
	b.add_child(l)
	add_child(p)
	move_child(p, _kaki.get_index())
	p.reset_size()
	p.position = k.position + Vector2((k.size.x - p.size.x) * 0.5, k.size.y - p.size.y * 0.5)

func _buat_kaki() -> void:
	_kaki = Control.new()
	_kaki.visible = false
	_kaki.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kaki)
	var b := Dasar.baris(14)
	b.size = Vector2(620, 66)
	b.position = Vector2(w * 0.5 - 310.0, h - 100.0)
	_kaki.add_child(b)
	var a := tombol_koin("Buka lagi", harga, UI.CABAI if bisa_lagi else UI.REDUP, Vector2(300, 66))
	a.disabled = not bisa_lagi
	a.pressed.connect(func() -> void: lagi.emit())
	var c := UI.button("Selesai", UI.KAIN, Vector2(300, 66), 23)
	c.pressed.connect(func() -> void: tutup.emit())
	for x in [a, c]:
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(x)

## Tombol berharga: tulisan, lalu koin dan angkanya.
static func tombol_koin(teks: String, harga_: int, warna: Color, ukuran: Vector2) -> Button:
	var b := UI.button("", warna, ukuran, 23)
	b.tooltip_text = teks
	b.size = ukuran
	var isi := HBoxContainer.new()
	isi.alignment = BoxContainer.ALIGNMENT_CENTER
	isi.add_theme_constant_override("separation", 9)
	isi.set_anchors_preset(Control.PRESET_FULL_RECT)
	isi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(isi)
	isi.add_child(Dasar.tulisan(teks, 24, UI.KAIN, true))
	var jeda := Control.new()
	jeda.custom_minimum_size.x = 2
	isi.add_child(jeda)
	var c := UI.CoinIcon.new()
	c.custom_minimum_size = Vector2(24, 24)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	isi.add_child(c)
	isi.add_child(Dasar.tulisan(UI.ribuan(harga_), 24, UI.EMAS, true))
	for x in isi.get_children():
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if warna == UI.REDUP:
		isi.modulate.a = 0.5
	return b

func _percik(k: Control) -> void:
	if Settings.grafis == 0:
		return
	var p := Percik.new()
	p.warna = Kartu.RUPA[k.tingkat()][4]
	p.position = k.position + k.size * 0.5
	p.jari = k.size * 0.5
	add_child(p)
	move_child(p, _kata.get_index())

func lewati() -> void:
	if _tw != null and _tw.is_valid() and not terbuka:
		_tw.custom_step(60.0)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		lewati()
		accept_event()

## Berkas sinar yang berputar pelan di belakang kartu istimewa.
class Sinar extends Control:
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(not Settings.kurangi_gerak and Settings.grafis > 0)
	func _process(dt: float) -> void:
		if modulate.a > 0.01:
			rotation += dt * 0.10
	func _draw() -> void:
		for i in 14:
			var a := TAU * i / 14.0
			var l := 0.10 if i % 2 == 0 else 0.055
			draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - l) * 900.0, Vector2.from_angle(a + l) * 900.0]),
				PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))

## Percikan sekali jalan dari tepi kartu, lalu hilang sendiri.
class Percik extends Control:
	const LAMA := 0.9
	var warna := Color.WHITE
	var jari := Vector2(100, 140)
	var _t := 0.0
	var _b := []
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := RandomNumberGenerator.new()
		for i in 46:
			var a := r.randf() * TAU
			var arah := Vector2.from_angle(a)
			_b.append([arah * jari * 0.95, arah * r.randf_range(140.0, 460.0), r.randf_range(2.0, 5.0), r.randf_range(0.6, 1.0)])
	func _process(dt: float) -> void:
		_t += dt
		if _t > LAMA:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		for b in _b:
			var u: float = clampf(_t / (LAMA * b[3]), 0.0, 1.0)
			var laju := 1.0 - pow(1.0 - u, 2.6)
			var p: Vector2 = b[0] + b[1] * laju * 0.6 + Vector2(0, 120.0 * u * u)
			var ekor: Vector2 = (b[1] as Vector2).normalized() * 16.0 * (1.0 - u)
			draw_line(p - ekor, p, Color(warna.lightened(0.4), (1.0 - u)), b[2] * (1.0 - u * 0.6), true)
