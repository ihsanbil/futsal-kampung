extends RefCounted
## Membangun tempat main: lapangan gang di kampung sore hari, GOR kecamatan, arena nasional malam hari.
## Ukuran lapangan futsal 40 x 20 m, gawang 3 x 2 m. Semua bentuk sederhana digabung ke satu mesh
## berwarna titik (kelas Tukang) supaya satu tempat hanya butuh beberapa panggilan gambar di tablet.

const HX := 20.0
const HZ := 10.0
const GOAL_HW := 1.5
const GOAL_H := 2.0
const GOAL_DEPTH := 1.0
const LANTAI := preload("res://shaders/lantai.gdshader")
const PENONTON := preload("res://shaders/penonton.gdshader")
const FONT := preload("res://assets/font/BowlbyOne-Regular.ttf")

static var _warga_mat: ShaderMaterial = null
static var _warga_mesh: ArrayMesh = null
static var _bising: ImageTexture = null

## Pengumpul bentuk: kotak, atap, tabung, segitiga, semuanya jadi satu mesh.
class Tukang:
	var st := SurfaceTool.new()
	var terang := 1.0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func segi(a: Vector3, b: Vector3, c: Vector3, d: Vector3, w1: Color, w2 := Color(0, 0, 0, 0)) -> void:
		var n := (c - a).cross(b - a).normalized()
		var k := w2 if w2.a > 0.0 else w1
		for it in [[a, w1], [b, w1], [c, k], [a, w1], [c, k], [d, k]]:
			st.set_normal(n)
			st.set_color(it[1])
			st.add_vertex(it[0])

	func tiga(a: Vector3, b: Vector3, c: Vector3, w: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		for v in [a, b, c]:
			st.set_normal(n)
			st.set_color(w)
			st.add_vertex(v)

	## Kotak dengan kaki sedikit lebih gelap, seperti bayangan di pangkal tembok.
	func kotak(uk: Vector3, pos: Vector3, w: Color, putar := Basis.IDENTITY, kaki := 0.72) -> void:
		var h := uk * 0.5
		var v := []
		for y in [-1.0, 1.0]:
			for it in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				v.append(pos + putar * Vector3(it.x * h.x, y * h.y, it.y * h.z))
		var g := Color(w.r * kaki, w.g * kaki, w.b * kaki)
		segi(v[0], v[1], v[5], v[4], g, w)
		segi(v[1], v[2], v[6], v[5], g, w)
		segi(v[2], v[3], v[7], v[6], g, w)
		segi(v[3], v[0], v[4], v[7], g, w)
		segi(v[4], v[5], v[6], v[7], w)

	## Atap pelana, bubungan sejajar sumbu x, genteng bergaris.
	func atap(pos: Vector3, lebar: float, dalam: float, tinggi: float, w: Color) -> void:
		var hx := lebar * 0.5
		var hz := dalam * 0.5
		var baris := 7
		for s in [-1.0, 1.0]:
			for i in baris:
				var a := float(i) / baris
				var b := float(i + 1) / baris
				var p0 := Vector3(-hx, tinggi * a, s * hz * (1.0 - a))
				var p1 := Vector3(hx, tinggi * a, s * hz * (1.0 - a))
				var p2 := Vector3(hx, tinggi * b, s * hz * (1.0 - b))
				var p3 := Vector3(-hx, tinggi * b, s * hz * (1.0 - b))
				var c1 := w.darkened(0.28)
				if s > 0.0:
					segi(pos + p0, pos + p1, pos + p2, pos + p3, c1, w)
				else:
					segi(pos + p1, pos + p0, pos + p3, pos + p2, c1, w)
		for s in [-1.0, 1.0]:
			var a := pos + Vector3(s * (hx - 0.3), 0, -hz * 0.85)
			var b := pos + Vector3(s * (hx - 0.3), 0, hz * 0.85)
			var c := pos + Vector3(s * (hx - 0.3), tinggi * 0.88, 0)
			if s > 0.0:
				tiga(b, a, c, Color("d9c7a3"))
			else:
				tiga(a, b, c, Color("d9c7a3"))

	func tabung(a: Vector3, b: Vector3, r0: float, r1: float, w: Color, n := 7) -> void:
		var d := (b - a).normalized()
		var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP).normalized()
		var v := d.cross(u)
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var e0 := u * cos(a0) + v * sin(a0)
			var e1 := u * cos(a1) + v * sin(a1)
			segi(a + e1 * r0, a + e0 * r0, b + e0 * r1, b + e1 * r1, w.darkened(0.12), w)

	func bola(c: Vector3, r: Vector3, w: Color, n := 7, m := 5) -> void:
		for j in m:
			var t0 := PI * j / m
			var t1 := PI * (j + 1) / m
			var k := w.darkened(0.34 * float(j) / m)
			for i in n:
				var a0 := TAU * i / n
				var a1 := TAU * (i + 1) / n
				var f := func(t: float, a: float) -> Vector3: return c + Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)) * r
				segi(f.call(t1, a0), f.call(t1, a1), f.call(t0, a1), f.call(t0, a0), k)

	## Kabel atau tali melengkung.
	func tali(a: Vector3, b: Vector3, turun: float, w: Color, tebal := 0.02, n := 14) -> Array:
		var pts := []
		for i in n + 1:
			var t := float(i) / n
			pts.append(a.lerp(b, t) + Vector3(0, -turun * 4.0 * t * (1.0 - t), 0))
		for i in n:
			tabung(pts[i], pts[i + 1], tebal, tebal, w, 3)
		return pts

	func jadi(parent: Node, menyala := false) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		m.metallic_specular = 0.15
		if menyala:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		return mi

static func mat(col: Color, rough := 0.8, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func box(parent: Node, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func static_box(parent: Node, size: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	sb.collision_layer = 1
	parent.add_child(sb)

static func tulis(parent: Node, t: String, pos: Vector3, tinggi: float, w: Color, tepi := Color(0, 0, 0, 0), putar_y := 0.0, putar_x := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = FONT
	l.font_size = 96
	l.pixel_size = tinggi / 96.0
	l.modulate = w
	l.outline_size = 18 if tepi.a > 0.0 else 0
	l.outline_modulate = tepi
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = pos
	l.rotation = Vector3(putar_x, putar_y, 0)
	parent.add_child(l)
	return l

## Seberapa ramai penonton: 0 tenang, 1 melompat semua.
static func set_riuh(n: float) -> void:
	if _warga_mat != null:
		_warga_mat.set_shader_parameter("riuh", n)

# ------------------------------------------------------------------ bangun
static func build(root: Node3D, light_quality := 1, venue := "arena") -> void:
	var arena := Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	_lantai(arena, venue)
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	gcs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcs)
	ground.collision_layer = 1
	arena.add_child(ground)
	for s in [-1.0, 1.0]:
		_goal(arena, s)
	match venue:
		"gang":
			_kampung(arena, light_quality)
		"gor":
			_gor(arena, light_quality)
		_:
			_arena(arena, light_quality)
	_lights(root, light_quality, venue)

static func _tekstur_bising() -> ImageTexture:
	if _bising == null:
		var f := FastNoiseLite.new()
		f.seed = 17
		f.frequency = 0.022
		f.fractal_octaves = 4
		var im := f.get_seamless_image(256, 256)
		im.generate_mipmaps()
		_bising = ImageTexture.create_from_image(im)
	return _bising

static func _lantai(parent: Node, venue: String) -> void:
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(100, 80)
	fl.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = LANTAI
	m.set_shader_parameter("bising", _tekstur_bising())
	var w := {}
	match venue:
		"gang":
			w = {"dalam": Color("2c8a63"), "luar": Color("a5613f"), "daerah": Color("c48a3c"), "garis": Color("f6f1e4"), "lingkar": Color("b98d4c"), "dasar": Color("6f8f7c"), "aus": 0.6, "kilap": 0.9}
		"gor":
			w = {"dalam": Color("b98147"), "luar": Color("1f6f6a"), "daerah": Color("b96f38"), "garis": Color("ffffff"), "lingkar": Color("c07b40"), "dasar": Color("b98147"), "aus": 0.0, "kayu": true, "kilap": 0.38}
		_:
			w = {"dalam": Color("1a3f7c"), "luar": Color("16203f"), "daerah": Color("9f2a3a"), "garis": Color("ffffff"), "lingkar": Color("14305f"), "dasar": Color("1a3f7c"), "aus": 0.0, "kilap": 0.42}
	for k in w:
		m.set_shader_parameter(k, w[k])
	fl.material_override = m
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fl)

static func _tiang_mat() -> StandardMaterial3D:
	# tiang gawang futsal bergaris merah putih
	var im := Image.create(4, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 4:
			im.set_pixel(x, y, Color("d42a3c") if (y / 2) % 2 == 0 else Color("fbfbfb"))
	var m := mat(Color.WHITE, 0.4)
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(1, 2, 1)
	return m

static func _goal(parent: Node, s: float) -> void:
	var post_m := _tiang_mat()
	var gx := s * (HX + 0.05)
	for z in [-GOAL_HW - 0.05, GOAL_HW + 0.05]:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = GOAL_H + 0.05
		cm.rings = 0
		p.mesh = cm
		p.material_override = post_m
		p.position = Vector3(gx, (GOAL_H + 0.05) * 0.5, z)
		parent.add_child(p)
		static_box(parent, Vector3(0.1, GOAL_H + 0.1, 0.1), Vector3(gx, GOAL_H * 0.5, z))
	var bar := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.05
	bc.bottom_radius = 0.05
	bc.height = GOAL_HW * 2 + 0.2
	bar.mesh = bc
	bar.material_override = post_m
	bar.position = Vector3(gx, GOAL_H + 0.02, 0)
	bar.rotation.x = PI / 2
	parent.add_child(bar)
	static_box(parent, Vector3(0.1, 0.1, GOAL_HW * 2 + 0.2), Vector3(gx, GOAL_H + 0.02, 0))
	# jaring (tembus pandang) dan dinding tabrakan jaring
	var net_m := StandardMaterial3D.new()
	net_m.albedo_texture = _net_texture()
	net_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	net_m.uv1_scale = Vector3(6, 4, 1)
	var back_x := s * (HX + GOAL_DEPTH)
	box(parent, Vector3(0.02, GOAL_H, GOAL_HW * 2), Vector3(back_x, GOAL_H * 0.5, 0), net_m)
	box(parent, Vector3(GOAL_DEPTH, 0.02, GOAL_HW * 2), Vector3(s * (HX + GOAL_DEPTH * 0.5), GOAL_H, 0), net_m)
	for z in [-GOAL_HW, GOAL_HW]:
		box(parent, Vector3(GOAL_DEPTH, GOAL_H, 0.02), Vector3(s * (HX + GOAL_DEPTH * 0.5), GOAL_H * 0.5, z), net_m)
		static_box(parent, Vector3(GOAL_DEPTH, GOAL_H, 0.1), Vector3(s * (HX + GOAL_DEPTH * 0.5 + 0.05), GOAL_H * 0.5, z + signf(z) * 0.05))
	static_box(parent, Vector3(0.2, GOAL_H, GOAL_HW * 2 + 0.2), Vector3(back_x + s * 0.1, GOAL_H * 0.5, 0))
	static_box(parent, Vector3(GOAL_DEPTH, 0.1, GOAL_HW * 2 + 0.2), Vector3(s * (HX + GOAL_DEPTH * 0.5), GOAL_H + 0.05, 0))

static func _net_texture() -> ImageTexture:
	var im := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	im.fill(Color(1, 1, 1, 0.05))
	for i in 32:
		for k in 3:
			im.set_pixel(i, k, Color(1, 1, 1, 0.8))
			im.set_pixel(k, i, Color(1, 1, 1, 0.8))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

# ------------------------------------------------------------------ warga
static func _bentuk_warga() -> ArrayMesh:
	if _warga_mesh != null:
		return _warga_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# prisma segi enam pipih dari cincin [y, lebar, tebal]
	var ruas := func(cincin: Array, ox: float, bagian: float, lengan: float) -> void:
		var n := 6
		for j in cincin.size() - 1:
			for i in n:
				var v := []
				for it in [[j, i], [j, i + 1], [j + 1, i + 1], [j + 1, i]]:
					var c: Array = cincin[it[0]]
					var a: float = TAU * float(it[1]) / n + PI / 6.0
					v.append([Vector3(ox + cos(a) * c[1], c[0], sin(a) * c[2]), Vector3(cos(a), 0.25, sin(a)).normalized()])
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_normal(v[k][1])
					st.set_uv(Vector2(lengan, bagian))
					st.add_vertex(v[k][0])
	ruas.call([[0.0, 0.09, 0.1], [0.72, 0.13, 0.12]], 0.1, 2.0, 0.0)
	ruas.call([[0.0, 0.09, 0.1], [0.72, 0.13, 0.12]], -0.1, 2.0, 0.0)
	ruas.call([[0.66, 0.23, 0.15], [1.1, 0.25, 0.15], [1.34, 0.25, 0.13], [1.4, 0.08, 0.08]], 0.0, 0.0, 0.0)
	for s in [-1.0, 1.0]:
		ruas.call([[1.32, 0.075, 0.075], [1.05, 0.065, 0.065]], s * 0.31, 0.0, 1.0)
		ruas.call([[1.05, 0.05, 0.05], [0.72, 0.045, 0.045], [0.68, 0.01, 0.01]], s * 0.32, 1.0, 1.0)
	ruas.call([[1.38, 0.06, 0.06], [1.45, 0.11, 0.12], [1.58, 0.14, 0.15], [1.66, 0.13, 0.14]], 0.0, 1.0, 0.0)
	ruas.call([[1.6, 0.15, 0.16], [1.7, 0.13, 0.14], [1.75, 0.02, 0.02]], 0.0, 3.0, 0.0)
	_warga_mesh = st.commit()
	return _warga_mesh

## Warna jersey tuan rumah: hampir separuh warga datang memakai warna tim kamu.
static var warna_rumah := Color("c8102e")
const BAJU := [Color("e3262e"), Color("ffc21a"), Color("1c7ed6"), Color("1fa84a"), Color("fffaf0"), Color("e8590c"), Color("ae3ec9"), Color("12b886"), Color("495057"), Color("f783ac")]

## tempat: daftar [posisi, arah hadap y]. Kursi yang kosong diacak supaya tidak seperti cetakan.
static func _warga(parent: Node, tempat: Array, q: int, benih := 5) -> void:
	if _warga_mat == null:
		_warga_mat = ShaderMaterial.new()
		_warga_mat.shader = PENONTON
	var rng := RandomNumberGenerator.new()
	rng.seed = benih
	var dipakai := []
	for t in tempat:
		if rng.randf() < (0.86 if q > 0 else 0.5):
			dipakai.append(t)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _bentuk_warga()
	mm.instance_count = dipakai.size()
	for i in dipakai.size():
		var s := rng.randf_range(0.86, 1.06) * (0.68 if rng.randf() < 0.14 else 1.0)
		var b := Basis(Vector3.UP, float(dipakai[i][1]) + rng.randf_range(-0.35, 0.35)).scaled(Vector3(s, s, s))
		var p: Vector3 = dipakai[i][0] + Vector3(rng.randf_range(-0.14, 0.14), 0, rng.randf_range(-0.1, 0.1))
		mm.set_instance_transform(i, Transform3D(b, p))
		var baju: Color = BAJU[rng.randi_range(0, BAJU.size() - 1)]
		baju = baju.lerp(Color("6f6a70"), 0.3)
		if rng.randf() < 0.36:
			baju = warna_rumah.lerp(Color("6f6a70"), rng.randf_range(0.05, 0.25))
		mm.set_instance_color(i, baju.srgb_to_linear())
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _warga_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _barisan(x0: float, x1: float, y: float, z: float, jarak := 0.72) -> Array:
	var out := []
	var x := x0
	while x <= x1:
		out.append([Vector3(x, y, z), 0.0 if z < 0.0 else PI])
		x += jarak
	return out

static func _barisan_sisi(z0: float, z1: float, y: float, x: float, jarak := 0.72) -> Array:
	var out := []
	var z := z0
	while z <= z1:
		out.append([Vector3(x, y, z), PI / 2 if x < 0.0 else -PI / 2])
		z += jarak
	return out

# ------------------------------------------------------------------ gang di kampung
const UMBUL := [Color("e3262e"), Color("fffaf0"), Color("ffc21a"), Color("1fa84a"), Color("1c7ed6"), Color("e8590c")]

static func _umbul(tk: Tukang, a: Vector3, b: Vector3, turun: float, n := 26, merah_putih := false) -> void:
	var pts := tk.tali(a, b, turun, Color("3a3348"), 0.012, n)
	for i in n:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		var w: Color = UMBUL[i % 2] if merah_putih else UMBUL[i % UMBUL.size()]
		tk.tiga(p, q, (p + q) * 0.5 + Vector3(0, -0.48, 0.05), w)

static func _rumah(tk: Tukang, x: float, z: float, w: float, h: float, dalam: float, hadap: float, tembok: Color, genteng: Color, kusen: Color) -> void:
	tk.kotak(Vector3(w, h, dalam), Vector3(x, h * 0.5, z), tembok)
	tk.kotak(Vector3(w + 0.04, 0.5, dalam + 0.04), Vector3(x, 0.25, z), tembok.darkened(0.45))
	tk.atap(Vector3(x, h - 0.08, z), w + 0.9, dalam + 1.3, 1.5, genteng)
	var f := z + hadap * (dalam * 0.5 + 0.03)
	tk.kotak(Vector3(1.0, 2.05, 0.08), Vector3(x - w * 0.12, 1.02, f), kusen)
	tk.kotak(Vector3(0.78, 1.85, 0.12), Vector3(x - w * 0.12, 0.95, f), kusen.darkened(0.35))
	for dx in [-0.36, 0.24]:
		tk.kotak(Vector3(1.15, 1.05, 0.08), Vector3(x + w * dx, 1.55, f), kusen)
		tk.kotak(Vector3(0.42, 0.85, 0.12), Vector3(x + w * dx - 0.26, 1.55, f), Color("ffd98a"))
		tk.kotak(Vector3(0.42, 0.85, 0.12), Vector3(x + w * dx + 0.26, 1.55, f), Color("ffc766"))
	# teras: atap seng kecil dan dua tiang
	var seng := Color("7f8fa0")
	tk.kotak(Vector3(w * 0.9, 0.06, 1.3), Vector3(x, 2.5, f + hadap * 0.55), seng, Basis(Vector3.RIGHT, hadap * 0.2))
	for s in [-1.0, 1.0]:
		tk.kotak(Vector3(0.1, 2.4, 0.1), Vector3(x + s * w * 0.42, 1.2, f + hadap * 1.05), Color("e9e1cf"))

static func _kelapa(tk: Tukang, p: Vector3, tinggi: float, condong: float) -> void:
	var prev := p
	for i in 6:
		var t := float(i + 1) / 6.0
		var q := p + Vector3(condong * t * t, tinggi * t, 0)
		tk.tabung(prev, q, 0.17 - 0.012 * i, 0.16 - 0.012 * i, Color("8a7355"), 6)
		prev = q
	for i in 9:
		var a := TAU * i / 9.0 + condong
		var d := Vector3(cos(a), 0, sin(a))
		var sisi := Vector3(-d.z, 0, d.x)
		var p0 := prev
		for j in 4:
			var t1 := float(j + 1) / 4.0
			var p1 := prev + d * 2.6 * t1 + Vector3(0, 0.75 * t1 - 2.3 * t1 * t1, 0)
			var l0 := 0.34 * sin(PI * (0.12 + 0.8 * float(j) / 4.0))
			var l1 := 0.34 * sin(PI * (0.12 + 0.8 * t1))
			var w := Color("3f8f3a") if i % 2 == 0 else Color("2f7a36")
			tk.segi(p0 - sisi * l0 + Vector3(0, -0.12, 0), p0, p1, p1 - sisi * l1 + Vector3(0, -0.12, 0), w.darkened(0.15))
			tk.segi(p0, p0 + sisi * l0 + Vector3(0, -0.12, 0), p1 + sisi * l1 + Vector3(0, -0.12, 0), p1, w)
			p0 = p1
	for i in 4:
		tk.bola(prev + Vector3(cos(i * 1.6) * 0.2, -0.25, sin(i * 1.6) * 0.2), Vector3.ONE * 0.16, Color("7a9a3a"), 5, 4)

static func _pohon(tk: Tukang, p: Vector3, r: float) -> void:
	tk.tabung(p, p + Vector3(0.1, 2.6, 0), 0.24, 0.16, Color("6b4f3a"), 6)
	for it in [[0.0, 3.6, 0.0, 1.0], [0.9, 3.2, 0.3, 0.72], [-0.9, 3.3, -0.2, 0.78], [0.2, 4.4, -0.2, 0.66]]:
		tk.bola(p + Vector3(it[0], it[1], it[2]) * r, Vector3(1.3, 1.0, 1.2) * r * float(it[3]), Color("4d9a45"), 8, 6)

static func _motor(tk: Tukang, p: Vector3, w: Color) -> void:
	for dx in [-0.6, 0.6]:
		tk.tabung(p + Vector3(dx, 0.29, -0.05), p + Vector3(dx, 0.29, 0.05), 0.29, 0.29, Color("1d1a2b"), 12)
	tk.kotak(Vector3(0.8, 0.26, 0.24), p + Vector3(0.05, 0.55, 0), w)
	tk.kotak(Vector3(0.72, 0.1, 0.26), p + Vector3(-0.22, 0.76, 0), Color("26222f"))
	tk.kotak(Vector3(0.12, 0.62, 0.24), p + Vector3(0.52, 0.66, 0), w.lightened(0.1), Basis(Vector3.BACK, 0.3))
	tk.kotak(Vector3(0.06, 0.06, 0.62), p + Vector3(0.44, 1.0, 0), Color("26222f"))

static func _warung(tk: Tukang, nyala: Tukang, x: float, z: float) -> void:
	tk.kotak(Vector3(4.2, 2.5, 2.2), Vector3(x, 1.25, z), Color("1c7ed6"))
	nyala.kotak(Vector3(3.6, 1.15, 0.1), Vector3(x, 1.62, z + 1.08), Color("ffd98a"), Basis.IDENTITY, 0.9)
	tk.kotak(Vector3(3.9, 0.12, 0.7), Vector3(x, 1.0, z + 1.3), Color("b5763f"))
	var isi := [Color("e3262e"), Color("ffc21a"), Color("1fa84a"), Color("e8590c"), Color("ae3ec9"), Color("fffaf0")]
	for i in 15:
		tk.kotak(Vector3(0.15, 0.42 + 0.1 * (i % 3), 0.05), Vector3(x - 1.65 + i * 0.235, 1.9 - 0.05 * (i % 3), z + 1.18), isi[i % 6])
	for i in 7:
		tk.tabung(Vector3(x - 1.5 + i * 0.5, 1.06, z + 1.3), Vector3(x - 1.5 + i * 0.5, 1.36, z + 1.3), 0.11, 0.11, isi[(i * 2 + 1) % 6], 7)
	# terpal bergaris
	for i in 9:
		var x0 := x - 2.4 + i * 4.8 / 9.0
		var x1 := x0 + 4.8 / 9.0
		var w := Color("e3262e") if i % 2 == 0 else Color("fffaf0")
		tk.segi(Vector3(x0, 2.1, z + 2.5), Vector3(x1, 2.1, z + 2.5), Vector3(x1, 2.75, z + 0.9), Vector3(x0, 2.75, z + 0.9), w)
		tk.tiga(Vector3(x0, 2.1, z + 2.5), Vector3((x0 + x1) * 0.5, 1.82, z + 2.5), Vector3(x1, 2.1, z + 2.5), w)
	for s in [-1.0, 1.0]:
		tk.kotak(Vector3(0.07, 2.1, 0.07), Vector3(x + s * 2.3, 1.05, z + 2.45), Color("8a7355"))
	tk.kotak(Vector3(3.0, 0.08, 0.35), Vector3(x, 0.48, z + 2.1), Color("8a5a34"))
	for s in [-1.2, 1.2]:
		tk.kotak(Vector3(0.08, 0.46, 0.3), Vector3(x + s, 0.23, z + 2.1), Color("6b4226"))

static func _kampung(parent: Node, q: int) -> void:
	var tk := Tukang.new()
	var nyala := Tukang.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var zt := HZ + 2.2
	var xt := HX + 3.4
	# tembok rendah keliling, dicat bidang warna oleh warga
	var cat := [Color("1c7ed6"), Color("ffc21a"), Color("e3262e"), Color("fffaf0"), Color("1fa84a")]
	for s in [-1.0, 1.0]:
		for i in 12:
			var w: Color = cat[(i * 2 + (1 if s > 0 else 0)) % 5]
			tk.kotak(Vector3(4.0, 1.05, 0.22), Vector3(-22.0 + i * 4.0, 0.52, s * zt), w)
		tk.kotak(Vector3(48.2, 0.12, 0.34), Vector3(0, 1.1, s * zt), Color("fffaf0"))
		for i in 6:
			var z := -10.3 + i * 4.12
			if absf(z) > 1.0:
				tk.kotak(Vector3(0.22, 1.05, 4.12), Vector3(s * xt, 0.52, z), cat[(i * 3 + 1) % 5])
		tk.kotak(Vector3(0.34, 0.12, 24.6), Vector3(s * xt, 1.1, 0), Color("fffaf0"))
		# jaring penahan bola di belakang gawang
		for z in [-6.0, -2.0, 2.0, 6.0]:
			tk.tabung(Vector3(s * (xt + 0.2), 0, z), Vector3(s * (xt + 0.2), 4.6, z), 0.05, 0.05, Color("5a5468"), 5)
		for y in [1.8, 2.7, 3.6, 4.6]:
			tk.tabung(Vector3(s * (xt + 0.2), y, -6), Vector3(s * (xt + 0.2), y, 6), 0.012, 0.012, Color("d7d2c6"), 3)
		for i in 17:
			var z := -6.0 + i * 0.75
			tk.tabung(Vector3(s * (xt + 0.2), 1.1, z), Vector3(s * (xt + 0.2), 4.6, z), 0.01, 0.01, Color("d7d2c6"), 3)
	# rumah berjajar
	var tembok := [Color("f3dfae"), Color("9fd3c0"), Color("f2ab8d"), Color("a9c7ea"), Color("f4ecd8"), Color("e7b7c8")]
	var genteng := [Color("b9502f"), Color("a2402a"), Color("c4623a"), Color("6e7688")]
	var kusen := [Color("1f6f6a"), Color("7a4526"), Color("fffaf0"), Color("2b4f8f")]
	for s in [-1.0, 1.0]:
		var x := -34.0
		var i := 0
		while x < 33.0:
			var w := rng.randf_range(5.6, 7.6)
			var z: float = s * (HZ + 10.4 + rng.randf_range(0.0, 0.8)) if s < 0 else HZ + 14.5
			if not (s < 0 and absf(x + w * 0.5 - 7.0) < 4.2):
				_rumah(tk, x + w * 0.5, z, w - 0.7, rng.randf_range(2.9, 3.5), 5.0, -s, tembok[(i + (2 if s > 0 else 0)) % 6], genteng[i % 4], kusen[(i * 3) % 4])
			x += w
			i += 1
		# rumah tingkat dan deret kedua di belakang supaya kampung terasa padat
		x = -38.0
		while x < 38.0:
			var w := rng.randf_range(6.0, 9.0)
			var h := rng.randf_range(4.4, 6.4)
			var z: float = s * (HZ + 18.0 + (3.0 if s > 0 else 0.0))
			tk.kotak(Vector3(w - 0.5, h, 5.0), Vector3(x + w * 0.5, h * 0.5, z), (tembok[rng.randi_range(0, 5)] as Color).darkened(0.12))
			tk.atap(Vector3(x + w * 0.5, h, z), w + 0.4, 6.4, 1.7, (genteng[rng.randi_range(0, 3)] as Color).darkened(0.1))
			for k in 2:
				nyala.kotak(Vector3(0.9, 0.9, 0.1), Vector3(x + w * (0.3 + 0.4 * k), h - 1.1, z - s * 2.55), Color("ffca70"), Basis.IDENTITY, 1.0)
			x += w
		# sisi pendek lapangan
		for k in 3:
			var z := -9.0 + k * 9.0
			var h := rng.randf_range(3.2, 4.6)
			tk.kotak(Vector3(5.0, h, 7.6), Vector3(s * (HX + 9.0), h * 0.5, z), tembok[(k * 2 + (1 if s > 0 else 0)) % 6])
			tk.kotak(Vector3(5.8, 0.18, 8.4), Vector3(s * (HX + 9.0), h + 0.2, z), genteng[k], Basis(Vector3.BACK, s * 0.16))
			nyala.kotak(Vector3(0.1, 0.95, 1.1), Vector3(s * (HX + 6.46), 1.7, z + 1.6), Color("ffd98a"), Basis.IDENTITY, 1.0)
			tk.kotak(Vector3(0.1, 2.0, 1.0), Vector3(s * (HX + 6.46), 1.0, z - 1.4), kusen[k])
	_warung(tk, nyala, 7.0, -(HZ + 6.6))
	tulis(parent, "WARUNG BU TINI", Vector3(7.0, 3.12, -(HZ + 5.5)), 0.52, Color("ffc21a"), Color("8e0b20"))
	# spanduk lomba di atas penonton
	for it in [[-9.5, "PIALA ANTAR-RT", Color("fffaf0"), Color("e3262e")], [17.0, "ES DOGER PAK KARTO", Color("ffc21a"), Color("1d1a2b")]]:
		var wd := 8.4
		tk.kotak(Vector3(wd, 1.15, 0.04), Vector3(it[0], 3.35, -(HZ + 4.6)), it[2], Basis.IDENTITY, 0.94)
		for k in [-1.0, 1.0]:
			tk.tabung(Vector3(it[0] + k * wd * 0.5, 0, -(HZ + 4.6)), Vector3(it[0] + k * wd * 0.5, 4.1, -(HZ + 4.6)), 0.05, 0.04, Color("c9a468"), 5)
		tulis(parent, it[1], Vector3(it[0], 3.33, -(HZ + 4.55)), 0.62, it[3])
	# tulisan cat di tembok pendek
	tulis(parent, "JAGA KEBERSIHAN YA!", Vector3(-14.0, 0.55, -(zt - 0.13)), 0.42, Color("fffaf0"), Color("1d1a2b"))
	tulis(parent, "KAMPUNG KAMI JUARA", Vector3(14.0, 0.55, -(zt - 0.13)), 0.42, Color("ffc21a"), Color("1d1a2b"))
	# tiang listrik, kabel, umbul-umbul, dan lampu bohlam
	var pucuk := []
	for x in [-21.0, -7.0, 8.0, 21.0]:
		var p := Vector3(x, 0, -(HZ + 4.0))
		tk.tabung(p, p + Vector3(0, 7.0, 0), 0.12, 0.08, Color("8b8794"), 7)
		tk.kotak(Vector3(1.5, 0.1, 0.1), p + Vector3(0, 6.6, 0), Color("5a5468"))
		pucuk.append(p)
	for i in 3:
		var a: Vector3 = pucuk[i]
		var b: Vector3 = pucuk[i + 1]
		for dx in [-0.6, 0.0, 0.6]:
			tk.tali(a + Vector3(dx, 6.65, 0), b + Vector3(dx, 6.65, 0), 0.7, Color("26222f"), 0.014, 10)
		_umbul(tk, a + Vector3(0, 5.6, 0.1), b + Vector3(0, 5.6, 0.1), 0.9, 24)
		_umbul(tk, a + Vector3(0, 4.9, 0.2), b + Vector3(0, 4.9, 0.2), 0.7, 24, true)
		var pts := tk.tali(a + Vector3(0, 6.1, 0.15), b + Vector3(0, 6.1, 0.15), 1.0, Color("26222f"), 0.012, 12)
		for k in range(1, 12):
			nyala.bola(pts[k] + Vector3(0, -0.12, 0), Vector3.ONE * 0.1, Color("fff0b8"), 6, 4)
	for s in [-1.0, 1.0]:
		_umbul(tk, Vector3(s * (HX + 4.4), 5.4, -13.5), Vector3(s * (HX + 4.4), 5.0, 9.0), 1.1, 30)
	# tiang bendera
	tk.tabung(Vector3(-2.0, 0, -(HZ + 3.4)), Vector3(-2.0, 5.8, -(HZ + 3.4)), 0.05, 0.035, Color("f4f4f4"), 6)
	tk.kotak(Vector3(1.35, 0.45, 0.02), Vector3(-1.3, 5.5, -(HZ + 3.4)), Color("e3262e"), Basis.IDENTITY, 0.95)
	tk.kotak(Vector3(1.35, 0.45, 0.02), Vector3(-1.3, 5.05, -(HZ + 3.4)), Color("fffaf0"), Basis.IDENTITY, 0.95)
	# pohon, motor, jemuran
	for it in [[-28.0, -15.5, 8.2, 1.0], [-16.5, -23.5, 9.4, -0.8], [24.5, -23.0, 9.8, 1.2], [29.0, -14.0, 7.6, -1.0], [-31.0, 6.0, 8.6, 0.9], [31.0, 8.0, 9.0, -0.6]]:
		_kelapa(tk, Vector3(it[0], 0, it[1]), it[2], it[3])
	for it in [[-24.8, -13.6, 0.85], [25.6, -12.6, 0.8], [12.6, -17.2, 0.95], [-26.0, 11.0, 0.9]]:
		_pohon(tk, Vector3(it[0], 0, it[1]), it[2])
	for it in [[-17.8, Color("e3262e")], [-16.0, Color("1c7ed6")], [3.4, Color("26222f")], [12.0, Color("1fa84a")]]:
		_motor(tk, Vector3(it[0], 0, -(HZ + 6.2)), it[1])
	var j0 := Vector3(-13.0, 2.3, -(HZ + 6.9))
	var pj := tk.tali(j0, j0 + Vector3(6.0, 0, 0), 0.25, Color("d7d2c6"), 0.012, 10)
	for i in range(1, 10):
		tk.kotak(Vector3(0.46, 0.55 + 0.15 * (i % 3), 0.03), pj[i] + Vector3(0, -0.34 - 0.07 * (i % 3), 0), UMBUL[(i * 5 + 1) % 6], Basis.IDENTITY, 0.85)
	# bangku panjang dan warga
	var orang := []
	orang.append_array(_barisan(-21.0, 21.0, 0.0, -(HZ + 2.85), 0.66))
	orang.append_array(_barisan(-20.6, 20.6, 0.42, -(HZ + 3.6), 0.74))
	tk.kotak(Vector3(42.5, 0.42, 0.7), Vector3(0, 0.21, -(HZ + 3.6)), Color("9a6a3e"))
	orang.append_array(_barisan(-21.0, 21.0, 0.0, HZ + 2.9, 0.8))
	for s in [-1.0, 1.0]:
		orang.append_array(_barisan_sisi(-11.5, -2.4, 0.0, s * (xt + 0.75), 0.75))
		orang.append_array(_barisan_sisi(2.4, 11.5, 0.0, s * (xt + 0.75), 0.75))
	_warga(parent, orang, q)
	tk.jadi(parent)
	nyala.jadi(parent, true)

# ------------------------------------------------------------------ gedung
## Papan reklame warga keliling lapangan.
static func _papan(parent: Node, tk: Tukang, teks: Array, warna: Array, z: float, x: float) -> void:
	var n := teks.size()
	var w := 44.0 / n
	for i in n:
		var c: Color = warna[i % warna.size()]
		tk.kotak(Vector3(w - 0.08, 0.95, 0.14), Vector3(-22.0 + w * (i + 0.5), 0.48, -z), c, Basis.IDENTITY, 0.9)
		var gelap := c.get_luminance() < 0.5
		tulis(parent, teks[i], Vector3(-22.0 + w * (i + 0.5), 0.5, -z + 0.09), 0.44, Color("fffaf0") if gelap else Color("1d1a2b"))
		tk.kotak(Vector3(w - 0.08, 0.95, 0.14), Vector3(-22.0 + w * (i + 0.5), 0.48, z), c, Basis.IDENTITY, 0.9)
	for s in [-1.0, 1.0]:
		for i in 4:
			var c: Color = warna[(i + 1) % warna.size()]
			tk.kotak(Vector3(0.14, 0.95, 5.9), Vector3(s * x, 0.48, -9.0 + i * 6.0), c, Basis.IDENTITY, 0.9)
			var gelap := c.get_luminance() < 0.5
			tulis(parent, teks[(i + 2) % n], Vector3(s * (x - 0.09), 0.5, -9.0 + i * 6.0), 0.4, Color("fffaf0") if gelap else Color("1d1a2b"), Color(0, 0, 0, 0), -s * PI / 2)

static func _tribun(tk: Tukang, baris: int, z0: float, x: float, w1: Color, w2: Color, sisi := true) -> Array:
	var orang := []
	for r in baris:
		var h := 0.7 + r * 0.62
		var c := w1 if r % 2 == 0 else w2
		for s in [-1.0, 1.0]:
			var z: float = s * (z0 + r * 0.95)
			if s > 0 and r > 2:
				continue
			tk.kotak(Vector3(50.0, h, 0.95), Vector3(0, h * 0.5, z), c, Basis.IDENTITY, 0.6)
			for b in _barisan(-24.0, 24.0, h, z, 0.74):
				# lorong tangga
				if absf(absf(b[0].x) - 8.0) > 0.7:
					orang.append(b)
			if sisi:
				tk.kotak(Vector3(0.95, h, 27.0), Vector3(s * (x + r * 0.95), h * 0.5, 0), c, Basis.IDENTITY, 0.6)
				orang.append_array(_barisan_sisi(-12.5, 12.5, h, s * (x + r * 0.95), 0.76))
	return orang

static func _gor(parent: Node, q: int) -> void:
	var tk := Tukang.new()
	var nyala := Tukang.new()
	_papan(parent, tk, ["BENGKEL MAJU JAYA", "SOTO MBAH YEM", "KOPERASI WARGA", "TOKO CAT PELANGI", "ES DOGER PAK KARTO"],
		[Color("e3262e"), Color("ffc21a"), Color("1fa84a"), Color("fffaf0"), Color("1c7ed6")], HZ + 2.3, HX + 3.3)
	var orang := _tribun(tk, 5, HZ + 3.6, HX + 4.7, Color("2f7f78"), Color("e0a13a"), true)
	# dinding, jendela atas, kuda-kuda baja
	var tembok := Color("efe3c8")
	for s in [-1.0, 1.0]:
		tk.kotak(Vector3(66, 11, 0.4), Vector3(0, 5.5, s * (HZ + 9.4 + (4.0 if s > 0 else 0.0))), tembok, Basis.IDENTITY, 0.6)
		tk.kotak(Vector3(66, 1.6, 0.5), Vector3(0, 4.3, s * (HZ + 9.35 + (4.0 if s > 0 else 0.0))), Color("1f6f6a"), Basis.IDENTITY, 1.0)
		tk.kotak(Vector3(0.4, 11, 50), Vector3(s * (HX + 11.0), 5.5, 0), tembok.darkened(0.08), Basis.IDENTITY, 0.6)
		tk.kotak(Vector3(0.5, 1.6, 50), Vector3(s * (HX + 10.95), 4.3, 0), Color("1f6f6a"), Basis.IDENTITY, 1.0)
	for i in 11:
		var x := -25.0 + i * 5.0
		nyala.kotak(Vector3(3.6, 1.5, 0.1), Vector3(x, 7.0, -(HZ + 9.15)), Color("cfe9ff"), Basis.IDENTITY, 0.85)
		tk.kotak(Vector3(0.12, 1.6, 0.16), Vector3(x, 7.0, -(HZ + 9.1)), Color("7f8fa0"))
	for i in 7:
		var x := -24.0 + i * 8.0
		tk.kotak(Vector3(0.35, 11, 0.5), Vector3(x + 2.5, 5.5, -(HZ + 9.0)), Color("d8c9a8"))
		tk.kotak(Vector3(0.2, 0.25, 40), Vector3(x, 11.2, 0), Color("a33b2a"))
		nyala.kotak(Vector3(1.4, 0.12, 0.5), Vector3(x, 10.9, -4.0), Color("fff6dc"))
	for it in [[-13.0, "GOR KECAMATAN", Color("e3262e"), Color("fffaf0")], [5.0, "MAIN BERSIH, MENANG TERHORMAT", Color("fffaf0"), Color("1c5fae")]]:
		var wd: float = 1.0 + String(it[1]).length() * 0.55
		tk.kotak(Vector3(wd, 1.3, 0.06), Vector3(it[0], 5.75, -(HZ + 8.95)), it[2], Basis.IDENTITY, 0.94)
		tulis(parent, it[1], Vector3(it[0], 5.73, -(HZ + 8.9)), 0.7, it[3])
	for i in 6:
		_umbul(tk, Vector3(-25.0 + i * 10.0, 8.6, -(HZ + 7.5)), Vector3(-15.0 + i * 10.0, 8.6, -(HZ + 7.5)), 0.9, 18, i % 2 == 0)
	_warga(parent, orang, q, 9)
	tk.jadi(parent)
	nyala.jadi(parent, true)

static func _arena(parent: Node, q: int) -> void:
	var tk := Tukang.new()
	var nyala := Tukang.new()
	_papan(parent, nyala, ["PIALA NASIONAL", "FUTSAL KAMPUNG", "DARI GANG", "KE ARENA", "PIALA NASIONAL"],
		[Color("e3262e"), Color("ffc21a"), Color("16337a"), Color("ffc21a")], HZ + 2.3, HX + 3.3)
	var orang := _tribun(tk, 9, HZ + 3.8, HX + 4.9, Color("27305c"), Color("1d2547"), true)
	# pita lampu di antara tribun, layar besar, lampu sorot
	for s in [-1.0, 1.0]:
		tk.kotak(Vector3(74, 16, 0.4), Vector3(0, 8, s * (HZ + 14.0 + (3.0 if s > 0 else 0.0))), Color("10152e"), Basis.IDENTITY, 0.8)
		tk.kotak(Vector3(0.4, 16, 54), Vector3(s * (HX + 15.0), 8, 0), Color("10152e"), Basis.IDENTITY, 0.8)
		nyala.kotak(Vector3(74, 0.18, 0.1), Vector3(0, 6.9, s * (HZ + 13.7)), Color("ffc21a"), Basis.IDENTITY, 1.0)
		nyala.kotak(Vector3(0.1, 0.18, 54), Vector3(s * (HX + 14.7), 6.9, 0), Color("e3262e"), Basis.IDENTITY, 1.0)
	nyala.kotak(Vector3(15, 3.0, 0.2), Vector3(0, 9.1, -(HZ + 13.4)), Color("16337a"), Basis.IDENTITY, 0.6)
	tk.kotak(Vector3(15.6, 3.6, 0.2), Vector3(0, 9.1, -(HZ + 13.6)), Color("3a4478"))
	tulis(parent, "PIALA NASIONAL", Vector3(0, 9.1, -(HZ + 13.2)), 1.5, Color("ffc21a"), Color("e3262e"))
	for s in [-1.0, 1.0]:
		tk.kotak(Vector3(6.0, 4.2, 0.06), Vector3(s * 17.0, 9.3, -(HZ + 13.4)), Color("e3262e") if s < 0 else Color("fffaf0"), Basis.IDENTITY, 0.8)
		tk.kotak(Vector3(6.0, 2.1, 0.08), Vector3(s * 17.0, 8.25, -(HZ + 13.38)), Color("fffaf0") if s < 0 else Color("e3262e"), Basis.IDENTITY, 0.9)
	_warga(parent, orang, q, 13)
	tk.jadi(parent)
	nyala.jadi(parent, true)
	if q > 0:
		_sorot(parent)

## Berkas lampu sorot dari atap: kerucut tembus pandang, tanpa lampu sungguhan.
static func _sorot(parent: Node) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-24.0, -12.0, 12.0, 24.0]:
		var a := Vector3(x, 13.5, -(HZ + 11.0))
		var b := Vector3(x * 0.55, 0.0, -6.0)
		var n := 14
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var e0 := Vector3(cos(a0), 0, sin(a0))
			var e1 := Vector3(cos(a1), 0, sin(a1))
			for it in [[a + e0 * 0.25, 0.16], [a + e1 * 0.25, 0.16], [b + e1 * 3.0, 0.0], [a + e0 * 0.25, 0.16], [b + e1 * 3.0, 0.0], [b + e0 * 3.0, 0.0]]:
				st.set_color(Color(0.85, 0.92, 1.0, it[1]))
				st.add_vertex(it[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# ------------------------------------------------------------------ cahaya
static func _lights(root: Node3D, q: int, venue := "arena") -> void:
	var c := {}
	match venue:
		"gang":   # sore menjelang magrib
			c = {"arah": Vector3(-36, -52, 0), "w": Color("ffd2a1"), "e": 1.5, "isi": Color("a9b6ff"), "ie": 0.4, "amb": Color("b9b2d0"), "ae": 0.6,
				"atas": Color("4b62a8"), "bawah": Color("ffb27a")}
		"gor":
			c = {"arah": Vector3(-66, -24, 0), "w": Color("fff1d6"), "e": 1.0, "isi": Color("bcdcff"), "ie": 0.35, "amb": Color("c5c2c8"), "ae": 0.6,
				"atas": Color("5b4a3a"), "bawah": Color("8b7355")}
		_:
			c = {"arah": Vector3(-60, -30, 0), "w": Color("eef3ff"), "e": 1.25, "isi": Color("9db6ff"), "ie": 0.45, "amb": Color("a2a9d0"), "ae": 0.6,
				"atas": Color("05070f"), "bawah": Color("121a38")}
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = c["arah"]
	sun.light_color = c["w"]
	sun.light_energy = c["e"]
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 42.0
	sun.shadow_blur = 1.2
	sun.shadow_opacity = 0.85
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 140, 0)
	fill.light_energy = c["ie"]
	fill.light_color = c["isi"]
	root.add_child(fill)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = c["atas"]
	sm.sky_horizon_color = c["bawah"]
	sm.ground_horizon_color = c["bawah"]
	sm.ground_bottom_color = (c["bawah"] as Color).darkened(0.5)
	sm.sky_curve = 0.22
	sm.sun_angle_max = 1.0
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = c["amb"]
	env.ambient_light_energy = c["ae"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
