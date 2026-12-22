extends Node
## Rekam laga ke video: godot --write-movie keluar.avi --fixed-fps 60 --path . res://tests/film.tscn
## KAMERA=dekat|kiper|main, DETIK=10, LAPANGAN=gang
const Match = preload("res://scripts/match.gd")
func _ready() -> void:
	var kam := OS.get_environment("KAMERA")
	var lama := float(OS.get_environment("DETIK"))
	seed(7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var v := OS.get_environment("LAPANGAN")
	var m = Match.new({"mode": "penalti" if kam == "kiper" else "laga", "auto": true, "lapangan": v if v != "" else "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	m.rng.seed = 11
	m.hud.visible = kam == "main"
	var fokus := Vector3.ZERO
	var t := 0.0
	while t < lama:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		if kam == "main":
			continue
		m.set_process(false)
		m._process(dt)
		var c: Vector3 = m.ball.global_position
		if kam == "kiper":
			c = Vector3(17.5, 0, 0)
			m.cam.global_position = Vector3(12.0, 1.7, 4.0)
			m.cam.fov = 40
			m.cam.look_at(Vector3(18.8, 0.8, 0))
			continue
		fokus = fokus.lerp(Vector3(c.x, 0, c.z), 1.0 - exp(-dt * 4.0))
		m.cam.global_position = fokus + Vector3(0, 2.3, 6.2)
		m.cam.fov = 42
		m.cam.look_at(fokus + Vector3(0, 0.85, 0))
	get_tree().quit()
