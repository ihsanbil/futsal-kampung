extends Node
## Foto cepat satu laga: LAPANGAN=gang|gor|arena, DETIK="1,4,7", CAM opsional "samping". Dipakai untuk memeriksa tampilan.
const Match = preload("res://scripts/match.gd")
func _ready() -> void:
	var dir := OS.get_environment("FOTO_DIR")
	var v := OS.get_environment("LAPANGAN")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	seed(5)
	var me := Data.tim_laga(Data.tim)
	var m = Match.new({"mode": OS.get_environment("MODE") if OS.get_environment("MODE") != "" else "laga", "lapangan": v, "tim": [me, Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	m._on_press("oper")
	var t := 0.0
	var i := 0
	var paksa := OS.get_environment("PAKSA")
	for d in OS.get_environment("DETIK").split(","):
		while t < float(d):
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if t > 0.6 and t < 0.62:
				m._on_press("oper")
			if paksa == "gol" and t > 1.5:
				paksa = ""
				m._start_play()
				m._goal(0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s%s-%d.png" % [dir, v, OS.get_environment("PAKSA"), i])
		i += 1
	print("ADEGAN: draw ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prim ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
