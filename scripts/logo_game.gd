extends Control
## Logo FUTSAL 27 dari gambar pemilik (tools/bikin_logo.py) dan semboyannya. Ukuran asal 420 x 150.

const UI = preload("res://scripts/ui.gd")
const GAMBAR := preload("res://assets/menu/logo.png")
@export var slogan := true

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	var s := size.x / 420.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	draw_texture_rect(GAMBAR, Rect2(-14, 0, 440, 440.0 * GAMBAR.get_height() / GAMBAR.get_width()), false)
	if slogan:
		draw_string(UI.badan(600), Vector2(40, 138), "DARI GANG SAMPAI ARENA NASIONAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.SAMAR)
