extends Node
## Ukur waktu skrip dan jumlah yang digambar tiap bingkai.
## godot --path . res://tests/beban.tscn   (LAPANGAN=gang|gor|arena MATI=lembut,lirik,hud,penonton)
const Match = preload("res://scripts/match.gd")
func _ready() -> void:
	seed(7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var v := OS.get_environment("LAPANGAN")
	var m = Match.new({"mode": "laga", "auto": true, "lapangan": v if v != "" else "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	var mati := OS.get_environment("MATI").split(",", false)
	for p in m.players:
		if "lembut" in mati:
			p.lembut.active = false
		if "lirik" in mati:
			p.lirik.active = false
		if "pohon" in mati:
			p.tree.active = false
	if "hud" in mati:
		m.hud.visible = false
	for i in 120:
		await get_tree().process_frame
	var a := 0.0
	var b := 0.0
	var t0 := Time.get_ticks_usec()
	for i in 240:
		await get_tree().process_frame
		a += Performance.get_monitor(Performance.TIME_PROCESS)
		b += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("BEBAN %s mati=%s: proses %.2f ms, fisika %.2f ms, nyata %.2f ms/bingkai, gambar %d, segitiga %d, simpul %d" % [v, mati, a / 240 * 1000, b / 240 * 1000, (Time.get_ticks_usec() - t0) / 240000.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	get_tree().quit()
