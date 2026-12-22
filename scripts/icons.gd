extends RefCounted
## Ikon digambar dengan garis dan bidang, tanpa font, supaya tombol tidak perlu tulisan.

static func _poly(ci: CanvasItem, c: Vector2, s: float, pts: Array, col: Color) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + Vector2(v) * s)
	ci.draw_colored_polygon(p, col)

static func _line(ci: CanvasItem, c: Vector2, s: float, pts: Array, col: Color, w: float) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + Vector2(v) * s)
	ci.draw_polyline(p, col, w * s, true)

static func draw(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"main":
			_poly(ci, c, s, [Vector2(-0.3, -0.42), Vector2(0.45, 0.0), Vector2(-0.3, 0.42)], col)
		"bola":
			ci.draw_arc(c, 0.42 * s, 0.0, TAU, 40, col, 0.08 * s, true)
			var pent := []
			for k in 5:
				var a := -PI / 2.0 + TAU * k / 5.0
				pent.append(Vector2(cos(a), sin(a)) * 0.17)
			_poly(ci, c, s, pent, col)
			for v in pent:
				var dv: Vector2 = v
				ci.draw_line(c + dv * s, c + dv.normalized() * 0.42 * s, col, 0.06 * s, true)
		"oper":
			_line(ci, c, s, [Vector2(-0.42, 0.0), Vector2(0.18, 0.0)], col, 0.13)
			_poly(ci, c, s, [Vector2(0.08, -0.26), Vector2(0.46, 0.0), Vector2(0.08, 0.26)], col)
		"terobos":
			_line(ci, c, s, [Vector2(-0.42, -0.3), Vector2(-0.08, 0.0), Vector2(-0.42, 0.3)], col, 0.12)
			_line(ci, c, s, [Vector2(-0.02, -0.3), Vector2(0.32, 0.0), Vector2(-0.02, 0.3)], col, 0.12)
			ci.draw_circle(c + Vector2(0.42, 0.0) * s, 0.07 * s, col)
		"lari":
			_poly(ci, c, s, [Vector2(0.08, -0.48), Vector2(-0.3, 0.06), Vector2(-0.02, 0.06), Vector2(-0.12, 0.48), Vector2(0.3, -0.1), Vector2(0.02, -0.1), Vector2(0.16, -0.48)], col)
		"jeda":
			ci.draw_rect(Rect2(c + Vector2(-0.28, -0.32) * s, Vector2(0.18, 0.64) * s), col)
			ci.draw_rect(Rect2(c + Vector2(0.1, -0.32) * s, Vector2(0.18, 0.64) * s), col)
		"rumah":
			_poly(ci, c, s, [Vector2(0.0, -0.45), Vector2(0.45, -0.05), Vector2(0.32, -0.05), Vector2(0.32, 0.4), Vector2(0.1, 0.4), Vector2(0.1, 0.12), Vector2(-0.1, 0.12), Vector2(-0.1, 0.4), Vector2(-0.32, 0.4), Vector2(-0.32, -0.05), Vector2(-0.45, -0.05)], col)
		"ulang":
			ci.draw_arc(c, 0.32 * s, -PI * 0.15, PI * 1.45, 32, col, 0.11 * s, true)
			var tip := c + Vector2(cos(-PI * 0.15), sin(-PI * 0.15)) * 0.32 * s
			_poly(ci, tip, s, [Vector2(-0.18, -0.08), Vector2(0.14, -0.14), Vector2(0.04, 0.18)], col)
		"latihan":
			ci.draw_arc(c, 0.42 * s, 0.0, TAU, 40, col, 0.08 * s, true)
			ci.draw_arc(c, 0.25 * s, 0.0, TAU, 32, col, 0.08 * s, true)
			ci.draw_circle(c, 0.09 * s, col)
		"atur":
			for k in 8:
				var a := TAU * k / 8.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				_poly(ci, c, s, [d * 0.3 - n * 0.08, d * 0.47 - n * 0.06, d * 0.47 + n * 0.06, d * 0.3 + n * 0.08], col)
			ci.draw_arc(c, 0.25 * s, 0.0, TAU, 32, col, 0.13 * s, true)
		"kembali":
			_line(ci, c, s, [Vector2(0.4, 0.0), Vector2(-0.15, 0.0)], col, 0.13)
			_poly(ci, c, s, [Vector2(-0.05, -0.26), Vector2(-0.44, 0.0), Vector2(-0.05, 0.26)], col)
		"silang":
			_line(ci, c, s, [Vector2(-0.3, -0.3), Vector2(0.3, 0.3)], col, 0.13)
			_line(ci, c, s, [Vector2(0.3, -0.3), Vector2(-0.3, 0.3)], col, 0.13)
		"piala":
			_poly(ci, c, s, [Vector2(-0.3, -0.4), Vector2(0.3, -0.4), Vector2(0.24, -0.05), Vector2(0.08, 0.1), Vector2(0.08, 0.26), Vector2(0.22, 0.38), Vector2(-0.22, 0.38), Vector2(-0.08, 0.26), Vector2(-0.08, 0.1), Vector2(-0.24, -0.05)], col)
			ci.draw_arc(c + Vector2(-0.3, -0.24) * s, 0.12 * s, PI * 0.5, PI * 1.5, 12, col, 0.06 * s, true)
			ci.draw_arc(c + Vector2(0.3, -0.24) * s, 0.12 * s, -PI * 0.5, PI * 0.5, 12, col, 0.06 * s, true)
		_:
			ci.draw_circle(c, 0.3 * s, col)
