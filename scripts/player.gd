extends CharacterBody3D
## Satu pemain: model Quaternius dengan warna tim, gerak, stamina, animasi.

const MODEL := preload("res://assets/pemain.glb")
const Efek = preload("res://scripts/fx.gd")

const ROLE_NAMES := ["Kiper", "Fixo", "Ala kiri", "Ala kanan", "Pivo"]

var team := 0
var role := 0
var number := 10
var game = null
var facing := Vector3(1, 0, 0)
var move_dir := Vector3.ZERO
var sprinting := false
var stamina := 1.0
var kick_cool := 0.0
var tackle_cool := 0.0
var stun := 0.0
var slide_t := 0.0
var hold_t := 0.0
var action_t := 0.0
var dive_t := 0.0
var dive_side := 0.0
var base_speed := 5.3
var sprint_speed := 7.3
var model: Node3D
var anim: AnimationPlayer
var cur_anim := ""
var _dust_t := 0.0

static var _mat_cache := {}

static func paint(root: Node, colors: Dictionary) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = mi
		if m3.mesh == null:
			continue
		for i in m3.mesh.get_surface_count():
			var src: Material = m3.mesh.surface_get_material(i)
			if src == null:
				continue
			var key: String = src.resource_name
			if not colors.has(key):
				continue
			var col: Color = colors[key]
			var ck := key + col.to_html()
			if not _mat_cache.has(ck):
				var dup: Material = src.duplicate()
				if dup is BaseMaterial3D:
					var bm: BaseMaterial3D = dup
					bm.albedo_color = col
					bm.albedo_texture = null
				_mat_cache[ck] = dup
			m3.set_surface_override_material(i, _mat_cache[ck])

static func find_anim(root: Node) -> AnimationPlayer:
	var list := root.find_children("*", "AnimationPlayer", true, false)
	if list.size() > 0:
		return list[0] as AnimationPlayer
	return null

static func prepare_anims(ap: AnimationPlayer) -> void:
	if ap == null:
		return
	for n in ["diam", "lari", "giring"]:
		if ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR

func setup(g, t: int, r: int, colors: Dictionary) -> void:
	game = g
	team = t
	role = r
	number = [1, 4, 7, 11, 10][r]
	model = MODEL.instantiate()
	add_child(model)
	model.rotation.y = PI
	paint(model, colors)
	anim = find_anim(model)
	prepare_anims(anim)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	collision_layer = 2
	collision_mask = 2
	if r == 0:
		base_speed = 5.0
		sprint_speed = 6.6
	play_anim("diam")

func play_anim(n: String, spd := 1.0, blend := 0.18) -> void:
	if anim == null:
		return
	if cur_anim != n:
		if anim.has_animation(n):
			anim.play(n, blend)
		cur_anim = n
	anim.speed_scale = spd

func play_once(n: String, from_frac := 0.0, spd := 1.0, dur := -1.0) -> void:
	if anim == null or not anim.has_animation(n):
		return
	anim.play(n, 0.06)
	var l := anim.get_animation(n).length
	if from_frac > 0.0:
		anim.seek(l * from_frac, true)
	anim.speed_scale = spd
	cur_anim = n
	action_t = dur if dur > 0.0 else (l * (1.0 - from_frac)) / spd

func kick_anim(spd := 1.5) -> void:
	play_once("tendang", 0.3, spd, 0.42)

func face_dir(d: Vector3) -> void:
	d.y = 0
	if d.length() > 0.01:
		facing = d.normalized()
		rotation.y = atan2(-facing.x, -facing.z)

func face_toward(p: Vector3) -> void:
	if move_dir.length() < 0.1:
		var d := p - global_position
		d.y = 0
		if d.length() > 0.2:
			facing = facing.slerp(d.normalized(), 0.12).normalized()
			rotation.y = atan2(-facing.x, -facing.z)

func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func _physics_process(dt: float) -> void:
	kick_cool = maxf(0.0, kick_cool - dt)
	tackle_cool = maxf(0.0, tackle_cool - dt)
	stun = maxf(0.0, stun - dt)
	action_t = maxf(0.0, action_t - dt)
	var v := Vector3(velocity.x, 0, velocity.z)
	if slide_t > 0.0:
		slide_t -= dt
		v = facing * lerpf(2.0, 8.5, clampf(slide_t / 0.55, 0.0, 1.0))
		model.rotation.x = lerpf(model.rotation.x, -0.9, 0.3)
		if slide_t <= 0.0:
			stun = 0.35
	elif dive_t > 0.0:
		dive_t -= dt
		v = Vector3(0, 0, dive_side * 6.0)
		model.rotation.z = lerpf(model.rotation.z, -dive_side * 1.2, 0.35)
	else:
		model.rotation.x = lerpf(model.rotation.x, 0.0, 0.25)
		model.rotation.z = lerpf(model.rotation.z, 0.0, 0.2)
		var spd := base_speed
		var want := move_dir.limit_length(1.0)
		if sprinting and stamina > 0.05 and want.length() > 0.3:
			spd = sprint_speed
			stamina = maxf(0.0, stamina - dt * 0.13)
		else:
			stamina = minf(1.0, stamina + dt * (0.09 if want.length() < 0.3 else 0.05))
		if game != null and game.ball.holder == self:
			spd *= 0.86
		if stun > 0.0 or action_t > 0.25:
			spd *= 0.15
		var target := want * spd
		var acc := 26.0 if target.length() > v.length() else 34.0
		v = v.move_toward(target, acc * dt)
		if want.length() > 0.15:
			var nd := want.normalized()
			facing = facing.slerp(nd, minf(1.0, dt * 12.0)).normalized()
			if facing.length() < 0.5:
				facing = nd
			rotation.y = atan2(-facing.x, -facing.z)
	velocity = Vector3(v.x, 0, v.z)
	move_and_slide()
	var p := global_position
	p.y = 0
	p.x = clampf(p.x, -21.5, 21.5)
	p.z = clampf(p.z, -11.2, 11.2)
	global_position = p
	_update_anim(dt)

func _update_anim(dt: float) -> void:
	if action_t > 0.0 or game == null:
		return
	if game.celebrate_p == self:
		return
	var s := flat_speed()
	if s < 0.4:
		play_anim("diam", 1.0)
	elif game.ball.holder == self and not game.ball.in_hands:
		play_anim("giring", clampf(s / 4.2, 0.7, 1.6))
	else:
		play_anim("lari", clampf(s / 6.2, 0.6, 1.45))
	if s > 6.0 and Settings.quality > 0:
		_dust_t -= dt
		if _dust_t <= 0.0:
			_dust_t = 0.32
			Efek.dust(game, global_position + facing * -0.2)
