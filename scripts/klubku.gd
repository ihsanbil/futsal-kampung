extends RefCounted
## Karier pemilik klub: Tim Saya jadi klub Gang 27 yang ikut liga grup C. Uangnya dari karcis dan sponsor, keluarnya untuk upah,
## pelatih, dan membangun lapangan. Yang dibangun terlihat di lapangan sungguhan: markas.gd. Disimpan di Data.jelajah["klubku"].
## Rencananya di docs/KARIER-BEBAS.md.

const Legenda = preload("res://scripts/legenda.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Melatih = preload("res://scripts/melatih.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Bursa = preload("res://scripts/bursa.gd")

const HARGA_KLUB := 5200
const AKU := 0                   # nomor klubmu di jadwal
const PEKAN := 7
const LAWAN := [
	["Anak Tepi Kali", "Teras Surau", "Persatuan Bakso", "Lorong Mawar", "Kentongan Muda", "Tim Halaman", "Cah Pinggir Rel"],
	["Sumber Rejeki", "Pancuran Tujuh", "Gapura Kembar", "Tani Muda", "Ringin Jaya", "Kampung Sebelah", "Sinar Pematang"],
	["Lereng Hijau", "Kuda Lumping", "Gerbang Timur", "Banteng Sawah", "Muara Jaya", "Pilar Kecamatan", "Angin Selatan"],
	["Kota Tua", "Pabrik Gula", "Jembatan Layang", "Terminal Utama", "Kampus Biru", "Mercu Suar", "Rel Besi"],
	["Cendrawasih Emas", "Badak Barat", "Komodo Jaya", "Orang Utan", "Jalak Putih", "Tarsius Malam", "Kasuari Timur"],
]
## Yang bisa dibangun di lapangan gang: tiap tingkat [nama, harga].
const BANGUN := {
	"lantai": {"nama": "Lantai", "ikon": "lantai", "tahap": [["Semen halus", 1400], ["Lantai interlok", 4200]], "awal": "Semen retak"},
	"tribun": {"nama": "Tribun", "ikon": "tribun", "tahap": [["Bangku kayu", 1200], ["Tribun beratap", 3600], ["Tribun besi", 8500]], "awal": "Berdiri di pagar"},
	"lampu": {"nama": "Lampu", "ikon": "lampu", "tahap": [["Lampu sorot", 2600]], "awal": "Main sore saja"},
	"papan": {"nama": "Papan skor", "ikon": "skor", "tahap": [["Papan skor", 900]], "awal": "Skor ditulis kapur"},
}
const KAPASITAS := [45, 90, 160, 260]
## Yang mau memasang spanduk: bayaran tiap laga, bonus kalau menang sekian dari lima laga, dan Nama yang diminta.
const KONTRAK := 5
const SPONSOR := {
	"es": {"orang": "Bu Ratna", "nama": "Es Teh Bu Ratna", "bayar": 10, "bonus": 80, "menang": 1, "syarat": 0, "dasar": "f3e6c8", "huruf": "8a3b12"},
	"warung": {"orang": "Mak Yati", "nama": "Warung Mak Yati", "bayar": 14, "bonus": 110, "menang": 2, "syarat": 8, "dasar": "1f6b4a", "huruf": "fff3c4"},
	"bengkel": {"orang": "Mas Bejo", "nama": "Bengkel Jaya", "bayar": 20, "bonus": 170, "menang": 2, "syarat": 15, "dasar": "1d2a4d", "huruf": "ffb52e"},
	"olahraga": {"orang": "Ko Hendra", "nama": "Toko Bintang", "bayar": 30, "bonus": 260, "menang": 3, "syarat": 28, "dasar": "b3202b", "huruf": "ffffff"},
	"dealer": {"orang": "Mbak Rani", "nama": "Melati Motor", "bayar": 45, "bonus": 420, "menang": 3, "syarat": 42, "dasar": "f2f4f6", "huruf": "17365f"},
}
## Pelatih yang bisa digaji: upah tiap laga, tambahan kekuatan kalau kamu tidak turun sendiri, dan berapa pemain yang ia latih tiap pekan.
const PELATIH := {
	"damar": {"nama": "Coach Damar", "upah": 14, "mutu": 0.03, "latih": 1, "syarat": 0},
	"wulan": {"nama": "Coach Wulan", "upah": 28, "mutu": 0.06, "latih": 2, "syarat": 20},
	"basri": {"nama": "Coach Basri", "upah": 52, "mutu": 0.10, "latih": 3, "syarat": 45},
}
const KARCIS := [1, 2, 3, 4, 5]
const HADIAH := [500, 260, 140, 60, 0, 0, 0, 0]      # menurut peringkat, dikali tingkat

# ------------------------------------------------------------------ keadaan
static func d() -> Dictionary:
	return Data.jelajah.get("klubku", {})

static func ada() -> bool:
	return not d().is_empty()

static func alasan_tidak_beli() -> String:
	return "Koinmu kurang %d" % (HARGA_KLUB - Data.koin) if Data.koin < HARGA_KLUB else ""

static func beli() -> bool:
	if ada() or alasan_tidak_beli() != "":
		return false
	Data.koin -= HARGA_KLUB
	Data.jelajah["klubku"] = kosong()
	Hidup.tambah(4, 30)
	return true

static func kosong() -> Dictionary:
	return {"tingkat": 1, "musim": 1, "fase": "liga", "laga": jadwal(), "karcis": 2, "bangun": {"lantai": 0, "tribun": 0, "lampu": 0, "papan": 0}, "sponsor": {}, "pelatih": "", "ramai": 40.0,
		"kas": [], "total": {"laga": 0, "menang": 0, "karcis": 0, "sponsor": 0}, "piala": [], "akhir": 0}

## Kandang dan tandang bergantian.
static func jadwal() -> Array:
	var out := Legenda._jadwal()
	for l in out:
		if int(l["ronde"]) % 2 == 0:
			var a = l["a"]
			l["a"] = l["b"]
			l["b"] = a
	return out

static func nama_liga(t := -1) -> String:
	return "%s, grup C" % Legenda.nama_liga(int(d()["tingkat"]) if t < 0 else t)

## i: 0 klubmu, 1 sampai 7 lawan segrup.
static func tim(tingkat: int, i: int) -> Dictionary:
	return Data.tim if i == AKU else Melatih.buat_tim("gc", tingkat, i, LAWAN[tingkat - 1][i - 1], 3)

static func berikut() -> Dictionary:
	if not ada() or d()["fase"] != "liga":
		return {}
	for l in d()["laga"]:
		if l["skor"] == null and (int(l["a"]) == AKU or int(l["b"]) == AKU):
			return l
	return {}

static func lawan_berikut() -> Dictionary:
	var l := berikut()
	return {} if l.is_empty() else tim(int(d()["tingkat"]), int(l["b"]) if kandang() else int(l["a"]))

static func kandang() -> bool:
	return not berikut().is_empty() and int(berikut()["a"]) == AKU

static func pekan() -> int:
	return PEKAN if berikut().is_empty() else int(berikut()["ronde"])

## Kandang selalu Gang 27; dengan lampu, laga tiap pekan ketiga main malam. Tandang menurut tingkat liganya.
static func lapangan() -> String:
	if kandang():
		return "gang_malam" if bangunan("lampu") > 0 and pekan() % 4 == 3 else "gang"
	return ["gang", "gang", "gor", "gor", "arena"][int(d()["tingkat"]) - 1]

static func klasemen() -> Array:
	return Legenda.klasemen_dari(d()["laga"])

static func peringkat() -> int:
	var k := klasemen()
	for i in k.size():
		if int(k[i]["i"]) == AKU:
			return i + 1
	return 8

# ------------------------------------------------------------------ lapangan
static func bangunan(k: String) -> int:
	return int(d()["bangun"].get(k, 0)) if ada() else 0

## Tahap berikutnya [nama, harga], kosong kalau sudah yang terbaik.
static func tahap(k: String) -> Array:
	var n := bangunan(k)
	return BANGUN[k]["tahap"][n] if n < (BANGUN[k]["tahap"] as Array).size() else []

static func nama_bangunan(k: String) -> String:
	var n := bangunan(k)
	return BANGUN[k]["awal"] if n == 0 else BANGUN[k]["tahap"][n - 1][0]

static func bangun(k: String) -> bool:
	var t := tahap(k)
	if t.is_empty() or Data.koin < int(t[1]):
		return false
	Data.koin -= int(t[1])
	d()["bangun"][k] = bangunan(k) + 1
	d()["ramai"] = minf(100.0, float(d()["ramai"]) + 5.0)
	return true

static func kapasitas() -> int:
	return KAPASITAS[bangunan("tribun")]

## Yang ingin datang kalau tempatnya cukup.
static func peminat(harga := -1) -> int:
	var h := int(d()["karcis"]) if harga < 0 else harga
	var n := 18.0 + Hidup.nama() * 1.1 + float(d()["ramai"]) * 0.8 + int(d()["tingkat"]) * 20.0 + bangunan("lantai") * 12.0 + bangunan("lampu") * 18.0 + bangunan("papan") * 8.0
	return maxi(8, roundi(n * (1.3 - 0.15 * h)))

static func penonton(harga := -1) -> int:
	return mini(kapasitas(), peminat(harga))

## Keterangan untuk markas.gd: apa saja yang berdiri di lapangan.
static func rupa() -> Dictionary:
	if not ada():
		return {}
	var o: Dictionary = (d()["bangun"] as Dictionary).duplicate()
	o["nama"] = String(Data.tim.get("nama", ""))
	o["warna"] = String(Data.tim.get("jersey", "c8102e"))
	o["isi"] = clampf(penonton() / float(kapasitas()), 0.15, 1.0)
	o["spanduk"] = (d()["sponsor"] as Dictionary).keys().map(func(k: String) -> Array: return [String(SPONSOR[k]["nama"]), String(SPONSOR[k]["dasar"]), String(SPONSOR[k]["huruf"])])
	return o

# ------------------------------------------------------------------ sponsor dan pelatih
static func tempat_spanduk() -> int:
	return 2 + bangunan("tribun")

static func sponsor_dari(orang: String) -> String:
	for k in SPONSOR:
		if SPONSOR[k]["orang"] == orang:
			return k
	return ""

static func bersponsor(k: String) -> bool:
	return ada() and (d()["sponsor"] as Dictionary).has(k)

static func alasan_tidak_sponsor(k: String) -> String:
	if Hidup.nama() < int(SPONSOR[k]["syarat"]):
		return "Nama %d" % int(SPONSOR[k]["syarat"])
	if (d()["sponsor"] as Dictionary).size() >= tempat_spanduk():
		return "Tempat spanduk penuh"
	return ""

static func ajak_sponsor(k: String) -> bool:
	if not ada() or bersponsor(k) or alasan_tidak_sponsor(k) != "":
		return false
	d()["sponsor"][k] = {"sisa": KONTRAK, "menang": 0}
	return true

static func gaji_pelatih(id: String) -> bool:
	if id != "" and (not PELATIH.has(id) or Hidup.nama() < int(PELATIH[id]["syarat"])):
		return false
	d()["pelatih"] = id
	return true

static func upah() -> int:
	var n := 0
	for p in Data.tim["pemain"]:
		n += maxi(1, roundi((Skuad.nilai(p, int(p["posisi"])) - 48) / 6.0))
	return n

## Perkiraan laga berikutnya untuk layar kas: [masuk, keluar].
static func perkiraan() -> Array:
	var masuk := penonton() * int(d()["karcis"]) if kandang() else 0
	for k in d()["sponsor"]:
		masuk += int(SPONSOR[k]["bayar"])
	return [masuk, upah() + (int(PELATIH[d()["pelatih"]]["upah"]) if d()["pelatih"] != "" else 0)]

# ------------------------------------------------------------------ laga
static func mutu_pelatih() -> float:
	return float(PELATIH[d()["pelatih"]]["mutu"]) if d()["pelatih"] != "" else 0.0

## Hasil cepat tanpa menonton: [skormu, skor lawan].
static func undi(rng: RandomNumberGenerator) -> Array:
	var kita := float(Data.mutu_teman(Data.tim)) + mutu_pelatih() + (0.04 if kandang() else 0.0)
	return Legenda._undi(kita, float(lawan_berikut()["kekuatan"]), false, rng)[0]

## skor: [kita, lawan]. Membagi uang, sponsor, suasana kampung, dan memajukan liga. Koinnya langsung masuk.
static func catat(skor: Array) -> Dictionary:
	var D := d()
	var l := berikut()
	var rumah := kandang()
	var lw := lawan_berikut()
	var menang: bool = skor[0] > skor[1]
	var kalah: bool = skor[0] < skor[1]
	var o := {"kandang": rumah, "lawan": lw["nama"], "skor": [int(skor[0]), int(skor[1])], "pekan": pekan(), "penonton": 0, "karcis": 0, "sponsor": 0, "bonus": 0, "upah": upah(), "pelatih": 0, "hadiah": 0,
		"ramai0": float(D["ramai"]), "pergi": [], "senang": [], "tumbuh": []}
	if rumah:
		o["penonton"] = penonton()
		o["karcis"] = int(o["penonton"]) * int(D["karcis"])
	for k in (D["sponsor"] as Dictionary).keys():
		var s: Dictionary = D["sponsor"][k]
		o["sponsor"] += int(SPONSOR[k]["bayar"])
		s["sisa"] = int(s["sisa"]) - 1
		s["menang"] = int(s["menang"]) + int(menang)
		if int(s["sisa"]) <= 0:
			if int(s["menang"]) >= int(SPONSOR[k]["menang"]):      # puas: bonus, dan kontraknya diperpanjang
				o["bonus"] += int(SPONSOR[k]["bonus"])
				o["senang"].append(k)
				D["sponsor"][k] = {"sisa": KONTRAK, "menang": 0}
			else:
				o["pergi"].append(k)
				D["sponsor"].erase(k)
	if D["pelatih"] != "":
		o["pelatih"] = int(PELATIH[D["pelatih"]]["upah"])
		var urut: Array = (Data.tim["pemain"] as Array).duplicate()
		urut.shuffle()
		for p in urut:
			if (o["tumbuh"] as Array).size() < int(PELATIH[D["pelatih"]]["latih"]) and Bursa.tumbuh(p, 7.0):
				o["tumbuh"].append(String(p["nama"]))
	# karcis mahal menjauhkan warga pelan-pelan, menang mendekatkan
	var ramai := (6.0 if menang else (-5.0 if kalah else 0.5)) + (2.0 * (2 - int(D["karcis"])) if rumah else 0.0)
	D["ramai"] = clampf(float(D["ramai"]) + ramai, 5.0, 100.0)
	l["skor"] = [int(skor[0]), int(skor[1])] if rumah else [int(skor[1]), int(skor[0])]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for x in D["laga"]:
		if x["skor"] == null and int(x["ronde"]) == int(l["ronde"]):
			x["skor"] = Legenda._undi(float(tim(int(D["tingkat"]), int(x["a"]))["kekuatan"]), float(tim(int(D["tingkat"]), int(x["b"]))["kekuatan"]), false, rng)[0]
	o["nama"] = Hidup.tambah(int(menang), Hidup.PUNCAK_LIGA[int(D["tingkat"]) - 1])
	D["total"]["laga"] += 1
	D["total"]["menang"] += int(menang)
	if berikut().is_empty():
		_akhir_musim(o)
	o["bersih"] = int(o["karcis"]) + int(o["sponsor"]) + int(o["bonus"]) + int(o["hadiah"]) - int(o["upah"]) - int(o["pelatih"])
	if Data.koin + int(o["bersih"]) < 0:      # upah tidak terbayar penuh: orang kampung cepat tahu
		o["nunggak"] = true
		D["ramai"] = maxf(5.0, float(D["ramai"]) - 10.0)
		o["nama"] += Hidup.tambah(-1)
	Data.koin = maxi(0, Data.koin + int(o["bersih"]))
	D["total"]["karcis"] += int(o["karcis"])
	D["total"]["sponsor"] += int(o["sponsor"]) + int(o["bonus"])
	o["ramai"] = float(D["ramai"])
	(D["kas"] as Array).append({"lawan": o["lawan"], "skor": o["skor"], "kandang": rumah, "penonton": o["penonton"], "masuk": int(o["karcis"]) + int(o["sponsor"]) + int(o["bonus"]) + int(o["hadiah"]), "keluar": int(o["upah"]) + int(o["pelatih"])})
	if D["kas"].size() > 8:
		D["kas"] = (D["kas"] as Array).slice(-8)
	return o

static func _akhir_musim(o: Dictionary) -> void:
	var D := d()
	var no := peringkat()
	var t := int(D["tingkat"])
	D["fase"] = "akhir"
	D["akhir"] = no
	o["musim"] = no
	o["liga"] = nama_liga()
	o["hadiah"] = int(HADIAH[no - 1]) * t
	o["arah"] = 1 if no <= 2 and t < 5 else (-1 if no >= 7 and t > 1 else 0)
	if no == 1:
		D["piala"].append({"nama": nama_liga(), "musim": int(D["musim"])})
		o["nama"] = int(o["nama"]) + Hidup.tambah(5, Hidup.PUNCAK_LIGA[t - 1])

## Dua teratas naik, dua terbawah turun.
static func arah() -> int:
	var no := int(d()["akhir"])
	var t := int(d()["tingkat"])
	return 1 if no <= 2 and t < 5 else (-1 if no >= 7 and t > 1 else 0)

static func musim_baru() -> void:
	var D := d()
	D["tingkat"] = clampi(int(D["tingkat"]) + arah(), 1, 5)
	D["musim"] = int(D["musim"]) + 1
	D["fase"] = "liga"
	D["laga"] = jadwal()
	D["akhir"] = 0

# ------------------------------------------------------------------ simpanan
static func rapikan(x) -> Dictionary:
	if not x is Dictionary or not x.get("bangun") is Dictionary:
		return {}
	var o := kosong()
	var angka := func(v, awal: float, a: float, b: float) -> float: return Melatih._angka(v, awal, a, b)
	o["tingkat"] = int(angka.call(x.get("tingkat"), 1, 1, 5))
	o["musim"] = int(angka.call(x.get("musim"), 1, 1, 999))
	o["karcis"] = int(angka.call(x.get("karcis"), 2, 1, 5))
	o["ramai"] = angka.call(x.get("ramai"), 40.0, 5.0, 100.0)
	o["akhir"] = int(angka.call(x.get("akhir"), 0, 0, 8))
	for k in BANGUN:
		o["bangun"][k] = int(angka.call(x["bangun"].get(k), 0, 0, (BANGUN[k]["tahap"] as Array).size()))
	if x.get("pelatih") is String and PELATIH.has(x["pelatih"]):
		o["pelatih"] = x["pelatih"]
	if x.get("sponsor") is Dictionary:
		for k in SPONSOR:
			if x["sponsor"].get(k) is Dictionary and o["sponsor"].size() < 2 + int(o["bangun"]["tribun"]):
				o["sponsor"][k] = {"sisa": int(angka.call(x["sponsor"][k].get("sisa"), KONTRAK, 1, KONTRAK)), "menang": int(angka.call(x["sponsor"][k].get("menang"), 0, 0, KONTRAK))}
	if x.get("total") is Dictionary:
		for k in o["total"]:
			o["total"][k] = int(angka.call(x["total"].get(k), 0, 0, 99999999))
	if x.get("piala") is Array:
		for p in (x["piala"] as Array).slice(0, 60):
			if p is Dictionary:
				o["piala"].append({"nama": String(p.get("nama", "")).left(40), "musim": int(angka.call(p.get("musim"), 1, 1, 999))})
	if x.get("kas") is Array:
		for p in (x["kas"] as Array).slice(-8):
			if p is Dictionary and p.get("skor") is Array and p["skor"].size() == 2:
				o["kas"].append({"lawan": String(p.get("lawan", "")).left(30), "skor": [int(angka.call(p["skor"][0], 0, 0, 99)), int(angka.call(p["skor"][1], 0, 0, 99))], "kandang": bool(p.get("kandang") == true),
					"penonton": int(angka.call(p.get("penonton"), 0, 0, 999)), "masuk": int(angka.call(p.get("masuk"), 0, 0, 99999)), "keluar": int(angka.call(p.get("keluar"), 0, 0, 99999))})
	if x.get("laga") is Array and x["laga"].size() == o["laga"].size():
		for i in o["laga"].size():
			var l = x["laga"][i]
			if l is Dictionary and l.get("skor") is Array and l["skor"].size() == 2:
				o["laga"][i]["skor"] = [int(angka.call(l["skor"][0], 0, 0, 99)), int(angka.call(l["skor"][1], 0, 0, 99))]
	# musimnya selesai kalau semua lagamu sudah punya skor, apa pun yang tertulis
	var habis := true
	for l in o["laga"]:
		if l["skor"] == null and (int(l["a"]) == AKU or int(l["b"]) == AKU):
			habis = false
	o["fase"] = "akhir" if habis else "liga"
	if habis and int(o["akhir"]) == 0:
		o["akhir"] = 8
	return o
