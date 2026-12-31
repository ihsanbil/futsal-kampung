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
	await _warga_luar()
	await _salip()
	await _baru()
	await _pesanan()
	await _angkot()
	await _motor()
	_moda()
	await _berangkat()
	print("SELESAI gagal=%d" % gagal)
	get_tree().quit(1 if gagal > 0 else 0)

## Mulai dari dalam gang: warga luar belum punya tempat. Mereka tidak boleh menumpuk di titik nol, yaitu tengah lapangan.
func _warga_luar() -> void:
	var L = j.lalin
	j.pindah(Vector2(3, 2), Vector2(1, 0))
	for i in 90:
		await get_tree().physics_frame
	_cek(not L.orang.any(func(p) -> bool: return p.visible and _p(p.global_position).length() < 20.0), "tidak ada warga luar yang menumpuk di tengah lapangan")
	var r: Dictionary = Daerah.aktif.jalan_dekat(Vector2(-420, 80), 1200.0)
	j.pindah(r["titik"] + Vector2(1, 0), r["arah"])
	for i in 60 * 6:
		await get_tree().physics_frame
	var ada: Array = L.orang.filter(func(p) -> bool: return p.hadir)
	_cek(L.orang.all(func(p) -> bool: return p.hadir or p.jenis in ["tetangga", "petani", "anak"] and not p.visible), "di luar gang yang di jalan dapat tempat, %d dari %d orang; yang rumahnya belum ada tidak tampak" % [ada.size(), L.orang.size()])
	var rapat := 0
	for a in ada:
		for b in ada:
			rapat += int(a != b and _p(a.global_position).distance_to(_p(b.global_position)) < 0.6)
	_cek(rapat == 0, "tidak ada dua orang di satu titik")

## Kotak badan dua kendaraan bertumpuk? [tengah, hadap, setengah panjang, setengah lebar]
func _tindih(a: Array, b: Array) -> bool:
	for u: Vector2 in [a[1], (a[1] as Vector2).orthogonal(), b[1], (b[1] as Vector2).orthogonal()]:
		var jarak := absf(((b[0] as Vector2) - a[0]).dot(u))
		var ra := absf((a[1] as Vector2).dot(u)) * float(a[2]) + absf((a[1] as Vector2).orthogonal().dot(u)) * float(a[3])
		var rb := absf((b[1] as Vector2).dot(u)) * float(b[2]) + absf((b[1] as Vector2).orthogonal().dot(u)) * float(b[3])
		if jarak > ra + rb:
			return false
	return true

func _kotak(w) -> Array:
	if w.has_method("depan"):
		return [_p(w.global_position), w.depan(), w.panjang * 0.5, w.lebar * 0.5]
	return [_p(w.global_position), _p(w.facing).normalized(), 0.95, 0.3]

## Taksi di belakang motor yang lebih pelan: menyalip di jalan lebar, mengikuti di jalan sempit, tidak pernah menembus.
func _salip() -> void:
	var L = j.lalin
	var d = Daerah.aktif
	var taksi = L.mobil.filter(func(m) -> bool: return m.jenis == "taksi")[0]
	var motor: Array = L.orang.filter(func(p) -> bool: return p.jenis == "motor")
	for lebar in [[6.5, 20.0], [0.0, 5.0]]:
		var pilih := -1
		for i in d.jalan.size():
			if int(d.jalan[i]["kelas"]) <= 3 and float(d.jalan[i]["lebar"]) >= lebar[0] and float(d.jalan[i]["lebar"]) <= lebar[1] and Daerah.panjang(d.jalan[i]["titik"]) > (320.0 if pilih < 0 else Daerah.panjang(d.jalan[pilih]["titik"])):
				pilih = i
		if pilih < 0:
			print("lewat: tidak ada jalan selebar ", lebar)
			continue
		var J = preload("res://scripts/jalur.gd")
		for w in [taksi] + motor:
			var ju = J.new(L._r)
			ju.maks = 3
			ju.mulai(d, pilih, false, 40.0 if w == taksi else 62.0 + 16.0 * motor.find(w))
			ju.putar_balik = true
			var a: Array = ju.di(0.0)
			if w == taksi:
				j.pindah((a[0] as Vector2) + J.kiri(a[1]) * 9.0, a[1])
				w.sewa = true
				w.jalur = ju
				L._letakkan(w)
			else:
				w.set_meta("sewa", true)
				w.jalur_kita = ju
				L._pindah(w, ju.lajur(0.0, 0.7), a[1])
				w.jauh_tampak = 400.0
				w._santai = 0.6
		var tumpuk := 0
		var lewat := false
		var puncak := 0.0
		for i in 60 * 22:
			await get_tree().physics_frame
			if i % 60 == 0:
				j.me.taruh(taksi.global_position + Vector3(0, 0, 14), Vector3.RIGHT)
			for m in motor:
				tumpuk += int(_tindih(_kotak(taksi), _kotak(m)))
			puncak = maxf(puncak, taksi.laju)
			lewat = lewat or (_p(motor[0].global_position) - _p(taksi.global_position)).dot(taksi.depan()) < -4.0
		_cek(tumpuk == 0, "jalan %.1f m: taksi tidak menembus motor (%d bingkai), %s, puncak %.0f km/jam" % [d.jalan[pilih]["lebar"], tumpuk, "menyalip" if lewat else "mengikuti", puncak * 3.6])
		if lebar[0] > 0.0:
			_cek(lewat, "taksi menyalip motor yang pelan di jalan lebar")
	await _berhadapan(taksi, motor[0])
	taksi.sewa = false
	for m in motor:
		m.set_meta("sewa", false)

## Motor yang baru berputar arah masih melintang di lajur taksi: tidak boleh saling tunggu selamanya.
func _berhadapan(taksi, m) -> void:
	var d = Daerah.aktif
	var J = preload("res://scripts/jalur.gd")
	var jl: int = d.jalan_dekat(Vector2(-420, 80), 1200.0)["i"]
	var pj: float = Daerah.panjang(d.jalan[jl]["titik"])
	for w in [taksi, m]:
		var ju = J.new(j.lalin._r)
		ju.maks = 3
		ju.mulai(d, jl, w == m, pj * 0.5 - (4.2 if w == m else 0.0))
		ju.putar_balik = true
		if w == taksi:
			j.pindah((ju.di(0.0)[0] as Vector2) + J.kiri(ju.di(0.0)[1]) * 9.0, ju.di(0.0)[1])
			w.jalur = ju
			j.lalin._letakkan(w)
		else:
			w.jalur_kita = ju
			w._geser = 0.0
			w._santai = 0.8
			var arah: Vector2 = ju.di(0.0)[1]
			j.lalin._pindah(w, _p(taksi.global_position) + taksi.depan() * 4.2, (arah * 0.62 + J.kiri(arah) * 0.78).normalized())
	taksi.laju = 0.0
	m.naik.laju = 0.0
	var asal: Array = [_p(taksi.global_position), _p(m.global_position)]
	var tumpuk := 0
	for i in 60 * 10:
		await get_tree().physics_frame
		tumpuk += int(_tindih(_kotak(taksi), _kotak(m)))
	var jauh: Array = [_p(taksi.global_position).distance_to(asal[0]), _p(m.global_position).distance_to(asal[1])]
	_cek(jauh.min() > 12.0 and tumpuk == 0, "motor yang habis berputar arah tidak buntu di depan taksi: taksi %.0f m, motor %.0f m, menembus %d bingkai" % (jauh + [tumpuk]))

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
		_cek(j.hud.radar_tampil(), "%s: peta kecil tetap tampil" % jns)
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
