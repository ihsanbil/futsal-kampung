extends RefCounted
## Bursa pemain: 40 tim lawan, pemain muda, tawar-menawar, jual, dan incaran. Semua memakai koin dari bermain.
## Simpanannya di Data.klub.bursa.

const Skuad = preload("res://scripts/skuad.gd")
const MIN_SKUAD := 8
const MAKS_SKUAD := 12
const TAWARAN := 3

static func data() -> Dictionary:
	if not Data.klub.has("bursa"):
		Data.klub["bursa"] = {}
	var b: Dictionary = Data.klub["bursa"]
	for it in [["pindah", {}], ["incaran", []], ["tawar", {}], ["kalah", {}], ["muda", {}], ["riwayat", []]]:
		if not b.has(it[0]):
			b[it[0]] = it[1]
	return b

static func peran(p: Dictionary) -> int:
	return int(p.get("posisi", 4))

static func harga(p: Dictionary) -> int:
	var n := float(Skuad.nilai(p, peran(p)))
	var u := int(p.get("umur", 24))
	var x := 1.25 if u <= 21 else (1.1 if u <= 24 else (0.72 if u >= 31 else 1.0))
	if p.has("potensi"):
		x = 1.0 + maxf(0.0, float(p["potensi"]) - n) * 0.02
	return maxi(60, int(roundf(pow(maxf(n - 40.0, 6.0), 2.0) * 1.15 * x / 10.0)) * 10)

## Pemain dari tim yang pernah kamu kalahkan lebih mudah diajak.
static func harga_beli(p: Dictionary, id_tim: String) -> int:
	var h := harga(p)
	return int(roundf(h * 0.8 / 10.0)) * 10 if data()["kalah"].has(id_tim) else h

static func harga_jual(p: Dictionary) -> int:
	return int(roundf(harga(p) * 0.6 / 10.0)) * 10

## Semua pemain yang bisa dibeli: [{p, t (tim), i, kunci}]
static func pasar(semua: Array) -> Array:
	var out := []
	for t in semua:
		if t.get("id", "") == "kamu":
			continue
		for i in t["pemain"].size():
			out.append({"p": t["pemain"][i], "t": t, "i": i, "kunci": "%s/%d" % [t["id"], i]})
	return out

# ------------------------------------------------------------------ pemain muda
static func muda() -> Array:
	var b := data()
	var hari: String = Data._hari()
	if b["muda"].get("hari", "") != hari:
		b["muda"] = {"hari": hari, "putaran": 0, "daftar": []}
		_cari_muda()
	return b["muda"]["daftar"]

static func _cari_muda() -> void:
	var b := data()
	var isi := []
	var urut := [0, 1, 2, 3, 4]
	var ga := RandomNumberGenerator.new()
	ga.seed = hash("%s %d" % [b["muda"]["hari"], b["muda"]["putaran"]])
	for i in 5:      # posisinya selalu berlainan
		var j := ga.randi_range(i, 4)
		var x: int = urut[i]
		urut[i] = urut[j]
		urut[j] = x
	for i in 5:
		var kunci := "muda/%s/%d/%d" % [b["muda"]["hari"], b["muda"]["putaran"], i]
		var g := RandomNumberGenerator.new()
		g.seed = hash(kunci)
		var p := Skuad.buat(kunci, urut[i], g.randf_range(-0.05, 0.22) + Data.tingkat_terbuka * 0.03)
		p["umur"] = 15 + g.randi() % 4
		p["potensi"] = mini(96, Skuad.nilai(p, peran(p)) + g.randi_range(12, 32))
		p["tampil"] = {"jambang": 0}
		p["kunci"] = kunci
		isi.append(p)
	b["muda"]["daftar"] = isi

static func biaya_cari() -> int:
	return 60 + 60 * int(data()["muda"].get("putaran", 0))

static func cari_lagi() -> bool:
	var c := biaya_cari()
	if Data.koin < c:
		return false
	Data.koin -= c
	data()["muda"]["putaran"] = int(data()["muda"]["putaran"]) + 1
	_cari_muda()
	Data.simpan()
	return true

## Pemain muda berkembang kalau main bagus. Dipanggil sesudah laga; mengembalikan yang naik.
static func tumbuh(p: Dictionary, nilai: float) -> bool:
	if not p.has("potensi") or nilai < 6.5 or Skuad.nilai(p, peran(p)) >= int(p["potensi"]):
		return false
	var b: Dictionary = Skuad.BOBOT[peran(p)]
	for k in b:
		if float(b[k]) >= 0.15:
			p["mampu"][k] = mini(97, int(p["mampu"][k]) + 1)
	return true

# ------------------------------------------------------------------ beli dan tawar
static func alasan_tidak_beli(h: int) -> String:
	if Data.tim["pemain"].size() >= MAKS_SKUAD:
		return "Skuad penuh. Simpan satu pemain di inventori lewat Tim saya."
	return "Koin kurang %d" % (h - Data.koin) if Data.koin < h else ""

static func beli(o: Dictionary, h: int) -> bool:
	if alasan_tidak_beli(h) != "":
		return false
	Data.koin -= h
	var p: Dictionary = (o["p"] as Dictionary).duplicate(true)
	p.erase("rapor")
	p.erase("kunci")
	var dipakai: Array = Data.tim["pemain"].map(func(x: Dictionary) -> int: return int(x["nomor"]))
	var n := int(p.get("nomor", 20))
	while dipakai.has(n):
		n = wrapi(n + 1, 1, 100)
	p["nomor"] = n
	Data.tim["pemain"].append(p)
	var b := data()
	if o.has("t"):
		b["pindah"][o["kunci"]] = int(b["pindah"].get(o["kunci"], 0)) + 1
		Skuad.lengkap(o["t"])
		var tk = Data.karier.get("tim", [])
		for t in tk:
			if t.get("id", "") == o["t"]["id"]:
				Skuad.lengkap(t)
	else:
		b["muda"]["daftar"].erase(o["p"])
	b["incaran"].erase(o["kunci"])
	b["tawar"].erase(o["kunci"])
	_riwayat("beli", p, h)
	Data.simpan()
	return true

static func _riwayat(jenis: String, p: Dictionary, h: int) -> void:
	var r: Array = data()["riwayat"]
	r.push_front({"jenis": jenis, "nama": "%s %s" % [p["nama"], p.get("marga", "")], "harga": h, "hari": Data._hari()})
	r.resize(mini(r.size(), 12))

static func sisa_tawar(kunci: String) -> int:
	var t: Dictionary = data()["tawar"].get(kunci, {})
	return TAWARAN if t.get("hari", "") != Data._hari() else TAWARAN - int(t["kali"])

## Harga yang diminta sekarang: turun setelah tawaran yang masuk akal.
static func minta(kunci: String, asal: int) -> int:
	var t: Dictionary = data()["tawar"].get(kunci, {})
	return asal if t.get("hari", "") != Data._hari() else mini(asal, int(t.get("minta", asal)))

## Tawar harga. Hasil: "setuju", "tawar" (harga turun), "tolak", atau "habis".
static func tawar(o: Dictionary, asal: int, angka: int) -> String:
	var k: String = o["kunci"]
	if sisa_tawar(k) <= 0:
		return "habis"
	var g := RandomNumberGenerator.new()
	g.seed = hash(k + Data._hari())
	var batas := asal * g.randf_range(0.72, 0.93)
	var kini := minta(k, asal)
	var kali := TAWARAN - sisa_tawar(k) + 1
	var hasil := "tolak"
	if angka >= batas:
		hasil = "setuju"
		kini = angka
	elif angka >= batas * 0.86:
		hasil = "tawar"
		kini = int(roundf(maxf(batas, (kini + angka) * 0.5) / 10.0)) * 10
	data()["tawar"][k] = {"hari": Data._hari(), "kali": TAWARAN if hasil == "setuju" else kali, "minta": kini}
	Data.simpan()
	return hasil

# ------------------------------------------------------------------ jual dan incaran
static func alasan_tidak_jual(i: int) -> String:
	var d: Array = Data.tim["pemain"]
	if String(d[i].get("kartu", "")) != "":
		return "Pemain dari kartu tidak bisa dijual. Simpan di inventori lewat Tim saya."
	if d.size() <= MIN_SKUAD:
		return "Skuad tinggal %d, tidak bisa dijual lagi" % MIN_SKUAD
	if peran(d[i]) == 0 and d.filter(func(p: Dictionary) -> bool: return peran(p) == 0).size() <= 1:
		return "Ini kiper terakhirmu"
	return ""

static func jual(i: int) -> int:
	if alasan_tidak_jual(i) != "":
		return 0
	var d: Array = Data.tim["pemain"]
	var p: Dictionary = d[i]
	var h := harga_jual(p)
	if i < 5:      # tempatnya diisi cadangan terbaik untuk peran itu
		var j := 5
		for x in range(5, d.size()):
			if Skuad.nilai(d[x], i) > Skuad.nilai(d[j], i):
				j = x
		d[i] = d[j]
		d.remove_at(j)
	else:
		d.remove_at(i)
	Data.koin += h
	_riwayat("jual", p, h)
	Data.simpan()
	return h

static func incar(kunci: String) -> void:
	var a: Array = data()["incaran"]
	if a.has(kunci):
		a.erase(kunci)
	else:
		a.append(kunci)
	Data.simpan()
