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
	_park(h, d)
	h.global_position = Vector3(-8, 0, 0)
	h.face_dir(Vector3(1, 0, 0))
	m._give(h)
	m.human = h
	_cpos = h.global_position + Vector3(-2.5, 2.0, 5.2)
	var urutan := [["trik_stepover", 1.0], ["trik_roulette", -1.0], ["trik_elastico", 1.0], ["trik_kolong", 0.0],
		["trik_geser", -1.0], ["trik_angkat", 0.0], ["trik_tarikbalik", 1.0]]
	for u in urutan:
		_park(h, d)
		if m.ball.holder != h:
			m._give(h)
		var f: Vector3 = h.facing
		d.global_position = h.global_position + f * 2.6 + Vector3(0, 0, 0.15)
		d.reset_physics_interpolation()
		d.stun = 0.0
		d.face_dir(-f)
		m.hud.joy = Vector2(f.x, f.z) * 0.6
		await _wait(0.55)
		var n: String = u[0]
		if n != "trik_kolong" and n != "trik_angkat":
			n = m._trik_varian(n, float(u[1]), h)
		m.hud.joy = Vector2.ZERO
		print("VIDEO: ", n, " ", m.do_trick(h, n))
		await _wait(float(TrikData.DATA[n]["dur"]) + 0.2)
		m.hud.joy = Vector2(h.facing.x, h.facing.z) * 0.7
		await _wait(0.6)
		if m.ball.holder != h:
			# bola lepas (kolong, angkat): kejar dulu
			for i in 20:
				var to: Vector3 = m.ball.global_position - h.global_position
				m.hud.joy = Vector2(to.x, to.z).normalized()
				await _wait(0.1)
				if m.ball.holder == h:
					break
	# akhir: kamera siaran biasa, laga berjalan sendiri sebentar
	m.hud.joy = Vector2.ZERO
	m.auto = true
	m.human = null
	_follow = false
	_cam.current = false
	m.cam.current = true
	m.set_process(true)
	await _wait(5.0)
	get_tree().quit(0)

## Pemain lain disingkirkan supaya gocek terlihat jelas.
func _park(h, d) -> void:
	for p in m.players:
		if p != h and p != d:
			p.stun = 3.0
			if p.role != 0:
				var z: float = -7.0 if p.team == 0 else 7.0
				p.global_position = Vector3(clampf(p.global_position.x, -15, 15), 0, z)
				p.reset_physics_interpolation()

func _process(dt: float) -> void:
	if m == null or _cam == null or not _follow or m.human == null:
		return
	var hp: Vector3 = m.human.get_global_transform_interpolated().origin
	var want := hp + Vector3(-2.4, 2.0, 5.0)
	_cpos = _cpos.lerp(want, 1.0 - exp(-dt * 3.0))
	_cam.global_position = _cpos
	_cam.look_at(hp + Vector3(0.6, 0.8, 0), Vector3.UP)
