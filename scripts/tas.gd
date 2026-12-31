extends RefCounted
## Tas punggung di Jelajah Kampung: bodinya bulat berisi, bersaku depan, beresleting, bertali di kedua bahu.
## Ukurannya dalam ruang model saat istirahat (x kiri, y atas, z depan), lalu dipasang ke tulang punggung.

const Tukang = preload("res://scripts/field.gd").Tukang

# gelas menurut tulang telapak kanan; sumbunya mengarah ke mulut saat klip "minum"
const GENGGAM := Transform3D(Vector3(0.7696, 0.6275, -0.1179), Vector3(-0.5315, 0.5272, -0.6630), Vector3(-0.3539, 0.5729, 0.7393), Vector3(0.0364, 0.1186, -0.0074))
const RUSUK := 1.13

static var _mesh := {}

## n: nomor tas di toko.gd BARANG["tas"].
static func pasang(model: Node3D, n := 0) -> Node3D:
	var macam: Array = load("res://scripts/toko.gd").BARANG["tas"]
	var warna := Color(macam[clampi(n, 0, macam.size() - 1)][2])
	var aksen := Color(macam[clampi(n, 0, macam.size() - 1)][3])
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var b := BoneAttachment3D.new()
	b.name = "Tas"
	b.bone_name = "spine_03"
	sk.add_child(b)
	var badan := (model.find_child("Badan", true, false) as MeshInstance3D).mesh
	var kunci := "%s%s%d" % [warna.to_html(), aksen.to_html(), badan.get_instance_id()]
	if not _mesh.has(kunci):
		if _mesh.size() > 9:
			_mesh.clear()
		_mesh[kunci] = _buat(warna, aksen, badan)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh[kunci]
	mi.transform = sk.get_bone_global_rest(sk.find_bone("spine_03")).affine_inverse()
	b.add_child(mi)
	return b

static func lepas(model: Node3D) -> void:
	var b := model.find_child("Tas", true, false)
	if b != null:
		b.free()

static func _bahan(w: Color, kasar := 0.86) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = w
	m.roughness = kasar
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Kotak bersudut bulat: titik bola didorong ke sisi kotak. pipih > 0: sisi yang menempel punggung diratakan.
static func _bantal(st: SurfaceTool, c: Vector3, r: Vector3, bulat: float, rata_z := 9.0) -> void:
	const N := 20
	const M := 14
	var titik := func(i: int, j: int) -> Vector3:
		var a := TAU * i / N
		var t := PI * j / M
		var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
		var q := Vector3(signf(d.x) * pow(absf(d.x), bulat), signf(d.y) * pow(absf(d.y), bulat), signf(d.z) * pow(absf(d.z), bulat))
		var p := c + q * r
		p.z = minf(p.z, c.z + rata_z)
		return p
	for j in M:
		for i in N:
			var q := [titik.call(i, j), titik.call(i + 1, j), titik.call(i + 1, j + 1), titik.call(i, j + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[k])

## Lingkar badan berbaju saat berdiri diam, supaya talinya menempel: jari-jari terjauh menurut sudut.
## tegak: irisan di x = 0.105 (sudut 0 ke atas, 90 ke dada); selain itu irisan mendatar setinggi rusuk (0 ke dada, 90 ke samping).
static func _lingkar(badan: Mesh, tegak: bool) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(24)
	for k in badan.get_surface_count():
		if badan.surface_get_material(k).resource_name != "Jersey":
			continue
		for v: Vector3 in badan.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
			var q := Vector2(v.y - 1.27, v.z + 0.02) if tegak else Vector2(v.z + 0.02, v.x)
			if absf(v.x - 0.105) < 0.025 if tegak else absf(v.y - RUSUK) < 0.03 and absf(v.x) < 0.23:
				var i := posmod(roundi(atan2(q.y, q.x) / TAU * 24.0), 24)
				r[i] = maxf(r[i], q.length())
	return r

static func _jari(r: PackedFloat32Array, derajat: float) -> float:
	var f := fposmod(derajat / 15.0, 24.0)
	return lerpf(r[int(f)], r[(int(f) + 1) % 24], f - int(f))

## Tali: titik, arah keluar dari badan, dan lebarnya; pinggirnya tebal sedikit.
static func _tali(st: SurfaceTool, p: PackedVector3Array, n: PackedVector3Array, lebar: float, tebal: float) -> void:
	var tepi := []
	for i in p.size():
		var maju := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var s := maju.cross(n[i]).normalized() * lebar * 0.5
		var u := n[i] * tebal
		tepi.append([p[i] - s, p[i] - s * 0.86 + u, p[i] + s * 0.86 + u, p[i] + s])
	for i in p.size() - 1:
		for k in 3:
			var a: Vector3 = tepi[i][k]
			var b: Vector3 = tepi[i][k + 1]
			var c: Vector3 = tepi[i + 1][k + 1]
			var d: Vector3 = tepi[i + 1][k]
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)

static func _pita(st: SurfaceTool, pts: Array, lebar: float, tebal: float) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var s := Vector3(lebar * 0.5, 0, 0)
		var maju := (b - a).normalized()
		var n := maju.cross(Vector3.RIGHT).normalized() * tebal * 0.5
		for sisi in [1.0, -1.0]:
			for k in [[a - s, a + s, b + s, b - s]]:
				var q: Array = k.map(func(v: Vector3) -> Vector3: return v + n * sisi)
				for m in ([0, 1, 2, 0, 2, 3] if sisi > 0.0 else [0, 2, 1, 0, 3, 2]):
					st.add_vertex(q[m])
		for sisi in [1.0, -1.0]:
			var e: Vector3 = s * sisi
			for v in [a + e - n, a + e + n, b + e + n, a + e - n, b + e + n, b + e - n]:
				st.add_vertex(v)

static func _buat(warna: Color, aksen: Color, badan: Mesh) -> ArrayMesh:
	var me := ArrayMesh.new()
	var lapis := func(isi: Callable, w: Color, kasar: float) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		isi.call(st)
		st.index()
		st.generate_normals()
		st.set_material(_bahan(w, kasar))
		st.commit(me)
	var tegak := _lingkar(badan, true)
	var datar := _lingkar(badan, false)
	var zb := -0.02 - maxf(_jari(tegak, -60.0) * 0.87, _jari(tegak, -90.0))      # punggung
	lapis.call(func(st: SurfaceTool) -> void:
		_bantal(st, Vector3(0, 1.235, zb - 0.085), Vector3(0.158, 0.225, 0.10), 0.55, 0.075)
		, warna, 0.88)
	lapis.call(func(st: SurfaceTool) -> void:
		_bantal(st, Vector3(0, 1.135, zb - 0.165), Vector3(0.118, 0.105, 0.052), 0.55)
		for s in [-1.0, 1.0]:      # saku botol
			_bantal(st, Vector3(s * 0.158, 1.10, zb - 0.075), Vector3(0.032, 0.075, 0.055), 0.6)
		, warna.lightened(0.10), 0.9)
	lapis.call(func(st: SurfaceTool) -> void:
		# dua resleting mengikuti lengkung badan tas, dan garis saku
		var kulit := func(a: float, miring: float) -> Vector3:
			var d := Vector3(cos(a) * cos(miring), sin(a) * cos(miring), -sin(miring))
			var q := Vector3(signf(d.x) * pow(absf(d.x), 0.55), signf(d.y) * pow(absf(d.y), 0.55), signf(d.z) * pow(absf(d.z), 0.55))
			return Vector3(0, 1.235, zb - 0.085) + q * Vector3(0.158, 0.225, 0.10) * 1.012
		for miring in [0.10, 0.30]:
			for i in 40:
				var a0 := lerpf(-0.35, PI + 0.35, i / 40.0)
				var a1 := lerpf(-0.35, PI + 0.35, (i + 1) / 40.0)
				var q := [kulit.call(a0, miring), kulit.call(a1, miring), kulit.call(a1, miring + 0.035), kulit.call(a0, miring + 0.035)]
				for k in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(q[k])
		_pita(st, [Vector3(0, 1.205, zb - 0.214), Vector3(0, 1.194, zb - 0.218)], 0.19, 0.004)
		_pita(st, [Vector3(0.10, 1.196, zb - 0.216), Vector3(0.10, 1.160, zb - 0.222)], 0.010, 0.006)
		, aksen, 0.6)
	lapis.call(func(st: SurfaceTool) -> void:
		for s in [-1.0, 1.0]:      # tali: dari atas tas melewati bahu, turun di dada, lalu lewat rusuk ke bawah tas
			var p := PackedVector3Array()
			var n := PackedVector3Array()
			for i in 23:
				var a := deg_to_rad(lerpf(-48.0, 96.0, i / 22.0))
				var r := _jari(tegak, rad_to_deg(a)) + 0.006
				var x := 0.092 + 0.024 * pow(i / 22.0, 3.0)
				p.append(Vector3(s * x, 1.27 + cos(a) * r, -0.02 + sin(a) * r))
				n.append(Vector3(0, cos(a), sin(a)))
			var ujung: Vector3 = p[22]
			var mulai := rad_to_deg(atan2(absf(ujung.x), ujung.z + 0.02))
			for i in range(1, 17):
				var a := lerpf(mulai, 148.0, i / 16.0)
				var r := _jari(datar, a) + 0.007
				var d := Vector3(s * sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
				p.append(Vector3(0, lerpf(ujung.y, 1.07, pow(i / 16.0, 0.62)), -0.02) + d * r)
				n.append(d)
			_tali(st, p, n, 0.044 * -s, 0.009)
		_pita(st, [Vector3(0, 1.448, zb - 0.055), Vector3(0, 1.487, zb - 0.06), Vector3(0, 1.487, zb - 0.09), Vector3(0, 1.448, zb - 0.10)], 0.05, 0.010)
		, Color("1b1e24"), 0.8)
	return me

## Segelas es teh di genggaman kanan: gelas bening, isi cokelat kemerahan, dua es batu, dan sedotan.
static func gelas() -> Node3D:
	var g := Node3D.new()
	var tabung := func(r0: float, r1: float, t: float, w: Color, kasar: float) -> MeshInstance3D:
		var c := CylinderMesh.new()
		c.bottom_radius = r0
		c.top_radius = r1
		c.height = t
		c.radial_segments = 20
		c.rings = 1
		var m := _bahan(w, kasar)
		if w.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_BACK
		c.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mi)
		return mi
	(tabung.call(0.027, 0.034, 0.088, Color("9c4a16"), 0.25) as Node3D).position.y = -0.008
	tabung.call(0.031, 0.039, 0.118, Color(0.86, 0.95, 1.0, 0.26), 0.05)
	# sedotan condong dari dasar gelas ke bibir
	var dasar := Vector3(0.004, -0.045, 0.014)
	var bibir := Vector3(-0.003, 0.15, -0.03)
	(tabung.call(0.0034, 0.0034, dasar.distance_to(bibir), Color("e3262e"), 0.5) as Node3D).transform = Transform3D(Basis(Quaternion(Vector3.UP, (bibir - dasar).normalized())), (dasar + bibir) * 0.5)
	g.transform = GENGGAM
	return g
