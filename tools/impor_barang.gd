@tool
extends EditorScenePostImport
## Dijalankan Godot tiap kali barang di assets/barang diimpor. Barang yang tersusun dari ratusan keping kecil (jari-jari, daun, kabel)
## tidak bisa disederhanakan cara biasa, jadi versi jauhnya dibuat di sini: titik yang berdekatan disatukan per petak kecil.

const PETAK := [0.012, 0.025, 0.05, 0.1]      # bagian dari panjang barangnya

func _post_import(scene: Node) -> Object:
	for mi: MeshInstance3D in ([scene] if scene is MeshInstance3D else []) + scene.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = ringan(mi.mesh)
	return scene

static func ringan(me: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.resource_name = me.resource_name
	var isi: Array = me.get("_surfaces")
	var panjang := me.get_aabb().size.length()
	for k in me.get_surface_count():
		var a := me.surface_get_arrays(k)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var lod := {}
		var asli: Array = isi[k].get("lods", [])
		var lebar: int = 2 if isi[k]["vertex_count"] <= 65536 else 4
		for i in range(0, asli.size(), 2):
			var b: PackedByteArray = asli[i + 1]
			var x := PackedInt32Array()
			x.resize(b.size() / lebar)
			for j in x.size():
				x[j] = b.decode_u16(j * 2) if lebar == 2 else b.decode_u32(j * 4)
			lod[asli[i]] = x
		var terkecil: int = asli[-1].size() / lebar if not asli.is_empty() else ix.size()
		if ix.size() > 900 and terkecil > ix.size() * 0.2:
			lod = _petak(a, ix, panjang)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lod, me.surface_get_format(k) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(k, me.surface_get_material(k))
		out.surface_set_name(k, me.surface_get_name(k))
	return out

static func _petak(a: Array, ix: PackedInt32Array, panjang: float) -> Dictionary:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv = a[Mesh.ARRAY_TEX_UV]
	var lod := {}
	var lalu := ix.size()
	for p: float in PETAK:
		var s: float = panjang * p
		var wakil := {}
		var ke := PackedInt32Array()
		ke.resize(v.size())
		for i in v.size():
			var q := Vector3i((v[i] / s).floor())
			var kunci := [q, Vector2i((uv[i] * 5.0).floor()) if uv != null else Vector2i.ZERO]
			if not wakil.has(kunci):
				wakil[kunci] = i
			ke[i] = wakil[kunci]
		var baru := PackedInt32Array()
		var ada := {}
		for t in range(0, ix.size(), 3):
			var x := ke[ix[t]]
			var y := ke[ix[t + 1]]
			var z := ke[ix[t + 2]]
			if x == y or y == z or x == z:
				continue
			var urut := [x, y, z]
			urut.sort()
			if ada.has(urut):
				continue
			ada[urut] = true
			baru.append_array([x, y, z])
		if baru.size() < lalu * 0.75 and baru.size() >= 36:
			lod[s * 0.5] = baru
			lalu = baru.size()
	return lod
