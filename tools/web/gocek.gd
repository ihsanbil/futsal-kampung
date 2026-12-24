extends Node
## Memotret 29 gocekan untuk web, 30 gambar per detik, latar tembus. Lanjutkan dengan tools/web/gocek.py.
## Jalankan tiga sekaligus (BAGIAN 0, 1, 2): BAGIAN=0 KE=/map/kosong xvfb-run godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 64x36 res://tools/web/gocek.tscn
const Pemain = preload("res://scripts/player.gd")
const Gaya = preload("res://scripts/gaya.gd")
const Bola = preload("res://scripts/ball.gd")
const LEBAR := 2.3
func klip(c): return {"elastico": "elastico_ki", "putar": "putar_ki", "tarik": "tarik", "pelangi": "pelangi"}.get(c, c + "_ki")
func _ready():
	var bagian := int(OS.get_environment("BAGIAN"))
	var KE := OS.get_environment("KE")
	var sv := SubViewport.new()
	sv.size = Vector2i(800, 860)
	sv.msaa_3d = Viewport.MSAA_4X
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	add_child(sv)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.92, 0.93, 1.0)
	e.ambient_light_energy = 0.34
	we.environment = e
	sv.add_child(we)
	# matahari sore dari kanan depan, pantulan langit dari kiri
	for x in [[Vector3(-42, 48, 0), Color(1.0, 0.94, 0.84), 1.0], [Vector3(-18, -60, 0), Color(0.8, 0.88, 1.0), 0.24], [Vector3(-24, 170, 0), Color(1.0, 0.9, 0.75), 0.42]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = x[0]
		l.light_color = x[1]
		l.light_energy = x[2]
		l.shadow_enabled = x[2] > 0.9
		sv.add_child(l)
	var cam := Camera3D.new()
	cam.fov = 16.2
	cam.position = Vector3(-2.6, 2.35, 8.2)
	sv.add_child(cam)
	cam.look_at(Vector3(0.0, 1.08, 0.1))
	cam.current = true
	var w := {"Jersey": Color("c8102e"), "Celana": Color("f4f4f4"), "Kaos kaki": Color("c8102e"), "Aksen": Color("f2b705"), "Motif": 2, "Nomor": 27, "Nama": "BILHAQ", "Tampil": {"sepatu": 1, "sepatu2": 1, "kulit": 2, "rambut": 1}, "Logo": {}, "Teks": "FUTSAL 27"}
	var m := Pemain.MODEL.instantiate() as Node3D
	sv.add_child(m)
	Pemain.dandani(m, w, 5)
	var ap = Pemain.pasang_gerakan(m)
	var bola := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.105; s.height = 0.21; s.radial_segments = 48; s.rings = 24
	bola.mesh = s
	bola.material_override = Bola.bahan(0)
	sv.add_child(bola)
	var n := -1
	for id in Gaya.DAFTAR:
		n += 1
		if n % 3 != bagian or (OS.get_environment("SATU") != "" and OS.get_environment("SATU") != id): continue
		var a: Animation = Pemain.GERAKAN.get_animation(klip(id))
		var lama := maxf(a.length, 1.3 if id == "pelangi" else 0.0)
		var byk := int(ceil(lama * 30.0)) + 1
		var putar_bola := Basis()
		var lalu := Vector3.ZERO
		for i in byk:
			var t := lama * i / float(byk - 1)
			ap.play("g/" + klip(id))
			ap.seek(minf(t, a.length - 0.001), true)
			ap.pause()
			var q := Vector3.ZERO
			if id == "pelangi": q = Pemain.titik_lintas("pelangi", t)
			else: q = Gaya.titik(a.get_meta("bola") if a.has_meta("bola") else Gaya.DAFTAR[id]["bola"], t)
			var p: float = (1.0 if id == "putar" else float(Gaya.DAFTAR[id].get("putar", 0.0))) * TAU * smoothstep(0.0, 1.0, t / a.length)
			m.rotation.y = -p
			q = q.rotated(Vector3.UP, -p)
			var d := q - lalu
			if i > 0 and d.length() > 0.001:
				var sumbu := Vector3(d.z, 0, -d.x)
				if sumbu.length() > 0.0005:
					putar_bola = Basis(sumbu.normalized(), minf(sumbu.length() / 0.105, 1.2)) * putar_bola
			lalu = q
			bola.transform = Transform3D(putar_bola, q)
			for k in 1:
				await RenderingServer.frame_post_draw
			var g := sv.get_texture().get_image()
			g.convert(Image.FORMAT_RGBA8)
			g.save_png("%s/%s-%02d.png" % [KE, id, i])
	print("SELESAI")
	get_tree().quit()
