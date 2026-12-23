extends RigidBody3D
## Bola futsal: memantul, menggelinding, menempel di kaki saat digiring, dipegang kiper.

const R := 0.11
const Medan = preload("res://scripts/medan.gd")

var boneka := false      # tablet tamu: posisinya datang dari tuan rumah
var laju := Vector3.ZERO  # kecepatan kiriman saat boneka
var holder = null        # pemain yang menguasai bola
var last_touch = null
var last_team := -1
var in_hands := false
var shot_id := 0
var _t := 0.0
var _pantul_t := 0.0
var _arah_sentuh := Vector3.ZERO      # arah dorongan sentuhan terakhir
var _tau := 0.0                       # bagian siklus sejak sentuhan terakhir
var _gelinding := 0.0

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
	add_child(bentuk())
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_pantul)

## Wujud bola saja, dipakai juga di menu.
static func bentuk() -> MeshInstance3D:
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
	return mi

func _pantul(_b: Node) -> void:
	var v := linear_velocity.length()
	if holder == null and v > 3.0 and _t - _pantul_t > 0.12:
		_pantul_t = _t
		Suara.main("pantul", clampf(v / 22.0, 0.1, 0.8), randf_range(0.9, 1.15))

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
	holder = null
	in_hands = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = Vector3(pos.x, R, pos.z)
	reset_physics_interpolation()

func kick(vel: Vector3, by) -> void:
	holder = null
	in_hands = false
	freeze = false
	linear_velocity = vel
	var side := Vector3(vel.z, 0, -vel.x)
	angular_velocity = side.normalized() * (vel.length() / R) * 0.5 if side.length() > 0.01 else Vector3.ZERO
	if by != null:
		last_touch = by
		last_team = by.team
		by.kick_cool = 0.35
	shot_id += 1

## Kecepatan yang terlihat, dari fisika atau dari kiriman tuan rumah.
func kecepatan() -> Vector3:
	return laju if boneka else linear_velocity

func _physics_process(dt: float) -> void:
	if boneka:
		return
	_t += dt
	if holder == null:
		_arah_sentuh = Vector3.ZERO
		_semen_kasar(dt)
		return
	var p = holder
	if in_hands:
		freeze = true
		global_position = p.global_position + p.facing * 0.36 + Vector3(0, 1.2, 0)
		linear_velocity = Vector3.ZERO
		return
	freeze = false
	var jalur = p.jalur_bola(dt)
	if jalur != null:
		# bola melayang mengikuti gaya; gravitasi langkah ini dilunasi supaya tepat bertemu kaki, paha, atau kepala
		linear_velocity = (((jalur as Vector3) - global_position) / dt).limit_length(24.0) + Vector3(0, 9.8 * gravity_scale * dt, 0)
		angular_velocity = p.kiri() * -7.0
		_arah_sentuh = p.facing
		return
	var pv := Vector3(p.velocity.x, 0, p.velocity.z)
	var spd := pv.length()
	# Dribel sentuhan demi sentuhan. Kaki kanan menyentuh bola pada fase 0,48; bola terdorong lebih cepat dari pemain,
	# melambat oleh gesekan, lalu tersusul tepat di sentuhan berikutnya. Jaraknya parabola: 4 x puncak x tau x (1 - tau).
	# Arah dorongan dikunci saat disentuh, jadi bola tidak ikut berputar seperti ditempel di badan.
	var tau := fposmod(p.gait_phase - 0.48, 1.0)
	var sentuh := tau < _tau - 0.5 or _arah_sentuh == Vector3.ZERO or _arah_sentuh.dot(p.facing) < 0.80
	if sentuh:
		_arah_sentuh = p.facing
		if spd > 1.5 and global_position.y < R + 0.03:
			linear_velocity.y = randf_range(0.25, 0.4) + spd * (0.055 if Medan.aktif else 0.025)
	elif spd < 1.0:
		_arah_sentuh = _arah_sentuh.slerp(p.facing, 1.0 - exp(-dt * 12.0)).normalized()
	_tau = tau
	var puncak := clampf((spd - 0.8) / 6.0, 0.0, 1.0) * 0.36
	var reach := 0.42 + 4.0 * puncak * tau * (1.0 - tau)
	if p.siap:
		reach = 0.44
	# bola di sisi kaki kanan, bukan di tengah badan
	var target: Vector3 = p.global_position + (p.facing if p.siap else _arah_sentuh) * reach - p.kiri() * 0.09
	if p.gocek_t > 0.0 and not p.siap:
		target = p.bola_gocek()
	var to := target - global_position
	to.y = 0
	var v := pv + to * (16.0 if p.siap else (20.0 if p.gocek_t > 0.0 else 14.0))
	linear_velocity = Vector3(v.x, minf(linear_velocity.y, 0.8), v.z)
	if global_position.y > R + 0.05:
		linear_velocity.y -= 9.8 * dt
	if spd > 0.2:
		angular_velocity = Vector3(pv.z, 0, -pv.x) / R

## Bola yang menggelinding di semen tua melompat kecil dan sedikit berbelok saat mengenai retakan.
func _semen_kasar(dt: float) -> void:
	if not Medan.aktif or freeze or global_position.y > R + 0.02:
		return
	var v := Vector2(linear_velocity.x, linear_velocity.z)
	var laju := v.length()
	_gelinding -= laju * dt
	if laju > 2.0 and _gelinding <= 0.0:
		_gelinding = randf_range(0.5, 1.6)
		linear_velocity.y = randf_range(0.12, 0.30) + laju * 0.022
		v = v.rotated(randfn(0.0, 0.012))
		linear_velocity.x = v.x
		linear_velocity.z = v.y
