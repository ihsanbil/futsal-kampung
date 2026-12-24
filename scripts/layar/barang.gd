extends Control
## Gambar satu barang toko: bola, jejak, perayaan gol, sepatu, kartu kemampuan, atau koin.

const UI = preload("res://scripts/ui.gd")
const Ikon = preload("res://scripts/icons.gd")
const Toko = preload("res://scripts/toko.gd")
const Rupa = preload("res://scripts/rupa.gd")
const IKON := preload("res://assets/bola/ikon.png")
const IKON_MAMPU := {"lari": "lari", "tembak": "bola", "oper": "oper", "gocek": "gocek", "tahan": "sapu"}
var id = 0      # angka berarti koin

func _init(barang = 0) -> void:
	id = barang
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func warna_jejak(n: int, u: float) -> Color:
	var c: Array = Toko.JEJAK[n % Toko.JEJAK.size()]
	if c.is_empty():
		return Color.from_hsv(u * 0.85, 0.75, 1.0)
	return c[0] if c.size() == 1 else (c[0] as Color).lerp(c[1], u)

func _bola(n: int, c: Vector2, r: float) -> void:
	draw_texture_rect_region(IKON, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(160 * (n % 5), 160 * (n / 5), 160, 160))

func _isi(c: Vector2, r: float, titik: Array, col: Color) -> void:
	var k := Curve2D.new()
	for i in titik.size() + 1:
		var a: Vector2 = titik[(i - 1 + titik.size()) % titik.size()]
		var b: Vector2 = titik[(i + 1) % titik.size()]
		k.add_point(titik[i % titik.size()], (a - b) * 0.14, (b - a) * 0.14)
	var q := PackedVector2Array()
	for t in k.tessellate(4, 6):
		q.append(c + t * r)
	q.remove_at(q.size() - 1)
	draw_colored_polygon(q, col)
	q.append(q[0])
	draw_polyline(q, col.darkened(0.25), 1.2, true)

func _sepatu(c: Vector2, r: float, col: Color) -> void:
	_isi(c, r, [Vector2(-0.96, 0.36), Vector2(-0.98, 0.56), Vector2(-0.3, 0.62), Vector2(0.6, 0.62), Vector2(0.99, 0.5), Vector2(0.98, 0.34), Vector2(0.0, 0.4)], Color("f1f3f6"))      # sol
	_isi(c, r, [Vector2(-0.94, 0.40), Vector2(-0.94, 0.02), Vector2(-0.86, -0.42), Vector2(-0.62, -0.34), Vector2(-0.26, -0.44), Vector2(-0.02, -0.18), Vector2(0.38, 0.04), Vector2(0.82, 0.14), Vector2(0.97, 0.38), Vector2(0.4, 0.46), Vector2(-0.3, 0.44)], col)
	_isi(c, r, [Vector2(-0.82, -0.36), Vector2(-0.6, -0.27), Vector2(-0.3, -0.38), Vector2(-0.46, -0.16), Vector2(-0.74, -0.18)], col.darkened(0.6))      # lubang kaki
	_isi(c, r, [Vector2(-0.62, 0.34), Vector2(-0.18, 0.26), Vector2(0.18, -0.02), Vector2(0.30, 0.04), Vector2(-0.02, 0.34), Vector2(-0.4, 0.42)], Color(1, 1, 1, 0.75))
	for i in 4:      # tali
		var a := c + Vector2(-0.2 + i * 0.15, -0.36 + i * 0.115) * r
		draw_line(a, a + Vector2(-0.12, 0.17) * r, Color.WHITE, maxf(1.5, r * 0.06), true)

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.46
	if not id is String:
		for i in 3:
			for k in 3 - i:
				Ikon.draw(self, "koin", c + Vector2((k - (2 - i) * 0.5) * r * 0.72, r * 0.5 - i * r * 0.52), r * 0.95, UI.EMAS)
		return
	var j := String(id).get_slice("/", 0)
	var n := Toko.nomor(id)
	match j:
		"bola":
			_bola(n, c, r)
		"jejak":
			var a := c + Vector2(-r * 1.0, r * 0.62)
			var b := c + Vector2(r * 0.45, -r * 0.32)
			var d := (b - a).normalized().orthogonal()
			for i in 16:
				var u := i / 16.0
				var v := (i + 1) / 16.0
				draw_colored_polygon(PackedVector2Array([a.lerp(b, u) - d * r * 0.42 * u, a.lerp(b, v) - d * r * 0.42 * v, a.lerp(b, v) + d * r * 0.42 * v, a.lerp(b, u) + d * r * 0.42 * u + Vector2(0.01, 0)]) if i > 0 else PackedVector2Array([a, a.lerp(b, v) - d * r * 0.42 * v, a.lerp(b, v) + d * r * 0.42 * v]), Color(warna_jejak(n, 1.0 - u), 0.15 + 0.8 * u))
			_bola(0, b, r * 0.48)
		"gol":
			var w: Array = Toko.GOL[n % Toko.GOL.size()]
			var g := RandomNumberGenerator.new()
			g.seed = 7 + n
			for i in 46:
				var a := g.randf() * TAU
				var jr := sqrt(g.randf()) * r
				var p := c + Vector2.from_angle(a) * jr
				if n == 1:
					draw_line(c + Vector2.from_angle(a) * jr * 0.55, p, w[i % 3], 2.0, true)
					draw_circle(p, r * 0.05, w[i % 3], true, -1.0, true)
				else:
					var e := Vector2.from_angle(g.randf() * TAU) * r * 0.10
					draw_colored_polygon(PackedVector2Array([p - e, p + e.orthogonal() * 0.55, p + e, p - e.orthogonal() * 0.55]), w[i % 3])
		"sepatu":
			_sepatu(c, r, Rupa.WARNA_SEPATU[Toko.SEPATU_AWAL + n])
		"mampu":
			var k := Rect2(c - Vector2(r * 0.62, r * 0.92), Vector2(r * 1.24, r * 1.84))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("12304a")
			sb.border_color = UI.KUNYIT
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(7)
			draw_style_box(sb, k)
			Ikon.draw(self, IKON_MAMPU[String(id).get_slice("/", 1)], c - Vector2(0, r * 0.2), r * 0.95, UI.KUNYIT)
			draw_string(UI.JUDUL, Vector2(k.position.x, k.end.y - r * 0.2), "+1", HORIZONTAL_ALIGNMENT_CENTER, k.size.x, int(r * 0.56), UI.EMAS)
