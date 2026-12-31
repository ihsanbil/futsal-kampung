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

## Orang dari garis tebal: [kepala, lalu garis tangan, badan, dan kaki].
const ORANG := {
	"g_lambai": [Vector2(0.02, -0.33), [[-0.3, 0.12], [-0.16, -0.08], [0.18, -0.08], [0.27, -0.42]], [[0.01, -0.08], [0.0, 0.14]], [[-0.13, 0.46], [-0.08, 0.14], [0.08, 0.14], [0.13, 0.46]]],
	"g_joget": [Vector2(-0.04, -0.34), [[-0.36, -0.26], [-0.18, -0.06], [0.16, -0.1], [0.3, 0.1]], [[-0.01, -0.09], [0.06, 0.13]], [[-0.24, 0.42], [-0.04, 0.32], [0.05, 0.13], [0.26, 0.24], [0.2, 0.46]]],
	"g_samba": [Vector2(0.06, -0.34), [[-0.24, -0.3], [-0.32, -0.08], [0.0, -0.1], [0.3, 0.02], [0.36, -0.2]], [[0.02, -0.1], [-0.06, 0.12]], [[0.08, 0.46], [-0.08, 0.3], [-0.06, 0.12], [0.1, 0.26], [-0.2, 0.44]]],
	"g_salto": [Vector2(-0.14, 0.24), [[-0.42, 0.3], [-0.22, 0.02], [0.02, 0.12], [0.16, 0.36]], [[-0.1, 0.06], [0.06, -0.12]], [[-0.18, -0.4], [0.02, -0.24], [0.06, -0.12], [0.26, -0.16], [0.42, -0.36]]],
	"g_bangga": [Vector2(0.0, -0.32), [[-0.42, -0.18], [-0.18, -0.08], [0.18, -0.08], [0.42, -0.18]], [[0.0, -0.08], [0.0, 0.14]], [[-0.18, 0.46], [-0.08, 0.14], [0.08, 0.14], [0.18, 0.46]]],
	"g_tinju": [Vector2(-0.05, -0.28), [[-0.3, 0.08], [-0.32, -0.08], [0.1, -0.06], [0.24, -0.2], [0.2, -0.46]], [[-0.05, -0.04], [-0.02, 0.16]], [[-0.24, 0.46], [-0.1, 0.32], [-0.02, 0.16], [0.18, 0.24], [0.14, 0.46]]],
	"g_juggling": [Vector2(-0.1, -0.34), [[-0.42, 0.02], [-0.26, -0.08], [0.06, -0.08], [0.22, -0.24]], [[-0.1, -0.08], [-0.08, 0.14]], [[-0.18, 0.46], [-0.1, 0.14], [0.12, 0.2], [0.14, 0.42], [0.26, 0.4]]],
}

static func _orang(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	var o: Array = ORANG[kind]
	ci.draw_circle(c + o[0] * s, 0.115 * s, col, true, -1.0, true)
	for i in range(1, 4):
		var p := PackedVector2Array()
		for t in o[i]:
			p.append(c + Vector2(t[0], t[1]) * s)
		var w := (0.15 if i == 2 else 0.105) * s
		ci.draw_polyline(p, col, w, true)
		for q in p:
			ci.draw_circle(q, w * 0.5, col, true, -1.0, true)
	if kind == "g_juggling":
		ci.draw_circle(c + Vector2(0.33, 0.2) * s, 0.11 * s, col, true, -1.0, true)

static func draw(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"main":
			_poly(ci, c, s, [Vector2(-0.3, -0.42), Vector2(0.45, 0.0), Vector2(-0.3, 0.42)], col)
		"lewati":
			for x in [-0.42, -0.04]:
				_poly(ci, c, s, [Vector2(x, -0.32), Vector2(x + 0.38, 0.0), Vector2(x, 0.32)], col)
			_poly(ci, c, s, [Vector2(0.34, -0.32), Vector2(0.44, -0.32), Vector2(0.44, 0.32), Vector2(0.34, 0.32)], col)
		"tas":
			ci.draw_arc(c + Vector2(0, -0.28) * s, 0.13 * s, PI, TAU, 12, col, 0.07 * s, true)
			_poly(ci, c, s, [Vector2(-0.32, 0.42), Vector2(-0.34, -0.06), Vector2(-0.24, -0.26), Vector2(-0.1, -0.33), Vector2(0.1, -0.33), Vector2(0.24, -0.26), Vector2(0.34, -0.06), Vector2(0.32, 0.42)], col)
			_line(ci, c, s, [Vector2(-0.2, 0.1), Vector2(0.2, 0.1), Vector2(0.2, 0.32), Vector2(-0.2, 0.32), Vector2(-0.2, 0.1)], Color(0, 0, 0, 0.55), 0.05)
		"g_lambai", "g_joget", "g_samba", "g_salto", "g_bangga", "g_tinju", "g_juggling":
			_orang(ci, kind, c, s, col)
		"peta":
			_poly(ci, c, s, [Vector2(-0.44, -0.24), Vector2(-0.17, -0.38), Vector2(-0.17, 0.26), Vector2(-0.44, 0.4)], col)
			_poly(ci, c, s, [Vector2(-0.11, -0.38), Vector2(0.12, -0.26), Vector2(0.12, 0.38), Vector2(-0.11, 0.26)], Color(col, col.a * 0.72))
			_poly(ci, c, s, [Vector2(0.18, -0.26), Vector2(0.44, -0.4), Vector2(0.44, 0.24), Vector2(0.18, 0.38)], col)
		"sepeda":
			for x in [-0.27, 0.27]:
				ci.draw_arc(c + Vector2(x, 0.16) * s, 0.19 * s, 0, TAU, 20, col, 0.065 * s, true)
			_line(ci, c, s, [Vector2(-0.27, 0.16), Vector2(-0.13, -0.16), Vector2(0.17, -0.16), Vector2(-0.02, 0.16), Vector2(-0.27, 0.16)], col, 0.06)
			_line(ci, c, s, [Vector2(-0.02, 0.16), Vector2(-0.16, -0.26)], col, 0.06)
			_line(ci, c, s, [Vector2(0.27, 0.16), Vector2(0.14, -0.3), Vector2(0.28, -0.32)], col, 0.06)
			_line(ci, c, s, [Vector2(-0.26, -0.27), Vector2(-0.07, -0.27)], col, 0.08)
		"motor":
			for x in [-0.29, 0.29]:
				ci.draw_arc(c + Vector2(x, 0.2) * s, 0.145 * s, 0, TAU, 20, col, 0.075 * s, true)
			_poly(ci, c, s, [Vector2(-0.44, -0.1), Vector2(-0.1, -0.13), Vector2(0.02, 0.04), Vector2(0.14, 0.02), Vector2(0.15, 0.17), Vector2(-0.13, 0.2), Vector2(-0.2, 0.05), Vector2(-0.4, 0.04)], col)
			_line(ci, c, s, [Vector2(0.29, 0.2), Vector2(0.14, -0.28), Vector2(0.02, -0.33)], col, 0.075)
			_poly(ci, c, s, [Vector2(0.13, -0.27), Vector2(0.26, -0.2), Vector2(0.2, -0.08)], col)
		"taksi":
			_poly(ci, c, s, [Vector2(-0.46, 0.22), Vector2(-0.46, 0.02), Vector2(-0.3, -0.03), Vector2(-0.19, -0.24), Vector2(0.17, -0.24), Vector2(0.3, -0.03), Vector2(0.46, 0.03), Vector2(0.46, 0.22)], col)
			ci.draw_rect(Rect2(c + Vector2(-0.12, -0.38) * s, Vector2(0.22, 0.1) * s), col)
			_poly(ci, c, s, [Vector2(-0.2, -0.03), Vector2(-0.13, -0.17), Vector2(-0.03, -0.17), Vector2(-0.03, -0.03)], Color(0, 0, 0, 0.55))
			_poly(ci, c, s, [Vector2(0.03, -0.03), Vector2(0.03, -0.17), Vector2(0.12, -0.17), Vector2(0.2, -0.03)], Color(0, 0, 0, 0.55))
			for x in [-0.25, 0.25]:
				ci.draw_circle(c + Vector2(x, 0.23) * s, 0.125 * s, Color(0, 0, 0, 0.6), true, -1.0, true)
				ci.draw_circle(c + Vector2(x, 0.23) * s, 0.09 * s, col, true, -1.0, true)
		"bus":
			_poly(ci, c, s, [Vector2(-0.46, 0.24), Vector2(-0.46, -0.26), Vector2(-0.4, -0.33), Vector2(0.4, -0.33), Vector2(0.46, -0.2), Vector2(0.46, 0.24)], col)
			for x in [-0.39, -0.19, 0.01]:
				ci.draw_rect(Rect2(c + Vector2(x, -0.22) * s, Vector2(0.16, 0.18) * s), Color(0, 0, 0, 0.55))
			_poly(ci, c, s, [Vector2(0.23, -0.22), Vector2(0.37, -0.22), Vector2(0.41, -0.02), Vector2(0.23, -0.02)], Color(0, 0, 0, 0.55))
			for x in [-0.25, 0.25]:
				ci.draw_circle(c + Vector2(x, 0.25) * s, 0.115 * s, Color(0, 0, 0, 0.6), true, -1.0, true)
				ci.draw_circle(c + Vector2(x, 0.25) * s, 0.08 * s, col, true, -1.0, true)
		"bensin":
			_poly(ci, c, s, [Vector2(-0.34, 0.42), Vector2(-0.34, -0.34), Vector2(-0.27, -0.42), Vector2(0.07, -0.42), Vector2(0.14, -0.34), Vector2(0.14, 0.42)], col)
			ci.draw_rect(Rect2(c + Vector2(-0.25, -0.32) * s, Vector2(0.30, 0.22) * s), Color(0, 0, 0, 0.55))
			_line(ci, c, s, [Vector2(0.14, 0.02), Vector2(0.24, 0.05), Vector2(0.26, 0.27), Vector2(0.34, 0.27), Vector2(0.36, -0.14), Vector2(0.23, -0.30)], col, 0.065)
		"kereta":
			_poly(ci, c, s, [Vector2(-0.27, 0.24), Vector2(-0.27, -0.3), Vector2(-0.16, -0.43), Vector2(0.16, -0.43), Vector2(0.27, -0.3), Vector2(0.27, 0.24), Vector2(0.19, 0.3), Vector2(-0.19, 0.3)], col)
			ci.draw_rect(Rect2(c + Vector2(-0.18, -0.28) * s, Vector2(0.36, 0.23) * s), Color(0, 0, 0, 0.55))
			for x in [-0.14, 0.14]:
				ci.draw_circle(c + Vector2(x, 0.12) * s, 0.055 * s, Color(0, 0, 0, 0.6), true, -1.0, true)
			_line(ci, c, s, [Vector2(-0.14, 0.3), Vector2(-0.27, 0.46)], col, 0.06)
			_line(ci, c, s, [Vector2(0.14, 0.3), Vector2(0.27, 0.46)], col, 0.06)
		"pesawat":
			_poly(ci, c, s, [Vector2(0.0, -0.47), Vector2(0.065, -0.36), Vector2(0.075, -0.1), Vector2(0.46, 0.14), Vector2(0.46, 0.23), Vector2(0.075, 0.11), Vector2(0.055, 0.32), Vector2(0.17, 0.41), Vector2(0.17, 0.47), Vector2(0.0, 0.42),
				Vector2(-0.17, 0.47), Vector2(-0.17, 0.41), Vector2(-0.055, 0.32), Vector2(-0.075, 0.11), Vector2(-0.46, 0.23), Vector2(-0.46, 0.14), Vector2(-0.075, -0.1), Vector2(-0.065, -0.36)], col)
		"belanja":
			_poly(ci, c, s, [Vector2(-0.4, -0.12), Vector2(0.4, -0.12), Vector2(0.28, 0.4), Vector2(-0.28, 0.4)], col)
			ci.draw_arc(c + Vector2(0, -0.12) * s, 0.24 * s, PI, TAU, 16, col, 0.075 * s, true)
			for x in [-0.14, 0.0, 0.14]:
				_line(ci, c, s, [Vector2(x, 0.0), Vector2(x * 0.85, 0.28)], Color(0, 0, 0, 0.5), 0.05)
		"buku":
			_poly(ci, c, s, [Vector2(-0.44, -0.28), Vector2(-0.03, -0.18), Vector2(-0.03, 0.36), Vector2(-0.44, 0.26)], col)
			_poly(ci, c, s, [Vector2(0.44, -0.28), Vector2(0.03, -0.18), Vector2(0.03, 0.36), Vector2(0.44, 0.26)], col)
			for y in [-0.06, 0.08]:
				_line(ci, c, s, [Vector2(-0.34, y - 0.04), Vector2(-0.13, y + 0.01)], Color(0, 0, 0, 0.5), 0.045)
				_line(ci, c, s, [Vector2(0.34, y - 0.04), Vector2(0.13, y + 0.01)], Color(0, 0, 0, 0.5), 0.045)
		"kubah":
			_poly(ci, c, s, [Vector2(-0.34, 0.42), Vector2(-0.34, 0.08), Vector2(0.34, 0.08), Vector2(0.34, 0.42)], col)
			_poly(ci, c, s, [Vector2(-0.27, 0.02), Vector2(-0.29, -0.1), Vector2(-0.2, -0.25), Vector2(0.0, -0.4), Vector2(0.2, -0.25), Vector2(0.29, -0.1), Vector2(0.27, 0.02)], col)
			_poly(ci, c, s, [Vector2(-0.09, 0.42), Vector2(-0.09, 0.24), Vector2(0.0, 0.15), Vector2(0.09, 0.24), Vector2(0.09, 0.42)], Color(0, 0, 0, 0.55))
		"angkot":
			_poly(ci, c, s, [Vector2(-0.45, 0.24), Vector2(-0.45, -0.24), Vector2(-0.38, -0.31), Vector2(0.24, -0.31), Vector2(0.45, -0.02), Vector2(0.45, 0.24)], col)
			for r in [Rect2(-0.36, -0.2, 0.17, 0.18), Rect2(-0.14, -0.2, 0.17, 0.18)]:
				ci.draw_rect(Rect2(c + r.position * s, r.size * s), Color(0, 0, 0, 0.55))
			_poly(ci, c, s, [Vector2(0.08, -0.2), Vector2(0.2, -0.2), Vector2(0.33, -0.02), Vector2(0.08, -0.02)], Color(0, 0, 0, 0.55))
			for x in [-0.24, 0.24]:
				ci.draw_circle(c + Vector2(x, 0.25) * s, 0.12 * s, Color(0, 0, 0, 0.6), true, -1.0, true)
				ci.draw_circle(c + Vector2(x, 0.25) * s, 0.085 * s, col, true, -1.0, true)
		"ayam":
			_poly(ci, c, s, [Vector2(-0.44, -0.2), Vector2(-0.28, 0.02), Vector2(-0.02, 0.0), Vector2(0.1, -0.3), Vector2(0.27, -0.28), Vector2(0.28, -0.02), Vector2(0.16, 0.24), Vector2(-0.1, 0.3), Vector2(-0.32, 0.18)], col)
			_poly(ci, c, s, [Vector2(0.27, -0.24), Vector2(0.44, -0.16), Vector2(0.27, -0.12)], col)
			_poly(ci, c, s, [Vector2(0.08, -0.32), Vector2(0.1, -0.44), Vector2(0.16, -0.36), Vector2(0.21, -0.45), Vector2(0.26, -0.31)], col)
			for x in [-0.08, 0.06]:
				_line(ci, c, s, [Vector2(x, 0.26), Vector2(x, 0.44), Vector2(x + 0.08, 0.44)], col, 0.05)
		"sawah":
			for x in [-0.28, 0.0, 0.28]:
				_line(ci, c, s, [Vector2(x, 0.42), Vector2(x, -0.36)], col, 0.05)
				for y in [-0.26, -0.1, 0.06]:
					_line(ci, c, s, [Vector2(x - 0.11, y - 0.1), Vector2(x, y + 0.02), Vector2(x + 0.11, y - 0.1)], col, 0.055)
		"bendera":
			_line(ci, c, s, [Vector2(-0.24, 0.44), Vector2(-0.24, -0.44)], col, 0.07)
			_poly(ci, c, s, [Vector2(-0.21, -0.42), Vector2(0.36, -0.24), Vector2(-0.21, -0.02)], col)
		"kotak_antar":
			_poly(ci, c, s, [Vector2(-0.38, -0.2), Vector2(0.38, -0.2), Vector2(0.38, 0.36), Vector2(-0.38, 0.36)], col)
			_poly(ci, c, s, [Vector2(-0.3, -0.38), Vector2(0.3, -0.38), Vector2(0.38, -0.24), Vector2(-0.38, -0.24)], Color(col, col.a * 0.75))
			ci.draw_rect(Rect2(c + Vector2(-0.07, -0.2) * s, Vector2(0.14, 0.26) * s), Color(0, 0, 0, 0.5))
		"es":
			_line(ci, c, s, [Vector2(0.04, -0.12), Vector2(0.16, -0.46), Vector2(0.3, -0.46)], col, 0.06)
			_poly(ci, c, s, [Vector2(-0.28, -0.22), Vector2(0.28, -0.22), Vector2(0.2, 0.44), Vector2(-0.2, 0.44)], col)
			for q in [Vector2(-0.09, 0.02), Vector2(0.08, 0.14)]:
				ci.draw_rect(Rect2(c + (q - Vector2(0.07, 0.07)) * s, Vector2(0.14, 0.14) * s), Color(0, 0, 0, 0.35))
		"kepal":
			_poly(ci, c, s, [Vector2(-0.34, -0.12), Vector2(-0.28, -0.3), Vector2(0.24, -0.34), Vector2(0.36, -0.2), Vector2(0.36, 0.1), Vector2(0.22, 0.26), Vector2(0.2, 0.42), Vector2(-0.18, 0.42), Vector2(-0.2, 0.24), Vector2(-0.34, 0.1)], col)
			for i in 3:
				_line(ci, c, s, [Vector2(-0.15 + i * 0.15, -0.3), Vector2(-0.15 + i * 0.15, -0.06)], Color(0, 0, 0, 0.5), 0.035)
			_line(ci, c, s, [Vector2(-0.3, 0.02), Vector2(0.08, 0.02), Vector2(0.12, 0.12)], Color(0, 0, 0, 0.5), 0.045)
		"tekan":
			for y in [0.0, 0.3]:
				_line(ci, c, s, [Vector2(-0.36, 0.06 + y), Vector2(0, -0.26 + y), Vector2(0.36, 0.06 + y)], col, 0.13)
			ci.draw_circle(c + Vector2(0, -0.40) * s, 0.09 * s, col, true, -1.0, true)
		"mundur":
			_line(ci, c, s, [Vector2(-0.34, -0.30), Vector2(0, 0.02), Vector2(0.34, -0.30)], col, 0.13)
			_line(ci, c, s, [Vector2(-0.34, -0.04), Vector2(0, 0.26), Vector2(0.34, -0.04)], col, 0.13)
			_line(ci, c, s, [Vector2(-0.42, 0.42), Vector2(0.42, 0.42)], col, 0.11)
		"sabar":
			var t3 := [Vector2(0, -0.32), Vector2(0.36, 0.28), Vector2(-0.36, 0.28)]
			_line(ci, c, s, t3 + [t3[0]], col, 0.06)
			for v in t3:
				ci.draw_circle(c + v * s, 0.135 * s, col, true, -1.0, true)
		"sasaran":
			for r in [0.42, 0.24]:
				ci.draw_arc(c, r * s, 0, TAU, 40, col, 0.085 * s, true)
			ci.draw_circle(c, 0.09 * s, col, true, -1.0, true)
		"waktu":
			_line(ci, c, s, [Vector2(-0.36, -0.28), Vector2(0.36, -0.28)], col, 0.17)
			_line(ci, c, s, [Vector2(0, -0.2), Vector2(0, 0.42)], col, 0.17)
		"cepat":
			for x in [-0.36, 0.04]:
				_poly(ci, c, s, [Vector2(x, -0.32), Vector2(x + 0.38, 0), Vector2(x, 0.32)], col)
		"koin":
			ci.draw_circle(c, s * 0.42, col, false, s * 0.09, true)
			ci.draw_circle(c, s * 0.27, col, true, -1.0, true)
		"penonton":
			var r := s * 0.46
			for i in 3:
				var o := c + Vector2((i - 1) * r * 0.62, r * (0.10 if i != 1 else -0.18))
				ci.draw_circle(o + Vector2(0, -r * 0.30), r * 0.22, col, true, -1.0, true)
				ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-r * 0.30, r * 0.52), o + Vector2(-r * 0.24, r * 0.06), o + Vector2(0, -r * 0.04), o + Vector2(r * 0.24, r * 0.06), o + Vector2(r * 0.30, r * 0.52)]), col)
		"spanduk":
			var r := s * 0.46
			for k in [-1.0, 1.0]:
				ci.draw_line(c + Vector2(k * r * 0.86, -r * 0.78), c + Vector2(k * r * 0.86, r * 0.86), col, r * 0.13, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.86, -r * 0.58), c + Vector2(r * 0.86, -r * 0.58), c + Vector2(r * 0.86, r * 0.16), c + Vector2(0, r * 0.28), c + Vector2(-r * 0.86, r * 0.16)]), col)
		"tribun":
			var r := s * 0.46
			for i in 3:
				var y := r * (0.62 - i * 0.42)
				ci.draw_line(c + Vector2(-r * 0.86 + i * r * 0.36, y), c + Vector2(r * 0.86, y), col, r * 0.17, true)
			ci.draw_line(c + Vector2(r * 0.80, r * 0.62), c + Vector2(r * 0.80, -r * 0.80), col, r * 0.12, true)
			ci.draw_line(c + Vector2(-r * 0.30, -r * 0.62), c + Vector2(r * 0.90, -r * 0.84), col, r * 0.15, true)
		"lantai":
			var r := s * 0.46
			for i in 2:
				for j in 2:
					ci.draw_rect(Rect2(c + Vector2((i - 1) * r * 0.80 + r * 0.05, (j - 1) * r * 0.80 + r * 0.05), Vector2.ONE * r * 0.70), col, (i + j) % 2 == 0, -1.0 if (i + j) % 2 == 0 else r * 0.10)
		"lampu":
			var r := s * 0.46
			ci.draw_line(c + Vector2(0, -r * 0.2), c + Vector2(0, r * 0.90), col, r * 0.14, true)
			for i in 3:
				ci.draw_rect(Rect2(c + Vector2((i - 1) * r * 0.56 - r * 0.22, -r * 0.62), Vector2(r * 0.44, r * 0.44)), col)
			for i in 3:
				ci.draw_line(c + Vector2((i - 1) * r * 0.62, -r * 0.74), c + Vector2((i - 1) * r * 0.82, -r * 0.98), col, r * 0.09, true)
		"skor":
			var r := s * 0.46
			ci.draw_rect(Rect2(c + Vector2(-r * 0.92, -r * 0.62), Vector2(r * 1.84, r * 1.0)), col, false, r * 0.13)
			ci.draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, r * 0.28), col, r * 0.08, true)
			for k in [-1.0, 1.0]:
				ci.draw_line(c + Vector2(k * r * 0.46, -r * 0.38), c + Vector2(k * r * 0.46, r * 0.16), col, r * 0.17, true)
				ci.draw_line(c + Vector2(k * r * 0.62, r * 0.4), c + Vector2(k * r * 0.62, r * 0.9), col, r * 0.11, true)
		"papan":
			ci.draw_rect(Rect2(c + Vector2(-0.32, -0.34) * s, Vector2(0.64, 0.78) * s), col, false, 0.08 * s)
			ci.draw_rect(Rect2(c + Vector2(-0.14, -0.46) * s, Vector2(0.28, 0.18) * s), col)
			_line(ci, c, s, [Vector2(-0.16, 0.16), Vector2(0.0, -0.04), Vector2(0.16, 0.2)], col, 0.07)
		"perisai":
			_poly(ci, c, s, [Vector2(0, -0.44), Vector2(0.36, -0.3), Vector2(0.34, 0.06), Vector2(0.2, 0.28), Vector2(0, 0.44), Vector2(-0.2, 0.28), Vector2(-0.34, 0.06), Vector2(-0.36, -0.3)], col)
		"bintang":
			var p := []
			for k in 10:
				var a := -PI / 2.0 + TAU * k / 10.0
				p.append(Vector2(cos(a), sin(a)) * (0.48 if k % 2 == 0 else 0.21))
			_poly(ci, c, s, p, col)
		"kunci":
			ci.draw_arc(c + Vector2(0, -0.1) * s, 0.2 * s, PI, TAU, 14, col, 0.09 * s, true)
			ci.draw_rect(Rect2(c + Vector2(-0.3, -0.08) * s, Vector2(0.6, 0.46) * s), col)
		"kamera":
			_poly(ci, c, s, [Vector2(-0.42, -0.12), Vector2(0.16, -0.12), Vector2(0.16, 0.34), Vector2(-0.42, 0.34)], col)
			_poly(ci, c, s, [Vector2(0.2, 0.06), Vector2(0.44, -0.08), Vector2(0.44, 0.3), Vector2(0.2, 0.16)], col)
			ci.draw_circle(c + Vector2(-0.28, -0.27) * s, 0.13 * s, col)
			ci.draw_circle(c + Vector2(0.03, -0.27) * s, 0.13 * s, col)
		"keluar":
			_line(ci, c, s, [Vector2(0.06, -0.4), Vector2(-0.36, -0.4), Vector2(-0.36, 0.4), Vector2(0.06, 0.4)], col, 0.1)
			_line(ci, c, s, [Vector2(-0.12, 0.0), Vector2(0.36, 0.0)], col, 0.1)
			_line(ci, c, s, [Vector2(0.2, -0.2), Vector2(0.4, 0.0), Vector2(0.2, 0.2)], col, 0.1)
		"mabar":
			for q in [[Vector2(-0.22, 0.0), 1.0], [Vector2(0.24, 0.0), 1.0]]:
				ci.draw_circle(c + (q[0] + Vector2(0, -0.22)) * s, 0.15 * s, col)
				_poly(ci, c, s, [q[0] + Vector2(-0.21, 0.36), q[0] + Vector2(-0.17, 0.06), q[0] + Vector2(-0.08, -0.03), q[0] + Vector2(0.08, -0.03), q[0] + Vector2(0.17, 0.06), q[0] + Vector2(0.21, 0.36)], col)
		"bola":
			# bola sepak: bidang terang dengan bercak gelap
			var gelap := Color("1d1a2b") if col.get_luminance() > 0.5 else Color("fffaf0")
			ci.draw_circle(c, 0.45 * s, col)
			var pent := []
			for k in 5:
				var a := -PI / 2.0 + TAU * k / 5.0
				pent.append(Vector2(cos(a), sin(a)) * 0.17)
			_poly(ci, c, s, pent, gelap)
			for k in 5:
				var v: Vector2 = pent[k]
				var d := v.normalized()
				var n := Vector2(-d.y, d.x)
				ci.draw_line(c + v * s, c + d * 0.34 * s, gelap, 0.045 * s, true)
				_poly(ci, c, s, [d * 0.31 , d * 0.36 + n * 0.13, d * 0.43 + n * 0.09, d * 0.445, d * 0.43 - n * 0.09, d * 0.36 - n * 0.13], gelap)
		"power":
			# sarung tangan kiper dengan panah maju ke atas
			_poly(ci, c, s, [Vector2(-0.34, 0.42), Vector2(-0.34, -0.05), Vector2(-0.2, -0.05), Vector2(-0.2, -0.3), Vector2(-0.06, -0.3), Vector2(-0.06, -0.05), Vector2(0.08, -0.05), Vector2(0.08, -0.3), Vector2(0.22, -0.3), Vector2(0.22, 0.42)], col)
			_line(ci, c, s, [Vector2(0.34, 0.42), Vector2(0.34, -0.22)], col, 0.11)
			_poly(ci, c, s, [Vector2(0.18, -0.18), Vector2(0.5, -0.18), Vector2(0.34, -0.46)], col)
		"sepatu":
			_poly(ci, c, s, [Vector2(-0.42, -0.34), Vector2(-0.12, -0.34), Vector2(-0.02, -0.08), Vector2(0.3, 0.02), Vector2(0.44, 0.16), Vector2(0.44, 0.24), Vector2(-0.44, 0.24)], col)
			for x in [-0.34, -0.12, 0.12, 0.32]:
				ci.draw_rect(Rect2(c + Vector2(x - 0.045, 0.27) * s, Vector2(0.09, 0.09) * s), col)
		"sapu":
			_poly(ci, c, s, [Vector2(-0.1, -0.12), Vector2(0.12, -0.2), Vector2(0.24, 0.0), Vector2(0.42, 0.1), Vector2(0.42, 0.2), Vector2(-0.02, 0.2)], col)
			for k in 3:
				_line(ci, c, s, [Vector2(-0.44 + 0.06 * k, -0.08 + 0.13 * k), Vector2(-0.16 + 0.03 * k, -0.08 + 0.13 * k)], col, 0.065)
			_line(ci, c, s, [Vector2(-0.42, 0.33), Vector2(0.42, 0.33)], col, 0.07)
		"gocek":
			# jalur berkelok melewati lawan
			_line(ci, c, s, [Vector2(-0.4, 0.34), Vector2(-0.22, 0.34), Vector2(-0.02, 0.2), Vector2(0.0, 0.0), Vector2(0.04, -0.2), Vector2(0.2, -0.28)], col, 0.11)
			_poly(ci, c, s, [Vector2(0.16, -0.46), Vector2(0.46, -0.28), Vector2(0.16, -0.08)], col)
			ci.draw_circle(c + Vector2(0.27, 0.2) * s, 0.12 * s, col)
			ci.draw_circle(c + Vector2(-0.27, -0.12) * s, 0.12 * s, col)
		"ganti":
			_line(ci, c, s, [Vector2(-0.36, -0.15), Vector2(0.2, -0.15)], col, 0.11)
			_poly(ci, c, s, [Vector2(0.12, -0.35), Vector2(0.42, -0.15), Vector2(0.12, 0.05)], col)
			_line(ci, c, s, [Vector2(0.36, 0.19), Vector2(-0.2, 0.19)], col, 0.11)
			_poly(ci, c, s, [Vector2(-0.12, -0.01), Vector2(-0.42, 0.19), Vector2(-0.12, 0.39)], col)
		"celana":
			_poly(ci, c, s, [Vector2(-0.3, -0.36), Vector2(0.3, -0.36), Vector2(0.42, 0.34), Vector2(0.09, 0.38), Vector2(0.0, -0.02), Vector2(-0.09, 0.38), Vector2(-0.42, 0.34)], col)
		"kaus_kaki":
			_poly(ci, c, s, [Vector2(-0.24, -0.44), Vector2(0.1, -0.44), Vector2(0.1, 0.08), Vector2(0.36, 0.2), Vector2(0.4, 0.36), Vector2(0.26, 0.44), Vector2(-0.12, 0.42), Vector2(-0.24, 0.24)], col)
			_line(ci, c, s, [Vector2(-0.24, -0.26), Vector2(0.1, -0.26)], Color(0, 0, 0, 0.5), 0.05)
		"topi":
			_poly(ci, c, s, [Vector2(-0.38, 0.14), Vector2(-0.36, -0.08), Vector2(-0.24, -0.26), Vector2(-0.04, -0.33), Vector2(0.14, -0.26), Vector2(0.24, -0.06), Vector2(0.25, 0.14)], col)
			_poly(ci, c, s, [Vector2(-0.02, 0.18), Vector2(0.26, 0.17), Vector2(0.48, 0.25), Vector2(0.44, 0.32), Vector2(0.2, 0.27), Vector2(-0.02, 0.27)], col)
		"sarung":
			_poly(ci, c, s, [Vector2(-0.22, 0.42), Vector2(-0.24, 0.12), Vector2(-0.42, -0.06), Vector2(-0.34, -0.16), Vector2(-0.18, -0.06), Vector2(-0.2, -0.34), Vector2(-0.08, -0.38), Vector2(-0.03, -0.12), Vector2(0.0, -0.44), Vector2(0.12, -0.44), Vector2(0.12, -0.12), Vector2(0.2, -0.36), Vector2(0.32, -0.32), Vector2(0.26, 0.12), Vector2(0.22, 0.42)], col)
			_line(ci, c, s, [Vector2(-0.22, 0.27), Vector2(0.22, 0.27)], Color(0, 0, 0, 0.5), 0.05)
		"gelang":
			ci.draw_arc(c, 0.31 * s, 0, TAU, 28, col, 0.15 * s, true)
			for i in 6:
				ci.draw_circle(c + Vector2.from_angle(TAU * i / 6.0) * 0.31 * s, 0.045 * s, Color(0, 0, 0, 0.45))
		"baju":
			_poly(ci, c, s, [Vector2(-0.16, -0.38), Vector2(0.16, -0.38), Vector2(0.46, -0.18), Vector2(0.34, 0.04), Vector2(0.24, -0.02), Vector2(0.24, 0.4), Vector2(-0.24, 0.4), Vector2(-0.24, -0.02), Vector2(-0.34, 0.04), Vector2(-0.46, -0.18)], col)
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
		"susun":
			for q in [Vector2(0, -0.32), Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0, 0.32)]:
				ci.draw_circle(c + q * s, 0.11 * s, col)
			_line(ci, c, s, [Vector2(0, -0.32), Vector2(-0.3, 0.0), Vector2(0, 0.32), Vector2(0.3, 0.0), Vector2(0, -0.32)], col, 0.045)
		"piala":
			_poly(ci, c, s, [Vector2(-0.3, -0.4), Vector2(0.3, -0.4), Vector2(0.24, -0.05), Vector2(0.08, 0.1), Vector2(0.08, 0.26), Vector2(0.22, 0.38), Vector2(-0.22, 0.38), Vector2(-0.08, 0.26), Vector2(-0.08, 0.1), Vector2(-0.24, -0.05)], col)
			ci.draw_arc(c + Vector2(-0.3, -0.24) * s, 0.12 * s, PI * 0.5, PI * 1.5, 12, col, 0.06 * s, true)
			ci.draw_arc(c + Vector2(0.3, -0.24) * s, 0.12 * s, -PI * 0.5, PI * 0.5, 12, col, 0.06 * s, true)
		"akun":
			ci.draw_circle(c + Vector2(0, -0.2) * s, 0.18 * s, col)
			_poly(ci, c, s, [Vector2(-0.34, 0.42), Vector2(-0.3, 0.12), Vector2(-0.14, 0.0), Vector2(0.14, 0.0), Vector2(0.3, 0.12), Vector2(0.34, 0.42)], col)
		"komunitas":
			# Tiga orang di bawah satu bendera: komunitas, beda dari daftar teman.
			for x in [-0.3, 0.0, 0.3]:
				ci.draw_circle(c + Vector2(x, 0.06) * s, 0.10 * s, col)
				_poly(ci, c, s, [Vector2(x - 0.145, 0.44), Vector2(x - 0.12, 0.25), Vector2(x - 0.05, 0.19), Vector2(x + 0.05, 0.19), Vector2(x + 0.12, 0.25), Vector2(x + 0.145, 0.44)], col)
			ci.draw_line(c + Vector2(-0.2, -0.46) * s, c + Vector2(-0.2, -0.10) * s, col, 0.06 * s, true)
			_poly(ci, c, s, [Vector2(-0.18, -0.46), Vector2(0.26, -0.40), Vector2(0.14, -0.30), Vector2(0.26, -0.19), Vector2(-0.18, -0.19)], col)
		"teman":
			ci.draw_circle(c + Vector2(-0.18, -0.18) * s, 0.16 * s, col)
			_poly(ci, c, s, [Vector2(-0.48, 0.42), Vector2(-0.44, 0.14), Vector2(-0.3, 0.02), Vector2(-0.06, 0.02), Vector2(0.02, 0.14), Vector2(0.06, 0.42)], col)
			ci.draw_circle(c + Vector2(0.24, -0.24) * s, 0.14 * s, col)
			_poly(ci, c, s, [Vector2(0.08, 0.42), Vector2(0.12, 0.1), Vector2(0.24, 0.0), Vector2(0.38, 0.1), Vector2(0.44, 0.42)], col)
		"chat":
			_poly(ci, c, s, [Vector2(-0.42, -0.36), Vector2(0.42, -0.36), Vector2(0.42, 0.18), Vector2(0.08, 0.18), Vector2(-0.18, 0.44), Vector2(-0.18, 0.18), Vector2(-0.42, 0.18)], col)
			for x in [-0.2, 0.0, 0.2]:
				ci.draw_circle(c + Vector2(x, -0.09) * s, 0.055 * s, Color("1d1a2b"))
		"mata":
			ci.draw_arc(c, 0.34 * s, PI * 0.08, PI * 0.92, 20, col, 0.09 * s, true)
			ci.draw_arc(c, 0.34 * s, PI * 1.08, PI * 1.92, 20, col, 0.09 * s, true)
			ci.draw_circle(c, 0.13 * s, col)
		"mata_tutup":
			ci.draw_arc(c, 0.34 * s, PI * 0.08, PI * 0.92, 20, col, 0.09 * s, true)
			ci.draw_arc(c, 0.34 * s, PI * 1.08, PI * 1.92, 20, col, 0.09 * s, true)
			ci.draw_circle(c, 0.13 * s, col)
			_line(ci, c, s, [Vector2(-0.4, 0.4), Vector2(0.4, -0.4)], col, 0.1)
		"surat":
			ci.draw_rect(Rect2(c + Vector2(-0.44, -0.3) * s, Vector2(0.88, 0.6) * s), col, false, 0.09 * s)
			_line(ci, c, s, [Vector2(-0.44, -0.3), Vector2(0.0, 0.08), Vector2(0.44, -0.3)], col, 0.09)
		"kirim":
			_poly(ci, c, s, [Vector2(-0.44, 0.02), Vector2(0.44, -0.4), Vector2(0.18, 0.42), Vector2(0.02, 0.14), Vector2(-0.44, 0.02)], col)
			_line(ci, c, s, [Vector2(0.02, 0.14), Vector2(0.44, -0.4)], Color("1d1a2b"), 0.05)
		"lapor":
			_line(ci, c, s, [Vector2(-0.3, -0.44), Vector2(-0.3, 0.44)], col, 0.1)
			_poly(ci, c, s, [Vector2(-0.24, -0.42), Vector2(0.42, -0.28), Vector2(-0.24, -0.1)], col)
		"blokir":
			ci.draw_arc(c, 0.36 * s, 0, TAU, 36, col, 0.1 * s, true)
			_line(ci, c, s, [Vector2(-0.26, 0.26), Vector2(0.26, -0.26)], col, 0.1)
		"tambah":
			_line(ci, c, s, [Vector2(-0.34, 0.0), Vector2(0.34, 0.0)], col, 0.13)
			_line(ci, c, s, [Vector2(0.0, -0.34), Vector2(0.0, 0.34)], col, 0.13)
		"cek":
			_line(ci, c, s, [Vector2(-0.38, 0.02), Vector2(-0.12, 0.3), Vector2(0.4, -0.34)], col, 0.14)
		"undang":
			ci.draw_circle(c + Vector2(-0.16, -0.2) * s, 0.17 * s, col)
			_poly(ci, c, s, [Vector2(-0.48, 0.42), Vector2(-0.44, 0.12), Vector2(-0.3, 0.0), Vector2(-0.02, 0.0), Vector2(0.06, 0.12), Vector2(0.1, 0.42)], col)
			_line(ci, c, s, [Vector2(0.2, 0.14), Vector2(0.44, 0.14)], col, 0.11)
			_line(ci, c, s, [Vector2(0.32, 0.02), Vector2(0.32, 0.26)], col, 0.11)
		"dunia":
			ci.draw_arc(c, 0.38 * s, 0, TAU, 36, col, 0.08 * s, true)
			ci.draw_arc(c, 0.38 * s, 0, TAU, 36, col, 0.05 * s, true)
			_line(ci, c, s, [Vector2(-0.38, 0.0), Vector2(0.38, 0.0)], col, 0.06)
			for q in [-0.18, 0.18]:
				ci.draw_arc(c + Vector2(q, 0) * s, 0.2 * s, -PI * 0.5, PI * 0.5, 16, col, 0.05 * s, true)
		"sampah":
			_line(ci, c, s, [Vector2(-0.38, -0.28), Vector2(0.38, -0.28)], col, 0.1)
			_line(ci, c, s, [Vector2(-0.14, -0.42), Vector2(0.14, -0.42)], col, 0.1)
			_poly(ci, c, s, [Vector2(-0.3, -0.18), Vector2(0.3, -0.18), Vector2(0.24, 0.42), Vector2(-0.24, 0.42)], col)
		"simpan":
			ci.draw_arc(c + Vector2(0, 0.08) * s, 0.3 * s, PI, TAU, 24, col, 0.1 * s, true)
			_line(ci, c, s, [Vector2(-0.3, 0.08), Vector2(-0.3, 0.3), Vector2(0.34, 0.3), Vector2(0.34, 0.08)], col, 0.1)
			_line(ci, c, s, [Vector2(0.02, -0.42), Vector2(0.02, -0.02)], col, 0.11)
			_poly(ci, c, s, [Vector2(-0.16, -0.16), Vector2(0.2, -0.16), Vector2(0.02, 0.04)], col)
		"unduh":
			_line(ci, c, s, [Vector2(0.0, -0.42), Vector2(0.0, 0.14)], col, 0.12)
			_poly(ci, c, s, [Vector2(-0.2, 0.0), Vector2(0.2, 0.0), Vector2(0.0, 0.26)], col)
			_line(ci, c, s, [Vector2(-0.36, 0.4), Vector2(0.36, 0.4)], col, 0.1)
		"cari":
			ci.draw_arc(c + Vector2(-0.1, -0.1) * s, 0.26 * s, 0, TAU, 32, col, 0.1 * s, true)
			_line(ci, c, s, [Vector2(0.1, 0.1), Vector2(0.4, 0.4)], col, 0.12)
		"wifi":
			for i in 3:
				ci.draw_arc(c + Vector2(0, 0.3) * s, (0.16 + i * 0.15) * s, -PI * 0.78, -PI * 0.22, 20, col, 0.09 * s, true)
			ci.draw_circle(c + Vector2(0, 0.3) * s, 0.07 * s, col)
		"kode":
			for x in [-0.18, 0.14]:
				_line(ci, c, s, [Vector2(x + 0.06, -0.4), Vector2(x - 0.06, 0.4)], col, 0.1)
			for y in [-0.14, 0.14]:
				_line(ci, c, s, [Vector2(-0.42, y), Vector2(0.42, y)], col, 0.1)
		"taktik":
			ci.draw_rect(Rect2(c + Vector2(-0.4, -0.34) * s, Vector2(0.8, 0.68) * s), col, false, 0.07 * s)
			_line(ci, c, s, [Vector2(0.0, -0.34), Vector2(0.0, 0.34)], col, 0.05)
			ci.draw_arc(c, 0.14 * s, 0, TAU, 24, col, 0.05 * s, true)
			ci.draw_circle(c + Vector2(-0.26, 0.14) * s, 0.06 * s, col)
			ci.draw_circle(c + Vector2(0.26, -0.14) * s, 0.06 * s, col)
		"pc":
			ci.draw_rect(Rect2(c + Vector2(-0.44, -0.36) * s, Vector2(0.88, 0.56) * s), col, false, 0.09 * s)
			_line(ci, c, s, [Vector2(0.0, 0.2), Vector2(0.0, 0.34)], col, 0.09)
			_line(ci, c, s, [Vector2(-0.24, 0.4), Vector2(0.24, 0.4)], col, 0.09)
		"aturan":
			# Perisai dengan centang: aturan yang menjaga pemain.
			_poly(ci, c, s, [Vector2(-0.34, -0.4), Vector2(0.34, -0.4), Vector2(0.34, 0.05), Vector2(0.0, 0.44), Vector2(-0.34, 0.05)], col)
			_line(ci, c, s, [Vector2(-0.18, -0.08), Vector2(-0.05, 0.08), Vector2(0.2, -0.22)], Color("1d1a2b"), 0.11)
		"hp":
			ci.draw_rect(Rect2(c + Vector2(-0.22, -0.44) * s, Vector2(0.44, 0.88) * s), col, false, 0.09 * s)
			_line(ci, c, s, [Vector2(-0.08, 0.32), Vector2(0.08, 0.32)], col, 0.07)
		"kalender":
			ci.draw_rect(Rect2(c + Vector2(-0.4, -0.3) * s, Vector2(0.8, 0.72) * s), col, false, 0.09 * s)
			_line(ci, c, s, [Vector2(-0.4, -0.08), Vector2(0.4, -0.08)], col, 0.08)
			_line(ci, c, s, [Vector2(-0.2, -0.44), Vector2(-0.2, -0.18)], col, 0.09)
			_line(ci, c, s, [Vector2(0.2, -0.44), Vector2(0.2, -0.18)], col, 0.09)
			ci.draw_circle(c + Vector2(0, 0.16) * s, 0.09 * s, col)
		"lonceng":
			_poly(ci, c, s, [Vector2(-0.3, 0.24), Vector2(-0.24, -0.12), Vector2(-0.12, -0.32), Vector2(0.12, -0.32), Vector2(0.24, -0.12), Vector2(0.3, 0.24)], col)
			ci.draw_rect(Rect2(c + Vector2(-0.38, 0.24) * s, Vector2(0.76, 0.1) * s), col)
			ci.draw_circle(c + Vector2(0, 0.42) * s, 0.09 * s, col)
			ci.draw_circle(c + Vector2(0, -0.4) * s, 0.07 * s, col)
		"hadiah":
			ci.draw_rect(Rect2(c + Vector2(-0.38, -0.08) * s, Vector2(0.76, 0.5) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.44, -0.28) * s, Vector2(0.88, 0.2) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.07, -0.28) * s, Vector2(0.14, 0.7) * s), Color("1d1a2b"))
			ci.draw_arc(c + Vector2(-0.16, -0.36) * s, 0.13 * s, 0, TAU, 18, col, 0.07 * s, true)
			ci.draw_arc(c + Vector2(0.16, -0.36) * s, 0.13 * s, 0, TAU, 18, col, 0.07 * s, true)
		"tangga":
			# Anak tangga naik: tingkat ranked dari Gang sampai Nusantara.
			_line(ci, c, s, [Vector2(-0.42, 0.4), Vector2(-0.14, 0.4), Vector2(-0.14, 0.13), Vector2(0.13, 0.13), Vector2(0.13, -0.14), Vector2(0.42, -0.14), Vector2(0.42, -0.38)], col, 0.11)
			_poly(ci, c, s, [Vector2(0.25, -0.28), Vector2(0.42, -0.48), Vector2(0.48, -0.26)], col)
		"toko":
			# Tas belanja: toko perlengkapan dan misi.
			ci.draw_arc(c + Vector2(0, -0.1) * s, 0.17 * s, PI, TAU, 18, col, 0.08 * s, true)
			_poly(ci, c, s, [Vector2(-0.34, -0.1), Vector2(0.34, -0.1), Vector2(0.4, 0.42), Vector2(-0.4, 0.42)], col)
			ci.draw_circle(c + Vector2(0, 0.14) * s, 0.07 * s, Color("fffaf0") if col.get_luminance() <= 0.5 else Color("1d1a2b"))
		"gacha":
			# Dua kartu bertumpuk, yang depan berbintang.
			var detail := Color("fffaf0") if col.get_luminance() <= 0.5 else Color("1d1a2b")
			_poly(ci, c, s, [Vector2(-0.44, -0.24), Vector2(0.0, -0.42), Vector2(0.24, 0.24), Vector2(-0.2, 0.42)], Color(col, 0.55 * col.a))
			_poly(ci, c, s, [Vector2(-0.14, -0.36), Vector2(0.38, -0.36), Vector2(0.38, 0.42), Vector2(-0.14, 0.42)], detail)
			_poly(ci, c, s, [Vector2(-0.08, -0.32), Vector2(0.34, -0.32), Vector2(0.34, 0.38), Vector2(-0.08, 0.38)], col)
			var bintang := []
			for k in 10:
				var a := -PI / 2.0 + TAU * k / 10.0
				bintang.append(Vector2(0.13, 0.03) + Vector2(cos(a), sin(a)) * (0.17 if k % 2 == 0 else 0.075))
			_poly(ci, c, s, bintang, detail)
		"karier":
			# Satu pemain dengan bintang: karier pemain, beda dari akun.
			ci.draw_circle(c + Vector2(-0.1, -0.22) * s, 0.17 * s, col)
			_poly(ci, c, s, [Vector2(-0.44, 0.42), Vector2(-0.4, 0.1), Vector2(-0.26, -0.02), Vector2(0.06, -0.02), Vector2(0.18, 0.1), Vector2(0.22, 0.42)], col)
			var bintang := []
			for k in 10:
				var a := -PI / 2.0 + TAU * k / 10.0
				bintang.append(Vector2(0.3, 0.26) + Vector2(cos(a), sin(a)) * (0.2 if k % 2 == 0 else 0.09))
			_poly(ci, c, s, bintang, Color("fffaf0") if col.get_luminance() <= 0.5 else Color("1d1a2b"))
		"riwayat":
			ci.draw_arc(c, 0.36 * s, -PI * 0.4, PI * 1.35, 32, col, 0.1 * s, true)
			_poly(ci, c, s, [Vector2(0.08, -0.5), Vector2(0.42, -0.34), Vector2(0.12, -0.12)], col)
			_line(ci, c, s, [Vector2(0, -0.2), Vector2(0, 0.02), Vector2(0.18, 0.12)], col, 0.09)
		_:
			ci.draw_circle(c, 0.3 * s, col)

## Suasana hati: 0 marah, 1 biasa, 2 senang.
static func wajah(ci: CanvasItem, c: Vector2, r: float, n: int) -> void:
	var w: Color = [Color("ff6a4b"), Color("ffc545"), Color("35d98a")][clampi(n, 0, 2)]
	var g := Color("0a1420")
	ci.draw_circle(c, r * 1.16, g, true, -1.0, true)
	ci.draw_circle(c, r, w, true, -1.0, true)
	for s in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(s * 0.36, -0.2) * r, 0.14 * r, g, true, -1.0, true)
		if n == 0:
			ci.draw_line(c + Vector2(s * 0.62, -0.56) * r, c + Vector2(s * 0.16, -0.36) * r, g, 0.13 * r, true)
	if n == 1:
		ci.draw_line(c + Vector2(-0.34, 0.36) * r, c + Vector2(0.34, 0.36) * r, g, 0.15 * r, true)
	elif n == 2:
		ci.draw_arc(c + Vector2(0, 0.08) * r, 0.46 * r, 0.25, PI - 0.25, 14, g, 0.15 * r, true)
	else:
		ci.draw_arc(c + Vector2(0, 0.70) * r, 0.42 * r, PI + 0.35, TAU - 0.35, 14, g, 0.15 * r, true)
