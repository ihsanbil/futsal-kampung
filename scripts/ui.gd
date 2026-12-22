extends RefCounted
## Bahan antarmuka bersama: tulisan, panel, tombol berwarna, baris koin.

const Ikon = preload("res://scripts/icons.gd")

static func label(t: String, size := 24, col := Color.WHITE, outline := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("outline_size", maxi(2, int(size * 0.14)))
	return l

static func style(col: Color, radius := 18, pad := 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func panel(col := Color(0.05, 0.08, 0.16, 0.9), radius := 18, pad := 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(col, radius, pad))
	return p

static func button(t: String, col: Color, size := Vector2(180, 64), font := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	b.add_theme_stylebox_override("normal", style(col, 16, 10))
	b.add_theme_stylebox_override("hover", style(col.lightened(0.08), 16, 10))
	b.add_theme_stylebox_override("pressed", style(col.darkened(0.2), 16, 10))
	b.add_theme_stylebox_override("disabled", style(Color(col, 0.4), 16, 10))
	return b

class CoinIcon extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.46
		draw_circle(c, r, Color("f2b705"))
		draw_circle(c, r * 0.72, Color("ffd640"))
		draw_arc(c, r * 0.72, 0, TAU, 24, Color("b8860b"), r * 0.12, true)

static func coin_row(n: int, size := 28) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ic := CoinIcon.new()
	ic.custom_minimum_size = Vector2(size, size)
	h.add_child(ic)
	h.add_child(label(str(n), size, Color("ffe14a")))
	return h

class IconDraw extends Control:
	var kind := "bola"
	var col := Color.WHITE
	func _draw() -> void:
		Ikon.draw(self, kind, size / 2.0, minf(size.x, size.y), col)

static func icon(kind: String, s := 40, col := Color.WHITE) -> Control:
	var c := IconDraw.new()
	c.kind = kind
	c.col = col
	c.custom_minimum_size = Vector2(s, s)
	return c
