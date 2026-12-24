extends RefCounted
## Catatan klub: riwayat laga, rekor, piala, tonggak, dan pencetak gol turnamen. Simpanannya di Data.klub.

const Skuad = preload("res://scripts/skuad.gd")

## Tonggak klub: [kunci catatan, tulisan, sasaran bertingkat]
const TONGGAK := [
	["gol", "Cetak %d gol", [25, 100, 250, 500, 1000]],
	["menang", "Menang %d kali", [5, 25, 60, 120, 250]],
	["nirbobol", "%d laga tanpa kebobolan", [3, 15, 40, 80]],
	["main", "Mainkan %d laga", [10, 50, 150, 300]],
	["runtun_maks", "Menang %d kali beruntun", [3, 6, 10, 15]],
	["piala", "Raih %d piala", [1, 3, 8, 15]]]

static func kosong() -> Dictionary:
	return {"riwayat": [], "catatan": {"main": 0, "menang": 0, "seri": 0, "kalah": 0, "gol": 0, "bobol": 0, "nirbobol": 0, "runtun_maks": 0, "besar": {}}, "piala": {}, "tonggak": {}}

## Lengkapi simpanan lama dengan bagian yang belum ada.
static func rapikan(k: Dictionary, juara: Array) -> Dictionary:
	var baru := k.is_empty()
	var d := kosong()
	for a in d:
		if not k.has(a):
			k[a] = d[a]
	for a in d["catatan"]:
		if not k["catatan"].has(a):
			k["catatan"][a] = d["catatan"][a]
	if baru:
		for t in juara:
			k["piala"][str(int(t))] = 1
	return k

static func jumlah_piala() -> int:
	var n := 0
	for t in Data.klub["piala"]:
		n += int(Data.klub["piala"][t])
	return n

static func nilai_catatan(kunci: String) -> int:
	return jumlah_piala() if kunci == "piala" else int(Data.klub["catatan"].get(kunci, 0))

## Satu laga selesai. res: hasil dari match.gd dengan timmu di urutan pertama.
static func catat(res: Dictionary, lawan: Dictionary, acara: String) -> void:
	var c: Dictionary = Data.klub["catatan"]
	var s: Array = res["skor"]
	var a := int(s[0])
	var b := int(s[1])
	c["main"] = int(c["main"]) + 1
	c["gol"] = int(c["gol"]) + a
	c["bobol"] = int(c["bobol"]) + b
	var hasil := hasil_huruf(res)
	c[{"M": "menang", "S": "seri", "K": "kalah"}[hasil]] = int(c[{"M": "menang", "S": "seri", "K": "kalah"}[hasil]]) + 1
	if b == 0:
		c["nirbobol"] = int(c["nirbobol"]) + 1
	c["runtun_maks"] = maxi(int(c["runtun_maks"]), Data.runtun)
	var besar: Dictionary = c["besar"]
	if a > b and (besar.is_empty() or a - b > int(besar["skor"][0]) - int(besar["skor"][1])):
		c["besar"] = {"skor": [a, b], "lawan": lawan.get("nama", "")}
	var logo := {}
	for k in ["kode", "nama", "logo_bentuk", "logo_warna", "jersey", "logo_isi"]:
		if lawan.has(k):
			logo[k] = lawan[k].to_html(false) if lawan[k] is Color else lawan[k]
	var baris := {"lawan": logo, "skor": [a, b], "hasil": hasil, "acara": acara}
	if res.get("pen") != null:
		baris["pen"] = [int(res["pen"][0]), int(res["pen"][1])]
	if hasil == "M" and String(lawan.get("id", "")).begins_with("ai"):
		preload("res://scripts/bursa.gd").data()["kalah"][lawan["id"]] = 1
	var r: Array = Data.klub["riwayat"]
	r.push_front(baris)
	r.resize(mini(r.size(), 20))

static func hasil_huruf(res: Dictionary) -> String:
	var s: Array = res["skor"]
	var p = res.get("pen")
	if s[0] > s[1] or (p != null and p[0] > p[1]):
		return "M"
	return "S" if s[0] == s[1] and p == null else "K"

# ------------------------------------------------------------------ tonggak
## Tonggak ke-i sekarang: {teks, kini, sasaran, tingkat, siap, xp, koin}; kosong kalau semuanya sudah diraih.
static func tonggak(i: int) -> Dictionary:
	var t: Array = TONGGAK[i]
	var n := int(Data.klub["tonggak"].get(t[0], 0))
	if n >= t[2].size():
		return {}
	var kini := nilai_catatan(t[0])
	return {"i": i, "teks": String(t[1]) % t[2][n], "kini": mini(kini, t[2][n]), "sasaran": t[2][n], "tingkat": n, "siap": kini >= t[2][n], "xp": 60 + 80 * n, "koin": 100 + 150 * n}

static func ambil_tonggak(i: int) -> Dictionary:
	var t := tonggak(i)
	if t.is_empty() or not t["siap"]:
		return {}
	Data.klub["tonggak"][TONGGAK[i][0]] = int(t["tingkat"]) + 1
	Data.koin += int(t["koin"])
	Data.tambah_xp(int(t["xp"]))
	Data.simpan()
	return t

## Tonggak yang paling dekat, yang sudah bisa diambil selalu di depan.
static func tonggak_dekat() -> Array:
	var out := []
	for i in TONGGAK.size():
		var t := tonggak(i)
		if not t.is_empty():
			out.append(t)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["kini"]) / a["sasaran"] > float(b["kini"]) / b["sasaran"])
	return out

# ------------------------------------------------------------------ turnamen
## Sasaran sampingan satu turnamen: [kunci, tulisan, sasaran]
static func target(tingkat: int) -> Array:
	return [["final", "Masuk final", 1], ["gol", "Cetak %d gol" % (8 + tingkat), 8 + tingkat], ["nirbobol", "%d laga tanpa kebobolan" % (1 + int(tingkat >= 3)), 1 + int(tingkat >= 3)]]

static func hadiah_target(tingkat: int) -> Array:
	return [40 + 30 * tingkat, 40 + 40 * tingkat]      # XP dan koin tiap sasaran

static func maju_target(k: Dictionary, kunci: String) -> int:
	if kunci == "final":
		return int(k["laga"].any(func(l: Dictionary) -> bool: return l["fase"] == "final" and (l["a"] == 0 or l["b"] == 0)))
	return int(k.get("maju", {}).get(kunci, 0))

## Hitung hasil laga untuk sasaran turnamen dan bagikan hadiahnya. Mengembalikan tulisan sasaran yang baru tercapai.
static func cek_target(k: Dictionary, skor := []) -> Array:
	var m: Dictionary = k.get("maju", {})
	if not skor.is_empty():
		m["gol"] = int(m.get("gol", 0)) + int(skor[0])
		m["nirbobol"] = int(m.get("nirbobol", 0)) + int(skor[1] == 0)
	k["maju"] = m
	var sudah: Array = k.get("target", [])
	k["target"] = sudah
	var out := []
	var h := hadiah_target(int(k["tingkat"]))
	for t in target(int(k["tingkat"])):
		if not sudah.has(t[0]) and maju_target(k, t[0]) >= t[2]:
			sudah.append(t[0])
			Data.koin += h[1]
			out.append({"teks": t[1], "xp": h[0], "koin": h[1]})
	return out

static func _catat_orang(k: Dictionary, tim: int, nomor: int, nama: String, gol: int, umpan: int) -> void:
	if gol + umpan <= 0:
		return
	if not k.has("orang"):
		k["orang"] = {}
	var id := "%d/%d" % [tim, nomor]
	var o: Dictionary = k["orang"].get(id, {"tim": tim, "nama": nama, "nomor": nomor, "gol": 0, "umpan": 0})
	o["gol"] = int(o["gol"]) + gol
	o["umpan"] = int(o["umpan"]) + umpan
	k["orang"][id] = o

## Hasil laga yang dimainkan: rapor kedua tim dari match.gd.
static func catat_rapor(k: Dictionary, tim: int, rapor: Array) -> void:
	for r in rapor:
		_catat_orang(k, tim, int(r["nomor"]), String(r["nama"]), int(r["gol"]), int(r["umpan"]))

## Laga antartim lain: gol dibagi menurut posisi dan kemampuan menembak.
static func bagi_gol(k: Dictionary, tim: int, t: Dictionary, gol: int, rng: RandomNumberGenerator) -> void:
	Skuad.lengkap(t)
	var d: Array = t["pemain"]
	var acak := func(sifat: String, bukan: int) -> int:
		var bobot := []
		for i in 7:
			var b := 0.0 if i == bukan or i >= d.size() or int(d[i].get("posisi", i)) == 0 else pow(float(d[i]["mampu"][sifat]) / 60.0, 3.0) * (1.0 if i < 5 else 0.35)
			bobot.append(b)
		return rng.rand_weighted(PackedFloat32Array(bobot))
	for g in gol:
		var i: int = acak.call("tembak", -1)
		_catat_orang(k, tim, int(d[i]["nomor"]), String(d[i]["nama"]), 1, 0)
		if rng.randf() < 0.7:
			var u: int = acak.call("oper", i)
			_catat_orang(k, tim, int(d[u]["nomor"]), String(d[u]["nama"]), 0, 1)

static func teratas(k: Dictionary, sifat: String, n := 5) -> Array:
	var out: Array = k.get("orang", {}).values().filter(func(o: Dictionary) -> bool: return int(o[sifat]) > 0)
	var lain := "umpan" if sifat == "gol" else "gol"
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a[sifat]) != int(b[sifat]):
			return int(a[sifat]) > int(b[sifat])
		if int(a[lain]) != int(b[lain]):
			return int(a[lain]) > int(b[lain])
		return String(a["nama"]) < String(b["nama"]))
	return out.slice(0, n)
