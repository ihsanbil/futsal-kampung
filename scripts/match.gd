extends Node3D
## Satu pertandingan atau satu sesi latihan.
## mode "laga": 5 lawan 5 (karier atau tanding cepat), adu penalti bila laga gugur berakhir seri.
## mode "tembak": 10 tembakan ke gawang, pojok bernilai 2. mode "penalti": 5 penalti.
## mode "oper": 60 detik mengoper ke rekan yang bercahaya.
## Tim 0 (kamu) menyerang ke kanan (+x), tim 1 ke kiri.

signal keluar(tujuan: String)

const Pemain = preload("res://scripts/player.gd")
const Bola = preload("res://scripts/ball.gd")
const Lapangan = preload("res://scripts/field.gd")
const Wasit = preload("res://scripts/referee.gd")
const Suara = preload("res://scripts/suara.gd")
const TrikData = preload("res://scripts/trik_data.gd")
const Efek = preload("res://scripts/fx.gd")
const Hud = preload("res://scripts/hud.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const UI = preload("res://scripts/ui.gd")

const HX := 20.0
const HZ := 10.0
const GOAL_HW := 1.5
const GOAL_H := 2.0
const SPOT := 6.0

const DEF_POS := [Vector2(-19.0, 0.0), Vector2(-13.5, 0.0), Vector2(-9.0, -5.0), Vector2(-9.0, 5.0), Vector2(-4.0, 0.0)]
const ATT_POS := [Vector2(-19.0, 0.0), Vector2(-5.0, 0.0), Vector2(3.0, -6.5), Vector2(3.0, 6.5), Vector2(11.0, 0.0)]
const KICKOFF_POS := [Vector2(-19.0, 0.0), Vector2(-11.0, 0.0), Vector2(-5.5, -5.5), Vector2(-5.5, 5.5), Vector2(-0.7, 0.0)]
const OPER_POS := [Vector2(-19.0, 0.0), Vector2(-9.0, 0.0), Vector2(-2.0, -6.0), Vector2(-2.0, 6.0), Vector2(5.0, 0.0)]

var cfg := {}
var mode := "laga"
var auto := false
var practice := false
var teams := []
var players := []
var team_players := [[], []]
var ball
var hud
var cam: Camera3D
var cam_focus := Vector3.ZERO
var human = null
var score := [0, 0]
var pen := [0, 0]
var pen_kicks := [0, 0]
var shots := 0
var drill_score := 0
var clock := 180.0
var half_time := 180.0
var half := 1
var state := "kickoff"
var state_t := 0.0
var setpiece_taker = null
var pass_target = null
var oper_target = null
var celebrate_p = null
var last_scorer := 0
var charge := -1.0
var marker_tri: MeshInstance3D
var marker_ring: MeshInstance3D
var target_ring: MeshInstance3D
var rng := RandomNumberGenerator.new()
var ai_t := 0.0
var shot_eval := {}
var stats := {"gol": 0, "gol_jauh": 0, "oper": 0, "rebut": 0}
var log_goals := []
var _last_kick := ""
var _last_kicker = null
var _last_kind := ""
var _shot_far := false
var _kick_team := 0
var _t := 0.0
var _pause_panel: Control
var _end_panel: Control
var _layer: CanvasLayer
var _ended := false
var suara
var wasit = null
var fouls := [0, 0]
var cards := {}
var _foul_next := {}
var _post_cool := 0.0
var _sp_kind := ""
# gocek dan gaya jalanan
const GAYA_MAX := 1000
const TRIK_NAMA := {"trik_stepover": "Step-over", "trik_elastico": "Elastico", "trik_roulette": "Roulette",
	"trik_tarikbalik": "Tarik balik", "trik_geser": "Geser", "trik_kolong": "Kolong", "trik_angkat": "Angkat bola"}
const TRIK_POIN := {"trik_stepover": 100, "trik_elastico": 150, "trik_roulette": 180, "trik_tarikbalik": 90,
	"trik_geser": 110, "trik_kolong": 250, "trik_angkat": 300}
var jalanan := false
var gaya := [0, 0]
var combo := [0, 0]
var _combo_t := [-9.0, -9.0]
var jurus := [false, false]
var _tricking := {}
var _sisi := 1.0
var trik_count := [0, 0]
var jurus_shot := false

func _init(c := {}) -> void:
	cfg = c

func _ready() -> void:
	rng.randomize()
	mode = String(cfg.get("mode", "laga"))
	auto = bool(cfg.get("auto", auto))
	practice = mode != "laga"
	jalanan = mode == "laga" and bool(cfg.get("jalanan", false))
	teams = cfg.get("tim", [])
	if teams.size() < 2:
		teams = [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 0, rng))]
	half_time = float(cfg.get("babak_detik", Settings.half_minutes * 60.0))
	clock = half_time
	if mode == "oper":
		clock = 60.0
	Efek.enabled = true
	Lapangan.build(self, Settings.quality, String(cfg.get("lapangan", "arena")))
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 40.0
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	ball = Bola.new()
	add_child(ball)
	ball.setup()
	_spawn_teams()
	suara = Suara.new()
	add_child(suara)
	if mode == "laga" and not jalanan:
		wasit = Wasit.new()
		add_child(wasit)
		wasit.setup(self)
		suara.ambience(String(cfg.get("lapangan", "arena")))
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
	match mode:
		"tembak":
			_drill_reset()
		"penalti":
			_drill_reset()
		"oper":
			_oper_reset()
			state = "play"
		_:
			start_kickoff(0)
	_update_camera(1.0)

# ------------------------------------------------------------------ penyiapan
func _roles_for(t: int) -> Array:
	match mode:
		"tembak", "penalti":
			return [4] if t == 0 else [0]
		"oper":
			return [1, 2, 3, 4] if t == 0 else []
	return [0, 1, 2, 3, 4]

func _spawn_teams() -> void:
	for t in 2:
		var c: Dictionary = teams[t]
		var k: float = c.get("kekuatan", 0.5)
		for r in _roles_for(t):
			var p = Pemain.new()
			add_child(p)
			var jersey: Color = c["gk"] if r == 0 else c["jersey"]
			var socks: Color = c["gk"] if r == 0 else c["kaos"]
			p.setup(self, t, r, {"Jersey": jersey, "Kaos kaki": socks, "Celana": c["celana"]})
			var roster: Array = c.get("pemain", [])
			if r < roster.size():
				p.number = int(roster[r].get("nomor", p.number))
				p.nama = String(roster[r].get("nama", ""))
			if t == 1:
				p.base_speed *= 0.93 + 0.1 * k
				p.sprint_speed *= 0.93 + 0.1 * k
			players.append(p)
			team_players[t].append(p)
			var kp: Vector2 = KICKOFF_POS[r]
			p.global_position = Vector3(kp.x * attack_sign(t), 0, kp.y)
	if not auto or practice:
		human = role_of(0, 4)

func strength(t: int) -> float:
	return float(teams[t].get("kekuatan", 0.5))

func _ring(col: Color, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r
	tm.outer_radius = r + 0.12
	tm.rings = 32
	tm.ring_segments = 4
	mi.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = col
	mi.material_override = rm
	mi.scale = Vector3(1, 0.05, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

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
	marker_ring = _ring(Color(1.0, 0.88, 0.29, 0.75), 0.5)
	target_ring = _ring(Color(0.2, 0.95, 1.0, 0.9), 0.75)
	target_ring.visible = false
	for mk in [marker_tri, marker_ring, target_ring]:
		mk.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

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
	return (state == "setpiece" or state == "kickoff" or state == "adu_siap" or state == "siap_penalti") and p == setpiece_taker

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

## Teks untuk papan skor saat latihan.
func drill_text() -> String:
	match mode:
		"tembak":
			return "Tembakan %d/10   Skor %d" % [mini(shots, 10), drill_score]
		"penalti":
			return "Penalti %d/5   Gol %d" % [mini(shots, 5), drill_score]
		"oper":
			return "%d detik   Operan %d" % [int(ceil(maxf(0.0, clock))), drill_score]
	return ""

# ------------------------------------------------------------------ alur laga
func start_kickoff(team: int) -> void:
	_cancel_tricks()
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
	_snap_all.call_deferred()
	if mode == "laga":
		suara.play("peluit", -3.0)

func _end_half() -> void:
	if half == 1:
		state = "half"
		state_t = 0.0
		suara.play("peluit_panjang", -2.0)
		hud.show_msg("Babak 2", Color.WHITE, 2.6)
		return
	if bool(cfg.get("gugur", false)) and score[0] == score[1]:
		suara.play("peluit_panjang", -2.0)
		hud.show_msg("Adu penalti", Color("ffe14a"), 2.4)
		state = "adu_jeda"
		state_t = 0.0
		return
	_finish()

func _goal(team: int) -> void:
	_cancel_tricks()
	score[team] += 1
	last_scorer = team
	state = "goal"
	state_t = 0.0
	charge = -1.0
	var scorer = ball.last_touch
	if scorer == null or scorer.team != team:
		scorer = role_of(team, 4)
	if scorer == null:
		scorer = team_players[team][0]
	if team == 0:
		stats["gol"] += 1
		if _shot_far and _last_kind == "tembak" and _last_kicker != null and _last_kicker.team == 0:
			stats["gol_jauh"] += 1
	log_goals.append("gol tim%d: %s, kiper %s" % [team, _last_kick, str(shot_eval.get(ball.shot_id, "tidak sempat"))])
	celebrate_p = scorer
	scorer.move_dir = Vector3.ZERO
	scorer.velocity = Vector3.ZERO
	scorer.face_dir(Vector3(0, 0, 1))
	scorer.play_once("selebrasi")
	Efek.confetti(self, scorer.global_position)
	Efek.kick_flash(self, ball.global_position)
	hud.show_msg("GOL!", teams[team]["jersey"], 2.8)
	if mode == "laga":
		suara.play("sorak", -1.0 if team == 0 else -5.0)
		suara.surge(7.0, 3.5)

func _setpiece(team: int, kind: String, pos: Vector3) -> void:
	_cancel_tricks()
	state = "setpiece"
	state_t = 0.0
	charge = -1.0
	pass_target = null
	ball.place(pos)
	_sp_kind = kind
	_snap_all.call_deferred()
	var taker = null
	if kind == "penalti":
		taker = role_of(team, 4)
		var s := attack_sign(team)
		taker.global_position = pos - Vector3(s * 0.62, 0, 0)
		taker.face_dir(Vector3(s, 0, 0))
		taker.velocity = Vector3.ZERO
		_give(taker)
		# semua pemain lain (kecuali kiper lawan) mundur ke belakang bola
		for o in players:
			if o == taker or (o.role == 0 and o.team != team):
				continue
			if o.role == 0:
				continue
			var ox: float = pos.x - s * rng.randf_range(5.5, 8.0)
			o.global_position = Vector3(ox, 0, clampf(o.global_position.z, -8.0, 8.0))
			o.velocity = Vector3.ZERO
			o.move_dir = Vector3.ZERO
		setpiece_taker = taker
		if team == 0 and not auto:
			human = taker
		return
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
		elif kind == "bebas":
			inward = Vector3(HX * attack_sign(team), 0, 0) - pos
			inward.y = 0
			inward = inward.normalized()
		taker.global_position = pos - inward.normalized() * 0.62
		taker.face_dir(inward)
		taker.velocity = Vector3.ZERO
		_give(taker)
	setpiece_taker = taker
	for o in team_players[1 - team]:
		var off: Vector3 = o.global_position - pos
		off.y = 0
		var jarak := 5.0 if kind == "bebas" else 4.0
		if off.length() < jarak:
			var np := pos + (off.normalized() if off.length() > 0.1 else Vector3(0, 0, -signf(pos.z))) * (jarak + 0.2)
			o.global_position = Vector3(clampf(np.x, -19.5, 19.5), 0, clampf(np.z, -9.5, 9.5))
	if team == 0 and taker.role != 0 and not auto:
		human = taker

## Setelah pemain dan bola dipindah mendadak (sepak mula, bola mati), jangan dihaluskan dari posisi lama.
func _snap_all() -> void:
	for p in players:
		p.reset_physics_interpolation()
	ball.reset_physics_interpolation()

func _start_play() -> void:
	if state == "setpiece" or state == "kickoff":
		state = "play"
		state_t = 0.0
		setpiece_taker = null

func _give(p) -> void:
	if _last_kicker != null and _last_kind == "oper" and _last_kicker != p and _last_kicker.team == p.team and p.team == 0:
		stats["oper"] += 1
		if mode == "oper" and p == oper_target:
			drill_score += 1
			Efek.kick_flash(self, p.global_position + Vector3(0, 1.0, 0))
			_pick_oper_target(p)
	_last_kicker = null
	ball.holder = p
	ball.in_hands = false
	ball.last_touch = p
	ball.last_team = p.team
	pass_target = null
	if p.team == 0 and p.role != 0 and not auto and mode != "tembak" and mode != "penalti":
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
	_last_kicker = null

# ------------------------------------------------------------------ latihan
func _drill_reset() -> void:
	_snap_all.call_deferred()
	celebrate_p = null
	charge = -1.0
	var gk = gk_of(1)
	gk.global_position = Vector3(HX - 0.7, 0, 0)
	gk.velocity = Vector3.ZERO
	gk.face_dir(Vector3(-1, 0, 0))
	var pos: Vector3
	if mode == "penalti":
		pos = Vector3(HX - SPOT, 0, 0)
	else:
		pos = Vector3(rng.randf_range(8.0, 12.0), 0, rng.randf_range(-6.0, 6.0))
	ball.place(pos)
	human.global_position = pos - Vector3(0.62, 0, 0)
	human.face_dir(Vector3(1, 0, 0))
	human.velocity = Vector3.ZERO
	_give(human)
	if mode == "penalti":
		state = "siap_penalti"
		setpiece_taker = human
	else:
		state = "play"
		setpiece_taker = null
	state_t = 0.0

func _oper_reset() -> void:
	_snap_all.call_deferred()
	for p in players:
		var kp: Vector2 = OPER_POS[p.role]
		p.global_position = Vector3(kp.x, 0, kp.y)
		p.velocity = Vector3.ZERO
		p.move_dir = Vector3.ZERO
	var h = role_of(0, 4)
	ball.place(h.global_position + Vector3(0.62, 0, 0))
	h.face_dir(Vector3(1, 0, 0))
	_give(h)
	if oper_target == null or oper_target == h:
		_pick_oper_target(h)

func _pick_oper_target(holder) -> void:
	var opts := []
	for p in team_players[0]:
		if p != holder and p != oper_target:
			opts.append(p)
	if opts.size() > 0:
		oper_target = opts[rng.randi_range(0, opts.size() - 1)]

## Hasil satu tendangan di latihan atau adu penalti.
func _kick_result(gol: bool, nilai := 1) -> void:
	if mode == "tembak" or mode == "penalti":
		if gol:
			drill_score += nilai
			hud.show_msg("GOL!" if nilai == 1 else "GOL +2", Color("ffe14a"), 1.2)
			Efek.confetti(self, Vector3(HX - 2.0, 0, 0))
		else:
			hud.show_msg("Meleset", Color(1, 1, 1, 0.9), 1.0)
		state = "reset"
		state_t = 0.0
		return
	# adu penalti di laga
	if gol:
		pen[_kick_team] += 1
	hud.show_msg(("GOL!" if gol else "Gagal") + "   %d - %d" % [pen[0], pen[1]], teams[_kick_team]["jersey"] if gol else Color.WHITE, 1.6)
	state = "adu_hasil"
	state_t = 0.0

func _adu_selesai() -> bool:
	var k0: int = pen_kicks[0]
	var k1: int = pen_kicks[1]
	if k0 <= 5 and k1 <= 5:
		var left0 := 5 - k0
		var left1 := 5 - k1
		if pen[0] > pen[1] + left1 or pen[1] > pen[0] + left0:
			return true
		if k0 == 5 and k1 == 5:
			return pen[0] != pen[1]
		return false
	return k0 == k1 and pen[0] != pen[1]

func _adu_berikut() -> void:
	_snap_all.call_deferred()
	if _adu_selesai():
		_finish()
		return
	var t := 0 if pen_kicks[0] <= pen_kicks[1] else 1
	_kick_team = t
	pen_kicks[t] += 1
	var s := attack_sign(t)
	var spot := Vector3(s * (HX - SPOT), 0, 0)
	for p in players:
		p.velocity = Vector3.ZERO
		p.move_dir = Vector3.ZERO
		if p.role == 0:
			continue
		p.global_position = Vector3(rng.randf_range(-3.0, 3.0), 0, -7.5 + (p.role - 1) * 0.9 + p.team * 4.5)
		p.face_dir(Vector3(s, 0, 0))
	var order := [4, 3, 2, 1]
	var kicker = role_of(t, order[(pen_kicks[t] - 1) % 4])
	ball.place(spot)
	kicker.global_position = spot - Vector3(s * 0.62, 0, 0)
	kicker.face_dir(Vector3(s, 0, 0))
	_give(kicker)
	setpiece_taker = kicker
	var gk = gk_of(1 - t)
	gk.global_position = Vector3(s * (HX - 0.7), 0, 0)
	gk.face_dir(Vector3(-s, 0, 0))
	if t == 0 and not auto:
		human = kicker
	state = "adu_siap"
	state_t = 0.0

func _finish() -> void:
	if _ended:
		return
	_ended = true
	if mode == "laga":
		suara.play("peluit_akhir", -1.0)
		suara.surge(5.0, 4.0)
	state = "end"
	state_t = 0.0
	charge = -1.0
	var res := {"mode": mode, "skor": score.duplicate(), "pen": pen.duplicate() if pen_kicks[0] > 0 else null,
		"stats": stats.duplicate(), "skor_latihan": drill_score, "trik": trik_count.duplicate(),
		"lawan_kode": String(teams[1].get("kode", ""))}
	var info := {}
	var cb = cfg.get("hasil_cb")
	if cb is Callable and (cb as Callable).is_valid():
		info = (cb as Callable).call(res)
	if mode == "laga":
		var menang: bool = score[0] > score[1] or (res["pen"] != null and pen[0] > pen[1])
		if menang and human != null:
			var w = role_of(0, 4)
			if w != null:
				celebrate_p = w
				w.play_once("selebrasi")
				Efek.confetti(self, w.global_position)
	_show_end_panel(info)

# ------------------------------------------------------------------ input kamu
func _on_press(n: String) -> void:
	if human == null or get_tree().paused:
		return
	if not (state in ["play", "setpiece", "kickoff", "adu_siap", "siap_penalti"]):
		return
	var has: bool = ball.holder == human and not ball.in_hands
	match n:
		"tendang":
			if has:
				charge = 0.0
			elif not is_locked(human):
				try_tackle(human, false)
		"oper":
			if state == "adu_siap" or state == "siap_penalti":
				return
			if has:
				do_pass(human, aim_dir(human), "biasa")
			elif mode == "laga" or mode == "oper":
				switch_player()
		"terobos":
			if not has and not is_locked(human) and state == "play" and mode == "laga":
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
			if ball.holder == human and not ball.in_hands and state != "adu_siap" and state != "siap_penalti":
				do_pass(human, aim_dir(human), "lambung" if lama > 0.35 else "terobos")
		"trik":
			if mode == "laga" and ball.holder == human and not ball.in_hands and state == "play":
				var st := Vector3(hud.joy.x, 0, hud.joy.y)
				if st.length() < 0.3:
					st = _keyboard_dir()
				do_trick(human, trik_pilih(human, st, lama))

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
		if dir.length() > 0.2 and human == setpiece_taker and state != "adu_siap" and state != "siap_penalti":
			human.turn_to(dir, 0.12)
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
	var ai_err := 0.065 - 0.04 * strength(p.team) if ai else 0.0
	var err := rng.randfn(0.0, 0.025 + 0.05 * power + ai_err)
	dir = dir.rotated(Vector3.UP, err)
	jurus_shot = false
	if jalanan and jurus[p.team] and state == "play" and power > 0.3:
		# tembakan jurus: sangat keras, hampir lurus, sulit ditangkap kiper
		jurus[p.team] = false
		gaya[p.team] = 0
		jurus_shot = true
		power = 1.0
		dir = (target - from).normalized()
		dir.y = 0
		dir = dir.normalized().rotated(Vector3.UP, rng.randfn(0.0, 0.01))
		Efek.confetti(self, from)
		suara.surge(8.0, 2.5)
		if p.team == 0:
			hud.show_msg("TEMBAKAN JURUS", Color("ffb21a"), 1.4)
	var spd := lerpf(13.0, 27.0, power) + (6.0 if jurus_shot else 0.0)
	var vy := lerpf(0.8, 3.4, power) * clampf(dist / 14.0, 0.45, 1.15)
	if state == "adu_siap" or state == "siap_penalti":
		vy = lerpf(0.4, 2.2, power)
	# tembakan ke pojok diberi efek: bola diarahkan sedikit ke luar tiang lalu melengkung masuk
	var curl := 0.0
	if absf(tz) > 0.55 and power > 0.25 and dist > 6.0 and state != "adu_siap" and state != "siap_penalti":
		var perp := Vector3.UP.cross(dir)
		var inward := Vector3(0, 0, -signf(tz))
		curl = (0.1 if ai else 0.22) * clampf((absf(tz) - 0.4) / 0.9, 0.0, 1.0) * signf(perp.dot(inward))
		var disp := 0.5 * absf(curl) * dist * dist / spd
		dir = (dir - perp * signf(curl) * (disp / dist)).normalized()
	_start_play()
	ball.kick(dir * spd + Vector3(0, vy, 0), p, curl)
	suara.play("tendang", -4.0 + power * 4.0, rng.randf_range(0.94, 1.06))
	_last_kick = "tembak tim%d peran%d jarak%.1f kecepatan%.1f" % [p.team, p.role, dist, spd]
	_last_kicker = p
	_last_kind = "tembak"
	_shot_far = not in_area(from, 1 - p.team)
	p.kick_anim(1.6)
	Efek.kick_flash(self, from)
	shot_eval.clear()
	pass_target = null
	if mode == "tembak" or mode == "penalti":
		shots += 1
		state = "tendangan"
		state_t = 0.0
		setpiece_taker = null
	elif state == "adu_siap":
		state = "adu_tendang"
		state_t = 0.0
		setpiece_taker = null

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
	_last_kicker = p
	_last_kind = "oper"
	suara.play("oper", -7.0, rng.randf_range(0.92, 1.08))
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
	p.turn_to(vel)
	ball.kick(vel, p)
	_last_kicker = p
	_last_kind = "oper"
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
		var chance := (0.22 + 0.2 * strength(p.team)) if ai else 0.55
		if c.trick != "":
			chance *= 0.25
		if rng.randf() < chance:
			ball.holder = null
			ball.kick(p.facing * 3.0 + Vector3(0, 0.2, 0), p)
			p.kick_cool = 0.0
			c.stun = 0.6
			if p.team == 0:
				stats["rebut"] += 1
		else:
			p.stun = 0.3
			var behind := _from_behind(p, c)
			if rng.randf() < (0.22 if behind else 0.06):
				_foul(p, c, behind and rng.randf() < 0.3)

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
		if mode == "oper":
			p.move_dir = Vector3.ZERO
			if pass_target == p and ball.holder == null:
				go_to(p, _intercept(p), 0.8)
			else:
				p.face_toward(ball.global_position)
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
		if state_t > 1.1 and think and state != "adu_siap":
			_ai_setpiece(p)
		return
	if state == "kickoff":
		var kp: Vector2 = KICKOFF_POS[p.role]
		go_to(p, Vector3(kp.x * attack_sign(p.team), 0, kp.y), 0.6)
		return
	if state == "setpiece":
		if _sp_kind == "penalti":
			p.move_dir = Vector3.ZERO
		else:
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
	if state == "setpiece" and _sp_kind == "penalti":
		shoot(p, rng.randf_range(0.55, 0.85), rng.randf_range(-1.2, 1.2), true)
		return
	if state == "setpiece" and _sp_kind == "bebas" and flat_dist(p.global_position, Vector3(HX * attack_sign(p.team), 0, 0)) < 12.0 and rng.randf() < 0.6:
		shoot(p, rng.randf_range(0.6, 0.9), rng.randf_range(-1.1, 1.1), true)
		return
	var dir := Vector3(attack_sign(p.team), 0, -signf(p.global_position.z) * 0.5).normalized()
	if state == "kickoff":
		dir = Vector3(-attack_sign(p.team), 0, rng.randf_range(-1.0, 1.0)).normalized()
	do_pass(p, dir, "biasa")

func _ai_carrier(p) -> void:
	if p.trick != "":
		return
	if _ai_trick(p):
		return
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
			if practice or state.begins_with("adu"):
				continue
			if gk.hold_t > (1.6 if state == "setpiece" else 1.1):
				var m = best_mate(gk, Vector3(s, 0, 0))
				var dir := Vector3(s, 0, 0)
				if m != null:
					dir = (m.global_position - gk.global_position).normalized()
				do_pass(gk, dir, "biasa")
			continue
		var depth := clampf((20.0 - absf(b.x - gx)) / 20.0, 0.0, 1.0)
		var home := Vector3(gx + s * (0.6 + depth * 1.4), 0, clampf(b.z * 0.28, -1.1, 1.1))
		if state == "adu_siap" or state == "siap_penalti":
			home = Vector3(gx + s * 0.4, 0, 0)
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
		if not threat and ball.holder == null and bv.length() < 7.0 and in_area(b, t) and flat_dist(gk.global_position, b) < 4.5 and not state.begins_with("adu"):
			home = b
		if not threat and ball.holder != null and ball.holder.team != t and in_area(b, t) and flat_dist(gk.global_position, b) < 3.0 and state == "play":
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
	var chance := clampf(1.38 - spd / 34.0 - reach_need / 2.9 + (strength(gk.team) - 0.5) * 0.2, 0.2, 0.95)
	if mode == "tembak" or mode == "penalti" or state.begins_with("adu"):
		chance *= 0.75
	if jurus_shot:
		chance *= 0.3
	var saved := rng.randf() < chance
	shot_eval[key] = saved
	var side := signf(pz - gk.global_position.z)
	if reach_need > 0.7:
		gk.dive_t = 0.45
		gk.dive_side = side
	if not saved:
		return
	if mode == "laga":
		suara.play("uuh", -4.0)
		suara.surge(4.0, 2.0)
	var s := attack_sign(gk.team)
	if spd < 16.0 and b.y < 2.0:
		_keeper_hold(gk)
	else:
		ball.kick(Vector3(s * rng.randf_range(3.0, 6.0), rng.randf_range(1.5, 3.5), (side if side != 0.0 else 1.0) * rng.randf_range(3.0, 7.0)), gk)
	Efek.kick_flash(self, b)

func _pickup() -> void:
	var b: Vector3 = ball.global_position
	if ball.holder != null or ball.in_hands:
		return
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
				ball.curve = 0.0
				ball.linear_velocity = ball.linear_velocity * 0.4 + Vector3(rng.randf_range(-2.0, 2.0), 1.5, rng.randf_range(-2.0, 2.0))
				p.kick_cool = 0.3
	if best != null:
		if best.role == 0 and in_area(b, best.team):
			_keeper_hold(best)
		elif best.slide_t > 0.0:
			ball.kick(best.facing * 7.0 + Vector3(0, 0.5, 0), best)
			if best.team == 0:
				stats["rebut"] += 1
		else:
			_give(best)

func _slides() -> void:
	if ball.holder == null or ball.in_hands:
		return
	var b: Vector3 = ball.global_position
	for p in players:
		if p.slide_t > 0.0 and p.team != ball.holder.team and flat_dist(p.global_position + p.facing * 0.6, b) < 1.0:
			var c = ball.holder
			var behind := _from_behind(p, c)
			p.slide_t = 0.0
			if c.trick != "" and rng.randf() < 0.7:
				continue
			if rng.randf() < (0.4 if behind else 0.72):
				if behind and rng.randf() < 0.3:
					_foul(p, c, rng.randf() < 0.35)
					return
				ball.kick(p.facing * 7.0 + Vector3(0, 0.5, 0), p)
				c.stun = 0.7
				if p.team == 0:
					stats["rebut"] += 1
			elif rng.randf() < 0.3:
				_foul(p, c, behind and rng.randf() < 0.5)
				return

# ------------------------------------------------------------------ gocek
static func trik_dasar(n: String) -> String:
	return n.trim_suffix("_ka").trim_suffix("_ki")

## Pilih varian kiri/kanan yang keluar ke sisi yang diminta (kiri = +1).
func _trik_varian(base: String, side: float, p) -> String:
	var best := ""
	for suf in ["_ka", "_ki"]:
		var n: String = base + String(suf)
		if not p.has_trick(n):
			continue
		var e: Array = TrikData.DATA[n]["exit"]
		if best == "" or signf(float(e[1])) == signf(side):
			best = n
	return best

## Pilih gocek dari arah stik relatif terhadap arah hadap.
func trik_pilih(p, stick: Vector3, tahan: float) -> String:
	if tahan > 0.35:
		return "trik_angkat"
	var f: Vector3 = p.facing
	var lv := Vector3.UP.cross(f)
	var opp = _nearest_opp(p, 2.4)
	if stick.length() < 0.3:
		_sisi = -_sisi
		var side := _sisi
		if opp != null:
			side = -signf((opp.global_position - p.global_position).dot(lv)) if absf((opp.global_position - p.global_position).dot(lv)) > 0.2 else _sisi
		return _trik_varian("trik_stepover", side, p)
	var fw := stick.normalized().dot(f)
	var sd := stick.normalized().dot(lv)
	if fw > 0.6:
		if opp != null and (opp.global_position - p.global_position).normalized().dot(f) > 0.7:
			return "trik_kolong"
		_sisi = -_sisi
		return _trik_varian("trik_elastico", _sisi, p)
	if fw < -0.5:
		return _trik_varian("trik_tarikbalik", signf(sd) if absf(sd) > 0.2 else _sisi, p)
	if p.sprinting:
		return _trik_varian("trik_geser", signf(sd), p)
	return _trik_varian("trik_roulette", signf(sd), p)

func _nearest_opp(p, r: float):
	var best = null
	var bd := r
	for o in team_players[1 - p.team]:
		if o.role == 0:
			continue
		var d := flat_dist(o.global_position, p.global_position)
		if d < bd:
			bd = d
			best = o
	return best

func do_trick(p, n: String) -> bool:
	if n == "" or ball.holder != p or ball.in_hands or p.trick != "" or p.stun > 0.0 or p.slide_t > 0.0 or state != "play":
		return false
	if not p.start_trick(n):
		return false
	pass_target = null
	ball.last_touch = p
	ball.last_team = p.team
	var beaten := []
	for o in team_players[1 - p.team]:
		if o.role == 0:
			continue
		var off: Vector3 = o.global_position - p.global_position
		off.y = 0
		if off.length() < 3.0:
			var front := off.normalized().dot(p.facing) > 0.2
			var chance := 0.72 if front else 0.45
			var b := trik_dasar(n)
			if b == "trik_kolong" or b == "trik_angkat":
				chance += 0.12 if front else -0.25
			chance -= (strength(o.team) - 0.5) * 0.3
			if rng.randf() < chance:
				beaten.append(o)
	_tricking[p] = {"rel": false, "beaten": beaten}
	_trick_score(p, n, beaten.size())
	suara.play("oper", -12.0, 1.35)
	return true

func _trick_score(p, n: String, beaten: int) -> void:
	var t: int = p.team
	var b := trik_dasar(n)
	if _t - float(_combo_t[t]) < 1.6:
		combo[t] += 1
	else:
		combo[t] = 1
	_combo_t[t] = _t + float(TrikData.DATA[n]["dur"])
	trik_count[t] += 1
	var pts := int(float(TRIK_POIN.get(b, 100)) * (1.0 + 0.5 * (combo[t] - 1))) + 80 * beaten
	if jalanan:
		gaya[t] = mini(GAYA_MAX, gaya[t] + pts)
		if gaya[t] >= GAYA_MAX and not jurus[t]:
			jurus[t] = true
			if t == 0:
				hud.show_msg("JURUS SIAP", Color("ffb21a"), 1.8)
			suara.surge(5.0, 2.0)
	if t == 0 and not auto:
		hud.show_trick(String(TRIK_NAMA.get(b, b)), pts, combo[t], beaten > 0)
	if beaten > 0 and mode == "laga":
		suara.play("uuh", -8.0 + minf(4.0, combo[t]), 1.1)

func _cancel_tricks() -> void:
	for p in players:
		if p.trick != "":
			p.cancel_trick()
	_tricking.clear()

func _tricks_update() -> void:
	for p in _tricking.keys():
		var info: Dictionary = _tricking[p]
		if not bool(info["rel"]) and (p.trick == "" or p.trick_t >= float(p._tk["release"])):
			info["rel"] = true
			# lawan terkecoh: melangkah ke arah tipuan (lawan arah keluar bola), lalu lambat bangkit
			var ev: Vector3 = p.trick_exit_vel()
			ev.y = 0
			var lv := Vector3.UP.cross(p.facing)
			var wrong := -lv * signf(ev.dot(lv)) if absf(ev.dot(lv)) > 0.3 else -ev.normalized()
			for o in info["beaten"]:
				o.stun = maxf(o.stun, 0.75 + rng.randf() * 0.4)
				o.tackle_cool = maxf(o.tackle_cool, 1.3)
				o.move_dir = Vector3.ZERO
				o.turn_to(wrong, 0.25)
				o.velocity = wrong * 3.2
			if bool(p._tk["free"]) and ball.holder == p and p.trick != "":
				var bp: Vector3 = p.trick_ball_pos()
				p._tk_released = true
				ball.freeze = false
				ball.global_position = bp
				ball.kick(p.trick_exit_vel(), p)
				p.kick_cool = 0.45
		if p.trick == "":
			if ball.holder == p:
				ball.freeze = false
				ball.linear_velocity = Vector3(ball.trick_vel.x, 0, ball.trick_vel.z)
			_tricking.erase(p)

## Jaga jarak badan: pemain tidak boleh saling menembus. Pemain yang sedang menggocek gerakannya
## mengikuti animasi, jadi yang lain yang digeser.
const BADAN := 0.62
func _separate() -> void:
	var n := players.size()
	for i in n:
		var a = players[i]
		for j in range(i + 1, n):
			var b = players[j]
			var off: Vector3 = b.global_position - a.global_position
			off.y = 0
			var d := off.length()
			if d >= BADAN:
				continue
			var dir := off / d if d > 0.001 else Vector3(1, 0, 0)
			var push := BADAN - d
			var wa := 0.5
			if a.trick != "" and b.trick == "":
				wa = 0.0
			elif b.trick != "" and a.trick == "":
				wa = 1.0
			a.global_position -= dir * push * wa
			b.global_position += dir * push * (1.0 - wa)
			# hilangkan kecepatan yang saling menabrak supaya tidak terus mendorong
			var va: Vector3 = a.velocity
			var vb: Vector3 = b.velocity
			var ca := va.dot(dir)
			if ca > 0.0 and a.trick == "":
				a.velocity = va - dir * ca
			var cb := vb.dot(-dir)
			if cb > 0.0 and b.trick == "":
				b.velocity = vb + dir * cb

## Komputer sesekali menggocek lawan yang menutup jalan di depannya.
func _ai_trick(p) -> bool:
	if p.trick != "" or p.role == 0:
		return false
	var opp = _nearest_opp(p, 3.0)
	if opp == null:
		return false
	var off: Vector3 = opp.global_position - p.global_position
	off.y = 0
	if off.normalized().dot(p.facing) < 0.2:
		return false
	var rate := (0.4 if jalanan else 0.14) + 0.1 * strength(p.team)
	if rng.randf() > rate:
		return false
	var lv := Vector3.UP.cross(p.facing)
	var side := -signf(off.dot(lv)) if absf(off.dot(lv)) > 0.1 else (1.0 if rng.randf() < 0.5 else -1.0)
	var pick := rng.randi() % 6
	var n := ""
	match pick:
		0, 1:
			n = _trik_varian("trik_stepover", side, p)
		2:
			n = _trik_varian("trik_elastico", side, p)
		3:
			n = _trik_varian("trik_roulette", side, p)
		4:
			n = "trik_kolong"
		_:
			n = _trik_varian("trik_geser", side, p)
	return do_trick(p, n)

## Bunyi "tang" saat bola membentur tiang atau mistar.
func _post_check(dt: float) -> void:
	_post_cool = maxf(0.0, _post_cool - dt)
	if _post_cool > 0.0 or ball.holder != null:
		return
	var b: Vector3 = ball.global_position
	if absf(absf(b.x) - HX) > 0.35:
		return
	var v: Vector3 = ball.linear_velocity
	if v.length() < 5.0:
		return
	var near_post := absf(absf(b.z) - GOAL_HW) < 0.22 and b.y < GOAL_H + 0.1
	var near_bar := absf(b.y - GOAL_H) < 0.22 and absf(b.z) < GOAL_HW + 0.1
	if (near_post or near_bar) and v.x * signf(b.x) < 0.0:
		_post_cool = 0.6
		suara.play("tiang", -2.0)
		if mode == "laga":
			suara.play("uuh", -4.0, 1.08)

## Penjegal datang dari belakang pembawa bola?
func _from_behind(p, c) -> bool:
	var to: Vector3 = c.global_position - p.global_position
	to.y = 0
	if to.length() < 0.05:
		return false
	return to.normalized().dot(c.facing) > 0.55

## Pelanggaran: peluit, bola berhenti, lalu tendangan bebas (atau penalti di daerah penalti).
func _foul(off, vic, heavy: bool) -> void:
	if mode != "laga" or state != "play" or jalanan:
		return
	var pos: Vector3 = vic.global_position
	pos.y = 0
	pos.x = clampf(pos.x, -HX + 1.0, HX - 1.0)
	pos.z = clampf(pos.z, -HZ + 0.6, HZ - 0.6)
	fouls[off.team] += 1
	var kind := "bebas"
	if in_area(pos, off.team):
		kind = "penalti"
		pos = Vector3(-attack_sign(off.team) * (HX - SPOT), 0, 0)
	ball.holder = null
	ball.in_hands = false
	ball.place(pos)
	for p in players:
		p.move_dir = Vector3.ZERO
		p.slide_t = 0.0
	_cancel_tricks()
	vic.stun = 0.8
	state = "pelanggaran"
	state_t = 0.0
	charge = -1.0
	pass_target = null
	_foul_next = {"team": vic.team, "kind": kind, "pos": pos, "tunggu": 2.8 if heavy else 1.6}
	suara.play("peluit", 0.0)
	suara.play("uuh", -9.0, 0.9)
	if wasit != null:
		wasit.whistle_at(pos)
	var kode := String(teams[off.team].get("kode", "TIM"))
	var nm: String = off.nama if off.nama != "" else Hud.ROLE_NAMES[off.role]
	if heavy and cards.has(off):
		heavy = false
	if heavy:
		cards[off] = 1
		hud.show_msg("Kartu kuning", Color("ffd60a"), 2.0)
		hud.show_card("%d  %s  (%s)" % [off.number, nm, kode], Color("ffd60a"))
		if wasit != null:
			wasit.show_card(Color("ffd60a"))
	elif kind == "penalti":
		hud.show_msg("PENALTI", Color.WHITE, 2.0)
	else:
		hud.show_msg("Pelanggaran", Color.WHITE, 1.6)
		hud.show_card("Pelanggaran %s: %d  %s" % [kode, off.number, nm], Color(1, 1, 1, 0.0), 2.0)

func _ball_rules() -> void:
	_pickup()
	_slides()
	if state != "play":
		return
	var b: Vector3 = ball.global_position
	if mode == "tembak" and (absf(b.x) > HX + 0.12 or absf(b.z) > HZ + 0.12 or (ball.holder != null and ball.holder.role == 0)):
		_drill_reset()
		return
	if jalanan:
		if absf(b.x) > HX + 0.12 and absf(b.x) < HX + 0.9 and ball.linear_velocity.x * signf(b.x) > 0.0:
			if absf(b.z) < GOAL_HW - 0.06 and b.y < GOAL_H - 0.06:
				_goal(0 if b.x > 0 else 1)
		return
	if absf(b.x) > HX + 0.12:
		var side := signf(b.x)
		if absf(b.z) < GOAL_HW - 0.06 and b.y < GOAL_H - 0.06:
			_goal(0 if side > 0 else 1)
			return
		if mode == "oper":
			_oper_reset()
			return
		var def_team := 0 if side < 0 else 1
		if ball.last_team == def_team:
			_setpiece(1 - def_team, "sudut", Vector3(side * (HX - 0.25), 0, signf(b.z) * (HZ - 0.25)))
		else:
			if mode == "laga" and _last_kind == "tembak" and absf(b.z) < 4.0:
				suara.play("uuh", -6.0, 1.05)
			_setpiece(def_team, "gawang", Vector3(side * (HX - 1.2), 0, 0))
	elif absf(b.z) > HZ + 0.12:
		if mode == "oper":
			_oper_reset()
			return
		var t: int = 1 - ball.last_team if ball.last_team >= 0 else 0
		_setpiece(t, "samping", Vector3(clampf(b.x, -HX + 0.6, HX - 0.6), 0, signf(b.z) * (HZ - 0.1)))

## Menunggu hasil satu tendangan (latihan menembak, penalti, adu penalti).
func _watch_kick() -> void:
	var b: Vector3 = ball.global_position
	var s := attack_sign(_kick_team) if state == "adu_tendang" else 1.0
	if b.x * s > HX + 0.12:
		if absf(b.z) < GOAL_HW - 0.06 and b.y < GOAL_H - 0.06:
			var corner := absf(b.z) > 0.85 or b.y > 1.25
			_kick_result(true, 2 if (corner and mode == "tembak") else 1)
		else:
			_kick_result(false)
		return
	var gk = gk_of(1 - _kick_team) if state == "adu_tendang" else gk_of(1)
	if ball.holder == gk or absf(b.z) > HZ + 0.2 or b.x * s < -2.0 or state_t > 3.2:
		_kick_result(false)
		return
	if state_t > 0.8 and ball.linear_velocity.length() < 1.0:
		_kick_result(false)

# ------------------------------------------------------------------ putaran utama
func _physics_process(dt: float) -> void:
	_t += dt
	state_t += dt
	match state:
		"play", "setpiece", "kickoff":
			if mode == "laga" and state != "kickoff":
				clock -= dt
				if clock <= 0.0:
					clock = 0.0
					_end_half()
					return
			if mode == "oper":
				clock -= dt
				if clock <= 0.0:
					clock = 0.0
					_finish()
					return
			_human_control(dt)
			_ai(dt)
			_keepers(dt)
			_tricks_update()
			_separate()
			_ball_rules()
			_post_check(dt)
		"goal":
			for p in players:
				p.move_dir = Vector3.ZERO
			if state_t > 3.3:
				if mode == "laga":
					start_kickoff(1 - last_scorer)
				else:
					_oper_reset()
					state = "play"
		"pelanggaran":
			for p in players:
				p.move_dir = Vector3.ZERO
			if state_t > float(_foul_next.get("tunggu", 1.5)):
				_setpiece(int(_foul_next["team"]), String(_foul_next["kind"]), _foul_next["pos"])
		"half":
			for p in players:
				p.move_dir = Vector3.ZERO
			if state_t > 3.0:
				half = 2
				clock = half_time
				start_kickoff(1)
		"siap_penalti", "adu_siap":
			_human_control(dt)
			_keepers(dt)
			for p in players:
				if p != human and p.role != 0:
					p.move_dir = Vector3.ZERO
			if state == "adu_siap" and (_kick_team == 1 or auto) and state_t > 1.3:
				shoot(setpiece_taker, rng.randf_range(0.55, 0.9), rng.randf_range(-1.25, 1.25), true)
			elif state == "siap_penalti" and auto and state_t > 1.0:
				shoot(human, 0.7, rng.randf_range(-1.2, 1.2), true)
		"tendangan", "adu_tendang":
			_human_control(dt)
			_keepers(dt)
			_watch_kick()
		"reset":
			_keepers(dt)
			if state_t > 1.3:
				var max_shots := 10 if mode == "tembak" else 5
				if shots >= max_shots:
					_finish()
				else:
					_drill_reset()
		"adu_jeda":
			if state_t > 2.4:
				_adu_berikut()
		"adu_hasil":
			if state_t > 1.7:
				_adu_berikut()
		"end":
			for p in players:
				if p != celebrate_p:
					p.move_dir = Vector3.ZERO
	if auto and state == "play" and mode == "tembak" and ball.holder == human and state_t > 0.8:
		shoot(human, 0.7, 0.0, true)

func _process(dt: float) -> void:
	_update_camera(dt)
	_update_markers()

func _update_camera(dt: float) -> void:
	var b: Vector3 = ball.get_global_transform_interpolated().origin
	var focus := Vector3(clampf(b.x, -12.5, 12.5), 0, clampf(b.z * 0.35, -3.0, 3.0))
	if mode == "oper":
		focus = Vector3(clampf(b.x, -6.0, 3.0), 0, clampf(b.z * 0.3, -2.0, 2.0))
	var k := 1.0 - exp(-dt * 2.2)
	cam_focus = cam_focus.lerp(focus, k)
	# kamera siaran TV: dari tribun utama, ketinggian tetap, mengikuti bola ke samping
	cam.global_position = Vector3(cam_focus.x * 0.78 - 3.5, 10.5, 19.5 + cam_focus.z * 0.35)
	cam.look_at(cam_focus + Vector3(0.6, 0.0, -1.6), Vector3.UP)

func _update_markers() -> void:
	var show: bool = human != null and state != "end"
	marker_tri.visible = show
	marker_ring.visible = show
	if show:
		var hp: Vector3 = human.get_global_transform_interpolated().origin
		marker_tri.global_position = hp + Vector3(0, 2.25 + 0.07 * sin(_t * 5.0), 0)
		marker_ring.global_position = hp + Vector3(0, 0.03, 0)
	target_ring.visible = mode == "oper" and oper_target != null and state != "end"
	if target_ring.visible:
		var pulse := 1.0 + 0.12 * sin(_t * 6.0)
		target_ring.global_position = oper_target.global_position + Vector3(0, 0.04, 0)
		target_ring.scale = Vector3(pulse, 0.05, pulse)

# ------------------------------------------------------------------ jeda dan selesai
func toggle_pause() -> void:
	if state == "end":
		return
	var p := not get_tree().paused
	get_tree().paused = p
	if p:
		_pause_panel = _panel("Jeda", [], [["main", Color("1fa34a"), toggle_pause], ["ulang", Color("1f7ae0"), _restart], ["rumah", Color("c8102e"), _quit]])
	elif _pause_panel != null:
		_pause_panel.queue_free()
		_pause_panel = null

func _show_end_panel(info: Dictionary) -> void:
	var title := String(info.get("judul", "Selesai"))
	var lines: Array = info.get("baris", [])
	var buttons := []
	if bool(cfg.get("karier", false)):
		buttons.append(["main", Color("1fa34a"), _lanjut])
	else:
		buttons.append(["ulang", Color("1f7ae0"), _restart])
		buttons.append(["rumah", Color("c8102e"), _quit])
	_end_panel = _panel(title, lines, buttons, int(info.get("koin", 0)))

func _panel(title: String, lines: Array, items: Array, coins := 0) -> Control:
	var vs := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.size = vs
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.size = vs
	root.add_child(dim)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(box)
	var t := UI.label(title, 64, Color.WHITE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	for l in lines:
		var ll := UI.label(String(l), 28, Color(1, 1, 1, 0.9))
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(ll)
	if coins > 0:
		var c := UI.coin_row(coins, 34)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(c)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	box.add_child(row)
	for it in items:
		var b = IconButton.new()
		b.kind = it[0]
		b.bg = it[1]
		b.custom_minimum_size = Vector2(130, 130) * Settings.button_scale
		b.pressed.connect(it[2])
		row.add_child(b)
	_layer.add_child(root)
	box.size = Vector2(vs.x, 0)
	box.position = Vector2(0, (vs.y - box.get_combined_minimum_size().y) * 0.5)
	return root

func _restart() -> void:
	get_tree().paused = false
	keluar.emit("ulang")

func _lanjut() -> void:
	get_tree().paused = false
	keluar.emit("lanjut")

func _quit() -> void:
	get_tree().paused = false
	keluar.emit("menu")
