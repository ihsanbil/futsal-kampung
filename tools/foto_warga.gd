extends Node3D
## Memotret penonton dari model pemain ke assets/penonton/ (warna.png dan topeng.png): 16 orang x 8 sikap.
## Baris: 0 duduk, 1 duduk condong, 2 berdiri, 3-4 tepuk tangan, 5-6 bersorak, 7 merekam atau bersedekap. Topeng merah = baju yang boleh diwarnai.
## Pakaiannya pakaian warga: celana panjang, rok, lengan panjang, kerudung; semuanya dibuat di sini dari bentuk badan pemain.
## Jalankan: KELUAR=folder xvfb-run godot --path . --rendering-method mobile res://tools/foto_warga.tscn
const Pemain = preload("res://scripts/player.gd")
const Rupa = preload("res://scripts/rupa.gd")
const ORANG := 16
const SIKAP := 8
const SEL := Vector2i(192, 384)
const LEBAR := 1.15
const CELANA := [Color("23262d"), Color("33456a"), Color("5a5142"), Color("1c1c20"), Color("5d6168"), Color("3a4a5e")]
const KERUDUNG := [Color("1c1c22"), Color("cdbb9d"), Color("2a3558"), Color("74303c"), Color("c29a94"), Color("e6e1d6")]
const BAJU := Color("c6c6c6")      # diwarnai lagi di penonton.gdshader
const SEPATU := [Color("2a2624"), Color("d8d5cd"), Color("4a3a2c")]
const TUDUNG := """shader_type spatial;
render_mode cull_disabled;
uniform vec3 warna : source_color;
uniform bool topeng = false;
varying vec3 p;
void vertex() { p = UV2.x > 0.0 ? vec3(UV, 1.0) : vec3(0.0); }
void fragment() {
	vec2 q = (p.xy - vec2(0.0, 1.655)) / vec2(0.064, 0.092);
	if (p.z > 0.5 && dot(q, q) < 1.0) discard;
	ALBEDO = topeng ? vec3(0.0) : warna * (FRONT_FACING ? 1.0 : 0.35); ROUGHNESS = 0.92;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}"""

var _sh := Shader.new()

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
	_sh.code = TUDUNG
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
	for it in [[Vector3(-50, 28, 0), 1.2, true], [Vector3(-20, -60, 0), 0.3, false]]:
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
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				if mi.has_meta("warga"):
					if mi.get_meta("warga") == "tudung":
						mi.material_override.set_shader_parameter("topeng", true)
					else:
						mi.material_override = merah if mi.get_meta("warga") == "baju" else hitam
					continue
				for k in mi.mesh.get_surface_count():
					var src := mi.mesh.surface_get_material(k)
					if mi.get_surface_override_material(k).has_meta("kosong"):
						continue
					mi.set_surface_override_material(k, merah if src != null and src.resource_name == "Jersey" else hitam)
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
				_kotak(m, Vector3(0.155, 0.078, 0.01), Vector3(0, 1.56 + g2, 0.385), Color("17181c"))
			else:
				_tangan(sk, "_l", Vector3(-0.13, 1.16, 0.22), Vector3(0.8, -1.0, 0.1))
				_tangan(sk, "_r", Vector3(0.13, 1.19, 0.25), Vector3(-0.8, -1.0, 0.1))
	m.position.y += ky

func _kotak(m: Node3D, besar: Vector3, di: Vector3, w: Color) -> void:
	var t := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = besar
	t.mesh = b
	t.position = di
	t.set_meta("warga", "barang")
	t.material_override = _cat(w)
	m.add_child(t)

func _cat(w: Color) -> StandardMaterial3D:
	var c := StandardMaterial3D.new()
	c.albedo_color = w
	c.roughness = 0.9
	c.cull_mode = BaseMaterial3D.CULL_DISABLED
	return c

## Tiga dari delapan perempuan berkerudung; sisanya laki-laki atau anak muda bercelana panjang, sebagian bertopi.
func _pakaian(m: Node3D, i: int) -> void:
	var tudung := i % 3 == 0
	var cl: Color = CELANA[i % CELANA.size()]
	Pemain.dandani(m, {"Jersey": BAJU, "Aksen": BAJU.darkened(0.06), "Celana": cl, "Kaos kaki": cl, "Motif": 0,
		"Tampil": {"badan": [0, 1, 0, 2, 0][i % 5] if not tudung else 2, "jambang": 0 if tudung else -1}}, i * 3 + 1)
	var badan := m.find_child("Badan", true, false) as MeshInstance3D
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count():
			var n: String = mi.mesh.surface_get_material(k).resource_name if mi.mesh.surface_get_material(k) != null else ""
			if n == "Sepatu":
				mi.set_surface_override_material(k, _cat(SEPATU[i % 3]))
			elif n == "Celana":      # celana pendeknya jadi pinggang celana panjang
				var kosong := StandardMaterial3D.new()
				kosong.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				kosong.albedo_color = Color(0, 0, 0, 0)
				kosong.set_meta("kosong", true)
				mi.set_surface_override_material(k, kosong)
				_pakai(badan, _longgar(mi.mesh, k, func(_v: Vector3) -> bool: return true, 0.006, 0.014), _cat(cl), "bawah")
	var rok := i % 6 == 3
	if rok:
		_pakai(badan, _rok(), _cat(cl), "bawah")
	else:
		for k in badan.mesh.get_surface_count():
			if badan.mesh.surface_get_material(k).resource_name == "Kulit":
				_pakai(badan, _longgar(badan.mesh, k, func(v: Vector3) -> bool: return v.y < 0.98 and absf(v.x) < 0.24, 0.02, 0.0), _cat(cl), "bawah")
		var kaus := m.find_child("Kaus", true, false) as MeshInstance3D
		_pakai(badan, _longgar(kaus.mesh, 0, func(_v: Vector3) -> bool: return true, 0.016, 0.004), _cat(cl), "bawah")
	if tudung or i % 5 == 2:
		_pakai(badan, Rupa._alat["Lengan_ramping" if tudung else "Lengan"], Rupa.kain(BAJU, BAJU, 3, 0), "baju")
	if tudung:
		var mat := ShaderMaterial.new()
		mat.shader = _sh
		mat.set_shader_parameter("warna", KERUDUNG[(i / 3) % KERUDUNG.size()])
		for c in m.find_children("Rambut", "BoneAttachment3D", true, false)[0].get_children():
			c.free()
		_pakai(badan, _kerudung(), mat, "tudung")

func _pakai(badan: MeshInstance3D, me: Mesh, mat: Material, jenis: String) -> void:
	var t := MeshInstance3D.new()
	t.mesh = me
	t.skin = badan.skin
	t.skeleton = badan.skeleton
	t.material_override = mat
	t.set_meta("warga", jenis)
	badan.get_parent().add_child(t)

## Potongan badan yang dilonggarkan: celana panjang dari kaki. bawah: tambahan longgar di ujungnya.
var _jadi := {}
func _longgar(me: Mesh, k: int, pilih: Callable, tebal: float, bawah: float) -> ArrayMesh:
	var kunci := "%d %d" % [me.get_instance_id(), k]
	if not _jadi.has(kunci):
		_jadi[kunci] = _pipa(me, k, pilih, tebal, bawah)
	return _jadi[kunci]

func _pipa(me: Mesh, k: int, pilih: Callable, tebal: float, bawah: float) -> ArrayMesh:
	var a := me.surface_get_arrays(k)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var baru := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if pilih.call(v[ix[t]]) and pilih.call(v[ix[t + 1]]) and pilih.call(v[ix[t + 2]]):
			baru.append_array([ix[t], ix[t + 1], ix[t + 2]])
	# sumbu tiap kaki di tiap ketinggian, supaya pipanya lurus dan tidak mengikuti lutut dan betis
	var sumbu := {}
	for i in v.size():
		if pilih.call(v[i]):
			var kk := Vector2i(1 if v[i].x > 0.0 else -1, roundi(v[i].y * 12.0))
			sumbu[kk] = sumbu.get(kk, Vector3.ZERO) + Vector3(v[i].x, v[i].z, 1.0)
	for i in v.size():
		var y := v[i].y
		v[i] += n[i] * tebal
		var t := smoothstep(0.86, 0.74, y)
		if t <= 0.0:
			continue
		var sisi := 1 if v[i].x > 0.0 else -1
		var a0: Vector3 = sumbu.get(Vector2i(sisi, floori(y * 12.0)), Vector3.ZERO)
		var a1: Vector3 = sumbu.get(Vector2i(sisi, floori(y * 12.0) + 1), Vector3.ZERO)
		if a0.z == 0.0:
			a0 = a1
		if a1.z == 0.0:
			a1 = a0
		var s := Vector2(a0.x / a0.z, a0.y / a0.z).lerp(Vector2(a1.x / a1.z, a1.y / a1.z), fposmod(y * 12.0, 1.0))
		var r := Vector2(v[i].x, v[i].z) - s
		var arah := r.normalized()
		var lebar := lerpf(0.083, 0.094, smoothstep(0.1, 0.75, y)) + 0.0025 * sin(y * 38.0 + arah.x * 4.0 + arah.y * 2.0) + bawah
		v[i] = v[i].lerp(Vector3(s.x + arah.x * lebar, y, s.y + arah.y * lebar), t)
		n[i] = n[i].lerp(Vector3(arah.x, 0.12 * cos(y * 38.0 + arah.x * 4.0 + arah.y * 2.0), arah.y), t).normalized()
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = v
	b[Mesh.ARRAY_NORMAL] = n
	b[Mesh.ARRAY_BONES] = a[Mesh.ARRAY_BONES]
	b[Mesh.ARRAY_WEIGHTS] = a[Mesh.ARRAY_WEIGHTS]
	b[Mesh.ARRAY_INDEX] = baru
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	return out

## Kain melingkar badan dari cincin [tinggi, setengah lebar, setengah tebal, geser z]; tulang(titik) memberi {nama: bobot}.
func _lingkar(cincin: Array, lipat: float, tulang: Callable) -> ArrayMesh:
	const N := 72
	var badan: MeshInstance3D = _contoh()
	var nomor := {}
	for b in badan.skin.get_bind_count():
		nomor[String(badan.skin.get_bind_name(b))] = b
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var ix := PackedInt32Array()
	for j in cincin.size():
		var c: Array = cincin[j]
		for q in N:
			var a := TAU * q / N
			var r: float = 1.0 + lipat * float(j) / cincin.size() * (0.6 * sin(a * 9.0 + 0.7) + 0.4 * sin(a * 14.0 + j * 0.12))
			var p := Vector3(sin(a) * c[1] * r, c[0] + c[4] * cos(a), cos(a) * c[2] * r + c[3])
			v.append(p)
			uv.append(Vector2(p.x, p.y))
			uv2.append(Vector2(1.0 if p.z > 0.02 else 0.0, 0))
			var isi: Dictionary = tulang.call(p)
			var nama := isi.keys()
			for k in 4:
				bo.append(nomor[nama[k]] if k < nama.size() else 0)
				we.append(isi[nama[k]] if k < nama.size() else 0.0)
			if j > 0:
				var q2 := (q + 1) % N
				ix.append_array([(j - 1) * N + q, (j - 1) * N + q2, j * N + q, (j - 1) * N + q2, j * N + q2, j * N + q])
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in range(0, ix.size(), 3):
		var f := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]])
		for k in 3:
			n[ix[t + k]] += f
	for k in n.size():
		n[k] = n[k].normalized()
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = v
	a2[Mesh.ARRAY_NORMAL] = n
	a2[Mesh.ARRAY_TEX_UV] = uv
	a2[Mesh.ARRAY_TEX_UV2] = uv2
	a2[Mesh.ARRAY_BONES] = bo
	a2[Mesh.ARRAY_WEIGHTS] = we
	a2[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return out

var _asal: Node3D
func _contoh() -> MeshInstance3D:
	if _asal == null:
		_asal = Pemain.MODEL.instantiate()
	return _asal.find_child("Badan", true, false)

func _halus(titik: Array, tiap: int) -> Array:
	var out := []
	for c: Array in titik:
		if c.size() < 5:
			c.append(0.0)
	for i in titik.size() - 1:
		for k in tiap:
			var t := float(k) / tiap
			var b := []
			for q in 5:
				b.append(cubic_interpolate(titik[i][q], titik[i + 1][q], titik[maxi(i - 1, 0)][q], titik[mini(i + 2, titik.size() - 1)][q], t))
			out.append(b)
	out.append(titik[-1])
	return out

func _kerudung() -> ArrayMesh:
	return _lingkar(_halus([[1.785, 0.004, 0.004, 0.005], [1.772, 0.05, 0.062, 0.005], [1.735, 0.082, 0.108, 0.006], [1.69, 0.1, 0.13, 0.008], [1.64, 0.1, 0.13, 0.008],
		[1.58, 0.092, 0.12, 0.006], [1.53, 0.096, 0.112, 0.002], [1.49, 0.135, 0.118, 0.0], [1.455, 0.19, 0.13, 0.0], [1.41, 0.222, 0.15, 0.002, -0.02], [1.35, 0.235, 0.168, 0.004, -0.05], [1.29, 0.24, 0.178, 0.004, -0.09]], 5), 0.03,
		func(p: Vector3) -> Dictionary:
			var t := smoothstep(1.47, 1.57, p.y)
			return {"Head": t, "spine_03": 1.0 - t})

func _rok() -> ArrayMesh:
	return _lingkar(_halus([[1.03, 0.16, 0.125, 0.0], [0.93, 0.205, 0.155, 0.0], [0.8, 0.225, 0.17, 0.0], [0.62, 0.235, 0.175, 0.0], [0.45, 0.24, 0.175, 0.0], [0.28, 0.25, 0.18, 0.0], [0.1, 0.262, 0.19, 0.0]], 6), 0.07,
		func(p: Vector3) -> Dictionary:
			var kiri := smoothstep(-0.12, 0.12, p.x)
			var pinggul := smoothstep(0.84, 0.98, p.y)
			var betis := (1.0 - pinggul) * smoothstep(0.55, 0.42, p.y)
			if betis > 0.0:
				return {"thigh_l": kiri * (1.0 - betis), "thigh_r": (1.0 - kiri) * (1.0 - betis), "calf_l": kiri * betis, "calf_r": (1.0 - kiri) * betis}
			return {"pelvis": pinggul, "thigh_l": kiri * (1.0 - pinggul), "thigh_r": (1.0 - kiri) * (1.0 - pinggul)})
