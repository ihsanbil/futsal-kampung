extends RefCounted
## Warung, gerobak, hewan ternak, pohon, dan perabot kampung karya chalidade (github.com/chalidade/character-3d, boleh dipakai asal
## ditulis kreditnya), diringankan tools/aset_kampung.py ke assets/kampung. Muka tiap model menghadap +z, titik nolnya di tanah.

const DIR := "res://assets/kampung/"

static var _bahan := {}
static var _denah := {}
static var _mesh := {}

static func ada(n: String) -> bool:
	return ResourceLoader.exists(DIR + n + ".gltf")

static func bahan(n: String) -> Material:
	if _bahan.has(n):
		return _bahan[n]
	var b: Material
	if n == "kaca":
		var s := StandardMaterial3D.new()
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.vertex_color_use_as_albedo = true
		s.albedo_color = Color(1, 1, 1, 0.9)
		s.roughness = 0.08
		s.metallic_specular = 0.7
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		b = s
	else:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/warga3d_daun.gdshader" if n == "daun" else "res://shaders/warga3d.gdshader")
		m.set_shader_parameter("susun", load(DIR + ("daun.png" if n == "daun" else "susun.jpg")))
		if n == "pohon":
			m.set_shader_parameter("goyang", 0.09)
		b = m
	_bahan[n] = b
	return b

static func mesh(n: String) -> Mesh:
	if _mesh.has(n):
		return _mesh[n]
	var p := DIR + n + ".gltf"
	var s: Node = ((ResourceLoader.load_threaded_get(p) if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(p)) as PackedScene).instantiate()
	var mi: MeshInstance3D = s if s is MeshInstance3D else s.find_children("*", "MeshInstance3D", true, false)[0]
	var m: ArrayMesh = mi.mesh
	s.free()
	for i in m.get_surface_count():
		if m.surface_get_material(i) == null:
			m.surface_set_material(i, bahan(m.surface_get_name(i)))
	_mesh[n] = m
	return m

static func _isi(n: String) -> Dictionary:
	if _denah.is_empty():
		_denah = JSON.parse_string(FileAccess.get_file_as_string(DIR + "denah.json"))
	return _denah.get(n, {})

## Tembok yang tidak bisa ditembus: [x0, x1, z0, z1, tinggi] menurut titik nol modelnya.
static func tembok(n: String) -> Array:
	return _isi(n).get("kotak", [])

## Tapaknya: letak tengah menurut titik nol model, dan ukurannya (x lebar, y dalam).
static func tapak(n: String) -> Rect2:
	var b: Array = _isi(n)["batas"]
	return Rect2(b[0], b[2], b[1] - b[0], b[3] - b[2])

static func tinggi(n: String) -> float:
	return _isi(n)["batas"][4]

## Dari tengah tapak di tanah ke titik nol model. Lantai semennya dibenamkan sampai tersisa sejengkal, supaya kaki orang tidak tenggelam di dalamnya.
static func geser(n: String) -> Vector3:
	var c := tapak(n).get_center()
	var l: Array = _isi(n)["lantai"]
	return Vector3(-c.x, -maxf(0.0, float(l[0][4]) - 0.035) if not l.is_empty() else 0.0, -c.y)

## Kotak padatnya siap pakai: [[letak, ukuran], ...] di dunia `t` (t = titik nol model).
static func padat(n: String, t: Transform3D) -> Array:
	var o := []
	for k in tembok(n):
		var u := Vector3(k[1] - k[0], k[4], k[3] - k[2])
		if u.y > 0.24:
			o.append([t * Transform3D(Basis.IDENTITY, Vector3(k[0] + u.x * 0.5, u.y * 0.5, k[2] + u.z * 0.5)), u])
	return o

## Meminta semua modelnya dimuat di belakang layar. Di mesin uji tanpa layar tidak: gudang mesh tiruannya
## rusak kalau diisi dari dua jalur sekaligus (penggambar aslinya aman), jadi di sana dimuat saat dibutuhkan.
static func siapkan(nama: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for n in nama:
		if not _mesh.has(n):
			ResourceLoader.load_threaded_request(DIR + n + ".gltf")

## Sejauh apa digambar: yang kecil cukup dekat, yang setinggi pohon sampai jauh.
static func jarak(n: String) -> float:
	var u := maxf(tapak(n).size.x, tinggi(n))
	return clampf(u * 24.0, 26.0, 150.0) * [0.75, 1.0, 1.25][clampi(Settings.quality, 0, 2)]

static func simpul(n: String, t: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(n)
	mi.transform = t
	mi.visibility_range_end = jarak(n)
	mi.visibility_range_end_margin = 4.0
	mi.lod_bias = [0.45, 0.8, 1.3][clampi(Settings.quality, 0, 2)]
	return mi

static func lupakan() -> void:
	_bahan.clear()
	_mesh.clear()
	_denah.clear()
