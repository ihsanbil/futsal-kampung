extends Node3D
## Gambar kecil untuk kartu menu, dipotret dari benda 3D: piala, kerucut, seragam, dan dua pemain siluet.
const Pemain = preload("res://scripts/player.gd")
const Piala = preload("res://scripts/piala.gd")
const Bola = preload("res://scripts/ball.gd")
var _vp: SubViewport
func _ready() -> void:
	get_viewport().disable_3d = true
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9c0dc")
	env.ambient_light_energy = 0.7
	Piala.langit(env)
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for it in [[Vector3(-35, -35, 0), Color("fff2e2"), 1.1], [Vector3(-20, 130, 0), Color("38c8ff"), 0.9], [Vector3(-20, -130, 0), Color("ff8a4a"), 0.8]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = it[0]
		l.light_color = it[1]
		l.light_energy = it[2]
		_vp.add_child(l)
	var cam := Camera3D.new()
	cam.fov = 20
	_vp.add_child(cam)
	cam.current = true
	# piala
	for j in 5:
		var p := Piala.buat(j)
		p.rotation_degrees.y = -18
		_vp.add_child(p)
		await _foto(cam, Vector3(0, 0.9, 3.0), Vector3(0, 0.485, 0), Vector2i(320, 320), "piala%d" % j)
		p.free()
	# kerucut latihan
	var k := Node3D.new()
	_vp.add_child(k)
	var alas := MeshInstance3D.new()
	var kotak := BoxMesh.new()
	kotak.size = Vector3(0.62, 0.05, 0.62)
	alas.mesh = kotak
	alas.position.y = 0.025
	alas.material_override = Piala.bahan(Color("e85a1c"), 0.0, 0.5)
	k.add_child(alas)
	for i in 5:
		var c := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.height = 0.17
		cy.bottom_radius = lerpf(0.22, 0.05, i / 5.0)
		cy.top_radius = lerpf(0.22, 0.05, (i + 1) / 5.0)
		c.mesh = cy
		c.position.y = 0.05 + 0.17 * (i + 0.5)
		c.material_override = Piala.bahan(Color("f4f4f4") if i % 2 == 1 else Color("ff6a2b"), 0.0, 0.45)
		k.add_child(c)
	k.rotation_degrees.y = 28
	await _foto(cam, Vector3(0, 1.3, 3.0), Vector3(0, 0.44, 0), Vector2i(320, 320), "kerucut")
	k.free()
	# seragam: badan pemain tanpa kulit, wajah, dan rambut
	var m := Pemain.MODEL.instantiate() as Node3D
	_vp.add_child(m)
	Pemain.dandani(m, {"Jersey": Color("2fa8e0"), "Aksen": Color("14305c"), "Celana": Color("14305c"), "Kaos kaki": Color("2fa8e0"), "Motif": 2}, 0)
	Pemain.pasang_gerakan(m).play("g/diam")
	await get_tree().process_frame
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var nm: String = mi.mesh.surface_get_material(i).resource_name if mi.mesh.surface_get_material(i) != null else ""
			if nm != "Jersey":
				var kosong := StandardMaterial3D.new()
				kosong.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				kosong.albedo_color = Color(0, 0, 0, 0)
				mi.set_surface_override_material(i, kosong)
	m.rotation_degrees.y = -16
	await _foto(cam, Vector3(0, 1.25, 2.35), Vector3(0, 1.2, 0), Vector2i(320, 320), "seragam")
	m.free()
	# siluet pemain berlari, putih polos supaya bisa diwarnai di menu
	var putih := StandardMaterial3D.new()
	putih.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	putih.albedo_color = Color.WHITE
	for it in [["g/sprint", 0.14], ["g/lari", 0.52]]:
		var o := Pemain.MODEL.instantiate() as Node3D
		_vp.add_child(o)
		Pemain.dandani(o, {"Jersey": Color.WHITE}, 1)
		var ap := Pemain.pasang_gerakan(o)
		ap.play(it[0])
		ap.seek(it[1], true)
		ap.pause()
		for mi in o.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, putih)
			mi.material_override = putih
		o.rotation_degrees.y = 82
		var b := Bola.bentuk()
		b.position = Vector3(0.62, Bola.R, 0.0)
		b.material_override = putih
		_vp.add_child(b)
		await _foto(cam, Vector3(0.1, 0.92, 5.6), Vector3(0.1, 0.90, 0), Vector2i(400, 400), "lari%s" % it[0].substr(2, 1))
		o.free()
		b.free()
	get_tree().quit()

func _foto(cam: Camera3D, dari: Vector3, ke: Vector3, ukuran: Vector2i, nama: String) -> void:
	_vp.size = ukuran
	cam.position = dari
	cam.look_at(ke, Vector3.UP)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_vp.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("KELUAR"), nama])
