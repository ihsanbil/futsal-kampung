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
	m.set_process(false)
	await _face(m, m.human, "08b-gang-wajah")
	m.set_process(true)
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
	m.set_process(false)
	await _face(m, m.human, "12b-gor-wajah")
	m.set_process(true)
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
		await _face(m, pl, "13f-wajah-%d" % k)
		k += 1
	m.cam.global_position = Vector3(-4, 3.0, 2)
	m.cam.look_at(Vector3(-2, 1.0, -Lap.HZ), Vector3.UP)
	await _wait(0.15)
	await _shot("13g-wasit")
	m.set_process(true)
	# pelanggaran keras: peluit, kartu kuning, lalu tendangan bebas
	await _wait(1.0)
	if m.state != "play":
		m._start_play()
	var korban = m.role_of(0, 4)
	var pelaku = m.role_of(1, 1)
	korban.global_position = Vector3(6.0, 0, 3.0)
	m._give(korban)
	pelaku.global_position = korban.global_position - korban.facing * 0.8
	m._foul(pelaku, korban, true)
	await _wait(0.9)
	await _shot("13h-kartu-kuning")
	await _wait(2.4)
	await _shot("13i-tendangan-bebas")
	# pelanggaran di daerah penalti: penalti
	m._start_play()
	korban.global_position = Vector3(16.5, 0, 1.0)
	m._give(korban)
	m._foul(pelaku, korban, false)
	await _wait(2.0)
	await _shot("13j-penalti-laga")
	# laga jalanan: kandang, gocek
	app._main_jalanan()
	m = app._match
	await _wait(1.5)
	await _shot("13k-jalanan")
	m._start_play()
	var h2 = m.role_of(0, 4)
	h2.global_position = Vector3(-4, 0, 1)
	m._give(h2)
	m.human = h2
	var lw = m.role_of(1, 1)
	lw.global_position = Vector3(-1.6, 0, 1.1)
	await _wait(0.2)
	m.do_trick(h2, m._trik_varian("trik_roulette", -1.0, h2))
	await _wait(0.5)
	await _shot("13l-jalanan-gocek")
	await _wait(1.2)
	await _shot("13m-jalanan-sesudah")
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

## Foto wajah dari depan: kamera diletakkan di arah hadap pemain.
func _face(m, pl, name: String) -> void:
	var f: Vector3 = pl.facing
	f.y = 0
	if f.length() < 0.1:
		f = Vector3(0, 0, 1)
	f = f.normalized()
	var side := Vector3.UP.cross(f) * 0.35
	m.cam.global_position = pl.global_position + f * 1.25 + side + Vector3(0, 1.72, 0)
	m.cam.look_at(pl.global_position + Vector3(0, 1.62, 0), Vector3.UP)
	await _wait(0.15)
	await _shot(name)
