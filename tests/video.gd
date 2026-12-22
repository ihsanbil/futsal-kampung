extends Node
## Video pendek gocek untuk dicek tanpa tablet: dijalankan dengan --write-movie di GitHub Actions.
## Kamera dekat mengikuti pemain, satu lawan dipasang di depan sebelum tiap gocek.

const App = preload("res://scripts/main.gd")
const TrikData = preload("res://scripts/trik_data.gd")

var app = null
var m = null
var _cam: Camera3D
var _follow := true
var _cpos := Vector3.ZERO
var _lawan = null

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	app = App.new()
	add_child(app)
	await _wait(0.3)
	app._main_jalanan({"babak_detik": 600.0})
	m = app._match
	await _wait(0.6)
	m._start_play()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.add_child(_cam)
	_cam.current = true
	m.set_process(false)
	var h = m.role_of(0, 4)
	var d = m.role_of(1, 1)
	_lawan = d
	# satu lawan satu: pemain lain disembunyikan sekali di awal (tidak dipindah-pindah lagi)
	for p in m.players:
		if p != h and p != d:
			p.visible = false
			p.process_mode = Node.PROCESS_MODE_DISABLED
			p.global_position = Vector3(40, 0, 40 + p.role)
	h.global_position = Vector3(-8, 0, 0)
	h.face_dir(Vector3(1, 0, 0))
	d.global_position = Vector3(-1, 0, 0.3)
	d.face_dir(Vector3(-1, 0, 0))
	for p in [h, d]:
		p.reset_physics_interpolation()
	m._give(h)
	m.human = h
	_cpos = h.global_position + Vector3(-2.4, 2.0, 5.0)
	var urutan := [["trik_stepover", 1.0], ["trik_roulette", -1.0], ["trik_elastico", 1.0], ["trik_kolong", 0.0],
		["trik_geser", -1.0], ["trik_angkat", 0.0], ["trik_tarikbalik", 1.0]]
	for u in urutan:
		# lari ke arah lawan sampai jaraknya pas, lawan dilarang merebut dulu
		for i in 40:
			d.tackle_cool = maxf(d.tackle_cool, 0.5)
			var to: Vector3 = d.global_position - h.global_position
			to.y = 0
			if to.length() < 2.4 and m.ball.holder == h:
				break
			if m.ball.holder != h:
				to = m.ball.global_position - h.global_position
				to.y = 0
			m.hud.joy = Vector2(to.x, to.z).normalized() * 0.65
			await _wait(0.05)
		if m.state != "play":
			m._start_play()
		if m.ball.holder != h:
			m._give(h)
		var n: String = u[0]
		if n != "trik_kolong" and n != "trik_angkat":
			n = m._trik_varian(n, float(u[1]), h)
		m.hud.joy = Vector2.ZERO
		print("VIDEO: ", n, " ", m.do_trick(h, n))
		await _wait(float(TrikData.DATA[n]["dur"]) + 0.15)
		# lanjut lari sebentar, lalu ambil bola lagi kalau lepas
		for i in 24:
			var tgt: Vector3 = m.ball.global_position - h.global_position
			tgt.y = 0
			if m.ball.holder == h:
				tgt = h.facing
			m.hud.joy = Vector2(tgt.x, tgt.z).normalized() * 0.75
			await _wait(0.05)
		# putar balik menghadap lawan dengan menggiring
		for i in 16:
			var back: Vector3 = d.global_position - h.global_position
			m.hud.joy = Vector2(back.x, back.z).normalized() * 0.5
			await _wait(0.05)
	# akhir: kamera siaran biasa, laga berjalan sendiri sebentar
	m.hud.joy = Vector2.ZERO
	for p in m.players:
		p.visible = true
		p.process_mode = Node.PROCESS_MODE_INHERIT
	m.auto = true
	m.human = null
	_follow = false
	_cam.current = false
	_lawan = null
	m.start_kickoff(0)
	m.cam.current = true
	m.set_process(true)
	await _wait(6.0)
	get_tree().quit(0)

func _process(dt: float) -> void:
	# lawan menekan dan ikut terkecoh, tapi tidak merebut bola selama rekaman gocek
	if _lawan != null:
		_lawan.tackle_cool = maxf(_lawan.tackle_cool, 0.5)
		_lawan.kick_cool = maxf(_lawan.kick_cool, 0.2)
		_lawan.slide_t = 0.0
	if m == null or _cam == null or not _follow or m.human == null:
		return
	var hp: Vector3 = m.human.get_global_transform_interpolated().origin
	var want := hp + Vector3(-2.4, 2.0, 5.0)
	_cpos = _cpos.lerp(want, 1.0 - exp(-dt * 3.0))
	_cam.global_position = _cpos
	_cam.look_at(hp + Vector3(0.6, 0.8, 0), Vector3.UP)
