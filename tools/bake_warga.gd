extends Node
## Menjahit badan warga (celana panjang, rok, kerudung) sekali saja, lengkap dengan versi sederhananya untuk jarak jauh.
## Jalankan setiap pemain.glb, perlengkapan.glb, atau jahitan di warga.gd berubah:
##   xvfb-run godot --path . --rendering-method gl_compatibility res://tools/bake_warga.tscn
## Hasilnya assets/warga.res, dibaca warga.gd _jadi_bake.

const Rupa = preload("res://scripts/rupa.gd")
const Warga = preload("res://scripts/warga.gd")
const Pemain = preload("res://scripts/player.gd")

func _ready() -> void:
	var m: Node3D = Pemain.MODEL.instantiate()
	add_child(m)
	Pemain.dandani(m, {"Jersey": Color.WHITE, "Aksen": Color.WHITE, "Celana": Color.WHITE, "Kaos kaki": Color.WHITE, "Motif": 0, "Tampil": {}}, 0)      # mengisi Rupa._alat
	var badan := m.find_child("Badan", true, false) as MeshInstance3D
	var kaus := m.find_child("Kaus", true, false) as MeshInstance3D
	var isi := {}
	for i in 3:
		var u: String = Rupa.UKURAN[i]
		var b: Mesh = badan.mesh if u == "" else Rupa._alat["Badan" + u]
		var k: Mesh = kaus.mesh if u == "" else Rupa._alat["Kaus" + u]
		isi[u + "_celana"] = _ringan(Warga._bercelana(b, k, false))
		if i == 2:      # hanya badan ramping yang ber-rok
			isi[u + "_rok"] = _ringan(Warga._bercelana(b, k, true))
	isi["kerudung"] = _ringan(Warga._kerudung())
	var r := Resource.new()
	r.set_meta("badan", isi)
	print("simpan: ", error_string(ResourceSaver.save(r, Warga.BAKE, ResourceSaver.FLAG_COMPRESS)))
	get_tree().quit()

func _ringan(me: Mesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for k in me.get_surface_count():
		var asal := me.surface_get_material(k)
		var a := me.surface_get_arrays(k)
		# titik yang tidak dipakai lagi (kulit kaki di balik celana) dibuang
		var satu := ArrayMesh.new()
		satu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Warga._format(me, k))
		a = _padatkan(satu.surface_get_arrays(0))
		var bahan: StandardMaterial3D = null
		if asal != null:      # namanya dipakai warga.gd untuk memilih kain
			bahan = StandardMaterial3D.new()
			bahan.resource_name = asal.resource_name
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, bahan, "", Warga._format(me, k))
	im.generate_lods(60.0, 25.0, [])
	for k in im.get_surface_count():
		var s := ""
		for l in im.get_surface_lod_count(k):
			s += " %d" % (im.get_surface_lod_indices(k, l).size() / 3)
		print("  ", im.get_surface_material(k).resource_name if im.get_surface_material(k) != null else "-", " ", im.get_surface_arrays(k)[Mesh.ARRAY_INDEX].size() / 3, " jauh:", s)
	return im.get_mesh()

func _padatkan(a: Array) -> Array:
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var peta := PackedInt32Array()
	peta.resize(n)
	peta.fill(-1)
	var asal := PackedInt32Array()
	for i in ix.size():
		if peta[ix[i]] < 0:
			peta[ix[i]] = asal.size()
			asal.append(ix[i])
		ix[i] = peta[ix[i]]
	for j in Mesh.ARRAY_MAX:
		if a[j] == null or j == Mesh.ARRAY_INDEX:
			continue
		var per: int = a[j].size() / n
		var baru = a[j].duplicate()
		baru.resize(asal.size() * per)
		for i in asal.size():
			for q in per:
				baru[i * per + q] = a[j][asal[i] * per + q]
		a[j] = baru
	a[Mesh.ARRAY_INDEX] = ix
	return a
