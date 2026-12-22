extends RefCounted
## Membangun arena indoor: lantai biru bergaris, gawang dengan jaring, tribun penonton, lampu.
## Ukuran lapangan futsal 40 x 20 m, gawang 3 x 2 m.

const HX := 20.0
const HZ := 10.0
const GOAL_HW := 1.5
const GOAL_H := 2.0
const GOAL_DEPTH := 1.0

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

static func _segment(parent: Node, a: Vector3, b: Vector3, m: Material, w := 0.08) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var mi := box(parent, Vector3(l + w * 0.5, 0.01, w), (a + b) * 0.5 + Vector3(0, 0.006, 0), m)
	mi.rotation.y = -atan2(d.z, d.x)

static func _polyline(parent: Node, pts: Array, m: Material) -> void:
	for i in range(pts.size() - 1):
		_segment(parent, pts[i], pts[i + 1], m)

## venue: "gang" lapangan semen di kampung, "gor" gedung olahraga lantai kayu, "arena" arena nasional.
static func build(root: Node3D, light_quality := 1, venue := "arena") -> void:
	var arena := Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	# lantai dan lantai luar
	var floor_m: StandardMaterial3D
	var outer: Color
	match venue:
		"gang":
			floor_m = mat(Color("8d9096"), 0.9)
			floor_m.albedo_texture = _concrete_texture()
			floor_m.uv1_scale = Vector3(6, 3, 1)
			outer = Color("3d3f44")
		"gor":
			floor_m = mat(Color("e6dccb"), 0.6)
			floor_m.albedo_texture = _wood_texture()
			floor_m.uv1_scale = Vector3(4, 1, 1)
			floor_m.metallic_specular = 0.25
			outer = Color("2f6b3a")
		_:
			floor_m = mat(Color("1f4c9c"), 0.55)
			floor_m.metallic_specular = 0.35
			outer = Color("1a2d52")
	var fl := box(arena, Vector3(HX * 2 + 4, 0.1, HZ * 2 + 4), Vector3(0, -0.05, 0), floor_m)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(arena, Vector3(80, 0.1, 60), Vector3(0, -0.07, 0), mat(outer, 0.8))
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	gcs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcs)
	ground.collision_layer = 1
	arena.add_child(ground)
	# garis
	var lm := mat(Color(0.96, 0.96, 0.96), 0.5, true)
	_polyline(arena, [Vector3(-HX, 0, -HZ), Vector3(HX, 0, -HZ), Vector3(HX, 0, HZ), Vector3(-HX, 0, HZ), Vector3(-HX, 0, -HZ)], lm)
	_segment(arena, Vector3(0, 0, -HZ), Vector3(0, 0, HZ), lm)
	var circle := []
	for k in 41:
		var a := TAU * k / 40.0
		circle.append(Vector3(cos(a) * 3.0, 0, sin(a) * 3.0))
	_polyline(arena, circle, lm)
	for s in [-1.0, 1.0]:
		# daerah penalti: dua seperempat lingkaran radius 6 m dari tiang, disambung garis lurus
		var pts := []
		for k in 13:
			var a := PI * 0.5 * k / 12.0
			pts.append(Vector3(s * (HX - 6.0 * sin(a)), 0, -1.58 - 6.0 * cos(a) + 0.0))
		var pts2 := []
		for k in 13:
			var a := PI * 0.5 * k / 12.0
			pts2.append(Vector3(s * (HX - 6.0 * sin(a)), 0, 1.58 + 6.0 * cos(a)))
		var all := []
		all.append_array(pts)
		var mid := pts2.duplicate()
		mid.reverse()
		all.append_array(mid)
		_polyline(arena, all, lm)
		for dx in [6.0, 10.0]:
			var dot := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.1
			cm.bottom_radius = 0.1
			cm.height = 0.01
			dot.mesh = cm
			dot.material_override = lm
			dot.position = Vector3(s * (HX - dx), 0.006, 0)
			arena.add_child(dot)
		_goal(arena, s)
	if venue == "gang":
		_kampung(arena)
	else:
		_stands(arena, 6 if venue == "arena" else 3, venue)
	_lights(root, light_quality, venue)

static func _goal(parent: Node, s: float) -> void:
	var post_m := mat(Color(0.97, 0.97, 0.97), 0.3)
	var gx := s * (HX + 0.05)
	for z in [-GOAL_HW - 0.05, GOAL_HW + 0.05]:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = GOAL_H + 0.05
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
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	im.fill(Color(1, 1, 1, 0))
	for i in 32:
		for k in 2:
			im.set_pixel(i, k, Color(1, 1, 1, 0.85))
			im.set_pixel(k, i, Color(1, 1, 1, 0.85))
	return ImageTexture.create_from_image(im)

static func _crowd_texture() -> ImageTexture:
	var w := 512
	var h := 96
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	im.fill(Color("141b2b"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 27
	var cols := [Color("c8102e"), Color("e8e8e8"), Color("c8102e"), Color("b07a5a"), Color("1f5fd1"), Color("f2b705"), Color("d9b38c")]
	var y := 2
	while y < h - 6:
		var x := rng.randi_range(0, 3)
		while x < w - 4:
			var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
			c = c.darkened(rng.randf_range(0.0, 0.35))
			for dx in 3:
				for dy in 5:
					im.set_pixel(x + dx, y + dy, c if dy > 1 else Color("c99a76").darkened(rng.randf_range(0, 0.4)))
			x += rng.randi_range(4, 6)
		y += 8
	var t := ImageTexture.create_from_image(im)
	return t

static func _concrete_texture() -> ImageTexture:
	var im := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in 128:
		for x in 128:
			var v := 0.55 + rng.randf_range(-0.05, 0.05) + 0.04 * sin(x * 0.21) * sin(y * 0.17)
			im.set_pixel(x, y, Color(v, v * 1.01, v * 1.04))
	# retak halus
	for k in 6:
		var px := rng.randi_range(0, 127)
		var py := rng.randi_range(0, 127)
		for st in 40:
			px = (px + rng.randi_range(-1, 1) + 128) % 128
			py = (py + 1) % 128
			im.set_pixel(px, py, Color(0.42, 0.43, 0.45))
	return ImageTexture.create_from_image(im)

static func _wood_texture() -> ImageTexture:
	var im := Image.create(256, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for y in 64:
		var plank := int(y / 8)
		var tone := 0.92 + 0.08 * sin(plank * 2.3)
		for x in 256:
			var g := 0.03 * sin(x * 0.09 + plank * 5.0 + sin(x * 0.013) * 3.0)
			var c := Color(0.74 * tone + g, 0.56 * tone + g * 0.7, 0.4 * tone + g * 0.4)
			if y % 8 == 0:
				c = c.darkened(0.25)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)

## Lapangan semen di gang: tembok bata, rumah, warga menonton di pinggir.
static func _kampung(parent: Node) -> void:
	var bata := mat(Color("9a4a32"), 0.9)
	var cat := mat(Color("e9e1cf"), 0.9)
	for z in [-(HZ + 2.4), HZ + 2.4]:
		box(parent, Vector3(48, 1.6, 0.3), Vector3(0, 0.8, z), bata)
		box(parent, Vector3(48, 0.12, 0.34), Vector3(0, 1.62, z), cat)
	for x in [-(HX + 3.2), HX + 3.2]:
		box(parent, Vector3(0.3, 1.6, 30), Vector3(x, 0.8, 0), bata)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var dinding := [Color("f2e2b8"), Color("cfe6d1"), Color("f5c7b8"), Color("d6e2f2"), Color("f7f0e1")]
	var atap := [Color("a63d2a"), Color("8e3324"), Color("5d6b7a")]
	for side in [-1.0, 1.0]:
		var x := -26.0
		while x < 26.0:
			var w := rng.randf_range(5.0, 7.5)
			var h := rng.randf_range(3.0, 4.2)
			var z: float = side * (HZ + 6.5 + rng.randf_range(0.0, 1.5))
			var c: Color = dinding[rng.randi_range(0, dinding.size() - 1)]
			box(parent, Vector3(w - 0.4, h, 5.0), Vector3(x + w / 2, h / 2, z), mat(c, 0.9))
			var roof := box(parent, Vector3(w, 0.25, 5.8), Vector3(x + w / 2, h + 0.7, z), mat(atap[rng.randi_range(0, 2)], 0.8))
			roof.rotation.x = side * 0.32
			box(parent, Vector3(1.0, 1.9, 0.1), Vector3(x + w / 2, 0.95, z - side * 2.52), mat(Color("6b4226"), 0.8))
			x += w
	# warga menonton di pinggir lapangan
	var crowd := StandardMaterial3D.new()
	crowd.albedo_texture = _crowd_texture()
	crowd.roughness = 1.0
	crowd.uv1_scale = Vector3(2, 1, 1)
	for z in [-(HZ + 3.3), HZ + 3.3]:
		box(parent, Vector3(30, 1.1, 0.8), Vector3(0, 0.55, z), crowd)
	# tiang lampu jalan, hanya di sisi jauh supaya tidak menghalangi kamera
	var tiang := mat(Color("4a4f57"), 0.6)
	var lamp := mat(Color(1, 0.95, 0.8), 0.2, true)
	for x in [-14.0, 0.0, 14.0]:
		for z in [-(HZ + 2.8)]:
			box(parent, Vector3(0.15, 6.0, 0.15), Vector3(x, 3.0, z), tiang)
			box(parent, Vector3(0.7, 0.18, 0.5), Vector3(x, 6.0, z - signf(z) * 0.4), lamp)

static func _stands(parent: Node, rows := 6, venue := "arena") -> void:
	var crowd := StandardMaterial3D.new()
	crowd.albedo_texture = _crowd_texture()
	crowd.roughness = 1.0
	crowd.uv1_scale = Vector3(3, 1, 1)
	var board := mat(Color("8e0b20"), 0.5)
	var board2 := mat(Color("e8e8e8"), 0.5, true)
	# papan iklan di pinggir lapangan (tanpa merek)
	for z in [-(HZ + 2.2), HZ + 2.2]:
		box(parent, Vector3(46, 0.9, 0.12), Vector3(0, 0.45, z), board)
		box(parent, Vector3(46, 0.12, 0.13), Vector3(0, 0.75, z), board2)
	for x in [-(HX + 3.2), HX + 3.2]:
		box(parent, Vector3(0.12, 0.9, 26), Vector3(x, 0.45, 0), board)
	# tribun bertingkat
	for side in [-1.0, 1.0]:
		for row in rows:
			var z: float = side * (HZ + 4.0 + row * 1.6)
			var mi := box(parent, Vector3(56, 1.0, 1.6), Vector3(0, 0.5 + row * 0.9, z), crowd)
			mi.rotation.x = side * -0.0
	for side in [-1.0, 1.0]:
		for row in maxi(2, rows - 2):
			var x: float = side * (HX + 5.0 + row * 1.6)
			var mi := box(parent, Vector3(1.6, 1.0, 34), Vector3(x, 0.5 + row * 0.9, 0), crowd)
			mi.rotation.y = PI / 2 * 0.0
	# rangka atap dan lampu sorot
	var lamp := mat(Color(1, 0.97, 0.88), 0.2, true)
	for x in [-15.0, -5.0, 5.0, 15.0]:
		for z in [-9.0, 9.0]:
			box(parent, Vector3(2.4, 0.15, 0.8), Vector3(x, 14.0, z), lamp)

static func _lights(root: Node3D, q: int, venue := "arena") -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, -28, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_blur = 1.5
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35, 150, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.8, 0.86, 1.0)
	root.add_child(fill)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b1220") if venue != "gang" else Color("5b78a8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.82) if venue != "gang" else Color(0.85, 0.82, 0.75)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
