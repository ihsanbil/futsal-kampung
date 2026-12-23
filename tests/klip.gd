extends Node3D
## Lembar gerakan: tiap klip dirender sebagai deret pose supaya gerakan bisa diperiksa dari gambar.
## KLIP="lari,tembak" SISI=samping|depan|muka FOTO_DIR=/folder godot --path . res://tests/klip.tscn
const Pemain = preload("res://scripts/player.gd")
func _ready() -> void:
	var dir := OS.get_environment("FOTO_DIR")
	var lib: AnimationLibrary = load("res://assets/gerakan.res")
	var names := OS.get_environment("KLIP").split(",", false)
	if names.is_empty():
		names = PackedStringArray(lib.get_animation_list())
	var side := OS.get_environment("SISI") == "samping"
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("33405a")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.6, 0.65, 0.75)
	we.environment.ambient_light_energy = 0.7
	add_child(we)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(40, 40)
	add_child(fl)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("5d6b7a")
	fl.material_override = fm
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	const N := 8
	var gap := 1.5
	cam.size = N * gap
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.position = Vector3((N - 1) * gap * 0.5, 2.6, 12)
	cam.look_at(Vector3((N - 1) * gap * 0.5, 0.95, 0))
	if OS.get_environment("SISI") == "muka":
		gap = 0.5
		cam.size = N * gap
		cam.position = Vector3((N - 1) * gap * 0.5, 1.75, 12)
		cam.look_at(Vector3((N - 1) * gap * 0.5, 1.66, 0))
	if OS.get_environment("SISI") == "atas":      # badan atas dan tangan
		cam.size = N * 1.1
		gap = 1.1
		cam.position = Vector3((N - 1) * gap * 0.5, 1.7, 12)
		cam.look_at(Vector3((N - 1) * gap * 0.5, 1.5, 0))
	var ms := []
	var bola := []         # bola pada jalurnya, untuk klip yang punya LINTAS
	for i in N:
		var m: Node3D = Pemain.MODEL.instantiate()
		add_child(m)
		m.position.x = i * gap
		m.rotation.y = PI / 2 if side else 0.0
		Pemain.dandani(m, {}, i)
		var ap: AnimationPlayer = Pemain.find_anim(m)
		ap.add_animation_library("g", lib)
		ms.append(ap)
		var b := MeshInstance3D.new()
		b.mesh = SphereMesh.new()
		b.mesh.radius = 0.105
		b.mesh.height = 0.21
		m.add_child(b)
		bola.append(b)
	for n in names:
		var a := lib.get_animation(n)
		for i in N:
			ms[i].play("g/" + n)
			ms[i].seek(a.length * i / float(N if a.loop_mode else N - 1), true)
			ms[i].pause()
			var tg := preload("res://scripts/tangan.gd").new(ms[i].get_parent().find_children("*", "Skeleton3D", true, false)[0])
			tg.mulai(n)
			for f in int(a.length * 60.0 * i / float(N - 1)) + 1:
				tg.langkah(1.0 / 60.0, "santai", "santai")
			bola[i].visible = Pemain.LINTAS.has(n) or a.has_meta("bola")
			if a.has_meta("bola"):
				bola[i].position = preload("res://scripts/gaya.gd").titik(a.get_meta("bola"), a.length * i / float(N - 1))
				continue
			if bola[i].visible:
				bola[i].position = Pemain.titik_lintas(n, a.length * i / float(N if a.loop_mode else N - 1), Vector3(-0.09, 0.5, 0.45))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/k-" + n + ".png")
	get_tree().quit()
