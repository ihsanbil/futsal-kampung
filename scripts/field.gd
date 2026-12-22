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

static func build(root: Node3D, light_quality := 1) -> void:
	var arena := Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	# lantai dan lantai luar
	var floor_m := mat(Color("2b5fb4"), 0.35)
	floor_m.metallic_specular = 0.6
	var fl := box(arena, Vector3(HX * 2 + 4, 0.1, HZ * 2 + 4), Vector3(0, -0.05, 0), floor_m)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(arena, Vector3(80, 0.1, 60), Vector3(0, -0.07, 0), mat(Color("1a2d52"), 0.6))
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
	_stands(arena)
	_lights(root, light_quality)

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

static func _stands(parent: Node) -> void:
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
		for row in 6:
			var z: float = side * (HZ + 4.0 + row * 1.6)
			var mi := box(parent, Vector3(56, 1.0, 1.6), Vector3(0, 0.5 + row * 0.9, z), crowd)
			mi.rotation.x = side * -0.0
	for side in [-1.0, 1.0]:
		for row in 4:
			var x: float = side * (HX + 5.0 + row * 1.6)
			var mi := box(parent, Vector3(1.6, 1.0, 34), Vector3(x, 0.5 + row * 0.9, 0), crowd)
			mi.rotation.y = PI / 2 * 0.0
	# rangka atap dan lampu sorot
	var lamp := mat(Color(1, 0.97, 0.88), 0.2, true)
	for x in [-15.0, -5.0, 5.0, 15.0]:
		for z in [-9.0, 9.0]:
			box(parent, Vector3(2.4, 0.15, 0.8), Vector3(x, 14.0, z), lamp)

static func _lights(root: Node3D, q: int) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, -28, 0)
	sun.light_energy = 1.25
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
	env.background_color = Color("0b1220")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.82)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
