extends Control
## Gambar satu barang toko. Pakaian, sepatu, topi, dan tas dari potret 3D di assets/toko/rak.png (tools/bake_toko.gd);
## bola, jejak, perayaan gol, kartu kemampuan, dan koin digambar di sini.

const UI = preload("res://scripts/ui.gd")
const Ikon = preload("res://scripts/icons.gd")
const Toko = preload("res://scripts/toko.gd")
const IKON := preload("res://assets/bola/ikon.png")
const IKON_MAMPU := {"lari": "lari", "tembak": "bola", "oper": "oper", "gocek": "gocek", "tahan": "sapu"}
const PETAK := 176
const KOLOM := 10
const DIPOTRET := ["sepatu", "baju", "celana", "kaus", "topi", "sarung", "alat", "tas"]      # urutan di rak.png
static var _rak: Texture2D = null
var id = 0      # angka berarti koin

func _init(barang = 0) -> void:
	id = barang
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func warna_jejak(n: int, u: float) -> Color:
	var c: Array = Toko.JEJAK[n % Toko.JEJAK.size()]
	if c.is_empty():
		return Color.from_hsv(u * 0.85, 0.75, 1.0)
	return c[0] if c.size() == 1 else (c[0] as Color).lerp(c[1], u)

func _bola(n: int, c: Vector2, r: float) -> void:
	draw_texture_rect_region(IKON, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(160 * (n % 5), 160 * (n / 5), 160, 160))

## Potret barang ke-n dari jenis j. Pilihan "ikut baju" dan "tanpa topi" memakai ikonnya saja.
func _potret(j: String, n: int, c: Vector2, r: float) -> void:
	if int(Toko.BARANG[j][n][1]) == 0 and j != "tas":
		Ikon.draw(self, Toko.IKON[j], c, r * 1.2, Color(UI.KAIN, 0.5))
		return
	if _rak == null and ResourceLoader.exists("res://assets/toko/rak.png"):
		_rak = load("res://assets/toko/rak.png")
	if _rak == null:
		return
	for k in DIPOTRET:
		if k == j:
			break
		n += Toko.BARANG[k].size()
	draw_texture_rect_region(_rak, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(Vector2(n % KOLOM, n / KOLOM) * PETAK, Vector2(PETAK, PETAK)))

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
		"sepatu", "baju", "celana", "kaus", "topi", "sarung", "alat", "tas":
			_potret(j, n, c, r * 1.06)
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
