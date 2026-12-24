extends Node
## Bursa pemain: harga, beli, tawar, pengganti di tim asal, jual, batas skuad, pemain muda, dan laga dengan skuad 8 dan 12 orang.
## godot --headless --fixed-fps 60 --path . res://tests/bursa.tscn
const Bursa = preload("res://scripts/bursa.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Match = preload("res://scripts/match.gd")
const App = preload("res://scripts/main.gd")
var salah := 0

func _cek(ok: bool, t: String) -> void:
	print("BURSA: ", "" if ok else "GAGAL ", t)
	salah += int(not ok)

func _ready() -> void:
	seed(2)
	var app = App.new()
	add_child(app)
	await get_tree().process_frame
	Data.klub.erase("bursa")
	Data.koin = 100000
	var tim: Array = Data.tim["pemain"]
	var pasar := Bursa.pasar(app.semua_tim())
	_cek(pasar.size() == 400, "pasar %d pemain" % pasar.size())
	var harga := pasar.map(func(o: Dictionary) -> int: return Bursa.harga(o["p"]))
	_cek(harga.min() >= 60 and harga.max() < 5000, "harga %d sampai %d" % [harga.min(), harga.max()])
	# beli: pemain pindah, tim asalnya dapat orang baru, juga sesudah dimuat ulang
	var o: Dictionary = pasar[123]
	var nama: String = o["p"]["nama"] + o["p"]["marga"]
	var asli: Dictionary = o["p"]
	var h := Bursa.harga_beli(asli, o["t"]["id"])
	_cek(Bursa.beli(o, h) and Data.koin == 100000 - h and tim.size() == 11, "beli memotong koin dan menambah skuad")
	_cek(tim[10]["nama"] + tim[10]["marga"] == nama and tim[10]["mampu"] == asli["mampu"], "pemain yang datang orang yang sama")
	var kini: Dictionary = o["t"]["pemain"][o["i"]]
	_cek(kini["nama"] + kini["marga"] != nama and o["t"]["pemain"].size() == 10, "tim asal mendapat pengganti")
	var rng := RandomNumberGenerator.new()
	var id: PackedStringArray = String(o["t"]["id"]).trim_prefix("ai").split("_")
	rng.seed = int(id[0]) * 100 + int(id[1])
	var ulang := Skuad.lengkap(Data.lawan(int(id[0]), int(id[1]), rng))
	_cek(ulang["pemain"][o["i"]]["nama"] == kini["nama"], "pengganti tetap sama saat tim dibuat ulang")
	var no := tim.map(func(p: Dictionary) -> int: return int(p["nomor"]))
	_cek(no.all(func(n: int) -> bool: return no.count(n) == 1), "nomor punggung tidak kembar")
	# tawar
	var q: Dictionary = pasar[200]
	var a := Bursa.harga(q["p"])
	_cek(Bursa.tawar(q, a, int(a * 0.4)) == "tolak" and Bursa.minta(q["kunci"], a) == a, "tawaran terlalu murah ditolak")
	_cek(Bursa.tawar(q, a, int(a * 0.94)) == "setuju" and Bursa.minta(q["kunci"], a) == int(a * 0.94) and Bursa.sisa_tawar(q["kunci"]) == 0, "tawaran wajar disetujui")
	_cek(Bursa.tawar(q, a, a) == "habis", "tawaran habis sampai besok")
	Bursa.data()["kalah"][q["t"]["id"]] = 1
	_cek(Bursa.harga_beli(q["p"], q["t"]["id"]) < a, "tim yang pernah dikalahkan lebih murah")
	# muda
	var m := Bursa.muda()
	_cek(m.size() == 5 and m.all(func(p: Dictionary) -> bool: return int(p["potensi"]) > Skuad.nilai(p, Bursa.peran(p))), "lima pemain muda berpotensi")
	var p0: Dictionary = m[0]
	_cek(Bursa.beli({"p": p0, "kunci": p0["kunci"]}, Bursa.harga(p0)) and tim.size() == 12 and Bursa.muda().size() == 4, "pemain muda bergabung")
	var mudaku: Dictionary = tim[11]
	var n0 := Skuad.nilai(mudaku, Bursa.peran(mudaku))
	for i in 60:
		Bursa.tumbuh(mudaku, 7.5)
	_cek(Skuad.nilai(mudaku, Bursa.peran(mudaku)) > n0 and absi(Skuad.nilai(mudaku, Bursa.peran(mudaku)) - int(mudaku["potensi"])) <= 1, "pemain muda naik %d ke %d (batas %d)" % [n0, Skuad.nilai(mudaku, Bursa.peran(mudaku)), mudaku["potensi"]])
	_cek(not Bursa.beli(pasar[300], 100), "skuad 12 sudah penuh")
	await _laga(12)
	# jual sampai batas
	var kas: int = Data.koin
	var dapat := 0
	for k in 12:
		for i in tim.size():
			if Bursa.alasan_tidak_jual(i) == "":
				dapat += Bursa.jual(i)
				break
	_cek(tim.size() == 8 and Data.koin == kas + dapat and dapat > 0, "jual berhenti di 8 pemain, dapat %d" % dapat)
	_cek(tim.any(func(p: Dictionary) -> bool: return Bursa.peran(p) == 0), "kiper terakhir tetap ada")
	Skuad.lengkap(Data.tim)
	_cek(tim.size() == 8, "skuad tidak diisi ulang diam-diam")
	await _laga(8)
	Data.simpan()
	Data.muat()
	Data.klub = Data.Klub.rapikan(Data.klub, Data.juara)
	_cek(Data.tim["pemain"].size() == 8 and Data.klub["bursa"]["pindah"].size() == 1, "tersimpan dan termuat")
	for t in 4:
		app.LAYAR["transfer"]._kini = t
		app.show_screen("transfer")
		await get_tree().process_frame
	app.show_screen("tim")
	print("BURSA: selesai, salah ", salah)
	get_tree().quit(mini(salah, 1))

## Laga komputer lawan komputer dengan skuad sebesar ini, sampai selesai.
func _laga(n: int) -> void:
	var m = Match.new()
	var hasil := [false]
	m.cfg = {"mode": "laga", "auto": true, "durasi": 30.0, "detik": 30.0, "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, RandomNumberGenerator.new()))], "lapangan": "gang"}
	add_child(m)
	for i in 600:
		await get_tree().physics_frame
	_cek(is_instance_valid(m) and m.segar[0].size() == n, "laga jalan dengan %d pemain" % n)
	m._buka_papan("jeda")
	await get_tree().process_frame
	await get_tree().process_frame
	m.queue_free()
	await get_tree().process_frame
