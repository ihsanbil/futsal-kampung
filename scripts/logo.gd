extends Control
## Logo tim: enam bentuk, warna tim, gambar di tengah, dan kode 3 huruf.

const HURUF: Font = preload("res://assets/font/BowlbyOne-Regular.ttf")
const BENTUK := ["Perisai", "Bulat", "Bintang", "Ketupat", "Segi enam", "Panji"]
const ISI := ["Kode", "Bola", "Petir", "Api", "Mahkota", "Gunung", "Ombak", "Cakar", "Sayap"]

var data := {}
static var _gambar := {}         # isi logo -> Texture2D, untuk ditempel di jersey

static func _warna(d: Dictionary, k: String, asal: String) -> Color:
	var v = d.get(k, asal)
	return v if v is Color else Color(String(v))

static func _tepi(bentuk: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	match bentuk:
		0:
			p = PackedVector2Array([Vector2(-0.45, -0.48), Vector2(0.45, -0.48), Vector2(0.45, 0.05), Vector2(0.0, 0.5), Vector2(-0.45, 0.05)])
		1:
			for k in 32:
				p.append(Vector2.from_angle(TAU * k / 32.0) * 0.48)
		3:
			p = PackedVector2Array([Vector2(0, -0.54), Vector2(0.50, 0), Vector2(0, 0.54), Vector2(-0.50, 0)])
		4:
			for k in 6:
				p.append(Vector2.from_angle(-PI / 2 + TAU * k / 6.0) * 0.5)
		5:
			p = PackedVector2Array([Vector2(-0.42, -0.48), Vector2(0.42, -0.48), Vector2(0.42, 0.48), Vector2(0.0, 0.30), Vector2(-0.42, 0.48)])
		_:
			for k in 10:
				p.append(Vector2.from_angle(-PI / 2 + TAU * k / 10.0) * (0.5 if k % 2 == 0 else 0.26))
	return p

## Gambar tengah dalam kotak -1..1.
static func _lukis(ci: CanvasItem, isi: int, c: Vector2, s: float, w: Color, dasar: Color) -> void:
	var poli := func(ps: Array) -> void:
		var q := PackedVector2Array()
		for v in ps:
			q.append(c + v * s)
		ci.draw_colored_polygon(q, w)
	match isi:
		1:
			ci.draw_circle(c, s * 0.95, w, true, -1.0, true)
			for k in 6:
				var o := c + (Vector2.ZERO if k == 5 else Vector2.from_angle(-PI / 2 + TAU * k / 5.0) * s * 0.92)
				var q := PackedVector2Array()
				for j in 5:
					q.append(o + Vector2.from_angle((-PI / 2 if k == 5 else PI / 2) + TAU * j / 5.0) * s * 0.33)
				ci.draw_colored_polygon(q, dasar)
				if k < 5:
					ci.draw_line(c + Vector2.from_angle(-PI / 2 + TAU * k / 5.0) * s * 0.3, o, dasar, s * 0.09, true)
		2:
			poli.call([Vector2(0.25, -1), Vector2(-0.6, 0.15), Vector2(-0.05, 0.15), Vector2(-0.3, 1), Vector2(0.65, -0.25), Vector2(0.08, -0.25)])
		3:
			poli.call([Vector2(0.05, -1), Vector2(0.38, -0.45), Vector2(0.5, -0.62), Vector2(0.75, 0.05), Vector2(0.68, 0.55), Vector2(0.3, 0.92), Vector2(-0.3, 0.92), Vector2(-0.68, 0.55), Vector2(-0.72, 0.05), Vector2(-0.45, -0.3), Vector2(-0.32, -0.05), Vector2(-0.12, -0.45)])
			var q := PackedVector2Array()
			for v in [Vector2(0.05, 0.05), Vector2(0.33, 0.5), Vector2(0.15, 0.84), Vector2(-0.18, 0.84), Vector2(-0.3, 0.5)]:
				q.append(c + v * s)
			ci.draw_colored_polygon(q, dasar)
		4:
			poli.call([Vector2(-0.9, -0.55), Vector2(-0.45, 0.0), Vector2(0, -0.85), Vector2(0.45, 0.0), Vector2(0.9, -0.55), Vector2(0.72, 0.7), Vector2(-0.72, 0.7)])
		5:
			poli.call([Vector2(-1, 0.75), Vector2(-0.3, -0.7), Vector2(0.12, 0.1), Vector2(0.4, -0.3), Vector2(1, 0.75)])
			var q := PackedVector2Array()
			for v in [Vector2(-0.3, -0.7), Vector2(-0.06, -0.24), Vector2(-0.22, -0.1), Vector2(-0.34, -0.26), Vector2(-0.5, -0.12), Vector2(-0.53, -0.22)]:
				q.append(c + v * s)
			ci.draw_colored_polygon(q, dasar)
		6:
			for b in 3:
				var q := PackedVector2Array()
				for k in 17:
					var x := -0.95 + 1.9 * k / 16.0
					q.append(c + Vector2(x, -0.55 + b * 0.52 + 0.17 * sin(x * 6.6 + b)) * s)
				ci.draw_polyline(q, w, s * 0.24, true)
		7:
			for b in 3:
				var x := -0.55 + b * 0.55
				poli.call([Vector2(x + 0.22, -0.85 + 0.12 * absf(b - 1.0)), Vector2(x + 0.12, 0.1), Vector2(x - 0.3, 0.9 - 0.15 * absf(b - 1.0)), Vector2(x - 0.16, 0.0)])
		8:
			for m in [-1.0, 1.0]:
				for b in 3:
					var y := -0.5 + b * 0.38
					poli.call([Vector2(m * 0.12, y), Vector2(m * (1.0 - b * 0.2), y - 0.28), Vector2(m * (0.8 - b * 0.2), y + 0.12), Vector2(m * 0.12, y + 0.26)])

static func draw_logo(ci: CanvasItem, c: Vector2, s: float, d: Dictionary) -> void:
	var bentuk: int = int(d.get("logo_bentuk", 0))
	var isi: int = clampi(int(d.get("logo_isi", 0)), 0, ISI.size() - 1)
	var jersey := _warna(d, "jersey", "c8102e")
	var pts := _tepi(bentuk)
	for it in [[1.12, Color("1d1a2b")], [1.0, _warna(d, "logo_warna", "f2b705")], [0.8, jersey]]:
		var q := PackedVector2Array()
		for p in pts:
			q.append(c + p * s * it[0])
		ci.draw_colored_polygon(q, it[1])
	var kode := String(d.get("kode", ""))
	var fs := int(s * (0.26 if bentuk != 2 else 0.2))
	var y := fs * 0.36
	if isi > 0:
		var g := s * (0.23 if bentuk != 2 else 0.15)
		var w := Color.WHITE if jersey.get_luminance() < 0.6 else Color("1d1a2b")
		_lukis(ci, isi, c + Vector2(0, -s * ([0.14, 0.12, 0.05, 0.10, 0.12, 0.16][clampi(bentuk, 0, 5)] if kode != "" else 0.0)), g, w, jersey)
		fs = int(s * (0.17 if bentuk != 2 else 0.12))
		y = s * [0.23, 0.29, 0.20, 0.26, 0.27, 0.24][clampi(bentuk, 0, 5)]
	if fs < 4 or kode == "":
		return
	ci.draw_string_outline(HURUF, c + Vector2(-s * 0.5, y), kode, HORIZONTAL_ALIGNMENT_CENTER, s, fs, int(fs * 0.25), Color(0, 0, 0, 0.6))
	ci.draw_string(HURUF, c + Vector2(-s * 0.5, y), kode, HORIZONTAL_ALIGNMENT_CENTER, s, fs, Color.WHITE)

func _draw() -> void:
	draw_logo(self, size / 2.0, minf(size.x, size.y), data)

## Logo sebagai gambar 128 titik untuk dada jersey. Digambar sekali, lalu dipakai ulang.
static func gambar(d: Dictionary) -> Texture2D:
	var k := "%s|%s|%s|%s|%s" % [d.get("logo_bentuk", 0), d.get("logo_isi", 0), _warna(d, "logo_warna", "f2b705").to_html(), _warna(d, "jersey", "c8102e").to_html(), d.get("kode", "")]
	if _gambar.has(k) and is_instance_valid(_gambar[k]):
		return _gambar[k].get_texture()
	if _gambar.size() > 12:
		var lama = _gambar.keys()[0]
		if is_instance_valid(_gambar[lama]):
			_gambar[lama].queue_free()
		_gambar.erase(lama)
	var v := SubViewport.new()
	v.size = Vector2i(128, 128)
	v.transparent_bg = true
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var l := new()
	l.data = d.duplicate()
	l.size = Vector2(128, 128)
	l.scale = Vector2.ONE * 0.86
	l.position = Vector2(9, 9)
	v.add_child(l)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(v)
	_gambar[k] = v
	return v.get_texture()
