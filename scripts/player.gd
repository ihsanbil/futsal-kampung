extends CharacterBody3D
## Satu pemain: model Quaternius dengan warna tim, gerak, stamina, animasi.
## Gerakan dicampur di AnimationTree sesuai kecepatan (jalan, lari, sprint, giring) supaya kaki
## menapak tanpa meluncur; percepatan, belokan dan condong badan dibuat bertahap.

const MODELS := [preload("res://assets/pemain_0.glb"), preload("res://assets/pemain_1.glb"), preload("res://assets/pemain_2.glb"),
	preload("res://assets/pemain_3.glb"), preload("res://assets/pemain_4.glb")]
const MODEL = MODELS[0]
const Efek = preload("res://scripts/fx.gd")
const Trik = preload("res://scripts/trik_data.gd")

const CYCLE := 0.8        # semua siklus langkah 24 bingkai pada 30 fps
const FPS := 30.0
# titik campuran: [animasi, kecepatan m/s saat kaki pas di lantai, skala waktu di titik itu]
const LOCO := [["jalan", 1.16, 0.9], ["lari", 3.89, 1.08], ["sprint", 6.6, 1.32]]
const LOCO_BOLA := [["jalan", 1.16, 0.9], ["giring", 3.92, 1.2], ["sprint", 6.6, 1.32]]
const LOOPS := ["diam", "jalan", "lari", "sprint", "giring"]

var team := 0
var role := 0
var number := 10
var nama := ""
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
var tree: AnimationTree
var gait_phase := 0.0
var _move_w := 0.0
var _ball_w := 0.0
var _dust_t := 0.0
var _yaw_rate := 0.0
var _lean_x := 0.0
var _lean_z := 0.0
var _prev_speed := 0.0
var _turn_goal := Vector3.ZERO
var _turn_t := 0.0
# gocek (trik): gerak akar dan bola diambil dari data yang sama dengan animasinya
var trick := ""
var trick_t := 0.0
var _tk: Dictionary = {}
var _tk_p0 := Vector3.ZERO
var _tk_f0 := Vector3.FORWARD
var _tk_yaw0 := 0.0
var _tk_released := false

static var _mat_cache := {}
static var _prepared := {}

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

## Siklus berulang diekspor mulai bingkai 1 tanpa bingkai penutup; geser ke 0 dan beri panjang
## satu bingkai lebih supaya putaran menyambung tanpa jeda.
static func prepare_anims(ap: AnimationPlayer) -> void:
	if ap == null:
		return
	for n in LOOPS:
		if not ap.has_animation(n):
			continue
		var a: Animation = ap.get_animation(n)
		if _prepared.has(a.get_instance_id()):
			continue
		_prepared[a.get_instance_id()] = true
		var first := 999.0
		var last := 0.0
		for t in a.get_track_count():
			var kc := a.track_get_key_count(t)
			if kc > 0:
				first = minf(first, a.track_get_key_time(t, 0))
				last = maxf(last, a.track_get_key_time(t, kc - 1))
		if first > 0.0 and first < 0.5:
			for t in a.get_track_count():
				for k in a.track_get_key_count(t):
					a.track_set_key_time(t, k, a.track_get_key_time(t, k) - first)
		else:
			first = 0.0
		a.length = (last - first) + 1.0 / FPS
		a.loop_mode = Animation.LOOP_LINEAR

## variant: pilihan wajah, rambut dan warna kulit (0..4); -1 dipilih dari tim dan peran.
func setup(g, t: int, r: int, colors: Dictionary, variant := -1) -> void:
	game = g
	team = t
	role = r
	number = [1, 4, 7, 11, 10][r]
	var vi := variant if variant >= 0 else (r * 2 + t * 3) % MODELS.size()
	model = (MODELS[vi] as PackedScene).instantiate()
	add_child(model)
	model.rotation.y = PI
	paint(model, colors)
	anim = find_anim(model)
	prepare_anims(anim)
	_build_tree()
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

static func _space(points: Array) -> AnimationNodeBlendSpace1D:
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 10.0
	bs.sync = true
	for p in points:
		var an := AnimationNodeAnimation.new()
		an.animation = p[0]
		bs.add_blend_point(an, float(p[1]))
	return bs

static func _scale_for(points: Array, v: float) -> float:
	var v0: float = points[0][1]
	if v <= v0:
		return maxf(0.35, float(points[0][2]) * v / v0)
	for i in range(1, points.size()):
		var va: float = points[i - 1][1]
		var vb: float = points[i][1]
		if v <= vb:
			return lerpf(points[i - 1][2], points[i][2], (v - va) / (vb - va))
	var last: Array = points[points.size() - 1]
	return float(last[2]) * v / float(last[1])

func _build_tree() -> void:
	if anim == null:
		return
	tree = AnimationTree.new()
	anim.get_parent().add_child(tree)
	tree.anim_player = tree.get_path_to(anim)
	# animasi dihitung tiap bingkai layar (bukan tiap langkah fisika) supaya tetap halus di layar 90/120 Hz
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("gerak", _space(LOCO))
	bt.add_node("ts_gerak", AnimationNodeTimeScale.new())
	bt.add_node("bola", _space(LOCO_BOLA))
	bt.add_node("ts_bola", AnimationNodeTimeScale.new())
	var pb := AnimationNodeBlend2.new()
	pb.sync = true
	bt.add_node("pakai_bola", pb)
	var idle := AnimationNodeAnimation.new()
	idle.animation = "diam"
	bt.add_node("diam", idle)
	bt.add_node("bergerak", AnimationNodeBlend2.new())
	var kick := AnimationNodeAnimation.new()
	kick.animation = "tendang"
	if anim.has_animation("tendang"):
		var l := anim.get_animation("tendang").length
		kick.use_custom_timeline = true
		kick.start_offset = l * 0.34
		kick.timeline_length = l * 0.36
		kick.stretch_time_scale = false
		kick.loop_mode = Animation.LOOP_NONE
	bt.add_node("tendang_anim", kick)
	bt.add_node("ts_tendang", AnimationNodeTimeScale.new())
	var os1 := AnimationNodeOneShot.new()
	os1.fadein_time = 0.07
	os1.fadeout_time = 0.22
	bt.add_node("tendang", os1)
	var cel := AnimationNodeAnimation.new()
	cel.animation = "selebrasi"
	bt.add_node("selebrasi_anim", cel)
	var os2 := AnimationNodeOneShot.new()
	os2.fadein_time = 0.2
	os2.fadeout_time = 0.4
	bt.add_node("selebrasi", os2)
	bt.connect_node("ts_gerak", 0, "gerak")
	bt.connect_node("ts_bola", 0, "bola")
	bt.connect_node("pakai_bola", 0, "ts_gerak")
	bt.connect_node("pakai_bola", 1, "ts_bola")
	bt.connect_node("bergerak", 0, "diam")
	bt.connect_node("bergerak", 1, "pakai_bola")
	bt.connect_node("ts_tendang", 0, "tendang_anim")
	bt.connect_node("tendang", 0, "bergerak")
	bt.connect_node("tendang", 1, "ts_tendang")
	var tka := AnimationNodeAnimation.new()
	tka.animation = "diam"
	tka.loop_mode = Animation.LOOP_NONE
	bt.add_node("trik_anim", tka)
	var os3 := AnimationNodeOneShot.new()
	os3.fadein_time = 0.1
	os3.fadeout_time = 0.16
	bt.add_node("trik", os3)
	bt.connect_node("trik", 0, "tendang")
	bt.connect_node("trik", 1, "trik_anim")
	bt.connect_node("selebrasi", 0, "trik")
	bt.connect_node("selebrasi", 1, "selebrasi_anim")
	bt.connect_node("output", 0, "selebrasi")
	tree.tree_root = bt
	tree.set("parameters/ts_tendang/scale", 1.35)
	tree.active = true

## Animasi sekali jalan: selebrasi atau tendangan, dipicu lewat OneShot di AnimationTree.
func play_once(n: String, _from_frac := 0.0, _spd := 1.0, dur := -1.0) -> void:
	if tree == null:
		return
	if n == "selebrasi":
		tree.set("parameters/selebrasi/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		action_t = dur if dur > 0.0 else 2.6
	elif n == "tendang":
		kick_anim()

func has_trick(n: String) -> bool:
	return Trik.DATA.has(n) and anim != null and anim.has_animation(n)

## Mulai gocek: animasi satu kali, pinggul dan bola mengikuti lintasan yang direkam bersama animasi.
func start_trick(n: String) -> bool:
	if not has_trick(n) or trick != "":
		return false
	trick = n
	trick_t = 0.0
	_tk = Trik.DATA[n]
	_tk_p0 = global_position
	_tk_f0 = facing
	_tk_yaw0 = rotation.y
	_tk_released = false
	_turn_t = 0.0
	var bt: AnimationNodeBlendTree = tree.tree_root
	(bt.get_node("trik_anim") as AnimationNodeAnimation).animation = n
	tree.set("parameters/trik/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	return true

func cancel_trick() -> void:
	if trick == "":
		return
	trick = ""
	_tk_released = true
	if tree != null:
		tree.set("parameters/trik/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func _tk_sample(key: String, t: float) -> Array:
	var arr: Array = _tk[key]
	var f := clampf(t * float(_tk["fps"]), 0.0, float(arr.size() - 1))
	var i := int(floor(f))
	var j := mini(i + 1, arr.size() - 1)
	var u := f - i
	var a: Array = arr[i]
	var b: Array = arr[j]
	return [lerpf(a[0], b[0], u), lerpf(a[1], b[1], u), lerpf(a[2], b[2], u)]

## Titik dunia dari koordinat trik (depan, kiri, atas) di kerangka awal.
func trick_point(fwd: float, left: float, up: float) -> Vector3:
	var lv := Vector3.UP.cross(_tk_f0)
	return Vector3(_tk_p0.x, 0, _tk_p0.z) + _tk_f0 * fwd + lv * left + Vector3(0, up, 0)

func trick_ball_pos() -> Vector3:
	var b := _tk_sample("ball", trick_t)
	return trick_point(b[0], b[1], b[2])

## Kecepatan bola saat dilepas, dalam dunia.
func trick_exit_vel() -> Vector3:
	var e: Array = _tk["exit"]
	var lv := Vector3.UP.cross(_tk_f0)
	return _tk_f0 * float(e[0]) + lv * float(e[1]) + Vector3(0, float(e[2]), 0)

func trick_progress() -> float:
	return trick_t / float(_tk.get("dur", 1.0)) if trick != "" else 0.0

func _trick_step(dt: float) -> void:
	trick_t += dt
	var dur := float(_tk["dur"])
	var r := _tk_sample("root", minf(trick_t, dur))
	var np := trick_point(r[0], r[1], 0.0)
	var v := (np - global_position) / maxf(dt, 0.001)
	velocity = Vector3(v.x, 0, v.z)
	global_position = np
	rotation.y = _tk_yaw0 + r[2]
	facing = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	_lean_x = lerpf(_lean_x, 0.0, minf(1.0, dt * 10.0))
	_lean_z = lerpf(_lean_z, 0.0, minf(1.0, dt * 10.0))
	model.rotation.x = _lean_x
	model.rotation.z = _lean_z
	if trick_t >= dur:
		trick = ""
		# lanjut berlari searah gerak terakhir supaya animasi lari menyambung
		var ev := Vector3(velocity.x, 0, velocity.z)
		velocity = ev.limit_length(base_speed)
		_prev_speed = velocity.length()

func kick_anim(_spd := 1.5) -> void:
	if tree == null:
		return
	tree.set("parameters/tendang/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	action_t = 0.36

func face_dir(d: Vector3) -> void:
	d.y = 0
	if d.length() > 0.01:
		facing = d.normalized()
		rotation.y = atan2(-facing.x, -facing.z)

## Berputar cepat tapi bertahap ke arah d (dipakai saat mengoper dan membidik), tidak langsung loncat.
func turn_to(d: Vector3, dur := 0.22) -> void:
	d.y = 0
	if d.length() > 0.01:
		_turn_goal = d.normalized()
		_turn_t = dur

func face_toward(p: Vector3) -> void:
	if move_dir.length() < 0.1:
		var d := p - global_position
		d.y = 0
		if d.length() > 0.2:
			_turn_toward(d.normalized(), get_physics_process_delta_time(), 4.0)

func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func _turn_toward(d: Vector3, dt: float, rate: float) -> float:
	var target := atan2(-d.x, -d.z)
	var diff := wrapf(target - rotation.y, -PI, PI)
	var step := clampf(diff, -rate * dt, rate * dt)
	rotation.y += step
	facing = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	_yaw_rate = lerpf(_yaw_rate, step / maxf(dt, 0.001), 0.25)
	return diff

func _physics_process(dt: float) -> void:
	kick_cool = maxf(0.0, kick_cool - dt)
	tackle_cool = maxf(0.0, tackle_cool - dt)
	stun = maxf(0.0, stun - dt)
	action_t = maxf(0.0, action_t - dt)
	if trick != "":
		_trick_step(dt)
		_update_anim(dt)
		return
	var v := Vector3(velocity.x, 0, velocity.z)
	var lean_x_target := 0.0
	var lean_z_target := 0.0
	if slide_t > 0.0:
		slide_t -= dt
		v = facing * lerpf(2.0, 8.5, clampf(slide_t / 0.55, 0.0, 1.0))
		lean_x_target = -0.9
		if slide_t <= 0.0:
			stun = 0.35
	elif dive_t > 0.0:
		dive_t -= dt
		v = Vector3(0, 0, dive_side * 6.0)
		lean_z_target = -dive_side * 1.2
	else:
		var spd := base_speed
		var want := move_dir.limit_length(1.0)
		var sprint_now := sprinting and stamina > 0.05 and want.length() > 0.6
		if sprint_now:
			spd = sprint_speed
			stamina = maxf(0.0, stamina - dt * 0.13)
		else:
			stamina = minf(1.0, stamina + dt * (0.09 if want.length() < 0.3 else 0.05))
		if game != null and game.ball.holder == self:
			spd *= 0.86
		if stun > 0.0 or action_t > 0.2:
			spd *= 0.2
		var target := want * spd
		if _turn_t > 0.0:
			_turn_t -= dt
			_turn_toward(_turn_goal, dt, 17.0)
		elif want.length() > 0.12:
			var cur := v.length()
			var turn_rate := lerpf(13.0, 6.5, clampf(cur / sprint_speed, 0.0, 1.0))
			var diff := _turn_toward(want.normalized(), dt, turn_rate)
			# belok tajam saat kencang: rem dulu, baru berlari ke arah baru
			if absf(diff) > 1.4 and cur > 3.0:
				target *= 0.3
			else:
				target = facing * target.length() * 0.75 + target * 0.25
		else:
			_yaw_rate = lerpf(_yaw_rate, 0.0, 0.2)
		var acc := 12.0 if target.length() > v.length() else 16.0
		if sprint_now:
			acc = 9.0
		v = v.move_toward(target, acc * dt)
		var s_now := v.length()
		var accel := (s_now - _prev_speed) / maxf(dt, 0.001)
		_prev_speed = s_now
		lean_x_target = clampf(accel * 0.012, -0.08, 0.12) + clampf(s_now / 7.3, 0.0, 1.0) * 0.05
		lean_z_target = clampf(-_yaw_rate * s_now * 0.018, -0.22, 0.22)
	_lean_x = lerpf(_lean_x, lean_x_target, minf(1.0, dt * 8.0))
	_lean_z = lerpf(_lean_z, lean_z_target, minf(1.0, dt * 8.0))
	model.rotation.x = _lean_x
	model.rotation.z = _lean_z
	velocity = Vector3(v.x, 0, v.z)
	move_and_slide()
	var p := global_position
	p.y = 0
	var zl := 10.25 if game != null and game.jalanan else 11.2
	var xl := 21.3 if game != null and game.jalanan else 21.5
	p.x = clampf(p.x, -xl, xl)
	p.z = clampf(p.z, -zl, zl)
	global_position = p
	_update_anim(dt)

func _update_anim(dt: float) -> void:
	if tree == null or game == null:
		return
	var s := flat_speed()
	var with_ball: bool = game.ball.holder == self and not game.ball.in_hands
	_ball_w = move_toward(_ball_w, 1.0 if with_ball else 0.0, dt * 5.0)
	var mw := clampf((s - 0.12) / 0.7, 0.0, 1.0)
	if game.celebrate_p == self:
		mw = 0.0
	_move_w = move_toward(_move_w, mw, dt * 6.0)
	var sc_a := _scale_for(LOCO, s)
	var sc_b := _scale_for(LOCO_BOLA, s)
	tree.set("parameters/gerak/blend_position", s)
	tree.set("parameters/bola/blend_position", s)
	tree.set("parameters/ts_gerak/scale", sc_a)
	tree.set("parameters/ts_bola/scale", sc_b)
	tree.set("parameters/pakai_bola/blend_amount", _ball_w)
	tree.set("parameters/bergerak/blend_amount", _move_w)
	if _move_w > 0.001:
		gait_phase = fposmod(gait_phase + dt * lerpf(sc_a, sc_b, _ball_w) / CYCLE, 1.0)
	if s > 6.0 and Settings.quality > 0:
		_dust_t -= dt
		if _dust_t <= 0.0:
			_dust_t = 0.34
			Efek.dust(game, global_position + facing * -0.2)
