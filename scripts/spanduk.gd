extends Control
## Spanduk kain yang bergoyang pelan, untuk judul besar.

const UI = preload("res://scripts/ui.gd")

var baris := []        # [teks, ukuran, warna, tepi atau null]
var kain := Color("1c2738")
var tali := 60.0
var _t := 0.0

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _draw() -> void:
	UI.gambar_spanduk(self, Rect2(Vector2.ZERO, size), kain, 10.0, _t * 1.6, tali)
	var tinggi := 0.0
	for b in baris:
		tinggi += float(b[1]) * 1.12
	var y := (size.y - tinggi) * 0.5 + 8.0
	for b in baris:
		y += float(b[1]) * 0.95
		if b[3] == null:
			draw_string(UI.JUDUL, Vector2(0, y), b[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, b[1], b[2])
		else:
			UI.tulis_judul(self, b[0], Vector2(0, y), size.x, b[1], b[2], b[3])
		y += float(b[1]) * 0.17
