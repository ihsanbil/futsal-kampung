extends Node
## Kurangi gerak di gelombang mabar, denyut perhentian Perjalanan, dan
## kedip lampu sorot gol: diam saat Kurangi gerak nyala, tapi tetap
## beranimasi saat Kurangi gerak mati.
const LayarMabar = preload("res://scripts/layar/mabar.gd")
const LayarJalan = preload("res://scripts/layar/jalan.gd")
const Lapangan = preload("res://scripts/field.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _titik() -> Control:
	var titik = LayarJalan.Titik.new()
	titik.p = {"jenis": "babak", "isi": 0}
	titik.kini = true
	titik.size = Vector2(90, 90)
	add_child(titik)
	return titik

func _ready() -> void:
	Settings.kurangi_gerak = true
	var pancar = LayarMabar.Pancar.new()
	pancar.size = Vector2(200, 200)
	add_child(pancar)
	_cek(not pancar.is_processing(), "gelombang mabar tetap beranimasi saat Kurangi gerak")
	_cek(not _titik().is_processing(), "denyut perhentian tetap jalan saat Kurangi gerak")
	var akar := Node3D.new()
	add_child(akar)
	var sorot := SpotLight3D.new()
	sorot.light_energy = 2.0
	sorot.add_to_group("lampu_sorot")
	akar.add_child(sorot)
	Lapangan.kedip(akar)
	_cek(not sorot.has_meta("kedip") and sorot.light_energy == 2.0,
		"lampu sorot gol tetap berkedip saat Kurangi gerak")
	Settings.kurangi_gerak = false
	Lapangan.kedip(akar)
	_cek(sorot.has_meta("kedip"), "lampu sorot gol ikut diam padahal Kurangi gerak mati")
	Settings.kurangi_gerak = true
	Lapangan.kedip(akar)
	_cek(not sorot.has_meta("kedip") and sorot.light_energy == 2.0,
		"kedip lampu sorot yang sedang jalan tidak berhenti saat Kurangi gerak dinyalakan")
	Settings.kurangi_gerak = false
	var pancar2 = LayarMabar.Pancar.new()
	pancar2.size = Vector2(200, 200)
	add_child(pancar2)
	_cek(pancar2.is_processing(), "gelombang mabar ikut diam padahal Kurangi gerak mati")
	_cek(_titik().is_processing(), "denyut perhentian ikut diam padahal Kurangi gerak mati")
	print("GERAK ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)
