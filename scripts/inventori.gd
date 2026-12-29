extends RefCounted
## Inventori pemain: semua orang yang kamu punya di luar skuad. Kartu Pahlawan yang
## terbuka di gacha menjadi pemain sungguhan di sini atau langsung di Tim saya.
## Simpanannya di Data.klub.inventori; pemain dari kartu membawa "kartu" (id) dan "tingkat".

const Skuad = preload("res://scripts/skuad.gd")
const Bursa = preload("res://scripts/bursa.gd")
const Foto = preload("res://scripts/foto_kartu.gd")
const POSISI := {"GK": 0, "FIXO": 1, "ALA": 2, "PIVO": 4}

static var _ingat := {}      # koleksi dan isi gacha terakhir dari server, per akun

static func daftar() -> Array:
	if not Data.klub.get("inventori") is Array:
		Data.klub["inventori"] = []
	return Data.klub["inventori"]

static func skuad() -> Array:
	return Data.tim["pemain"]

static func _punya(orang: Array, id: String) -> bool:
	return orang.any(func(p: Dictionary) -> bool: return String(p.get("kartu", "")) == id)

## Letak pemain kartu: "tim", "inventori", atau "" kalau belum punya.
static func letak(id: String) -> String:
	return "tim" if _punya(skuad(), id) else ("inventori" if _punya(daftar(), id) else "")

# ------------------------------------------------------------------ kartu jadi pemain
## Lengkapi data card. Item server baru sudah lengkap; item lama tanpa
## rating tetap tampil sebagai card fiktif yang sama tiap dibuka.
static func lengkapi(item: Dictionary) -> Dictionary:
	var d := item.duplicate(true)
	var tingkat := String(d.get("tingkat", "biasa"))
	var benih := Foto.benih(String(d.get("id", d.get("nama", "kartu"))))
	if int(d.get("rating", 0)) <= 0:
		d["rating"] = {"legenda": 90, "epik": 83, "langka": 75}.get(tingkat, 66) + benih % 5
	if String(d.get("posisi", "")) not in ["GK", "FIXO", "ALA", "PIVO"]:
		d["posisi"] = ["ALA", "PIVO", "FIXO", "GK"][benih % 4]
	if String(d.get("negara", "")) == "":
		var negara: Array = [["Arunika", "ARU"], ["Samudra", "SAM"], ["Kirana", "KIR"],
			["Teja", "TEJ"], ["Wira", "WIR"], ["Larik", "LAR"]][benih % 6]
		d["negara"] = negara[0]
		d["kodeNegara"] = negara[1]
	if String(d.get("klub", "")) == "":
		d["klub"] = ["Kampung United", "Gang Emas", "Bintang Pasar", "Elang Gang",
			"Banteng Kota", "Samudra FC"][benih % 6]
	if String(d.get("gaya", "")) == "":
		d["gaya"] = ["Pekerja Keras", "Gocek Kampung", "Lari Sayap", "Pemburu Gol"][benih % 4]
	var st: Dictionary = d.get("statistik", {})
	if st.is_empty():
		var r := int(d["rating"])
		var geser: Array = {"GK": [-24, -44, -4, -18, 8, 2], "FIXO": [-8, -14, 2, -6, 8, 6],
			"ALA": [6, -4, 4, 6, -18, -6], "PIVO": [2, 8, -4, 4, -26, 0]}[String(d["posisi"])]
		var kunci := ["lari", "tembak", "oper", "gocek", "jaga", "fisik"]
		st = {}
		for i in kunci.size():
			st[kunci[i]] = clampi(r + int(geser[i]) + (benih >> (i * 2)) % 5 - 2, 30, 99)
		d["statistik"] = st
	return d

## Angka kemampuannya angka di kartu, digeser rata supaya nilainya di posisinya
## sama dengan nilai yang tertulis di kartu. Wajah dan dandanannya orang di fotonya.
static func dari_kartu(item: Dictionary) -> Dictionary:
	item = lengkapi(item)
	var id := Foto.kunci(item)
	var b := Foto.benih(id)
	var posisi: int = POSISI.get(String(item.get("posisi", "ALA")), 2)
	if posisi == 2:
		posisi += b % 2
	var st: Dictionary = item.get("statistik", {}) if item.get("statistik") is Dictionary else {}
	var m := {}
	for k in Skuad.MAMPU:
		m[k] = clampi(int(st.get("jaga" if k == "tahan" else k, 60)), 20, 99)
	var kata := String(item.get("nama", "Pemain")).split(" ", false, 1)
	var rupa: Dictionary = Foto.seragam(item)
	var p := {"nama": (kata[0] if kata.size() > 0 else "Pemain").left(14), "marga": kata[1] if kata.size() > 1 else "",
		"asal": String(item.get("negara", "")), "umur": 18 + b % 13, "posisi": posisi, "mampu": m, "wajah": b,
		"nomor": int(rupa["Nomor"]), "tampil": (rupa["Tampil"] as Dictionary).duplicate(), "bawaan": {"kaki": 0},
		"kartu": id, "tingkat": String(item.get("tingkat", "biasa"))}
	var target := clampi(int(item.get("rating", 60)), 20, 99)
	for i in 12:      # dijepit 20 sampai 99, jadi digeser beberapa kali sampai pas
		var beda := target - Skuad.nilai(p, posisi)
		if beda == 0:
			break
		for k in m:
			m[k] = clampi(m[k] + beda, 20, 99)
	return p

## Isi gacha buatan admin bisa berupa barang lain (seragam, lencana); itu tetap koleksi saja.
static func berupa_pemain(item: Dictionary) -> bool:
	var jenis := String(item.get("jenis", "")).to_lower()
	return jenis == "" or jenis.contains("pemain")      # posisi tidak dipakai: server mengisinya di semua barang

## Kartu baru: masuk cadangan kalau skuad masih longgar, selain itu ke inventori.
static func terima(item: Dictionary) -> String:
	var id := Foto.kunci(item)
	if letak(id) != "" or not berupa_pemain(item):
		return ""
	var p := dari_kartu(item)
	if skuad().size() < Bursa.MAKS_SKUAD:
		_masuk(p)
		return "tim"
	daftar().append(p)
	return "inventori"

static func _masuk(p: Dictionary, ke := -1) -> void:
	var dipakai: Array = skuad().map(func(x: Dictionary) -> int: return int(x["nomor"]))
	var n := int(p.get("nomor", 20))
	while dipakai.has(n):
		n = wrapi(n + 1, 1, 100)
	p["nomor"] = n
	if ke < 0:
		skuad().append(p)
	else:
		skuad()[ke] = p

## Kartu yang sudah lama dimiliki juga jadi pemain. Mengembalikan jumlah yang baru masuk.
static func selaras(koleksi: Array, isi: Array) -> int:
	_ingat = {"akun": Online.username, "koleksi": koleksi, "isi": isi}
	var n := 0
	for x in isi:
		if x is Dictionary and Foto.kunci(x) in koleksi and String(x.get("nama", "")) != "" and terima(x) != "":
			n += 1
	if n > 0:
		Data.simpan()
	return n

## Ambil koleksi dari server sekali per akun, untuk layar Tim saya yang dibuka sebelum layar gacha.
static func segarkan() -> int:
	if not Online.sudah_masuk():
		return 0
	if String(_ingat.get("akun", "")) == Online.username:
		return selaras(_ingat["koleksi"], _ingat["isi"])
	var akun := Online.username
	var r := await Online.gacha_online()
	if not bool(r.get("ok", false)) or akun != Online.username:
		return 0
	var g = r["data"].get("gacha", {})
	return selaras(r["data"].get("koleksi", []), g.get("isi", []) if g is Dictionary else [])

# ------------------------------------------------------------------ pindah antara skuad dan inventori
static func _kiper(a: Array) -> int:
	return a.filter(func(p: Dictionary) -> bool: return Bursa.peran(p) == 0).size()

static func alasan_tidak_simpan(i: int) -> String:
	var d := skuad()
	if d.size() <= Bursa.MIN_SKUAD:
		return "Skuad paling sedikit %d pemain" % Bursa.MIN_SKUAD
	if Bursa.peran(d[i]) == 0 and _kiper(d) <= 1:
		return "Ini kiper terakhirmu"
	return ""

## Pemain skuad ke inventori. Tempat inti yang kosong diisi cadangan terbaik untuk peran itu.
static func simpan(i: int) -> bool:
	if alasan_tidak_simpan(i) != "":
		return false
	var d := skuad()
	daftar().append(d[i])
	if i < 5:
		var j := _cadangan_terbaik(i)
		d[i] = d[j]
		d.remove_at(j)
	else:
		d.remove_at(i)
	Data.simpan()
	return true

static func _cadangan_terbaik(peran: int) -> int:
	var d := skuad()
	var j := 5
	for x in range(5, d.size()):
		if Skuad.nilai(d[x], peran) > Skuad.nilai(d[j], peran):
			j = x
	return j

## Tempat inti untuk pemain ini; dua ala, dipilih yang isinya paling lemah.
static func tempat_inti(p: Dictionary) -> int:
	var r := Bursa.peran(p)
	if r in [2, 3]:
		return 2 if Skuad.nilai(skuad()[2], 2) <= Skuad.nilai(skuad()[3], 3) else 3
	return r

## Cadangan ke inti: bertukar tempat dengan inti di posisinya.
static func jadikan_inti(i: int) -> Dictionary:
	var d := skuad()
	var r := tempat_inti(d[i])
	var lama: Dictionary = d[r]
	d[r] = d[i]
	d[i] = lama
	Data.simpan()
	return lama

## Pemain inventori masuk skuad. Skuad penuh: cadangan terlemah yang menyingkir ke
## inventori, tapi kiper terakhir tidak pernah disingkirkan. inti: langsung ke lima inti.
## Mengembalikan pemain yang menyingkir dari skuad, kosong kalau tidak ada.
static func masukkan(i_inv: int, inti := false) -> Dictionary:
	var inv := daftar()
	var p: Dictionary = inv[i_inv]
	inv.remove_at(i_inv)
	var d := skuad()
	var keluar := {}
	var ke := d.size()
	if d.size() < Bursa.MAKS_SKUAD:
		_masuk(p)
	else:
		ke = -1
		for x in range(5, d.size()):
			if Bursa.peran(d[x]) == 0 and Bursa.peran(p) != 0 and _kiper(d) <= 1:
				continue
			if ke < 0 or _nilai(d[x]) < _nilai(d[ke]):
				ke = x
		keluar = d[ke]
		d[ke] = {"nomor": 0}      # nomor yang menyingkir boleh dipakai yang masuk
		_masuk(p, ke)
		inv.append(keluar)
	if inti:
		jadikan_inti(ke)
	Data.simpan()
	return keluar

static func _nilai(p: Dictionary) -> int:
	return Skuad.nilai(p, Bursa.peran(p))

## Skuad terbaik dari semua orang yang kamu punya: lima inti paling cocok, satu kiper
## cadangan, sisanya nilai tertinggi. Yang tidak terpakai tinggal di inventori.
static func terbaik() -> int:
	var semua: Array = skuad() + daftar()
	var lama: Array = skuad().slice(0, 5)
	var isi: Array = semua.duplicate()
	var baru := []
	for r in [0, 4, 1, 2, 3]:
		var baik = null
		for p in isi:
			if baik == null or Skuad.nilai(p, r) > Skuad.nilai(baik, r):
				baik = p
		baru.append([r, baik])
		isi.erase(baik)
	baru.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	baru = baru.map(func(x: Array) -> Dictionary: return x[1])
	isi.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _nilai(a) > _nilai(b))
	for p in isi:
		if Bursa.peran(p) == 0:
			baru.append(p)
			break
	for p in isi:
		if baru.size() >= Bursa.MAKS_SKUAD:
			break
		if not baru.any(func(x: Dictionary) -> bool: return is_same(x, p)):
			baru.append(p)
	var sisa := semua.filter(func(p: Dictionary) -> bool: return not baru.any(func(x: Dictionary) -> bool: return is_same(x, p)))
	Data.tim["pemain"] = []
	for p in baru:
		_masuk(p)
	Data.klub["inventori"] = sisa
	Data.simpan()
	return range(5).filter(func(i: int) -> bool: return not lama.any(func(x: Dictionary) -> bool: return is_same(x, baru[i]))).size()
