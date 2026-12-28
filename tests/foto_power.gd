extends Node
## Foto laga powerplay saja, satu laga, untuk cek visual tombol POWER.
## FOTO_DIR=/folder godot --path . res://tests/foto_power.tscn (perlu layar)
const Match = preload("res://scripts/match.gd")

func _ready() -> void:
	var dir := OS.get_environment("FOTO_DIR")
	if dir == "":
		dir = "user://foto"
	DirAccess.make_dir_recursive_absolute(dir)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var m = Match.new({"mode": "laga", "lapangan": "gor", "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(2, 2, rng))]})
	add_child(m)
	m.rng.seed = 11
	m._on_press("oper")
	await get_tree().create_timer(1.2).timeout
	m._antre.clear()
	m.state = "play"
	var pivo = m.role_of(0, 4)
	pivo.taruh(Vector3(8, 0, 2), Vector3(1, 0, 0))
	m.ball.place(Vector3(8.5, 0, 2))
	m._give(pivo)
	m.human = pivo
	m._on_press("power")
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/powerplay.png")
	print("FOTO: powerplay kiper x ", m.gk_of(0).global_position.x)
	get_tree().quit()
