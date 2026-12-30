extends "res://tools/bake_jauh.gd"
## Versi jauh badan warga: celana panjang, rok, kerudung, dan kepala anak. Tanpa ini semua titik badan warga
## tetap dihitung walau tingginya cuma beberapa piksel.
## Jalankan sesudah tools/bake_warga.gd:
##   xvfb-run godot --path . --rendering-method gl_compatibility res://tools/bake_warga_jauh.tscn

const Warga = preload("res://scripts/warga.gd")

func _ready() -> void:
	var r := Resource.new()
	for it in [["potong", false], ["rapi", true]]:
		_rapi = it[1]
		_sasaran = {"Celana": 1500, "Kerudung": 900, "Jersey": 2000} if _rapi else {"Celana": 1500, "Kerudung": 450, "Jersey": 1000}
		var hasil := {}
		var isi: Dictionary = load(Warga.BAKE).get_meta("badan")
		for n: String in isi:
			var me: ArrayMesh = isi[n]
			if n == "kerudung":
				var a := _potong(me, "Kerudung", [])
				a[0][1] = _lubangi(a[0][1])
				hasil[n] = a
			else:
				hasil[n] = _potong(me, "Badan" + n, [])
				_masukkan(hasil[n])
		var g: Node = load("res://assets/pemain.glb").instantiate()
		hasil["KepalaAnak"] = _potong((g.find_child("Kepala", true, false) as MeshInstance3D).mesh, "Kepala", ["anak", 1.0])
		g.free()
		for k in hasil:
			print(it[0], " ", k, ": ", hasil[k].map(func(p: Array) -> String: return "%s %d titik %d segitiga" % [p[0], p[1][Mesh.ARRAY_VERTEX].size(), p[1][Mesh.ARRAY_INDEX].size() / 3]))
		r.set_meta(it[0], hasil)
	print("simpan: ", error_string(ResourceSaver.save(r, Rupa.JAUH_WARGA, ResourceSaver.FLAG_COMPRESS)))
	get_tree().quit()

## Kulit yang tersisa di balik kain digeser sedikit ke dalam. Kainnya sekarang jarang titiknya, jadi mudah tertembus.
func _masukkan(isi: Array) -> void:
	var kain := PackedVector3Array()
	var kulit := []
	for p in isi:
		if p[0] == "Kulit":
			kulit = p[1]
			continue
		for t in p[1][Mesh.ARRAY_INDEX]:
			kain.append(p[1][Mesh.ARRAY_VERTEX][t])
	var tm := TriangleMesh.new()
	tm.create_from_faces(kain)
	var v: PackedVector3Array = kulit[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = kulit[Mesh.ARRAY_NORMAL]
	var geser := 0
	for i in v.size():
		var p := tm.intersect_ray(v[i] - n[i] * 0.02, n[i])
		if not p.is_empty() and (p["position"] as Vector3).distance_to(v[i]) < 0.06:
			v[i] -= n[i] * 0.018
			geser += 1
	kulit[Mesh.ARRAY_VERTEX] = v
	print("   kulit di balik kain: %d dari %d titik" % [geser, v.size()])

## Lubang muka: dari dekat dipotong shader (warga.gd TUDUNG), dari jauh cukup segitiganya dibuang.
func _lubangi(a: Array) -> Array:
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var lb := lubang_muka()
	var ix := PackedInt32Array()
	var lama: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for k in range(0, lama.size(), 3):
		var t := (u[lama[k]] + u[lama[k + 1]] + u[lama[k + 2]]) / 3.0
		var muka := u2[lama[k]].x > 0.0 and u2[lama[k + 1]].x > 0.0 and u2[lama[k + 2]].x > 0.0
		if not (muka and ((t - Vector2(lb.x, lb.y)) / Vector2(lb.z, lb.w)).length_squared() < 1.0):
			ix.append_array([lama[k], lama[k + 1], lama[k + 2]])
	a[Mesh.ARRAY_INDEX] = ix
	return a

func lubang_muka() -> Vector4:
	return Vector4(0.0, 1.655, 0.059, 0.09)
