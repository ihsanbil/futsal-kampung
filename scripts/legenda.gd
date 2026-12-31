extends RefCounted
## Karier pemain: satu orang buatanmu, dari tim gang sampai timnas. Semua simpanannya di Data.legenda.
## Karier ini berjalan di dalam Liga Lokal Indonesia: lima tingkat liga fiktif
## (gang, kampung, kecamatan, kota, nusantara), delapan tim lokal tiap tingkat.
## Satu musim: 7 pekan liga, semua tim bertemu sekali, lalu semifinal dan final
## untuk empat teratas, juara di akhir musim, lalu tawaran klub untuk musim baru.
## Yang mengurus laganya sendiri: satu_orang.gd. Layarnya: layar/legenda.gd dan layar/legenda_baru.gd.

const Skuad = preload("res://scripts/skuad.gd")
const Klub = preload("res://scripts/klub.gd")

const UMUR_AWAL := 16
const UMUR_TURUN := 31             # mulai umur ini kemampuan menurun tiap musim
const UMUR_HABIS := 37             # musim terakhir
const PEKAN := 7
## Nama liga tiap tingkat. Nama timnya fiktif lokal di Data.NAMA_LAWAN:
## tim gang berbunga, kampung, kecamatan, kota, lalu julukan daerah nusantara.
## Tidak memakai nama klub atau merek nyata mana pun.
const NAMA_LIGA := ["Liga Gang", "Liga Kampung", "Liga Kecamatan", "Liga Kota", "Liga Nusantara"]
## Kekuatan dasar tim liga tiap tingkat, naik bertahap. Tingkat pertama pun
## sudah cukup kompeten supaya laga tidak berakhir belasan gol sebelah pihak,
## dan timmu sendiri sama kuatnya, jadi yang membedakan adalah permainanmu.
const KUAT_DASAR := [0.27, 0.39, 0.51, 0.63, 0.75]
const STATUS := ["Cadangan", "Rotasi", "Pemain inti", "Andalan"]
const BATAS_STATUS := [0.0, 35.0, 52.0, 80.0]
const NILAI_TIMNAS := 70
const POSISI_ARTI := {1: "Bertahan dan memulai serangan", 2: "Lincah di sisi kiri", 3: "Lincah di sisi kanan", 4: "Paling depan, pencetak gol"}
## Tugas dari pelatih: [jenis di rapor, tulisan, sasaran, posisi yang sering mendapatnya]
const TUGAS := [
	["gol", "Cetak %d gol", 1, [4, 4, 3, 2]],
	["umpan_gol", "Beri %d umpan gol", 1, [2, 3, 1]],
	["oper", "%d operan sampai ke kawan", 6, [1, 2, 3, 4]],
	["rebut", "Rebut bola %d kali", 2, [1, 1, 2, 3]],
	["ke_gawang", "%d tembakan ke gawang", 2, [4, 3, 2]],
	["kecele", "Lewati lawan %d kali", 2, [2, 3, 4]]]
const NEGARA := [
	{"nama": "Thailand", "kode": "THA", "jersey": "1f5fd1", "celana": "1f5fd1", "kuat": 0.80, "orang": ["Somchai", "Anan", "Niran", "Prasert", "Sakda", "Wichai", "Arthit", "Boon", "Kiet", "Tawan"]},
	{"nama": "Vietnam", "kode": "VIE", "jersey": "c8102e", "celana": "c8102e", "kuat": 0.74, "orang": ["Minh", "Tuan", "Duc", "Hung", "Long", "Quang", "Nam", "Khoa", "Phong", "Thanh"]},
	{"nama": "Malaysia", "kode": "MAS", "jersey": "f2b705", "celana": "1b1b20", "kuat": 0.68, "orang": ["Faizal", "Azman", "Syafiq", "Hafizi", "Razak", "Nizam", "Zulkifli", "Amirul", "Farhan", "Khairul"]},
	{"nama": "Filipina", "kode": "PHI", "jersey": "f4f4f4", "celana": "1f5fd1", "kuat": 0.60, "orang": ["Jun", "Marco", "Rafael", "Paolo", "Miguel", "Dante", "Andres", "Carlo", "Ramon", "Nico"]}]

static var _simpan_tim := {}       # "tingkat/i" -> tim lengkap

static func ada() -> bool:
	return not Data.legenda.is_empty()

static func aku() -> Dictionary:
	return Data.legenda["aku"]

static func nilai_aku() -> int:
	return Skuad.nilai(aku(), int(aku()["posisi"]))

# ------------------------------------------------------------------ tim
static func nama_liga(tingkat: int) -> String:
	return NAMA_LIGA[clampi(tingkat, 1, NAMA_LIGA.size()) - 1]

## Kekuatan satu tim liga: dasar tingkatnya, digeser sedikit dan tetap
## menurut nomor timnya, supaya ada tim unggulan dan tim lemah tiap musim
## tanpa berubah-ubah di tengah musim.
static func kuat_tim(tingkat: int, i: int) -> float:
	return clampf(KUAT_DASAR[clampi(tingkat, 1, KUAT_DASAR.size()) - 1] + float((i * 5 + tingkat * 3) % 5 - 2) * 0.02, 0.0, 1.0)

static func tim(tingkat: int, i: int) -> Dictionary:
	var k := "%d/%d" % [tingkat, i]
	if not _simpan_tim.has(k):
		var rng := RandomNumberGenerator.new()
		rng.seed = tingkat * 100 + i
		var t := Data.lawan(tingkat, i, rng)
		t["kekuatan"] = kuat_tim(tingkat, i)
		_simpan_tim[k] = Skuad.lengkap(t)
	return _simpan_tim[k]

static func rata(tingkat: int, i: int) -> int:
	return Skuad.rata(tim(tingkat, i))

## Tim dengan kamu di dalamnya: kamu menempati posisimu, pemilik lamanya jadi
## cadangan, dan cadangan yang tempatnya dipakai pemilik lama tetap di skuad
## (pindah ke urutan terakhir). Tidak ada pemain yang hilang dari skuad.
static func sisipkan(asal: Dictionary, p: Dictionary) -> Dictionary:
	var t: Dictionary = asal.duplicate(true)
	var d: Array = t["pemain"]
	var pos := clampi(int(p.get("posisi", 4)), 1, 4)
	for x in d:
		if int(x["nomor"]) == int(p["nomor"]):
			x["nomor"] = 30 + int(x["nomor"]) % 60
		if String(x["nama"]) == String(p["nama"]):
			x["nama"] = Skuad.NAMA[(Skuad.NAMA.find(x["nama"]) + 11) % Skuad.NAMA.size()]
	if d.size() > 5 + pos:
		var cadangan = d[5 + pos]
		d[5 + pos] = d[pos]
		d.append(cadangan)
	elif d.size() > pos:
		d.append(d[pos])
	d[pos] = p
	return t

static func timku() -> Dictionary:
	return sisipkan(tim(int(Data.legenda["tingkat"]), int(Data.legenda["klub"])), aku())

static func timnas() -> Dictionary:
	var t := {"id": "timnas", "nama": "Indonesia", "kode": "INA", "jersey": "c8102e", "celana": "f4f4f4", "kaos": "c8102e", "kiper": "1fa34a", "aksen": "f4f4f4",
		"logo_bentuk": 0, "logo_isi": 4, "logo_warna": "f4f4f4", "motif": 0, "hias": {"kaus": 1, "celana": 1, "huruf": 1, "kilap": 1}, "benih": 71, "kekuatan": 0.76}
	return sisipkan(Skuad.lengkap(t), aku())

static func negara(i: int) -> Dictionary:
	var n: Dictionary = NEGARA[i]
	var nomor := [1, 5, 8, 14, 9]
	var d := []
	for r in 5:
		d.append({"nama": n["orang"][r], "nomor": nomor[r]})
	var t := Skuad.lengkap({"id": "negara%d" % i, "nama": n["nama"], "kode": n["kode"], "jersey": n["jersey"], "celana": n["celana"], "kaos": n["jersey"], "kiper": "7b2fd0",
		"logo_bentuk": (i + 1) % 6, "logo_isi": (i * 2 + 1) % 9, "logo_warna": "f4f4f4", "motif": [4, 0, 2, 5][i], "hias": {"kaus": i % 3, "celana": 1, "huruf": i % 3, "kilap": 1},
		"benih": 90 + i * 7, "kekuatan": n["kuat"], "pemain": d})
	for r in range(5, 10):
		t["pemain"][r]["nama"] = n["orang"][r]
	return t

# ------------------------------------------------------------------ mulai
## Kemampuan remaja 16 tahun di posisi itu.
static func calon(posisi: int) -> Dictionary:
	return Skuad.buat("legenda/%d" % posisi, posisi, 0.06)

static func baru(orang: Dictionary, klub: int) -> void:
	var p := calon(int(orang["posisi"]))
	for k in orang:
		p[k] = orang[k]
	p["umur"] = UMUR_AWAL
	p["bawaan"] = {"kaki": 0}
	if not p.has("tampil"):
		p["tampil"] = {}
	Data.legenda = {"aku": p, "tingkat": 1, "klub": klub, "musim": 0, "percaya": 0.0, "poin": 3, "karier": _kosong(), "riwayat": [], "piala": [], "kabar": [], "skors": 0,
		"timnas": {"main": 0, "gol": 0, "lawan": [], "hasil": "", "kini": 0}, "fase": "liga", "tawaran": []}
	_pindah(1, klub)
	_musim_baru()

static func _kosong() -> Dictionary:
	return {"laga": 0, "gol": 0, "umpan": 0, "nilai": 0.0, "terbaik": 0, "tugas": 0, "kuning": 0, "merah": 0}

static func _pindah(tingkat: int, klub: int) -> void:
	var L := Data.legenda
	L["tingkat"] = tingkat
	L["klub"] = klub
	L["percaya"] = percaya_awal(tingkat, klub)

## Sejauh mana pelatih klub itu langsung percaya: dari kemampuanmu dibanding rata-rata timnya.
static func percaya_awal(tingkat: int, klub: int) -> float:
	return clampf(38.0 + (nilai_aku() - rata(tingkat, klub)) * 3.0, 12.0, 74.0)

static func _musim_baru() -> void:
	var L := Data.legenda
	L["musim"] = int(L["musim"]) + 1
	L["fase"] = "liga"
	L["laga"] = _jadwal()
	L["orang"] = {}
	L["ini"] = _kosong()
	L["tawaran"] = []
	L["hasil_musim"] = {}
	L["timnas"]["lawan"] = []
	L["timnas"]["hasil"] = ""
	L["timnas"]["kini"] = 0
	tugas_baru()

## Semua bertemu sekali: tujuh pekan, empat laga tiap pekan.
static func _jadwal() -> Array:
	var out := []
	var urut := [0, 1, 2, 3, 4, 5, 6, 7]
	for r in PEKAN:
		for i in 4:
			out.append({"a": urut[i], "b": urut[7 - i], "ronde": r + 1, "fase": "liga", "skor": null, "pen": null})
		urut.insert(1, urut.pop_back())
	return out

# ------------------------------------------------------------------ laga berikutnya
static func klubku() -> int:
	return int(Data.legenda["klub"])

static func di_timnas() -> bool:
	return Data.legenda["fase"] == "timnas"

## Laga klubmu yang belum dimainkan, atau kosong bila musim sudah habis.
static func berikut() -> Dictionary:
	var L := Data.legenda
	if L["fase"] == "timnas":
		var t: Dictionary = L["timnas"]
		return {"fase": ["tn_semi", "tn_final"][int(t["kini"])], "lawan": int(t["lawan"][int(t["kini"])]), "ronde": 0}
	if L["fase"] in ["akhir", "pensiun"]:
		return {}
	for l in L["laga"]:
		if l["skor"] == null and (int(l["a"]) == klubku() or int(l["b"]) == klubku()):
			return l
	return {}

static func lawan_berikut() -> Dictionary:
	var l := berikut()
	if l.is_empty():
		return {}
	if di_timnas():
		return negara(int(l["lawan"]))
	return tim(int(Data.legenda["tingkat"]), int(l["b"]) if int(l["a"]) == klubku() else int(l["a"]))

static func nama_fase(l: Dictionary) -> String:
	return {"semi": "Semifinal", "final": "Final", "tn_semi": "Semifinal Piala Asia Tenggara", "tn_final": "Final Piala Asia Tenggara"}.get(l.get("fase", ""), "Pekan %d dari %d" % [int(l.get("ronde", 1)), PEKAN])

static func lapangan() -> String:
	if di_timnas():
		return "arena"
	return Data.TINGKAT[int(Data.legenda["tingkat"]) - 1]["lapangan"]

static func status() -> int:
	var n := 0
	for i in STATUS.size():
		if float(Data.legenda["percaya"]) >= BATAS_STATUS[i]:
			n = i
	return n

## Main sejak menit pertama? Pemain rotasi bergantian; yang masih cadangan masuk di babak kedua.
static func sejak_awal() -> bool:
	if di_timnas():
		return nilai_aku() >= NILAI_TIMNAS + 6
	var s := status()
	return s >= 2 or s == 1 and int(berikut().get("ronde", 0)) % 2 == 0

static func diskors() -> bool:
	return int(Data.legenda["skors"]) > 0 and not di_timnas()

# ------------------------------------------------------------------ tugas pelatih
static func tugas_baru() -> void:
	var L := Data.legenda
	var pos := int(aku()["posisi"])
	var pilihan := []
	for i in TUGAS.size():
		for x in TUGAS[i][3]:
			if x == pos and i != int(L.get("tugas", {}).get("i", -1)):
				pilihan.append(i)
	var i: int = pilihan.pick_random()
	var n: int = TUGAS[i][2]
	if n > 1 and berikut().get("fase", "") != "" and sejak_awal():
		n += [0, 1, 2][clampi(int(L["tingkat"]) / 2, 0, 2)] if TUGAS[i][0] == "oper" else int(int(L["tingkat"]) >= 4)
	elif n > 2:
		n -= 2
	L["tugas"] = {"i": i, "jenis": TUGAS[i][0], "sasaran": n}

static func teks_tugas(t: Dictionary) -> String:
	return String(TUGAS[int(t["i"])][1]) % int(t["sasaran"])

# ------------------------------------------------------------------ hasil
static func hitung(l: Dictionary) -> int:
	if l["pen"] != null:
		return int(l["a"]) if l["pen"][0] > l["pen"][1] else int(l["b"])
	if l["skor"][0] == l["skor"][1]:
		return -1
	return int(l["a"]) if l["skor"][0] > l["skor"][1] else int(l["b"])

static func _undi(ka: float, kb: float, gugur: bool, rng: RandomNumberGenerator, lama := 1.0) -> Array:
	var ga := Data._poisson(clampf(1.9 + (ka - kb) * 2.0, 0.4, 4.0) * lama, rng)
	var gb := Data._poisson(clampf(1.9 + (kb - ka) * 2.0, 0.4, 4.0) * lama, rng)
	var pen = null
	if gugur and ga == gb:
		pen = [rng.randi_range(3, 5), 0]
		pen[1] = pen[0] - 1
		if rng.randf() > 0.5 + (ka - kb) * 0.4:
			pen.reverse()
	return [[ga, gb], pen]

static func _simulasi(l: Dictionary, rng: RandomNumberGenerator) -> void:
	var L := Data.legenda
	var t := int(L["tingkat"])
	var a := tim(t, int(l["a"]))
	var b := tim(t, int(l["b"]))
	var h := _undi(float(a["kekuatan"]), float(b["kekuatan"]), l["fase"] != "liga", rng)
	l["skor"] = h[0]
	l["pen"] = h[1]
	Klub.bagi_gol(L, int(l["a"]), a, h[0][0], rng)
	Klub.bagi_gol(L, int(l["b"]), b, h[0][1], rng)

## Babak pertama yang kamu tonton dari bangku cadangan: {skor, gol: [[tim, urutan pemain, menit], ...]}.
static func babak_satu(a: Dictionary, b: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var h := _undi(float(a["kekuatan"]), float(b["kekuatan"]), false, rng, 0.42)
	var gol := []
	for t in 2:
		for n in int(h[0][t]):
			gol.append([t, [4, 4, 3, 2, 1][rng.randi() % 5], rng.randi_range(2, 19)])
	gol.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
	return {"skor": h[0], "gol": gol}

## Satu laga selesai kamu mainkan. res dari match.gd: skor, pen, rapor, rapor2, aku. Mengembalikan yang berubah untuk papan hasil.
static func catat(res: Dictionary) -> Dictionary:
	var L := Data.legenda
	var a: Dictionary = res["aku"]
	var s: Array = res["skor"]
	var menang: bool = s[0] > s[1] or (res["pen"] != null and res["pen"][0] > res["pen"][1])
	var n := float(a["nilai"])
	var tugas_ok := bool(a["tugas"])
	var naik := {"poin": maxi(1, roundi((n - 5.4) * 1.3)) + int(tugas_ok) + int(a["terbaik"]), "percaya0": float(L["percaya"]), "status0": status(), "tugas": tugas_ok}
	for w in [L["ini"], L["karier"]] if not di_timnas() else [L["karier"]]:
		w["laga"] = int(w["laga"]) + 1
		for k in ["gol", "umpan", "kuning", "merah"]:
			w[k] = int(w[k]) + int(a[k])
		w["nilai"] = float(w["nilai"]) + n
		w["terbaik"] = int(w["terbaik"]) + int(a["terbaik"])
		w["tugas"] = int(w["tugas"]) + int(tugas_ok)
	L["poin"] = int(L["poin"]) + int(naik["poin"])
	if not di_timnas():
		L["percaya"] = clampf(float(L["percaya"]) + clampf((n - 6.3) * 8.0, -9.0, 14.0) + (3.0 if menang else 0.0) + (5.0 if tugas_ok else -1.0) - 12.0 * int(a["merah"]), 0.0, 100.0)
	naik["percaya"] = float(L["percaya"])
	_kabar_laga(a, s, menang, naik)
	if di_timnas():
		_catat_timnas(s, res["pen"], menang, a)
		naik["status"] = status()
		return naik
	var l := berikut()
	var balik: bool = int(l["b"]) == klubku()
	l["skor"] = [int(s[1]), int(s[0])] if balik else [int(s[0]), int(s[1])]
	if res["pen"] != null and String(l["fase"]) != "liga":      # liga boleh seri, tidak ada adu penalti
		l["pen"] = [int(res["pen"][1]), int(res["pen"][0])] if balik else [int(res["pen"][0]), int(res["pen"][1])]
	Klub.catat_rapor(L, klubku(), res["rapor"])
	Klub.catat_rapor(L, int(l["a"]) if balik else int(l["b"]), res["rapor2"])
	if int(a["merah"]) > 0:
		L["skors"] = 1
	var fase0 := String(L["fase"])
	_lanjut(l)
	if fase0 not in ["akhir", "timnas"] and String(L["fase"]) in ["akhir", "timnas"]:
		naik["bonus"] = int(L.get("hasil_musim", {}).get("bonus", 0))
	naik["status"] = status()
	return naik

## Kartu merah laga lalu: laga ini kamu tonton saja.
static func lewati() -> Dictionary:
	var L := Data.legenda
	var l := berikut()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_simulasi(l, rng)
	L["skors"] = maxi(0, int(L["skors"]) - 1)
	var balik: bool = int(l["b"]) == klubku()
	var s := [int(l["skor"][1]), int(l["skor"][0])] if balik else [int(l["skor"][0]), int(l["skor"][1])]
	_kabar("%s %d - %d tanpa kamu" % [tim(int(L["tingkat"]), klubku())["nama"], s[0], s[1]])
	_lanjut(l)
	return {"skor": s}

## Laga lain di ronde yang sama dihitung, lalu musim bergeser ke tahap berikutnya bila perlu.
static func _lanjut(l: Dictionary) -> void:
	var L := Data.legenda
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for x in L["laga"]:
		if x["skor"] == null and int(x["ronde"]) == int(l["ronde"]):
			_simulasi(x, rng)
	_majukan(rng)
	if L["fase"] != "akhir":
		tugas_baru()

static func _laga_fase(f: String) -> Array:
	return (Data.legenda["laga"] as Array).filter(func(l: Dictionary) -> bool: return l["fase"] == f)

static func _majukan(rng: RandomNumberGenerator) -> void:
	var L := Data.legenda
	while true:
		if (L["laga"] as Array).any(func(l: Dictionary) -> bool: return l["skor"] == null):
			if not berikut().is_empty():
				return
			for l in L["laga"]:
				if l["skor"] == null:
					_simulasi(l, rng)
		match String(L["fase"]):
			"liga":
				var k := klasemen()
				L["fase"] = "semi"
				for d in [[0, 3], [1, 2]]:
					L["laga"].append({"a": k[d[0]]["i"], "b": k[d[1]]["i"], "ronde": PEKAN + 1, "fase": "semi", "skor": null, "pen": null})
				if peringkat() <= 4:
					_kabar("%s lolos ke semifinal" % tim(int(L["tingkat"]), klubku())["nama"])
			"semi":
				var m := _laga_fase("semi").map(func(l: Dictionary) -> int: return hitung(l))
				L["fase"] = "final"
				L["laga"].append({"a": m[0], "b": m[1], "ronde": PEKAN + 2, "fase": "final", "skor": null, "pen": null})
			"final":
				_akhiri(rng)
				return
			_:
				return

static func klasemen() -> Array:
	return klasemen_dari(_laga_fase("liga"))

static func klasemen_dari(laga: Array) -> Array:
	var out := []
	for i in 8:
		out.append({"i": i, "main": 0, "menang": 0, "seri": 0, "kalah": 0, "gm": 0, "gk": 0, "poin": 0})
	for l in laga:
		if l["skor"] == null:
			continue
		for s in 2:
			var o: Dictionary = out[int(l[["a", "b"][s]])]
			var g := int(l["skor"][s])
			var k := int(l["skor"][1 - s])
			o["main"] += 1
			o["gm"] += g
			o["gk"] += k
			o["menang"] += int(g > k)
			o["seri"] += int(g == k)
			o["kalah"] += int(g < k)
			o["poin"] += 3 if g > k else int(g == k)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x["poin"] != y["poin"]:
			return x["poin"] > y["poin"]
		if x["gm"] - x["gk"] != y["gm"] - y["gk"]:
			return x["gm"] - x["gk"] > y["gm"] - y["gk"]
		if x["gm"] != y["gm"]:
			return x["gm"] > y["gm"]
		return x["i"] < y["i"])
	return out

static func peringkat() -> int:
	var k := klasemen()
	for i in 8:
		if int(k[i]["i"]) == klubku():
			return i + 1
	return 8

## Juara liga musim ini (nomor tim pemenang final), atau -1 bila final belum dimainkan.
static func juara_musim() -> int:
	for l in _laga_fase("final"):
		if l["skor"] != null:
			return hitung(l)
	return -1

# ------------------------------------------------------------------ akhir musim
static func rata_nilai(w: Dictionary) -> float:
	return float(w["nilai"]) / maxf(1.0, float(w["laga"]))

## Bonus koin sekali di akhir musim, menurut sejauh mana timmu melaju.
## Wajar dibanding hadiah per laga dan harga toko: juara tingkat pertama
## 300 koin, naik 50 tiap tingkat; gugur lebih awal jauh lebih kecil.
static func bonus_musim() -> int:
	var t := int(Data.legenda["tingkat"])
	if juara_musim() == klubku():
		return 250 + 50 * t
	for f in ["final", "semi"]:
		for l in _laga_fase(f):
			if int(l["a"]) == klubku() or int(l["b"]) == klubku():
				return (120 + 30 * t) if f == "final" else (60 + 20 * t)
	return 30 + 10 * t

## Simpanan yang fasenya tidak cocok dengan laganya (rusak sebagian) digeser
## maju sampai ada laga berikutnya atau musimnya selesai, bukan macet.
static func perbaiki() -> void:
	if not ada() or String(Data.legenda["fase"]) not in ["liga", "semi", "final"]:
		return
	if not berikut().is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_majukan(rng)
	if String(Data.legenda["fase"]) not in ["akhir", "timnas", "pensiun"]:
		tugas_baru()

static func _akhiri(rng: RandomNumberGenerator) -> void:
	var L := Data.legenda
	var ini: Dictionary = L["ini"]
	var fin: Dictionary = _laga_fase("final")[0]
	var nama_liga_: String = nama_liga(int(L["tingkat"]))
	var piala := []
	if hitung(fin) == klubku():
		piala.append("Juara %s" % nama_liga_)
	var top := Klub.teratas(L, "gol", 1)
	var p := aku()
	var aku_top := func(d: Array) -> bool: return not d.is_empty() and int(d[0]["tim"]) == klubku() and int(d[0]["nomor"]) == int(p["nomor"])
	if aku_top.call(top):
		piala.append("Pencetak gol terbanyak")
	if aku_top.call(Klub.teratas(L, "umpan", 1)):
		piala.append("Pemberi umpan terbanyak")
	var r := rata_nilai(ini)
	if r >= 7.8 and int(ini["laga"]) >= 6:
		piala.append("Pemain terbaik musim ini")
	elif r >= 7.2 and int(p["umur"]) <= 19 and int(ini["laga"]) >= 6:
		piala.append("Pemain muda terbaik")
	for x in piala:
		L["piala"].append({"musim": int(L["musim"]), "nama": x})
	var bonus := bonus_musim()
	Data.koin += bonus
	L["hasil_musim"] = {"peringkat": peringkat(), "piala": piala, "rata": r, "nilai0": nilai_aku(), "bonus": bonus, "juara": hitung(fin)}
	L["riwayat"].push_front({"musim": int(L["musim"]), "tingkat": int(L["tingkat"]), "klub": klubku(), "umur": int(p["umur"]), "laga": int(ini["laga"]), "gol": int(ini["gol"]),
		"umpan": int(ini["umpan"]), "rata": r, "peringkat": peringkat(), "piala": piala})
	for x in piala:
		_kabar("%s: %s" % [p["nama"], x])
	_kabar("Bonus akhir musim %d koin" % bonus)
	if nilai_aku() >= NILAI_TIMNAS and r >= 6.8 and int(L["tingkat"]) >= 4:
		L["fase"] = "timnas"
		L["timnas"]["lawan"] = [rng.randi_range(1, 3), 0]
		_kabar("%s dipanggil timnas" % p["nama"])
		tugas_baru()
		return
	_buka_tawaran(rng)

static func _catat_timnas(_s: Array, _pen, menang: bool, a: Dictionary) -> void:
	var L := Data.legenda
	var t: Dictionary = L["timnas"]
	t["main"] = int(t["main"]) + 1
	t["gol"] = int(t["gol"]) + int(a["gol"])
	if menang and int(t["kini"]) == 0:
		t["kini"] = 1
		tugas_baru()
		return
	t["hasil"] = "juara" if menang else ("runner" if int(t["kini"]) == 1 else "gugur")
	if menang:
		L["piala"].append({"musim": int(L["musim"]), "nama": "Juara Piala Asia Tenggara"})
		L["hasil_musim"]["piala"].append("Juara Piala Asia Tenggara")
		L["riwayat"][0]["piala"] = L["hasil_musim"]["piala"]
		_kabar("Indonesia juara Piala Asia Tenggara!")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_buka_tawaran(rng)

## Klub yang tertarik: kemampuanmu, ditambah atau dikurangi penampilan musim ini, dibanding rata-rata tim mereka.
static func _buka_tawaran(rng: RandomNumberGenerator) -> void:
	var L := Data.legenda
	L["fase"] = "akhir"
	var minat := nilai_aku() + clampf((rata_nilai(L["ini"]) - 6.4) * 5.0, -6.0, 9.0) - (4.0 if int(aku()["umur"]) >= 33 else 0.0)
	var calon := []
	for t in range(maxi(1, int(L["tingkat"]) - 1), mini(5, int(L["tingkat"]) + 1) + 1):
		for i in 8:
			if t == int(L["tingkat"]) and i == klubku():
				continue
			var n := rata(t, i)
			if minat >= n - 2.0:
				calon.append([t * 10.0 + n * 0.2 + rng.randf() * 4.0, t, i])
	calon.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var out := []
	for c in calon:
		if out.size() < 3 and out.filter(func(o: Dictionary) -> bool: return o["tingkat"] == c[1]).size() < 2:
			out.append({"tingkat": c[1], "klub": c[2]})
	L["tawaran"] = out

## Klub melepasmu kalau pelatih sudah tidak percaya, asal ada klub lain yang mau.
static func boleh_bertahan() -> bool:
	return float(Data.legenda["percaya"]) >= 12.0 or (Data.legenda["tawaran"] as Array).is_empty()

static func boleh_lanjut() -> bool:
	return int(aku()["umur"]) < UMUR_HABIS

## Pilih klub untuk musim depan; -1 berarti bertahan.
static func pilih(i: int) -> void:
	var L := Data.legenda
	var p := aku()
	p["umur"] = int(p["umur"]) + 1
	for k in p["mampu"]:
		var u := int(p["umur"])
		if u <= 21:
			p["mampu"][k] = mini(97, int(p["mampu"][k]) + 1)
		elif u >= UMUR_TURUN:
			p["mampu"][k] = maxi(40, int(p["mampu"][k]) - (2 if k == "lari" or u >= 34 else 1))
	if i >= 0:
		var o: Dictionary = L["tawaran"][i]
		_pindah(int(o["tingkat"]), int(o["klub"]))
		_kabar("%s pindah ke %s" % [p["nama"], tim(int(o["tingkat"]), int(o["klub"]))["nama"]])
	else:
		L["percaya"] = maxf(float(L["percaya"]) * 0.8 + 8.0, 20.0)
	_musim_baru()

static func pensiun() -> void:
	Data.legenda["fase"] = "pensiun"
	_kabar("%s menutup kariernya" % aku()["nama"])

# ------------------------------------------------------------------ kemampuan
static func harga(k: String) -> int:
	var n := int(aku()["mampu"][k])
	return 1 if n < 60 else (2 if n < 72 else (3 if n < 84 else 4))

static func asah(k: String) -> bool:
	var L := Data.legenda
	var h := harga(k)
	if int(L["poin"]) < h or int(aku()["mampu"][k]) >= 97:
		return false
	L["poin"] = int(L["poin"]) - h
	aku()["mampu"][k] = int(aku()["mampu"][k]) + 1
	return true

# ------------------------------------------------------------------ kabar
static func _kabar(t: String) -> void:
	var k: Array = Data.legenda["kabar"]
	k.push_front({"musim": int(Data.legenda["musim"]), "teks": t})
	k.resize(mini(k.size(), 12))

static func _kabar_laga(a: Dictionary, s: Array, menang: bool, naik: Dictionary) -> void:
	var L := Data.legenda
	var nama: String = aku()["nama"]
	var lawan: String = lawan_berikut()["nama"]
	var g := int(a["gol"])
	if int(L["karier"]["laga"]) == 1:
		_kabar("Laga pertama %s bersama %s" % [nama, tim(int(L["tingkat"]), klubku())["nama"]])
	if g >= 3:
		_kabar("%s cetak %d gol ke gawang %s" % [nama, g, lawan])
	elif g > 0 and int(L["karier"]["gol"]) == g:
		_kabar("Gol pertama %s" % nama)
	elif bool(a["terbaik"]):
		_kabar("%s jadi pemain terbaik lawan %s" % [nama, lawan])
	elif int(a["merah"]) > 0:
		_kabar("%s diusir wasit" % nama)
	elif menang and int(s[0]) - int(s[1]) >= 4:
		_kabar("Menang besar %d - %d atas %s" % [int(s[0]), int(s[1]), lawan])
	if status() > int(naik["status0"]):
		_kabar("Pelatih makin percaya: kini %s" % String(STATUS[status()]).to_lower())
	elif status() < int(naik["status0"]):
		_kabar("Tempatmu di tim mulai goyah")

# ------------------------------------------------------------------ simpanan
## JSON menyimpan angka sebagai pecahan; yang bulat dikembalikan jadi bilangan bulat.
static func rapikan(x: Variant) -> Variant:
	if x is Dictionary:
		for k in x:
			x[k] = rapikan(x[k])
	elif x is Array:
		for i in x.size():
			x[i] = rapikan(x[i])
	elif x is float and x == floorf(x):
		return int(x)
	return x
