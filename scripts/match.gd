extends Node3D
## Satu pertandingan futsal 5 lawan 5 (atau mode latihan menembak).
## Tim 0 (merah, dikendalikan kamu) menyerang ke kanan (+x), tim 1 (biru, komputer) ke kiri.

signal keluar(tujuan: String)

const Pemain = preload("res://scripts/player.gd")
const Bola = preload("res://scripts/ball.gd")
const Lapangan = preload("res://scripts/field.gd")
const Efek = preload("res://scripts/fx.gd")
const Hud = preload("res://scripts/hud.gd")
const IconButton = preload("res://scripts/icon_button.gd")

const HX := 20.0
const HZ := 10.0
const GOAL_HW := 1.5
const GOAL_H := 2.0
const HALF_TIME := 300.0

# posisi dasar tiap peran dalam bingkai tim (x maju ke gawang lawan), [bertahan, menyerang]
const DEF_POS := [Vector2(-19.0, 0.0), Vector2(-13.5, 0.0), Vector2(-9.0, -5.0), Vector2(-9.0, 5.0), Vector2(-4.0, 0.0)]
const ATT_POS := [Vector2(-19.0, 0.0), Vector2(-5.0, 0.0), Vector2(3.0, -6.5), Vector2(3.0, 6.5), Vector2(11.0, 0.0)]
const KICKOFF_POS := [Vector2(-19.0, 0.0), Vector2(-11.0, 0.0), Vector2(-5.5, -5.5), Vector2(-5.5, 5.5), Vector2(-0.7, 0.0)]

var practice := false
var auto := false            # tes otomatis: kedua tim dikendalikan komputer
var teams := [
	{"nama": "MRH", "jersey": Color("c8102e"), "celana": Color("f4f4f4"), "kaos": Color("c8102e"), "gk": Color("1fa34a")},
	{"nama": "BRU", "jersey": Color("1f5fd1"), "celana": Color("10213f"), "kaos": Color("1f5fd1"), "gk": Color("f2b705")},
]
var players := []
var team_players := [[], []]
var ball
var hud
var cam: Camera3D
var cam_focus := Vector3.ZERO
var human = null
var score := [0, 0]
var shots := 0
var clock := HALF_TIME
var half := 1
var state := "kickoff"
var state_t := 0.0
var setpiece_taker = null
var pass_target = null
var celebrate_p = null
var last_scorer := 0
var charge := -1.0
var marker_tri: MeshInstance3D
var marker_ring: MeshInstance3D
var rng := RandomNumberGenerator.new()
var ai_t := 0.0
var shot_eval := {}
var _t := 0.0
var _pause_panel: Control
var _end_panel: Control
var _layer: CanvasLayer
var log_goals := []
var _last_kick := ""

func _ready() -> void:
	rng.randomize()
	Efek.enabled = true
	Lapangan.build(self, Settings.quality)
	cam = Camera3D.new()
	cam.fov = 37.0
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	ball = Bola.new()
	add_child(ball)
	ball.setup()
	_spawn_teams()
	_markers()
	_layer = CanvasLayer.new()
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	hud = Hud.new()
	_layer.add_child(hud)
	hud.game = self
	hud.aksi_tekan.connect(_on_press)
	hud.aksi_lepas.connect(_on_release)
	hud.jeda_ditekan.connect(toggle_pause)
	if practice:
		_practice_reset()
	else:
		start_kickoff(0)
	cam_focus = Vector3.ZERO
	_update_camera(1.0)

# ------------------------------------------------------------------ penyiapan
func _spawn_teams() -> void:
	for t in 2:
		for r in 5:
			if practice and not ((t == 0 and r == 4) or (t == 1 and r == 0)):
				continue
			var p = Pemain.new()
			add_child(p)
			var c: Dictionary = teams[t]
			var jersey: Color = c["gk"] if r == 0 else c["jersey"]
			var socks: Color = c["gk"] if r == 0 else c["kaos"]
			p.setup(self, t, r, {"Jersey": jersey, "Kaos kaki": socks, "Celana": c["celana"]})
			if t == 1:
				p.base_speed *= 0.97
			players.append(p)
			team_players[t].append(p)
			var kp: Vector2 = KICKOFF_POS[r]
			p.global_position = Vector3(kp.x * attack_sign(t), 0, kp.y)
	if not auto:
		human = role_of(0, 4)

func _markers() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("ffe14a")
	marker_tri = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.0
	cm.height = 0.32
	cm.radial_segments = 3
	cm.rings = 1
	marker_tri.mesh = cm
	marker_tri.material_override = m
	marker_tri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker_tri)
	marker_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.62
	tm.rings = 32
	tm.ring_segments = 4
	marker_ring.mesh = tm
	var rm := m.duplicate()
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1.0, 0.88, 0.29, 0.75)
	marker_ring.material_override = rm
	marker_ring.scale = Vector3(1, 0.05, 1)
	marker_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker_ring)

# ------------------------------------------------------------------ bantuan
func attack_sign(t: int) -> float:
	return 1.0 if t == 0 else -1.0

func role_of(t: int, r: int):
	for p in team_players[t]:
		if p.role == r:
			return p
	return null

func gk_of(t: int):
	return role_of(t, 0)

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func screen_pos(p: Vector3) -> Vector2:
	return cam.unproject_position(p)

func in_area(p: Vector3, t: int) -> bool:
	var gx := -HX * attack_sign(t)
	return absf(p.x - gx) < 6.2 and absf(p.z) < 7.6

func is_locked(p) -> bool:
	return (state == "setpiece" or state == "kickoff") and p == setpiece_taker

func wants_action_hint() -> bool:
	return human != null and is_locked(human) and state_t > 0.6

func has_possession(t: int) -> bool:
	if ball.holder != null:
		return ball.holder.team == t
	return ball.last_team == t and ball.linear_velocity.length() > 2.5

func openness(pos: Vector3, t: int) -> float:
	var best := 99.0
	for o in team_players[1 - t]:
		best = minf(best, flat_dist(o.global_position, pos))
	return best

func lane_free(a: Vector3, b: Vector3, t: int) -> float:
	var best := 99.0
	var ab := b - a
	ab.y = 0
	var l2 := ab.length_squared()
	if l2 < 0.01:
		return best
	for o in team_players[1 - t]:
		var ap: Vector3 = o.global_position - a
		ap.y = 0
		var u := clampf(ap.dot(ab) / l2, 0.0, 1.0)
		var closest := a + ab * u
		best = minf(best, flat_dist(closest, o.global_position))
	return best

func formation(p) -> Vector3:
	var s := attack_sign(p.team)
	var b: Vector3 = ball.global_position
	var bx := b.x * s
	var k := 1.0 if has_possession(p.team) else 0.0
	var d: Vector2 = DEF_POS[p.role]
	var a: Vector2 = ATT_POS[p.role]
	var x := lerpf(d.x, a.x, k) + bx * 0.38
	var z := lerpf(d.y, a.y, k) + b.z * 0.3
	if p.role == 4 and k < 0.5:
		x = minf(x, bx - 1.5)
	x = clampf(x, -17.5, 17.0)
	z = clampf(z, -8.8, 8.8)
	return Vector3(x * s, 0, z)

func go_to(p, target: Vector3, urgency := 1.0, sprint := false) -> void:
	var to: Vector3 = target - p.global_position
	to.y = 0
	var d := to.length()
	if d < 0.35:
		p.move_dir = Vector3.ZERO
		p.sprinting = false
		p.face_toward(ball.global_position)
		return
	p.move_dir = to / d * clampf(d / 1.6, 0.25, 1.0) * urgency
	p.sprinting = sprint and d > 2.5

# ------------------------------------------------------------------ alur pertandingan
func start_kickoff(team: int) -> void:
	state = "kickoff"
	state_t = 0.0
	celebrate_p = null
	charge = -1.0
	pass_target = null
	for p in players:
		var kp: Vector2 = KICKOFF_POS[p.role]
		p.global_position = Vector3(kp.x * attack_sign(p.team), 0, kp.y)
		p.velocity = Vector3.ZERO
		p.move_dir = Vector3.ZERO
		p.stun = 0.0
		p.face_dir(Vector3(attack_sign(p.team), 0, 0))
	ball.place(Vector3.ZERO)
	var taker = role_of(team, 4)
	taker.global_position = Vector3(-attack_sign(team) * 0.62, 0, 0)
	var opp = role_of(1 - team, 4)
	opp.global_position = Vector3(attack_sign(team) * 3.4, 0, 0)
	_give(taker)
	setpiece_taker = taker

func _end_half() -> void:
	if half == 1:
		state = "half"
		state_t = 0.0
		hud.show_msg("Babak 2", Color.WHITE, 2.6)
	else:
		state = "end"
		state_t = 0.0
		var col: Color = Color.WHITE
		if score[0] != score[1]:
			col = teams[0 if score[0] > score[1] else 1]["jersey"]
		hud.show_msg("Selesai", col, 99.0)
		var winner = null
		if score[0] > score[1]:
			for p in team_players[0]:
				if p.role == 4:
					winner = p
		if winner != null:
			celebrate_p = winner
			winner.play_once("selebrasi")
			Efek.confetti(self, winner.global_position)
		_show_end_panel()

func _goal(team: int) -> void:
	score[team] += 1
	last_scorer = team
	log_goals.append("gol tim%d: %s, kiper %s" % [team, _last_kick, str(shot_eval.get(ball.shot_id, "tidak sempat"))])
	state = "goal"
	state_t = 0.0
	charge = -1.0
	var scorer = ball.last_touch
	if scorer == null or scorer.team != team:
		scorer = role_of(team, 4)
	if scorer == null:
		scorer = team_players[team][0]
	celebrate_p = scorer
	scorer.move_dir = Vector3.ZERO
	scorer.velocity = Vector3.ZERO
	scorer.face_dir(Vector3(0, 0, 1))
	scorer.play_once("selebrasi")
	Efek.confetti(self, scorer.global_position)
	Efek.kick_flash(self, ball.global_position)
	hud.show_msg("GOL!", teams[team]["jersey"], 2.8)

func _setpiece(team: int, kind: String, pos: Vector3) -> void:
	state = "setpiece"
	state_t = 0.0
	charge = -1.0
	pass_target = null
	ball.place(pos)
	var taker = null
	if kind == "gawang":
		taker = gk_of(team)
		var gx := -HX * attack_sign(team) + attack_sign(team) * 1.2
		taker.global_position = Vector3(gx, 0, 0)
		taker.face_dir(Vector3(attack_sign(team), 0, 0))
		_keeper_hold(taker)
	else:
		var bd := 999.0
		for p in team_players[team]:
			if p.role == 0:
				continue
			var d := flat_dist(p.global_position, pos)
			if d < bd:
				bd = d
				taker = p
		var inward := Vector3(-signf(pos.x) * (1.0 if kind == "sudut" else 0.0), 0, -signf(pos.z))
		if kind == "samping":
			inward = Vector3(attack_sign(team) * 0.35, 0, -signf(pos.z)).normalized()
		taker.global_position = pos - inward.normalized() * 0.62
		taker.face_dir(inward)
		taker.velocity = Vector3.ZERO
		_give(taker)
	setpiece_taker = taker
	for o in team_players[1 - team]:
		var off: Vector3 = o.global_position - pos
		off.y = 0
		if off.length() < 4.0:
			var np := pos + (off.normalized() if off.length() > 0.1 else Vector3(0, 0, -signf(pos.z))) * 4.2
			o.global_position = Vector3(clampf(np.x, -19.5, 19.5), 0, clampf(np.z, -9.5, 9.5))
	if team == 0 and taker.role != 0 and not auto:
		human = taker

func _start_play() -> void:
	if state == "setpiece" or state == "kickoff":
		state = "play"
		state_t = 0.0
		setpiece_taker = null

func _practice_reset() -> void:
	state = "setpiece"
	state_t = 0.0
	celebrate_p = null
	var z := rng.randf_range(-5.0, 5.0)
	var pos := Vector3(rng.randf_range(4.0, 9.0), 0, z)
	ball.place(pos)
	human.global_position = pos - Vector3(0.62, 0, 0)
	human.face_dir(Vector3(1, 0, 0))
	human.velocity = Vector3.ZERO
	_give(human)
	setpiece_taker = null
	state = "play"
	var gk = gk_of(1)
	gk.global_position = Vector3(HX - 0.8, 0, 0)

func _give(p) -> void:
	ball.holder = p
	ball.in_hands = false
	ball.last_touch = p
	ball.last_team = p.team
	pass_target = null
	if p.team == 0 and p.role != 0 and not auto and not practice:
		if human != p and human != null:
			human.move_dir = Vector3.ZERO
			human.sprinting = false
		human = p

func _keeper_hold(gk) -> void:
	ball.holder = gk
	ball.in_hands = true
	ball.last_touch = gk
	ball.last_team = gk.team
	gk.hold_t = 0.0
	gk.move_dir = Vector3.ZERO
	pass_target = null

# ------------------------------------------------------------------ input kamu
func _on_press(n: String) -> void:
	if human == null or get_tree().paused:
		return
	if not (state == "play" or state == "setpiece" or state == "kickoff"):
		return
	var has: bool = ball.holder == human and not ball.in_hands
	match n:
		"tendang":
			if has:
				charge = 0.0
			elif not is_locked(human):
				try_tackle(human, false)
		"oper":
			if has:
				do_pass(human, aim_dir(human), "biasa")
			elif not practice:
				switch_player()
		"terobos":
			if not has and not is_locked(human) and state == "play":
				slide(human)

func _on_release(n: String, lama: float) -> void:
	if human == null or get_tree().paused:
		return
	match n:
		"tendang":
			if charge >= 0.0 and ball.holder == human:
				shoot(human, charge)
			charge = -1.0
		"terobos":
			if ball.holder == human and not ball.in_hands:
				do_pass(human, aim_dir(human), "lambung" if lama > 0.35 else "terobos")

func aim_dir(p) -> Vector3:
	if p == human and hud != null and hud.joy.length() > 0.2:
		return Vector3(hud.joy.x, 0, hud.joy.y).normalized()
	if p == human:
		var kb := _keyboard_dir()
		if kb.length() > 0.2:
			return kb
	return p.facing

func _keyboard_dir() -> Vector3:
	var x := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var z := float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	var v := Vector3(x, 0, z)
	return v.normalized() if v.length() > 0.1 else Vector3.ZERO

func switch_player() -> void:
	var best = null
	var bd := 999.0
	for p in team_players[0]:
		if p == human or p.role == 0:
			continue
		var d := flat_dist(p.global_position, ball.global_position)
		if d < bd:
			bd = d
			best = p
	if best != null:
		if human != null:
			human.move_dir = Vector3.ZERO
			human.sprinting = false
		human = best

func _human_control(dt: float) -> void:
	if human == null:
		return
	var dir := Vector3.ZERO
	if hud.joy.length() > 0.05:
		dir = Vector3(hud.joy.x, 0, hud.joy.y)
	else:
		dir = _keyboard_dir()
	human.sprinting = hud.is_down("lari") or Input.is_physical_key_pressed(KEY_SHIFT)
	if is_locked(human) or human == celebrate_p:
		if dir.length() > 0.2 and human == setpiece_taker:
			human.face_dir(dir)
		human.move_dir = Vector3.ZERO
	else:
		human.move_dir = dir
		if dir.length() < 0.1:
			human.face_toward(ball.global_position)
	if charge >= 0.0:
		charge = minf(1.0, charge + dt * 1.15)

# ------------------------------------------------------------------ aksi
func shoot(p, power: float, aim_z := 0.0, ai := false) -> void:
	var s := attack_sign(p.team)
	var from: Vector3 = ball.global_position
	var tz := aim_z
	var stick := aim_dir(p)
	if not ai:
		tz = clampf(stick.z * 1.7, -1.3, 1.3)
	var target := Vector3(HX * s + s * 0.3, 0, tz)
	var to := target - from
	to.y = 0
	var dist := to.length()
	var dir := to.normalized()
	if not ai:
		var face: Vector3 = p.facing
		match Settings.assist:
			1:
				dir = (dir + face).normalized() if dir.dot(face) > -0.5 else dir
			2:
				dir = face
	var err := rng.randfn(0.0, 0.025 + 0.05 * power + (0.05 if ai else 0.0))
	dir = dir.rotated(Vector3.UP, err)
	var spd := lerpf(13.0, 27.0, power)
	var vy := lerpf(0.8, 3.4, power) * clampf(dist / 14.0, 0.45, 1.15)
	_start_play()
	ball.kick(dir * spd + Vector3(0, vy, 0), p)
	_last_kick = "tembak tim%d peran%d jarak%.1f kecepatan%.1f" % [p.team, p.role, dist, spd]
	p.kick_anim(1.6)
	Efek.kick_flash(self, from)
	shot_eval.clear()
	pass_target = null
	if practice:
		shots += 1

func best_mate(p, dir: Vector3):
	var best = null
	var bs := -999.0
	var pos: Vector3 = p.global_position
	for m in team_players[p.team]:
		if m == p:
			continue
		var to: Vector3 = m.global_position - pos
		to.y = 0
		var d := to.length()
		if d < 1.5:
			continue
		var dot := to.normalized().dot(dir) if dir.length() > 0.1 else 0.5
		var adv: float = (m.global_position.x - pos.x) * attack_sign(p.team)
		var sc := dot * 2.4 - absf(d - 8.0) * 0.07 + minf(lane_free(pos, m.global_position, p.team), 4.0) * 0.35 + adv * 0.04
		if m.role == 0:
			sc -= 1.6
		if sc > bs:
			bs = sc
			best = m
	return best

func do_pass(p, dir: Vector3, kind: String) -> void:
	var from: Vector3 = ball.global_position
	if ball.in_hands:
		ball.in_hands = false
		from = p.global_position + p.facing * 0.6 + Vector3(0, 0.3, 0)
		ball.global_position = from
	var mate = best_mate(p, dir)
	_start_play()
	if mate == null:
		ball.kick(dir.normalized() * 12.0 + Vector3(0, 0.4, 0), p)
		p.kick_anim(1.5)
		return
	var target: Vector3 = mate.global_position
	var mv := Vector3(mate.velocity.x, 0, mate.velocity.z)
	if kind == "terobos":
		target += Vector3(attack_sign(p.team), 0, 0) * 3.5 + mv * 0.5
	var vel: Vector3
	if kind == "lambung":
		var dd := flat_dist(target, from)
		var t := clampf(dd / 12.0, 0.6, 1.7)
		vel = (target - from) / t
		vel.y = 0.5 * 9.8 * t
	else:
		var d0 := flat_dist(target, from)
		var spd := clampf(7.5 + d0 * 0.75, 9.0, 19.0)
		target += mv * (d0 / spd) * 0.8
		vel = target - from
		vel.y = 0
		vel = vel.normalized() * spd
		vel.y = 0.35
	p.face_dir(vel)
	ball.kick(vel, p)
	_last_kick = "oper %s tim%d" % [kind, p.team]
	p.kick_anim(1.5)
	pass_target = mate

func try_tackle(p, ai: bool) -> void:
	if p.tackle_cool > 0.0 or p.stun > 0.0:
		return
	p.tackle_cool = 1.3 if ai else 0.7
	p.kick_anim(1.8)
	var c = ball.holder
	var d := flat_dist(p.global_position + p.facing * 0.4, ball.global_position)
	if c == null:
		if d < 1.2 and ball.global_position.y < 0.8:
			ball.kick(p.facing * 9.0 + Vector3(0, 0.6, 0), p)
		return
	if c.team == p.team or ball.in_hands:
		return
	if d < 1.5:
		var chance := 0.3 if ai else 0.55
		if rng.randf() < chance:
			ball.holder = null
			ball.kick(p.facing * 3.0 + Vector3(0, 0.2, 0), p)
			p.kick_cool = 0.0
			c.stun = 0.6
		else:
			p.stun = 0.3

func slide(p) -> void:
	if p.tackle_cool > 0.0 or p.stun > 0.0:
		return
	p.tackle_cool = 1.8
	p.slide_t = 0.55

# ------------------------------------------------------------------ otak komputer
func _ai(dt: float) -> void:
	ai_t -= dt
	var think := ai_t <= 0.0
	if think:
		ai_t = 0.22
	var chasers := [_chaser(0), _chaser(1)]
	for p in players:
		if p == human or p.role == 0:
			continue
		if p == celebrate_p:
			p.move_dir = Vector3.ZERO
			continue
		_ai_player(p, think, chasers[p.team])

func _chaser(t: int):
	var best = null
	var bd := 999.0
	for p in team_players[t]:
		if p.role == 0:
			continue
		var d := flat_dist(p.global_position, ball.global_position)
		if d < bd:
			bd = d
			best = p
	if t == 0 and human != null and best != human:
		var hd := flat_dist(human.global_position, ball.global_position)
		if hd < bd + 3.0:
			return human
	return best

func _ai_player(p, think: bool, chaser) -> void:
	if is_locked(p):
		p.move_dir = Vector3.ZERO
		if state_t > 1.1 and think:
			_ai_setpiece(p)
		return
	if state == "kickoff":
		var kp: Vector2 = KICKOFF_POS[p.role]
		go_to(p, Vector3(kp.x * attack_sign(p.team), 0, kp.y), 0.6)
		return
	if state == "setpiece":
		go_to(p, formation(p), 0.7)
		return
	if ball.holder == p:
		if think:
			_ai_carrier(p)
		return
	if pass_target == p and ball.holder == null:
		go_to(p, _intercept(p), 1.0, true)
		return
	if not has_possession(p.team) and chaser == p:
		var target: Vector3 = ball.global_position
		if ball.holder != null:
			target = ball.holder.global_position + ball.holder.facing * 0.6
		go_to(p, target, 1.0, flat_dist(p.global_position, target) > 4.0)
		if think and ball.holder != null and ball.holder.team != p.team and flat_dist(p.global_position, ball.global_position) < 1.5 and rng.randf() < 0.45:
			try_tackle(p, true)
		return
	go_to(p, formation(p), 0.62, false)

func _intercept(p) -> Vector3:
	var b: Vector3 = ball.global_position
	var v: Vector3 = ball.linear_velocity
	v.y = 0
	if v.length() < 1.0:
		return b
	var best := b
	for i in range(1, 12):
		var t := i * 0.12
		var bp := b + v * t
		if flat_dist(p.global_position, bp) / p.base_speed <= t:
			return bp
		best = bp
	return best

func _ai_setpiece(p) -> void:
	var dir := Vector3(attack_sign(p.team), 0, -signf(p.global_position.z) * 0.5).normalized()
	if state == "kickoff":
		dir = Vector3(-attack_sign(p.team), 0, rng.randf_range(-1.0, 1.0)).normalized()
	do_pass(p, dir, "biasa")

func _ai_carrier(p) -> void:
	var s := attack_sign(p.team)
	var pos: Vector3 = p.global_position
	var goal := Vector3(HX * s, 0, 0)
	var dg := flat_dist(pos, goal)
	var press := openness(pos, p.team)
	var lane := lane_free(pos, goal, p.team)
	if dg < 12.0 and (lane > 1.6 or dg < 6.0) and rng.randf() < 0.42:
		var power := clampf(0.35 + dg / 22.0, 0.35, 0.95)
		shoot(p, power, rng.randf_range(-1.2, 1.2), true)
		return
	if (press < 2.3 and rng.randf() < 0.7) or rng.randf() < 0.1:
		var m = best_mate(p, (goal - pos).normalized())
		if m != null and lane_free(pos, m.global_position, p.team) > 1.2:
			do_pass(p, (m.global_position - pos).normalized(), "terobos" if rng.randf() < 0.25 else "biasa")
			return
	var dir := (goal - pos).normalized()
	for o in team_players[1 - p.team]:
		var off: Vector3 = pos - o.global_position
		off.y = 0
		var d := off.length()
		if d < 3.2 and d > 0.01:
			dir += off.normalized() * (3.2 - d) * 0.55
	if absf(pos.z) > 7.5:
		dir.z -= signf(pos.z) * 0.9
	p.move_dir = dir.normalized()
	p.sprinting = press > 3.0 and p.stamina > 0.4

func _keepers(dt: float) -> void:
	for t in 2:
		var gk = gk_of(t)
		if gk == null:
			continue
		var s := attack_sign(t)
		var gx := -HX * s
		var b: Vector3 = ball.global_position
		var bv: Vector3 = ball.linear_velocity
		if ball.holder == gk:
			gk.move_dir = Vector3.ZERO
			gk.hold_t += dt
			if gk.hold_t > (1.6 if state == "setpiece" else 1.1):
				var m = best_mate(gk, Vector3(s, 0, 0))
				var dir := Vector3(s, 0, 0)
				if m != null:
					dir = (m.global_position - gk.global_position).normalized()
				do_pass(gk, dir, "biasa")
			continue
		var depth := clampf((20.0 - absf(b.x - gx)) / 20.0, 0.0, 1.0)
		var home := Vector3(gx + s * (0.6 + depth * 1.4), 0, clampf(b.z * 0.28, -1.1, 1.1))
		var threat := false
		var toward := -bv.x * s
		if ball.holder == null and toward > 4.0 and absf(bv.x) > 0.1:
			var t_hit := absf(b.x - gx) / absf(bv.x)
			if t_hit < 1.4:
				var pz := b.z + bv.z * t_hit
				var py := b.y + bv.y * t_hit - 4.9 * t_hit * t_hit
				if absf(pz) < GOAL_HW + 0.6 and py < GOAL_H + 0.5:
					threat = true
					home = Vector3(gx + s * 0.5, 0, clampf(pz, -1.4, 1.4))
					if flat_dist(gk.global_position, b) < 2.0:
						_keeper_save(gk, pz, b, bv)
		if not threat and ball.holder == null and bv.length() < 7.0 and in_area(b, t) and flat_dist(gk.global_position, b) < 4.5:
			home = b
		if not threat and ball.holder != null and ball.holder.team != t and in_area(b, t) and flat_dist(gk.global_position, b) < 3.0:
			home = b
			if flat_dist(gk.global_position, b) < 1.4 and rng.randf() < 0.04:
				ball.holder.stun = 0.4
				_keeper_hold(gk)
				continue
		go_to(gk, home, 1.0, threat)
		gk.face_toward(b)

func _keeper_save(gk, pz: float, b: Vector3, bv: Vector3) -> void:
	var key: int = ball.shot_id
	if shot_eval.has(key):
		return
	var spd := bv.length()
	var reach_need := absf(pz - gk.global_position.z)
	var chance := clampf(1.38 - spd / 34.0 - reach_need / 2.9, 0.22, 0.95)
	if practice:
		chance *= 0.8
	var saved := rng.randf() < chance
	shot_eval[key] = saved
	var side := signf(pz - gk.global_position.z)
	if reach_need > 0.7:
		gk.dive_t = 0.45
		gk.dive_side = side
	if not saved:
		return
	var s := attack_sign(gk.team)
	if spd < 16.0 and b.y < 2.0:
		_keeper_hold(gk)
	else:
		ball.kick(Vector3(s * rng.randf_range(3.0, 6.0), rng.randf_range(1.5, 3.5), (side if side != 0.0 else 1.0) * rng.randf_range(3.0, 7.0)), gk)
	Efek.kick_flash(self, b)

func _ball_rules() -> void:
	var b: Vector3 = ball.global_position
	if ball.holder == null and not ball.in_hands:
		var best = null
		var bd := 9.0
		for p in players:
			if p.kick_cool > 0.0 or p.stun > 0.0 or p == celebrate_p:
				continue
			var d := flat_dist(p.global_position + p.facing * 0.25, b)
			var is_gk: bool = p.role == 0 and in_area(b, p.team)
			var reach := 1.05 if is_gk else 0.8
			var hmax := 2.1 if is_gk else 0.75
			if p.slide_t > 0.0:
				reach = 1.2
			if d < reach and b.y < hmax and d < bd:
				var rel: float = (ball.linear_velocity - p.velocity).length()
				if rel < (15.0 if is_gk else 12.5):
					best = p
					bd = d
				elif d < 0.5 and not is_gk:
					ball.linear_velocity = ball.linear_velocity * 0.4 + Vector3(rng.randf_range(-2.0, 2.0), 1.5, rng.randf_range(-2.0, 2.0))
					p.kick_cool = 0.3
		if best != null:
			if best.role == 0 and in_area(b, best.team):
				_keeper_hold(best)
			elif best.slide_t > 0.0:
				ball.kick(best.facing * 7.0 + Vector3(0, 0.5, 0), best)
			else:
				_give(best)
	elif ball.holder != null and not ball.in_hands:
		for p in players:
			if p.slide_t > 0.0 and p.team != ball.holder.team and flat_dist(p.global_position + p.facing * 0.6, b) < 1.0:
				var c = ball.holder
				if rng.randf() < 0.75:
					ball.kick(p.facing * 7.0 + Vector3(0, 0.5, 0), p)
					c.stun = 0.7
				p.slide_t = 0.0
	if state != "play":
		return
	if absf(b.x) > HX + 0.12:
		var side := signf(b.x)
		if absf(b.z) < GOAL_HW - 0.06 and b.y < GOAL_H - 0.06:
			if practice:
				score[0] += 1 if side > 0 else 0
				hud.show_msg("GOL!", teams[0]["jersey"], 1.4)
				Efek.confetti(self, Vector3(HX - 2.0, 0, 0))
				state = "reset"
				state_t = 0.0
				return
			_goal(0 if side > 0 else 1)
			return
		if practice:
			state = "reset"
			state_t = 0.0
			return
		var def_team := 0 if side < 0 else 1
		if ball.last_team == def_team:
			_setpiece(1 - def_team, "sudut", Vector3(side * (HX - 0.25), 0, signf(b.z) * (HZ - 0.25)))
		else:
			_setpiece(def_team, "gawang", Vector3(side * (HX - 1.2), 0, 0))
	elif absf(b.z) > HZ + 0.12:
		if practice:
			state = "reset"
			state_t = 0.0
			return
		var t: int = 1 - ball.last_team if ball.last_team >= 0 else 0
		_setpiece(t, "samping", Vector3(clampf(b.x, -HX + 0.6, HX - 0.6), 0, signf(b.z) * (HZ - 0.1)))

# ------------------------------------------------------------------ putaran utama
func _physics_process(dt: float) -> void:
	_t += dt
	state_t += dt
	match state:
		"play", "setpiece", "kickoff":
			if not practice and state != "kickoff":
				clock -= dt
				if clock <= 0.0:
					clock = 0.0
					_end_half()
					return
			_human_control(dt)
			_ai(dt)
			_keepers(dt)
			_ball_rules()
		"goal":
			for p in players:
				p.move_dir = Vector3.ZERO
			if state_t > 3.3:
				start_kickoff(1 - last_scorer)
		"half":
			for p in players:
				p.move_dir = Vector3.ZERO
			if state_t > 3.0:
				half = 2
				clock = HALF_TIME
				start_kickoff(1)
		"reset":
			_human_control(dt)
			_keepers(dt)
			if state_t > 1.3:
				_practice_reset()
		"end":
			for p in players:
				p.move_dir = Vector3.ZERO

func _process(dt: float) -> void:
	_update_camera(dt)
	_update_markers()

func _update_camera(dt: float) -> void:
	var b: Vector3 = ball.global_position
	var focus := Vector3(clampf(b.x, -12.5, 12.5), 0, clampf(b.z * 0.35, -3.0, 3.0))
	# kamera menyusul dengan pegas halus, tidak menyentak saat bola ditendang
	var k := 1.0 - exp(-dt * 2.2)
	cam_focus = cam_focus.lerp(focus, k)
	cam.global_position = cam_focus + Vector3(0, 12.0, 16.5)
	cam.look_at(cam_focus + Vector3(0, 0.4, -1.2), Vector3.UP)

func _update_markers() -> void:
	var show: bool = human != null and state != "end"
	marker_tri.visible = show
	marker_ring.visible = show
	if show:
		marker_tri.global_position = human.global_position + Vector3(0, 2.25 + 0.07 * sin(_t * 5.0), 0)
		marker_ring.global_position = human.global_position + Vector3(0, 0.03, 0)

# ------------------------------------------------------------------ jeda dan selesai
func toggle_pause() -> void:
	if state == "end":
		return
	var p := not get_tree().paused
	get_tree().paused = p
	if p:
		_pause_panel = _panel([["main", Color("1fa34a"), toggle_pause], ["ulang", Color("1f7ae0"), _restart], ["rumah", Color("c8102e"), _quit]])
	elif _pause_panel != null:
		_pause_panel.queue_free()
		_pause_panel = null

func _show_end_panel() -> void:
	_end_panel = _panel([["ulang", Color("1f7ae0"), _restart], ["rumah", Color("c8102e"), _quit]])

func _panel(items: Array) -> Control:
	var vs := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.size = vs
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.size = vs
	root.add_child(dim)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	root.add_child(row)
	for it in items:
		var b = IconButton.new()
		b.kind = it[0]
		b.bg = it[1]
		b.custom_minimum_size = Vector2(130, 130) * Settings.button_scale
		b.pressed.connect(it[2])
		row.add_child(b)
	_layer.add_child(root)
	row.position = (vs - row.get_combined_minimum_size()) * 0.5 + Vector2(0, 60)
	return root

func _restart() -> void:
	get_tree().paused = false
	keluar.emit("ulang" if not practice else "ulang_latihan")

func _quit() -> void:
	get_tree().paused = false
	keluar.emit("menu")
