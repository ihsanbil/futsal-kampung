extends RefCounted
## Karier pelatih dan asisten: klub, jadwal, latihan pekanan, suasana hati pemain, dan kepercayaan pengurus.
## Kompetisinya grup B, jadi tidak bertabrakan dengan liga tempat kamu bermain. Disimpan di Data.jelajah["melatih"].
## Laganya dari pinggir lapangan: pinggir.gd. Rencananya di docs/KARIER-BEBAS.md.

const Legenda = preload("res://scripts/legenda.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Taktik = preload("res://scripts/taktik.gd")
const SURYA := 0                 # klub Liga Gang grup B yang dipegang Pelatih Surya
const SYARAT := [0, 20, 40, 60, 80]        # Nama yang diminta klub tingkat itu
const GAJI := {"pelatih": 1.6, "asisten": 0.6}      # kali gaji pemain tingkat yang sama
const DIPECAT := 10.0
const MANTAP := 80.0             # asisten yang sudah sedipercaya ini ditawari memegang klub sendiri
const KLUB := [
	["Putra Kali Wetan", "Kober Muda", "Anak Pos Ronda", "Sinar Warung", "Gardu Listrik", "Layang Putus", "Remaja Surau", "Bengkel Bersatu"],
	["Bina Taruna Kidul", "Karang Muda", "Tunas Sawah", "Rajawali Dusun", "Cahaya Bendungan", "Pemuda Pasar", "Kebun Bambu", "Lumbung Jaya"],
	["Satria Simpang", "Garuda Kecil", "Mekar Utama", "Pesisir Muda", "Ranggas Hijau", "Tirta Perkasa", "Cakra Selatan", "Bukit Kapur"],
	["Baja Raya", "Metro Selatan", "Dermaga Timur", "Stasiun Lama", "Taman Kota", "Menara Air", "Alun Alun", "Batu Merah"],
	["Elang Samudra", "Naga Khatulistiwa", "Macan Rawa", "Kancil Utara", "Hiu Selat", "Surili Barat", "Anoa Timur", "Maleo Utama"],
]
const WARNA := ["c8102e", "1f5fd1", "1fa34a", "f2b705", "7b2fd0", "1b1b20", "0f9d9a", "ea6a1f"]
## Latihan pekan ini. Tiga yang pertama untuk pemain lapangan, keempat untuk kiper.
const LATIHAN := {
	"lari": {"nama": "Lari", "ikon": "lari", "arti": "Kaki lebih cepat"},
	"tembak": {"nama": "Tembakan", "ikon": "bola", "arti": "Lebih kencang dan lurus"},
	"rebut": {"nama": "Rebutan", "ikon": "perisai", "arti": "Lebih sering merebut"},
	"kiper": {"nama": "Kiper", "ikon": "sarung", "arti": "Kiper lebih sigap"},
	"santai": {"nama": "Istirahat", "ikon": "es", "arti": "Badan segar, hati senang"},
}
const LATIH_MAKS := 5
## Latihan pendek asisten: mode laganya, kemampuan yang naik, dan skor untuk satu, dua, tiga bintang.
const DRIL := {
	"tembak": {"nama": "Menembak", "ikon": "bola", "naik": "tembak"},
	"oper": {"nama": "Mengoper", "ikon": "oper", "naik": "oper"},
	"giring": {"nama": "Menggiring", "ikon": "lari", "naik": "gocek"},
}
## Watak pemain menentukan jawaban mana yang mempan waktu ia kecewa.
const WATAK := ["rajin", "gengsi", "setia"]

# ------------------------------------------------------------------ keadaan
static func d() -> Dictionary:
	return Data.jelajah.get("melatih", {})

static func ada() -> bool:
	return not d().is_empty() and d()["fase"] != "lepas"

static func peran() -> String:
	return String(d().get("peran", ""))

static func asisten() -> bool:
	return peran() == "asisten"

static func nama_peran() -> String:
	return "Asisten pelatih" if asisten() else "Pelatih"

static func nama_liga(t := -1) -> String:
	return "%s, grup B" % Legenda.nama_liga(int(d()["tingkat"]) if t < 0 else t)

# ------------------------------------------------------------------ klub
static var _simpan := {}

static func tim(tingkat: int, i: int) -> Dictionary:
	return buat_tim("gb", tingkat, i, KLUB[tingkat - 1][i], 0)

## Satu klub karangan yang selalu sama untuk grup, tingkat, dan nomor yang sama. geser: supaya warna dan mukanya lain antar grup.
static func buat_tim(grup: String, tingkat: int, i: int, nama: String, geser: int) -> Dictionary:
	var k := "%s%d_%d" % [grup, tingkat, i]
	if not _simpan.has(k):
		var n := tingkat * 10 + i + geser
		var rng := RandomNumberGenerator.new()
		rng.seed = 9000 + n
		var t: Dictionary = Data.lawan(tingkat, i, rng)
		var w := (i * 5 + tingkat * 3 + geser) % WARNA.size()
		t["id"] = k
		t["nama"] = nama
		t["kode"] = Data.kode_dari(nama)
		t["jersey"] = WARNA[w]
		t["kaos"] = WARNA[w]
		t["celana"] = "f4f4f4" if WARNA[w] in ["1b1b20", "1f5fd1", "7b2fd0", "c8102e"] else "1b1b20"
		t["kiper"] = "ea6a1f" if WARNA[w] in ["1fa34a", "0f9d9a", "1b1b20"] else "1fa34a"
		t["logo_bentuk"] = (i * 5 + tingkat + geser) % 6
		t["logo_isi"] = (i * 4 + tingkat + geser) % 9
		t["logo_warna"] = WARNA[(w + 3) % WARNA.size()]
		t["benih"] = 300 + n * 11
		t["gaya"] = ["keras", "oper", "jauh", "rapat"][(i * 3 + tingkat + geser) % 4]
		t["kekuatan"] = Legenda.kuat_tim(tingkat, i)
		t["pemain"] = []
		var nomor := [1, 5, 8, 14, 9]
		for r in 5:
			t["pemain"].append({"nomor": nomor[r]})
		_simpan[k] = Skuad.lengkap(t)
	return _simpan[k]

## Klubmu seperti adanya hari ini: hasil latihan, suasana hati, urutan pilihanmu, dan caramu bermain.
static func timku() -> Dictionary:
	var D := d()
	var t: Dictionary = tim(int(D["tingkat"]), int(D["klub"])).duplicate(true)
	var asli: Array = t["pemain"]
	for i in asli.size():
		var naik: Dictionary = D["naik"].get(str(i), {})
		var hati := (float(D["hati"][i]) - 60.0) / 40.0
		for k in asli[i]["mampu"]:
			asli[i]["mampu"][k] = clampi(int(asli[i]["mampu"][k]) + int(naik.get(k, 0)) + roundi(hati * 3.0), 20, 99)
		asli[i]["i"] = i
	t["pemain"] = (D["urut"] as Array).map(func(i) -> Dictionary: return asli[int(i)])
	t["latih"] = (D["latihan"] as Dictionary).duplicate()
	t["taktik"] = Taktik.sah(D["taktik"])
	return t

## Urutan yang baru dipilih di papan (isinya Dictionary dari timku()).
static func simpan_urutan(p: Array) -> void:
	d()["urut"] = p.map(func(x: Dictionary) -> int: return int(x["i"]))

static func watak(i: int) -> String:
	return WATAK[hash("%s/%d" % [tim(int(d()["tingkat"]), int(d()["klub"]))["id"], i]) % 3]

# ------------------------------------------------------------------ mulai dan musim
static func mulai(jadi: String, tingkat: int, klub: int) -> void:
	var lama := d()
	Data.jelajah["melatih"] = {"peran": jadi, "tingkat": tingkat, "klub": klub, "musim": 1, "fase": "liga", "laga": Legenda._jadwal(), "percaya": 50.0 if jadi == "pelatih" else 40.0,
		"urut": range(10), "hati": range(10).map(func(_i) -> float: return 62.0), "latihan": {}, "naik": {}, "taktik": Taktik.AWAL.duplicate(), "pekan_latih": 0, "pekan_dril": 0,
		"intai": 0, "janji": [], "bicara": 0, "segar": 1.0, "total": lama.get("total", {"laga": 0, "menang": 0}), "piala": lama.get("piala", [])}
	d()["taktik"]["formasi"] = Taktik.untuk(tim(tingkat, klub))["formasi"]

static func berikut() -> Dictionary:
	if not ada() or d()["fase"] != "liga":
		return {}
	for l in d()["laga"]:
		if l["skor"] == null and _punyaku(l):
			return l
	return {}

static func _punyaku(l: Dictionary) -> bool:
	return int(l["a"]) == int(d()["klub"]) or int(l["b"]) == int(d()["klub"])

static func lawan_berikut() -> Dictionary:
	var l := berikut()
	if l.is_empty():
		return {}
	return tim(int(d()["tingkat"]), int(l["b"]) if int(l["a"]) == int(d()["klub"]) else int(l["a"]))

static func pekan() -> int:
	return int(berikut().get("ronde", 0))

static func lapangan() -> String:
	return Data.TINGKAT[int(d()["tingkat"]) - 1]["lapangan"]

static func klasemen() -> Array:
	return Legenda.klasemen_dari(d()["laga"])

static func peringkat() -> int:
	var k := klasemen()
	for i in 8:
		if int(k[i]["i"]) == int(d()["klub"]):
			return i + 1
	return 8

# ------------------------------------------------------------------ sepekan sebelum laga
static func sudah_latihan() -> bool:
	return int(d()["pekan_latih"]) >= pekan()

static func tingkat_latih(k: String) -> int:
	return int(d()["latihan"].get(k, 0))

## Satu latihan tim tiap pekan. Yang berat menguras badan, istirahat mengembalikannya.
static func latih(k: String) -> bool:
	if sudah_latihan() or not LATIHAN.has(k) or k != "santai" and tingkat_latih(k) >= LATIH_MAKS:
		return false
	var D := d()
	D["pekan_latih"] = pekan()
	if k == "santai":
		D["segar"] = 1.0
		for i in 10:
			_hati(i, 6.0)
	else:
		D["latihan"][k] = tingkat_latih(k) + 1
		D["segar"] = maxf(0.8, float(D["segar"]) - (0.07 if k == "lari" else 0.05))
	return true

static func sudah_dril() -> bool:
	return int(d()["pekan_dril"]) >= pekan()

## Latihan pendek yang dipimpin asisten: tiga pemain, satu kemampuan, 0 sampai 3 bintang.
static func dril(siapa: Array, k: String, bintang: int) -> void:
	var D := d()
	D["pekan_dril"] = pekan()
	for i in siapa:
		var n: Dictionary = D["naik"].get(str(i), {})
		n[DRIL[k]["naik"]] = mini(15, int(n.get(DRIL[k]["naik"], 0)) + bintang)
		D["naik"][str(i)] = n
		_hati(i, 3.0 * bintang)
	percaya(1.0 * bintang)

static func sudah_intai() -> bool:
	return int(d()["intai"]) >= pekan()

## Catatanmu tentang lawan pekan ini. Yang benar dibaca di papan sebelum laga dan membuat perintahmu lebih mengena.
static func intai(tebak: String) -> bool:
	var benar: bool = tebak == String(lawan_berikut().get("gaya", ""))
	d()["intai"] = pekan() if benar else -pekan()
	percaya(3.0 if benar else -1.0)
	return benar

static func tahu_lawan() -> bool:
	return int(d()["intai"]) == pekan() or not asisten()

static func percaya(n: float) -> void:
	d()["percaya"] = clampf(float(d()["percaya"]) + n, 0.0, 100.0)

# ------------------------------------------------------------------ suasana hati
static func _hati(i: int, n: float) -> void:
	d()["hati"][i] = clampf(float(d()["hati"][i]) + n, 0.0, 100.0)

static func hati(i: int) -> float:
	return float(d()["hati"][i])

## 0 marah, 1 biasa, 2 senang.
static func wajah_hati(n: float) -> int:
	return 0 if n < 38.0 else (2 if n >= 66.0 else 1)

## Pemain yang mau bicara, atau -1. Satu orang tiap pekan.
static func mau_bicara() -> int:
	if not ada() or asisten() or berikut().is_empty() or int(d()["bicara"]) >= pekan() or not (d()["janji"] as Array).is_empty():
		return -1
	var siapa := -1
	for i in 10:
		if hati(i) < 38.0 and (siapa < 0 or hati(i) < hati(siapa)):
			siapa = i
	return siapa

static func keluhan(i: int) -> String:
	return {"rajin": "Coach, saya latihan paling pagi terus. Tapi duduk lagi.", "gengsi": "Saya ini bukan pemain cadangan, Coach. Orang mulai tanya.", "setia": "Saya ikut klub ini dari kecil, Coach. Apa saya masih dibutuhkan?"}[watak(i)]

## cara: janji (main pekan ini), bukti (tunjukkan di latihan), tim (ini demi tim).
static func jawab(i: int, cara: String) -> String:
	var D := d()
	D["bicara"] = pekan()
	var w := watak(i)
	if cara == "janji":
		_hati(i, 20.0)
		D["janji"] = [i, pekan()]
		return "Siap! Saya tidak akan bikin malu."
	var cocok: bool = w == "rajin" and cara == "bukti" or w == "setia" and cara == "tim"
	_hati(i, 16.0 if cocok else (-8.0 if w == "gengsi" else 2.0))
	if cocok:
		return "Oke Coach. Lihat saja besok." if cara == "bukti" else "Mengerti. Saya tetap di sini."
	return "Alasan terus." if w == "gengsi" else "Ya sudah, Coach."

# ------------------------------------------------------------------ hasil
## res dari match.gd; main: menit bermain tiap pemain (0..1) menurut nomor aslinya. Mengembalikan yang berubah.
static func catat(res: Dictionary, main_t: Dictionary, terbaik: int, jitu: int) -> Dictionary:
	var D := d()
	var l := berikut()
	var s: Array = res["skor"]
	var kandang: bool = int(l["a"]) == int(D["klub"])
	l["skor"] = [int(s[0]), int(s[1])] if kandang else [int(s[1]), int(s[0])]
	var menang: bool = s[0] > s[1]
	var kalah: bool = s[0] < s[1]
	var beda := float(tim(int(D["tingkat"]), int(l["b"]) if kandang else int(l["a"]))["kekuatan"]) - float(timku()["kekuatan"])
	var lama := float(D["percaya"])
	if asisten():
		percaya((4.0 if menang else (-2.0 if kalah else 1.0)) + 2.0 * jitu)
	else:
		percaya(8.0 + 30.0 * maxf(0.0, beda) if menang else (-9.0 + 40.0 * maxf(0.0, beda) if kalah else 0.5))
	D["total"]["laga"] = int(D["total"]["laga"]) + 1
	D["total"]["menang"] = int(D["total"]["menang"]) + int(menang)
	# yang main senang, yang duduk mulai bertanya-tanya
	for i in 10:
		var m := float(main_t.get(i, 0.0))
		if m >= 0.45:
			_hati(i, 7.0 if menang else (0.0 if kalah else 3.0))
		elif m >= 0.12:
			_hati(i, 3.0 if menang else 0.0)
		else:
			_hati(i, -5.0 if i in [0, 5] else -9.0)      # kiper cadangan sudah biasa
	if terbaik >= 0:
		_hati(terbaik, 5.0)
	var ingkar := -1
	if not (D["janji"] as Array).is_empty():
		var i := int(D["janji"][0])
		if float(main_t.get(i, 0.0)) < 0.2:
			ingkar = i
			_hati(i, -26.0)
			for k in 10:
				if k != i:
					_hati(k, -3.0)
		D["janji"] = []
	D["segar"] = minf(1.0, float(D["segar"]) + 0.04)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for o in D["laga"]:
		if o["skor"] == null and int(o["ronde"]) == int(l["ronde"]):
			var h := Legenda._undi(float(tim(int(D["tingkat"]), int(o["a"]))["kekuatan"]), float(tim(int(D["tingkat"]), int(o["b"]))["kekuatan"]), false, rng)
			o["skor"] = h[0]
	var gaji := roundi(Hidup.GAJI[int(D["tingkat"]) - 1] * float(GAJI[peran()]) * (1.0 + Hidup.nama() / 100.0) * (1.25 if menang else 1.0))
	var ubah := Hidup.tambah((2 if menang else 0) if not asisten() else int(menang), Hidup.PUNCAK_LIGA[int(D["tingkat"]) - 1])
	var naik := {"gaji": gaji, "nama": ubah, "percaya0": lama, "percaya": float(D["percaya"]), "ingkar": ingkar, "menang": menang}
	if float(D["percaya"]) <= DIPECAT:
		D["fase"] = "lepas"
		D["sebab"] = "dipecat"
		naik["dipecat"] = true
		naik["nama"] += Hidup.tambah(-5)
	elif berikut().is_empty():
		naik.merge(_akhir_musim())
	return naik

static func _akhir_musim() -> Dictionary:
	var D := d()
	var no := peringkat()
	D["fase"] = "akhir"
	D["akhir"] = no
	var t := int(D["tingkat"])
	var bonus := 0
	if no == 1:
		bonus = roundi((300 + 150 * t) * float(GAJI[peran()]))
		D["piala"].append({"nama": nama_liga(), "klub": tim(t, int(D["klub"]))["nama"], "peran": nama_peran()})
		percaya(15.0)
	elif no <= 3:
		bonus = roundi((90 + 40 * t) * float(GAJI[peran()]))
		percaya(5.0)
	elif no >= 7:
		percaya(-8.0)
	return {"musim": no, "liga": nama_liga(), "bonus": bonus, "juara": no == 1, "nama_juara": Hidup.tambah(6 if no == 1 else 0, Hidup.PUNCAK_LIGA[t - 1])}

## Pilihan sesudah musim habis: [peran, tingkat, klub, kalimatnya]. Yang pertama selalu klub yang sekarang kalau masih dipercaya.
static func tawaran() -> Array:
	var D := d()
	if D.is_empty() or D["fase"] != "akhir":
		return []
	var out := []
	var t := int(D["tingkat"])
	var no := int(D.get("akhir", 8))
	out.append([peran(), t, int(D["klub"]), "Lanjut di sini"])
	if asisten() and float(D["percaya"]) >= MANTAP or asisten() and no == 1:
		out.append(["pelatih", t, (int(D["klub"]) + 3) % 8, "Pegang klub"])
	if t < 5 and Hidup.nama() >= SYARAT[t] and no <= 3:
		out.append([peran(), t + 1, (int(D["klub"]) * 3 + no) % 8, "Naik tingkat"])
		if not asisten() and no == 1:
			out.append([peran(), t + 1, (int(D["klub"]) * 3 + 4) % 8, "Naik tingkat"])
	return out

static func pilih(i: int) -> void:
	var o: Array = tawaran()[i]
	var D := d()
	if o[0] == D["peran"] and o[1] == int(D["tingkat"]) and o[2] == int(D["klub"]):
		D["musim"] = int(D["musim"]) + 1
		D["fase"] = "liga"
		D["laga"] = Legenda._jadwal()
		for k in ["pekan_latih", "pekan_dril", "intai", "bicara"]:
			D[k] = 0
		D["janji"] = []
		D["segar"] = 1.0
		for k in D["latihan"]:      # libur panjang: sebagian hasil latihan hilang
			D["latihan"][k] = maxi(0, int(D["latihan"][k]) - 2)
		for k in 10:
			D["hati"][k] = lerpf(float(D["hati"][k]), 62.0, 0.6)
		return
	mulai(o[0], o[1], o[2])

static func berhenti() -> void:
	d()["fase"] = "lepas"
	d()["sebab"] = "berhenti"

# ------------------------------------------------------------------ simpanan
static func _angka(x, awal: float, a: float, b: float) -> float:
	return clampf(float(x), a, b) if typeof(x) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(x)) else awal

## Isi berkas atau simpanan online tidak dipercaya: yang janggal dibuang seluruhnya, yang kurang diisi nilai awal.
static func rapikan(x) -> Dictionary:
	if not (x is Dictionary) or not (x.get("peran") in ["pelatih", "asisten"]) or not (x.get("fase") in ["liga", "akhir", "lepas"]):
		return {}
	var o := {"peran": x["peran"], "fase": x["fase"], "tingkat": int(_angka(x.get("tingkat"), 1, 1, 5)), "klub": int(_angka(x.get("klub"), 0, 0, 7)), "musim": int(_angka(x.get("musim"), 1, 1, 999)),
		"percaya": _angka(x.get("percaya"), 50.0, 0.0, 100.0), "segar": _angka(x.get("segar"), 1.0, 0.5, 1.0), "taktik": Taktik.sah(x.get("taktik")),
		"latihan": {}, "naik": {}, "hati": [], "urut": [], "janji": [], "piala": [], "laga": []}
	for k in ["pekan_latih", "pekan_dril", "bicara", "akhir"]:
		o[k] = int(_angka(x.get(k), 0, 0, 9))
	o["intai"] = int(_angka(x.get("intai"), 0, -9, 9))
	if x.get("sebab") in ["dipecat", "berhenti"]:
		o["sebab"] = x["sebab"]
	var tot: Dictionary = x["total"] if x.get("total") is Dictionary else {}
	o["total"] = {"laga": int(_angka(tot.get("laga"), 0, 0, 99999)), "menang": int(_angka(tot.get("menang"), 0, 0, 99999))}
	if x.get("latihan") is Dictionary:
		for k in LATIHAN:
			if k != "santai" and x["latihan"].has(k):
				o["latihan"][k] = int(_angka(x["latihan"][k], 0, 0, LATIH_MAKS))
	if x.get("naik") is Dictionary:
		for i in 10:
			if x["naik"].get(str(i)) is Dictionary:
				var n := {}
				for k in Skuad.MAMPU:
					if x["naik"][str(i)].has(k):
						n[k] = int(_angka(x["naik"][str(i)][k], 0, 0, 15))
				o["naik"][str(i)] = n
	for i in 10:
		o["hati"].append(_angka(x["hati"][i], 62.0, 0.0, 100.0) if x.get("hati") is Array and i < x["hati"].size() else 62.0)
	if x.get("urut") is Array:
		for v in x["urut"]:
			if typeof(v) in [TYPE_INT, TYPE_FLOAT] and int(v) in range(10) and not int(v) in o["urut"]:
				o["urut"].append(int(v))
	if o["urut"].size() != 10:
		o["urut"] = range(10)
	if x.get("janji") is Array and x["janji"].size() == 2:
		o["janji"] = [int(_angka(x["janji"][0], 1, 0, 9)), int(_angka(x["janji"][1], 1, 0, 9))]
	if x.get("piala") is Array:
		for p in (x["piala"] as Array).slice(0, 60):
			if p is Dictionary:
				o["piala"].append({"nama": String(p.get("nama", "")).left(40), "klub": String(p.get("klub", "")).left(40), "peran": String(p.get("peran", "")).left(20)})
	# jadwalnya selalu yang asli, hanya skornya yang diambil
	o["laga"] = Legenda._jadwal()
	if x.get("laga") is Array and x["laga"].size() == o["laga"].size():
		for i in o["laga"].size():
			var l = x["laga"][i]
			if l is Dictionary and l.get("skor") is Array and l["skor"].size() == 2:
				o["laga"][i]["skor"] = [int(_angka(l["skor"][0], 0, 0, 99)), int(_angka(l["skor"][1], 0, 0, 99))]
	return o
