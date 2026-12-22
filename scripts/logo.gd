extends Control
## Logo tim sederhana: perisai, bulat atau bintang, dengan warna tim dan kode 3 huruf.

var data := {}

static func draw_logo(ci: CanvasItem, c: Vector2, s: float, d: Dictionary) -> void:
	var bentuk: int = int(d.get("logo_bentuk", 0))
	var warna: Color = d.get("logo_warna", Color("f2b705")) if d.get("logo_warna") is Color else Color(String(d.get("logo_warna", "f2b705")))
	var jersey: Color = d.get("jersey", Color("c8102e")) if d.get("jersey") is Color else Color(String(d.get("jersey", "c8102e")))
	var pts := PackedVector2Array()
	match bentuk:
		0:
			for v in [Vector2(-0.45, -0.48), Vector2(0.45, -0.48), Vector2(0.45, 0.05), Vector2(0.0, 0.5), Vector2(-0.45, 0.05)]:
				pts.append(c + v * s)
		1:
			for k in 32:
				var a := TAU * k / 32.0
				pts.append(c + Vector2(cos(a), sin(a)) * 0.48 * s)
		_:
			for k in 10:
				var a := -PI / 2 + TAU * k / 10.0
				var r := 0.5 if k % 2 == 0 else 0.26
				pts.append(c + Vector2(cos(a), sin(a)) * r * s)
	var luar := PackedVector2Array()
	for p in pts:
		luar.append(c + (p - c) * 1.12)
	ci.draw_colored_polygon(luar, Color("1d1a2b"))
	ci.draw_colored_polygon(pts, warna)
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.8)
	ci.draw_colored_polygon(inner, jersey)
	var f: Font = preload("res://assets/font/BowlbyOne-Regular.ttf")
	var kode := String(d.get("kode", ""))
	var fs := int(s * (0.26 if bentuk != 2 else 0.2))
	ci.draw_string_outline(f, c + Vector2(-s * 0.5, fs * 0.36), kode, HORIZONTAL_ALIGNMENT_CENTER, s, fs, int(fs * 0.25), Color(0, 0, 0, 0.6))
	ci.draw_string(f, c + Vector2(-s * 0.5, fs * 0.36), kode, HORIZONTAL_ALIGNMENT_CENTER, s, fs, Color.WHITE)

func _draw() -> void:
	draw_logo(self, size / 2.0, minf(size.x, size.y), data)
