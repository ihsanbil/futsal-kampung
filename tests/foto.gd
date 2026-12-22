extends Node
## Mengambil foto layar di GitHub Actions (layar virtual) supaya tampilan bisa dicek tanpa tablet.

const App = preload("res://scripts/main.gd")
const Lap = preload("res://scripts/field.gd")

var dir := ""
var app = null

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + n + ".png")
	print("FOTO: ", n)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	dir = OS.get_environment("FOTO_DIR")
	if dir == "":
		dir = "user://foto"
	DirAccess.make_dir_recursive_absolute(dir)
	Data.koin = 420
	Data.catat("gol", 2)
	app = App.new()
	add_child(app)
	await _wait(2.0)
	await _shot("01-beranda")
	app.show_screen("karier")
	await _wait(0.5)
	await _shot("02-karier")
	app.show_screen("tim")
	await _wait(0.5)
	await _shot("03-tim-saya")
	app.show_screen("latihan")
	await _wait(0.5)
	await _shot("04-latihan")
	app.show_screen("cepat")
	await _wait(0.5)
	await _shot("05-tanding-cepat")
	app.show_screen("atur")
	await _wait(0.5)
	await _shot("06-atur")
	# laga karier di lapangan gang
	app._main_karier()
	var m = app._match
	await _wait(1.5)
	await _shot("07-gang-kickoff")
	m._on_press("oper")
	await _wait(5.0)
	await _shot("08-gang-main")
	# rangkaian lari dari samping
	m.set_process(false)
	m.hud.joy = Vector2(1, 0)
	for i in 4:
		var h = m.human
		m.cam.global_position = h.global_position + Vector3(0.0, 1.2, 4.2)
		m.cam.look_at(h.global_position + Vector3(0, 0.9, 0), Vector3.UP)
		await _shot("09-lari-%d" % i)
		await _wait(0.12)
	m.hud.joy = Vector2.ZERO
	m.set_process(true)
	# adu penalti: paksa skor seri di akhir babak 2
	m.cfg["gugur"] = true
	m.score = [2, 2]
	m.half = 2
	m.clock = 0.2
	if m.state != "play":
		m._start_play()
	await _wait(3.2)
	await _shot("10-adu-penalti")
	m.auto = true
	await _wait(25.0)
	await _shot("11-akhir-karier")
	# tanding cepat di GOR
	app._cepat["lapangan"] = 0
	app.start_match({"mode": "laga", "lapangan": "gor", "hasil_cb": app._hasil_cepat})
	m = app._match
	await _wait(1.5)
	m._on_press("oper")
	await _wait(4.0)
	await _shot("12-gor-main")
	m.clock = 0.1
	m.half = 2
	await _wait(1.5)
	await _shot("13-akhir-cepat")
	# arena nasional
	app.start_match({"mode": "laga", "lapangan": "arena", "hasil_cb": app._hasil_cepat})
	m = app._match
	await _wait(1.5)
	await _shot("13b-arena-kickoff")
	m._on_press("oper")
	await _wait(4.0)
	await _shot("13c-arena-main")
	m.set_process(false)
	m.cam.global_position = Vector3(-6, 2.2, 6)
	m.cam.look_at(Vector3(4, 2.5, -14), Vector3.UP)
	await _wait(0.2)
	await _shot("13d-arena-tribun")
	m.cam.global_position = m.human.global_position + Vector3(-2.2, 1.6, 3.6)
	m.cam.look_at(m.human.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	await _wait(0.2)
	await _shot("13e-arena-dekat")
	# wajah-wajah pemain dari dekat
	var k := 0
	for pl in m.team_players[0]:
		m.cam.global_position = pl.global_position + Vector3(0.0, 1.75, 1.3)
		m.cam.look_at(pl.global_position + Vector3(0, 1.62, 0), Vector3.UP)
		await _wait(0.15)
		await _shot("13f-wajah-%d" % k)
		k += 1
	m.cam.global_position = Vector3(-4, 3.0, 2)
	m.cam.look_at(Vector3(-2, 1.0, -Lap.HZ), Vector3.UP)
	await _wait(0.15)
	await _shot("13g-wasit")
	m.set_process(true)
	# latihan
	app._main_latihan("oper")
	m = app._match
	await _wait(2.0)
	await _shot("14-latihan-oper")
	app._main_latihan("penalti")
	m = app._match
	await _wait(1.5)
	await _shot("15-latihan-penalti")
	app._main_latihan("tembak")
	m = app._match
	await _wait(1.5)
	m.charge = 0.7
	m._on_release("tendang", 0.7)
	await _wait(0.35)
	await _shot("16-latihan-tembak")
	app.show_screen("beranda")
	await _wait(1.0)
	await _shot("17-beranda-lagi")
	get_tree().quit(0)
