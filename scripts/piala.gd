extends RefCounted
## Piala 3D: badan putar dari garis bentuk, dua pegangan, dan alas. Dipakai turnamen, hasil laga, dan lemari piala.

const BENTUK := [
	[[0.0, 0.30], [0.085, 0.30], [0.075, 0.325], [0.03, 0.35], [0.024, 0.42], [0.045, 0.45], [0.03, 0.48], [0.06, 0.52], [0.15, 0.60], [0.205, 0.72], [0.215, 0.86], [0.235, 0.885], [0.225, 0.90], [0.20, 0.885], [0.185, 0.74], [0.12, 0.62], [0.0, 0.57]],
	[[0.0, 0.28], [0.10, 0.28], [0.09, 0.31], [0.035, 0.36], [0.03, 0.50], [0.055, 0.53], [0.035, 0.56], [0.11, 0.62], [0.17, 0.70], [0.175, 0.92], [0.195, 0.95], [0.18, 0.96], [0.155, 0.94], [0.15, 0.72], [0.09, 0.65], [0.0, 0.62]],
	[[0.0, 0.26], [0.12, 0.26], [0.10, 0.30], [0.05, 0.34], [0.045, 0.40], [0.08, 0.47], [0.16, 0.54], [0.235, 0.66], [0.25, 0.80], [0.275, 0.83], [0.26, 0.85], [0.23, 0.82], [0.21, 0.68], [0.14, 0.57], [0.0, 0.53]]]
const LOGAM := [Color("c98a4b"), Color("c9d3de"), Color("f0b43a"), Color("f2c24d"), Color("ffd257")]

static func _putar(p: Array, n := 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(1)
	for i in p.size() - 1:
		for k in n:
			var v: Array[Vector3] = []
			for q in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * q[1] / n
				v.append(Vector3(p[q[0]][0] * cos(a), p[q[0]][1], p[q[0]][0] * sin(a)))
			for x in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(v[x])
	st.generate_normals()
	return st.commit()

static func _pipa(titik: Array, r: float, n := 10) -> ArrayMesh:
	var c := Curve3D.new()
	for t in titik:
		c.add_point(t[0], t[1], t[2])
	var ps := c.tessellate(4, 4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(1)
	var ring := []
	for i in ps.size():
		var d := (ps[mini(i + 1, ps.size() - 1)] - ps[maxi(i - 1, 0)]).normalized()
		var b := Vector3(0, 0, 1)
		var s := d.cross(b).normalized()
		var g: Array[Vector3] = []
		for k in n:
			var a := TAU * k / n
			g.append(ps[i] + (s * cos(a) + b * sin(a)) * r)
		ring.append(g)
	for i in ring.size() - 1:
		for k in n:
			var v: Array = [ring[i][k], ring[i + 1][k], ring[i + 1][(k + 1) % n], ring[i][(k + 1) % n]]
			for x in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(v[x])
	st.generate_normals()
	return st.commit()

static func bahan(col: Color, logam := 0.9, kasar := 0.22) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = logam
	m.roughness = kasar
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## jenis: 0..4 menurut tingkat turnamen. gelap: belum diraih, tampil sebagai bayangan. Tingginya satu meter.
static func buat(jenis := 4, gelap := false) -> Node3D:
	var n := Node3D.new()
	var emas := bahan(LOGAM[clampi(jenis, 0, 4)])
	if gelap:
		emas = bahan(Color("18242f"), 0.2, 0.7)
	var b: int = [0, 1, 0, 1, 2][clampi(jenis, 0, 4)]
	var bagian := [_putar(BENTUK[b])]
	for s in [-1.0, 1.0]:
		var x: float = [0.20, 0.165, 0.225][b]
		var y: float = [0.62, 0.70, 0.58][b]
		bagian.append(_pipa([[Vector3(s * x, 0.84, 0), Vector3.ZERO, Vector3(s * 0.12, 0.05, 0)], [Vector3(s * (x + 0.10), 0.74, 0), Vector3(0, 0.07, 0), Vector3(0, -0.07, 0)], [Vector3(s * (x - 0.07), y, 0), Vector3(s * 0.08, 0.0, 0), Vector3.ZERO]], 0.013))
	for m in bagian:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = emas
		n.add_child(mi)
	for it in [[0.20, 0.17, 0.0, 0.14], [0.16, 0.145, 0.14, 0.27]]:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.bottom_radius = it[0]
		c.top_radius = it[1]
		c.height = it[3] - it[2]
		mi.mesh = c
		mi.position.y = (it[2] + it[3]) * 0.5
		mi.material_override = bahan(Color("1c1a22") if not gelap else Color("121b25"), 0.3, 0.35)
		n.add_child(mi)
	if not gelap:
		var pl := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = Vector3(0.17, 0.07, 0.01)
		pl.mesh = q
		pl.position = Vector3(0, 0.07, 0.188)
		pl.rotation_degrees.x = -12
		pl.material_override = emas
		n.add_child(pl)
	return n

## Pantulan untuk logam: langit bohongan yang terang di atas dan bergaris di samping.
static func langit(env: Environment) -> void:
	var s := Sky.new()
	var p := ProceduralSkyMaterial.new()
	p.sky_top_color = Color("e8f2ff")
	p.sky_horizon_color = Color("46688c")
	p.sky_curve = 0.25
	p.ground_bottom_color = Color("6f7f92")
	p.ground_horizon_color = Color("c4d6e8")
	p.sun_angle_max = 40.0
	s.sky_material = p
	s.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = s
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
