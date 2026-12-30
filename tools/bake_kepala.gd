extends "res://tools/bake_warga_jauh.gd"
## Versi jauh kepala di folder Rupa.KEPALA: 20 resep wajah, gempal, anak, bandana, dan kerudung, tiap mutu dari jaringnya sendiri.
## Hasilnya ikut di folder itu dan tidak masuk GitHub. Jalankan setiap kepala.glb di sana berubah:
##   xvfb-run godot --path . --rendering-method gl_compatibility res://tools/bake_kepala.tscn

const JARING := {"potong": "KepalaJauh", "rapi": "KepalaRapi", "penuh": "KepalaTinggi"}

func _ready() -> void:
	var kb: Dictionary = Rupa.kepala_baru()
	if kb.is_empty():
		push_error("folder %s belum ada" % Rupa.KEPALA)
		get_tree().quit(1)
		return
	var r := Resource.new()
	for mutu: String in JARING:
		_penuh = false
		_rapi = mutu == "rapi"
		_sasaran = {"Muka": 100000, "Mata baru": 180 if mutu == "penuh" else 70}      # jaringnya sudah diringankan tools-nya sendiri
		var hasil := {}
		var me: ArrayMesh = kb[JARING[mutu]]
		for i in Rupa.WAJAH_BARU.size():
			hasil["Kepala%d" % i] = _potong(me, "Kepala", Rupa.WAJAH_BARU[i])
		hasil["KepalaGempal"] = _potong(me, "Kepala", Rupa.WAJAH_GEMPAL_BARU)
		hasil["KepalaAnak"] = _potong(me, "Kepala", ["anak", 1.0])
		# bandana dan kerudung selebar kepala ini
		_penuh = mutu == "penuh"
		_sasaran = {"Kerudung": 900 if _rapi else 450}
		if Rupa._alat.is_empty():
			var a: Node = Rupa.ALAT_3D.instantiate()
			for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
				Rupa._alat[String(mi.name)] = mi.mesh
			a.free()
		hasil["Bandana"] = _potong(Rupa.selebar_kepala(Rupa._alat["Bandana"]), "Bandana", [])
		if not _penuh:
			var k := _potong(Rupa.selebar_kepala(load(Warga.BAKE).get_meta("badan")["kerudung"]), "Kerudung", [])
			k[0][1] = _lubangi(k[0][1])
			hasil["kerudung"] = k
		r.set_meta(mutu, hasil)
		print("UJI ", mutu, " ", hasil["Kepala0"].map(func(p: Array) -> String: return "%s %d titik %d segitiga" % [p[0], p[1][Mesh.ARRAY_VERTEX].size(), p[1][Mesh.ARRAY_INDEX].size() / 3]))
	print("UJI simpan ", error_string(ResourceSaver.save(r, Rupa.KEPALA + "jauh.res", ResourceSaver.FLAG_COMPRESS)))
	get_tree().quit()

func lubang_muka() -> Vector4:
	return Warga.lubang()
