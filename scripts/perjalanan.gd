extends RefCounted
## Perjalanan di Jelajah Kampung: enam bab, tiap bab lima misi cerita, lima lawan, dan empat ujian di gang. Hanya aturan dan angkanya;
## simpanannya di Data.jelajah, ujiannya dijalankan ujian.gd, laganya match.gd.
## Laga ke-n baru terbuka sesudah cerita ke-n (cerita.gd). Bab Kota main di GOR, bab Nasional di arena.
## Semua syarat satu laga harus terpenuhi. Kalah dua kali beruntun mundur satu lawan. Bos bab baru mau main kalau keempat ujian lulus.

const Jenjang = preload("res://scripts/jenjang.gd")
const Cerita = preload("res://scripts/cerita.gd")

const BAJU := ["Kaos polos", "Kaos tim", "Jersey bernomor", "Jersey lengkap", "Jersey juara", "Jersey kota", "Jersey nasional"]
const UJIAN := ["juggling", "oper", "tembok", "giring"]
const NAMA_UJIAN := {"juggling": "Juggling", "oper": "Oper-operan", "tembok": "Tembak sasaran", "giring": "Giring bola"}
## Tingkat kesulitan ujian di tiap bab.
const SOAL := {
	"juggling": [{"n": 10, "pas": 0.20}, {"n": 18, "pas": 0.17}, {"n": 28, "pas": 0.145}, {"n": 40, "pas": 0.125}, {"n": 50, "pas": 0.115}, {"n": 60, "pas": 0.105}],
	"oper": [{"n": 4, "detik": 9.0}, {"n": 7, "detik": 8.0}, {"n": 10, "detik": 7.0}, {"n": 14, "detik": 6.0}, {"n": 17, "detik": 5.5}, {"n": 20, "detik": 5.0}],
	"tembok": [{"n": 3, "detik": 60.0, "besar": 0.50, "naik": 1.5, "geser": 0.0}, {"n": 4, "detik": 60.0, "besar": 0.44, "naik": 1.9, "geser": 0.0},
		{"n": 5, "detik": 60.0, "besar": 0.40, "naik": 2.2, "geser": 0.5}, {"n": 6, "detik": 60.0, "besar": 0.36, "naik": 2.6, "geser": 0.8},
		{"n": 7, "detik": 65.0, "besar": 0.34, "naik": 2.8, "geser": 1.0}, {"n": 8, "detik": 70.0, "besar": 0.32, "naik": 3.0, "geser": 1.2}],
	"giring": [{"n": 6, "detik": 24.0, "pencuri": 1}, {"n": 6, "detik": 20.0, "pencuri": 2}, {"n": 6, "detik": 17.0, "pencuri": 3}, {"n": 6, "detik": 15.0, "pencuri": 3},
		{"n": 6, "detik": 14.0, "pencuri": 3}, {"n": 6, "detik": 13.4, "pencuri": 3}],
}
const BAB := [
	{"nama": "Gang 27", "lawan": [
		{"nama": "Anak Gang 27", "jersey": "1f7a4d", "kuat": 0.34, "gaya": "oper", "detik": 120, "skor": [0, 0], "syarat": [["menang", 1]]},
		{"nama": "Gang Mangga", "jersey": "d98a1c", "kuat": 0.40, "gaya": "rapat", "detik": 120, "skor": [0, 0], "syarat": [["menang", 1], ["oper", 10]]},
		{"nama": "Pojok Warung", "jersey": "2f62a8", "kuat": 0.44, "gaya": "keras", "detik": 120, "skor": [0, 1], "syarat": [["menang", 1]]},
		{"nama": "Pemuda Pos Ronda", "jersey": "3a3f4a", "kuat": 0.50, "gaya": "keras", "detik": 130, "skor": [0, 0], "syarat": [["menang", 1], ["rebut", 6]]},
		{"nama": "Sahabat Ujang", "jersey": "8c1f28", "kuat": 0.60, "gaya": "oper", "detik": 150, "skor": [0, 0], "syarat": [["selisih", 2]]}]},
	{"nama": "Antar-RT", "lawan": [
		{"nama": "RT 01 Melati", "jersey": "e0b81f", "kuat": 0.54, "gaya": "rapat", "detik": 110, "skor": [0, 0], "syarat": [["menang", 1], ["nirbobol", 1]]},
		{"nama": "RT 04 Kenanga", "jersey": "5b3b8c", "kuat": 0.58, "gaya": "jauh", "detik": 150, "skor": [0, 2], "syarat": [["menang", 1]]},
		{"nama": "RT 06 Cempaka", "jersey": "c2487a", "kuat": 0.62, "gaya": "oper", "detik": 60, "skor": [0, 0], "syarat": [["menang", 1]]},
		{"nama": "RT 09 Dahlia", "jersey": "17807f", "kuat": 0.68, "gaya": "keras", "detik": 140, "skor": [0, 0], "syarat": [["menang", 1], ["kecele", 4]]},
		{"nama": "RT 11 Juara Bertahan", "jersey": "14181f", "kuat": 0.76, "gaya": "rapat", "detik": 160, "skor": [0, 0], "syarat": [["selisih", 2], ["oper", 16]]}]},
	{"nama": "Kelurahan", "lawan": [
		{"nama": "Karang Taruna Barat", "jersey": "b5521f", "kuat": 0.68, "gaya": "jauh", "detik": 150, "skor": [0, 0], "syarat": [["menang", 1], ["gol", 3]]},
		{"nama": "Sinar Pasar", "jersey": "2c8a4a", "kuat": 0.72, "gaya": "oper", "detik": 160, "skor": [0, 2], "syarat": [["menang", 1]]},
		{"nama": "Bengkel Jaya", "jersey": "44505c", "kuat": 0.76, "gaya": "keras", "detik": 150, "skor": [0, 0], "syarat": [["menang", 1], ["gol_jauh", 1]]},
		{"nama": "Tunas Balai Warga", "jersey": "2f74c0", "kuat": 0.80, "gaya": "rapat", "detik": 130, "skor": [0, 0], "syarat": [["menang", 1], ["nirbobol", 1]]},
		{"nama": "Putra Kelurahan", "jersey": "f0ede4", "kuat": 0.88, "gaya": "oper", "detik": 180, "skor": [0, 1], "syarat": [["selisih", 2]]}]},
	{"nama": "Kecamatan", "lawan": [
		{"nama": "Terminal United", "jersey": "d6382e", "kuat": 0.80, "gaya": "keras", "detik": 60, "skor": [1, 1], "syarat": [["menang", 1]]},
		{"nama": "Bintang Kali", "jersey": "1b6d8f", "kuat": 0.84, "gaya": "jauh", "detik": 200, "skor": [0, 3], "syarat": [["menang", 1]]},
		{"nama": "Gelora Stasiun", "jersey": "6e2a7a", "kuat": 0.90, "gaya": "rapat", "detik": 170, "skor": [0, 0], "syarat": [["menang", 1], ["kecele", 8]]},
		{"nama": "Garuda Pasar Lama", "jersey": "e8a317", "kuat": 0.94, "gaya": "oper", "detik": 180, "skor": [0, 0], "syarat": [["selisih", 2], ["nirbobol", 1]]},
		{"nama": "Raja Kecamatan", "jersey": "0f1116", "kuat": 1.0, "gaya": "keras", "detik": 200, "skor": [0, 1], "syarat": [["selisih", 2]]}]},
	{"nama": "Kota", "lapangan": "gor", "lawan": [
		{"nama": "Pelabuhan FC", "jersey": "1c5fa8", "kuat": 0.90, "gaya": "keras", "detik": 180, "skor": [0, 0], "syarat": [["menang", 1], ["rebut", 8]]},
		{"nama": "Kampus Biru", "jersey": "3fa7d6", "kuat": 0.93, "gaya": "oper", "detik": 180, "skor": [0, 2], "syarat": [["menang", 1]]},
		{"nama": "Menara Selatan", "jersey": "7a1f2b", "kuat": 0.96, "gaya": "rapat", "detik": 160, "skor": [0, 0], "syarat": [["menang", 1], ["nirbobol", 1]]},
		{"nama": "Taman Lestari", "jersey": "3c8a3f", "kuat": 0.98, "gaya": "jauh", "detik": 200, "skor": [0, 1], "syarat": [["selisih", 2]]},
		{"nama": "Bintang Kota", "jersey": "f2c230", "kuat": 1.0, "gaya": "oper", "detik": 220, "skor": [0, 1], "syarat": [["selisih", 2], ["oper", 25]]}]},
	{"nama": "Nasional", "lapangan": "arena", "lawan": [
		{"nama": "Ombak Timur", "jersey": "0f8a8a", "kuat": 0.96, "gaya": "jauh", "detik": 200, "skor": [0, 0], "syarat": [["menang", 1], ["gol", 3]]},
		{"nama": "Rimba Barat", "jersey": "2f5d34", "kuat": 0.98, "gaya": "keras", "detik": 180, "skor": [0, 2], "syarat": [["menang", 1]]},
		{"nama": "Puncak Utara", "jersey": "e9eef2", "kuat": 1.0, "gaya": "rapat", "detik": 200, "skor": [0, 0], "syarat": [["selisih", 2]]},
		{"nama": "Kilat Tengah", "jersey": "f07a1a", "kuat": 1.0, "gaya": "oper", "detik": 200, "skor": [0, 1], "syarat": [["menang", 1], ["nirbobol", 1]]},
		{"nama": "Garda Nusantara", "jersey": "14161c", "kuat": 1.0, "gaya": "oper", "detik": 240, "skor": [0, 2], "syarat": [["selisih", 2]]}]},
]

static var kabar := {}           # hasil laga terakhir, dibaca jelajah.gd

# ------------------------------------------------------------------ keadaan
static func bab() -> int:
	return clampi(int(Data.jelajah.get("bab", 0)), 0, BAB.size())

static func laga() -> int:
	return clampi(int(Data.jelajah.get("laga", 0)), 0, 4)

static func ujian() -> Array:
	return Data.jelajah.get("ujian", [])

static func tamat() -> bool:
	return bab() >= BAB.size()

static func nama_bab() -> String:
	return "Juara nasional" if tamat() else "Bab %d: %s" % [bab() + 1, BAB[bab()]["nama"]]

## Lawan yang sedang menunggu. Sesudah tamat, bos terakhir bisa dilawan lagi.
static func lawan() -> Dictionary:
	return BAB[BAB.size() - 1]["lawan"][4] if tamat() else BAB[bab()]["lawan"][laga()]

static func bos() -> bool:
	return tamat() or laga() == 4

## Banyaknya misi cerita yang selesai di bab ini.
static func cerita() -> int:
	return clampi(int(Data.jelajah.get("cerita", 0)), 0, 5)

## Misi cerita yang harus selesai sebelum laga berikutnya; kosong kalau tidak ada.
static func misi() -> Dictionary:
	return {} if tamat() or cerita() > laga() else Cerita.MISI[bab()][cerita()]

static func catat_cerita() -> void:
	Data.jelajah["cerita"] = cerita() + 1

static func lapangan() -> String:
	return "gang" if tamat() else BAB[bab()].get("lapangan", "gang")

static func terkunci() -> bool:
	return not tamat() and laga() == 4 and ujian().size() < UJIAN.size()

static func soal(jenis: String) -> Dictionary:
	return SOAL[jenis][mini(bab(), SOAL[jenis].size() - 1)]

static func teks_syarat(l: Dictionary) -> String:
	var a: Array = l["syarat"].map(func(s: Array) -> String: return Jenjang.teks(s))
	var t := " dan ".join(a.map(func(x: String) -> String: return x if x == a[0] else x.to_lower()))
	if l["skor"] != [0, 0]:
		t += ", mulai dari %d-%d" % l["skor"]
	return t

static func lolos(l: Dictionary, skor: Array, st: Dictionary) -> bool:
	for s in l["syarat"]:
		var m := Jenjang.maju(s, skor, st, l["skor"])
		if m[0] < m[1]:
			return false
	return true

## Mencatat hasil satu laga. Kembaliannya: {"koin", "bab" (tamat satu bab), "mundur"}.
static func catat_laga(menang: bool) -> Dictionary:
	var d: Dictionary = Data.jelajah
	if tamat():
		return {"koin": 40 if menang else 5, "bab": false, "mundur": false}
	var b := bab()
	if menang:
		d["kalah"] = 0
		if laga() < 4:
			d["laga"] = laga() + 1
			return {"koin": 20 + 10 * b + 5 * laga(), "bab": false, "mundur": false}
		d["bab"] = b + 1
		d["laga"] = 0
		d["ujian"] = []
		d["cerita"] = 0
		return {"koin": 150 * (b + 1), "bab": true, "mundur": false}
	d["kalah"] = int(d.get("kalah", 0)) + 1
	var mundur := int(d["kalah"]) >= 2 and laga() > 0
	if int(d["kalah"]) >= 2:
		d["kalah"] = 0
	if mundur:
		d["laga"] = laga() - 1
	return {"koin": 5, "bab": false, "mundur": mundur}

static func catat_ujian(jenis: String) -> int:
	if tamat() or ujian().has(jenis):
		return 5
	Data.jelajah["ujian"] = ujian() + [jenis]
	return 20 + 15 * bab()

## Simpanan yang rusak atau dari versi lain dibersihkan.
static func rapikan(d) -> Dictionary:
	if not d is Dictionary:
		return {}
	var o := {}
	for k in [["kali", 999999], ["bab", 6], ["laga", 4], ["kalah", 1], ["preman", 6], ["es", 9], ["pakai", 6], ["cerita", 5], ["angkot", 1], ["kota", 1]]:
		if typeof(d.get(k[0])) in [TYPE_INT, TYPE_FLOAT]:
			o[k[0]] = clampi(int(d[k[0]]), 0, k[1])
	if d.get("ujian") is Array:
		o["ujian"] = UJIAN.filter(func(u: String) -> bool: return d["ujian"].has(u))
	var kr := {}
	if d.get("kerja") is Dictionary:
		for k in Cerita.KERJA:
			if typeof(d["kerja"].get(k)) in [TYPE_INT, TYPE_FLOAT]:
				kr[k] = clampi(int(d["kerja"][k]), 0, 99)
	if not kr.is_empty():
		o["kerja"] = kr
	if d.get("kartu") is Array:
		var ada := []
		for n in d["kartu"]:
			if typeof(n) in [TYPE_INT, TYPE_FLOAT] and int(n) >= 0 and int(n) < Cerita.KARTU.size() and not int(n) in ada:
				ada.append(int(n))
		o["kartu"] = ada
	if _kode_sah(d.get("daerah")):
		o["daerah"] = d["daerah"]
	if d.get("tiba") in ["angkot", "bus", "kereta", "pesawat"]:
		o["tiba"] = d["tiba"]
	return o

## Kode kecamatan: "32.15.16".
static func _kode_sah(k) -> bool:
	return k is String and k.length() == 8 and k[2] == "." and k[5] == "." and (k as String).replace(".", "").is_valid_int()

## Preman bab ini belum dikalahkan: jalan ke lapangan masih dihadang.
static func dihadang() -> bool:
	return not tamat() and cerita() > 0 and int(Data.jelajah.get("preman", 0)) <= bab()

static func tujuan() -> String:
	if tamat():
		return "Semua bos sudah kalah. Main lagi kapan saja"
	if not misi().is_empty():
		return "Temui %s: %s" % [misi()["dari"], misi()["judul"]]
	if dihadang():
		return "Ada preman menghadang di dekat lapangan"
	if terkunci():
		return "Luluskan %d ujian lagi, baru bosnya mau main" % (UJIAN.size() - ujian().size())
	return "Temui Bang Ujang: lawan %s" % lawan()["nama"]

# ------------------------------------------------------------------ baju
## Yang sedang dipakai: tertinggi yang sudah terbuka, kecuali dipilih lain dari tas.
static func baju() -> int:
	return clampi(int(Data.jelajah.get("pakai", bab())), 0, bab())

## Bajumu naik satu tingkat tiap bab tamat. t: tim dari Data.tim_laga.
static func berbaju(t: Dictionary, tingkat: int) -> Dictionary:
	if tingkat == 3:
		return t
	var o := t.duplicate()
	if tingkat >= 4:
		o["aksen"] = [Color("e8b93a"), Color("dfe6ee"), Color("ffd24a")][tingkat - 4]
		if tingkat == 6:
			o["celana"] = Color("14161c")
		o["hias"] = (t.get("hias", {}) as Dictionary).merged({"kilap": 1}, true)
		return o
	o["hias"] = {"logo": 0} if tingkat == 0 else {}
	o["motif"] = 0
	o["gk_motif"] = 0
	o["polos"] = 2 if tingkat == 2 else 1
	if tingkat < 2:
		o["jersey"] = Color("ded8ca") if tingkat == 0 else t["jersey"]
		o["aksen"] = (o["jersey"] as Color).darkened(0.1)
		o["celana"] = Color("39414d") if tingkat == 0 else Color("20242b")
		o["kaos"] = Color("ded8ca")
		o["gk"] = Color("8b8f86") if tingkat == 0 else t["gk"]
		o["tampil"] = (t.get("tampil", []) as Array).map(func(p: Dictionary) -> Dictionary:
			return p.merged({"kaki": 3 if tingkat == 0 else 1, "lutut": 0, "gelang": 0, "bandana": 0, "handuk": 0}, true))
	return o
