extends RefCounted
## Efek partikel ringan yang dipakai ulang: debu kaki, kilatan tendangan, confetti gol.
## Memakai CPUParticles3D supaya jalan di semua tablet.

static var _mat: StandardMaterial3D = null
static var enabled := true
static var warna_debu := Color(0.9, 0.92, 0.96)

static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.vertex_color_use_as_albedo = true
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				im.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.5))
		_mat.albedo_texture = ImageTexture.create_from_image(im)
	return _mat

static func _emit(parent: Node, pos: Vector3, amount: int, life: float, ramp: Gradient, vmin: float, vmax: float, grav: Vector3, size: float, spread: float, dir: Vector3, initial: Gradient = null) -> CPUParticles3D:
	if not enabled or parent == null or not parent.is_inside_tree():
		return null
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _material()
	p.mesh = q
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.color_ramp = ramp
	if initial != null:
		p.color_initial_ramp = initial
	parent.add_child(p)
	p.global_position = pos
	p.reset_physics_interpolation()
	p.emitting = true
	parent.get_tree().create_timer(life + 0.3, false).timeout.connect(p.queue_free)
	return p

static func _ramp(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g

static func dust(parent: Node, pos: Vector3) -> void:
	_emit(parent, pos + Vector3(0, 0.06, 0), 6, 0.55, _ramp(Color(warna_debu, 0.5), Color(warna_debu, 0.0)), 0.3, 0.9, Vector3(0, 0.4, 0), 0.22, 70.0, Vector3(0, 1, 0))

static func kick_flash(parent: Node, pos: Vector3) -> void:
	_emit(parent, pos, 14, 0.3, _ramp(Color(1, 0.96, 0.7, 1.0), Color(1, 0.9, 0.5, 0.0)), 2.5, 6.0, Vector3.ZERO, 0.12, 180.0, Vector3(0, 1, 0))
	_emit(parent, pos + Vector3(0, -0.08, 0), 8, 0.5, _ramp(Color(warna_debu, 0.6), Color(warna_debu, 0.0)), 0.4, 1.2, Vector3(0, 0.3, 0), 0.25, 80.0, Vector3(0, 1, 0))

static func confetti(parent: Node, pos: Vector3) -> void:
	var cols := Gradient.new()
	cols.set_color(0, Color("c8102e"))
	cols.set_color(1, Color("ffd640"))
	cols.add_point(0.5, Color.WHITE)
	var fade := _ramp(Color(1, 1, 1, 1), Color(1, 1, 1, 0.0))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	var p := _emit(parent, pos + Vector3(0, 3.2, 0), 90, 3.2, fade, 1.5, 4.0, Vector3(0, -2.2, 0), 0.12, 70.0, Vector3(0, 1, 0), cols)
	if p:
		p.explosiveness = 0.6
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -300.0
		p.angular_velocity_max = 300.0

## Jejak api di belakang tendangan geledek.
static func geledek(parent: Node, pos: Vector3) -> void:
	_emit(parent, pos, 5, 0.38, _ramp(Color(1.0, 0.85, 0.25, 0.95), Color(0.9, 0.12, 0.1, 0.0)), 0.2, 1.1, Vector3(0, 1.4, 0), 0.42, 180.0, Vector3(0, 1, 0))
