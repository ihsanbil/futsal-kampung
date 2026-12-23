extends Node3D
## Beban gambar 10 pemain berlari: segitiga, gambar, dan ms per bingkai. Untuk membandingkan sebelum dan sesudah.
const Pemain = preload("res://scripts/player.gd")
func _ready() -> void:
	var c := Camera3D.new()
	add_child(c)
	c.position = Vector3(0, 7, 13)
	c.look_at(Vector3(0, 0.5, 0))
	c.fov = 40
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-45, -40, 0)
	s.shadow_enabled = OS.get_environment("BAYANG") != "0"
	add_child(s)
	get_viewport().mesh_lod_threshold = 2.0
	for i in 10:
		var m: Node3D = Pemain.MODEL.instantiate()
		add_child(m)
		m.position = Vector3((i % 5 - 2) * 2.4, 0, (i / 5) * 3.0 - 1.5)
		Pemain.dandani(m, {}, i)
		# COPOT="Rinci,Rambut,Kepala,morf,polos" : lepas bagian itu untuk melihat harganya
		var copot := OS.get_environment("COPOT").split(",", false)
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if copot.has(String(mi.name)) or (copot.has("Rambut") and mi.get_parent() is BoneAttachment3D):
				mi.free()
				continue
			if copot.has("morf"):
				for k in mi.get_blend_shape_count():
					mi.set_blend_shape_value(k, 0.0)
			if copot.has("polos"):
				for k in mi.mesh.get_surface_count():
					mi.set_surface_override_material(k, StandardMaterial3D.new())
		if copot.has("Rinci") or copot.has("Kepala"):
			m.get_node("Rupa").set_process(false)
		var ap := Pemain.pasang_gerakan(m)
		ap.get_animation("g/lari").loop_mode = Animation.LOOP_LINEAR
		ap.play("g/lari")
	for i in 10:
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - t < 5000000:
		await get_tree().process_frame
		n += 1
	print("BEBAN %.1f ms/bingkai, segitiga %d, gambar %d" % [(Time.get_ticks_usec() - t) / 1000.0 / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("BEBAN: memori %d MB, gambar %d MB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()
