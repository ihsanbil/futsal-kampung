extends Node
## Mengambil foto layar di GitHub Actions (layar virtual) supaya tampilan bisa dicek tanpa tablet.

const Match = preload("res://scripts/match.gd")
const MainMenu = preload("res://scripts/main.gd")

var dir := ""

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
	var menu = MainMenu.new()
	add_child(menu)
	await _wait(2.0)
	await _shot("1-menu")
	menu._open_settings()
	await _wait(0.6)
	await _shot("1b-atur")
	menu.queue_free()
	await _wait(0.2)
	var m = Match.new()
	add_child(m)
	await _wait(1.5)
	await _shot("2-kickoff")
	m._on_press("oper")
	await _wait(5.0)
	await _shot("3-main")
	await _wait(6.0)
	await _shot("4-main")
	m.toggle_pause()
	await _wait(0.4)
	await _shot("4b-jeda")
	m.toggle_pause()
	await _wait(0.2)
	# rangkaian gerak: pemain kamu berlari ke kanan, kamera di samping
	m.set_process(false)
	m.hud.joy = Vector2(1, 0)
	for i in 8:
		var h = m.human
		m.cam.global_position = h.global_position + Vector3(0.0, 1.2, 4.2)
		m.cam.look_at(h.global_position + Vector3(0, 0.9, 0), Vector3.UP)
		await _shot("7-lari-%d" % i)
		await _wait(0.09)
	m.hud.joy = Vector2(0.25, 0)
	await _wait(0.8)
	for i in 4:
		var h2 = m.human
		m.cam.global_position = h2.global_position + Vector3(0.0, 1.2, 4.2)
		m.cam.look_at(h2.global_position + Vector3(0, 0.9, 0), Vector3.UP)
		await _shot("8-jalan-%d" % i)
		await _wait(0.12)
	m.hud.joy = Vector2.ZERO
	m.set_process(true)
	await _wait(0.5)
	m.cam.global_position = m.human.global_position + Vector3(-2.5, 1.7, 4.0)
	m.cam.look_at(m.human.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	m.set_process(false)
	await _wait(0.3)
	await _shot("5-dekat")
	m.set_process(true)
	m.queue_free()
	await _wait(0.2)
	var p = Match.new()
	p.practice = true
	add_child(p)
	await _wait(1.5)
	p.charge = 0.7
	p._on_release("tendang", 0.7)
	await _wait(0.35)
	await _shot("6-latihan")
	get_tree().quit(0)
