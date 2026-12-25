extends MultiMeshInstance3D
## Bayangan murah untuk OpenGL dan kualitas rendah. Bayangan asli memaksa seluruh lapangan digambar dua kali; di sini tiap
## badan jadi sepuluh kapsul yang mengikuti tulang, dijatuhkan ke lantai menurut arah cahaya, dan semuanya sekali gambar.

const Medan = preload("res://scripts/medan.gd")
const TITIK := ["pelvis", "neck_01", "Head", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]
# dari titik, ke titik, tebal (meter)
const RUAS := [[0, 1, 0.18], [2, 2, 0.12], [3, 4, 0.095], [6, 7, 0.095], [4, 5, 0.06], [7, 8, 0.06], [9, 10, 0.055], [12, 13, 0.055], [10, 11, 0.042], [13, 14, 0.042]]

var _bola: Node3D
var _sk := []              # [Skeleton3D, PackedInt32Array]
var _isi := PackedFloat32Array()
var _arah := Vector3(0, -1, 0)
var _tajam := true         # satu matahari atau lampu sorot; di gedung bayangannya menyebar
var _lampu := false        # malam: cahaya dari tiang sorot, arahnya beda di tiap tempat
var _tetap := 0            # banyaknya ruas gawang, tidak pernah berubah
var _gedung := false       # empat deret lampu: letaknya dihitung kartu grafis (bayang_lampu.gdshader)

static func perlu() -> bool:
	return Settings.bayangan == 1 or (Settings.bayangan == 2 and RenderingServer.get_current_rendering_method() == "gl_compatibility")

func siapkan(model: Array, bola: Node3D, venue: String) -> void:
	_bola = bola
	var luar := venue.begins_with("gang")
	_gedung = not luar
	_lampu = venue == "gang_malam"
	_tajam = luar
	_arah = Basis.from_euler(Vector3(-27, 72, 0) * PI / 180.0) * Vector3.FORWARD if venue == "gang" else Vector3(0.12, -1.0, -0.16)
	for p in model:
		var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
		var id := PackedInt32Array()
		for n in TITIK:
			id.append(sk.find_bone(n))
		_sk.append([sk, id])
	var mat := ShaderMaterial.new()
	mat.render_priority = -2
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	if _gedung:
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
	else:
		var petak := PlaneMesh.new()
		petak.size = Vector2(2, 2)
		petak.subdivide_width = 5
		mat.shader = preload("res://shaders/bayang.gdshader") if venue == "gang" else preload("res://shaders/bayang_lembut.gdshader")
		mat.set_shader_parameter("medan", 1.0)
		mat.set_shader_parameter("pekat", 0.6 if venue == "gang" else 0.42)
		petak.material = mat
		multimesh.mesh = petak
	multimesh.instance_count = 6 + _sk.size() * RUAS.size() + 1
	custom_aabb = AABB(Vector3(-24, -1, -14), Vector3(48, 4, 28))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_isi.resize(multimesh.instance_count * 16)
	for x in [-20.0, 20.0]:
		_ruas(Vector3(x, 0, -1.5), Vector3(x, 2, -1.5), 0.04)
		_ruas(Vector3(x, 0, 1.5), Vector3(x, 2, 1.5), 0.04)
		_ruas(Vector3(x, 2, -1.5), Vector3(x, 2, 1.5), 0.04)
	_tetap = _n

var _n := 0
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
	if _lampu:
		d = (a - Vector3(clampf(a.x, -16.5, 16.5) * 0.8, 7.8, -12.0)).normalized()
		d.y = minf(d.y, -0.35)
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
	r += 0.03 if _tajam else 0.05 + 0.07 * clampf(tinggi, 0.0, 1.5)      # ruang untuk tepi yang halus; lampu banyak: makin tinggi makin menyebar
	var s := l * 0.5 + r
	var i := _n * 16
	_isi[i] = u.x * s
	_isi[i + 2] = -u.y * r
	_isi[i + 3] = t.x
	_isi[i + 5] = 1.0
	_isi[i + 7] = 0.022 - 0.0012 * float((_n - 6) % RUAS.size() if _n >= 6 else _n)      # ruas berikutnya sedikit di bawah, supaya tumpukannya tidak dobel gelap
	_isi[i + 8] = u.y * s
	_isi[i + 10] = u.x * r
	_isi[i + 11] = t.y
	_isi[i + 12] = s / r
	_isi[i + 13] = r
	_isi[i + 14] = clampf(1.0 - tinggi * 0.1, 0.0, 1.0) if _tajam or r > 0.2 else clampf(1.0 - tinggi * 0.7, 0.12, 1.0)
	_n += 1

func _process(_dt: float) -> void:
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
		for i in TITIK.size():
			u[i] = g * sk.get_bone_global_pose(it[1][i]).origin
		u[2] += (u[2] - u[1]).normalized() * 0.09      # tulang kepala ada di pangkal tengkorak
		for r in RUAS:
			_ruas(u[r[0]], u[r[1]], r[2])
	var b: Vector3 = _bola.get_global_transform_interpolated().origin
	_ruas(b, b, 0.10)
	multimesh.buffer = _isi
