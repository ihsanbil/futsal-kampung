extends Node
## Tribun penonton: arena, GOR, dan gang semuanya berpenonton MultiMesh; riuh gol sampai ke shader;
## hemat CPU menipiskan yang digambar dan mematikan gerak, mutu sederhana mematikan gerak saja.
const Lapangan = preload("res://scripts/field.gd")
var gagal := 0

func _ready() -> void:
	Settings.pilih_grafis(2)      # penonton ramai, mutu penuh
	Lapangan.set_hemat_penonton(false)
	var sebelum: Array = Lapangan.jumlah_penonton()
	for venue in ["arena", "gor", "gang"]:
		var akar := Node3D.new()
		add_child(akar)
		Lapangan.build(akar, Settings.quality, venue)
		var kini: Array = Lapangan.jumlah_penonton()
		var n: int = kini[1] - sebelum[1]
		print("  %-6s penonton %d, digambar %d" % [venue, n, kini[0] - sebelum[0]])
		_cek(n >= (800 if venue == "arena" else (300 if venue == "gor" else 60)), venue + ": penonton terlalu sedikit (%d)" % n)
		_cek(kini[0] - sebelum[0] == n, venue + ": tanpa hemat harus digambar semua")
		sebelum = kini
	# reaksi gol: riuh penuh sampai ke bahan penonton
	Lapangan.set_riuh(1.0)
	for wm in Lapangan._warga_mat:
		_cek(is_equal_approx(float(wm.get_shader_parameter("riuh")), 1.0), "riuh gol tidak sampai ke shader")
		_cek(is_equal_approx(float(wm.get_shader_parameter("gerak")), 1.0), "gerak mati padahal tidak hemat")
	Lapangan.set_riuh(0.0)
	# hemat CPU: yang digambar tinggal sekitar 45 persen (petugas tetap utuh), gerak mati
	var penuh: Array = Lapangan.jumlah_penonton()
	Lapangan.set_hemat_penonton(true)
	var hemat: Array = Lapangan.jumlah_penonton()
	print("  hemat CPU: digambar %d dari %d" % [hemat[0], hemat[1]])
	_cek(hemat[1] == penuh[1] and hemat[0] < penuh[0] * 0.55 and hemat[0] > penuh[0] * 0.35, "hemat CPU tidak menipiskan penonton dengan benar")
	for wm in Lapangan._warga_mat:
		_cek(is_equal_approx(float(wm.get_shader_parameter("gerak")), 0.0), "hemat CPU tetapi gerak penonton masih hidup")
	Lapangan.set_hemat_penonton(false)
	var pulih: Array = Lapangan.jumlah_penonton()
	_cek(pulih[0] == penuh[0], "hemat dimatikan tetapi penonton tidak kembali utuh")
	# mutu sederhana: gerak mati, jumlah tetap menurut setelan penonton
	Settings.quality = 0
	Lapangan.atur_penonton()
	for wm in Lapangan._warga_mat:
		_cek(is_equal_approx(float(wm.get_shader_parameter("gerak")), 0.0), "mutu sederhana tetapi gerak penonton masih hidup")
	Settings.pilih_grafis(2)
	Lapangan.atur_penonton()
	print("TRIBUN ", "SELESAI salah %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)
