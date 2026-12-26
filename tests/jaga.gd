extends Node
## Mode aman: OpenGL dulu, Vulkan untuk HP kuat, dan mundur sendiri sesudah game mati mendadak.
const Jaga2 = preload("res://scripts/jaga.gd")
var salah := 0

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

## Satu bukaan game. Hasilnya: [penggambar bukaan ini, pesan]
func _buka(kartu: String, ram: float, mati_mendadak: bool) -> Array:
	var j = Jaga2.new()
	j.aktif = false
	j.vulkan = FileAccess.file_exists(Jaga2.GRAFIS)
	j.mulai(kartu, ram)
	var h := ["vulkan" if j.vulkan else "opengl", j.pesan]
	if not mati_mendadak:
		j._tandai(false)
	j.free()
	return h

func _bersih() -> void:
	for p in [Jaga2.GRAFIS, Jaga2.CATATAN]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	Settings.pilih_grafis(2)
	Settings.save_settings()

func _ready() -> void:
	for it in [["Adreno (TM) 740", 8.0, true], ["Adreno (TM) 619", 6.0, false], ["Adreno (TM) 610", 4.0, false], ["Adreno (TM) 506", 4.0, false], ["Mali-G57 MC2", 6.0, false], ["Mali-G52 MC2", 4.0, false], ["Mali-G76", 8.0, false],
			["Mali-G610 MC4", 8.0, true], ["Mali-T830", 3.0, false], ["PowerVR Rogue GE8320", 4.0, false], ["Samsung Xclipse 920", 8.0, true], ["Mali-G610", 2.8, false], ["", 8.0, false],
			["Apple A15 GPU", 6.0, true], ["Apple M1", 8.0, true], ["Apple A12 GPU", 3.0, false]]:
		_cek(Jaga2.kuat(it[0], it[1]) == it[2], "%s %.0f GB: %s" % [it[0], it[1], "Vulkan" if it[2] else "OpenGL"])
	_cek(Jaga2.anjuran("Apple A15 GPU", 6.0) == 2 and not Jaga2.lemah("Apple A15 GPU", 6.0), "iPhone: anjuran grafis Tinggi, bukan Rendah")
	for it in [["Adreno (TM) 610", 4.0, 0], ["PowerVR Rogue GE8320", 4.0, 0], ["Mali-G52 MC2", 4.0, 0], ["", 4.0, 0], ["Mali-G57 MC2", 4.0, 1], ["Adreno (TM) 619", 4.0, 1], ["Adreno (TM) 740", 8.0, 1]]:
		_bersih()
		DirAccess.remove_absolute(Settings.PATH)
		_buka(it[0], it[1], false)
		_cek(Settings.quality == it[2], "pertama kali di %s %.0f GB: %s" % [it[0], it[1], "Bagus" if it[2] else "Ringan"])
	_bersih()
	var a := []
	for i in 3:
		a.append(_buka("Adreno (TM) 740", 8.0, false)[0])
	_cek(a == ["opengl", "vulkan", "vulkan"], "HP kuat: %s" % [a])
	a = [_buka("Adreno (TM) 740", 8.0, true)[0]]
	for i in 3:
		var h := _buka("Adreno (TM) 740", 8.0, false)
		a.append(h[0])
		if i == 0:
			_cek(h[1] != "" and Settings.quality == 1, "sesudah mati mendadak pemain diberi tahu")
	_cek(a == ["vulkan", "opengl", "opengl", "opengl"], "mati mendadak di Vulkan: %s" % [a])
	_bersih()
	a = []
	for i in 3:
		a.append(_buka("PowerVR Rogue GE8320", 4.0, i < 2)[0])
	_cek(a == ["opengl", "opengl", "opengl"] and Settings.quality == 0 and Settings.tangga == 7, "mati mendadak di OpenGL: grafis diturunkan dua kali")
	_bersih()
	print("JAGA: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
