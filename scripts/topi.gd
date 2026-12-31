extends RefCounted
## Penutup kepala warga: helm untuk yang naik motor, caping untuk yang di sawah. Rambutnya disembunyikan selama dipakai.
## Ukurannya dalam ruang model saat istirahat (x kiri, y atas, z depan), lalu dipasang ke tulang kepala.

const TENGAH := Vector3(0, 1.690, 0.012)
static var _mesh := {}

## Helm Asia 3D Assets (Pandhu Wibowo, CC BY 4.0). warna: salah satu HELM.
const HELM := ["hitam", "", "putih", "biru"]
static var _cat := {}
static func helm(model: Node3D, warna: String) -> void:
	_pasang(model, "helm", func() -> Mesh:
		var s: Node = (load("res://assets/asia/helm.gltf") as PackedScene).instantiate()
		var m: Mesh = s.find_children("*", "MeshInstance3D", true, false)[0].mesh
		s.free()
		return m, Vector3(0, 1.582, 0.012))
	var mi: MeshInstance3D = model.find_child("Topi", true, false).get_child(0)
	if warna == "":
		return
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m.resource_name == "papan":
			if not _cat.has(warna):
				_cat[warna] = m.duplicate()
				_cat[warna].albedo_texture = load("res://assets/asia/k_helm_%s_warna.png" % warna)
			mi.set_surface_override_material(i, _cat[warna])

static func caping(model: Node3D) -> void:
	_pasang(model, "caping", _caping)

## Helmnya dikembalikan: rambutnya kelihatan lagi.
static func lepas(model: Node3D) -> void:
	var t := model.find_child("Topi", true, false)
	if t == null:
		return
	var r := t.get_parent().get_node_or_null("Rambut")
	if r != null:
		r.visible = true
	var p := t.get_parent().get_node_or_null("Penutup")      # topi dari toko dipakai lagi sesudah helmnya dilepas
	if p != null:
		p.visible = true
	t.free()

## Topi dari toko (toko.gd BARANG topi). Ikat kepala bukan benda sendiri: kainnya dijahit di rupa.gd.
static func pakaikan(root: Node, sk: Skeleton3D, isi: Array) -> void:
	var lama := sk.get_node_or_null("Penutup")
	if lama != null:
		sk.remove_child(lama)
		lama.free()
	if isi.size() < 5 or isi[2] == "ikat":
		return
	var kunci := "%s%s%s" % [isi[2], isi[3], isi[4]]
	if not _mesh.has(kunci):
		_mesh[kunci] = _caping() if isi[2] == "caping" else _jahit(root, isi[2], Color(isi[3]), Color(isi[4]))
	var b := BoneAttachment3D.new()
	b.name = "Penutup"
	b.bone_name = "Head"
	sk.add_child(b)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh[kunci]
	mi.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
	mi.visibility_range_end = 60.0
	b.add_child(mi)
	b.visible = sk.get_node_or_null("Topi") == null

## Jarak tengkorak dari PUSAT ke tiap arah: BUJUR kali LINTANG, dari titik kepala yang sebenarnya, jadi topinya pas di kepala.
const PUSAT := Vector3(0, 1.700, 0.012)
const BUJUR := 40
const LINTANG := 14
static var _tengkorak := PackedFloat32Array()

static func _ukur(root: Node) -> void:
	_tengkorak.resize(BUJUR * (LINTANG + 1))
	_tengkorak.fill(0.0)
	var me: Mesh = (root.find_child("Kepala", true, false) as MeshInstance3D).mesh
	for s in me.get_surface_count():
		for v: Vector3 in me.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var d := v - PUSAT
			if d.y < -0.05 or d.length() > 0.2 or absf(d.x) > 0.074 and d.y < 0.02:      # daun telinga tidak ikut
				continue
			var u := atan2(d.x, d.z) / TAU * BUJUR
			var l := (asin(d.y / d.length()) + 0.35) / (PI * 0.5 + 0.35) * LINTANG
			for i in range(floori(u) - 1, floori(u) + 3):
				for j in range(maxi(0, floori(l) - 1), mini(LINTANG, floori(l) + 2) + 1):
					var k := posmod(i, BUJUR) + BUJUR * j
					_tengkorak[k] = maxf(_tengkorak[k], d.length())
	for ulang in 3:      # diratakan; yang kosong diisi tetangganya
		var baru := _tengkorak.duplicate()
		for j in LINTANG + 1:
			for i in BUJUR:
				var n := 0.0
				var b := 0.0
				for g in [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]:
					var r := _tengkorak[posmod(i + g[0], BUJUR) + BUJUR * clampi(j + g[1], 0, LINTANG)]
					if r > 0.0:
						n += r
						b += 1.0
				baru[i + BUJUR * j] = maxf(n / maxf(b, 1.0), _tengkorak[i + BUJUR * j] * 0.985)
		_tengkorak = baru

static func _jari(a: float, l: float) -> float:
	var u := fposmod(a / TAU * BUJUR, BUJUR)
	var v := clampf((l + 0.35) / (PI * 0.5 + 0.35) * LINTANG, 0.0, LINTANG - 0.001)
	var i := int(u)
	var j := int(v)
	var q := func(x: int, y: int) -> float: return _tengkorak[(x % BUJUR) + BUJUR * y]
	return lerpf(lerpf(q.call(i, j), q.call(i + 1, j), u - i), lerpf(q.call(i, j + 1), q.call(i + 1, j + 1), u - i), v - j)

## bentuk: "topi" berlidah, "rimba" berpinggiran keliling, "peci" tegak beratap datar.
static func _jahit(root: Node, bentuk: String, warna: Color, aksen: Color) -> ArrayMesh:
	if _tengkorak.is_empty():
		_ukur(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 48
	# garis tepi bawahnya: turun di belakang, naik di atas telinga
	var bawah := func(a: float) -> float:
		var c := cos(a)      # 1 di dahi, -1 di tengkuk
		return {"topi": 0.16 - 0.05 * (1.0 - c) * 0.5, "rimba": 0.12 - 0.06 * (1.0 - c) * 0.5, "peci": 0.20 - 0.10 * (1.0 - c) * 0.5}[bentuk]
	var tebal: float = {"topi": 0.008, "rimba": 0.011, "peci": 0.009}[bentuk]
	const M := 14
	var titik := func(i: int, j: int) -> Vector3:
		var a := TAU * i / N
		var l: float = lerpf(bawah.call(a), PI * 0.5, float(j) / M)
		var arah := Vector3(sin(a) * cos(l), sin(l), cos(a) * cos(l))
		var p := PUSAT + arah * (_jari(a, l) + tebal + 0.006 * sin(PI * float(j) / M))
		if bentuk == "peci":
			var l0: float = bawah.call(a)
			var dasar := PUSAT + Vector3(sin(a) * cos(l0), sin(l0), cos(a) * cos(l0)) * (_jari(a, l0) + tebal)
			var atap := PUSAT.y + _jari(0.0, PI * 0.5) + 0.042
			if j <= 9:      # dinding, sedikit mengecil ke atas
				var u := j / 9.0
				return Vector3(dasar.x * (1.0 - 0.10 * u), lerpf(dasar.y, atap - 0.004 * absf(sin(a)), u), PUSAT.z + (dasar.z - PUSAT.z) * (1.0 - 0.08 * u))
			var q := 1.0 - (j - 9) / float(M - 9)
			return Vector3(dasar.x * 0.90 * q, atap - 0.010 * (1.0 - absf(sin(a) * q)) * (1.0 - q * q), PUSAT.z + (dasar.z - PUSAT.z) * 0.92 * q)
		return p
	var tambah := func(v: Array, w: Color) -> void:
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_color(w)
			st.add_vertex(v[k])
	st.set_smooth_group(0)
	for j in M:
		for i in N:
			var w := warna
			if bentuk == "topi":
				w = warna.darkened(0.22) if i % 8 == 4 and j < M - 1 else (aksen if absi(posmod(i + N / 2, N) - N / 2) < 9 and aksen.get_luminance() > 0.75 else warna)      # jahitan panel, panel depan
			elif j == 0:
				w = aksen
			tambah.call([titik.call(i, j), titik.call(i + 1, j), titik.call(i + 1, j + 1), titik.call(i, j + 1)], w)
	if bentuk == "topi":      # lidah melengkung ke depan dan kancing di puncak
		for sisi in [0.0, -0.0035]:
			for i in 16:
				for j in 5:
					var v := []
					for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var a: float = lerpf(-1.02, 1.02, q[0] / 16.0)
						var l: float = bawah.call(a)
						var p: Vector3 = PUSAT + Vector3(sin(a) * cos(l), sin(l), cos(a) * cos(l)) * (_jari(a, l) + tebal - 0.002)
						var u: float = q[1] / 5.0
						var maju := 0.078 * sqrt(maxf(0.0, 1.0 - pow(absf(a) / 1.02, 2.4)))
						p += Vector3(sin(a) * 0.012 * u, -0.030 * u * u - 0.010 * u - 0.020 * pow(absf(a), 2.0) * u + sisi, maju * u)
						v.append(p)
					if sisi < 0.0:
						v.reverse()
					tambah.call(v, aksen.darkened(0.1) if aksen.get_luminance() < 0.75 and warna.get_luminance() > 0.6 else warna.darkened(0.12))
		var puncak: Vector3 = titik.call(0, M)
		for i in 8:
			var a := TAU * i / 8.0
			var b := TAU * (i + 1) / 8.0
			for k in [Vector3(0, 0.006, 0), Vector3(cos(b), -0.1, sin(b)) * 0.009, Vector3(cos(a), -0.1, sin(a)) * 0.009]:
				st.set_color(aksen)
				st.add_vertex(puncak + k)
	elif bentuk == "rimba":      # pinggiran keliling, sedikit turun dan bergelombang
		for sisi in [0.0, -0.003]:
			for i in N:
				for j in 4:
					var v := []
					for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var a: float = TAU * float(q[0] % N) / N
						var l: float = bawah.call(a)
						var arah := Vector3(sin(a), 0, cos(a))
						var u: float = q[1] / 4.0
						v.append(PUSAT + Vector3(sin(a) * cos(l), sin(l), cos(a) * cos(l)) * (_jari(a, l) + tebal - 0.001) + arah * 0.056 * u + Vector3(0, -0.034 * u + 0.004 * sin(a * 5.0) * u * u + sisi, 0))
					if sisi < 0.0:
						v.reverse()
					tambah.call(v, warna.darkened(0.10 if j < 3 else 0.28))
	st.index()
	st.generate_normals()
	var m := st.commit()
	var h := _bahan(Color.WHITE, 0.92 if bentuk != "peci" else 0.98, true)
	h.vertex_color_use_as_albedo = true
	h.vertex_color_is_srgb = true
	m.surface_set_material(0, h)
	return m

static func _pasang(model: Node3D, kunci: String, buat: Callable, geser := Vector3.ZERO) -> void:
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var lama := model.find_child("Topi", true, false)
	if lama != null:
		lama.free()
	if not _mesh.has(kunci):
		_mesh[kunci] = buat.call()
	var b := BoneAttachment3D.new()
	b.name = "Topi"
	b.bone_name = "Head"
	sk.add_child(b)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh[kunci]
	mi.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse() * Transform3D(Basis.IDENTITY, geser)
	b.add_child(mi)
	for n in ["Rambut", "Penutup"]:
		var r := sk.get_node_or_null(n)
		if r != null:
			r.visible = false

static func _bahan(w: Color, kasar: float, dua := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = w
	m.roughness = kasar
	if dua:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _caping() -> ArrayMesh:
	const N := 40
	var m := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var g := FastNoiseLite.new()
	g.frequency = 9.0
	var jari := [0.0, 0.05, 0.10, 0.15, 0.20, 0.245]
	var p := func(i: int, j: int) -> Vector3:
		var a := TAU * i / N
		var r: float = jari[j] * (1.0 + (0.02 * g.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0) if j == 5 else 0.0))
		return Vector3(cos(a) * r, 1.905 - 0.62 * r - 0.35 * r * r, sin(a) * r + 0.012)
	for j in 5:
		for i in N:
			var v := [p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1)]
			var urut := [0, 1, 2, 0, 2, 3]
			for k in urut:
				var c := Color("b9995f") if (i % 2 == 0) != (j % 2 == 0) else Color("a4854e")
				if j == 4:
					c = Color("8a6c3b")
				st.set_color(c)
				st.add_vertex(v[k])
	st.generate_normals()
	st.commit(m)
	var b := _bahan(Color.WHITE, 0.95, true)
	b.vertex_color_use_as_albedo = true
	b.vertex_color_is_srgb = true
	m.surface_set_material(0, b)
	return m
