extends RefCounted
## Kereta dan pesawat untuk perjalanan antarkecamatan (merantau.gd). Bentuk dan warnanya buatan sendiri, bukan maskapai
## atau perusahaan sungguhan. Sumbu: x depan, y atas, z kanan; roda kereta di y = 0.

const PUTIH := Color("eef0ee")
const TEAL := Color("12806f")
const EMAS := Color("f0b429")
const GELAP := Color("23282c")

static var _simpan := {}

static func _bahan(kasar: float, logam: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = kasar
	m.metallic = logam
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Kulit dari beberapa irisan: iris = [[x, [titik (z, y)...]]...]; tiap irisan sama banyak titiknya. warna(x, titik, i) -> Color.
static func _kulit(st: SurfaceTool, iris: Array, warna: Callable, tutup := true) -> void:
	var n: int = iris[0][1].size()
	for a in iris.size() - 1:
		var A: Array = iris[a]
		var B: Array = iris[a + 1]
		for i in n:
			var k := (i + 1) % n
			var p := [Vector3(A[0], A[1][i].y, A[1][i].x), Vector3(B[0], B[1][i].y, B[1][i].x), Vector3(B[0], B[1][k].y, B[1][k].x), Vector3(A[0], A[1][k].y, A[1][k].x)]
			var cat: Color = warna.call((p[0] + p[1] + p[2] + p[3]) * 0.25, i)      # satu bidang satu warna: batas catnya tegas
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(cat)
				st.add_vertex(p[t])
	if tutup:
		for e in [iris[0], iris[-1]]:
			var c := Vector3.ZERO
			for q in e[1]:
				c += Vector3(e[0], q.y, q.x) / n
			for i in n:
				for q in [c, Vector3(e[0], e[1][i].y, e[1][i].x), Vector3(e[0], e[1][(i + 1) % n].y, e[1][(i + 1) % n].x)]:
					st.set_color(warna.call(q, i))
					st.add_vertex(q)

static func _kotak(st: SurfaceTool, a: Vector3, b: Vector3, w: Color) -> void:
	_kulit(st, [[a.x, [Vector2(a.z, a.y), Vector2(b.z, a.y), Vector2(b.z, b.y), Vector2(a.z, b.y)]], [b.x, [Vector2(a.z, a.y), Vector2(b.z, a.y), Vector2(b.z, b.y), Vector2(a.z, b.y)]]], func(_p: Vector3, _i: int) -> Color: return w)

static func _jadi(kulit: SurfaceTool, kaca: SurfaceTool) -> ArrayMesh:
	var m := ArrayMesh.new()
	for it in [[kulit, _bahan(0.38, 0.12)], [kaca, _bahan(0.09, 0.25)]]:
		it[0].generate_normals()
		it[0].commit(m)
		m.surface_set_material(m.get_surface_count() - 1, it[1])
	return m

static func _alat(halus := false) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if halus else -1)
	return st

# ------------------------------------------------------------------ kereta
const PANJANG_GERBONG := 20.0
## Penampang gerbong: dinding tegak, bahu membulat, atap landai.
static func _tampang(lebar: float, bawah: float, atas: float, batas := 0.0) -> Array:
	var o := [Vector2(-lebar, bawah), Vector2(-lebar, atas - 0.75)]
	if batas > 0.0:
		o.insert(1, Vector2(-lebar, batas))
	for i in 9:
		var a := PI - PI * i / 8.0
		o.append(Vector2(cos(a) * lebar * (0.99 if i in [0, 8] else 0.96), atas - 0.70 + sin(a) * 0.70))
	return o + [Vector2(lebar, atas - 0.75)] + ([Vector2(lebar, batas)] if batas > 0.0 else []) + [Vector2(lebar, bawah)]

static func gerbong() -> ArrayMesh:
	if _simpan.has("gerbong"):
		return _simpan["gerbong"]
	var k := _alat()
	var c := _alat()
	var L := PANJANG_GERBONG * 0.5 - 0.25
	var cat := func(p: Vector3, _i: int) -> Color:
		return Color("c9cdcc") if p.y > 3.35 else PUTIH
	_kulit(k, [[-L, _tampang(1.42, 0.95, 3.9)], [L, _tampang(1.42, 0.95, 3.9)]], cat)
	for s in [-1.0, 1.0]:
		var z := func(t: float) -> float: return s * t
		_kotak(k, Vector3(-L, 1.0, z.call(1.42)), Vector3(L, 1.42, z.call(1.435)), TEAL)
		_kotak(k, Vector3(-L, 1.46, z.call(1.42)), Vector3(L, 1.56, z.call(1.435)), EMAS)
		for i in 8:
			var x := -L + 2.6 + i * 2.05
			_kotak(c, Vector3(x - 0.72, 1.98, z.call(1.42)), Vector3(x + 0.72, 2.92, z.call(1.436)), Color("1d2a31"))
		for x in [-L + 0.9, L - 0.9]:
			_kotak(k, Vector3(x - 0.42, 1.0, z.call(1.42)), Vector3(x + 0.42, 3.0, z.call(1.445)), Color("d5d9d7"))
			_kotak(c, Vector3(x - 0.22, 2.05, z.call(1.42)), Vector3(x + 0.22, 2.85, z.call(1.452)), Color("1d2a31"))
	_bogi(k)
	_kotak(k, Vector3(-L - 0.22, 1.1, -0.5), Vector3(L + 0.22, 3.2, 0.5), GELAP)
	for x in [-5.0, 0.0, 5.0]:
		_kotak(k, Vector3(x - 1.1, 3.8, -0.7), Vector3(x + 1.1, 4.08, 0.7), Color("aeb4b2"))
	_simpan["gerbong"] = _jadi(k, c)
	return _simpan["gerbong"]

static func _bogi(k: SurfaceTool) -> void:
	_kotak(k, Vector3(-9.0, 0.72, -1.15), Vector3(9.0, 1.0, 1.15), GELAP)
	for x in [-7.0, 7.0]:
		for s in [-1.0, 1.0]:
			_kotak(k, Vector3(x - 1.6, 0.42, s * 0.92 - 0.09), Vector3(x + 1.6, 0.74, s * 0.92 + 0.09), Color("3a3f42"))
			for r in [-1.1, 1.1]:
				var li := []
				for i in 16:
					li.append(Vector2(cos(TAU * i / 16.0), sin(TAU * i / 16.0)) * 0.43)
				var st := []
				for zz in [s * 0.70, s * 0.82]:
					st.append(zz)
				for i in 16:      # piringan roda, menghadap samping
					var a: Vector2 = li[i]
					var b: Vector2 = li[(i + 1) % 16]
					for q in [[Vector3(x + r, 0.43, st[1]), Vector3(x + r + a.x, 0.43 + a.y, st[1]), Vector3(x + r + b.x, 0.43 + b.y, st[1])],
							[Vector3(x + r + a.x, 0.43 + a.y, st[0]), Vector3(x + r + a.x, 0.43 + a.y, st[1]), Vector3(x + r + b.x, 0.43 + b.y, st[1])],
							[Vector3(x + r + a.x, 0.43 + a.y, st[0]), Vector3(x + r + b.x, 0.43 + b.y, st[1]), Vector3(x + r + b.x, 0.43 + b.y, st[0])]]:
						for v in q:
							k.set_color(Color("55595b"))
							k.add_vertex(v)

static func lokomotif() -> ArrayMesh:
	if _simpan.has("lokomotif"):
		return _simpan["lokomotif"]
	var k := _alat()
	var c := _alat()
	var cat := func(p: Vector3, _i: int) -> Color:
		return Color("c9cdcc") if p.y > 3.4 else (EMAS if p.x > 8.5 and p.y < 1.6 else (TEAL if p.y < 2.3 or p.x > 6.2 else PUTIH))
	var pendek := func(m: float, atas: float) -> Array:      # hidung miring
		return _tampang(1.42 - m, 0.75, atas, minf(2.3, atas - 0.9) if atas > 3.0 else (1.35 if atas > 2.0 else 0.9))
	_kulit(k, [[-9.2, pendek.call(0.05, 3.85)], [-9.0, pendek.call(0.0, 3.95)], [6.2, pendek.call(0.0, 3.95)], [8.1, pendek.call(0.02, 3.72)], [8.9, pendek.call(0.12, 2.35)], [9.35, pendek.call(0.24, 1.75)]], cat)
	# kaca depan mengikuti miringnya hidung
	for s in [-1.0, 1.0]:
		for q in [Vector3(8.17, 3.42, s * 0.10), Vector3(8.17, 3.42, s * 1.08), Vector3(8.74, 2.52, s * 1.14), Vector3(8.17, 3.42, s * 0.10), Vector3(8.74, 2.52, s * 1.14), Vector3(8.74, 2.52, s * 0.10)]:
			c.set_color(Color("18222a"))
			c.add_vertex(q + Vector3(0.10, 0.08, 0))
		_kotak(c, Vector3(6.4, 2.45, s * 1.42), Vector3(7.7, 3.12, s * 1.437), Color("18222a"))
		_kotak(k, Vector3(-9.0, 2.34, s * 1.42), Vector3(6.2, 2.46, s * 1.434), EMAS)
		for i in 7:      # kisi mesin
			_kotak(k, Vector3(-7.8 + i * 1.7, 2.7, s * 1.42), Vector3(-6.6 + i * 1.7, 3.2, s * 1.436), Color("9ba19f"))
		for y in [1.35]:
			_kotak(c, Vector3(9.12, y, s * 0.78 - 0.16), Vector3(9.42, y + 0.24, s * 0.78 + 0.16), Color("fff3cf"))
	_bogi(k)
	_kotak(k, Vector3(-9.45, 0.9, -0.4), Vector3(-9.0, 1.3, 0.4), GELAP)
	_simpan["lokomotif"] = _jadi(k, c)
	return _simpan["lokomotif"]

## Rangkaian sepanjang satu garis. ujung: meter dari pangkal garis ke moncong lokomotif.
static func susun(induk: Node3D, banyak: int) -> Array:
	var o := []
	for i in banyak:
		var mi := MeshInstance3D.new()
		mi.mesh = lokomotif() if i == 0 else gerbong()
		induk.add_child(mi)
		o.append(mi)
	return o

static func letakkan(rangkaian: Array, garis: PackedVector2Array, ujung: float, tinggi := 0.18) -> void:
	for i in rangkaian.size():
		var tengah := ujung - 9.6 - i * PANJANG_GERBONG
		var a := _di(garis, tengah + 7.0)
		var b := _di(garis, tengah - 7.0)
		var u := a - b
		var c := (a + b) * 0.5
		(rangkaian[i] as Node3D).transform = Transform3D(Basis(Vector3.UP, atan2(-u.y, u.x)), Vector3(c.x, tinggi, c.y))

static func _di(t: PackedVector2Array, s: float) -> Vector2:
	if s < 0.0:
		return t[0] + (t[0] - t[1]).normalized() * -s
	for i in t.size() - 1:
		var L := t[i].distance_to(t[i + 1])
		if s <= L:
			return t[i].lerp(t[i + 1], s / maxf(L, 0.001))
		s -= L
	return t[-1] + (t[-1] - t[-2]).normalized() * s

# ------------------------------------------------------------------ pesawat
## Pesawat penumpang bermesin dua, panjang 38 m.
static func pesawat() -> ArrayMesh:
	if _simpan.has("pesawat"):
		return _simpan["pesawat"]
	var k := _alat(true)
	var c := _alat()
	const N := 28
	var badan := []
	# x, jari-jari, tinggi sumbunya
	for q in [[19.0, 0.05, -0.55], [18.7, 0.48, -0.50], [18.0, 0.98, -0.36], [17.0, 1.42, -0.2], [15.6, 1.78, -0.06], [14.0, 1.95, 0.0], [10.0, 1.98, 0.0], [0.0, 1.98, 0.0], [-8.0, 1.98, 0.0], [-11.0, 1.78, 0.14],
			[-14.0, 1.30, 0.46], [-16.6, 0.78, 0.82], [-18.6, 0.30, 1.08], [-19.0, 0.08, 1.12]]:
		var li := []
		for i in N:
			var a := TAU * i / N
			li.append(Vector2(sin(a) * q[1], cos(a) * q[1] + q[2]))
		badan.append([q[0], li])
	_kulit(k, badan, func(p: Vector3, _i: int) -> Color:
		return TEAL if p.x < -13.5 else (Color("b9c0c2") if p.y < -1.15 else PUTIH))
	var datar := _alat()
	for s in [-1.0, 1.0]:
		# sayap: tebal di pangkal, tipis di ujung, menyapu ke belakang dan sedikit naik
		_sayap(datar, [[Vector3(4.6, -1.05, s * 1.4), 6.6, 0.75], [Vector3(1.3, -0.72, s * 6.5), 4.0, 0.42], [Vector3(-3.6, -0.10, s * 16.2), 1.7, 0.16]], Color("c4cacc"))
		_sayap(datar, [[Vector3(-3.6, -0.10, s * 16.2), 1.7, 0.16], [Vector3(-4.8, 1.75, s * 16.9), 0.8, 0.08]], EMAS)
		_sayap(datar, [[Vector3(-14.6, 1.0, s * 0.5), 3.4, 0.34], [Vector3(-17.4, 1.45, s * 6.0), 1.4, 0.12]], Color("c4cacc"))
		var mesin := []
		for q in [[4.9, 0.86], [4.6, 1.02], [3.4, 1.08], [1.6, 0.92], [0.5, 0.62]]:
			var li := []
			for i in 20:
				var a := TAU * i / 20.0
				li.append(Vector2(s * 5.4 + sin(a) * q[1], cos(a) * q[1] - 1.95))
			mesin.append([q[0], li])
		_kulit(k, mesin, func(p: Vector3, _i: int) -> Color: return Color("6f777a") if p.x > 4.7 or p.x < 0.9 else TEAL)
		_kotak(datar, Vector3(1.6, -1.2, s * 5.4 - 0.12), Vector3(4.0, -0.72, s * 5.4 + 0.12), Color("c4cacc"))
		var lubang := []
		for i in 20:
			lubang.append(Vector2(s * 5.4 + sin(TAU * i / 20.0) * 0.8, cos(TAU * i / 20.0) * 0.8 - 1.95))
		_kulit(c, [[4.90, lubang], [4.93, lubang]], func(_p: Vector3, _i: int) -> Color: return Color("15191c"))
		for i in 34:      # jendela penumpang, sedikit di atas kulitnya
			var x := 12.6 - i * 0.68
			if x < -9.0:
				break
			var z: float = s * 1.945
			for q in [Vector3(x - 0.13, 0.28, z), Vector3(x + 0.13, 0.28, z), Vector3(x + 0.13, 0.68, z * 0.985), Vector3(x - 0.13, 0.28, z), Vector3(x + 0.13, 0.68, z * 0.985), Vector3(x - 0.13, 0.68, z * 0.985)]:
				c.set_color(Color("1b2830"))
				c.add_vertex(q * Vector3(1, 1, 1.012))
		for q in [Vector3(17.15, 0.62, s * 0.72), Vector3(16.35, 1.18, s * 0.74), Vector3(15.75, 0.72, s * 1.62), Vector3(17.15, 0.62, s * 0.72), Vector3(15.75, 0.72, s * 1.62), Vector3(16.5, 0.35, s * 1.42), Vector3(17.15, 0.62, 0), Vector3(16.35, 1.30, 0), Vector3(16.35, 1.18, s * 0.74), Vector3(17.15, 0.62, 0), Vector3(16.35, 1.18, s * 0.74), Vector3(17.15, 0.62, s * 0.72)]:
			c.set_color(Color("141c22"))
			c.add_vertex(q + Vector3(0.10, 0.10, s * 0.03))
	# sirip tegak
	for q in [[-11.6, 1.7, -14.93, 6.0, -17.79, -17.4, TEAL], [-14.93, 6.0, -15.9, 7.6, -17.95, -17.79, EMAS]]:
		for z in [-0.10, 0.10]:
			for v in [Vector3(q[0], q[1], z), Vector3(q[2], q[3], z), Vector3(q[4], q[3], z), Vector3(q[0], q[1], z), Vector3(q[4], q[3], z), Vector3(q[5], q[1], z)]:
				datar.set_color(q[6])
				datar.add_vertex(v)
		for v in [Vector3(q[0], q[1], -0.1), Vector3(q[2], q[3], -0.1), Vector3(q[2], q[3], 0.1), Vector3(q[0], q[1], -0.1), Vector3(q[2], q[3], 0.1), Vector3(q[0], q[1], 0.1)]:
			datar.set_color(q[6])
			datar.add_vertex(v)
	datar.generate_normals()
	var m := ArrayMesh.new()
	k.generate_normals()
	k.commit(m)
	m.surface_set_material(0, _bahan(0.3, 0.1))
	datar.commit(m)
	m.surface_set_material(1, _bahan(0.4, 0.1))
	c.generate_normals()
	c.commit(m)
	m.surface_set_material(2, _bahan(0.1, 0.2))
	_simpan["pesawat"] = m
	return m

## Bidang sayap dari pangkal ke ujung: [tepi depan, panjang tali busur, tebal].
static func _sayap(st: SurfaceTool, ruas: Array, w: Color) -> void:
	for i in ruas.size() - 1:
		var t := []
		for q in [ruas[i], ruas[i + 1]]:
			var d: Vector3 = q[0]
			t.append([d, d + Vector3(-q[1] * 0.3, q[2] * 0.62, 0), d + Vector3(-q[1], 0.02, 0), d + Vector3(-q[1] * 0.35, -q[2] * 0.38, 0)])
		for j in 4:
			var n := (j + 1) % 4
			for v in [t[0][j], t[1][j], t[1][n], t[0][j], t[1][n], t[0][n]]:
				st.set_color(w)
				st.add_vertex(v)
		for v in [t[1][0], t[1][1], t[1][2], t[1][0], t[1][2], t[1][3]]:
			st.set_color(w)
			st.add_vertex(v)
