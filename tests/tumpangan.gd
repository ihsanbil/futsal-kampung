extends Node3D
## Transportasi di Jelajah Kampung: ojol dan taksi dari pesan sampai turun, angkot yang disetop, motor pinjaman, dan
## berangkat ke kecamatan lain (kendaraan yang dipilih, adegannya selesai, dan pemain tiba dengan selamat).
const Jelajah = preload("res://scripts/jelajah.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Merantau = preload("res://scripts/merantau.gd")
var gagal := 0
var j

func _cek(b: bool, t: String) -> void:
	print("%s %s" % ["ok   " if b else "GAGAL", t])
	gagal += int(not b)

func _p(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _tunggu(cb: Callable, batas: float) -> float:
	var t := 0.0
	while t < batas and not cb.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return t

func _baru(isi := {}) -> void:
	if j != null:
		j.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Data.jelajah = isi
	j = Jelajah.new()
	add_child(j)
	for i in 3:
		await get_tree().process_frame

func _ready() -> void:
	Settings.quality = 0
	Settings.otomatis = false
	Data.awal_selesai = true
	Data.koin = 200
	await _baru()
	await _pesanan()
	await _angkot()
	await _motor()
	_moda()
	await _berangkat()
	print("SELESAI gagal=%d" % gagal)
	get_tree().quit(1 if gagal > 0 else 0)

func _pesanan() -> void:
	var d = Daerah.aktif
	var T = j.tumpangan
	var r: Dictionary = d.jalan_dekat(Vector2(-420, 80), 1200.0)
	j.pindah(r["titik"] + Vector2(1, 0), r["arah"])
	for i in 30:
		await get_tree().physics_frame
	for jns in ["ojol", "taksi"]:
		var sini := _p(j.me.global_position)
		var ke: Vector2 = d.jalan_dekat(sini + Vector2(-700, 350), 900.0)["titik"]
		var k0: int = Data.koin
		var ongkos: int = T.harga(jns, ke)
		Data.koin = ongkos - 1
		_cek(T.pesan(jns, ke, "Tujuan") != "" and T.tahap == "", "%s tidak bisa dipesan kalau koinnya kurang" % jns)
		Data.koin = k0
		_cek(T.pesan(jns, ke, "Tujuan") == "", "%s dipesan, %d koin" % [jns, ongkos])
		var t: float = await _tunggu(func() -> bool: return T.tahap == "tunggu", 90.0)
		_cek(T.tahap == "tunggu", "%s datang sesudah %.0f detik" % [jns, t])
		if T.tahap != "tunggu":
			continue
		if T.terjangkau() == null:
			j.me.taruh(Vector3(T.di().x, 0, T.di().y) + (T.wahana.facing.cross(Vector3.UP) if jns == "ojol" else T.wahana.global_basis.z) * -2.2, Vector3.RIGHT)
		await get_tree().physics_frame
		j._tekan("bicara")
		await _tunggu(func() -> bool: return T.menumpang(), 4.0)
		_cek(T.menumpang(), "%s dinaiki" % jns)
		var luar := 0
		var puncak := 0.0
		for i in 60 * 10:
			await get_tree().physics_frame
			puncak = maxf(puncak, T._laju())
			if i % 20 == 0:
				var a: Array = T._jalur().di(0.0)
				luar += int(T.di().distance_to(a[0]) > float(a[2]) * 0.5 + 0.4)
		_cek(luar <= 2 and puncak > 7.0, "%s melaju di jalan, puncak %.0f km/jam, keluar jalan %d kali" % [jns, puncak * 3.6, luar])
		j._tekan("lari")
		await _tunggu(func() -> bool: return T.sisa() < 90.0, 4.0)
		await _tunggu(func() -> bool: return not T.menumpang(), 40.0)
		_cek(j.me.naik == null and j.me.visible and _p(j.me.global_position).distance_to(ke) < 12.0, "%s sampai, %.1f m dari tujuan" % [jns, _p(j.me.global_position).distance_to(ke)])
		_cek(k0 - Data.koin == ongkos, "%s dibayar %d koin sesudah sampai" % [jns, k0 - Data.koin])
		await _tunggu(func() -> bool: return T.tahap == "", 6.0)

func _angkot() -> void:
	var T = j.tumpangan
	j.pindah(Vector2(-30, 48.6), Vector2(0, 1))
	var ak = j.lalin.mobil[0]
	ak.jalur = j.lalin._sambung(Vector2(-70, 50), Vector2(1, 0), 2)
	ak.taruh(Vector2(-70, 49.9), Vector2(1, 0))
	ak.laju = 8.0
	await _tunggu(func() -> bool: return j.sasaran() is Jelajah.Ramai.Kendaraan, 12.0)
	j._tekan("bicara")
	await _tunggu(func() -> bool: return ak.laju < 0.3 and T.terjangkau() == ak, 8.0)
	_cek(T.di().distance_to(_p(j.me.global_position)) < 9.0, "angkot berhenti di dekat yang menyetop")
	j._tekan("bicara")
	await _tunggu(func() -> bool: return T.menumpang(), 4.0)
	_cek(T.menumpang() and T.jenis == "angkot", "naik angkot")
	await _tunggu(func() -> bool: return false, 4.0)
	j._tekan("bicara")
	await _tunggu(func() -> bool: return not T.menumpang(), 12.0)
	_cek(j.me.naik == null and j.me.visible, "\"Kiri, Bang\": angkot berhenti dan pemain turun")

func _motor() -> void:
	var m = j.ramai.motor[1]
	j.pindah(_p(m.global_position) + Vector2(0.9, 0.0), Vector2.LEFT)
	await _tunggu(func() -> bool: return j.sasaran() == m, 2.0)
	j._tekan("bicara")
	await _tunggu(func() -> bool: return j.me.naik == m, 3.0)
	_cek(j.me.naik == m, "motor pinjaman dinaiki")
	j._tekan("bicara")
	await _tunggu(func() -> bool: return j.me.naik == null, 4.0)
	_cek(j.me.naik == null, "turun dari motor")

func _moda() -> void:
	for it in [["32.15.16", "32.15.01", "angkot"], ["32.15.16", "32.73.01", "bus"], ["32.15.16", "35.78.02", "kereta"], ["32.15.16", "12.71.01", "pesawat"], ["32.15.16", "51.71.01", "pesawat"], ["51.71.01", "52.71.01", "pesawat"],
			["12.71.01", "11.71.01", "bus"], ["73.71.01", "32.15.16", "pesawat"], ["91.01.01", "94.01.01", "bus"]]:
		_cek(Merantau.moda(it[0], it[1]) == it[2], "%s ke %s naik %s" % [it[0], it[1], it[2]])

func _berangkat() -> void:
	for ke in ["32.15.01", "33.74.01", "51.71.01"]:
		await _baru()
		var kabar := [""]
		j.keluar.connect(func(t: String) -> void: kabar[0] = t)
		j.ganti_daerah(ke)
		var t: float = await _tunggu(func() -> bool: return kabar[0] != "", 14.0)
		_cek(kabar[0] == "pindah_daerah" and preload("res://scripts/rumah.gd").daerah() == ke, "adegan %s selesai %.0f detik" % [j._pergi.jenis, t])
	await _baru({"tiba": "bus"})
	_cek(j.me.visible and not Data.jelajah.has("tiba") and _p(j.me.global_position).distance_to(Vector2(-23, 49.8)) < 5.0, "turun dari bus di pangkalan Jalan Raya")
	await _tunggu(func() -> bool: return j.lalin.mobil.all(func(m) -> bool: return not m.sewa), 8.0)
	_cek(j.lalin.mobil.all(func(m) -> bool: return not m.sewa), "kendaraannya jalan lagi")
