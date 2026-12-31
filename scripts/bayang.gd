extends MultiMeshInstance3D
## Bayangan murah untuk OpenGL dan kualitas rendah. Bayangan asli memaksa seluruh lapangan digambar dua kali; di sini tiap
## badan jadi sepuluh kapsul yang mengikuti tulang, dijatuhkan ke lantai menurut arah cahaya, dan semuanya sekali gambar.

const Rupa = preload("res://scripts/rupa.gd")
const TITIK := ["pelvis", "neck_01", "Head", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]
# dari titik, ke titik, tebal (meter)
const RUAS := [[0, 1, 0.18], [2, 2, 0.12], [3, 4, 0.095], [6, 7, 0.095], [4, 5, 0.06], [7, 8, 0.06], [9, 10, 0.055], [12, 13, 0.055], [10, 11, 0.042], [13, 14, 0.042]]

var _bola: Node3D
var _sk := []              # [Skeleton3D, PackedInt32Array]
var _isi := PackedFloat32Array()
var _arah := Vector3(0, -1, 0)
var _tetap := 0            # banyaknya ruas gawang, tidak pernah berubah
var _gedung := false
# Matahari sore, Sedang ke atas: tiap badan satu petak, siluetnya dirangkai kartu grafis (bayang_utuh.gdshader)
const BADAN := 72          # sama dengan bayang_utuh.gdshader: dua gawang, orang, bola
const JANGKAU := 42.0      # orang yang lebih jauh dari kamera tidak dihitung
var _utuh: ShaderMaterial
var _garis := PackedVector4Array()
var _lewat := false       # banyak lampu: letak bayangannya dihitung kartu grafis (bayang_lampu dan bayang_sorot.gdshader)

static func perlu() -> bool:
	return Settings.bayangan == 1 or (Settings.bayangan == 2 and RenderingServer.get_current_rendering_method() == "gl_compatibility")

## tiang: lampu sorot malam, [[letak, titik yang disinari], ...].
func siapkan(model: Array, bola: Node3D, venue: String, tiang := []) -> void:
	_bola = bola
	var luar := venue.begins_with("gang")
	var malam := venue == "gang_malam"
	_gedung = not luar or malam
	_arah = Basis.from_euler(Vector3(-27, 72, 0) * PI / 180.0) * Vector3.FORWARD
	for p in model:
		var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
		var id := PackedInt32Array()
		for n in TITIK:
			id.append(sk.find_bone(n))
		_sk.append([sk, id, p])
	var mat := ShaderMaterial.new()
	mat.render_priority = -2
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	if malam:
		var petak := PlaneMesh.new()
		petak.size = Vector2(2, 2)
		petak.subdivide_width = 5
		multimesh.mesh = petak
	elif _gedung:
		mat.shader = preload("res://shaders/bayang_lampu.gdshader")
		# bayangan sungguhan dari lampu utama sudah ada di Tinggi dan Ultra: yang ini tinggal pelengkapnya
		mat.set_shader_parameter("pekat", 0.30 if perlu() else 0.20)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for l in 4:
			for v in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				st.set_uv2(Vector2(l, 0))
				st.add_vertex(Vector3(v.x, 0, v.y))
		st.set_material(mat)
		multimesh.mesh = st.commit()
	elif Settings.quality > 0:
		_siap_utuh(mat)
		return
	else:
		var petak := PlaneMesh.new()
		petak.size = Vector2(2, 2)
		petak.subdivide_width = 5
		mat.shader = preload("res://shaders/bayang.gdshader")
		mat.set_shader_parameter("medan", 1.0)
		mat.set_shader_parameter("pekat", 0.6)
		petak.material = mat
		multimesh.mesh = petak
	multimesh.instance_count = 6 + _sk.size() * RUAS.size() + 1
	custom_aabb = AABB(Vector3(-24, -1, -14), Vector3(48, 4, 28))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if malam:
		_empat_tiang(tiang)
	_isi.resize(multimesh.instance_count * 16)
	for x in [-20.0, 20.0]:
		_ruas(Vector3(x, 0, -1.5), Vector3(x, 2, -1.5), 0.04)
		_ruas(Vector3(x, 0, 1.5), Vector3(x, 2, 1.5), 0.04)
		_ruas(Vector3(x, 2, -1.5), Vector3(x, 2, 1.5), 0.04)
	_tetap = _n

func _siap_utuh(mat: ShaderMaterial) -> void:
	_utuh = mat
	mat.shader = preload("res://shaders/bayang_utuh.gdshader")
	var datar := Vector2(_arah.x, _arah.z)
	mat.set_shader_parameter("arah", datar.normalized())
	mat.set_shader_parameter("landai", -_arah.y / datar.length())
	var petak := PlaneMesh.new()
	petak.size = Vector2(2, 2)
	petak.subdivide_width = 5
	petak.subdivide_depth = 1
	petak.material = mat
	multimesh.use_custom_data = false
	multimesh.mesh = petak
	multimesh.instance_count = BADAN
	custom_aabb = AABB(Vector3(-24, -1, -14), Vector3(48, 4, 28))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_isi.resize(BADAN * 12)
	_garis.resize(BADAN * RUAS.size())
	for i in 2:
		var x := -20.0 + 40.0 * i
		var kiri := Vector2(x, -1.5)
		var kanan := Vector2(x, 1.5)
		var naik := datar * (2.0 / -_arah.y)
		for k in RUAS.size():
			var s: Array = [[kiri, kiri + naik], [kanan, kanan + naik], [kiri + naik, kanan + naik]][mini(k, 2)]
			_garis[i * RUAS.size() + k] = Vector4(s[0].x, s[0].y, s[1].x, s[1].y)
		_petak(i, 2, 1.0, kiri, 0.0, [])

## jenis: 0 badan, 1 bola, 2 gawang. tetangga: nomor badan yang bayangannya mungkin bertumpuk dan digambar lebih dulu.
func _petak(i: int, jenis: int, kuat: float, kaki: Vector2, dasar: float, tetangga: Array) -> void:
	var k := i * 12
	_isi[k] = i
	_isi[k + 4] = tetangga[0] if tetangga.size() > 0 else -1
	_isi[k + 8] = tetangga[1] if tetangga.size() > 1 else -1
	_isi[k + 1] = tetangga[2] if tetangga.size() > 2 else -1
	_isi[k + 5] = kuat
	_isi[k + 9] = jenis
	_isi[k + 2] = kaki.x
	_isi[k + 10] = kaki.y
	_isi[k + 7] = dasar

func _gambar_utuh() -> void:
	var kam := get_viewport().get_camera_3d()
	var mata := kam.global_position if kam != null else Vector3.ZERO
	var datar := Vector2(_arah.x, _arah.z)
	var rebah := datar / -_arah.y      # geseran bayangan tiap meter tinggi
	var lurus := datar.normalized()
	var u := PackedVector3Array()
	u.resize(TITIK.size())
	var d := PackedVector2Array()
	d.resize(TITIK.size())
	var letak := PackedVector2Array()      # kaki tiap badan, searah dan melintang bayangan
	var n := 2
	for it in _sk:
		var sk: Skeleton3D = it[0]
		if n >= BADAN - 1:
			break
		if not sk.is_visible_in_tree():
			continue
		var g := sk.get_global_transform_interpolated()
		if Vector2(g.origin.x - mata.x, g.origin.z - mata.z).length_squared() > JANGKAU * JANGKAU:
			continue
		var dasar: float = (it[2] as Node3D).position.y
		g.origin.y -= dasar
		for i in TITIK.size():
			u[i] = g * sk.get_bone_global_pose(it[1][i]).origin
		u[2] += (u[2] - u[1]).normalized() * 0.09      # tulang kepala ada di pangkal tengkorak
		u[5].y = maxf(u[5].y - 0.075, 0.0)
		u[8].y = maxf(u[8].y - 0.075, 0.0)
		for i in TITIK.size():
			d[i] = Vector2(u[i].x, u[i].z) + rebah * maxf(u[i].y, 0.0)
		var j := n * RUAS.size()
		for r in RUAS:
			var a := d[r[0]]
			var b := d[r[1]]
			if r[0] == r[1]:      # kepala: lonjong menurut miringnya cahaya
				a -= rebah * 0.07
				b += rebah * 0.05
			_garis[j] = Vector4(a.x, a.y, b.x, b.y)
			j += 1
		var injak := u[5] if u[5].y < u[8].y else u[8]
		var kaki := Vector2(injak.x, injak.z)
		_petak(n, 0, 1.0, kaki, dasar, _dekat(letak, Vector2(kaki.dot(lurus), kaki.cross(lurus))))
		n += 1
	if _bola.visible:
		var alas: float = _bola.get("alas") if "alas" in _bola else 0.0
		var b: Vector3 = _bola.get_global_transform_interpolated().origin
		var q := Vector2(b.x, b.z)
		var p := q + rebah * maxf(b.y, 0.0)
		for k in RUAS.size():
			_garis[n * RUAS.size() + k] = Vector4(p.x - rebah.x * 0.09, p.y - rebah.y * 0.09, p.x + rebah.x * 0.05, p.y + rebah.y * 0.05)
		_petak(n, 1, clampf(1.0 - b.y * 0.1, 0.0, 1.0), q, alas, _dekat(letak, Vector2(p.dot(lurus), p.cross(lurus))))
		n += 1
	multimesh.visible_instance_count = n
	multimesh.buffer = _isi
	_utuh.set_shader_parameter("ruas", _garis)

## Paling banyak tiga badan yang sudah digambar dan bayangannya bisa bertumpuk dengan badan di s, yang paling rapat dulu.
func _dekat(letak: PackedVector2Array, s: Vector2) -> Array:
	var l := []
	for i in letak.size():
		var g := (letak[i] - s).abs()
		if g.y < 1.5 and g.x < 4.4:
			l.append([g.y * 2.0 + g.x, i + 2])
	letak.append(s)
	if l.size() > 1:
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return l.slice(0, 3).map(func(x: Array) -> int: return x[1])

## Malam: tiap tiang sorot satu lapis bayangan.
func _empat_tiang(l: Array) -> void:
	var di := PackedVector3Array(l.map(func(x: Array) -> Vector3: return x[0]))
	var ke := PackedVector3Array(l.map(func(x: Array) -> Vector3: return x[1]))
	var mi: MultiMeshInstance3D = self
	for i in 4:
		if mi == null:
			mi = MultiMeshInstance3D.new()
			mi.multimesh = multimesh
			mi.custom_aabb = custom_aabb
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mi)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/bayang_sorot.gdshader")
		mat.render_priority = -6 + i
		mat.set_shader_parameter("ke", i)
		mat.set_shader_parameter("lampu", di)
		mat.set_shader_parameter("bidik", ke)
		mi.material_override = mat
		mi = null

var _n := 0
var _dasar := 0.0          # tinggi lantai yang diinjak pemilik ruas ini
func _ruas(a: Vector3, b: Vector3, r: float) -> void:
	if _gedung:
		var k := _n * 16
		_isi[k] = a.x
		_isi[k + 4] = a.y
		_isi[k + 8] = a.z
		_isi[k + 1] = b.x
		_isi[k + 5] = b.y
		_isi[k + 9] = b.z
		_isi[k + 2] = r
		_isi[k + 10] = 1.0
		_n += 1
		return
	var d := _arah
	var qa := Vector2(a.x, a.z) - Vector2(d.x, d.z) * (maxf(a.y, 0.0) / d.y)
	var qb := Vector2(b.x, b.z) - Vector2(d.x, d.z) * (maxf(b.y, 0.0) / d.y)
	if a == b:      # bola dan kepala: lonjong menurut miringnya cahaya
		var v := Vector2(d.x, d.z) * (r / -d.y) * 0.8
		qa -= v
		qb += v
	var t := (qa + qb) * 0.5
	var u := qb - qa
	var l := u.length()
	u = u / l if l > 0.001 else Vector2.RIGHT
	var tinggi := minf(a.y, b.y)
	r += 0.03      # ruang untuk tepi yang halus
	var s := l * 0.5 + r
	var i := _n * 16
	_isi[i] = u.x * s
	_isi[i + 2] = -u.y * r
	_isi[i + 3] = t.x
	_isi[i + 5] = 1.0
	_isi[i + 7] = _dasar + 0.022 - 0.0012 * float((_n - 6) % RUAS.size() if _n >= 6 else _n)      # ruas berikutnya sedikit di bawah, supaya tumpukannya tidak dobel gelap
	_isi[i + 8] = u.y * s
	_isi[i + 10] = u.x * r
	_isi[i + 11] = t.y
	_isi[i + 12] = s / r
	_isi[i + 13] = r
	_isi[i + 14] = clampf(1.0 - tinggi * 0.1, 0.0, 1.0)
	_n += 1

func _process(_dt: float) -> void:
	# HP lemah hemat prosesor: bayangan kapsul cukup 30 kali per detik,
	# gerak pemainnya sendiri tetap per bingkai dan tidak patah.
	_lewat = not _lewat
	if _lewat and Rupa.hemat_cpu:
		return
	if _utuh != null:
		_gambar_utuh()
		return
	_n = _tetap
	var u := PackedVector3Array()
	u.resize(TITIK.size())
	for it in _sk:
		var sk: Skeleton3D = it[0]
		if not sk.is_visible_in_tree():
			for i in RUAS.size():
				_isi[_n * 16 + (10 if _gedung else 14)] = 0.0
				_n += 1
			continue
		var g := sk.get_global_transform_interpolated()
		_dasar = (it[2] as Node3D).position.y
		g.origin.y -= _dasar
		for i in TITIK.size():
			u[i] = g * sk.get_bone_global_pose(it[1][i]).origin
		var leher := u[2] - u[1]
		u[2] += leher.normalized() * 0.09      # tulang kepala ada di pangkal tengkorak
		u[1] += leher * 0.6                    # cahaya rendah merentangkan celah: badan dan kaki dipanjangkan sampai bersambung
		u[5].y = maxf(u[5].y - 0.075, 0.0)
		u[8].y = maxf(u[8].y - 0.075, 0.0)
		for r in RUAS:
			_ruas(u[r[0]], u[r[1]], r[2])
	_dasar = _bola.get("alas") if "alas" in _bola else 0.0
	var b: Vector3 = _bola.get_global_transform_interpolated().origin
	_ruas(b, b, 0.10)
	if not _bola.visible:      # tersimpan di tas (Jelajah Kampung)
		_isi[(_n - 1) * 16 + (10 if _gedung else 14)] = 0.0
	multimesh.buffer = _isi
