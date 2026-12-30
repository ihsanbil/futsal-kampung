extends Node3D
## Memotret penonton dari model pemain ke assets/penonton/ (warna.png dan topeng.png): 16 orang x 8 sikap.
## Baris: 0 duduk, 1 duduk condong, 2 berdiri, 3-4 tepuk tangan, 5-6 bersorak, 7 merekam atau bersedekap. Topeng merah = baju yang boleh diwarnai.
## Pakaiannya pakaian warga: celana panjang, rok, lengan panjang, kerudung; semuanya dibuat di sini dari bentuk badan pemain.
## Jalankan: KELUAR=folder xvfb-run godot --path . --rendering-method mobile res://tools/foto_warga.tscn
const Pemain = preload("res://scripts/player.gd")
const Warga = preload("res://scripts/warga.gd")
const ORANG := 16
const SIKAP := 8
const SEL := Vector2i(192, 384)
const LEBAR := 1.15
const BAJU := Color("c6c6c6")      # diwarnai lagi di penonton.gdshader

func _putar(sk: Skeleton3D, n: String, b: Basis) -> void:
	var i := sk.find_bone(n)
	var g := sk.get_bone_global_pose(i)
	g.basis = b * g.basis
	sk.set_bone_global_pose(i, g)

func _miring(sk: Skeleton3D, n: String, sudut: float) -> void:
	_putar(sk, n, Basis(Vector3.RIGHT, deg_to_rad(sudut)))

## Lengan menjangkau titik: siku menekuk ke arah kutub.
func _tangan(sk: Skeleton3D, s: String, ke: Vector3, kutub: Vector3) -> void:
	var a := sk.find_bone("upperarm" + s)
	var b := sk.find_bone("lowerarm" + s)
	var c := sk.find_bone("hand" + s)
	var pa := sk.get_bone_global_pose(a).origin
	var l1 := pa.distance_to(sk.get_bone_global_pose(b).origin)
	var l2 := sk.get_bone_global_pose(b).origin.distance_to(sk.get_bone_global_pose(c).origin)
	var d := ke - pa
	var j := clampf(d.length(), 0.08, (l1 + l2) * 0.995)
	d = d.normalized()
	ke = pa + d * j
	var x := (l1 * l1 - l2 * l2 + j * j) / (2.0 * j)
	var tegak := (kutub - d * kutub.dot(d)).normalized()
	var siku := pa + d * x + tegak * sqrt(maxf(l1 * l1 - x * x, 0.0))
	for it in [[a, b, siku], [b, c, ke]]:
		var g := sk.get_bone_global_pose(it[0])
		var dari := (sk.get_bone_global_pose(it[1]).origin - g.origin).normalized()
		g.basis = Basis(Quaternion(dari, ((it[2] as Vector3) - g.origin).normalized())) * g.basis
		sk.set_bone_global_pose(it[0], g)

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SEL.x * ORANG, SEL.y)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8d2e4")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for it in [[Vector3(-50, 28, 0), 1.2, true], [Vector3(-12, -35, 0), 0.55, false]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = it[0]
		sun.light_energy = it[1]
		sun.shadow_enabled = it[2]
		sun.shadow_blur = 2.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 26
		vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = LEBAR * 2.0
	cam.fov = 8.0      # tidak dipakai kamera sejajar, tapi rupa.gd membacanya: pemain tetap versi dekat
	vp.add_child(cam)
	cam.position = Vector3(0, 1.08, 0) + Vector3(0, sin(0.16), cos(0.16)) * 12.0
	cam.look_at(Vector3(0, 1.08, 0))
	var warna := Image.create(vp.size.x, SEL.y * SIKAP, false, Image.FORMAT_RGBA8)
	var topeng := Image.create(vp.size.x, SEL.y * SIKAP, false, Image.FORMAT_RGBA8)
	var merah := StandardMaterial3D.new()
	merah.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	merah.albedo_color = Color.RED
	var hitam := merah.duplicate()
	hitam.albedo_color = Color.BLACK
	var pilihan := OS.get_environment("BARIS")      # BARIS=0,3 hanya mencoba baris itu
	for baris in SIKAP:
		if pilihan != "" and not str(baris) in pilihan.split(","):
			continue
		var semua := []
		for i in ORANG:
			var m: Node3D = Pemain.MODEL.instantiate()
			vp.add_child(m)
			m.position.x = (i - (ORANG - 1) * 0.5) * LEBAR
			m.rotation_degrees.y = [-14, 8, 20, -5, 12, -20, 3][(i + (baris if baris < 3 else 3)) % 7]
			_pakaian(m, i)
			_sikap(m, i, baris)
			semua.append(m)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		warna.blit_rect(vp.get_texture().get_image(), Rect2i(Vector2i.ZERO, vp.size), Vector2i(0, SEL.y * baris))
		for m in semua:
			var ikut: Array = ["Jersey"] + _orang(semua.find(m)).get("ikut", []) if semua.find(m) != 14 else []      # seragam SD tetap putih merah
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				if mi.has_meta("warga"):
					if mi.get_meta("warga") == "tudung":
						mi.material_override.set_shader_parameter("topeng", 2 if "tudung" in ikut else 1)
					else:
						mi.material_override = merah if mi.get_meta("warga") == "baju" else hitam
					continue
				for k in mi.mesh.get_surface_count():
					var src := mi.mesh.surface_get_material(k)
					mi.set_surface_override_material(k, _bertopeng(mi.get_active_material(k), src != null and src.resource_name in ikut, merah, hitam))
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		topeng.blit_rect(vp.get_texture().get_image(), Rect2i(Vector2i.ZERO, vp.size), Vector2i(0, SEL.y * baris))
		for m in semua:
			m.free()
	topeng.resize(topeng.get_width() / 2, topeng.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	warna.save_png(OS.get_environment("KELUAR") + "/warna.png")
	topeng.save_png(OS.get_environment("KELUAR") + "/topeng.png")
	get_tree().quit()

## Bahan aslinya tetap dipakai supaya kain yang terdorong paha sama letaknya di kedua gambar; hanya warnanya diganti.
func _bertopeng(mat: Material, ya: bool, merah: Material, hitam: Material) -> Material:
	if not mat is ShaderMaterial or not mat.shader.code.contains("dorong_paha"):
		return merah if ya else hitam
	var b: ShaderMaterial = mat.duplicate()
	b.shader = Shader.new()
	b.shader.code = mat.shader.code.replace("ALBEDO = balik(ALBEDO);", "ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = vec3(%s, 0.0, 0.0);" % ("1.0" if ya else "0.0"))
	return b

func _sikap(m: Node3D, i: int, baris: int) -> void:
	var ap := Pemain.pasang_gerakan(m)
	ap.play("g/diam")
	ap.seek(0.12 * i, true)
	ap.pause()
	m.get_node("Rupa").ekspresi = ["fokus", "biasa", "ramah", "senang", "senang", "teriak", "teriak", "ramah"][baris]
	m.get_node("Rupa")._kedip_t = 99.0
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var g1 := 0.03 * sin(i * 2.7)      # tidak ada dua orang yang persis sama
	var g2 := 0.03 * sin(i * 4.1 + 1.0)
	if baris < 2:
		var pel := sk.find_bone("pelvis")
		var g := sk.get_bone_global_pose(pel)
		g.origin.y -= 0.40
		sk.set_bone_global_pose(pel, g)
		for s in ["_l", "_r"]:
			_putar(sk, "thigh" + s, Basis(Vector3.UP, (0.16 if s == "_l" else -0.16) * (0.0 if i % 3 == 0 else 1.0)) * Basis(Vector3.RIGHT, deg_to_rad(-80.0)))
			_miring(sk, "calf" + s, 84.0 + 60.0 * g1)
		_miring(sk, "spine_01", 6.0 if baris == 0 else 24.0)
		_miring(sk, "neck_01", 0.0 if baris == 0 else -16.0)
	var ky := 0.0
	match baris:
		0:
			for s in [["_l", 1.0], ["_r", -1.0]]:
				_tangan(sk, s[0], Vector3(s[1] * (0.13 + g1), 0.68 + absf(g2), 0.27 + g2), Vector3(s[1], -0.3, -0.6))
		1:
			for s in [["_l", 1.0], ["_r", -1.0]]:
				_tangan(sk, s[0], Vector3(s[1] * 0.045, 0.74 + g2 + s[1] * 0.012, 0.47), Vector3(s[1], -0.7, 0.0))
		3, 4:
			var buka := 0.17 + g1 if baris == 3 else 0.035
			for s in [["_l", 1.0], ["_r", -1.0]]:
				_tangan(sk, s[0], Vector3(s[1] * buka, 1.24 + g2 * 2.0 + s[1] * 0.02, 0.30), Vector3(s[1] * 0.8, -1.0, -0.1))
		5, 6:
			_miring(sk, "neck_01", -8.0)
			for s in [["_l", 1.0], ["_r", -1.0]]:
				if i % 4 == 1 and s[1] > 0.0:      # satu tangan mengepal, yang lain di pinggang
					_tangan(sk, s[0], Vector3(0.2, 1.05, 0.08), Vector3(1.0, 0.0, -0.4))
				elif baris == 5:
					_tangan(sk, s[0], Vector3(s[1] * (0.36 + g1), 1.95 + g2, 0.06), Vector3(s[1], 0.2, -0.2))
				else:
					_tangan(sk, s[0], Vector3(s[1] * (0.27 + g1), 1.76 + g2, 0.16), Vector3(s[1], -0.2, 0.1))
		7:
			if i % 3 == 1:
				for s in [["_l", 1.0], ["_r", -1.0]]:
					_tangan(sk, s[0], Vector3(s[1] * 0.075, 1.52 + g2, 0.34), Vector3(s[1] * 0.5, -1.0, 0.0))
				_barang(m, Vector3(0.155, 0.078, 0.01), Vector3(0, 1.56 + g2, 0.385), Color("17181c"))
			else:
				_tangan(sk, "_l", Vector3(-0.13, 1.16, 0.22), Vector3(0.8, -1.0, 0.1))
				_tangan(sk, "_r", Vector3(0.13, 1.19, 0.25), Vector3(-0.8, -1.0, 0.1))
	m.position.y += ky
	if baris < 2 and m.scale.x < 0.9:      # anak duduk di kursi yang sama tingginya, kakinya menggantung
		m.position.y += 0.52 * (1.0 - m.scale.x)

func _barang(m: Node3D, besar: Vector3, di: Vector3, w: Color) -> void:
	var t := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = besar
	t.mesh = b
	t.position = di
	t.set_meta("warga", "barang")
	t.material_override = Warga.kain_polos(w)
	m.add_child(t)

## Enam belas orang: 13 dewasa lalu 3 anak (field.gd memilih anak lewat nomornya, jangan ditukar).
static func _orang(i: int) -> Dictionary:
	var o: Dictionary = [{"tudung": true, "kerudung": Color("8e8e8e"), "celana": Color("26272c"), "ikut": ["tudung"]}, {"badan": 1}, {"lengan": true, "badan": 0}, {"tudung": true, "rok": true, "kerudung": Color("e2d6c0"), "celana": Color("3b332d")}, {"badan": 2}, {}, {"tudung": true, "kerudung": Color("e4e4e4"), "celana": Color("2c3446"), "ikut": ["tudung"]}, {"tua": true, "lengan": true, "rambut": 1},
		{"badan": 2, "rambut": 6}, {"tudung": true, "rok": true, "tua": true, "kerudung": Color("a2a2a2"), "celana": Color("7c7c7c"), "ikut": ["tudung", "Celana"]}, {"rambut": 5}, {"wanita": true, "badan": 2, "rambut": 8}, {"tudung": true, "rok": true, "kerudung": Color("747474"), "celana": Color("9a9a9a"), "ikut": ["tudung", "Celana"]},
		{"anak": true, "pendek": true, "celana": Color("2b3a5c"), "rambut": 1, "benih": 4, "tinggi": 0.71},
		{"anak": true, "pendek": true, "baju": Color("e9e7e1"), "celana": Warga.MERAH_SD, "rambut": 3, "benih": 8, "tinggi": 0.76},
		{"anak": true, "wanita": true, "rok": true, "celana": Color("7a2f45"), "rambut": 8, "benih": 12, "tinggi": 0.73}][i]
	return o.merged({"baju": BAJU, "celana": Warga.CELANA[i % 6], "sepatu": Warga.SEPATU[i % 3], "kerudung": Warga.SETELAN[i % 6][0], "benih": i * 3 + 1})

func _pakaian(m: Node3D, i: int) -> void:
	Warga.dandani(m, _orang(i))
