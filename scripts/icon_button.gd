extends Button
## Tombol bulat atau kotak dengan ikon gambar; tulisan kecil di bawah ikon bila perlu.

const Ikon = preload("res://scripts/icons.gd")

var kind := "main"
var bg := Color("c8102e")
var fg := Color.WHITE
var round_shape := true
var caption := ""
var caption_size := 18

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	text = ""
	resized.connect(_center_pivot)
	button_down.connect(func() -> void: scale = Vector2(0.93, 0.93))
	button_up.connect(func() -> void: scale = Vector2.ONE)
	_center_pivot()

func _center_pivot() -> void:
	pivot_offset = size / 2.0

func _draw() -> void:
	var a := 0.4 if disabled else 1.0
	var c := size / 2.0
	var s := minf(size.x, size.y)
	if round_shape:
		draw_circle(c + Vector2(0, 4), s * 0.5, Color(0, 0, 0, 0.25 * a))
		draw_circle(c, s * 0.5, Color(bg, bg.a * a))
		draw_arc(c, s * 0.5 - 2.0, 0.0, TAU, 48, Color(1, 1, 1, 0.35 * a), 3.0, true)
		Ikon.draw(self, kind, c, s * 0.55, Color(fg, a))
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(bg, bg.a * a)
		sb.set_corner_radius_all(int(minf(28.0, s * 0.25)))
		sb.shadow_color = Color(0, 0, 0, 0.3)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 4)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var icon_c := Vector2(c.x, c.y - (caption_size * 0.6 if caption != "" else 0.0))
		Ikon.draw(self, kind, icon_c, s * (0.42 if caption != "" else 0.55), Color(fg, a))
		if caption != "":
			var f := ThemeDB.fallback_font
			draw_string(f, Vector2(0, size.y - caption_size * 0.7), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, caption_size, Color(fg, 0.9 * a))
