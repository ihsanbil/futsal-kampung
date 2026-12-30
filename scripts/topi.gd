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
	t.free()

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
	var r := sk.get_node_or_null("Rambut")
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
