extends RefCounted
## Efek partikel ringan yang dipakai ulang: debu kaki, kilatan tendangan, confetti gol.
## Memakai CPUParticles3D supaya jalan di semua tablet.

const Medan = preload("res://scripts/medan.gd")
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

static func _emit(parent: Node, pos: Vector3, amount: int, life: float, ramp: Gradient, vmin: float, vmax: float, grav: Vector3, size: float, spread: float, dir: Vector3, initial: Gradient = null, melebar := false) -> CPUParticles3D:
	if not enabled or parent == null or not parent.is_inside_tree():
		return null
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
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
	if melebar:
		p.scale_amount_curve = _lebar()
	# di langkah pertamanya partikel belum punya warna dan tampak sebagai titik hitam: langkah itu dijalani sebelum terlihat
	p.preprocess = 0.04
	parent.add_child(p)
	p.global_position = pos
	p.reset_physics_interpolation()
	p.emitting = true
	parent.get_tree().create_timer(life + 0.3, false).timeout.connect(p.queue_free)
	return p

static var _kurva: Curve = null

## Debu mengembang sambil menipis.
static func _lebar() -> Curve:
	if _kurva == null:
		_kurva = Curve.new()
		_kurva.add_point(Vector2(0.0, 0.3))
		_kurva.add_point(Vector2(0.35, 0.75))
		_kurva.add_point(Vector2(1.0, 1.0))
	return _kurva

static func _ramp(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g

static func dust(parent: Node, pos: Vector3) -> void:
	if not Medan.aktif:      # lantai gedung bersih: tidak ada debu yang mengepul
		return
	_emit(parent, pos + Vector3(0, 0.05, 0), 9, 0.7, _ramp(Color(warna_debu, 0.16), Color(warna_debu, 0.0)), 0.25, 0.8, Vector3(0, 0.25, 0), 0.5, 75.0, Vector3(0, 1, 0), null, true)

static func kick_flash(parent: Node, pos: Vector3) -> void:
	_emit(parent, pos, 14, 0.3, _ramp(Color(1, 0.96, 0.7, 1.0), Color(1, 0.9, 0.5, 0.0)), 2.5, 6.0, Vector3.ZERO, 0.12, 180.0, Vector3(0, 1, 0))
	if Medan.aktif:
		_emit(parent, pos + Vector3(0, -0.08, 0), 10, 0.7, _ramp(Color(warna_debu, 0.2), Color(warna_debu, 0.0)), 0.4, 1.2, Vector3(0, 0.25, 0), 0.55, 80.0, Vector3(0, 1, 0), null, true)

## corak: perayaan gol dari toko (toko.gd GOL). 1 semburan api, 3 hujan emas.
static func confetti(parent: Node, pos: Vector3, corak := 0) -> void:
	var w: Array = preload("res://scripts/toko.gd").GOL[corak]
	var cols := Gradient.new()
	cols.set_color(0, w[0])
	cols.set_color(1, w[2])
	cols.add_point(0.5, w[1])
	if corak == 1:
		for s in [-1.0, 1.0]:
			var a := _emit(parent, Vector3(pos.x, 0.1, pos.z + s * 2.6), 70, 1.1, _ramp(Color(1, 1, 1, 1), Color(1, 0.6, 0.3, 0.0)), 6.0, 9.5, Vector3(0, -9.0, 0), 0.16, 12.0, Vector3(0, 1, 0), cols)
			if a:
				a.explosiveness = 0.15
	var fade := _ramp(Color(1, 1, 1, 1), Color(1, 1, 1, 0.0))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	var p := _emit(parent, pos + Vector3(0, 3.2, 0), 90 if corak != 3 else 170, 3.2, fade, 1.5, 4.0, Vector3(0, -2.2, 0), 0.12, 70.0, Vector3(0, 1, 0), cols)
	if p:
		p.explosiveness = 0.6
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -300.0
		p.angular_velocity_max = 300.0

## Jejak api di belakang tendangan geledek.
static func geledek(parent: Node, pos: Vector3) -> void:
	_emit(parent, pos, 5, 0.38, _ramp(Color(1.0, 0.85, 0.25, 0.95), Color(0.9, 0.12, 0.1, 0.0)), 0.2, 1.1, Vector3(0, 1.4, 0), 0.42, 180.0, Vector3(0, 1, 0))

## Percikan debu di belakang badan yang meluncur di lantai.
static func debu_luncur(parent: Node, pos: Vector3, arah: Vector3) -> void:
	if not Medan.aktif:
		return
	_emit(parent, pos + Vector3(0, 0.05, 0), 10, 0.8, _ramp(Color(warna_debu, 0.24), Color(warna_debu, 0.0)), 0.6, 2.0, Vector3(0, 0.3, 0), 0.7, 38.0, (Vector3(0, 0.7, 0) - arah).normalized(), null, true)
	_emit(parent, pos + Vector3(0, 0.04, 0), 5, 0.4, _ramp(Color(warna_debu, 0.9), Color(warna_debu, 0.0)), 2.0, 4.0, Vector3(0, -7.0, 0), 0.05, 40.0, (Vector3(0, 0.9, 0) + arah * 0.5).normalized())

## Kilatan pendek: umpan satu sentuhan, bola direbut.
static func kilat(parent: Node, pos: Vector3) -> void:
	_emit(parent, pos, 16, 0.32, _ramp(Color(0.75, 0.95, 1.0, 1.0), Color(0.3, 0.7, 1.0, 0.0)), 3.0, 7.0, Vector3(0, -4.0, 0), 0.08, 180.0, Vector3(0, 1, 0))
	_emit(parent, pos, 1, 0.16, _ramp(Color(1, 1, 1, 0.8), Color(0.6, 0.9, 1.0, 0.0)), 0.0, 0.01, Vector3.ZERO, 0.75, 0.0, Vector3(0, 1, 0))

static var _cincin: ImageTexture = null

## Cincin gelombang kejut yang membesar lalu hilang.
static func gelombang(parent: Node, pos: Vector3, warna: Color, besar := 1.6) -> void:
	if not enabled or parent == null or not parent.is_inside_tree():
		return
	if _cincin == null:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				im.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - absf(d - 0.84) / 0.14, 0.0, 1.0) ** 1.6 + 0.12 * clampf(1.0 - d, 0.0, 1.0)))
		_cincin = ImageTexture.create_from_image(im)
	var b := StandardMaterial3D.new()
	b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	b.billboard_keep_scale = true
	b.albedo_texture = _cincin
	b.albedo_color = warna
	var q := QuadMesh.new()
	q.material = b
	var n := MeshInstance3D.new()
	n.mesh = q
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.scale = Vector3.ONE * 0.2
	parent.add_child(n)
	n.global_position = pos
	n.reset_physics_interpolation()
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector3.ONE * besar, 0.36).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(b, "albedo_color:a", 0.0, 0.36)
	tw.chain().tween_callback(n.queue_free)

## Satu letusan kembang api di udara.
static func kembang_api(parent: Node, pos: Vector3, warna: Color) -> void:
	var g := _ramp(Color(1, 1, 1, 1), Color(warna, 0.0))
	g.add_point(0.25, warna)
	var p := _emit(parent, pos, 60, 1.5, g, 3.6, 4.6, Vector3(0, -1.6, 0), 0.17, 180.0, Vector3(0, 1, 0))
	if p:
		p.explosiveness = 1.0
		p.damping_min = 1.6
		p.damping_max = 2.2
	_emit(parent, pos, 1, 0.25, _ramp(Color(1, 1, 1, 0.9), Color(warna, 0.0)), 0.0, 0.01, Vector3.ZERO, 3.0, 0.0, Vector3(0, 1, 0))

## Pukulan yang masuk: percikan kecil, atau hanya debu kalau darah dimatikan di Pengaturan.
static func pukulan(parent: Node, pos: Vector3, arah: Vector3, keras: float, darah: bool) -> void:
	_emit(parent, pos, 6, 0.22, _ramp(Color(1, 0.97, 0.86, 0.75), Color(1, 0.9, 0.7, 0.0)), 0.6, 1.8, Vector3.ZERO, 0.11 + 0.05 * keras, 180.0, arah)
	if darah and keras > 0.3:
		_emit(parent, pos, int(5 + 9 * keras), 0.5, _ramp(Color(0.45, 0.01, 0.02, 0.95), Color(0.3, 0.0, 0.01, 0.0)), 0.8, 2.4 + keras, Vector3(0, -8.5, 0), 0.032, 34.0, arah + Vector3(0, 0.35, 0))
