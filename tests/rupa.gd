extends Node3D
## Foto studio pemain dari dekat, untuk menilai wajah, kulit, rambut, dan kain. Cepat: tanpa lapangan.
## KELUAR=berkas.png MODE=badan|wajah|ekspresi JUMLAH=5 godot --path . res://tests/rupa.tscn
const Pemain = preload("res://scripts/player.gd")
const Rupa = preload("res://scripts/rupa.gd")
func _ready() -> void:
	var mode := OS.get_environment("MODE")
	var n := maxi(1, int(OS.get_environment("JUMLAH")))
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6d7a80")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9c6d6")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	add_child(we)
	for l in [[Vector3(-38, -42, 0), 2.1, Color("ffd9b0"), true], [Vector3(-20, 150, 0), 0.7, Color("a9c4ff"), false]]:
		var s := DirectionalLight3D.new()
		s.rotation_degrees = l[0]
		s.light_energy = l[1]
		s.light_color = l[2]
		s.shadow_enabled = l[3]
		s.directional_shadow_max_distance = 12
		add_child(s)
	var eks: Array = Rupa.EKSPRESI.keys()
	var jarak := 0.95 if mode == "badan" else 0.32
	for i in n:
		var m: Node3D = Pemain.MODEL.instantiate()
		add_child(m)
		m.position.x = (i - (n - 1) * 0.5) * jarak
		Pemain.dandani(m, {} if i % 2 == 0 else {"Jersey": Color("1d4fb8"), "Aksen": Color("ffffff"), "Motif": i % 5, "Celana": Color("16233f")}, 1 if mode == "ekspresi" else i)
		m.rotation_degrees.y = [15.0, -25.0, 170.0, 35.0, -8.0, 90.0, 10.0][i % 7] if mode == "badan" else [12.0, -28.0, 5.0, 30.0, -10.0, 60.0, 0.0][i % 7]
		if mode == "ekspresi":
			m.rotation_degrees.y = 14
			m.get_node("Rupa").ekspresi = eks[i % eks.size()]
		m.get_node("Rupa")._kedip_t = 9.0
		var ap := Pemain.pasang_gerakan(m)
		ap.play("g/" + (["diam", "lari", "diam", "tembak", "siaga"][i % 5] if mode == "badan" else "diam"))
		ap.seek(0.2 + 0.13 * i, true)
		ap.pause()
	var c := Camera3D.new()
	add_child(c)
	c.fov = 24
	var lebar := jarak * n
	var asp := get_viewport().get_visible_rect().size.aspect()
	var tinggi := maxf(lebar / asp, 2.05 if mode == "badan" else 0.36)
	c.position = Vector3(0, 0.95 if mode == "badan" else 1.69, tinggi / 2.0 / tan(deg_to_rad(12.0)) + 0.1)
	c.make_current()
	# digambar perangkat lunak: cukup beberapa bingkai, sisanya tanpa 3D
	get_viewport().disable_3d = true
	for i in 30:
		await get_tree().process_frame
	get_viewport().disable_3d = false
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("KELUAR"))
	get_tree().quit()
