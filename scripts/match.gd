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
const Efek = preload("res://scripts/fx.gd")
const Hud = preload("res://scripts/hud.gd")
const Spanduk = preload("res://scripts/spanduk.gd")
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
# lama ayunan sebelum kaki menyentuh bola, detik
const AYUN := {"tembak": 0.12, "oper": 0.09, "lambung": 0.11, "lempar": 0.26}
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
var setpiece_kicker = null
var pass_target = null
var oper_target = null
var celebrate_p = null
var last_scorer := 0
var charge := -1.0
var marker_tri: MeshInstance3D
var marker_ring: MeshInstance3D
var target_ring: MeshInstance3D
var rng := RandomNumberGenerator.new()
var shot_eval := {}
var stats := {"gol": 0, "gol_jauh": 0, "oper": 0, "rebut": 0}
var log_goals := []
var daftar_gol := []       # [tim, nama] untuk papan akhir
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
var _antre := []            # tendangan yang sedang diayun: {p, t, cb}
var _tujuan_mati := Vector3.ZERO
var _jenis_mati := ""
var semangat := [0.0, 0.0]  # sorakan warga: penuh = tendangan geledek siap
var _geledek_t := 0.0
var guncang := 0.0
var _cam_pos := Vector3.ZERO
var _cam_liat := Vector3.ZERO
var _cam_fov := 36.0
var _riuh := 0.0
var _tirai := false

func _init(c := {}) -> void:
	cfg = c

func _ready() -> void:
	rng.randomize()
	mode = String(cfg.get("mode", "laga"))
	auto = bool(cfg.get("auto", auto))
	practice = mode != "laga"
	teams = cfg.get("tim", [])
	if teams.size() < 2:
		teams = [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 0, rng))]
	half_time = float(cfg.get("babak_detik", Settings.half_minutes * 60.0))
	clock = half_time
	if mode == "oper":
		clock = 60.0
	Efek.enabled = true
	if teams.size() > 0:
		Lapangan.warna_rumah = teams[0]["jersey"]
	Lapangan.build(self, Settings.quality, String(cfg.get("lapangan", "arena")))
	cam = Camera3D.new()
	cam.fov = 37.0
	cam.far = 200.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	_update_camera(100.0)
	Suara.sorak_latar(0.35 if mode == "laga" else 0.12)
	Suara.main("peluit", 0.6)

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
			p.setup(self, t, r, {"Jersey": jersey, "Kaos kaki": socks, "Celana": c["celana"] if r > 0 else c["gk"].darkened(0.35),
				"Aksen": c.get("logo_warna", Color.WHITE), "Motif": int(c.get("motif", 0)) if r > 0 else 0}, r + t * 5 + int(c.get("benih", 0)))
			var roster: Array = c.get("pemain", [])
			if r < roster.size():
				p.number = int(roster[r].get("nomor", p.number))
				p.nama = String(roster[r].get("nama", ""))
			p.set_nama(p.nama, p.number)
			if t == 0:
				p.base_speed *= 1.0 + 0.018 * latih("lari")
				p.sprint_speed *= 1.0 + 0.018 * latih("lari")
			else:
				p.base_speed *= 0.93 + 0.1 * k
				p.sprint_speed *= 0.93 + 0.1 * k
			players.append(p)
			team_players[t].append(p)
			var kp: Vector2 = KICKOFF_POS[r]
			p.global_position = Vector3(kp.x * attack_sign(t), 0, kp.y)
	if not auto or practice:
		human = role_of(0, 4)

## Tingkat latihan tim kamu (0 sampai 5) untuk "lari", "tembak", "rebut", "kiper".
func latih(jenis: String) -> int:
	return int((teams[0].get("latih", {}) as Dictionary).get(jenis, 0))

## Gaya main lawan mengubah kebiasaan komputer. Lihat Data.GAYA.
func gaya(t: int) -> String:
	return String(teams[t].get("gaya", "")) if t == 1 else ""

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
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	marker_tri.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(marker_tri)
	marker_ring = _ring(Color(1.0, 0.88, 0.29, 0.75), 0.5)
	target_ring = _ring(Color(0.2, 0.95, 1.0, 0.9), 0.75)
	target_ring.visible = false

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
	if gaya(p.team) == "rapat" and k < 0.5:
		x -= 2.0
	# pemain tidak pernah mematung: jalur bergeser pelan mencari ruang
	x += sin(_t * 0.7 + p.role * 2.1 + p.team) * (1.4 if k > 0.5 else 0.5)
	z += sin(_t * 0.55 + p.role * 1.3 + p.team * 2.0) * (1.5 if k > 0.5 else 0.5)
	if k < 0.5 and p.role > 0:
		# kawal lawan yang berpasangan, berdiri di antara dia dan gawang
		var o = role_of(1 - p.team, [0, 4, 3, 2, 1][p.role])
		if o != null:
			var op: Vector3 = o.global_position
			var ke := (Vector3(-HX * s, 0, 0) - op).normalized() * 1.7
			var jaga := op + ke
			if jaga.x * s < 3.0:
				x = lerpf(x, jaga.x * s, 0.55)
				z = lerpf(z, jaga.z, 0.6)
	x = clampf(x, -17.5, 17.0)
	z = clampf(z, -8.8, 8.8)
	return Vector3(x * s, 0, z)

func go_to(p, target: Vector3, urgency := 1.0, sprint := false) -> void:
	var to: Vector3 = target - p.global_position
	to.y = 0
	var d := to.length()
	# sudah di posisi: diam sampai selisihnya cukup jauh, supaya tidak gemetar maju mundur
	if d < (0.9 if p.tunggu else 0.35):
		p.tunggu = true
		p.move_dir = Vector3.ZERO
		p.sprinting = false
		p.face_toward(ball.global_position)
		return
	p.tunggu = false
	p.sprinting = sprint and d > 2.5
	var cepat := urgency if d < 4.0 else minf(1.0, urgency + (d - 4.0) * 0.12)
	p.move_dir = p.move_dir.lerp(to / d * clampf(d / 1.8, 0.25, 1.0) * cepat, 0.2)
	# jarak dekat: bergeser sambil terus melihat bola
	if not p.sprinting and d < 4.5:
		p.face_toward(ball.global_position)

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
	state = "kickoff"
	state_t = 0.0
	celebrate_p = null
	charge = -1.0
	pass_target = null
	_antre.clear()
	for p in players:
		var kp: Vector2 = KICKOFF_POS[p.role]
		p.lapis_lengan = ""
		p.taruh(Vector3(kp.x * attack_sign(p.team), 0, kp.y), Vector3(attack_sign(p.team), 0, 0))
	ball.place(Vector3.ZERO)
	var taker = role_of(team, 4)
	taker.taruh(Vector3(-attack_sign(team) * 0.5, 0, 0), Vector3(attack_sign(team), 0, 0))
	var opp = role_of(1 - team, 4)
	opp.taruh(Vector3(attack_sign(team) * 3.4, 0, 0), Vector3(-attack_sign(team), 0, 0))
	_give(taker)
	setpiece_taker = taker

func _end_half() -> void:
	_antre.clear()
	Suara.main("peluit_panjang", 0.7)
	if half == 1:
		state = "half"
		state_t = 0.0
		hud.show_msg("Babak 2", Color.WHITE, 2.6)
		return
	if bool(cfg.get("gugur", false)) and score[0] == score[1]:
		hud.show_msg("Adu penalti", Color("ffe14a"), 2.4)
		state = "adu_jeda"
		state_t = 0.0
		return
	_finish()

func _goal(team: int) -> void:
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
		if _shot_far and _last_kind in ["tembak", "geledek"] and _last_kicker != null and _last_kicker.team == 0:
			stats["gol_jauh"] += 1
	log_goals.append("gol tim%d: %s, kiper %s" % [team, _last_kick, str(shot_eval.get(ball.shot_id, "tidak sempat"))])
	celebrate_p = scorer
	_antre.clear()
	semangat[team] = minf(1.0, semangat[team] + 0.25)
	semangat[1 - team] = minf(1.0, semangat[1 - team] + 0.12)
	guncang = 1.0
	_riuh = 1.0
	Suara.main("sorak", 1.0 if team == 0 else 0.55)
	Suara.main("peluit", 0.5)
	Efek.kick_flash(self, ball.global_position)
	Efek.confetti(self, Vector3(HX * attack_sign(team) * 0.8, 0, 0))
	var jenis := ["joget", "tinju", "joget"]
	_gaya_rayakan = jenis[rng.randi_range(0, 2)]
	for p in players:
		p.move_dir = Vector3.ZERO
		p.sprinting = false
		p.siap = false
		if p.team != team:
			p.aksi("kecewa", rng.randf_range(2.4, 3.2), rng.randf_range(0.85, 1.15))
	if not auto:
		Engine.time_scale = 0.35
		get_tree().create_timer(0.45, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)
	daftar_gol.append([team, scorer.nama])
	hud.gol(teams[team], scorer.nama if scorer.nama != "" else hud.ROLE_NAMES[scorer.role], scorer.number, _last_kind == "geledek")

## Pencetak gol lari ke warga dengan tangan terentang lalu merayakan; teman menyusul.
var _gaya_rayakan := "joget"
func _rayakan() -> void:
	var c = celebrate_p
	if c == null:
		return
	var tuju := Vector3(c.global_position.x * 0.6 + attack_sign(c.team) * 5.0, 0, -7.6)
	for p in team_players[c.team]:
		if p.role == 0:
			if p.action_t <= 0.0:
				p.aksi("sorak", 2.6)
			continue
		var t: Vector3 = tuju if p == c else c.global_position + Vector3([0.0, -2.1, -1.15, 1.15, 2.1][p.role], 0, 0.35 if p.role in [1, 4] else -0.35)
		var d: Vector3 = t - p.global_position
		d.y = 0
		var sampai := d.length() < (0.7 if p == c else 0.9) or state_t > (1.7 if p == c else 2.3)
		if not sampai:
			p.move_dir = d.normalized()
			p.sprinting = p != c
			p.lapis_lengan = "pesawat" if p == c else ""
		else:
			p.lapis_lengan = ""
			p.move_dir = Vector3.ZERO
			p.sprinting = false
			p.face_toward(p.global_position + Vector3(0, 0, 5) if p == c else c.global_position)
			if p.action_t <= 0.0:
				p.aksi(_gaya_rayakan if p == c else "sorak", 3.0)

## Bola mati: pengambil lari ke bola, lawan menjauh. Tidak ada yang dipindah seketika.
func _setpiece(team: int, kind: String, pos: Vector3) -> void:
	state = "ambil"
	state_t = 0.0
	charge = -1.0
	pass_target = null
	_antre.clear()
	_tujuan_mati = pos
	_jenis_mati = kind
	Suara.main("peluit", 0.35)
	var taker = null
	if kind == "gawang":
		taker = gk_of(team)
	else:
		var bd := 999.0
		for p in team_players[team]:
			if p.role == 0:
				continue
			var d := flat_dist(p.global_position, pos)
			if d < bd:
				bd = d
				taker = p
	setpiece_taker = taker
	if team == 0 and taker.role != 0 and not auto:
		human = taker

func _arah_mati() -> Vector3:
	var t: int = setpiece_taker.team
	match _jenis_mati:
		"sudut":
			return Vector3(-signf(_tujuan_mati.x), 0, -signf(_tujuan_mati.z)).normalized()
		"samping":
			return Vector3(attack_sign(t) * 0.35, 0, -signf(_tujuan_mati.z)).normalized()
	return Vector3(attack_sign(t), 0, 0)

func _ambil_bola_mati() -> void:
	var p = setpiece_taker
	var arah := _arah_mati()
	var berdiri := _tujuan_mati - arah * 0.5
	for o in players:
		if o == p or o.role == 0:
			continue
		var tuju := formation(o)
		if o.team != p.team:
			var off := tuju - _tujuan_mati
			off.y = 0
			if off.length() < 4.2:
				tuju = _tujuan_mati + (off.normalized() if off.length() > 0.2 else arah) * 4.6
				tuju.x = clampf(tuju.x, -19.0, 19.0)
				tuju.z = clampf(tuju.z, -9.3, 9.3)
		go_to(o, tuju, 0.8)
	# bola yang keluar digantikan bola dari pinggir setelah sesaat
	if state_t > 0.55 and flat_dist(ball.global_position, _tujuan_mati) > 0.1 and _jenis_mati != "gawang":
		ball.place(_tujuan_mati)
	var d := flat_dist(p.global_position, berdiri)
	if d > 0.45 and state_t < 3.4:
		p.hadap = null
		var to: Vector3 = berdiri - p.global_position
		to.y = 0
		p.move_dir = to.normalized() * clampf(d / 1.5, 0.35, 1.0)
		p.sprinting = d > 3.0
		return
	if state_t < 0.8:
		p.move_dir = Vector3.ZERO
		return
	if d > 0.6:
		p.taruh(berdiri, arah)
	p.move_dir = Vector3.ZERO
	p.sprinting = false
	state = "setpiece"
	state_t = 0.0
	if _jenis_mati == "gawang":
		_keeper_hold(p)
	else:
		p.face_dir(arah)
		ball.place(_tujuan_mati)
		_give(p)

## Mulai ayunan kaki; bola baru lepas saat kaki menyentuhnya.
func _ayunkan(p, klip: String, arah: Vector3, cb: Callable) -> void:
	arah.y = 0
	arah = arah.normalized()
	var t: float = AYUN[klip]
	if klip != "lempar":
		t += 0.1 * p.facing.angle_to(arah) / PI
	p.siap = true
	p.arah_tendang = arah
	p.aksi(klip)
	_antre.append({"p": p, "t": t, "cb": cb})

func _proses_ayunan(dt: float) -> void:
	for i in range(_antre.size() - 1, -1, -1):
		var a: Dictionary = _antre[i]
		if ball.holder != a["p"]:
			a["p"].siap = false
			_antre.remove_at(i)
			continue
		a["t"] -= dt
		if a["t"] <= 0.0:
			_antre.remove_at(i)
			a["p"].siap = false
			(a["cb"] as Callable).call()

func _tambah_semangat(t: int, n: float) -> void:
	if mode != "laga":
		return
	var lama: float = semangat[t]
	semangat[t] = clampf(lama + n, 0.0, 1.0)
	_riuh = maxf(_riuh, clampf(n * 3.0, 0.0, 0.6))
	if lama < 1.0 and semangat[t] >= 1.0 and t == 0 and not auto:
		hud.show_msg("GELEDEK SIAP!", Color("ffc21a"), 1.4)
		Suara.main("kentongan", 0.8)

func _start_play() -> void:
	if state == "setpiece" or state == "kickoff":
		state = "play"
		state_t = 0.0
		setpiece_taker = null

func _give(p) -> void:
	if _last_kicker != null and _last_kind == "oper" and _last_kicker != p and _last_kicker.team == p.team and p.team == 0:
		stats["oper"] += 1
		_tambah_semangat(0, 0.055)
		if mode == "oper" and p == oper_target:
			drill_score += 1
			Efek.kick_flash(self, p.global_position + Vector3(0, 1.0, 0))
			_pick_oper_target(p)
	elif _last_kicker != null and _last_kind == "oper" and _last_kicker != p and _last_kicker.team == p.team:
		_tambah_semangat(p.team, 0.045)
	if ball.linear_velocity.length() > 5.0 and p.flat_speed() < 3.5 and state == "play":
		p.aksi("kontrol")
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
	if gk.dive_t <= 0.0 and gk.stun <= 0.0:
		gk.aksi("tangkap")
	gk.move_dir = Vector3.ZERO
	pass_target = null
	_last_kicker = null

# ------------------------------------------------------------------ latihan
func _drill_reset() -> void:
	celebrate_p = null
	charge = -1.0
	var gk = gk_of(1)
	gk.taruh(Vector3(HX - 0.7, 0, 0), Vector3(-1, 0, 0))
	_antre.clear()
	var pos: Vector3
	if mode == "penalti":
		pos = Vector3(HX - SPOT, 0, 0)
	else:
		pos = Vector3(rng.randf_range(8.0, 12.0), 0, rng.randf_range(-6.0, 6.0))
	ball.place(pos)
	human.taruh(pos - Vector3(0.5, 0, 0), Vector3(1, 0, 0))
	_give(human)
	if mode == "penalti":
		state = "siap_penalti"
		setpiece_taker = human
	else:
		state = "play"
		setpiece_taker = null
	state_t = 0.0

func _oper_reset() -> void:
	for p in players:
		var kp: Vector2 = OPER_POS[p.role]
		p.taruh(Vector3(kp.x, 0, kp.y), Vector3(1, 0, 0))
	_antre.clear()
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
			Suara.main("sorak", 0.45)
			_riuh = 0.8
		else:
			hud.show_msg("Meleset", Color(1, 1, 1, 0.9), 1.0)
		state = "reset"
		state_t = 0.0
		return
	# adu penalti di laga
	if gol:
		pen[_kick_team] += 1
		_riuh = 1.0
		Suara.main("sorak", 0.8 if _kick_team == 0 else 0.4)
		setpiece_kicker.aksi("tinju")
	elif setpiece_kicker != null:
		setpiece_kicker.aksi("kecewa")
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
	if _adu_selesai():
		_finish()
		return
	var t := 0 if pen_kicks[0] <= pen_kicks[1] else 1
	_kick_team = t
	pen_kicks[t] += 1
	var s := attack_sign(t)
	var spot := Vector3(s * (HX - SPOT), 0, 0)
	_antre.clear()
	for p in players:
		if p.role == 0:
			p.taruh(Vector3(s * (HX - 7.0), 0, -8.6 + p.team * 0.6), Vector3(s, 0, 0))
			continue
		p.taruh(Vector3(rng.randf_range(-0.4, 0.4), 0, -6.6 + (p.role - 1) * 0.95 + p.team * 5.5), Vector3(s, 0, 0))
	var order := [4, 3, 2, 1]
	var kicker = role_of(t, order[(pen_kicks[t] - 1) % 4])
	ball.place(spot)
	kicker.taruh(spot - Vector3(s * 0.5, 0, 0), Vector3(s, 0, 0))
	_give(kicker)
	setpiece_taker = kicker
	setpiece_kicker = kicker
	var gk = gk_of(1 - t)
	gk.taruh(Vector3(s * (HX - 0.7), 0, 0), Vector3(-s, 0, 0))
	if t == 0 and not auto:
		human = kicker
	state = "adu_siap"
	state_t = 0.0

func _finish() -> void:
	if _ended:
		return
	_ended = true
	state = "end"
	state_t = 0.0
	charge = -1.0
	var res := {"mode": mode, "skor": score.duplicate(), "pen": pen.duplicate() if pen_kicks[0] > 0 else null,
		"stats": stats.duplicate(), "skor_latihan": drill_score}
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
				for p in team_players[0]:
					p.aksi("joget" if p.role % 2 == 0 else "sorak", 60.0)
				for p in team_players[1]:
					p.aksi("kecewa")
				Efek.confetti(self, w.global_position)
				_riuh = 1.0
				Suara.main("sorak", 0.9)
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
			human._turn_toward(dir.normalized(), dt, 7.0)
		human.move_dir = Vector3.ZERO
	else:
		human.move_dir = dir
		if dir.length() < 0.1:
			human.face_toward(ball.global_position)
		elif ball.holder != null and ball.holder.team == 1 and not human.sprinting and flat_dist(human.global_position, ball.global_position) < 4.0:
			# dekat penggiring lawan: kuda-kuda bertahan, badan selalu menghadap bola
			human.face_toward(ball.global_position)
	if charge >= 0.0:
		charge = minf(1.0, charge + dt * 1.15)

# ------------------------------------------------------------------ aksi
func shoot(p, power: float, aim_z := 0.0, ai := false) -> void:
	if p.siap or ball.holder != p:
		return
	var s := attack_sign(p.team)
	var tz := aim_z if ai else clampf(aim_dir(p).z * 1.7, -1.3, 1.3)
	var ke: Vector3 = Vector3(HX * s + s * 0.3, 0, tz) - ball.global_position
	var geledek: bool = semangat[p.team] >= 1.0 and power > 0.5 and mode == "laga" and state == "play"
	if geledek:
		semangat[p.team] = 0.0
		hud.show_msg("TENDANGAN GELEDEK!", Color("ffc21a"), 1.3)
		Suara.main("kentongan", 0.9)
	_ayunkan(p, "tembak", ke, _lepas_tembak.bind(p, power, tz, ai, geledek))

func _lepas_tembak(p, power: float, tz: float, ai: bool, geledek: bool) -> void:
	var s := attack_sign(p.team)
	var from: Vector3 = ball.global_position
	var to := Vector3(HX * s + s * 0.3, 0, tz) - from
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
	var ai_err := 0.065 - 0.04 * strength(p.team) if ai else -0.006 * latih("tembak")
	var err := rng.randfn(0.0, maxf(0.008, 0.025 + 0.05 * power + ai_err) * (0.4 if geledek else 1.0))
	dir = dir.rotated(Vector3.UP, err)
	var spd := lerpf(13.0, 27.0, power)
	if p.team == 0:
		spd *= 1.0 + 0.02 * latih("tembak")
	if geledek:
		spd = maxf(spd, 25.0) * 1.22
		_geledek_t = 1.1
	var vy := lerpf(0.8, 3.4, power) * clampf(dist / 14.0, 0.45, 1.15)
	if geledek:
		vy *= 0.75
	if state == "adu_siap" or state == "siap_penalti":
		vy = lerpf(0.4, 2.2, power)
	_start_play()
	ball.kick(dir * spd + Vector3(0, vy, 0), p)
	_last_kick = "%s tim%d peran%d jarak%.1f kecepatan%.1f" % ["geledek" if geledek else "tembak", p.team, p.role, dist, spd]
	_last_kicker = p
	_last_kind = "geledek" if geledek else "tembak"
	_shot_far = not in_area(from, 1 - p.team)
	guncang = maxf(guncang, 0.9 if geledek else 0.25 * power)
	Suara.main("tendang", 0.5 + 0.5 * power, 0.8 if geledek else rng.randf_range(0.95, 1.08))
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
	if p.siap or ball.holder != p:
		return
	var mate = best_mate(p, dir)
	var ke: Vector3 = dir if mate == null else mate.global_position - p.global_position
	var klip := "lempar" if ball.in_hands else ("lambung" if kind == "lambung" else "oper")
	_ayunkan(p, klip, ke, _lepas_oper.bind(p, dir, kind, mate))

func _lepas_oper(p, dir: Vector3, kind: String, mate) -> void:
	var from: Vector3 = ball.global_position
	if ball.in_hands:
		ball.in_hands = false
		p.lapis_lengan = ""
		from = p.global_position + p.facing * 0.6 + Vector3(0, 0.25, 0)
		ball.global_position = from
	_start_play()
	Suara.main("oper", 0.55, rng.randf_range(0.92, 1.12))
	if mate == null:
		ball.kick(dir.normalized() * 12.0 + Vector3(0, 0.4, 0), p)
		_last_kicker = p
		_last_kind = "oper"
		return
	var target: Vector3 = mate.global_position
	var mv := Vector3(mate.velocity.x, 0, mate.velocity.z)
	if kind == "terobos":
		target += Vector3(attack_sign(p.team), 0, 0) * 3.5 + mv * 0.5
		target.x = clampf(target.x, -HX + 1.0, HX - 1.0)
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
	ball.kick(vel, p)
	_last_kicker = p
	_last_kind = "oper"
	_last_kick = "oper %s tim%d" % [kind, p.team]
	pass_target = mate

func try_tackle(p, ai: bool) -> void:
	if p.tackle_cool > 0.0 or p.stun > 0.0:
		return
	p.tackle_cool = 1.3 if ai else 0.7
	p.aksi("rebut")
	Suara.main("sapu", 0.25, 1.3)
	var c = ball.holder
	var d := flat_dist(p.global_position + p.facing * 0.4, ball.global_position)
	if c == null:
		if d < 1.2 and ball.global_position.y < 0.8:
			ball.kick(p.facing * 9.0 + Vector3(0, 0.6, 0), p)
		return
	if c.team == p.team or ball.in_hands:
		return
	if d < 1.5:
		var chance := (0.22 + 0.2 * strength(p.team)) if ai else 0.55 + 0.05 * latih("rebut")
		if gaya(p.team) == "keras":
			chance += 0.1
		if rng.randf() < chance:
			ball.holder = null
			ball.kick(p.facing * 3.0 + Vector3(0, 0.2, 0), p)
			p.kick_cool = 0.0
			c.stun = 0.6
			c.aksi("sandung")
			_tambah_semangat(p.team, 0.12)
			if p.team == 0:
				stats["rebut"] += 1
		else:
			p.stun = 0.3

func slide(p) -> void:
	if p.tackle_cool > 0.0 or p.stun > 0.0:
		return
	p.tackle_cool = 1.8
	p.luncur()
	Suara.main("sapu", 0.5)

# ------------------------------------------------------------------ otak komputer
func _ai(dt: float) -> void:
	var chasers := [_chaser(0), _chaser(1)]
	for p in players:
		# kuda-kuda bertahan saat lawan membawa bola di dekatnya
		var jauh := flat_dist(p.global_position, ball.global_position)
		p.tegang = 1.0 if (not has_possession(p.team) and jauh < 9.0) or p.role == 0 else (0.35 if jauh < 11.0 else 0.0)
		if p == human or p.role == 0:
			continue
		# tiap pemain berpikir di waktunya sendiri, jadi mereka tidak bergerak serempak
		p.pikir_t -= dt
		var think: bool = p.pikir_t <= 0.0
		if think:
			p.pikir_t = rng.randf_range(0.17, 0.27)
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
		go_to(p, formation(p), 0.7)
		return
	if ball.holder == p:
		if p.siap:
			return
		if think:
			_ai_carrier(p)
		_ai_giring(p, get_physics_process_delta_time())
		return
	if pass_target == p and ball.holder == null:
		go_to(p, _intercept(p), 1.0, true)
		return
	if not has_possession(p.team) and chaser == p:
		var target: Vector3 = ball.global_position
		if ball.holder != null:
			target = ball.holder.global_position + ball.holder.facing * 0.6
		go_to(p, target, 1.0, flat_dist(p.global_position, target) > 4.0)
		if think and ball.holder != null and ball.holder.team != p.team and state == "play":
			var db := flat_dist(p.global_position, ball.global_position)
			var nafsu := 0.62 if gaya(p.team) == "keras" else 0.45
			if db < 1.5 and rng.randf() < nafsu:
				try_tackle(p, true)
			elif gaya(p.team) == "keras" and db > 1.6 and db < 2.8 and rng.randf() < 0.07 and p.facing.dot((ball.global_position - p.global_position).normalized()) > 0.85:
				slide(p)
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
	var jarak := 16.5 if gaya(p.team) == "jauh" else 12.0
	if semangat[p.team] >= 1.0:
		jarak = maxf(jarak, 15.0)
	if dg < jarak and (lane > (1.2 if gaya(p.team) == "jauh" else 1.6) or dg < 6.0) and rng.randf() < 0.42:
		var power := clampf(0.35 + dg / 22.0, 0.35, 0.95)
		shoot(p, power, rng.randf_range(-1.2, 1.2), true)
		return
	var suka := 0.26 if gaya(p.team) == "oper" else 0.1
	if (press < 2.3 and rng.randf() < 0.7) or rng.randf() < suka:
		var m = best_mate(p, (goal - pos).normalized())
		if m != null and lane_free(pos, m.global_position, p.team) > 1.2:
			do_pass(p, (m.global_position - pos).normalized(), "terobos" if rng.randf() < 0.25 else "biasa")
			return
	p.sprinting = press > 3.0 and p.stamina > 0.4

## Arah giring dihitung tiap langkah fisika lalu dihaluskan, jadi lintasannya melengkung.
func _ai_giring(p, dt: float) -> void:
	var pos: Vector3 = p.global_position
	var goal := Vector3(HX * attack_sign(p.team), 0, 0)
	var dir := (goal - pos).normalized()
	for o in team_players[1 - p.team]:
		var off: Vector3 = pos - o.global_position
		off.y = 0
		var d := off.length()
		if d < 3.2 and d > 0.01:
			dir += off.normalized() * (3.2 - d) * 0.55
	if absf(pos.z) > 7.5:
		dir.z -= signf(pos.z) * 0.9
	p.arah_ai = p.arah_ai.lerp(dir.normalized(), 1.0 - exp(-dt * 6.0))
	p.move_dir = p.arah_ai.normalized()

func _keepers(dt: float) -> void:
	for t in 2:
		var gk = gk_of(t)
		if gk == null or (state == "ambil" and gk == setpiece_taker):
			continue
		var s := attack_sign(t)
		var gx := -HX * s
		var b: Vector3 = ball.global_position
		var bv: Vector3 = ball.linear_velocity
		gk.tegang = 0.0 if ball.holder == gk else clampf(1.5 - flat_dist(gk.global_position, b) / 26.0, 0.35, 1.0)
		gk.lapis_lengan = "pegang" if ball.holder == gk and ball.in_hands else ""
		if ball.holder == gk:
			gk.face_toward(Vector3(0, 0, gk.global_position.z))
			gk.move_dir = Vector3.ZERO
			gk.hold_t += dt
			if practice or state.begins_with("adu"):
				continue
			if gk.hold_t > (1.6 if state == "setpiece" else 1.1) and gk.stun <= 0.0 and not gk.siap:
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
	if gk.team == 0:
		chance += 0.035 * latih("kiper")
	if mode == "tembak" or mode == "penalti" or state.begins_with("adu"):
		chance *= 0.75
	if _last_kind == "geledek":
		chance *= 0.45
	var saved := rng.randf() < chance
	shot_eval[key] = saved
	var side := signf(pz - gk.global_position.z)
	if reach_need > 0.7:
		# badan yang terbang menjangkau hampir semeter; jangan sampai menembus tiang
		var ke := clampf(pz - side * 0.75, -0.8, 0.8)
		gk.terbang(side, clampf((ke - gk.global_position.z) * side, 0.2, 2.0))
	elif saved:
		gk.aksi("tangkap")
	if not saved:
		return
	_tambah_semangat(gk.team, 0.1)
	Suara.main("tepis", 0.6)
	_riuh = maxf(_riuh, 0.5)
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
			if rng.randf() < 0.75:
				ball.kick(p.facing * 7.0 + Vector3(0, 0.5, 0), p)
				c.stun = 0.7
				c.aksi("sandung")
				_tambah_semangat(p.team, 0.14)
				guncang = maxf(guncang, 0.3)
				if p.team == 0:
					stats["rebut"] += 1
			p.slide_t = 0.0

func _ball_rules() -> void:
	_pickup()
	_slides()
	if state != "play":
		return
	var b: Vector3 = ball.global_position
	if mode == "tembak" and (absf(b.x) > HX + 0.12 or absf(b.z) > HZ + 0.12 or (ball.holder != null and ball.holder.role == 0)):
		_drill_reset()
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
	_proses_ayunan(dt)
	for t in 2:
		if semangat[t] < 1.0:
			semangat[t] = maxf(0.0, semangat[t] - dt * 0.004)
	if _geledek_t > 0.0:
		_geledek_t -= dt
		if ball.holder == null and int(_t * 60.0) % 2 == 0:
			Efek.geledek(self, ball.global_position)
	match state:
		"ambil":
			_human_control(dt)
			_ambil_bola_mati()
			_keepers(dt)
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
			_ball_rules()
		"goal":
			_rayakan()
			if state_t > 4.4 and not _tirai:
				if mode == "laga":
					_buka_tirai(start_kickoff.bind(1 - last_scorer))
				else:
					_oper_reset()
					state = "play"
		"half":
			for p in players:
				p.move_dir = Vector3.ZERO
			if state_t > 3.0:
				if not _tirai:
					_buka_tirai(func() -> void:
						half = 2
						clock = half_time
						start_kickoff(1))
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
			if state_t > 2.4 and not _tirai:
				_buka_tirai(_adu_berikut)
		"adu_hasil":
			if state_t > 2.0 and not _tirai:
				_buka_tirai(_adu_berikut)
		"end":
			for p in players:
				if p != celebrate_p:
					p.move_dir = Vector3.ZERO
	if auto and state == "play" and mode == "tembak" and ball.holder == human and state_t > 0.8:
		shoot(human, 0.7, 0.0, true)

## Tutup layar dengan kain sebentar; pemain ditata ulang di baliknya.
func _buka_tirai(cb: Callable) -> void:
	if auto:
		cb.call()
		return
	_tirai = true
	hud.tirai(func() -> void:
		cb.call()
		_update_camera(100.0)
		_tirai = false)

func _process(dt: float) -> void:
	_riuh = move_toward(_riuh, clampf(maxf(semangat[0], semangat[1]) * 0.35, 0.0, 0.35), dt * 0.35)
	Lapangan.set_riuh(_riuh)
	Suara.sorak_latar((0.3 + 0.7 * _riuh) if mode == "laga" else 0.12)
	_update_camera(dt)
	_update_markers()

func _pos(n: Node3D) -> Vector3:
	return n.get_global_transform_interpolated().origin if n.is_inside_tree() else n.position

func _update_camera(dt: float) -> void:
	var b: Vector3 = _pos(ball)
	var pos: Vector3
	var liat: Vector3
	var fov := 36.0
	var laju := 3.4
	if state == "goal" and state_t > 0.75 and celebrate_p != null:
		# turun ke lapangan, mengitari pencetak gol
		var c := _pos(celebrate_p)
		var a := 0.25 + state_t * 0.1 * (1.0 if c.x < 0 else -1.0)
		# spanduk gol menutup sepertiga atas layar, jadi pencetak gol ditaruh di bawahnya
		liat = c + Vector3(0, 1.75, 0)
		pos = c + Vector3(sin(a) * 6.2, 1.7, cos(a) * 6.2)
		fov = 40.0
		laju = 2.6
	elif state == "end" and celebrate_p != null:
		var c2 := _pos(celebrate_p)
		liat = c2 + Vector3(0, 1.2, 0)
		pos = c2 + Vector3(sin(_t * 0.2) * 6.5, 2.0, cos(_t * 0.2) * 6.5)
		laju = 1.6
	elif mode == "penalti" or state.begins_with("adu") or state == "siap_penalti" or state == "tendangan" and mode != "tembak":
		# di belakang penendang, menghadap gawang
		var s := attack_sign(_kick_team) if state.begins_with("adu") else 1.0
		pos = Vector3(s * (HX - SPOT - 6.4), 3.0, 1.5)
		liat = Vector3(s * (HX - 1.0), 0.75, 0.0)
		fov = 38.0
	elif mode == "tembak":
		pos = Vector3(3.0, 5.4, 8.6 + cam_focus.z)
		cam_focus = cam_focus.lerp(Vector3(0, 0, clampf(human.global_position.z * 0.7, -4.0, 4.0)), 1.0 - exp(-dt * 3.0))
		liat = Vector3(15.5, 0.4, cam_focus.z * 0.25)
		fov = 40.0
	else:
		var v: Vector3 = ball.linear_velocity
		v.y = 0
		var depan := v.limit_length(12.0) * 0.16
		var f := Vector3(clampf(b.x + depan.x, -13.6, 15.8), 0, clampf((b.z + depan.z) * 0.62, -5.6, 4.6))
		if mode == "oper":
			f = Vector3(clampf(b.x, -7.0, 3.0) , 0, clampf(b.z * 0.5, -3.0, 3.0))
		# dekat gawang kamera merapat
		var rapat := clampf((absf(b.x) - 8.0) / 9.0, 0.0, 1.0)
		cam_focus = cam_focus.lerp(f, 1.0 - exp(-dt * 3.2))
		pos = cam_focus + Vector3(0, lerpf(9.6, 8.2, rapat), lerpf(14.6, 12.8, rapat))
		liat = cam_focus + Vector3(0, 0.6, -1.9)
		laju = 9.0
		if mode == "oper":
			pos += Vector3(0, 1.6, 2.2)
	var k := 1.0 - exp(-dt * laju)
	_cam_pos = _cam_pos.lerp(pos, k)
	_cam_liat = _cam_liat.lerp(liat, k)
	_cam_fov = lerpf(_cam_fov, fov, k)
	guncang = maxf(0.0, guncang - dt * 2.2)
	var g := guncang * guncang * 0.16
	cam.global_position = _cam_pos + Vector3(sin(_t * 71.0), sin(_t * 83.0 + 1.0), 0.0) * g
	cam.fov = _cam_fov
	if cam.global_position.distance_to(_cam_liat) > 0.1:
		cam.look_at(_cam_liat, Vector3.UP)

func _update_markers() -> void:
	var show: bool = human != null and state != "end" and state != "goal"
	marker_tri.visible = show
	marker_ring.visible = show
	if show:
		var hp := _pos(human)
		marker_tri.global_position = hp + Vector3(0, 2.25 + 0.07 * sin(_t * 5.0), 0)
		marker_ring.global_position = hp + Vector3(0, 0.03, 0)
	target_ring.visible = mode == "oper" and oper_target != null and state != "end"
	if target_ring.visible:
		var pulse := 1.0 + 0.12 * sin(_t * 6.0)
		target_ring.global_position = _pos(oper_target) + Vector3(0, 0.04, 0)
		target_ring.scale = Vector3(pulse, 0.05, pulse)

# ------------------------------------------------------------------ jeda dan selesai
func toggle_pause() -> void:
	if state == "end":
		return
	var p := not get_tree().paused
	get_tree().paused = p
	if p:
		_pause_panel = _panel("JEDA", [], [["main", "Lanjut", UI.DAUN, toggle_pause], ["ulang", "Ulang", UI.KUNYIT, _restart], ["rumah", "Keluar", UI.CABAI, _quit]])
	elif _pause_panel != null:
		_pause_panel.queue_free()
		_pause_panel = null

func _show_end_panel(info: Dictionary) -> void:
	var lines: Array = (info.get("baris", []) as Array).duplicate()
	if mode == "laga":
		for t in 2:
			var hitung := {}
			for g in daftar_gol:
				if g[0] == t:
					hitung[g[1]] = int(hitung.get(g[1], 0)) + 1
			var nama := []
			for n in hitung:
				nama.append("%s %d" % [n, hitung[n]] if hitung[n] > 1 else String(n))
			if not nama.is_empty():
				lines.append("Gol %s: %s" % [String(teams[t]["nama"]), ", ".join(nama)])
	var buttons := []
	if bool(cfg.get("karier", false)):
		buttons.append(["main", "Lanjut", UI.DAUN, _lanjut])
	else:
		buttons.append(["ulang", "Main lagi", UI.KUNYIT, _restart])
		buttons.append(["rumah", "Beranda", UI.CABAI, _quit])
	_end_panel = _panel(String(info.get("judul", "Selesai")).to_upper(), lines, buttons, int(info.get("koin", 0)))

## Spanduk judul, papan isi, dan deretan tombol. Saat selesai, papan di kiri supaya perayaan terlihat.
func _panel(title: String, lines: Array, items: Array, coins := 0) -> Control:
	var vs := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.size = vs
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var selesai := state == "end"
	var dim := ColorRect.new()
	dim.color = Color(UI.TINTA, 0.18 if selesai else 0.6)
	dim.size = vs
	root.add_child(dim)
	_layer.add_child(root)
	var lebar := 560.0
	var x := 56.0 if selesai else (vs.x - lebar) * 0.5
	var sp := Spanduk.new()
	sp.size = Vector2(lebar, 128)
	sp.tali = 160.0
	sp.baris = [[title, 76 if title.length() <= 8 else 56, UI.KUNYIT if title in ["JEDA", "SERI", "SELESAI"] else (UI.CABAI if title != "KALAH" else UI.LANGIT), UI.TINTA]]
	sp.position = Vector2(x, 60 if selesai else vs.y * 0.5 - 170)
	root.add_child(sp)
	var isi: Array = [sp]
	var y := sp.position.y + 168.0
	if not lines.is_empty():
		var p := UI.panel(UI.KAIN, 12, 20)
		p.custom_minimum_size = Vector2(lebar, 0)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		p.add_child(v)
		for i in lines.size():
			var l := UI.judul(String(lines[i]), 34) if i == 0 else UI.label(String(lines[i]), 20)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(lebar - 40, 0)
			v.add_child(l)
		if coins > 0:
			var c := UI.coin_row(coins, 30)
			c.alignment = BoxContainer.ALIGNMENT_CENTER
			v.add_child(c)
		p.position = Vector2(x, y)
		root.add_child(p)
		p.reset_size()
		y += p.get_combined_minimum_size().y + 22.0
		isi.append(p)
	var n := items.size()
	var jarak := 16.0
	var w := minf(260.0, (lebar - jarak * (n - 1)) / n) if n > 1 else lebar
	for i in n:
		var it: Array = items[i]
		var b = IconButton.new()
		b.kind = it[0]
		b.caption = it[1]
		b.caption_size = 22
		b.bg = it[2]
		b.round_shape = false
		b.size = Vector2(w, 116)
		b.position = Vector2(x + (lebar - w * n - jarak * (n - 1)) * 0.5 + i * (w + jarak), minf(y, vs.y - 136))
		b.pressed.connect(it[3])
		root.add_child(b)
		isi.append(b)
	UI.masuk(isi, Vector2(0, -60))
	return root

func _exit_tree() -> void:
	Engine.time_scale = 1.0 if not auto else Engine.time_scale
	Suara.sorak_latar(0.0)

func _restart() -> void:
	get_tree().paused = false
	keluar.emit("ulang")

func _lanjut() -> void:
	get_tree().paused = false
	keluar.emit("lanjut")

func _quit() -> void:
	get_tree().paused = false
	keluar.emit("menu")
