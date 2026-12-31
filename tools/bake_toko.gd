extends Node3D
## Gambar barang toko (toko.gd BARANG) dipotret dari benda 3D yang sama dengan yang dipakai di badan, lalu disusun jadi assets/toko/rak.png.
## Jalankan lagi sesudah menambah barang: xvfb-run godot --path . --rendering-driver opengl3 res://tools/bake_toko.tscn (GODOT di luar, KELUAR tidak perlu).
const Pemain = preload("res://scripts/player.gd")
const Toko = preload("res://scripts/toko.gd")
const Tas = preload("res://scripts/tas.gd")
const Barang = preload("res://scripts/layar/barang.gd")
const Rupa = preload("res://scripts/rupa.gd")
# jenis -> [permukaan yang digambar, letak kamera, yang dilihat, putaran badan]
const LETAK := {"baju": [["Jersey"], Vector3(0, 1.3, 5.2), Vector3(0, 1.2, 0), -18.0], "celana": [["Celana"], Vector3(0, 1.0, 5.2), Vector3(0, 0.85, 0), -20.0],
	"kaus": [["Kaos kaki"], Vector3(0, 0.6, 4.2), Vector3(0, 0.3, 0), -34.0], "sepatu": [["Sepatu"], Vector3(0, 0.75, 3.0), Vector3(0, 0.05, 0), -58.0],
	"topi": [["Bandana"], Vector3(0, 2.05, 4.0), Vector3(0, 1.75, 0), -32.0], "sarung": [["Sarung"], Vector3(0, 1.1, 3.6), Vector3(0, 0.95, 0), 62.0],
	"alat": [["Gelang", "Lutut", "Handuk"], Vector3(0, 1.2, 4.6), Vector3(0, 0.95, 0), -24.0], "tas": [[], Vector3(0, 1.6, 4.6), Vector3(0, 1.2, 0), 152.0]}
var _vp: SubViewport

func _ready() -> void:
	Settings.grafis = 3
	get_viewport().disable_3d = true
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(640, 640)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfe6f0")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for it in [[Vector3(-42, -30, 0), Color("fff6ea"), 1.15], [Vector3(-15, 125, 0), Color("bcdcff"), 0.6]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = it[0]
		l.light_color = it[1]
		l.light_energy = it[2]
		_vp.add_child(l)
	var cam := Camera3D.new()
	cam.fov = 26
	_vp.add_child(cam)
	cam.current = true
	var banyak := 0
	for j in Barang.DIPOTRET:
		banyak += Toko.BARANG[j].size()
	var rak := Image.create(Barang.KOLOM * Barang.PETAK, ceili(banyak / float(Barang.KOLOM)) * Barang.PETAK, false, Image.FORMAT_RGBA8)
	var ke := 0
	for j: String in Barang.DIPOTRET:
		for i in Toko.BARANG[j].size():
			var b: Array = Toko.BARANG[j][i]
			if int(b[1]) > 0 or j == "tas":
				var g: Image = await _potret(cam, j, i)
				rak.blit_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(ke % Barang.KOLOM, ke / Barang.KOLOM) * Barang.PETAK)
			ke += 1
	DirAccess.make_dir_recursive_absolute("res://assets/toko")
	rak.save_png("res://assets/toko/rak.png")
	print("UJI rak ", rak.get_size(), " barang ", ke)
	get_tree().quit()

func _potret(cam: Camera3D, j: String, i: int) -> Image:
	var b: Array = Toko.BARANG[j][i]
	var m := Pemain.MODEL.instantiate() as Node3D
	_vp.add_child(m)
	var kit := {"Jersey": Color.WHITE, "Aksen": Color.WHITE, "Celana": Color.WHITE, "Kaos kaki": Color.WHITE, "Tampil": {"kaki": 0}}
	match j:
		"baju":
			kit.merge({"Jersey": Color(b[2]), "Aksen": Color(b[3]), "Motif": b[6], "Kilap": 1 if b.size() > 7 else 0}, true)
		"celana":
			kit.merge({"Celana": Color(b[2]), "Aksen": Color(b[3]), "Hias celana": b[4]}, true)
		"kaus":
			kit.merge({"Kaos kaki": Color(b[2]), "Aksen": Color(b[3]), "Hias kaus": b[4]}, true)
		"sepatu":
			kit["Tampil"] = Toko._tampil_sepatu(i)
			kit["Aksen"] = Color("f4f4f4")
		"topi":
			kit["Tampil"]["topi"] = i
		"sarung":
			kit["Tampil"]["sarung"] = i + 1
		"alat":
			kit["Tampil"][b[2]] = 1
			kit["Jersey"] = Color("c8102e")
	Pemain.dandani(m, kit, 0)
	var ap := Pemain.pasang_gerakan(m)
	ap.play("g/diam")
	if j == "tas":
		Tas.pasang(m, i)
	await get_tree().process_frame
	ap.pause()
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	if j == "sarung":      # jari terbuka seperti saat model diam
		ap.stop()
		sk.reset_bone_poses()
	var kosong := StandardMaterial3D.new()
	kosong.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	kosong.albedo_color = Color(0, 0, 0, 0)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var induk := mi.get_parent()
		if induk is BoneAttachment3D:
			mi.visible = induk.name == {"tas": "Tas", "topi": "Penutup"}.get(j, "-")
			continue
		for k in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(k)
			if src == null or not src.resource_name in LETAK[j][0]:
				mi.set_surface_override_material(k, kosong)
	m.rotation_degrees.y = LETAK[j][3]
	cam.position = LETAK[j][1]
	cam.look_at(LETAK[j][2], Vector3.UP)
	if j == "sarung":
		m.rotation_degrees.y = 0.0
		var t: Vector3 = sk.get_bone_global_rest(sk.find_bone("hand_l")).origin
		var u: Vector3 = (t - sk.get_bone_global_rest(sk.find_bone("lowerarm_l")).origin).normalized()
		cam.position = t + u * 0.06 + (Vector3.UP * 0.85 + Vector3(0.35, 0, 0.35)).normalized() * 0.62
		cam.look_at(t + u * 0.06, u)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var g := _vp.get_texture().get_image()
	g.convert(Image.FORMAT_RGBA8)
	m.free()
	var r := g.get_used_rect()
	if r.size.x < 4:
		print("UJI KOSONG ", j, i)
		return Image.create(8, 8, false, Image.FORMAT_RGBA8)
	if j == "celana":      # pinggangnya biasa tertutup kaus, ujung kaus kaki tertutup sepatu
		r = Rect2i(r.position + Vector2i(0, int(r.size.y * 0.27)), Vector2i(r.size.x, int(r.size.y * 0.73)))
	elif j == "kaus":
		r.size.y = int(r.size.y * 0.86)
	var sisi := int(maxi(r.size.x, r.size.y) * 1.08)
	var o := Image.create(sisi, sisi, false, Image.FORMAT_RGBA8)
	o.blit_rect(g, r, (Vector2i(sisi, sisi) - r.size) / 2)
	o.resize(Barang.PETAK, Barang.PETAK, Image.INTERPOLATE_LANCZOS)
	return o
