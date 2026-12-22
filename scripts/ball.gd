extends RigidBody3D
## Bola futsal: memantul, menggelinding, menempel di kaki saat digiring, dipegang kiper.

const R := 0.11

var holder = null        # pemain yang menguasai bola
var last_touch = null
var last_team := -1
var in_hands := false
var shot_id := 0
var _t := 0.0
var curve := 0.0         # efek bola (melengkung): percepatan samping per kecepatan
var _curve_t := 0.0
var trick_vel := Vector3.ZERO   # kecepatan bola terakhir selama gocek

func setup() -> void:
	mass = 0.43
	continuous_cd = true
	linear_damp = 0.32
	angular_damp = 0.8
	collision_layer = 4
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.5
	pm.friction = 0.7
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = R
	cs.shape = sh
	add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = R
	sm.height = R * 2
	sm.radial_segments = 24
	sm.rings = 12
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _texture()
	m.roughness = 0.45
	mi.material_override = m
	add_child(mi)

static func _texture() -> ImageTexture:
	var w := 256
	var h := 128
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts := []
	for a in [-1.0, 1.0]:
		for b in [-t, t]:
			verts.append(Vector3(0, a, b).normalized())
			verts.append(Vector3(a, b, 0).normalized())
			verts.append(Vector3(b, 0, a).normalized())
	for y in h:
		var lat := PI * (float(y) / h - 0.5)
		for x in w:
			var lon := TAU * float(x) / w
			var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var dark := false
			for v in verts:
				if d.dot(v) > 0.93:
					dark = true
					break
			im.set_pixel(x, y, Color("1b1b20") if dark else Color("f6f6f6"))
	return ImageTexture.create_from_image(im)

func place(pos: Vector3) -> void:
	curve = 0.0
	holder = null
	in_hands = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = Vector3(pos.x, R, pos.z)
	reset_physics_interpolation()

func kick(vel: Vector3, by, curl := 0.0) -> void:
	curve = curl
	_curve_t = 0.0
	holder = null
	in_hands = false
	freeze = false
	linear_velocity = vel
	var side := Vector3(vel.z, 0, -vel.x)
	angular_velocity = side.normalized() * (vel.length() / R) * 0.5 if side.length() > 0.01 else Vector3.ZERO
	angular_velocity.y = -curl * 60.0
	if by != null:
		last_touch = by
		last_team = by.team
		by.kick_cool = 0.35
	shot_id += 1

func _physics_process(dt: float) -> void:
	_t += dt
	if holder == null:
		# efek Magnus: bola yang diputar melengkung ke samping, makin lemah saat menyentuh lantai
		if absf(curve) > 0.001:
			var hv := Vector3(linear_velocity.x, 0, linear_velocity.z)
			var sp := hv.length()
			if sp > 2.0:
				var perp := Vector3.UP.cross(hv / sp)
				linear_velocity += perp * curve * sp * dt
			_curve_t += dt
			curve *= 0.93 if global_position.y < R + 0.03 else 0.995
			if _curve_t > 3.0:
				curve = 0.0
		return
	var p = holder
	if p.trick != "" and not p._tk_released:
		# bola mengikuti lintasan gocek; kinematik supaya tidak memantul dari kaki
		var bp: Vector3 = p.trick_ball_pos()
		var old := global_position
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		global_position = bp
		var mv := (bp - old) / maxf(dt, 0.001)
		var hs := Vector3(mv.x, 0, mv.z)
		trick_vel = mv
		if hs.length() > 0.1:
			var ax := hs.normalized().cross(Vector3.UP) * -1.0
			rotate(ax.normalized(), hs.length() * dt / R)
		return
	if in_hands:
		freeze = true
		global_position = p.global_position + p.facing * 0.32 + Vector3(0, 1.05, 0)
		linear_velocity = Vector3.ZERO
		return
	freeze = false
	var pv := Vector3(p.velocity.x, 0, p.velocity.z)
	var spd := pv.length()
	# sentuhan kecil mengikuti langkah: kaki kanan menyentuh bola sekitar fase 0,48, lalu bola
	# terdorong sedikit ke depan dan pemain menyusul
	var ph: float = p.gait_phase
	var d := fposmod(ph - 0.5 + 0.5, 1.0) - 0.5
	var push := exp(-pow((d - 0.08) / 0.14, 2.0))
	var reach := 0.42 + clampf(spd / 6.0, 0.0, 1.0) * (0.08 + 0.3 * push)
	var target: Vector3 = p.global_position + p.facing * reach
	var to := target - global_position
	to.y = 0
	var v := pv + to * 8.0
	# sentuhan lebih halus: kecepatan bola mendekati sasaran secara bertahap, tidak langsung
	var cur := Vector3(linear_velocity.x, 0, linear_velocity.z)
	var nv := cur.lerp(v, 1.0 - exp(-dt * 16.0))
	linear_velocity = Vector3(nv.x, minf(linear_velocity.y, 0.0), nv.z)
	if global_position.y > R + 0.05:
		linear_velocity.y -= 9.8 * dt
	if spd > 0.2:
		angular_velocity = Vector3(pv.z, 0, -pv.x) / R
