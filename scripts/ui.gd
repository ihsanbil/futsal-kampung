extends RefCounted
## Bahan antarmuka bersama. Papan kaca gelap di atas suasana kampung, yang terpilih menyala hijau.
## Tulisan biasa memakai Plus Jakarta Sans, judul besar Bowlby One.

const Ikon = preload("res://scripts/icons.gd")
const JUDUL := preload("res://assets/font/BowlbyOne-Regular.ttf")
const BADAN_DASAR := preload("res://assets/font/PlusJakartaSans.ttf")

const TINTA := Color("1d1a2b")
const KAIN := Color("fffaf0")
const CABAI := Color("e3262e")
const KUNYIT := Color("ffc21a")
const DAUN := Color("1b9a45")
const LANGIT := Color("1c6fc4")
const SAMAR := Color(0.114, 0.102, 0.169, 0.66)
const REDUP := Color("46566f")

const PAPAN := Color(0.118, 0.157, 0.220, 0.93)      # dasar panel
const PAPAN2 := Color("33435a")                       # tombol biasa
const GARIS := Color("4d6384")
const NEON := Color("4ff08c")

## Warna tulisan dan ikon di atas papan gelap.
static func terang(col: Color) -> Color:
	for it in [[TINTA, Color("eef3fb")], [CABAI, Color("ff7466")], [DAUN, Color("5fe894")], [LANGIT, Color("7cc0ff")]]:
		var d: Color = it[0]
		if absf(col.r - d.r) + absf(col.g - d.g) + absf(col.b - d.b) < 0.02:
			return Color(it[1], col.a)
	return col

static var _badan := {}

static func badan(tebal := 700) -> Font:
	if not _badan.has(tebal):
		var f := FontVariation.new()
		f.base_font = BADAN_DASAR
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): tebal}
		_badan[tebal] = f
	return _badan[tebal]

## Tulisan. Warna terang otomatis diberi tepi tinta supaya terbaca di atas lapangan.
static func label(t: String, size := 24, col := TINTA, outline := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", badan())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", terang(col))
	if outline and col.get_luminance() > 0.6:
		l.add_theme_color_override("font_outline_color", TINTA)
		l.add_theme_constant_override("outline_size", maxi(4, int(size * 0.26)))
	return l

static func judul(t: String, size := 40, col := TINTA) -> Label:
	var l := label(t, size, col)
	l.add_theme_font_override("font", JUDUL)
	return l

static func style(col: Color, radius := 12, pad := 16, tepi := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if tepi > 0:
		sb.border_color = TINTA
		sb.set_border_width_all(tepi)
	return sb

static func panel(col := KAIN, radius := 12, pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := style(PAPAN if col == KAIN else col, radius, pad, 2)
	sb.border_color = GARIS
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	p.add_theme_stylebox_override("panel", sb)
	return p

static func _tombol_sb(col: Color, bawah: int, pad_atas: int) -> StyleBoxFlat:
	var menyala := col == KUNYIT
	var biasa := col == KAIN or col == Color.WHITE
	var sb := style(Color("1d6b48") if menyala else (PAPAN2 if biasa else col), 10, 10, 2)
	sb.border_color = NEON if menyala else (GARIS if biasa else col.lightened(0.28))
	if bawah < 8:
		sb.bg_color = sb.bg_color.lightened(0.12)
	if menyala:
		sb.shadow_color = Color(NEON, 0.35)
		sb.shadow_size = 7
	sb.content_margin_top = pad_atas
	sb.content_margin_bottom = 8 + 8 - pad_atas
	return sb

## Tombol kaca. KAIN atau putih: biasa. KUNYIT: terpilih atau disarankan, menyala hijau. Lainnya: warnanya sendiri.
static func button(t: String, col: Color, size := Vector2(180, 64), font := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	b.add_theme_font_override("font", badan(800))
	b.add_theme_font_size_override("font_size", font)
	var isi := KAIN
	for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, isi)
	b.add_theme_color_override("font_disabled_color", Color(isi, 0.5))
	b.add_theme_stylebox_override("normal", _tombol_sb(col, 8, 8))
	b.add_theme_stylebox_override("hover", _tombol_sb(col, 8, 8))
	var tekan := _tombol_sb(col, 3, 10)
	b.add_theme_stylebox_override("pressed", tekan)
	b.add_theme_stylebox_override("hover_pressed", tekan)
	b.add_theme_stylebox_override("disabled", _tombol_sb(col.lerp(PAPAN2, 0.75), 8, 8))
	b.pressed.connect(func() -> void: Suara.main("klik", 0.5))
	return b

## Isian teks bergaya sama.
static func isian(e: LineEdit, size := 24) -> void:
	var sb := style(Color("18212f"), 10, 10, 2)
	sb.border_color = GARIS
	e.add_theme_stylebox_override("normal", sb)
	var f := style(Color("18212f"), 10, 10, 2)
	f.border_color = NEON
	e.add_theme_stylebox_override("focus", f)
	e.add_theme_color_override("font_color", KAIN)
	e.add_theme_color_override("caret_color", NEON)
	e.add_theme_font_override("font", badan())
	e.add_theme_font_size_override("font_size", size)

class CoinIcon extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.46
		draw_circle(c, r, TINTA)
		draw_circle(c, r * 0.84, KUNYIT)
		draw_circle(c, r * 0.5, Color("e39a00"))
		draw_circle(c, r * 0.36, KUNYIT)

static func coin_row(n: int, size := 28, col := TINTA) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var ic := CoinIcon.new()
	ic.custom_minimum_size = Vector2(size, size) * 1.1
	h.add_child(ic)
	h.add_child(label(str(n), size, col))
	return h

class IconDraw extends Control:
	var kind := "bola"
	var col := Color.WHITE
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

## Isi layar masuk bergantian dari bawah.
static func masuk(nodes: Array, dari := Vector2(0, 34)) -> void:
	var i := 0
	for n in nodes:
		var c: Control = n
		var p := c.position
		c.modulate.a = 0.0
		c.position = p + dari
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.18).set_delay(0.05 * i)
		tw.tween_property(c, "position", p, 0.34).set_delay(0.05 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1
