extends RefCounted
## Membangun tempat main: lapangan gang di kampung sore hari, GOR kecamatan, arena nasional malam hari.
## Ukuran lapangan futsal 40 x 20 m, gawang 3 x 2 m. Semua bentuk sederhana digabung ke satu mesh
## berwarna titik (kelas Tukang) supaya satu tempat hanya butuh beberapa panggilan gambar di tablet.

const Daerah = preload("res://scripts/daerah.gd")
const HX := 20.0
const HZ := 10.0
const GOAL_HW := 1.5
const GOAL_H := 2.0
const GOAL_DEPTH := 1.0
const LANTAI := preload("res://shaders/lantai.gdshader")
const PENONTON := preload("res://shaders/penonton.gdshader")
const BANGUNAN := preload("res://shaders/bangunan.gdshader")
const DAUN := preload("res://shaders/daun.gdshader")
const WARNA_BAHAN := preload("res://assets/bahan/warna.png")
const RUPA_BAHAN := preload("res://assets/bahan/rupa.png")
const G_DAUN := preload("res://assets/bahan/daun.png")
const G_PELEPAH := preload("res://assets/bahan/pelepah.png")
const SEMEN_LAPANGAN := preload("res://shaders/semen.gdshader")
const JARING := preload("res://shaders/jaring.gdshader")
const Medan = preload("res://scripts/medan.gd")
const Bayang = preload("res://scripts/bayang.gd")
const Efek = preload("res://scripts/fx.gd")
const T_SEMEN := {"halus_a": preload("res://assets/semen/halus_a.jpg"), "halus_n": preload("res://assets/semen/halus_n.png"),
	"retak": preload("res://assets/semen/retak.png"), "retak_n": preload("res://assets/semen/retak_n.png"), "peta": preload("res://assets/semen/peta.png")}
const LANGIT_SORE := preload("res://assets/bahan/langit_sore.jpg")
const ORANG := preload("res://assets/penonton/warna.png")
const TOPENG := preload("res://assets/penonton/topeng.png")
const PAPAN := preload("res://shaders/papan.gdshader")
const G_PAPAN := preload("res://assets/bahan/papan.png")
const G_SOSMED := preload("res://assets/bahan/sosmed.png")

## Nomor lapis tekstur bahan (tools/bikin_bahan.py).
enum { PLESTER, SEMEN, GENTENG, KAYU, SENG, KAIN, TANAH, BESI }
const FONT := preload("res://assets/font/BowlbyOne-Regular.ttf")

## Komputer: rumah, pohon, tribun, dan penonton ikut membuat bayangan. Di HP terlalu berat, jadi hanya pemain.
static func bayangan_dunia() -> bool:
	return Settings.pc and Settings.bayangan == 2 and not Bayang.perlu()

static func _membayang(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bayangan_dunia() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bayangan_dunia():
		mi.add_to_group("pembayang")

const Markas = preload("res://scripts/markas.gd")
static var markas := {}      # kandang klub sendiri (klubku.gd rupa()); kosong: lapangan gang apa adanya
static var _jaring_mat := [null, null]
static var _jaring_umur := 9.0
static var _cahaya_warga := Color.WHITE
static var _warga_mat: Array[ShaderMaterial] = []      # berdiri, duduk
static var _penonton_mm: Array = []      # semua MultiMesh penonton yang sedang hidup, untuk hemat CPU
static var _hemat_penonton := false      # disetel lancar.gd saat hemat prosesor menyala
static var _daun: Tukang = null
static var _pelepah: Tukang = null
static var _bising: ImageTexture = null

## Pengumpul bentuk: kotak, atap, tabung, segitiga, semuanya jadi satu mesh.
class Tukang:
	var st := SurfaceTool.new()
	var bahan := 0
	var rapi := 0.0      # 1: cat minyak, keramik, plastik; tidak kusam (bangunan.gdshader)

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func segi(a: Vector3, b: Vector3, c: Vector3, d: Vector3, w1: Color, w2 := Color(0, 0, 0, 0)) -> void:
		var n := (c - a).cross(b - a).normalized()
		var k := w2 if w2.a > 0.0 else w1
		for it in [[a, w1], [b, w1], [c, k], [a, w1], [c, k], [d, k]]:
			st.set_normal(n)
			st.set_uv(Vector2(bahan, rapi))
			st.set_color((it[1] as Color).srgb_to_linear())
			st.add_vertex(it[0])

	func tiga(a: Vector3, b: Vector3, c: Vector3, w: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		for v in [a, b, c]:
			st.set_normal(n)
			st.set_uv(Vector2(bahan, rapi))
			st.set_color(w.srgb_to_linear())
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

	## Kotak dengan bahan tertentu; bahan sebelumnya dikembalikan.
	func benda(b: int, uk: Vector3, pos: Vector3, w: Color, putar := Basis.IDENTITY, kaki := 0.72) -> void:
		var lama := bahan
		bahan = b
		kotak(uk, pos, w, putar, kaki)
		bahan = lama

	## Selembar gambar tembus (daun): arah permukaan ditentukan sendiri supaya rimbun terlihat membulat.
	func lembar(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Array, uv: Array, w: Color) -> void:
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n[i])
			st.set_uv(uv[i])
			st.set_color(w)
			st.add_vertex([a, b, c, d][i])

	## Atap pelana, bubungan sejajar sumbu x, genteng bergaris.
	func atap(pos: Vector3, lebar: float, dalam: float, tinggi: float, w: Color) -> void:
		var hx := lebar * 0.5
		var hz := dalam * 0.5
		var baris := 7
		var lama := bahan
		bahan = 2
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
		bahan = 0
		for s in [-1.0, 1.0]:
			var a := pos + Vector3(s * (hx - 0.3), 0, -hz * 0.85)
			var b := pos + Vector3(s * (hx - 0.3), 0, hz * 0.85)
			var c := pos + Vector3(s * (hx - 0.3), tinggi * 0.88, 0)
			if s > 0.0:
				tiga(b, a, c, Color("d9c7a3"))
			else:
				tiga(a, b, c, Color("d9c7a3"))
		bahan = lama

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
		if menyala:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_override = m
		else:
			var m := ShaderMaterial.new()
			m.shader = BANGUNAN
			m.set_shader_parameter("warna_bahan", WARNA_BAHAN)
			m.set_shader_parameter("noda", WARNA_BAHAN)
			m.set_shader_parameter("rupa_bahan", RUPA_BAHAN)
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

static func static_box(parent: Node, size: Vector3, pos: Vector3, bunyi: String) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	sb.collision_layer = 1
	sb.set_meta("bunyi", bunyi)
	if bunyi == "jaring":      # jaring menelan laju bola: yang masuk jatuh di dalam gawang, tidak terpental kembali ke lapangan
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.35
		pm.absorbent = true
		pm.friction = 1.0
		sb.physics_material_override = pm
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
## Lampu sorot berkedip pelan (sekitar dua kali per detik, supaya aman di mata) saat gol.
## Kurangi gerak: lampu tetap menyala diam di tenaga normalnya, kedip yang
## sedang jalan pun dihentikan dan tenaganya dikembalikan.
static func kedip(root: Node3D) -> void:
	for l in root.get_tree().get_nodes_in_group("lampu_sorot"):
		if Settings.kurangi_gerak:
			if l.has_meta("kedip"):
				(l.get_meta("kedip_tween") as Tween).kill()
				l.light_energy = l.get_meta("kedip_awal")
				l.remove_meta("kedip")
				l.remove_meta("kedip_tween")
				l.remove_meta("kedip_awal")
			continue
		if l.has_meta("kedip"):
			continue
		var e: float = l.light_energy
		l.set_meta("kedip", true)
		l.set_meta("kedip_awal", e)
		var tw: Tween = l.create_tween()
		l.set_meta("kedip_tween", tw)
		for x in [0.6, 1.2, 0.6, 1.2, 0.6, 1.0]:
			tw.tween_property(l, "light_energy", e * x, 0.24).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			l.remove_meta("kedip")
			l.remove_meta("kedip_tween")
			l.remove_meta("kedip_awal"))

static func set_riuh(n: float) -> void:
	for wm in _warga_mat:
		wm.set_shader_parameter("riuh", n)

## Hemat prosesor (lancar.gd): penonton yang digambar tinggal 45 persen dan geraknya mati,
## sikap riuh saat gol tetap terlihat. Petugas berompi selalu utuh, jumlahnya cuma belasan.
## Mutu lapangan sederhana (quality 0) juga mematikan gerak, jumlahnya sudah diatur Settings.penonton.
static func set_hemat_penonton(hemat: bool) -> void:
	_hemat_penonton = hemat
	atur_penonton()

## Selama jalan-jalan lapangannya sepi; penonton datang saat laga dimulai.
static func tampil_penonton(ya: bool) -> void:
	for mi in _penonton_mm:
		if is_instance_valid(mi):
			mi.visible = ya

static func atur_penonton() -> void:
	var gerak := 0.0 if _hemat_penonton or Settings.quality == 0 else 1.0
	for wm in _warga_mat:
		wm.set_shader_parameter("gerak", gerak)
	var hidup := []
	for mi in _penonton_mm:
		if is_instance_valid(mi):
			hidup.append(mi)
			_terapkan_penonton(mi)
	_penonton_mm = hidup

static func _terapkan_penonton(mi: MultiMeshInstance3D) -> void:
	var total := int(mi.get_meta("penonton_total", 0))
	var bagian := 1.0 if _hemat_penonton == false or bool(mi.get_meta("petugas", false)) else 0.45
	mi.multimesh.visible_instance_count = int(total * bagian)

## [yang digambar, seluruhnya] penonton yang sedang hidup; untuk tes dan layar fps.
static func jumlah_penonton() -> Array:
	var tampak := 0
	var total := 0
	for mi in _penonton_mm:
		if is_instance_valid(mi):
			total += int(mi.get_meta("penonton_total", 0))
			var v: int = mi.multimesh.visible_instance_count
			tampak += int(mi.get_meta("penonton_total", 0)) if v < 0 else v
	return [tampak, total]

# ------------------------------------------------------------------ bangun
static func build(root: Node3D, light_quality := 1, venue := "arena", jalan := false) -> void:
	var malam := venue == "gang_malam"
	if malam:
		venue = "gang"
	Medan.aktif = venue == "gang"
	Medan.pakai_lapis(false)      # Jelajah menyalakannya sendiri
	Efek.warna_debu = Color(0.80, 0.66, 0.50) if venue == "gang" else Color(0.9, 0.92, 0.96)
	_jaring_mat = [null, null]
	_cahaya_warga = (Color("b39c86") if malam else Color("fbd3a6")) if venue == "gang" else Color("9aa0ac")
	var arena := Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	if venue == "gang":
		_lantai_semen(arena, malam, jalan)
	else:
		_lantai(arena, venue)
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	gcs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcs)
	ground.set_meta("bunyi", "pantul")
	ground.collision_layer = 1
	arena.add_child(ground)
	for s in [-1.0, 1.0]:
		_goal(arena, s, venue == "gang")
	match venue:
		"gang":
			_kampung(arena, light_quality, malam, jalan)
		"gor":
			_gor(arena, light_quality)
		_:
			_arena(arena, light_quality)
	atur_penonton()
	_lights(root, light_quality, venue, malam)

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

## Lantai semen kampung: bagian tengah berpetak satu meter supaya bisa bergelombang, sisanya tanah datar sampai jauh.
## jalan: tanahnya terbelah kali di utara (denah.gd).
static func _lantai_semen(parent: Node, malam: bool, jalan := false) -> void:
	var m := ShaderMaterial.new()
	m.shader = SEMEN_LAPANGAN
	for k in T_SEMEN:
		m.set_shader_parameter(k, T_SEMEN[k])
	m.set_shader_parameter("langit", LANGIT_SORE)
	if malam:
		m.set_shader_parameter("terang_langit", 0.10)
		m.set_shader_parameter("siluet", Color("5a5148"))
		m.set_shader_parameter("genangan", 0.32)
		m.set_shader_parameter("sorot", 1.0)
		m.set_shader_parameter("lampu", PackedVector3Array(lampu_malam().map(func(l: Array) -> Vector3: return l[0])))
	Markas.lantai(m, markas)
	var petak := [[Vector2(48, 28), Vector3.ZERO, 48, 28], [Vector2(1000, 486), Vector3(0, 0, 257), 0, 0], [Vector2(476, 28), Vector3(-262, 0, 0), 0, 0], [Vector2(476, 28), Vector3(262, 0, 0), 0, 0]]
	if jalan and Daerah.aktif != null:      # di luar kampung lantainya hampar.gd
		var k: Rect2 = Daerah.GANG
		petak = [petak[0]]
		for r in [Rect2(k.position.x, 14, k.size.x, k.end.y - 14.0), Rect2(k.position.x, -14, -24.0 - k.position.x, 28), Rect2(24, -14, k.end.x - 24.0, 28),
				Rect2(k.position.x, -56, k.size.x, 42), Rect2(k.position.x, k.position.y, k.size.x, -68.0 - k.position.y)]:
			petak.append([r.size, Vector3(r.get_center().x, 0, r.get_center().y), 0, 0])
	elif jalan:
		petak += [[Vector2(1000, 42), Vector3(0, 0, -35), 0, 0], [Vector2(1000, 432), Vector3(0, 0, -284), 0, 0]]
	else:
		petak.append([Vector2(1000, 486), Vector3(0, 0, -257), 0, 0])
	for it in petak:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = it[0]
		pm.subdivide_width = it[2]
		pm.subdivide_depth = it[3]
		mi.mesh = pm
		mi.position = it[1]
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

static func _lantai(parent: Node, venue: String) -> void:
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(100, 80)
	fl.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = LANTAI
	m.set_shader_parameter("bising", _tekstur_bising())
	m.set_shader_parameter("warna_bahan", WARNA_BAHAN)
	m.set_shader_parameter("noda", WARNA_BAHAN)
	m.set_shader_parameter("rupa_bahan", RUPA_BAHAN)
	m.set_shader_parameter("kasar", 0.12)
	var w := {}
	match venue:
		"gor":
			w = {"dalam": Color("a37343"), "luar": Color("235f5c"), "daerah": Color("a0622f"), "garis": Color("f4f2ea"), "lingkar": Color("a96d3a"), "dasar": Color("a37343"), "aus": 0.0, "kayu": true, "kilap": 0.38}
		_:
			w = {"dalam": Color("1d3c63"), "luar": Color("1f4a36"), "daerah": Color("19365c"), "garis": Color("e6ebf0"), "lingkar": Color("234670"), "dasar": Color("1d3c63"), "aus": 0.0, "kilap": 0.4}
	for k in w:
		m.set_shader_parameter(k, w[k])
	if venue != "gang":
		m.set_shader_parameter("gedung", 1.0)
		m.set_shader_parameter("memantul", Settings.pantulan)
		m.set_shader_parameter("tepi_luar", 3.0)
		m.set_shader_parameter("iklan", G_PAPAN)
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

## Tiang kampung: cat putih mengelupas, karat di bawahnya.
static func _tiang_karat() -> StandardMaterial3D:
	var im := Image.create(32, 128, true, Image.FORMAT_RGB8)
	var f := FastNoiseLite.new()
	f.seed = 5
	f.frequency = 0.07
	f.fractal_octaves = 4
	for y in 128:
		for x in 32:
			var n := f.get_noise_2d(x * 2.0, y) + f.get_noise_2d(x * 5.0, y * 5.0) * 0.4
			var w := Color("e6e1d6") * (0.92 + 0.2 * n)
			if n > 0.10:
				w = Color("8a4a26").lerp(Color("4a2a1c"), clampf((n - 0.1) * 4.0, 0.0, 1.0))
			im.set_pixel(x, y, w)
	im.generate_mipmaps()
	var m := mat(Color.WHITE, 0.75)
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.uv1_scale = Vector3(1, 1, 1)
	return m

static func _goal(parent: Node, s: float, tua := false) -> void:
	var post_m := _tiang_mat() if not tua else _tiang_karat()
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
		static_box(parent, Vector3(0.1, GOAL_H + 0.1, 0.1), Vector3(gx, GOAL_H * 0.5, z), "tiang")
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
	static_box(parent, Vector3(0.1, 0.1, GOAL_HW * 2 + 0.2), Vector3(gx, GOAL_H + 0.02, 0), "tiang")
	# jaring: rangka belakang miring, benang mengendur di antaranya
	var jr := ShaderMaterial.new()
	jr.shader = JARING
	jr.set_shader_parameter("warna", Color("3c7a52") if tua else Color("e8ebee"))
	jr.set_shader_parameter("robek", 1.0 if tua else 0.0)
	_jaring_mat[0 if s < 0.0 else 1] = jr
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gh := GOAL_H + 0.02
	var a0 := Vector3(gx, gh, -GOAL_HW - 0.03)
	var a1 := Vector3(gx, gh, GOAL_HW + 0.03)
	var b0 := Vector3(s * (HX + 0.72), gh - 0.02, -GOAL_HW - 0.03)
	var b1 := Vector3(s * (HX + 0.72), gh - 0.02, GOAL_HW + 0.03)
	var c0 := Vector3(s * (HX + GOAL_DEPTH), 0.02, -GOAL_HW - 0.03)
	var c1 := Vector3(s * (HX + GOAL_DEPTH), 0.02, GOAL_HW + 0.03)
	var d0 := Vector3(gx, 0.02, -GOAL_HW - 0.03)
	var d1 := Vector3(gx, 0.02, GOAL_HW + 0.03)
	_lembar_jaring(st, b0, b1, c1, c0, 14, 10)
	_lembar_jaring(st, a0, a1, b1, b0, 12, 4)
	_lembar_jaring(st, a0, b0, c0, d0, 4, 8)
	_lembar_jaring(st, a1, b1, c1, d1, 4, 8)
	st.generate_normals()
	var jm := MeshInstance3D.new()
	jm.mesh = st.commit()
	jm.material_override = jr
	jm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(jm)
	for it in [[a0, b0], [a1, b1], [b0, c0], [b1, c1], [b0, b1], [c0, c1], [d0, c0], [d1, c1]]:
		var ba: Vector3 = it[0]
		var bb: Vector3 = it[1]
		var pp := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.022
		pc.bottom_radius = 0.022
		pc.height = ba.distance_to(bb)
		pc.radial_segments = 8
		pc.rings = 0
		pp.mesh = pc
		pp.material_override = post_m if tua else mat(Color("c9ced4"), 0.45)
		pp.transform = Transform3D(Basis(Quaternion(Vector3.UP, (bb - ba).normalized())), (ba + bb) * 0.5)
		parent.add_child(pp)
	if tua:      # las-lasan kasar di sambungan
		for w in [a0, a1, b0, b1]:
			var wl := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.062
			sm.height = 0.11
			sm.radial_segments = 7
			sm.rings = 4
			wl.mesh = sm
			wl.material_override = mat(Color("4b2f22"), 0.9)
			wl.position = w
			parent.add_child(wl)
	for z in [-GOAL_HW, GOAL_HW]:
		static_box(parent, Vector3(GOAL_DEPTH, GOAL_H, 0.1), Vector3(s * (HX + GOAL_DEPTH * 0.5 + 0.05), GOAL_H * 0.5, z + signf(z) * 0.05), "jaring")
	static_box(parent, Vector3(0.2, GOAL_H, GOAL_HW * 2 + 0.2), Vector3(s * (HX + GOAL_DEPTH + 0.1), GOAL_H * 0.5, 0), "jaring")
	static_box(parent, Vector3(GOAL_DEPTH, 0.1, GOAL_HW * 2 + 0.2), Vector3(s * (HX + GOAL_DEPTH * 0.5), GOAL_H + 0.05, 0), "jaring")

## Selembar jaring berpetak dari empat sudut. COLOR.r = kebebasan bergerak: nol di tepi, penuh di tengah.
static func _lembar_jaring(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nx: int, ny: int) -> void:
	var L := Vector2(a.distance_to(b), a.distance_to(d))
	var kendur := (b - a).cross(d - a).normalized()
	var titik := func(i: int, j: int) -> void:
		var u := float(i) / nx
		var v := float(j) / ny
		var bebas := pow(16.0 * u * (1.0 - u) * v * (1.0 - v), 0.6)
		st.set_uv(Vector2(u * L.x, v * L.y))
		st.set_color(Color(bebas, 0, 0))
		st.add_vertex(a.lerp(b, u).lerp(d.lerp(c, u), v) + Vector3(0, -0.05 * bebas, 0) + kendur * 0.0)
	for j in ny:
		for i in nx:
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				titik.call(i + q[0], j + q[1])

## Bola mengenai jaring: menggembung searah bola lalu bergoyang sampai reda.
static func kena_jaring(pos: Vector3, laju: Vector3) -> void:
	var m: ShaderMaterial = _jaring_mat[0 if pos.x < 0.0 else 1]
	if m == null:
		return
	m.set_shader_parameter("pusat", pos)
	m.set_shader_parameter("dorong", (laju * 0.028).limit_length(0.5))
	_jaring_umur = 0.0

static func langkah_jaring(dt: float) -> void:
	if _jaring_umur > 3.0:
		return
	_jaring_umur += dt
	for m in _jaring_mat:
		if m != null:
			m.set_shader_parameter("umur", _jaring_umur)

# ------------------------------------------------------------------ warga
## Warna jersey tuan rumah: hampir separuh warga datang memakai warna tim kamu.
static var warna_rumah := Color("c8102e")
const BAJU := [Color("8f2b2c"), Color("c9a24a"), Color("35597f"), Color("3f6b4a"), Color("d9d3c6"), Color("9c5a34"), Color("6b4a72"), Color("4b8078"), Color("3b3f45"), Color("b98a8f"), Color("20242c"), Color("a9a59b")]

## tempat: daftar [posisi, arah hadap y]. Kursi yang kosong diacak supaya tidak seperti cetakan.
## rompi: petugas lapangan, semua memakai warna itu. anak: berapa bagian yang anak-anak (gambar mereka tiga kolom terakhir, tools/foto_warga.gd).
static func _warga(parent: Node, tempat: Array, q: int, benih := 5, duduk := false, rompi := [], anak := 0.07) -> void:
	if _warga_mat.is_empty():
		for i in 2:
			var wm := ShaderMaterial.new()
			wm.shader = PENONTON
			wm.set_shader_parameter("orang", ORANG)
			wm.set_shader_parameter("topeng", TOPENG)
			wm.set_shader_parameter("duduk", float(i))
			_warga_mat.append(wm)
	for wm in _warga_mat:
		wm.set_shader_parameter("cahaya", _cahaya_warga)
		wm.set_shader_parameter("gedung", 0.0 if Medan.aktif else 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = benih
	var isi := []
	for t in tempat:
		if not rompi.is_empty() or rng.randf() < [0.5, 0.75, 0.93][Settings.penonton]:
			isi.append(t)
	if rompi.is_empty():
		# diacak urutannya: saat hemat CPU yang digambar hanya sebagian awal daftar,
		# jadi penipisannya merata di seluruh tribun, bukan satu sisi kosong
		for i in range(isi.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tukar = isi[i]
			isi[i] = isi[j]
			isi[j] = tukar
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [[-1, 1], [1, 1], [1, 0], [-1, 1], [1, 0], [-1, 0]]:
		st.set_uv(Vector2(v[0] * 0.5 + 0.5, 1.0 - v[1]))
		st.add_vertex(Vector3(v[0] * 0.575, v[1] * 2.3 - 0.07, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = isi.size()
	for i in isi.size():
		var bocah := rompi.is_empty() and rng.randf() < anak
		var s := rng.randf_range(0.93, 1.05)
		var siapa := (float(rng.randi_range(13, 15) if bocah else rng.randi_range(0, 12)) + 0.5) / 16.0
		var p: Vector3 = isi[i][0] + Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.05, 0.05))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), p))
		var baju: Color = BAJU[rng.randi_range(0, BAJU.size() - 1)].lerp(Color("c9c9c9"), rng.randf_range(0.0, 0.25))
		if not rompi.is_empty():
			baju = rompi[i % rompi.size()]
		elif rng.randf() < (0.16 if Medan.aktif else 0.28):
			baju = warna_rumah.lerp(Color("4a464a"), rng.randf_range(0.0, 0.3))
		mm.set_instance_color(i, baju.srgb_to_linear())
		mm.set_instance_custom_data(i, Color(siapa, 0.0 if not rompi.is_empty() else rng.randf(), rng.randf_range(0.7, 1.0), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _warga_mat[int(duduk)]
	mi.set_meta("penonton_total", isi.size())
	mi.set_meta("petugas", not rompi.is_empty())
	_penonton_mm.append(mi)
	_terapkan_penonton(mi)
	_membayang(mi)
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
const UMBUL := [Color("c8323a"), Color("f2ecdf"), Color("e0ac34"), Color("3c8a53"), Color("3a74a8"), Color("c96a35")]

static func _umbul(tk: Tukang, a: Vector3, b: Vector3, turun: float, n := 26, merah_putih := false) -> void:
	var lama := tk.bahan
	tk.bahan = KAIN
	var pts := tk.tali(a, b, turun, Color("3a3348"), 0.012, n)
	for i in n:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		var w: Color = UMBUL[i % 2] if merah_putih else UMBUL[i % UMBUL.size()]
		tk.tiga(p, q, (p + q) * 0.5 + Vector3(0, -0.48, 0.05), w)
	tk.bahan = lama

static func _rumah(tk: Tukang, x: float, z: float, w: float, h: float, dalam: float, hadap: float, tembok: Color, genteng: Color, kusen: Color, nyala: Tukang = null) -> void:
	tk.kotak(Vector3(w, h, dalam), Vector3(x, h * 0.5, z), tembok)
	tk.kotak(Vector3(w + 0.04, 0.5, dalam + 0.04), Vector3(x, 0.25, z), tembok.darkened(0.45))
	tk.atap(Vector3(x, h - 0.08, z), w + 0.9, dalam + 1.3, 1.5, genteng)
	var f := z + hadap * (dalam * 0.5 + 0.03)
	tk.benda(KAYU, Vector3(1.0, 2.05, 0.08), Vector3(x - w * 0.12, 1.02, f), kusen)
	tk.benda(KAYU, Vector3(0.78, 1.85, 0.12), Vector3(x - w * 0.12, 0.95, f), kusen.darkened(0.35))
	for dx in [-0.36, 0.24]:
		tk.benda(KAYU, Vector3(1.15, 1.05, 0.08), Vector3(x + w * dx, 1.55, f), kusen)
		if nyala != null and fposmod(x * 1.7 + dx * 5.0, 3.0) < 2.2:      # malam: orang rumahnya masih bangun, tirainya diterangi dari dalam
			for k in [-1.0, 1.0]:
				nyala.kotak(Vector3(0.42, 0.85, 0.12), Vector3(x + w * dx + k * 0.26, 1.55, f), Color("e8a95a") if k * dx > 0.0 else Color("f2c078"), Basis.IDENTITY, 0.8)
				tk.benda(KAYU, Vector3(0.42, 0.035, 0.14), Vector3(x + w * dx + k * 0.26, 1.62, f), kusen)
			continue
		tk.benda(BESI, Vector3(0.42, 0.85, 0.12), Vector3(x + w * dx - 0.26, 1.55, f), Color("3a4650") if fposmod(x, 2.0) < 1.2 else Color("e8c98a"))
		tk.benda(BESI, Vector3(0.42, 0.85, 0.12), Vector3(x + w * dx + 0.26, 1.55, f), Color("333e48") if fposmod(x, 2.0) < 1.2 else Color("dcb878"))
	# teras: atap seng kecil dan dua tiang
	var seng := Color("7f8fa0")
	tk.benda(SENG, Vector3(w * 0.9, 0.06, 1.3), Vector3(x, 2.5, f + hadap * 0.55), seng, Basis(Vector3.RIGHT, hadap * 0.2))
	for s in [-1.0, 1.0]:
		tk.benda(KAYU, Vector3(0.1, 2.4, 0.1), Vector3(x + s * w * 0.42, 1.2, f + hadap * 1.05), Color("e9e1cf"))

static func _kelapa(tk: Tukang, p: Vector3, tinggi: float, condong: float) -> void:
	var prev := p
	for i in 6:
		var t := float(i + 1) / 6.0
		var q := p + Vector3(condong * t * t, tinggi * t, 0)
		tk.tabung(prev, q, 0.17 - 0.012 * i, 0.16 - 0.012 * i, Color("8a7355"), 6)
		prev = q
	for i in 15:
		var a := TAU * i / 15.0 + condong + 0.3 * sin(i * 2.4)
		var naik := 0.75 + 0.75 * sin(i * 1.9)
		var d := Vector3(cos(a), 0, sin(a))
		var sisi := Vector3(-d.z, 0, d.x)
		var p0 := prev
		for j in 5:
			var t1 := float(j + 1) / 5.0
			var p1 := prev + d * 3.0 * t1 + Vector3(0, naik * t1 - 2.2 * t1 * t1, 0)
			var w := Color(0.85, 0.9, 0.8, t1) if i % 2 == 0 else Color(0.65, 0.72, 0.62, t1)
			var u0 := float(j) / 5.0
			var u1 := float(j + 1) / 5.0
			var jt := Vector3(0, -0.34, 0)
			for k in [-1.0, 1.0]:
				var nn: Vector3 = (Vector3.UP + sisi * k * 0.7).normalized()
				_pelepah.lembar(p0, p0 + sisi * k * 0.62 + jt, p1 + sisi * k * 0.62 + jt, p1, [nn, nn, nn, nn],
					[Vector2(u0, 0.5), Vector2(u0, 0.5 + 0.5 * k), Vector2(u1, 0.5 + 0.5 * k), Vector2(u1, 0.5)], w)
			p0 = p1
	for i in 4:
		tk.bola(prev + Vector3(cos(i * 1.6) * 0.2, -0.25, sin(i * 1.6) * 0.2), Vector3.ONE * 0.16, Color("7a9a3a"), 5, 4)

static func _pohon(tk: Tukang, p: Vector3, r: float) -> void:
	tk.bahan = TANAH
	tk.tabung(p, p + Vector3(0.1, 2.4, 0) * r, 0.24 * r, 0.17 * r, Color("6e5a48"), 8)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.x * 31.0 + p.z * 7.0)
	var pusat := p + Vector3(0.1, 4.0, 0) * r
	for i in 5:
		var a := TAU * i / 5.0
		tk.tabung(p + Vector3(0.1, 2.3, 0) * r, pusat + Vector3(cos(a) * 1.1, 0.1 * i - 0.3, sin(a) * 1.0) * r, 0.1 * r, 0.03 * r, Color("6e5a48"), 5)
	tk.bahan = PLESTER
	for i in 110:
		var arah := Vector3(rng.randfn(), rng.randfn() * 0.8 + 0.15, rng.randfn()).normalized()
		var jauh := rng.randf_range(0.55, 1.0)
		var c := pusat + arah * Vector3(1.95, 1.45, 1.8) * r * jauh
		var b := Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU)
		var h := rng.randf_range(0.5, 0.8) * r
		# bagian dalam dan bawah lebih gelap
		var g := clampf(0.42 + 0.42 * jauh + 0.3 * arah.y, 0.3, 1.1)
		var n := []
		var v := []
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var o: Vector3 = b * Vector3(q.x, q.y, 0) * h
			v.append(c + o)
			n.append((arah * 1.4 * r + o * 0.8 + Vector3(0, 0.3, 0)).normalized())
		_daun.lembar(v[0], v[1], v[2], v[3], n, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], Color(g, g, g * 0.95, 1.0))

static func _jadi_daun(parent: Node, tk: Tukang, gambar: Texture2D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = tk.st.commit()
	var m := ShaderMaterial.new()
	m.shader = DAUN
	m.set_shader_parameter("gambar", gambar)
	mi.material_override = m
	_membayang(mi)
	parent.add_child(mi)

## Motor bebek: roda, sayap, jok, lampu, dan setang. putar memutar arah parkirnya.
static func _motor(tk: Tukang, p: Vector3, w: Color, putar := 0.0) -> void:
	var b := Basis(Vector3.UP, putar)
	var t := Transform3D(b, p)
	var hitam := Color("17171b")
	var krom := Color("a7abb0")
	tk.bahan = BESI
	for dx in [-0.62, 0.62]:
		tk.tabung(t * Vector3(dx, 0.29, -0.045), t * Vector3(dx, 0.29, 0.045), 0.29, 0.29, hitam, 14)
		for s in [-0.05, 0.05]:
			var c := t * Vector3(dx, 0.29, s)
			var n := b * Vector3(0, 0, signf(s))
			for i in 14:
				var a0 := TAU * i / 14.0
				var a1 := TAU * (i + 1) / 14.0
				var e0 := b * Vector3(cos(a0), sin(a0), 0)
				var e1 := b * Vector3(cos(a1), sin(a1), 0)
				tk.segi(c + e0 * 0.21, c + e1 * 0.21, c + e1 * 0.29, c + e0 * 0.29, hitam)
				tk.tiga(c + n * 0.01, c + e0 * 0.08 + n * 0.01, c + e1 * 0.08 + n * 0.01, krom)
				if i % 2 == 0:
					tk.segi(c + e0 * 0.07, c + e1 * 0.05, c + e1 * 0.215, c + e0 * 0.215, krom.darkened(0.3))
	tk.benda(BESI, Vector3(0.36, 0.26, 0.2), t * Vector3(0.02, 0.36, 0), Color("55585e"), b)                      # mesin
	tk.tabung(t * Vector3(0.05, 0.24, 0.13), t * Vector3(-0.72, 0.34, 0.15), 0.035, 0.055, krom, 7)               # knalpot
	tk.benda(BESI, Vector3(0.80, 0.17, 0.20), t * Vector3(-0.36, 0.62, 0), w, b * Basis(Vector3.BACK, 0.14))      # sayap belakang
	tk.benda(BESI, Vector3(0.30, 0.10, 0.16), t * Vector3(-0.78, 0.66, 0), w.darkened(0.3), b * Basis(Vector3.BACK, 0.35))
	tk.benda(BESI, Vector3(0.09, 0.09, 0.14), t * Vector3(-0.80, 0.74, 0), Color("b3141c"), b)
	tk.benda(KAIN, Vector3(0.74, 0.09, 0.25), t * Vector3(-0.30, 0.77, 0), hitam, b * Basis(Vector3.BACK, 0.08))  # jok
	tk.benda(BESI, Vector3(0.46, 0.14, 0.14), t * Vector3(0.22, 0.55, 0), w.darkened(0.1), b * Basis(Vector3.BACK, 0.5))
	tk.benda(BESI, Vector3(0.07, 0.62, 0.40), t * Vector3(0.46, 0.60, 0), w, b * Basis(Vector3.BACK, 0.34))       # sayap depan
	tk.tabung(t * Vector3(0.62, 0.29, 0.07), t * Vector3(0.42, 0.98, 0.04), 0.024, 0.024, krom, 5)
	tk.tabung(t * Vector3(0.62, 0.29, -0.07), t * Vector3(0.42, 0.98, -0.04), 0.024, 0.024, krom, 5)
	tk.benda(BESI, Vector3(0.40, 0.05, 0.13), t * Vector3(0.62, 0.61, 0), w, b * Basis(Vector3.BACK, -0.1))       # slebor
	tk.benda(BESI, Vector3(0.20, 0.17, 0.24), t * Vector3(0.45, 0.98, 0), w, b)
	tk.benda(BESI, Vector3(0.04, 0.11, 0.17), t * Vector3(0.565, 0.98, 0), Color("f2ead2"), b)
	tk.tabung(t * Vector3(0.36, 1.05, -0.33), t * Vector3(0.36, 1.05, 0.33), 0.018, 0.018, hitam, 5)
	for s in [-1.0, 1.0]:
		tk.tabung(t * Vector3(0.36, 1.05, 0.22 * s), t * Vector3(0.34, 1.26, 0.29 * s), 0.009, 0.009, hitam, 3)
		tk.benda(BESI, Vector3(0.02, 0.07, 0.11), t * Vector3(0.34, 1.28, 0.30 * s), hitam, b)
	tk.bahan = PLESTER

## Pohon pisang: daun lebar melengkung, tulang daun terang, ujung sobek.
static func _pisang(tk: Tukang, p: Vector3, tinggi: float, benih: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = benih
	tk.bahan = KAYU
	tk.tabung(p, p + Vector3(0, tinggi, 0), 0.15, 0.09, Color("7d8a4a"), 8)
	tk.bahan = KAIN
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a), 0, sin(a))
		var sisi := Vector3(-d.z, 0, d.x)
		var panjang := rng.randf_range(1.7, 2.5)
		var naik := rng.randf_range(0.7, 1.7)
		var turun := rng.randf_range(1.2, 2.4)
		var w := Color("5f8a34").lerp(Color("86a544"), rng.randf()).lerp(Color("a08a3c"), 0.5 if i == 4 else 0.0)
		var prev := p + Vector3(0, tinggi - 0.1, 0)
		var lp := 0.04
		for j in 8:
			var t := (j + 1) / 8.0
			var q := p + Vector3(0, tinggi - 0.1, 0) + d * panjang * t + Vector3(0, naik * t - turun * t * t, 0)
			var l := 0.34 * pow(sin(PI * clampf(t * 0.93 + 0.05, 0.0, 1.0)), 0.55) * (1.0 - 0.25 * float(j % 3 == 2))
			for k in [-1.0, 1.0]:
				var j0 := Vector3(0, -0.10 * lp / 0.34, 0)
				var j1 := Vector3(0, -0.10 * l / 0.34, 0)
				var ww := w.darkened(0.10 if k > 0.0 else 0.0).darkened(0.12 * float(j % 2))
				tk.segi(prev, prev + sisi * k * lp + j0, q + sisi * k * l + j1, q, ww)
			tk.tabung(prev + Vector3(0, 0.012, 0), q + Vector3(0, 0.012, 0), 0.018, 0.014, Color("c4cc7c"), 3)
			prev = q
			lp = l
	tk.bahan = PLESTER

## Pagar bambu sebatang-sebatang, dari a ke b.
static func _pagar_bambu(tk: Tukang, a: Vector3, b: Vector3, benih := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = benih
	tk.bahan = KAYU
	var L := a.distance_to(b)
	var n := int(L / 0.17)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var tiang := i % 11 == 0
		var h := 1.12 if tiang else rng.randf_range(0.86, 1.0)
		var r := 0.05 if tiang else 0.026
		tk.tabung(p, p + Vector3(rng.randf_range(-0.03, 0.03), h, rng.randf_range(-0.02, 0.02)), r, r * 0.92, Color("c2a05c").lerp(Color("94784a"), rng.randf()), 5)
	var u := (b - a).normalized().cross(Vector3.UP) * 0.05
	for y in [0.32, 0.74]:
		tk.tabung(a + Vector3(0, y, 0) + u, b + Vector3(0, y, 0) + u, 0.03, 0.028, Color("b08f50"), 5)
	tk.bahan = PLESTER

## Pos ronda: panggung kayu beratap genteng berbentuk limas, tempat bapak-bapak berjaga malam.
static func _pos_ronda(parent: Node, tk: Tukang, nyala: Tukang, p: Vector3) -> void:
	var kayu := Color("7a5334")
	var r := 1.75
	tk.benda(KAYU, Vector3(r * 2.0, 0.12, r * 2.0), p + Vector3(0, 0.55, 0), Color("9a7048"))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var t := p + Vector3(x * (r - 0.1), 0, z * (r - 0.1))
			tk.benda(SEMEN, Vector3(0.34, 0.4, 0.34), t + Vector3(0, 0.2, 0), Color("a8a296"))
			tk.benda(KAYU, Vector3(0.16, 2.5, 0.16), t + Vector3(0, 1.6, 0), kayu)
			for u in [Vector3(-x, 0, 0), Vector3(0, 0, -z)]:
				tk.tabung(t + Vector3(0, 2.2, 0), t + u * 0.6 + Vector3(0, 2.75, 0), 0.04, 0.04, kayu, 4)
	# pagar panggung di tiga sisi
	for sisi in [[Vector3(-1, 0, -1), Vector3(1, 0, -1)], [Vector3(-1, 0, -1), Vector3(-1, 0, 1)], [Vector3(1, 0, -1), Vector3(1, 0, 1)]]:
		var a: Vector3 = p + sisi[0] * (r - 0.1)
		var b: Vector3 = p + sisi[1] * (r - 0.1)
		for y in [0.95, 1.35]:
			tk.tabung(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.04, 0.04, kayu, 4)
		for i in range(1, 9):
			var q := a.lerp(b, i / 9.0)
			tk.tabung(q + Vector3(0, 0.6, 0), q + Vector3(0, 1.35, 0), 0.025, 0.025, kayu, 4)
	for z in [-1.0, 1.0]:
		tk.benda(KAYU, Vector3(r * 2.1, 0.14, 0.12), p + Vector3(0, 2.8, z * (r - 0.1)), kayu)
	tk.bahan = GENTENG
	var e := r + 0.75
	var y0 := 2.72
	var puncak := p + Vector3(0, 4.25, 0)
	var sudut := [Vector3(-e, y0, e), Vector3(e, y0, e), Vector3(e, y0, -e), Vector3(-e, y0, -e)]
	for i in 4:
		var a: Vector3 = p + sudut[i]
		var b: Vector3 = p + sudut[(i + 1) % 4]
		tk.tiga(b, a, puncak, Color("a9552f"))
		tk.tabung(a, puncak, 0.07, 0.07, Color("8c4326"), 5)
	tk.bola(puncak + Vector3(0, 0.1, 0), Vector3.ONE * 0.16, Color("8c4326"), 8, 6)
	tk.bahan = PLESTER
	tk.benda(KAYU, Vector3(1.9, 0.42, 0.06), p + Vector3(0, 2.52, r + 0.02), Color("e4d3a8"))
	tulis(parent, "POS RONDA", p + Vector3(0, 2.52, r + 0.07), 0.24, Color("3a2415"))
	# kentongan dan lampu
	tk.tabung(p + Vector3(r - 0.4, 1.7, r - 0.1), p + Vector3(r - 0.4, 2.25, r - 0.1), 0.08, 0.08, Color("5a3a22"), 7)
	nyala.bola(p + Vector3(0, 2.55, 0), Vector3.ONE * 0.08, Color("ffe2a0"), 8, 6)

static func _bangku_plastik(tk: Tukang, p: Vector3, w: Color) -> void:
	tk.benda(BESI, Vector3(0.32, 0.05, 0.32), p + Vector3(0, 0.44, 0), w)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			tk.tabung(p + Vector3(x * 0.17, 0, z * 0.17), p + Vector3(x * 0.13, 0.43, z * 0.13), 0.028, 0.03, w.darkened(0.12), 4)

static func _jemuran(tk: Tukang, a: Vector3, L: float, benih: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = benih
	const KAINAN := [Color("8e4a3c"), Color("d8d2c4"), Color("c9793a"), Color("5b7391"), Color("e6e2da"), Color("4d5a70"), Color("b06a6a")]
	for x in [0.0, L]:
		tk.benda(KAYU, Vector3(0.08, 2.0, 0.08), a + Vector3(x, 1.0, 0), Color("8a6a45"))
	var n := int(L / 0.62)
	var pj := tk.tali(a + Vector3(0, 1.95, 0), a + Vector3(L, 1.95, 0), 0.16, Color("d7d2c6"), 0.01, n)
	tk.bahan = KAIN
	for i in range(1, n):
		var w: Color = KAINAN[rng.randi_range(0, 6)]
		var h := rng.randf_range(0.5, 0.85)
		var l := rng.randf_range(0.19, 0.27)
		var p: Vector3 = pj[i]
		var z := rng.randf_range(-0.05, 0.08)
		tk.segi(p + Vector3(l, -h, z), p + Vector3(-l, -h, z * 0.5), p + Vector3(-l, 0, 0), p + Vector3(l, 0, 0), w.darkened(0.15), w)
		if i % 2 == 0:      # kaus: dua lengan
			for s in [-1.0, 1.0]:
				tk.tiga(p + Vector3(s * l, 0, 0), p + Vector3(s * (l + 0.13), -0.2, 0.02), p + Vector3(s * l, -0.24, 0), w)
	tk.bahan = PLESTER

static func _warung(tk: Tukang, nyala: Tukang, x: float, z: float) -> void:
	tk.benda(KAYU, Vector3(4.2, 2.5, 2.2), Vector3(x, 1.25, z), Color("1c7ed6"))
	nyala.kotak(Vector3(3.6, 1.15, 0.1), Vector3(x, 1.62, z + 1.08), Color("ffd98a"), Basis.IDENTITY, 0.9)
	tk.benda(KAYU, Vector3(3.9, 0.12, 0.7), Vector3(x, 1.0, z + 1.3), Color("b5763f"))
	var isi := [Color("e3262e"), Color("ffc21a"), Color("1fa84a"), Color("e8590c"), Color("ae3ec9"), Color("fffaf0")]
	for i in 15:
		tk.benda(BESI, Vector3(0.15, 0.42 + 0.1 * (i % 3), 0.05), Vector3(x - 1.65 + i * 0.235, 1.9 - 0.05 * (i % 3), z + 1.18), isi[i % 6])
	for i in 7:
		tk.tabung(Vector3(x - 1.5 + i * 0.5, 1.06, z + 1.3), Vector3(x - 1.5 + i * 0.5, 1.36, z + 1.3), 0.11, 0.11, isi[(i * 2 + 1) % 6], 7)
	# terpal bergaris
	tk.bahan = KAIN
	for i in 9:
		var x0 := x - 2.4 + i * 4.8 / 9.0
		var x1 := x0 + 4.8 / 9.0
		var w := Color("e3262e") if i % 2 == 0 else Color("fffaf0")
		tk.segi(Vector3(x0, 2.1, z + 2.5), Vector3(x1, 2.1, z + 2.5), Vector3(x1, 2.75, z + 0.9), Vector3(x0, 2.75, z + 0.9), w)
		tk.tiga(Vector3(x0, 2.1, z + 2.5), Vector3((x0 + x1) * 0.5, 1.82, z + 2.5), Vector3(x1, 2.1, z + 2.5), w)
	tk.bahan = PLESTER
	for s in [-1.0, 1.0]:
		tk.benda(KAYU, Vector3(0.07, 2.1, 0.07), Vector3(x + s * 2.3, 1.05, z + 2.45), Color("8a7355"))
	tk.benda(KAYU, Vector3(3.0, 0.08, 0.35), Vector3(x, 0.48, z + 2.1), Color("8a5a34"))
	for s in [-1.2, 1.2]:
		tk.benda(KAYU, Vector3(0.08, 0.46, 0.3), Vector3(x + s, 0.23, z + 2.1), Color("6b4226"))

## jalan: Jelajah Kampung membuka gang di pojok kiri lapangan (kampung.gd), jadi rumah ketiga dan pagarnya bergeser.
static func _kampung(parent: Node, q: int, malam := false, jalan := false) -> void:
	var tk := Tukang.new()
	var nyala := Tukang.new()
	_daun = Tukang.new()
	_pelepah = Tukang.new()
	var sisi := Node3D.new()
	sisi.name = "SisiDekat"
	parent.add_child(sisi)
	sisi.add_to_group("sisi_dekat")
	var tk2 := Tukang.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# rumah: tembok kapur yang kusam, genteng tanah liat
	var tembok := [Color("d9cba6"), Color("a9bfae"), Color("d8c7b0"), Color("b9c0bd"), Color("e0d8c4"), Color("c9b08c")]
	var genteng := [Color("a9552f"), Color("98492b"), Color("b2603a"), Color("8a4730")]
	var kusen := [Color("6a4426"), Color("7a4f2c"), Color("4c5a4a"), Color("5d3b22")]
	for s in [-1.0, 1.0]:
		var t: Tukang = tk if s < 0.0 else tk2
		for it in [[-27.0, 7.6, 0], [-17.5, 7.2, 1], [-6.5, 6.2, 2], [18.2, 7.4, 3], [27.5, 7.6, 4]]:
			var k: int = it[2]
			_rumah(t, it[0] * -s, s * (HZ + 11.5 + 0.7 * (k % 2)), it[1], 3.0 + 0.2 * (k % 3), 5.4, -s, tembok[(k + (2 if s > 0.0 else 0)) % 6], genteng[k % 4], kusen[k % 4], nyala if malam and s < 0.0 else null)
		var x := -40.0      # deret belakang: hanya atap yang mengintip; di Jelajah kampungnya sungguhan (desa.gd)
		while x < 40.0 and not jalan:
			var w := rng.randf_range(7.0, 10.0)
			var z: float = s * (HZ + 20.0 + rng.randf_range(0.0, 3.0))
			t.kotak(Vector3(w - 0.8, 3.4, 5.6), Vector3(x + w * 0.5, 1.7, z), (tembok[rng.randi_range(0, 5)] as Color).darkened(0.12))
			t.atap(Vector3(x + w * 0.5, 3.4, z), w + 0.3, 7.2, 2.1, (genteng[rng.randi_range(0, 3)] as Color).darkened(0.08))
			x += w
		# rumah di belakang gawang
		for k in 3:
			var z := 13.2 if jalan and k == 2 else -10.0 + k * 9.5
			tk.kotak(Vector3(5.4, 3.1, 7.0), Vector3(s * (HX + 13.0), 1.55, z), tembok[(k * 2 + (1 if s > 0 else 0)) % 6])
			tk.kotak(Vector3(5.5, 0.5, 7.1), Vector3(s * (HX + 13.0), 0.25, z), Color("6d6455"))
			tk.atap(Vector3(s * (HX + 13.0), 3.05, z), 6.6, 8.6, 1.9, genteng[k % 4])
			tk.benda(SENG, Vector3(1.9, 0.06, 6.6), Vector3(s * (HX + 9.6), 2.5, z), Color("8f979c"), Basis(Vector3.BACK, s * 0.2))
			for dz in [-3.0, 3.0]:
				tk.benda(KAYU, Vector3(0.1, 2.35, 0.1), Vector3(s * (HX + 8.8), 1.17, z + dz), Color("7a5a3a"))
			tk.benda(KAYU, Vector3(0.1, 2.0, 0.95), Vector3(s * (HX + 10.26), 1.0, z - 1.6), kusen[k])
			tk.benda(KAYU, Vector3(0.1, 1.1, 1.5), Vector3(s * (HX + 10.26), 1.5, z + 1.3), kusen[k])
			for dz in [-0.35, 0.35]:
				(nyala if k == 1 else tk).kotak(Vector3(0.12, 0.9, 0.55), Vector3(s * (HX + 10.24), 1.5, z + 1.3 + dz), Color("ffd48a") if k == 1 else Color("39444a"), Basis.IDENTITY, 1.0)
	_pos_ronda(parent, tk, nyala, Vector3(-1.6, 0, -(HZ + 6.0)))
	_warung(tk, nyala, 9.6, -(HZ + 9.2))
	tk.benda(KAIN, Vector3(4.6, 1.0, 0.04), Vector3(9.6, 3.35, -(HZ + 6.6)), Color("f1ece0"), Basis.IDENTITY, 0.94)
	tk.benda(KAIN, Vector3(4.6, 0.16, 0.05), Vector3(9.6, 2.87, -(HZ + 6.6)), Color("c23a2c"), Basis.IDENTITY, 1.0)
	var judul: Array = ["TURNAMEN FUTSAL", "ANTAR RT"] if markas.is_empty() else ["KANDANG", String(markas["nama"]).to_upper()]
	for i in 2:
		tulis(parent, judul[i], Vector3(9.6, 3.58 - 0.4 * i, -(HZ + 6.56)), minf(0.36, 4.3 / maxf(String(judul[i]).length() * 0.6, 1.0)), Color("9e2a20") if i == 0 else Color("1f3f6e"))
	for k in [-1.0, 1.0]:
		tk.tabung(Vector3(9.6 + k * 2.35, 0, -(HZ + 6.6)), Vector3(9.6 + k * 2.35, 3.95, -(HZ + 6.6)), 0.045, 0.04, Color("b08f50"), 6)
	# spanduk sosial media pembuat, diikat di pagar bambu dan di kawat belakang gawang
	_sosmed(parent, Transform3D(Basis.IDENTITY, Vector3(-7.6, 0.98, -(HZ + 2.38))), 4.6)
	_sosmed(parent, Transform3D(Basis.IDENTITY, Vector3(17.0, 0.98, -(HZ + 2.38))), 4.6)
	for s in [-1.0, 1.0]:
		_sosmed(parent, Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * (HX + 3.68), 2.86, 0)), 5.4)
	# motor warga diparkir serong
	for i in 3:
		_motor(tk, Vector3(3.6 + i * 1.05, 0, -(HZ + 5.4)), [Color("a81f24"), Color("202226"), Color("bfc3c6")][i], 1.05)
	var tribun := int(markas.get("tribun", 0))
	if tribun == 0:
		_motor(tk, Vector3(-21.5, 0, -(HZ + 6.2)), Color("2c5a94"), 0.4)
	_motor(tk, Vector3(HX + 6.6, 0, 11.0 if jalan else 7.6), Color("a81f24"), 1.9)
	# jemuran
	if tribun < 2:
		_jemuran(tk, Vector3(-11.4, 0, -(HZ + 7.2)), 5.6, 3)
		_jemuran(tk, Vector3(14.6, 0, -(HZ + 7.4)), 6.4, 8)
	# pagar bambu, putus-putus seperti di kampung sungguhan
	for it in [[-22.0, -13.2], [-10.6, -4.6], [12.4, 21.6]]:
		_pagar_bambu(tk, Vector3(it[0], 0, -(HZ + 2.5)), Vector3(it[1], 0, -(HZ + 2.5)), int(it[0]))
	for s in [-1.0, 1.0]:
		_pagar_bambu(tk, Vector3(s * (HX + 4.4), 0, -11.4), Vector3(s * (HX + 4.4), 0, -3.4), 7)
		if jalan:
			_pagar_bambu(tk, Vector3(s * (HX + 4.4), 0, -3.4), Vector3(s * (HX + 4.4), 0, 5.0), 11)
			_pagar_bambu(tk, Vector3(s * (HX + 4.4), 0, 9.0), Vector3(s * (HX + 4.4), 0, 12.4), 9)
		else:
			_pagar_bambu(tk, Vector3(s * (HX + 4.4), 0, 3.4), Vector3(s * (HX + 4.4), 0, 11.4), 9)
		# kawat harmonika berkarat penahan bola, diikat ke tiang bambu
		for z in [-6.0, -3.0, 0.0, 3.0, 6.0]:
			var kaki := Vector3(s * (HX + 3.8), 0, z)
			tk.tabung(kaki, kaki + Vector3(0, 3.6, 0), 0.05, 0.045, Color("b08f50"), 6)
			for y in [0.5, 1.6, 2.7, 3.4]:
				tk.tabung(kaki + Vector3(0, y, 0), kaki + Vector3(0, y + 0.05, 0), 0.058, 0.058, Color("4a4540"), 6)
		_kawat(parent, Vector3(s * (HX + 3.75), 3.45, -6.0), Vector3(s * (HX + 3.75), 3.45, 6.0), 3.35)
	_pagar_bambu(tk2, Vector3(-21, 0, HZ + 2.6), Vector3(21, 0, HZ + 2.6), 4)
	# tiang listrik, kabel, dan sebaris umbul-umbul
	var pucuk := []
	for x in [-24.0, -9.0, 12.0, 27.0]:
		var p := Vector3(x, 0, -(HZ + 7.9))
		tk.tabung(p, p + Vector3(0, 7.2, 0), 0.13, 0.09, Color("8b8378"), 7)
		tk.benda(KAYU, Vector3(1.5, 0.1, 0.1), p + Vector3(0, 6.8, 0), Color("5f5143"))
		pucuk.append(p)
	for i in 3:
		var a: Vector3 = pucuk[i]
		var b: Vector3 = pucuk[i + 1]
		for dx in [-0.6, 0.0, 0.6]:
			tk.tali(a + Vector3(dx, 6.85, 0), b + Vector3(dx, 6.85, 0), 0.8, Color("26222f"), 0.013, 10)
		_umbul(tk, a + Vector3(0, 5.2, 0.1), b + Vector3(0, 5.2, 0.1), 0.9, 26, true)
	tk.tabung(Vector3(-13.0, 0, -(HZ + 3.6)), Vector3(-13.0, 6.0, -(HZ + 3.6)), 0.05, 0.035, Color("e4e2dc"), 6)
	_bendera(tk, Transform3D(Basis.IDENTITY, Vector3(-12.3, 5.4, -(HZ + 3.65))), 1.4, 0.95)
	# kabel semrawut: gulungan di tiang dan sambungan ke rumah-rumah
	for i in pucuk.size():
		var a: Vector3 = pucuk[i]
		for k in 5:
			var ke := a + Vector3(-7.0 + k * 3.4 + rng.randf_range(-0.8, 0.8), 3.4 + 0.3 * (k % 2), -4.0 - (k % 3))
			tk.tali(a + Vector3(0, 6.0 + 0.12 * k, 0), ke, 0.5 + 0.2 * k, Color("1f1d22"), 0.011, 8)
		for k in 3:
			var c := a + Vector3(0.22, 5.6 - 0.16 * k, 0.05)
			for n in 10:
				var t0 := TAU * n / 10.0
				var t1 := TAU * (n + 1) / 10.0
				tk.tabung(c + Vector3(cos(t0), sin(t0), 0) * 0.2, c + Vector3(cos(t1), sin(t1), 0) * 0.2, 0.012, 0.012, Color("1f1d22"), 3)
		tk.benda(BESI, Vector3(0.36, 0.5, 0.22), a + Vector3(0, 4.6, 0.16), Color("8d9294"))
	# tandon air oranye di menara besi
	for it in [Vector3(-14.6, 0, -(HZ + 14.8)), Vector3(23.6, 0, -(HZ + 15.6))]:
		for x in [-0.55, 0.55]:
			for z in [-0.55, 0.55]:
				tk.tabung(it + Vector3(x, 0, z), it + Vector3(x, 5.0, z), 0.05, 0.05, Color("6f5a4a"), 4)
		tk.benda(BESI, Vector3(1.4, 0.08, 1.4), it + Vector3(0, 5.0, 0), Color("6f5a4a"))
		tk.tabung(it + Vector3(0, 5.04, 0), it + Vector3(0, 6.5, 0), 0.62, 0.62, Color("d9701e"), 14)
		for y in [5.3, 5.7, 6.1]:
			tk.tabung(it + Vector3(0, y, 0), it + Vector3(0, y + 0.06, 0), 0.65, 0.65, Color("c4611a"), 14)
		tk.tabung(it + Vector3(0, 6.5, 0), it + Vector3(0, 6.72, 0), 0.62, 0.22, Color("d9701e"), 14)
	# pohon
	for it in [[-30.0, -17.5 if jalan else -20.5, 8.2, 1.0], [22.8, -21.5, 9.4, -0.8], [34.0, -15.0, 8.6, -1.0], [-35.0, 2.0, 8.6, 0.9]]:
		_kelapa(tk, Vector3(it[0], 0, it[1]), it[2], it[3])
	for i in 0 if jalan else 13:      # rimbun di kejauhan menutup kaki langit
		_pohon(tk, Vector3(-54.0 + i * 9.0 + rng.randf_range(-2.0, 2.0), 0, -40.0 - 3.0 * (i % 3)), 1.7 + 0.3 * (i % 3))
	for it in [[-22.4, -15.8, 1.05], [23.4, -15.0, 1.0], [2.6, -20.5, 1.25], [-13.0, -21.5, 1.2], [-26.5, 12.0, 1.1], [27.0, 13.0, 1.0]]:
		if jalan and (it[1] < -20.0 or it[0] == 27.0):      # di situ sekarang ada gang
			continue
		_pohon(tk, Vector3(it[0], 0, it[1]), it[2])
	for it in [[-5.6, -17.0, 2.5], [-11.8, -18.2, 2.9], [14.0, -18.4, 2.7], [20.8, -13.4, 2.2], [-24.6, -12.6, 2.4], [25.4, -9.4, 2.3], [-25.6, -4.6, 2.6], [25.8, 4.2, 2.5]]:
		_pisang(tk, Vector3(it[0], 0, it[1]), it[2], int(it[0] * 7.0))
	# warga: bergerombol di balik pagar, di pos ronda, di depan warung, dan anak-anak di bangku plastik
	var berdiri := []
	var duduk := []
	var bangku := []
	var kursi := Markas.bangun(parent, tk, load("res://scripts/field.gd"), markas) if not markas.is_empty() else []
	for it in [[-21.6, -13.4, 0.62], [-10.4, -4.8, 0.66], [12.6, 21.4, 0.6]]:
		if tribun > 0 and absf(it[0]) > 11.0:
			continue
		berdiri.append_array(_barisan(it[0], it[1], 0.0, -(HZ + 3.1), it[2]))
		if q > 0:
			berdiri.append_array(_barisan(it[0] + 0.4, it[1] - 0.4, 0.0, -(HZ + 3.9), it[2] * 1.3))
	for x in [-3.9, 2.0, 7.0, 8.0, 11.6]:
		berdiri.append([Vector3(x, 0, -(HZ + 4.4)), 0.0])
	for x in [-2.7, -1.9, -0.9, -0.2]:
		duduk.append([Vector3(x, 0.17, -(HZ + 4.3)), 0.0])
	for i in 6:
		var p := Vector3(-3.6 + i * 1.05, 0, -(HZ + 2.7))
		_bangku_plastik(tk, p, [Color("b8322c"), Color("2c8a78"), Color("2f62a8")][i % 3])
		bangku.append([p + Vector3(0, 0.0, 0.1), 0.0])
	for s in [-1.0, 1.0]:
		berdiri.append_array(_barisan_sisi(-11.0, -3.8, 0.0, s * (HX + 5.0), 0.8))
		berdiri.append_array(_barisan_sisi(9.4 if jalan else 3.8, 11.0, 0.0, s * (HX + 5.0), 0.8))
	_jadi_daun(parent, _daun, G_DAUN)
	_jadi_daun(parent, _pelepah, G_PELEPAH)
	if malam:
		_tiang_sorot(parent, tk, nyala, q, int(markas.get("lampu", 0)) > 0)
	else:
		_berkas_sore(parent, q)
	_warga(parent, berdiri, q, 5, false, [], 0.16)
	_warga(parent, duduk, 1, 8, true)
	_warga(parent, bangku, 1, 9, true, [], 0.8)
	if not kursi.is_empty():      # tribun terisi menurut banyaknya karcis yang laku
		for i in range(kursi.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tukar = kursi[i]
			kursi[i] = kursi[j]
			kursi[j] = tukar
		_warga(parent, kursi.slice(0, ceili(kursi.size() * float(markas.get("isi", 1.0)))), 1, 12, true)
	_warga(sisi, _barisan(-20.5, 20.5, 0.0, HZ + 3.3, 0.8), q, 6, false, [], 0.16)
	_membayang(tk.jadi(parent))
	_membayang(tk2.jadi(sisi))
	nyala.jadi(parent, true)

# ------------------------------------------------------------------ gedung
## Titik-titik segi delapan yang mengelilingi lapangan, sejauh d dari tribun terdepan. Ruas 0 seberang kamera, 2 kanan, 4 dekat
## kamera, 6 kiri; yang ganjil sudutnya.
static func _cincin(d: float, y: float) -> Array:
	var x := HX + 4.4 + d
	var z := HZ + 4.0 + d
	var c := 5.0 + d * 0.586
	return [Vector3(-x + c, y, -z), Vector3(x - c, y, -z), Vector3(x, y, -z + c), Vector3(x, y, z - c),
		Vector3(x - c, y, z), Vector3(-x + c, y, z), Vector3(-x, y, z - c), Vector3(-x, y, -z + c)]

## Dinding menghadap lapangan di sepanjang satu ruas, dari y0 ke y1.
static func _dinding(tk: Tukang, ruas: int, d: float, y0: float, y1: float, w: Color, w2 := Color(0, 0, 0, 0)) -> void:
	var a := _cincin(d, y0)
	var b := _cincin(d, y1)
	var n := (ruas + 1) % 8
	tk.segi(a[n], a[ruas], b[ruas], b[n], w, w2)

static func _lantai_ruas(tk: Tukang, ruas: int, d0: float, d1: float, y: float, w: Color) -> void:
	var a := _cincin(d0, y)
	var b := _cincin(d1, y)
	var n := (ruas + 1) % 8
	tk.segi(a[n], a[ruas], b[ruas], b[n], w)

## Titik di dinding ruas itu: t meter dari tengah ruas, beserta putarannya.
static func _di_ruas(ruas: int, d: float, y: float, t: float) -> Transform3D:
	var c := _cincin(d, y)
	var a: Vector3 = c[ruas]
	var b: Vector3 = c[(ruas + 1) % 8]
	var u := (b - a).normalized()
	return Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), (a + b) * 0.5 + u * t)

## Satu tingkat tribun di satu ruas: undakan, tangga, dan tempat duduknya.
static func _tingkat(tk: Tukang, ruas: int, d0: float, y0: float, baris: int, naik: float, orang: Array) -> void:
	const DALAM := 0.8
	for r in baris:
		var y := y0 + r * naik
		var d := d0 + r * DALAM
		if r > 0:
			_dinding(tk, ruas, d, y - naik, y, Color("4a515c"), Color("6d7580"))
		_lantai_ruas(tk, ruas, d, d + DALAM, y, Color("7b828d"))
		var c := _cincin(d + 0.45, y)
		var a: Vector3 = c[ruas]
		var b: Vector3 = c[(ruas + 1) % 8]
		var L := a.distance_to(b)
		var u := (b - a) / L
		var t := 0.35
		while t < L - 0.3:
			var m := absf(t - L * 0.5)
			var lorong := absf(fposmod(m, 9.0) - 4.5) < 0.62
			if lorong:
				if m > 1.0:
					var k := a + u * t
					tk.kotak(Vector3(0.62, 0.05, 0.62), k + Vector3(0, 0.05, 0), Color("a9afb8"), Basis(u, Vector3.UP, u.cross(Vector3.UP)), 1.0)
			else:
				orang.append([a + u * t, 0.0])
			t += 0.6

static func _pagar(tk: Tukang, ruas: int, d: float, y: float) -> void:
	var c := _cincin(d, y)
	var a: Vector3 = c[ruas]
	var b: Vector3 = c[(ruas + 1) % 8]
	for h in [0.45, 0.9]:
		tk.tabung(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.028, 0.028, Color("b9c0ca"), 4)
	var n := int(a.distance_to(b) / 2.0)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		tk.tabung(p, p + Vector3(0, 0.9, 0), 0.028, 0.028, Color("b9c0ca"), 4)

static func _bendera(tk: Tukang, t: Transform3D, w: float, h: float) -> void:
	for i in 8:
		# kain bergelombang: tiap lajur sedikit maju mundur
		var x0 := -w * 0.5 + w * i / 8.0
		var x1 := x0 + w / 8.0
		var z0 := 0.08 + 0.05 * sin(i * 1.7)
		var z1 := 0.08 + 0.05 * sin((i + 1) * 1.7)
		for k in 2:
			var y0 := h * (0.0 if k == 0 else -0.5)
			var g := 0.86 + 0.14 * cos(i * 1.7)
			var c := (Color("d01f2e") if k == 0 else Color("f1efec")) * g
			c.a = 1.0
			tk.segi(t * Vector3(x1, y0, z1), t * Vector3(x0, y0, z0), t * Vector3(x0, y0 + h * 0.5, z0), t * Vector3(x1, y0 + h * 0.5, z1), c)

static func _spanduk(parent: Node, tk: Tukang, t: Transform3D, teks: String, h: float, dasar: Color, huruf: Color) -> void:
	var w := teks.length() * h * 0.46 + 0.6
	tk.kotak(Vector3(w, h, 0.05), t * Vector3(0, 0, 0.09), dasar, t.basis, 0.92)
	var l := tulis(parent, teks, t * Vector3(0, 0, 0.14), h * 0.52, huruf)
	l.basis = t.basis

## Spanduk kain TikTok, Instagram, YouTube: @haqstudioid. Dicetak bolak-balik: dari belakang pun tulisannya tidak terbalik.
static func _sosmed(parent: Node, t: Transform3D, w: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, w * 200.0 / 1024.0)
	var st := SurfaceTool.new()
	st.append_from(q, 0, Transform3D.IDENTITY)
	st.append_from(q, 0, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = G_SOSMED
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# sedikit menyala sendiri supaya tetap terbaca saat sisi ini kena bayangan atau malam
	m.emission_enabled = true
	m.emission_texture = G_SOSMED
	m.emission_energy_multiplier = 0.22
	mi.material_override = m
	mi.transform = t
	parent.add_child(mi)

## Papan iklan LED di empat sisi. Dari sisi dekat kamera yang terlihat hanya punggungnya yang hitam.
static func _papan(parent: Node, tk: Tukang) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zz := HZ + 2.2
	var xx := HX + 3.2
	for it in [[Vector3(-22, 0, -zz), Vector3(22, 0, -zz), 0.0], [Vector3(xx, 0, -11.4), Vector3(xx, 0, 11.4), 2.0 / 6.0], [Vector3(22, 0, zz), Vector3(-22, 0, zz), 1.0 / 6.0], [Vector3(-xx, 0, 11.4), Vector3(-xx, 0, -11.4), 2.0 / 6.0]]:
		var a: Vector3 = it[0]
		var b: Vector3 = it[1]
		var u1: float = it[2] + a.distance_to(b) / 29.4
		var naik := Vector3(0, 0.98, 0)
		var kaki := Vector3(0, 0.06, 0)
		for v in [[b + kaki, u1, 1.0], [a + kaki, it[2], 1.0], [a + naik, it[2], 0.0], [b + kaki, u1, 1.0], [a + naik, it[2], 0.0], [b + naik, u1, 0.0]]:
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0])
		var u := (b - a).normalized()
		var luar := u.cross(Vector3.UP) * -1.0
		var bs := Basis(u, Vector3.UP, u.cross(Vector3.UP))
		var n := int(a.distance_to(b) / 2.44)
		for i in n:
			var c := a.lerp(b, (i + 0.5) / n)
			tk.kotak(Vector3(2.38, 0.98, 0.1), c + luar * 0.07 + Vector3(0, 0.52, 0), Color("15181e"), bs, 0.8)
			for s in [-0.8, 0.8]:
				tk.kotak(Vector3(0.06, 0.7, 0.06), c + u * s + luar * 0.32 + Vector3(0, 0.32, 0), Color("2a2f38"), bs * Basis(Vector3.RIGHT, -0.55), 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = PAPAN
	m.set_shader_parameter("gambar", G_PAPAN)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Mangkuk tribun. Sisi dekat kamera ada di simpul sendiri ("SisiDekat"): disembunyikan saat kamera berada di sana.
static func _mangkuk(parent: Node, q: int, besar: bool) -> void:
	var tk := Tukang.new()
	var nyala := Tukang.new()
	_papan(parent, tk)
	var sisi := Node3D.new()
	sisi.name = "SisiDekat"
	parent.add_child(sisi)
	sisi.add_to_group("sisi_dekat")
	var tk2 := Tukang.new()
	var nyala2 := Tukang.new()
	var orang := []
	var orang2 := []
	var bawah := 9 if besar else 7
	var y1 := 1.25 + bawah * 0.42      # lantai jalan keliling
	var d1 := bawah * 0.8
	var y2 := y1 + 2.5
	var atas := 9
	var d3 := d1 + 1.4 + atas * 0.8
	var puncak := y2 + 0.6 + atas * 0.56
	for r in 8:
		var dekat: bool = r in [3, 4, 5]
		var t := tk2 if dekat else tk
		var ny := nyala2 if dekat else nyala
		var o := orang2 if dekat else orang
		t.bahan = SEMEN
		_dinding(t, r, 0.0, 0.0, 1.25, Color("2b3442"), Color("3c4859"))
		_tingkat(t, r, 0.0, 1.25, bawah, 0.42, o)
		_lantai_ruas(t, r, d1, d1 + 1.4, y1, Color("6d7580"))
		_dinding(t, r, d1 + 1.4, y1, y2, Color("39414d"), Color("565f6d"))
		t.bahan = BESI
		_pagar(t, r, 0.05, 1.25)
		var L: float = (_cincin(d1, 0)[r] as Vector3).distance_to(_cincin(d1, 0)[(r + 1) % 8])
		if besar:
			# tepi tingkat atas menjorok, lalu undakannya
			t.bahan = PLESTER
			_dinding(t, r, d1 + 0.7, y2, y2 + 0.75, Color("8b93a0"), Color("a9b1bd"))
			_lantai_ruas(t, r, d1 + 0.7, d1 + 1.4, y2, Color("30353e"))
			t.bahan = SEMEN
			_tingkat(t, r, d1 + 0.9, y2 + 0.45, atas, 0.56, o)
			t.bahan = BESI
			_pagar(t, r, d1 + 0.75, y2 + 0.4)
			t.bahan = PLESTER
			_dinding(t, r, d3, puncak - 0.5, 16.5, Color("2c323c"), Color("1d222a"))
			var garis := _cincin(d3 - 0.1, puncak + 2.2)
			ny.tabung(garis[r], garis[(r + 1) % 8], 0.05, 0.05, Color("dbe8ff"), 3)
		else:
			t.bahan = PLESTER
			_dinding(t, r, d1 + 1.4, y2, 11.5, Color("cfc8b8"), Color("a49d8e"))
			for i in int(L / 4.2):
				var p := _di_ruas(r, d1 + 1.35, y2 + 2.6, (i - (int(L / 4.2) - 1) * 0.5) * 4.2)
				ny.kotak(Vector3(3.0, 1.5, 0.06), p.origin, Color("8fa6bd"), p.basis, 0.62)
				t.kotak(Vector3(0.08, 1.5, 0.1), p.origin, Color("6c7682"), p.basis, 1.0)
		# pintu keluar dan bendera di dinding jalan keliling
		for i in range(-3, 4):
			var x := i * 9.0 + 4.5 * (1.0 if i < 0 else -1.0)
			if i == 0 or absf(x) > L * 0.5 - 1.2:
				continue
			var p := _di_ruas(r, d1 + 1.38, y1 + 1.0, x)
			t.kotak(Vector3(1.7, 2.0, 0.05), p.origin, Color("0d1016"), p.basis, 1.0)
			ny.kotak(Vector3(0.7, 0.2, 0.04), p * Vector3(0, 1.18, 0.05), Color("37d982"), p.basis, 1.0)
		t.bahan = KAIN
		var n := 3 if L > 25.0 else (2 if L > 12.0 else 1)
		for i in n:
			var x := (i - (n - 1) * 0.5) * L / n
			_bendera(t, _di_ruas(r, 0.0, 0.62, x + 1.5), 2.6, 1.05)
			if besar:
				_bendera(t, _di_ruas(r, d1 + 0.68, y2 + 0.1, x - 2.2), 3.0, 1.2)
	# spanduk pendukung
	var sp := [[0, -9.0, "AYO KAMPUNG"], [0, 9.5, "BILHAQTECH"], [2, 3.0, "GARUDA RT"], [6, -3.0, "PANTANG PULANG"], [0, 0.5, "SATU BOLA"]]
	for i in sp.size():
		tk.bahan = KAIN
		var putih := i % 2 == 1
		_spanduk(parent, tk, _di_ruas(sp[i][0], d1 + 0.66 if besar else 0.0, y2 + 0.2 if besar else 0.62, sp[i][1] + 3.2), sp[i][2], 0.95, Color("eeeae4") if putih else Color("b51a28"), Color("b51a28") if putih else Color("f6f2ec"))
	# atap: dek gelap, rangka baja, dan deretan lampu (letaknya sama dengan yang dipantulkan lantai)
	var ya := 16.5 if besar else 11.5
	tk.bahan = SENG
	tk.segi(Vector3(-46, ya, -36), Vector3(46, ya, -36), Vector3(46, ya, 36), Vector3(-46, ya, 36), Color("2a2f37") if besar else Color("5a5650"))
	tk.bahan = BESI
	var baja := Color("596270") if besar else Color("8c4a38")
	for i in range(-5, 6):
		var x := i * 8.0
		for y in [ya - 0.25, ya - 1.7]:
			tk.kotak(Vector3(0.16, 0.16, 64), Vector3(x, y, 0), baja, Basis.IDENTITY, 0.9)
		for k in range(-7, 7):
			var z := k * 4.4
			tk.tabung(Vector3(x, ya - 1.7, z), Vector3(x, ya - 0.25, z + 2.2), 0.045, 0.045, baja, 3)
			tk.tabung(Vector3(x, ya - 0.25, z + 2.2), Vector3(x, ya - 1.7, z + 4.4), 0.045, 0.045, baja, 3)
	for i in range(-4, 4):
		for k in range(-3, 3):
			nyala.kotak(Vector3(2.4, 0.1, 0.7), Vector3(i * 8.0 + 4.0, ya - 1.75, k * 7.0 + 3.5), Color("f4f9ff"), Basis.IDENTITY, 1.0)
			tk.kotak(Vector3(2.7, 0.16, 0.95), Vector3(i * 8.0 + 4.0, ya - 1.62, k * 7.0 + 3.5), Color("20252d"), Basis.IDENTITY, 1.0)
	_warga(parent, orang, q, 13, true)
	_warga(sisi, orang2, q, 14, true)
	var brg = preload("res://scripts/barang.gd").new()
	brg.akar = parent
	brg.pinggir_gedung(HX, HZ)
	brg.jadi()
	# petugas berompi di antara papan iklan dan tribun
	var petugas := []
	for x in [-19.0, -11.5, -3.0, 4.5, 12.0, 20.0]:
		petugas.append([Vector3(x, 0, -(HZ + 3.2)), 0.0])
	for z in [-7.0, 6.0]:
		petugas.append([Vector3(HX + 3.9, 0, z), 0.0])
		petugas.append([Vector3(-HX - 3.9, 0, z), 0.0])
	_warga(parent, petugas, 1, 3, false, [Color("ff6a13"), Color("c6e81c"), Color("20304f")])
	for it in [[parent, tk, nyala], [sisi, tk2, nyala2]]:
		var mi: MeshInstance3D = it[1].jadi(it[0])
		mi.material_override.set_shader_parameter("dalam_gedung", 1.0)
		it[2].jadi(it[0], true)

static func _gor(parent: Node, q: int) -> void:
	_mangkuk(parent, q, false)
	_spanduk(parent, Tukang.new(), Transform3D(Basis.IDENTITY, Vector3(0, 7.9, -(HZ + 10.9))), "GOR KECAMATAN", 1.2, Color.WHITE, Color("b51a28"))

static func _arena(parent: Node, q: int) -> void:
	_mangkuk(parent, q, true)

# ------------------------------------------------------------------ cahaya
## Kawat harmonika dari a ke b, turun setinggi h.
static func _kawat(parent: Node, a: Vector3, b: Vector3, h: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lembar_jaring(st, a, b, b - Vector3(0, h, 0), a - Vector3(0, h, 0), 6, 3)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = JARING
	m.set_shader_parameter("warna", Color("6f5746"))
	m.set_shader_parameter("mata", 0.075)
	m.set_shader_parameter("tebal", 0.0022)
	m.set_shader_parameter("silang", true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _bahan_berkas(w: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/berkas.gdshader")
	m.set_shader_parameter("warna", w)
	return m

## Berkas matahari sore yang menerobos pohon pisang dan sela atap: lembar tembus pandang searah cahaya.
static func _berkas_sore(parent: Node, q: int) -> void:
	if q < 1:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arah := Basis.from_euler(Vector3(deg_to_rad(ARAH_SORE.x), deg_to_rad(ARAH_SORE.y), 0)) * Vector3.FORWARD
	for it in [[-9.0, 6.4, -17.0, 1.5], [-6.4, 6.0, -17.6, 0.8], [2.4, 7.6, -18.8, 1.8], [14.8, 6.0, -17.8, 1.1], [18.0, 6.6, -16.0, 1.6], [24.5, 7.0, -14.0, 2.0], [-19.0, 6.6, -16.0, 1.4]]:
		var a := Vector3(it[0], it[1], it[2])
		var b: Vector3 = a + arah * (a.y / -arah.y)
		var l := Vector3(0, 0, 0.0) + arah.cross(Vector3(0.2, 0.3, 1.0)).normalized() * float(it[3])
		for v in [[a - l, 0, 0], [a + l, 1, 0], [b + l * 1.35, 1, 1], [a - l, 0, 0], [b + l * 1.35, 1, 1], [b - l * 1.35, 0, 1]]:
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _bahan_berkas(Color(1.0, 0.72, 0.42) * 0.17)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Letak lampu sorot malam dan titik yang disinarinya: [lampu, titik], tiang belakang dulu.
static func lampu_malam() -> Array:
	var out := []
	for z in [-1.0, 1.0]:
		for x in [-1.0, 1.0]:
			out.append([Vector3(x * (HX - 3.5), 7.8, z * (HZ + 2.0 + (1.2 if z > 0.0 else 0.0))), Vector3(x * 6.5, 0.0, -z * 1.5)])
	return out

## Turnamen malam: empat tiang bambu dengan dua lampu sorot, kerucut cahaya berdebu, dan silau lembut di lampunya.
static func _tiang_sorot(parent: Node, tk: Tukang, nyala: Tukang, q: int, besi := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var p := Vector3(x * (HX - 3.5), 0, z * (HZ + 2.0 + (1.2 if z > 0.0 else 0.0)))
			var atas := p + Vector3(0, 7.6, 0)
			if not besi:      # yang besi sudah didirikan markas.gd
				tk.tabung(p, atas + Vector3(0, 0.4, 0), 0.075, 0.055, Color("b08f50"), 7)
				for y in [1.6, 3.4, 5.2]:
					tk.tabung(p + Vector3(0, y, 0), p + Vector3(0, y + 0.05, 0), 0.085, 0.085, Color("7d6238"), 7)
				tk.benda(KAYU, Vector3(1.7, 0.09, 0.09), atas, Color("8a6a45"))
			var bidik := Vector3(x * 6.5, 0.0, -z * 1.5)
			for dx in [-0.55, 0.55]:
				var l := atas + Vector3(dx, 0.2, -z * 0.12)
				var b := Basis.looking_at(bidik - l, Vector3.UP)
				if not besi:
					tk.benda(BESI, Vector3(0.46, 0.34, 0.16), l, Color("3a3d42"), b)
				nyala.kotak(Vector3(0.40, 0.28, 0.02), l + b * Vector3(0, 0, -0.095), Color(1.0, 0.95, 0.84), b, 1.0)
			var s := SpotLight3D.new()
			s.light_color = Color("ffe6c2")         # kira-kira 4700 K
			s.light_energy = 12.5 if z < 0.0 else 7.0      # tiang belakang lebih kuat: tepi badan menyala dan bayangannya jatuh ke arah kamera
			s.add_to_group("lampu_sorot")
			s.spot_range = 34.0
			s.spot_angle = 58.0
			s.spot_attenuation = 0.75
			s.spot_angle_attenuation = 0.7
			s.shadow_enabled = false      # empat bayangannya digambar bayang.gd: lebih tajam daripada peta bayangan lampu selebar ini, dan jauh lebih ringan
			s.position = atas + Vector3(0, 0.2, 0)
			s.basis = Basis.looking_at(bidik - s.position, Vector3.UP)
			parent.add_child(s)
			# kerucut debu
			var d := (bidik - s.position).normalized()
			var u := d.cross(Vector3.UP).normalized()
			var w := d.cross(u)
			for i in 12:
				var a0 := TAU * i / 12.0
				var a1 := TAU * (i + 1) / 12.0
				var e0 := u * cos(a0) + w * sin(a0)
				var e1 := u * cos(a1) + w * sin(a1)
				var j := s.position
				var k := s.position + d * 9.0
				for v in [[j + e0 * 0.35, 0.5, 0.0, e0], [j + e1 * 0.35, 0.5, 0.0, e1], [k + e1 * 4.2, 0.5, 1.0, e1], [j + e0 * 0.35, 0.5, 0.0, e0], [k + e1 * 4.2, 0.5, 1.0, e1], [k + e0 * 4.2, 0.5, 1.0, e0]]:
					st.set_uv(Vector2(v[1], v[2]))
					st.set_normal(v[3])
					st.set_color(Color(1, 0, 0))
					st.add_vertex(v[0])
			var silau := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(3.4, 3.4)
			silau.mesh = qm
			var sm := _bahan_berkas(Color(1.0, 0.88, 0.68) * 0.75)
			sm.set_shader_parameter("silau", true)
			silau.material_override = sm
			silau.position = atas + Vector3(0, 0.2, -z * 0.35)
			silau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(silau)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _bahan_berkas(Color(1.0, 0.9, 0.72) * 0.085)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# lampu pijar pos ronda dan warung
	for it in [[Vector3(-1.6, 2.5, -(HZ + 6.0)), 5.5, 2.4], [Vector3(9.6, 2.3, -(HZ + 7.4)), 7.0, 3.0], [Vector3(-17.0, 2.4, -(HZ + 7.6)), 6.0, 1.8], [Vector3(18.4, 2.4, -(HZ + 7.6)), 6.0, 1.8]]:
		var o := OmniLight3D.new()
		o.position = it[0]
		o.omni_range = it[1]
		o.light_energy = it[2]
		o.light_color = Color("ffb066")          # kira-kira 2700 K
		parent.add_child(o)
		nyala.bola(it[0] + Vector3(0, 0.1, 0), Vector3.ONE * 0.09, Color("ffe0a4"), 8, 6)

const ARAH_SORE := Vector3(-27, 72, 0)
static func _lights(root: Node3D, q: int, venue := "arena", malam := false) -> void:
	var c := {}
	match venue:
		"gang":   # sore menjelang magrib
			c = {"arah": ARAH_SORE, "w": Color("ffd0a0"), "e": 2.5, "isi": Color("ffc9a0"), "ie": 0.30, "amb": Color("b0bada"), "ae": 0.58,
				"atas": Color("4b62a8"), "bawah": Color("ffb27a")}
			if malam:
				c = {"arah": Vector3(-52, -30, 0), "w": Color("8fa6da"), "e": 0.30, "isi": Color("5a6ea8"), "ie": 0.16, "amb": Color("5a6a98"), "ae": 0.9,
					"atas": Color("04060d"), "bawah": Color("131a2c")}
		"gor":
			c = {"arah": Vector3(-56, -34, 0), "w": Color("fff1dc"), "e": 1.75, "isi": Color("d6e4ff"), "ie": 0.8, "amb": Color("b4bccb"), "ae": 0.42,
				"atas": Color("5b4a3a"), "bawah": Color("8b7355")}
		_:
			c = {"arah": Vector3(-56, -34, 0), "w": Color("f8faff"), "e": 1.85, "isi": Color("cfe0ff"), "ie": 0.95, "amb": Color("aebbd6"), "ae": 0.42,
				"atas": Color("05070f"), "bawah": Color("121a38")}
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = c["arah"]
	sun.light_color = c["w"]
	sun.light_energy = c["e"]
	if venue != "gang":
		sun.add_to_group("lampu_sorot")
	sun.shadow_enabled = not malam and Settings.bayangan == 2 and not Bayang.perlu()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 64.0 if bayangan_dunia() else 42.0
	sun.shadow_bias = 0.03               # bawaannya 0.1: bayangan baru mulai setengah meter dari sepatu, pemain dan bola tampak melayang
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_pancake_size = 0.0
	sun.shadow_blur = 1.0 if venue == "gang" else 1.3
	sun.shadow_opacity = 0.94
	if venue != "gang":      # banyak lampu atap: bayangan lembut dan tidak pekat, dan kilap lantainya menyebar, bukan satu silau putih
		sun.light_specular = 0.12
		sun.shadow_opacity = 0.6
		sun.shadow_blur = 2.2
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 140, 0) if venue != "gang" or malam else Vector3(34, -40, 0)      # sore: pantulan hangat dari semen ke dinding
	fill.light_energy = c["ie"]
	fill.light_color = c["isi"]
	if venue != "gang":
		fill.rotation_degrees = Vector3(-38, 148, 0)      # lampu seberang: menyinari dari belakang, jadi tepi badan terpisah dari latar
	fill.light_specular = 0.0      # pengisi tidak boleh memutihkan lantai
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
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var sore := venue == "gang" and not malam
	if sore:
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = LANGIT_SORE
		sky.sky_material = pm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if q > 0 and sore else Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.75
	env.ambient_light_color = c["amb"]
	env.ambient_light_energy = c["ae"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if q > 0 and sore else Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.adjustment_enabled = q > 0
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 0.94
	if venue == "gang":
		# udara sore atau malam: yang jauh berkabut debu
		env.fog_enabled = true
		env.fog_light_color = Color("ead0ac") if sore else Color("20222c")
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 28.0
		env.fog_depth_end = 170.0
		env.fog_depth_curve = 0.8
		env.fog_density = 1.0
		env.fog_sky_affect = 0.0
		env.adjustment_saturation = 0.88
		env.adjustment_contrast = 1.05
	if venue != "gang":      # udara gedung sedikit berdebu: tribun jauh melunak dan pemain menonjol
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = Color("39445a") if venue == "arena" else Color("4a4a48")
		env.fog_depth_begin = 24.0
		env.fog_depth_end = 95.0
		env.fog_depth_curve = 1.0
		env.fog_density = 0.45
		env.fog_sky_affect = 0.0
	if malam and q > 0:
		env.glow_enabled = true
		env.set_meta("pijar", true)
		env.glow_intensity = 0.35
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.1
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	if q > 0:
		# rona film dokumenter: hitam sedikit terangkat, putih sedikit hangat
		var g := Gradient.new()
		g.set_color(0, Color(0.016, 0.015, 0.020))
		g.set_color(1, Color(1.0, 0.985, 0.955))
		g.add_point(0.5, Color(0.505, 0.497, 0.485))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		env.adjustment_color_correction = gt
	if q > 0 and RenderingServer.get_current_rendering_method() == "forward_plus":
		_mutu_pc(env, sore, malam)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

## Hanya di komputer (Forward+): GI layar, bayangan sudut, kabut bervolume. Di tablet cabang ini tidak pernah jalan.
static func _mutu_pc(env: Environment, sore: bool, malam: bool) -> void:
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	if sore or malam:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.010 if sore else 0.018
		env.volumetric_fog_albedo = Color("f2d6b4") if sore else Color("d8d2c4")
		env.volumetric_fog_anisotropy = 0.65
		env.volumetric_fog_length = 70.0
		env.volumetric_fog_ambient_inject = 0.12
