extends "res://scripts/sepeda.gd"
## Motor bebek kampung: cara naik, turun, dan mengemudinya sama dengan sepeda, hanya lebih kencang dan tidak dikayuh.
## Skuter: NVIDIA SimReady (CC BY 4.0), dipecah tools/bikin_motor.py supaya roda dan setangnya bergerak sendiri.
## Bebek: Asia 3D Assets, Pandhu Wibowo (CC BY 4.0), lewat tools/aset_asia.py; sumbu modelnya +z ke depan.

const MODEL := "res://assets/barang/motor.gltf"
const JENIS := {
	"skuter": {"setang": Vector3(0.416, 0.88, 0), "poros": Vector3(-0.352, 0.936, 0), "depan": Vector3(0.710, 0.209, 0), "roda": 0.205,
		"duduk": Vector3(-0.17, 0.80, 0), "gagang": Vector3(0.265, 0.965, 0.30), "pijak": Vector3(0.20, 0.335, 0.13)},
	"bebek": {"setang": Vector3(0.44, 0.66, 0), "poros": Vector3(-0.43, 0.903, 0), "depan": Vector3(0.62, 0.283, 0), "belakang": Vector3(-0.62, 0.288, 0), "roda": 0.285,
		"duduk": Vector3(-0.20, 0.79, 0), "gagang": Vector3(0.300, 1.045, 0.30), "pijak": Vector3(0.0, 0.31, 0.19)},
	"skuter_besar": {"setang": Vector3(0.485, 0.62, 0), "poros": Vector3(-0.43, 0.903, 0), "depan": Vector3(0.67, 0.243, 0), "belakang": Vector3(-0.67, 0.256, 0), "roda": 0.25,
		"duduk": Vector3(-0.17, 0.80, 0), "gagang": Vector3(0.324, 1.054, 0.30), "pijak": Vector3(0.17, 0.322, 0.165), "bonceng": Vector3(-0.53, 0.905, 0)},
	"skuter_mewah": {"setang": Vector3(0.485, 0.62, 0), "poros": Vector3(-0.43, 0.903, 0), "depan": Vector3(0.665, 0.254, 0), "belakang": Vector3(-0.65, 0.256, 0), "roda": 0.255,
		"duduk": Vector3(-0.17, 0.79, 0), "gagang": Vector3(0.324, 1.054, 0.30), "pijak": Vector3(0.17, 0.310, 0.165), "bonceng": Vector3(-0.53, 0.875, 0)}}
## Cat motor Asia 3D Assets: [papan warna, warnanya].
const CAT := {
	"bebek": [["", Color("b0111a")], ["k_bebek_hitam_warna.png", Color("1a1c1f")], ["k_bebek_biru_warna.png", Color("1d4f91")], ["k_bebek_perak_warna.png", Color("a9aeb2")]],
	"skuter_besar": [["", Color("1f3f8e")], ["k_skuter_besar_hitam_warna.png", Color("15171a")], ["k_skuter_besar_merah_warna.png", Color("9c1418")], ["k_skuter_besar_hijau_warna.png", Color("1f6b4a")]],
	"skuter_mewah": [["", Color("dcd8d0")], ["k_skuter_mewah_biru_warna.png", Color("20344f")], ["k_skuter_mewah_marun_warna.png", Color("5a1a22")]]}
const LOD := 2.0
const SIFAT_MOTOR := {
	"bebek": {"santai": 8.0, "ngebut": 14.5, "tarikan": 4.6, "belok": 9.5, "lihat": 0.75, "moncong": 1.02},
	"skuter": {"santai": 8.0, "ngebut": 15.0, "tarikan": 5.0, "belok": 9.8, "lihat": 0.75, "moncong": 1.02},
	"skuter_mewah": {"santai": 8.8, "ngebut": 16.6, "tarikan": 5.3, "belok": 9.8, "lihat": 0.80, "moncong": 1.06},
	"skuter_besar": {"santai": 9.2, "ngebut": 18.0, "tarikan": 6.2, "belok": 10.2, "lihat": 0.85, "moncong": 1.06}}

static var _bahan := {}         # warna -> bahan bodi

var jenis := "skuter"
var _j: Dictionary = JENIS["skuter"]
var _turun := 1.0               # kaki kiri menapak selagi berhenti
var _asap := 0.0

static func _cat_bodi(asal: Material, w: Color) -> Material:
	var k := w.to_html()
	if not _bahan.has(k):
		var m := asal.duplicate() as StandardMaterial3D
		m.albedo_color = w
		m.roughness = 0.6
		_bahan[k] = m
	return _bahan[k]

func siap_bebek(cat: int) -> void:
	siap_asia("bebek", cat)

## Motor Asia 3D Assets dengan salah satu CAT-nya.
func siap_asia(jns: String, cat: int) -> void:
	jenis = jns
	_j = JENIS[jenis]
	var ct: Array = CAT[jns][cat % (CAT[jns] as Array).size()]
	warna = ct[1]
	_badan = Node3D.new()
	add_child(_badan)
	var papan: String = ct[0]
	var s: Node = (load("res://assets/asia/%s.gltf" % jns) as PackedScene).instantiate()
	var putar := Basis(Vector3.UP, PI * 0.5)
	_kemudi = Node3D.new()
	_kemudi.position = _j["setang"]
	_badan.add_child(_kemudi)
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.visibility_range_end = 110.0
		var m := mi.mesh.surface_get_material(0) as BaseMaterial3D
		if papan != "" and not _bahan.has(papan):
			_bahan[papan] = m.duplicate()
			_bahan[papan].albedo_texture = load("res://assets/asia/" + papan)
		mi.set_surface_override_material(0, m if papan == "" else _bahan[papan])
		if n.begins_with("wheel"):
			var gl := Node3D.new()
			if n == "wheel_front":
				_kemudi.add_child(gl)
				gl.position = _j["depan"] - _j["setang"]
			else:
				_badan.add_child(gl)
				gl.position = _j["belakang"]
			gl.add_child(mi)
			_roda.append(gl)
		elif n == "steering":
			_kemudi.add_child(mi)
		else:
			_badan.add_child(mi)
		mi.transform = Transform3D(putar, Vector3.ZERO)
	s.free()
	_gerak_bagian()

func siap(w: Color) -> void:
	warna = w
	_badan = Node3D.new()
	add_child(_badan)
	var s: Node = (load(MODEL) as PackedScene).instantiate()
	var bagian := {}
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		bagian[String(mi.name)] = mi
	for n in ["Badan", "Kemudi", "RodaDepan", "RodaBelakang"]:
		var mi: MeshInstance3D = bagian[n]
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.visibility_range_end = 110.0
		mi.lod_bias = LOD
		if n in ["Badan", "Kemudi"]:
			mi.set_surface_override_material(0, _cat_bodi(mi.mesh.surface_get_material(0), w))
			for i in mi.mesh.get_surface_count():
				var b := mi.mesh.surface_get_material(i) as BaseMaterial3D
				b.cull_mode = BaseMaterial3D.CULL_DISABLED
		_badan.add_child(mi)
	s.free()
	_kemudi = bagian["Kemudi"]
	_kemudi.position = _j["setang"]
	for n in ["RodaBelakang", "RodaDepan"]:
		_roda.append(bagian[n])
	bagian["RodaDepan"].reparent(_kemudi, false)
	bagian["RodaDepan"].position = _j["depan"] - _j["setang"]
	_gerak_bagian()

func sifat() -> Dictionary:
	return SIFAT_MOTOR[jenis]

func tempat_duduk() -> Vector3:
	return _j["duduk"]

## Tempat duduk yang dibonceng.
func tempat_bonceng() -> Vector3:
	return _j.get("bonceng", _j["duduk"] + Vector3(-0.34, 0.045, 0))

func condong() -> float:
	return 0.06 + 0.10 * clampf(laju / 14.0, 0.0, 1.0)

func berpedal() -> bool:
	return false

func arah_jari(_sisi: float) -> Vector3:
	return Vector3(0.95, -0.30, 0.0)

func gagang(sisi: float) -> Vector3:
	return _putar_setang(_j["gagang"] * Vector3(1, 1, sisi))

func pedal(sisi: float) -> Vector3:
	var lantai: Vector3 = _j["pijak"] * Vector3(1, 1, sisi)
	if sisi < 0.0 and _turun > 0.0:      # berhenti: satu kaki di tanah
		return lantai.lerp(Vector3(0.06, 0.0, -0.33), smoothstep(0.0, 1.0, _turun)) + Vector3(0, 0.10 * sin(_turun * PI), 0)
	return lantai

func _putar_setang(p: Vector3) -> Vector3:
	return _j["setang"] + Basis(_j["poros"], stang) * (p - _j["setang"])

func _gerak_bagian() -> void:
	_kemudi.basis = Basis(_j["poros"], stang)

func _tampilkan(_mengayuh: bool, _ngebut: bool, dt: float) -> void:
	miring = lerpf(miring, clampf(atan(laju * _w / 9.8), -0.62, 0.62), 1.0 - exp(-dt * 7.0))
	stang = lerpf(stang, clampf(atan(_w * 1.27 / maxf(laju, 1.6)), -0.5, 0.5), 1.0 - exp(-dt * 10.0))
	_turun = move_toward(_turun, 1.0 if laju < 0.35 else 0.0, dt * 3.4)
	for r in _roda:
		r.rotate_object_local(Vector3.BACK, -laju / float(_j["roda"]) * dt)
	_gerak_bagian()
	_letak()
