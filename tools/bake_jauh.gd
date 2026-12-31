extends Node
## Menyiapkan potongan badan versi kamera laga: titiknya sedikit dan bentuk wajahnya sudah menyatu.
## Jalankan setiap pemain.glb atau perlengkapan.glb berubah:
##   xvfb-run godot --path . --rendering-method gl_compatibility res://tools/bake_jauh.tscn
## (tanpa --headless: bentuk wajah hanya bisa dibaca lewat penggambar sungguhan)
## Hasilnya assets/jauh.res: nama potongan -> daftar [nama bahan, larik permukaan, letak kain saat diam (kaus dan celana saja)]. rupa.gd menggabungkannya jadi satu
## permukaan per pemain, jadi satu pemain cukup sekali dihitung dan sekali digambar.

const Rupa = preload("res://scripts/rupa.gd")
const OUT := "res://assets/jauh.res"
# segitiga paling sedikit; badan dan sepatu sepersepuluh, perlengkapan sepertiga
const PALING := {"Kepala": 1000, "Mata": 60}
const RAPI := {"Kepala": 2400, "Mata": 60}      # setelan Sedang ke atas
var _rapi := false
var _sasaran := {}       # nama bahan -> paling sedikit segitiga (bake_warga_jauh.gd)
var _penuh := false      # Tinggi dan Ultra: bentuk asli, tidak dipangkas

func _ready() -> void:
	var r := Resource.new()
	r.set_meta("potong", _semua())
	_rapi = true
	r.set_meta("rapi", _semua())
	_penuh = true
	r.set_meta("penuh", _semua())
	print("simpan: ", error_string(ResourceSaver.save(r, OUT, ResourceSaver.FLAG_COMPRESS)))
	get_tree().quit()

func _semua() -> Dictionary:
	var hasil := {}
	var total := 0
	for f in ["res://assets/pemain.glb", "res://assets/perlengkapan.glb"]:
		var n: Node = load(f).instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var nama := String(mi.name)
			if nama in ["Rinci", "Sepatu"] or mi.mesh.get_surface_count() == 0:
				continue
			if nama == "Kepala":
				for i in Rupa.WAJAH.size():
					hasil["Kepala%d" % i] = _potong(mi.mesh, nama, Rupa.WAJAH[i])
				hasil["KepalaGempal"] = _potong(mi.mesh, nama, Rupa.WAJAH_GEMPAL)
			else:
				hasil[nama] = _potong(mi.mesh, nama, [])
		n.free()
	var sp: Node = load("res://assets/sepatu.glb").instantiate()      # sudah dibuat dalam tiga kerapatan oleh tools/bikin_sepatu.py
	var utuh := _penuh
	_penuh = true
	for i in Rupa.BENTUK_SEPATU.size():
		hasil["Sepatu%d" % i] = _potong((sp.find_child("Sepatu%d_%s" % [i, "sedang" if utuh else "jauh"], true, false) as MeshInstance3D).mesh, "Sepatu", [])
	_penuh = utuh
	sp.free()
	for k in hasil:
		var s := ""
		for p in hasil[k]:
			total += (p[1][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			s += " %s %d titik %d segitiga" % [p[0], p[1][Mesh.ARRAY_VERTEX].size(), p[1][Mesh.ARRAY_INDEX].size() / 3]
		print(k, ":", s)
	print("semua: ", total, " titik")
	return hasil

## Kulit di balik jersey dan celana dibuang: dari jauh ia hanya bisa menembus kain dan jadi bercak. Disisakan sedikit di dalam lubang lengan dan celana.
func _buang_tertutup(mesh: ArrayMesh, a: Array, idx: PackedInt32Array) -> PackedInt32Array:
	var kain := PackedVector3Array()
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name in ["Jersey", "Celana"]:
			var k := mesh.surface_get_arrays(i)
			for t in k[Mesh.ARRAY_INDEX]:
				kain.append(k[Mesh.ARRAY_VERTEX][t])
	var tm := TriangleMesh.new()
	tm.create_from_faces(kain)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tampak := PackedVector3Array()
	var tutup := {}
	for t in idx:
		if tutup.has(t):
			continue
		var p := tm.intersect_ray(v[t] - nm[t] * 0.004, nm[t])
		tutup[t] = not p.is_empty() and (p["position"] as Vector3).distance_to(v[t]) < 0.07
		if not tutup[t]:      # menonjol sedikit keluar dari kain: kainnya ada tepat di bawah titik ini
			p = tm.intersect_ray(v[t] + nm[t] * 0.004, -nm[t])
			tutup[t] = not p.is_empty() and (p["position"] as Vector3).distance_to(v[t]) < 0.018
		if not tutup[t]:
			tampak.append(v[t])
	for t in tutup:
		if tutup[t]:
			for q in tampak:
				if q.distance_squared_to(v[t]) < 0.045 * 0.045:
					tutup[t] = false
					break
	var out := PackedInt32Array()
	for k in range(0, idx.size(), 3):
		if not (tutup[idx[k]] and tutup[idx[k + 1]] and tutup[idx[k + 2]]):
			out.append_array([idx[k], idx[k + 1], idx[k + 2]])
	print("   kulit tertutup kain dibuang: %d dari %d segitiga" % [(idx.size() - out.size()) / 3, idx.size() / 3])
	return out

func _potong(mesh: ArrayMesh, nama: String, wajah: Array) -> Array:
	var out := []
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		var letak = a[Mesh.ARRAY_CUSTOM0]      # hanya kaus dan celana: letak kain saat diam
		a[Mesh.ARRAY_CUSTOM0] = null
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var besar := nama.begins_with("Badan")
		var tuju: int = (RAPI if _rapi else PALING).get(nama, idx.size() / ((24 if _rapi else 54) if besar else (7 if _rapi and nama.get_slice("_", 0) not in ["Telapak", "Sarung", "Kaus", "Handuk"] else 9)))      # lapisan tipis tetap rapat supaya kulit tidak menembus
		var bahan := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) != null else nama
		if bahan == "Celana":
			tuju = idx.size() / (9 if _rapi else 12)      # paha di bawahnya mudah menembus
		if _sasaran.has(bahan):
			tuju = _sasaran[bahan]
		if _penuh:      # lekuk kaus dan kulit yang sangat rapat hanya perlu di menu
			tuju = idx.size() * (0.13 if nama.begins_with("Badan") else 0.2)
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		im.generate_lods(60.0, 0.0, [])
		for l in (0 if _penuh and idx.size() < 18000 else im.get_surface_lod_count(0)):
			var li := im.get_surface_lod_indices(0, l)
			if li.size() / 3 >= tuju:
				idx = li
		if nama.begins_with("Badan") and bahan == "Kulit":
			idx = _buang_tertutup(mesh, a, idx)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		if not wajah.is_empty():
			assert(mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED)
			var b := mesh.surface_get_blend_shape_arrays(i)
			var v0 := v.duplicate()
			var n0 := nm.duplicate()
			for w in range(0, wajah.size(), 2):
				if wajah[w] in Rupa.BUKAN_GESERAN:
					continue
				var k := -1
				for j in mesh.get_blend_shape_count():
					if mesh.get_blend_shape_name(j) == wajah[w]:
						k = j
				for t in v.size():
					v[t] += (b[k][Mesh.ARRAY_VERTEX][t] - v0[t]) * float(wajah[w + 1])
					nm[t] += (b[k][Mesh.ARRAY_NORMAL][t] - n0[t]) * float(wajah[w + 1])
		# hanya titik yang masih dipakai
		var peta := {}
		var asal := PackedInt32Array()
		var ix := PackedInt32Array()
		for t in idx:
			if not peta.has(t):
				peta[t] = asal.size()
				asal.append(t)
			ix.append(peta[t])
		var o := []
		o.resize(Mesh.ARRAY_MAX)
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var ot := PackedFloat32Array()
		var u := PackedVector2Array()
		var u2 := PackedVector2Array()
		var c := PackedColorArray()
		var bn := PackedInt32Array()
		var bw := PackedFloat32Array()
		var lt := PackedVector3Array()
		var per: int = a[Mesh.ARRAY_BONES].size() / v.size()
		assert(per == 4)
		for t in asal:
			ov.append(v[t])
			on.append(nm[t].normalized())
			for q in 4:
				ot.append(a[Mesh.ARRAY_TANGENT][t * 4 + q] if a[Mesh.ARRAY_TANGENT] != null else [1.0, 0.0, 0.0, 1.0][q])
				bn.append(a[Mesh.ARRAY_BONES][t * 4 + q])
				bw.append(a[Mesh.ARRAY_WEIGHTS][t * 4 + q])
			u.append(a[Mesh.ARRAY_TEX_UV][t] if a[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO)
			u2.append(a[Mesh.ARRAY_TEX_UV2][t] if a[Mesh.ARRAY_TEX_UV2] != null else Vector2.ZERO)
			lt.append(Vector3(letak[t * 4], letak[t * 4 + 1], letak[t * 4 + 2]) if letak != null else Vector3.ZERO)
			c.append(a[Mesh.ARRAY_COLOR][t] if a[Mesh.ARRAY_COLOR] != null else Color.WHITE)
		o[Mesh.ARRAY_VERTEX] = ov
		o[Mesh.ARRAY_NORMAL] = on
		o[Mesh.ARRAY_TANGENT] = ot
		o[Mesh.ARRAY_TEX_UV] = u
		o[Mesh.ARRAY_TEX_UV2] = u2
		o[Mesh.ARRAY_COLOR] = c
		o[Mesh.ARRAY_BONES] = bn
		o[Mesh.ARRAY_WEIGHTS] = bw
		o[Mesh.ARRAY_INDEX] = ix
		out.append([bahan, o] + ([lt] if letak != null else []))
	return out
