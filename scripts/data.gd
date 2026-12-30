extends Node
## Simpanan permainan di tablet: tim kamu, koin, karier, misi harian, rekor latihan.
## Mode Offline memakai user://simpan.json; tiap akun online punya berkas
## sendiri (jalur_akun) supaya progres satu akun tidak bocor ke akun lain
## yang masuk di perangkat yang sama.

const PATH := "user://simpan.json"
## Nomor versi format simpanan. Simpanan lama tanpa nomor ini dianggap versi 0
## dan tetap dibaca, karena semua isinya memang sudah dibaca dengan nilai
## bawaan kalau tidak ada; simpanan berikutnya menulis versi ini.
## Versi 2: "bintang" menyimpan bitmask tiga bintang per babak (bit k untuk
## syarat ke-k), bukan lagi jumlahnya. Simpanan versi 0 dan 1 hanya menyimpan
## jumlah n, jadi identitas bintangnya sudah hilang; saat dimuat, n dimigrasi
## menjadi n bintang pertama (1 -> 0b001, 2 -> 0b011, 3 -> 0b111), persis
## seperti peta lama menyalakannya. Sesudah itu bintang yang benar-benar
## tercapai menumpuk di atasnya dan tidak pernah tertukar lagi.
## Simpanan berformat lebih baru dari yang dikenal tidak dibaca dan tidak
## ditimpa, melainkan diamankan ke ".rusak" oleh simpan_aman.gd.
const VERSI_FORMAT := 2
const SimpanAman = preload("res://scripts/simpan_aman.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Klub = preload("res://scripts/klub.gd")

# warna jersey: 10 gratis, 6 dibuka dengan koin
const PALETTE := ["c8102e", "1f5fd1", "f2b705", "1fa34a", "f4f4f4", "1b1b20", "ff7a00", "7b2fd0", "0fb5c9", "e83e8c",
	"8e0b20", "0e1f3d", "c0c0c8", "6b4226", "00a86b", "ffd700"]
const PALETTE_FREE := 10
const COLOR_PRICE := 150

const TINGKAT := [
	{"nama": "Piala antar-RT", "lapangan": "gang", "hadiah": 400},
	{"nama": "Liga kelurahan", "lapangan": "gang", "hadiah": 600},
	{"nama": "Turnamen kecamatan", "lapangan": "gor", "hadiah": 900},
	{"nama": "Kejuaraan kota", "lapangan": "gor", "hadiah": 1300},
	{"nama": "Piala nasional", "lapangan": "arena", "hadiah": 2000},
]

## Gaya main lawan: tiap lawan terasa beda dan perlu dihadapi dengan cara beda.
const GAYA := {
	"keras": {"nama": "Main keras", "saran": "Suka menyapu kaki. Oper sebelum mereka dekat."},
	"oper": {"nama": "Oper cepat", "saran": "Bola jarang diam. Tutup jalur, jangan kejar bola."},
	"jauh": {"nama": "Tembak jauh", "saran": "Menembak dari mana saja. Tekan sejak tengah lapangan."},
	"rapat": {"nama": "Bertahan rapat", "saran": "Menumpuk di depan gawang. Pancing dengan umpan pendek."},
}
const MOTIF_NAMA := ["Polos", "Garis", "Selempang", "Belah dua", "Garis dada", "Rompi", "Ombak", "Pecahan", "Loreng", "Kilat"]

## Latihan tim: koin menaikkan kemampuan, 5 tingkat tiap jenis.
const LATIH := {
	"lari": {"nama": "Lari", "arti": "Pemain lebih cepat"},
	"tembak": {"nama": "Tembakan", "arti": "Lebih kencang dan lurus"},
	"rebut": {"nama": "Rebutan", "arti": "Lebih sering merebut bola"},
	"kiper": {"nama": "Kiper", "arti": "Lebih sering menepis"},
}
const LATIH_MAKS := 5

const NAMA_PEMAIN := ["Agus", "Budi", "Cecep", "Dedi", "Eko", "Feri", "Gilang", "Hendra", "Iwan", "Joko", "Kiki", "Lutfi", "Maman",
	"Nanang", "Opik", "Panji", "Rudi", "Slamet", "Tono", "Ujang", "Wawan", "Yudi", "Zaki", "Asep", "Bagas", "Danu", "Ilham", "Reza", "Tegar", "Yoga"]

const NAMA_LAWAN := [
	["Gang Melati", "Gang Kenanga", "Gang Flamboyan", "Gang Cempaka", "Gang Anggrek", "Gang Dahlia", "Gang Teratai", "Gang Kamboja"],
	["Kampung Sukamaju", "Kampung Sukajadi", "Kampung Mekarsari", "Kampung Tanjung", "Kampung Cibening", "Kampung Kebonsari", "Kampung Rawabaru", "Kampung Pasirjaya"],
	["Kec. Ciwaru", "Kec. Lembah Hijau", "Kec. Batu Ampar", "Kec. Sungai Tiga", "Kec. Kalimas", "Kec. Pandan", "Kec. Sidomulyo", "Kec. Bukit Asri"],
	["Kota Pelabuhan", "Kota Bunga", "Kota Seribu Sungai", "Kota Pesisir", "Kota Hujan", "Kota Lembah", "Kota Gunung", "Kota Batik"],
	["Rajawali Utara", "Banteng Timur", "Elang Barat", "Harimau Selatan", "Badak Tengah", "Merak Raya", "Kijang Pesisir", "Cendrawasih"],
]

const MISI_POOL := [
	{"id": "gol", "teks": "Cetak %d gol di laga mana pun", "target": [3, 5], "hadiah": 80},
	{"id": "menang", "teks": "Menangkan %d laga", "target": [1, 2], "hadiah": 120},
	{"id": "gol_jauh", "teks": "Cetak %d gol dari luar daerah penalti", "target": [1, 2], "hadiah": 100},
	{"id": "oper", "teks": "Selesaikan %d operan", "target": [15, 25], "hadiah": 70},
	{"id": "rebut", "teks": "Rebut bola %d kali", "target": [4, 8], "hadiah": 70},
	{"id": "juggling", "teks": "Juggling %d sentuhan di laga", "target": [10, 25], "hadiah": 70},
	{"id": "gaya", "teks": "Pakai %d gaya: elastico, roulette, atau pelangi", "target": [3, 6], "hadiah": 80},
	{"id": "salto", "teks": "Cetak %d gol salto", "target": [1, 1], "hadiah": 200},
	{"id": "nirbobol", "teks": "Menang tanpa kebobolan %d kali", "target": [1, 1], "hadiah": 150},
	{"id": "latihan_tembak", "teks": "Dapat %d poin di tembak sasaran", "target": [8, 12], "hadiah": 90},
	{"id": "latihan_rondo", "teks": "Dapat %d operan di kucing-kucingan", "target": [8, 12], "hadiah": 90},
	{"id": "latihan_penalti", "teks": "Cetak %d gol di latihan penalti", "target": [3, 4], "hadiah": 90},
]

var tim := {}
var koin := 0
var karier := {}
var misi := {}
var rekor := {"tembak": 0, "oper": 0, "penalti": 0}
var warna_terbuka := []
var tingkat_terbuka := 1
var juara := []
var level := 1
var xp := 0
var runtun := 0              # menang beruntun
var jurus := []              # yang sedang dipasang
var klub := {}               # riwayat, rekor, piala: lihat klub.gd
var bintang := {}            # "0".."29" -> bitmask 0b001..0b111, bit k = bintang syarat ke-k
var legenda := {}            # karier satu pemain: lihat legenda.gd
var jelajah := {}            # Jelajah Kampung: {"kali", "menang": {nama penantang: berapa kali}}
var awal_selesai := false    # onboarding buat tim dan pemain sudah selesai
var jalur_aktif := PATH      # berkas simpanan yang sedang dipakai (offline atau akun)
var revisi := 0              # naik tiap simpan/muat berhasil; polling save online memakainya
var _simpan_jalur := ""      # jalur dan isi teks simpanan terakhir yang benar benar tertulis
var _simpan_teks := ""

func _ready() -> void:
	muat()
	_siapkan()
	simpan()

## Lengkapi keadaan sesudah muat: tim dan karier kosong dibuatkan, misi
## disegarkan. Dipakai juga sesudah save awan diterapkan (online.gd).
func _siapkan() -> void:
	if tim.is_empty():
		tim = tim_awal()
	Skuad.lengkap(tim)
	Klub.rapikan(klub, juara)
	if karier.is_empty():
		mulai_karier(tingkat_terbuka)
	segarkan_misi()

# ------------------------------------------------------------------ tim
func tim_awal() -> Dictionary:
	return {
		"id": "kamu", "nama": "Kampung Merah", "kode": "KMR",
		"jersey": "c8102e", "celana": "f4f4f4", "kaos": "c8102e", "kiper": "1fa34a",
		"logo_bentuk": 0, "logo_warna": "f2b705",
		"pemain": [{"nama": "Joko", "nomor": 1}, {"nama": "Cecep", "nomor": 4}, {"nama": "Budi", "nomor": 7},
			{"nama": "Ujang", "nomor": 11}, {"nama": "Asep", "nomor": 5}],
		"kekuatan": 0.5, "motif": 0, "latih": {},
	}

static func _konsonan(w: String, n: int) -> String:
	var out := w.substr(0, 1)
	for i in range(1, w.length()):
		if out.length() >= n:
			break
		var c := w.substr(i, 1)
		if not (c.to_lower() in ["a", "i", "u", "e", "o"]):
			out += c
	while out.length() < n and w.length() > out.length():
		out += w.substr(out.length(), 1)
	return out.to_upper()

static func kode_dari(nama: String) -> String:
	var words := []
	for w in nama.split(" ", false):
		if w in ["RT", "Gang", "Kampung", "Kota"] or w.is_valid_int() or w.ends_with("."):
			continue
		words.append(w)
	if words.is_empty():
		return nama.replace(" ", "").substr(0, 3).to_upper()
	if words.size() == 1:
		return _konsonan(String(words[0]), 3)
	return _konsonan(String(words[0]), 2) + String(words[words.size() - 1]).substr(0, 1).to_upper()

## Saringan nama tim dan pemain onboarding: kata kasar dan variasinya
## (leet sederhana, huruf berulang, pemisah antar huruf) ditolak.
const NAMA_KASAR := ["anjing", "bangsat", "bajingan", "brengsek", "keparat", "sialan", "kampret", "kontol", "memek", "ngentot", "jancok", "jancuk", "sundal", "pelacur", "lonte", "bokep", "porno", "goblok", "tolol", "idiot", "bego", "monyet", "babi", "taik", "asu", "fuck", "shit", "bitch", "bastard", "dick", "pussy"]
static func nama_ditolak(nama: String) -> bool:
	var leet := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"}
	var bersih := ""
	for c in nama.to_lower():
		var h: String = leet.get(c, c)
		if bersih == "" or bersih[bersih.length() - 1] != h:
			bersih += h
	var kata: Array = []
	for k in bersih.split(" ", false):
		var t := ""
		for c in k:
			if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
				t += c
		if t != "":
			kata.append(t)
	var gabung := "".join(kata)
	for kasar in NAMA_KASAR:
		if kasar.length() >= 5 and gabung.contains(kasar):
			return true
		for k in kata:
			if k == kasar or (kasar.length() >= 4 and k.begins_with(kasar)):
				return true
	return false

func lawan(tingkat: int, i: int, rng: RandomNumberGenerator) -> Dictionary:
	tingkat = clampi(tingkat, 1, TINGKAT.size())
	i = clampi(i, 0, NAMA_LAWAN[tingkat - 1].size() - 1)
	var nama: String = NAMA_LAWAN[tingkat - 1][i]
	var j: String = PALETTE[(i * 3 + tingkat) % PALETTE_FREE]
	if j == tim.get("jersey", ""):
		j = PALETTE[(i * 3 + tingkat + 1) % PALETTE_FREE]
	var celana := "f4f4f4" if j in ["1b1b20", "1f5fd1", "7b2fd0", "c8102e"] else "1b1b20"
	var kiper := "f2b705" if j != "f2b705" else "1fa34a"
	var pemain := []
	var nomor := [1, 5, 8, 14, 9]
	for r in 5:
		pemain.append({"nama": NAMA_PEMAIN[(i * 7 + tingkat * 11 + r * 13) % NAMA_PEMAIN.size()], "nomor": nomor[r]})
	return {
		"id": "ai%d_%d" % [tingkat, i], "nama": nama, "kode": kode_dari(nama),
		"jersey": j, "celana": celana, "kaos": j, "kiper": kiper,
		"logo_bentuk": (i + tingkat) % 6, "logo_isi": (i * 2 + tingkat * 3) % 9, "logo_warna": PALETTE[(i + 4) % PALETTE_FREE],
		"pemain": pemain, "motif": 5 if tingkat == 1 and i % 2 == 0 else ((i + tingkat) % 5 if tingkat < 3 else [6, 2, 9, 1, 7, 4, 8, 3][(i * 3 + tingkat) % 8]), "hias": {"kaus": (i + tingkat) % 3, "celana": i % 2, "huruf": (i + tingkat) % 3, "kilap": int(tingkat > 3)}, "gaya": GAYA.keys()[(i + tingkat) % 4], "benih": i * 3 + tingkat, "kekuatan": clampf(0.07 + 0.145 * (tingkat - 1) + rng.randf_range(-0.05, 0.09), 0.0, 1.0),
	}

static func warna(hex) -> Color:
	return Color(String(hex))

func tingkat_latih(jenis: String) -> int:
	return int((tim.get("latih", {}) as Dictionary).get(jenis, 0))

func harga_latih(jenis: String) -> int:
	return 120 + 130 * tingkat_latih(jenis)

func beli_latih(jenis: String) -> bool:
	var h := harga_latih(jenis)
	if tingkat_latih(jenis) >= LATIH_MAKS or koin < h:
		return false
	koin -= h
	if not tim.has("latih"):
		tim["latih"] = {}
	tim["latih"][jenis] = tingkat_latih(jenis) + 1
	simpan()
	return true

# ------------------------------------------------------------------ karier
func mulai_karier(tingkat: int) -> void:
	tingkat = clampi(tingkat, 1, TINGKAT.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system()) + tingkat
	var tims := [{"id": "kamu"}]
	var urut := range(8)
	urut.shuffle()
	for k in 7:
		tims.append(lawan(tingkat, urut[k], rng))
	var a := [0, 1, 2, 3]
	var b := [4, 5, 6, 7]
	var laga := []
	for g in [a, b]:
		for pair in [[0, 1], [2, 3], [0, 2], [1, 3], [0, 3], [1, 2]]:
			laga.append({"a": g[pair[0]], "b": g[pair[1]], "fase": "grup", "ronde": 0, "skor": null, "pen": null})
	# ronde 1, 2, 3 grup
	for i in laga.size():
		laga[i]["ronde"] = int((i % 6) / 2) + 1
	karier = {"tingkat": tingkat, "tim": tims, "grup": [a, b], "laga": laga, "fase": "grup"}

func tim_karier(i: int) -> Dictionary:
	var t: Dictionary = karier["tim"][i]
	if t.get("id", "") == "kamu":
		return tim
	return t

func klasemen(g: int) -> Array:
	var rows := []
	for i in karier["grup"][g]:
		rows.append({"i": i, "main": 0, "menang": 0, "seri": 0, "kalah": 0, "gm": 0, "gk": 0, "poin": 0})
	for l in karier["laga"]:
		if l["fase"] != "grup" or l["skor"] == null:
			continue
		for r in rows:
			var mine := -1
			if r["i"] == l["a"]:
				mine = 0
			elif r["i"] == l["b"]:
				mine = 1
			if mine < 0:
				continue
			var gf: int = l["skor"][mine]
			var ga: int = l["skor"][1 - mine]
			r["main"] += 1
			r["gm"] += gf
			r["gk"] += ga
			if gf > ga:
				r["menang"] += 1
				r["poin"] += 3
			elif gf == ga:
				r["seri"] += 1
				r["poin"] += 1
			else:
				r["kalah"] += 1
	rows.sort_custom(func(x, y) -> bool:
		if x["poin"] != y["poin"]:
			return x["poin"] > y["poin"]
		var dx: int = x["gm"] - x["gk"]
		var dy: int = y["gm"] - y["gk"]
		if dx != dy:
			return dx > dy
		return x["gm"] > y["gm"])
	return rows

## Laga kamu berikutnya, atau -1 kalau tidak ada.
func laga_berikut() -> int:
	for i in karier["laga"].size():
		var l: Dictionary = karier["laga"][i]
		if l["skor"] == null and (l["a"] == 0 or l["b"] == 0):
			return i
	return -1

func _simulasi(l: Dictionary, rng: RandomNumberGenerator) -> void:
	var sa: float = tim_karier(l["a"]).get("kekuatan", 0.5)
	var sb: float = tim_karier(l["b"]).get("kekuatan", 0.5)
	var ga := _poisson(clampf(1.9 + (sa - sb) * 2.0, 0.4, 4.0), rng)
	var gb := _poisson(clampf(1.9 + (sb - sa) * 2.0, 0.4, 4.0), rng)
	l["skor"] = [ga, gb]
	Klub.bagi_gol(karier, l["a"], tim_karier(l["a"]), ga, rng)
	Klub.bagi_gol(karier, l["b"], tim_karier(l["b"]), gb, rng)
	if l["fase"] != "grup" and ga == gb:
		var pa := rng.randi_range(2, 5)
		var pb := rng.randi_range(2, 5)
		if pa == pb:
			pa += 1 if rng.randf() < 0.5 + (sa - sb) * 0.3 else 0
			pb += 0 if pa > pb else 1
		l["pen"] = [pa, pb]

static func _poisson(lam: float, rng: RandomNumberGenerator) -> int:
	var l := exp(-lam)
	var k := 0
	var p := 1.0
	while true:
		p *= rng.randf()
		if p <= l:
			break
		k += 1
	return mini(k, 9)

## Sebelum laga kamu dimainkan: laga lain di ronde yang sama disimulasikan.
func siapkan_ronde() -> void:
	var idx := laga_berikut()
	if idx < 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var l: Dictionary = karier["laga"][idx]
	for o in karier["laga"]:
		if o["skor"] == null and o["fase"] == l["fase"] and o["ronde"] == l["ronde"] and o["a"] != 0 and o["b"] != 0:
			_simulasi(o, rng)

func pemenang(l: Dictionary) -> int:
	var s: Array = l["skor"]
	if s[0] > s[1]:
		return l["a"]
	if s[1] > s[0]:
		return l["b"]
	if l["pen"] != null:
		return l["a"] if l["pen"][0] > l["pen"][1] else l["b"]
	return l["a"]

## Catat hasil laga kamu, lalu majukan fase karier. Mengembalikan koin hadiah.
func hasil_karier(skor_kamu: int, skor_lawan: int, pen = null, rapor := [[], []]) -> int:
	var idx := laga_berikut()
	if idx < 0:
		return 0
	var l: Dictionary = karier["laga"][idx]
	if l["a"] == 0:
		l["skor"] = [skor_kamu, skor_lawan]
		if pen != null:
			l["pen"] = [pen[0], pen[1]]
	else:
		l["skor"] = [skor_lawan, skor_kamu]
		if pen != null:
			l["pen"] = [pen[1], pen[0]]
	var hadiah := 15 + skor_kamu * 10
	if skor_kamu > skor_lawan:
		hadiah += 100
	elif skor_kamu == skor_lawan:
		hadiah += 40
	Klub.catat_rapor(karier, 0, rapor[0])
	Klub.catat_rapor(karier, l["b"] if l["a"] == 0 else l["a"], rapor[1])
	_majukan()
	if karier["fase"] == "juara":
		var t: int = karier["tingkat"]
		hadiah += int(TINGKAT[t - 1]["hadiah"])
		if not juara.has(t):
			juara.append(t)
		klub["piala"][str(t)] = int(klub["piala"].get(str(t), 0)) + 1
		tingkat_terbuka = maxi(tingkat_terbuka, mini(5, t + 1))
	koin += hadiah
	simpan()
	return hadiah

func _majukan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var fase: String = karier["fase"]
	var sisa := false
	var ronde_kamu := 99
	for l in karier["laga"]:
		if l["fase"] == fase and l["skor"] == null and (l["a"] == 0 or l["b"] == 0):
			ronde_kamu = mini(ronde_kamu, int(l["ronde"]))
	for l in karier["laga"]:
		if l["fase"] == fase and l["skor"] == null:
			if l["a"] == 0 or l["b"] == 0:
				sisa = true
			elif int(l["ronde"]) < ronde_kamu:
				_simulasi(l, rng)
	if sisa:
		return
	if fase == "grup":
		var ka := klasemen(0)
		var kb := klasemen(1)
		var semi := [[ka[0]["i"], kb[1]["i"]], [kb[0]["i"], ka[1]["i"]]]
		for s in semi:
			karier["laga"].append({"a": s[0], "b": s[1], "fase": "semi", "ronde": 4, "skor": null, "pen": null})
		var lolos := false
		for s in semi:
			if s[0] == 0 or s[1] == 0:
				lolos = true
		karier["fase"] = "semi"
		if not lolos:
			for l in karier["laga"]:
				if l["fase"] == "semi" and l["skor"] == null:
					_simulasi(l, rng)
			_buat_final(rng)
			karier["fase"] = "gugur"
	elif fase == "semi":
		_buat_final(rng)
		var f: Dictionary = karier["laga"][karier["laga"].size() - 1]
		if f["a"] == 0 or f["b"] == 0:
			karier["fase"] = "final"
		else:
			_simulasi(f, rng)
			karier["fase"] = "gugur"
	elif fase == "final":
		var f2: Dictionary = karier["laga"][karier["laga"].size() - 1]
		karier["fase"] = "juara" if pemenang(f2) == 0 else "runner"

func _buat_final(rng: RandomNumberGenerator) -> void:
	var ws := []
	for l in karier["laga"]:
		if l["fase"] == "semi":
			if l["skor"] == null:
				_simulasi(l, rng)
			ws.append(pemenang(l))
	karier["laga"].append({"a": ws[0], "b": ws[1], "fase": "final", "ronde": 5, "skor": null, "pen": null})

func karier_selesai() -> bool:
	return karier["fase"] in ["juara", "runner", "gugur"]

# ------------------------------------------------------------------ level, jurus, tantangan
## Tambah XP, naikkan level, bagikan koinnya. Hasilnya dipakai papan akhir laga.
func tambah_xp(n: int) -> Dictionary:
	var r := {"dapat": n, "level0": level, "isi0": isi_level(), "terbuka": [], "koin": 0}
	xp += n
	preload("res://scripts/toko.gd").tambah(n)
	while level < Jenjang.LEVEL_MAKS and xp >= Jenjang.butuh(level):
		xp -= Jenjang.butuh(level)
		level += 1
		r["koin"] += Jenjang.hadiah_level(level)
		r["terbuka"].append_array(Jenjang.buka_di(level))
	if level >= Jenjang.LEVEL_MAKS:
		xp = mini(xp, Jenjang.butuh(level))
	koin += int(r["koin"])
	r["level1"] = level
	r["isi1"] = isi_level()
	return r

## Dua tambahan XP berurutan ditampilkan sebagai satu.
func gabung_xp(a: Dictionary, b: Dictionary) -> Dictionary:
	a["dapat"] += b["dapat"]
	a["koin"] += b["koin"]
	a["terbuka"].append_array(b["terbuka"])
	a["level1"] = b["level1"]
	a["isi1"] = b["isi1"]
	return a

func isi_level() -> float:
	return clampf(float(xp) / Jenjang.butuh(level), 0.0, 1.0)

func jurus_terbuka(j: String) -> bool:
	return level >= int(Jenjang.JURUS[j]["level"])

## Pasang atau lepas. false kalau belum terbuka atau petaknya penuh.
func pasang_jurus(j: String) -> bool:
	if jurus.has(j):
		jurus.erase(j)
	elif jurus_terbuka(j) and jurus.size() < Jenjang.petak(level):
		jurus.append(j)
	else:
		return false
	simpan()
	return true

## Bitmask bintang babak ini: bit k menyala kalau syarat ke-k sudah pernah
## tercapai, di laga mana pun. Syarat berbeda dari permainan berbeda menumpuk.
func mask_bintang(i: int) -> int:
	return int(bintang.get(str(i), 0)) & 0b111

## Bintang syarat ke-k (0..2) babak ini sudah dimiliki atau belum. Ini yang
## dibaca peta dan rincian babak supaya bintang yang menyala tepat yang
## tercapai, bukan sekadar bintang pertama sejumlah yang dimiliki.
func bintang_ke(i: int, k: int) -> bool:
	return k >= 0 and k < 3 and (mask_bintang(i) & (1 << k)) != 0

static func _jumlah_bit(mask: int) -> int:
	var n := 0
	for k in 3:
		n += int((mask & (1 << k)) != 0)
	return n

## Jumlah bintang babak ini, 0 sampai 3, tanpa peduli bintang yang mana.
func bintang_babak(i: int) -> int:
	return _jumlah_bit(mask_bintang(i))

func total_bintang() -> int:
	var n := 0
	for k in bintang:
		n += _jumlah_bit(int(bintang[k]) & 0b111)
	return n

## Babak terbuka kalau babak sebelumnya punya bintang apa pun, termasuk
## hanya bintang ketiganya saja.
func babak_terbuka(i: int) -> bool:
	return i == 0 or mask_bintang(i - 1) != 0

## Babak pertama yang belum punya bintang, atau yang terakhir.
func babak_berikut() -> int:
	for i in Jenjang.BABAK.size():
		if mask_bintang(i) == 0:
			return i
	return Jenjang.BABAK.size() - 1

## Catat bintang babak ini: dapat = [bool, bool, bool] syarat yang tercapai
## di laga ini. Bintang yang sudah dimiliki dari laga sebelumnya tetap
## dimiliki; hanya bintang yang benar-benar baru yang memberi koin, jadi
## mengulang syarat yang sama tidak membayar dua kali.
func hasil_babak(i: int, dapat: Array) -> int:
	var lama := mask_bintang(i)
	var kini := 0
	for k in mini(3, dapat.size()):
		if bool(dapat[k]):
			kini |= 1 << k
	var gabung := lama | kini
	if gabung != lama:
		bintang[str(i)] = gabung
	var h := _jumlah_bit(kini & ~lama) * Jenjang.hadiah_bintang(i)
	koin += h
	simpan()
	return h

# ------------------------------------------------------------------ misi harian
func _hari() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]

func segarkan_misi() -> void:
	var hari := _hari()
	if misi.get("tanggal", "") == hari:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(hari)
	var pool := MISI_POOL.duplicate()
	var daftar := []
	for k in 3:
		var m: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var tgt: int = rng.randi_range(m["target"][0], m["target"][1])
		daftar.append({"id": m["id"], "teks": String(m["teks"]) % tgt, "target": tgt, "progres": 0, "hadiah": m["hadiah"], "diambil": false})
	misi = {"tanggal": hari, "daftar": daftar}

## Catat kejadian untuk misi. Untuk rekor latihan, nilai dipakai sebagai skor terbaik satu sesi.
func catat(id: String, nilai: int) -> void:
	segarkan_misi()
	for m in misi["daftar"]:
		if m["id"] != id or m["diambil"]:
			continue
		if id.begins_with("latihan_"):
			m["progres"] = maxi(int(m["progres"]), nilai)
		else:
			m["progres"] = mini(int(m["target"]), int(m["progres"]) + nilai)

func ambil_misi(i: int) -> int:
	var m: Dictionary = misi["daftar"][i]
	if m["diambil"] or int(m["progres"]) < int(m["target"]):
		return 0
	m["diambil"] = true
	koin += int(m["hadiah"])
	simpan()
	return int(m["hadiah"])

## Latihan selesai: poin, huruf nilai, hadiah yang hanya sekali untuk tiap nilai, dan kemampuan yang naik.
func hasil_latihan(jenis: String, skor: int, sulit: int) -> Dictionary:
	const L = preload("res://scripts/latihan.gd")
	catat("latihan_" + jenis, skor)
	rekor[jenis] = maxi(int(rekor.get(jenis, 0)), skor)
	if not klub.has("latih"):
		klub["latih"] = {}
	var c: Dictionary = klub["latih"].get(jenis, {})
	klub["latih"][jenis] = c
	c["main"] = int(c.get("main", 0)) + 1
	var out := {"judul": "Selesai", "baris": [], "koin": 0}
	if not L.JENIS.has(jenis):      # tutorial dan main bebas
		if jenis == "tutorial" and not c.has("poin") and skor >= 5:
			c["poin"] = skor
			out["koin"] = 100
			out["baris"].append("Kamu siap main!")
		koin += int(out["koin"])
		simpan()
		return out
	var p := L.poin(skor, sulit)
	var h := L.huruf(jenis, p)
	var n := L.HURUF.find(h) + 1
	var lama := int(c.get("poin", -1))
	out["huruf"] = h
	out["poin"] = p
	out["baris"].append("%d %s, %s" % [skor, L.JENIS[jenis]["satuan"], L.TINGKAT[sulit].to_lower()])
	out["baris"].append("Rekor baru!" if p > lama else "Rekor %d" % lama)
	if p > lama:
		c["poin"] = p
		c["huruf"] = h
		c["sulit"] = sulit
	for i in range(int(c.get("hadiah", 0)), n):
		out["koin"] += int(L.HADIAH[i])
	c["hadiah"] = maxi(int(c.get("hadiah", 0)), n)
	out["koin"] += skor * 2
	var naik := maxi(0, n - 2)      # A satu kali, S sekali lagi
	var tambah := naik - int(c.get("naik", 0))
	if tambah > 0:
		c["naik"] = naik
		for i in 5:
			var m: Dictionary = tim["pemain"][i]["mampu"]
			for k in L.JENIS[jenis]["naik"]:
				m[k] = mini(99, int(m[k]) + tambah)
		out["baris"].append("%s +%d untuk pemain inti" % [" dan ".join((L.JENIS[jenis]["naik"] as Array).map(func(x: String) -> String: return Skuad.MAMPU[x])), tambah])
	koin += int(out["koin"])
	out["xp"] = tambah_xp(10 + mini(60, skor * 3))   # XP dulu, baru simpan: dibunuh di papan hasil tidak menghilangkan XP
	simpan()
	return out

# ------------------------------------------------------------------ simpan dan muat
## Isi simpanan persis seperti yang ditulis ke berkas dan dikirim ke save
## awan. Kuncinya hanya yang dikenal server (server-online/README.md).
func isi_simpan() -> Dictionary:
	return {"versi": VERSI_FORMAT, "tim": tim, "koin": koin, "karier": karier, "misi": misi, "rekor": rekor,
		"warna_terbuka": warna_terbuka, "tingkat_terbuka": tingkat_terbuka, "juara": juara,
		"level": level, "xp": xp, "runtun": runtun, "jurus": jurus, "bintang": bintang, "klub": klub, "legenda": legenda, "jelajah": jelajah, "awal": awal_selesai}

## Jalur simpanan satu akun. Username di-hash supaya nama tidak terbaca
## dari nama berkas dan tidak ada karakter aneh yang masuk jalur.
static func jalur_akun(username: String) -> String:
	return "user://simpan-akun-%s.json" % username.strip_edges().sha256_text().left(32)

## Pindah berkas simpanan aktif. Keadaan sekarang disimpan dulu ke berkas
## lamanya, lalu berkas baru dimuat; berkas baru yang belum ada berarti
## mulai dari bawaan, bukan meneruskan keadaan akun sebelumnya.
## benih=true menyalin berkas aktif sekarang jadi isi awal berkas baru:
## hanya untuk save offline yang dibawa masuk akun pertama kali, dan
## migrasi save lama yang dulu bercampur di berkas offline.
func pakai_jalur(path: String, benih := false) -> void:
	if path == jalur_aktif:
		return
	simpan()
	if benih and not FileAccess.file_exists(path) and FileAccess.file_exists(jalur_aktif):
		DirAccess.copy_absolute(jalur_aktif, path)
		if FileAccess.file_exists(jalur_aktif + ".cadangan"):
			DirAccess.copy_absolute(jalur_aktif + ".cadangan", path + ".cadangan")
	jalur_aktif = path
	if not muat(path):
		_kosongkan()
	_siapkan()
	simpan()

## Akun yang sama berganti username: berkasnya ikut pindah, isinya sama.
func pindah_jalur(path: String) -> void:
	if path == jalur_aktif:
		return
	simpan()
	if FileAccess.file_exists(jalur_aktif):
		DirAccess.copy_absolute(jalur_aktif, path)
		if FileAccess.file_exists(jalur_aktif + ".cadangan"):
			DirAccess.copy_absolute(jalur_aktif + ".cadangan", path + ".cadangan")
	jalur_aktif = path

## Hapus simpanan lokal satu akun beserta cadangannya (hapus akun).
func hapus_jalur(path: String) -> void:
	for akhiran in ["", ".cadangan", ".sementara", ".rusak", ".pulih", ".cadangan.sementara"]:
		if FileAccess.file_exists(path + akhiran):
			DirAccess.remove_absolute(path + akhiran)
	var d := DirAccess.open("user://")
	if d != null:
		var awalan := path.get_file() + ".rusak."
		for nama in d.get_files():
			if nama.begins_with(awalan):
				DirAccess.remove_absolute("user://" + nama)

func _kosongkan() -> void:
	tim = {}
	koin = 0
	karier = {}
	misi = {}
	rekor = {"tembak": 0, "oper": 0, "penalti": 0}
	warna_terbuka = []
	tingkat_terbuka = 1
	juara = []
	level = 1
	xp = 0
	runtun = 0
	jurus = []
	klub = {}
	bintang = {}
	legenda = {}
	jelajah = {}
	awal_selesai = false

## Simpan lewat berkas sementara dan cadangan, lihat simpan_aman.gd.
## Jalur kosong berarti berkas aktif; jalur terang terangan hanya untuk tes.
func simpan(path := "") -> bool:
	var tujuan := path if path != "" else jalur_aktif
	var teks := JSON.stringify(isi_simpan())
	# Pindah layar dan resize memanggil simpan terus. Isi yang sama
	# persis dengan yang sudah tertulis tidak ditulis ulang: menulisnya
	# berarti berkas sementara, salinan cadangan, dan hash save online
	# dihitung lagi, padahal tidak ada yang berubah.
	if tujuan == _simpan_jalur and teks == _simpan_teks and FileAccess.file_exists(tujuan):
		return true
	var ok := SimpanAman.tulis_teks(tujuan, teks, _sah_berkas)
	if ok:
		_simpan_jalur = tujuan
		_simpan_teks = teks
		revisi += 1
	return ok

## Terapkan save dari server awan sebagai simpanan lokal. Ditulis lewat
## jalur aman yang sama, jadi simpanan lokal sebelumnya menjadi cadangan
## ".cadangan" dan tidak hilang begitu saja. Save berformat lebih baru
## dari yang dikenal ditolak tanpa mengubah apa pun.
func terapkan_simpan(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	var versi = d.get("versi", 0)
	if typeof(versi) not in [TYPE_INT, TYPE_FLOAT] or int(versi) > VERSI_FORMAT:
		return false
	if not SimpanAman.tulis_teks(jalur_aktif, JSON.stringify(d), _sah_berkas):
		return false
	if not muat():
		return false
	_siapkan()
	simpan()
	return true

## Baca JSON tanpa mencetak galat ke log: berkas rusak memang kejadian yang
## ditangani di sini, bukan kesalahan program.
static func _baca_json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		return null
	return json.data

## Nilai simpanan tidak dipercaya begitu saja: simpanan lama, rusak sebagian,
## atau diubah tangan bisa berisi tipe salah dan angka di luar rentang. Yang
## salah tipe diganti bawaan aman, yang di luar rentang dijepit, supaya muat
## tidak pernah error dan karier tidak macet di tengah jalan.
static func _angka(v, bawaan: int, a: int, b: int) -> int:
	return clampi(int(v), a, b) if (v is int or v is float) and is_finite(float(v)) else bawaan

static func _pecahan(v, bawaan: float, a: float, b: float) -> float:
	return clampf(float(v), a, b) if (v is int or v is float) and is_finite(float(v)) else bawaan

static func _teks(v, bawaan: String, maks := 0) -> String:
	if not v is String or (v as String).strip_edges() == "":
		return bawaan
	return (v as String).left(maks) if maks > 0 else v

static func _benar(v, bawaan: bool) -> bool:
	return v if v is bool else bawaan

static func _warna_sah(v, bawaan: String) -> String:
	return v if v is String and Color.html_is_valid(v) else bawaan

static func _rapikan_pemain(p, i: int) -> Dictionary:
	var out: Dictionary = (p as Dictionary).duplicate(true) if p is Dictionary else {}
	out["nama"] = _teks(out.get("nama"), "Pemain %d" % (i + 1), 24)
	out["nomor"] = _angka(out.get("nomor"), i + 1, 1, 99)
	if out.has("posisi"):
		out["posisi"] = _angka(out["posisi"], mini(i, 4), 0, 4)
	if out.has("umur"):
		out["umur"] = _angka(out["umur"], 20, 10, 60)
	if out.has("wajah"):
		out["wajah"] = _angka(out["wajah"], i, 0, 1000000)
	for k in ["marga", "asal", "selebrasi", "kunci", "kartu", "tingkat"]:
		if out.has(k):
			out[k] = _teks(out[k], "", 40 if k == "kartu" else 32)
	for k in ["potensi", "harga", "naik", "ganti"]:
		if out.has(k):
			out[k] = _angka(out[k], 0, 0, 999999)
	if out.get("mampu") is Dictionary:
		var m: Dictionary = out["mampu"]
		for k in Skuad.MAMPU:
			m[k] = _angka(m.get(k), 60, 20, 99)
	else:
		out.erase("mampu")      # dilengkapi lagi oleh Skuad.lengkap
	for k in ["tampil", "bawaan"]:
		if out.get(k) is Dictionary:
			var d: Dictionary = {}
			for kunci in out[k]:
				if out[k][kunci] is int or out[k][kunci] is float:
					d[String(kunci)] = _angka(out[k][kunci], 0, -1, 100)
			out[k] = d
		else:
			out.erase(k)
	if out.get("rapor") is Dictionary:
		var r: Dictionary = {}
		for kunci in out["rapor"]:
			if out["rapor"][kunci] is int or out["rapor"][kunci] is float:
				r[String(kunci)] = _pecahan(out["rapor"][kunci], 0.0, 0.0, 999999.0)
		out["rapor"] = r
	else:
		out.erase("rapor")
	return out

func _rapikan_tim(t) -> Dictionary:
	if not t is Dictionary or (t as Dictionary).is_empty():
		return {}
	var out: Dictionary = (t as Dictionary).duplicate(true)
	out["id"] = _teks(out.get("id"), "", 24)
	out["nama"] = _teks(out.get("nama"), "Tim", 32)
	out["kode"] = _teks(out.get("kode"), "TIM", 6)
	for k in ["jersey", "celana", "kaos", "kiper", "logo_warna", "aksen", "kiper_celana", "kiper_kaos"]:
		if out.has(k):
			out[k] = _warna_sah(out[k], "c8102e")
	out["logo_bentuk"] = _angka(out.get("logo_bentuk"), 0, 0, 9)
	if out.has("logo_isi"):
		out["logo_isi"] = _angka(out["logo_isi"], 0, 0, 8)
	out["motif"] = _angka(out.get("motif"), 0, 0, MOTIF_NAMA.size() - 1)
	if out.has("kiper_motif"):
		out["kiper_motif"] = _angka(out["kiper_motif"], 0, 0, 9)
	if out.has("benih"):
		out["benih"] = _angka(out["benih"], 0, 0, 99999)
	if out.has("kekuatan"):
		out["kekuatan"] = _pecahan(out["kekuatan"], 0.5, 0.0, 1.0)
	out["gaya"] = out.get("gaya") if GAYA.has(out.get("gaya")) else ""
	var latih := {}
	if out.get("latih") is Dictionary:
		for k in LATIH:
			if out["latih"].has(k):
				latih[k] = _angka(out["latih"][k], 0, 0, LATIH_MAKS)
	out["latih"] = latih
	if out.get("hias") is Dictionary:
		var hias := {}
		for k in out["hias"]:
			hias[String(k)] = _teks(out["hias"][k], "", 24) if out["hias"][k] is String else _angka(out["hias"][k], 0, 0, 2)
		out["hias"] = hias
	else:
		out.erase("hias")
	if out.get("tandang") is Dictionary:
		var td: Dictionary = out["tandang"]
		for k in ["jersey", "celana", "kaos", "kiper", "logo_warna"]:
			if td.has(k):
				td[k] = _warna_sah(td[k], "f4f4f4")
	else:
		out.erase("tandang")
	var pemain := []
	if out.get("pemain") is Array:
		for i in mini((out["pemain"] as Array).size(), 20):
			pemain.append(_rapikan_pemain(out["pemain"][i], i))
	out["pemain"] = pemain
	return out

static func _skor_sah(v):
	if v is Array and (v as Array).size() == 2 and (v[0] is int or v[0] is float) and (v[1] is int or v[1] is float):
		return [_angka(v[0], 0, 0, 99), _angka(v[1], 0, 0, 99)]
	return null

## Karier yang strukturnya rusak dikembalikan kosong supaya mulai lagi dari
## awal, bukan macet tanpa laga berikutnya. Yang rusak sebagian saja, seperti
## skor salah tipe, dibersihkan dan kariernya diteruskan.
func _rapikan_karier(k) -> Dictionary:
	if not k is Dictionary or (k as Dictionary).is_empty():
		return {}
	var tingkat := _angka(k.get("tingkat"), 0, 0, 5)
	if tingkat < 1 or not k.get("tim") is Array or (k["tim"] as Array).size() != 8 or not k.get("laga") is Array:
		return {}
	var fase := _teks(k.get("fase"), "", 16)
	if fase not in ["grup", "semi", "final", "juara", "runner", "gugur"]:
		return {}
	var tims := []
	for i in 8:
		var t := _rapikan_tim(k["tim"][i])
		if i == 0:
			tims.append({"id": "kamu"})
			continue
		if t.is_empty():
			t = lawan(tingkat, i - 1, RandomNumberGenerator.new())
		elif String(t.get("id", "")).begins_with("ai") and t.get("gaya", "") == "":
			# simpanan versi lama: lawan belum punya gaya main, motif, dan nama pemain
			var kode := String(t["id"]).trim_prefix("ai").split("_")
			if kode.size() == 2 and kode[0].is_valid_int() and kode[1].is_valid_int() \
					and int(kode[0]) in range(1, 6) and int(kode[1]) in range(0, 8):
				var baru := lawan(int(kode[0]), int(kode[1]), RandomNumberGenerator.new())
				for kunci in ["pemain", "motif", "gaya", "benih"]:
					if kunci == "pemain" and not (t["pemain"] as Array).is_empty():
						continue
					t[kunci] = baru[kunci]
		tims.append(t)
	var grup := [[0, 1, 2, 3], [4, 5, 6, 7]]
	if k.get("grup") is Array and (k["grup"] as Array).size() == 2:
		var calon := []
		var terlihat := {}
		for g in k["grup"]:
			var gi := []
			if g is Array:
				for x in g:
					var n := _angka(x, -1, -1, 7)
					if n >= 0 and not terlihat.has(n):
						terlihat[n] = true
						gi.append(n)
			calon.append(gi)
		if calon[0].size() == 4 and calon[1].size() == 4:
			grup = calon
	var laga := []
	for l in (k["laga"] as Array).slice(0, 30):
		if not l is Dictionary:
			continue
		var a := _angka(l.get("a"), -1, -1, 7)
		var b := _angka(l.get("b"), -1, -1, 7)
		var f := _teks(l.get("fase"), "", 16)
		if a < 0 or b < 0 or a == b or f not in ["grup", "semi", "final"]:
			continue
		laga.append({"a": a, "b": b, "fase": f, "ronde": _angka(l.get("ronde"), 0, 0, 5),
			"skor": _skor_sah(l.get("skor")), "pen": _skor_sah(l.get("pen"))})
	if laga.is_empty():
		return {}
	# Karier yang belum selesai wajib punya laga kamu yang belum dimainkan;
	# kalau tidak, ia macet selamanya dan lebih baik dimulai ulang.
	if fase not in ["juara", "runner", "gugur"]:
		var ada := false
		for l in laga:
			if l["skor"] == null and (l["a"] == 0 or l["b"] == 0):
				ada = true
		if not ada:
			return {}
	var out: Dictionary = (k as Dictionary).duplicate(true)
	out["tingkat"] = tingkat
	out["tim"] = tims
	out["grup"] = grup
	out["laga"] = laga
	out["fase"] = fase
	return out

func _rapikan_misi(m) -> Dictionary:
	if not m is Dictionary or not m.get("daftar") is Array:
		return {}
	var daftar := []
	for x in (m["daftar"] as Array).slice(0, 10):
		if not x is Dictionary:
			continue
		var asal := {}
		for p in MISI_POOL:
			if x.get("id") is String and p["id"] == x["id"]:
				asal = p
		if asal.is_empty():
			continue
		var target := _angka(x.get("target"), int(asal["target"][0]), 1, 999)
		daftar.append({"id": asal["id"], "teks": _teks(x.get("teks"), String(asal["teks"]) % target, 80),
			"target": target, "progres": _angka(x.get("progres"), 0, 0, target),
			"hadiah": _angka(x.get("hadiah"), int(asal["hadiah"]), 0, 10000),
			"diambil": _benar(x.get("diambil"), false)})
	if daftar.is_empty():
		return {}
	return {"tanggal": _teks(m.get("tanggal"), "", 16), "daftar": daftar}

func _rapikan_klub(k) -> Dictionary:
	if not k is Dictionary:
		return {}
	var out: Dictionary = (k as Dictionary).duplicate(true)
	if out.get("riwayat") is Array:
		out["riwayat"] = (out["riwayat"] as Array).filter(func(x) -> bool: return x is Dictionary).slice(-100)
	else:
		out.erase("riwayat")
	if out.get("catatan") is Dictionary:
		var c: Dictionary = out["catatan"]
		for kunci in ["main", "menang", "seri", "kalah", "gol", "bobol", "nirbobol", "runtun_maks"]:
			if c.has(kunci):
				c[kunci] = _angka(c[kunci], 0, 0, 999999)
		if c.get("besar") is Dictionary and _skor_sah(c["besar"].get("skor")) != null:
			c["besar"] = {"skor": _skor_sah(c["besar"]["skor"]), "lawan": _teks(c["besar"].get("lawan"), "", 32)}
		else:
			c["besar"] = {}
	else:
		out.erase("catatan")
	for bagian in ["piala", "tonggak"]:
		if out.get(bagian) is Dictionary:
			var d := {}
			for kunci in out[bagian]:
				d[String(kunci)] = _angka(out[bagian][kunci], 0, 0, 9999)
			out[bagian] = d
		else:
			out.erase(bagian)
	if out.get("latih") is Dictionary:
		var latih := {}
		for jenis in out["latih"]:
			if out["latih"][jenis] is Dictionary:
				var c: Dictionary = out["latih"][jenis]
				for kunci in ["main", "poin", "hadiah", "naik", "sulit"]:
					if c.has(kunci):
						c[kunci] = _angka(c[kunci], 0, 0, 9999)
				if c.has("huruf"):
					c["huruf"] = _teks(c["huruf"], "", 4)
				latih[String(jenis)] = c
		out["latih"] = latih
	else:
		out.erase("latih")
	if out.get("bursa") is Dictionary:
		var b: Dictionary = out["bursa"]
		if b.get("pindah") is Dictionary:
			var pindah := {}
			for kunci in b["pindah"]:
				pindah[String(kunci)] = _angka(b["pindah"][kunci], 0, 0, 9999)
			b["pindah"] = pindah
		else:
			b.erase("pindah")
	else:
		out.erase("bursa")
	if out.has("peti") and not out["peti"] is Array:
		out.erase("peti")
	# inventori pemain: yang tidak berbentuk pemain dibuang, sisanya dirapikan seperti pemain tim
	if out.get("inventori") is Array:
		var orang := (out["inventori"] as Array).filter(func(x) -> bool: return x is Dictionary and x.get("mampu") is Dictionary).slice(0, 120)
		for i in orang.size():
			orang[i] = _rapikan_pemain(orang[i], i)
			if not orang[i].has("posisi"):
				orang[i]["posisi"] = 4
			if not orang[i].has("wajah"):
				orang[i]["wajah"] = i
		out["inventori"] = orang
	else:
		out.erase("inventori")
	return out

## Simpanan Jelajah Kampung; isi yang rusak dibuang, bukan menghentikan pemuatan.
func _rapikan_jelajah(d) -> Dictionary:
	if not d is Dictionary:
		return {}
	var o := {}
	if typeof(d.get("kali")) in [TYPE_INT, TYPE_FLOAT]:
		o["kali"] = clampi(int(d["kali"]), 0, 999999)
	if d.get("menang") is Dictionary:
		var m := {}
		for n in d["menang"]:
			if m.size() < 64 and typeof(d["menang"][n]) in [TYPE_INT, TYPE_FLOAT] and int(d["menang"][n]) > 0:
				m[String(n).left(40)] = clampi(int(d["menang"][n]), 0, 999999)
		o["menang"] = m
	return o

func _rapikan_legenda(x) -> Dictionary:
	if not x is Dictionary or (x as Dictionary).is_empty():
		return {}
	var out: Dictionary = preload("res://scripts/legenda.gd").rapikan((x as Dictionary).duplicate(true))
	if not out.get("aku") is Dictionary or _teks(out.get("fase"), "", 16) not in ["liga", "semi", "final", "akhir", "pensiun", "timnas"]:
		return {}
	var aku := _rapikan_pemain(out["aku"], 4)
	aku["posisi"] = _angka(aku.get("posisi"), 4, 1, 4)
	out["aku"] = aku
	out["tingkat"] = _angka(out.get("tingkat"), 1, 1, 5)
	out["klub"] = _angka(out.get("klub"), 0, 0, 7)
	out["musim"] = _angka(out.get("musim"), 0, 0, 999)
	out["percaya"] = _pecahan(out.get("percaya"), 0.0, -999.0, 999.0)
	out["poin"] = _angka(out.get("poin"), 3, 0, 9999)
	out["skors"] = _angka(out.get("skors"), 0, 0, 99)
	for k in ["riwayat", "piala", "kabar"]:
		out[k] = (out[k] as Array).filter(func(y) -> bool: return y is Dictionary).slice(-100) if out.get(k) is Array else []
	var tawaran := []
	if out.get("tawaran") is Array:
		for y in (out["tawaran"] as Array).slice(0, 3):
			if y is Dictionary:
				tawaran.append({"tingkat": _angka(y.get("tingkat"), int(out["tingkat"]), 1, 5), "klub": _angka(y.get("klub"), 0, 0, 7)})
	out["tawaran"] = tawaran
	if out.get("laga") is Array:
		var laga := []
		for l in (out["laga"] as Array).slice(0, 30):
			if l is Dictionary and _angka(l.get("a"), -1, -1, 7) >= 0 and _angka(l.get("b"), -1, -1, 7) >= 0:
				var salin: Dictionary = (l as Dictionary).duplicate(true)
				salin["a"] = _angka(l["a"], 0, 0, 7)
				salin["b"] = _angka(l["b"], 0, 0, 7)
				salin["ronde"] = _angka(l.get("ronde"), 0, 0, 9)
				salin["skor"] = _skor_sah(l.get("skor"))
				salin["pen"] = _skor_sah(l.get("pen"))
				laga.append(salin)
		out["laga"] = laga
	else:
		out["laga"] = []
	# catatan musim ini dan sepanjang karier: kunci hilang atau salah tipe
	# dilengkapi nol, supaya layar dan pencatatan laga tidak pernah error
	for k in ["ini", "karier"]:
		var c: Dictionary = out[k] if out.get(k) is Dictionary else {}
		var bersih := {}
		for kunci in ["laga", "gol", "umpan"]:
			bersih[kunci] = _angka(c.get(kunci), 0, 0, 999999)
		bersih["nilai"] = _pecahan(c.get("nilai"), 0.0, 0.0, 999999.0)
		for kunci in ["terbaik", "tugas", "kuning", "merah"]:
			bersih[kunci] = _angka(c.get(kunci), 0, 0, 999999)
		out[k] = bersih
	var tn: Dictionary = out["timnas"] if out.get("timnas") is Dictionary else {}
	var lawan_tn := []
	if tn.get("lawan") is Array:
		for y in (tn["lawan"] as Array).slice(0, 2):
			lawan_tn.append(_angka(y, 0, 0, 3))
	out["timnas"] = {"main": _angka(tn.get("main"), 0, 0, 9999), "gol": _angka(tn.get("gol"), 0, 0, 9999),
		"lawan": lawan_tn, "hasil": _teks(tn.get("hasil"), "", 16), "kini": _angka(tn.get("kini"), 0, 0, 1)}
	if String(out["fase"]) == "timnas" and lawan_tn.size() < 2:
		out["fase"] = "akhir"      # panggilan timnasnya rusak, musim ditutup saja
	# tugas pelatih: nomor tugas di luar daftar diganti tugas operan yang aman
	var tugas: Dictionary = out["tugas"] if out.get("tugas") is Dictionary else {}
	var ti := _angka(tugas.get("i"), -1, -1, 5)
	if ti < 0:
		out["tugas"] = {"i": 2, "jenis": "oper", "sasaran": 6}
	else:
		out["tugas"] = {"i": ti, "jenis": _teks(tugas.get("jenis"), "oper", 16), "sasaran": _angka(tugas.get("sasaran"), 1, 1, 99)}
	var hs: Dictionary = out["hasil_musim"] if out.get("hasil_musim") is Dictionary else {}
	if hs.is_empty() and String(out["fase"]) not in ["akhir", "pensiun", "timnas"]:
		out["hasil_musim"] = {}
	else:
		out["hasil_musim"] = {"peringkat": _angka(hs.get("peringkat"), 8, 1, 8),
			"piala": (hs["piala"] as Array).filter(func(y) -> bool: return y is String).slice(0, 10) if hs.get("piala") is Array else [],
			"rata": _pecahan(hs.get("rata"), 0.0, 0.0, 10.0), "nilai0": _angka(hs.get("nilai0"), 0, 0, 99),
			"bonus": _angka(hs.get("bonus"), 0, 0, 99999), "juara": _angka(hs.get("juara"), -1, -1, 7)}
	var orang := {}
	if out.get("orang") is Dictionary:
		for kunci in out["orang"]:
			var o = out["orang"][kunci]
			if o is Dictionary:
				orang[String(kunci)] = {"tim": _angka(o.get("tim"), 0, 0, 7), "nama": _teks(o.get("nama"), "Pemain", 24),
					"nomor": _angka(o.get("nomor"), 1, 1, 99), "gol": _angka(o.get("gol"), 0, 0, 9999), "umpan": _angka(o.get("umpan"), 0, 0, 9999)}
	out["orang"] = orang
	# fase gugur tanpa laga gugurnya diturunkan ke fase yang laganya ada;
	# musim berjalan tanpa jadwal sama sekali dimulai ulang, bukan macet
	var ada_semi := (out["laga"] as Array).any(func(l: Dictionary) -> bool: return String(l.get("fase", "")) == "semi")
	var ada_final := (out["laga"] as Array).any(func(l: Dictionary) -> bool: return String(l.get("fase", "")) == "final")
	if String(out["fase"]) == "final" and not ada_final:
		out["fase"] = "semi" if ada_semi else "liga"
	if String(out["fase"]) == "semi" and not ada_semi:
		out["fase"] = "liga"
	if String(out["fase"]) in ["liga", "semi", "final"] and (out["laga"] as Array).is_empty():
		return {}
	return out

## Berkas simpanan yang utuh: JSON berupa kamus berisi tim atau koin, versi
## formatnya tidak lebih baru dari yang dikenal, dan bagian-bagiannya bertipe
## benar. Kamus kosong atau JSON setengah tertulis dianggap rusak.
static func _sah_berkas(path: String) -> bool:
	var d = _baca_json(path)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	var versi = d.get("versi", 0)
	if typeof(versi) not in [TYPE_INT, TYPE_FLOAT] or int(versi) > VERSI_FORMAT:
		return false
	for k in ["tim", "karier", "misi", "rekor", "bintang", "klub", "legenda"]:
		if d.has(k) and typeof(d[k]) != TYPE_DICTIONARY:
			return false
	for k in ["warna_terbuka", "juara", "jurus"]:
		if d.has(k) and typeof(d[k]) != TYPE_ARRAY:
			return false
	return d.has("tim") or d.has("koin")

## Muat simpanan. Berkas utama yang rusak diamankan ke ".rusak" dan cadangan
## baik terakhir dipulihkan dulu oleh simpan_aman.gd, jadi keadaan kosong di
## sini tidak pernah menimpa simpanan yang rusak. false kalau memang tidak
## ada simpanan yang bisa dipakai.
func muat(path := "") -> bool:
	_simpan_jalur = ""      # isi berkas bisa berubah di luar simpan: cache tidak berlaku lagi
	_simpan_teks = ""
	if path == "":
		path = jalur_aktif
	if not SimpanAman.siapkan(path, _sah_berkas):
		return false
	var d = _baca_json(path)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	tim = _rapikan_tim(d.get("tim", {}))
	koin = _angka(d.get("koin"), 0, 0, 999999999)
	karier = _rapikan_karier(d.get("karier", {}))
	misi = _rapikan_misi(d.get("misi", {}))
	rekor = {"tembak": 0, "oper": 0, "penalti": 0}
	if d.get("rekor") is Dictionary:
		for k in rekor:
			rekor[k] = _angka(d["rekor"].get(k), 0, 0, 999999)
	warna_terbuka = []
	if d.get("warna_terbuka") is Array:
		for x in d["warna_terbuka"]:
			var n := _angka(x, -1, -1, 9999)
			if n >= 0 and n < PALETTE.size() and not warna_terbuka.has(n):
				warna_terbuka.append(n)
	tingkat_terbuka = _angka(d.get("tingkat_terbuka"), 1, 1, TINGKAT.size())
	juara = []
	if d.get("juara") is Array:
		for x in d["juara"]:
			var n := _angka(x, 0, 0, 9999)
			if n >= 1 and n <= TINGKAT.size() and not juara.has(n):
				juara.append(n)
	level = _angka(d.get("level"), 1, 1, Jenjang.LEVEL_MAKS)
	xp = _angka(d.get("xp"), 0, 0, Jenjang.butuh(level))
	runtun = _angka(d.get("runtun"), 0, 0, 9999)
	jurus = []
	if d.get("jurus") is Array:
		for j in d["jurus"]:
			if Jenjang.JURUS.has(j) and not jurus.has(j) and jurus.size() < Jenjang.petak(level):
				jurus.append(j)
	klub = _rapikan_klub(d.get("klub", {}))
	legenda = _rapikan_legenda(d.get("legenda", {}))
	jelajah = _rapikan_jelajah(d.get("jelajah", {}))
	if not legenda.is_empty():
		preload("res://scripts/legenda.gd").perbaiki()
	bintang = {}
	# Migrasi bintang: versi 0 dan 1 menyimpan jumlah n (identitasnya sudah
	# hilang), jadi n menjadi n bintang pertama, sama seperti peta lama
	# menyalakannya. Versi 2 menyimpan bitmask apa adanya dan tidak boleh
	# dimigrasi lagi: nilai 2 di sana artinya hanya bintang kedua.
	var versi := _angka(d.get("versi"), 0, 0, VERSI_FORMAT)
	if d.get("bintang") is Dictionary:
		for k in d["bintang"]:
			if not String(k).is_valid_int() or int(k) < 0 or int(k) >= Jenjang.BABAK.size():
				continue
			var nilai = d["bintang"][k]
			if typeof(nilai) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(nilai)):
				continue
			var mask: int = (int(nilai) & 0b111) if versi >= 2 else (1 << clampi(int(nilai), 0, 3)) - 1
			if mask != 0:
				bintang[String(k)] = mask
	awal_selesai = _benar(d.get("awal"), false)
	if not awal_selesai and _pemain_lama(d):
		awal_selesai = true      # tim dan pemain lama sudah ada: jangan diarahkan ulang
	revisi += 1
	return true

## Save lama dari sebelum onboarding ada: ada karier pemain, kemajuan
## nyata, atau nama tim yang sudah diganti dari bawaan. Save baru yang
## baru dibuatkan tim bawaan tidak dihitung pemain lama.
func _pemain_lama(d: Dictionary) -> bool:
	if not legenda.is_empty():
		return true
	if koin > 0 or level > 1 or xp > 0 or not juara.is_empty() or not bintang.is_empty():
		return true
	if String(tim.get("nama", "")) not in ["", "Kampung Merah"]:
		return true
	var k: Dictionary = karier
	if int(k.get("tingkat", 1)) > 1 or String(k.get("fase", "grup")) != "grup":
		return true
	if k.get("laga") is Array:
		for l in k["laga"]:
			if l is Dictionary and l.get("skor") != null:
				return true
	return false

## Dandanan bawaan tim kamu, urut peran: Joko kiper, Cecep bek, Budi gelandang, Ujang sayap, Asep penyerang.
const TAMPIL_KAMU := [
	{"kaki": 1, "rambut": 1, "lutut": 1},
	{"kaki": 1, "badan": 1, "bandana": 1, "lutut": 1},
	{"kaki": 1, "rambut": 3},
	{"kaki": 0, "badan": 2, "rambut": 4},
	{"kaki": 0, "rambut": 1, "gelang": 1}]

func tampil_tim(t: Dictionary) -> Array:
	var out := []
	var kamu: bool = t.get("id", "") == "kamu"
	var tingkat := String(t.get("id", "ai5")).trim_prefix("ai").left(1).to_int()
	var daftar: Array = t.get("pemain", [])
	for r in daftar.size():
		var d := {}
		if daftar[r].has("bawaan"):      # sudah pernah dipakai: dandanan ikut orangnya, bukan tempatnya
			d = daftar[r]["bawaan"].duplicate()
		elif kamu and r < 5:
			d = TAMPIL_KAMU[r].duplicate()
		else:
			# semua bersepatu; tim kampung lebih sering berkaus kaki pendek
			var a := absi(hash("%s-%d" % [t.get("nama", "") if not kamu else "kamu", r]))
			d = {"kaki": (1 if a % 8 in [1, 3, 5] else 0) if tingkat <= 2 else (1 if a % 5 == 0 else 0),
				"badan": [0, 0, 1, 0, 2, 0][(a / 8) % 6], "lutut": int((a / 48) % 5 == 0), "gelang": int((a / 240) % 3 == 0), "bandana": int((a / 720) % 7 == 0)}
		if int(d.get("kaki", 0)) > 1:      # simpanan lama: dulu sebagian pemain bawaannya nyeker
			d["kaki"] = 0
		daftar[r]["bawaan"] = d.duplicate()
		for k in daftar[r].get("tampil", {}):
			d[k] = int(daftar[r]["tampil"][k])
		if r == 0:
			d["sarung"] = 1
			d["gelang"] = 0
			if int(d.get("kaki", 0)) > 1:
				d["kaki"] = 1
		out.append(d)
	return out

## Tambahkan hasil satu laga ke catatan karier tiap pemain yang sempat main. rapor: nilai_tim() timmu, terbaik: nomor skuad pemain terbaik atau -1.
func catat_rapor(rapor: Array, terbaik := -1) -> void:
	for x in rapor:
		for p in tim["pemain"]:
			if int(p.get("nomor", -1)) != int(x["nomor"]) or String(p.get("nama", "")) != String(x["nama"]):
				continue
			var r: Dictionary = p.get("rapor", {})
			r["laga"] = int(r.get("laga", 0)) + 1
			r["gol"] = int(r.get("gol", 0)) + int(x["gol"])
			r["umpan"] = int(r.get("umpan", 0)) + int(x["umpan"])
			r["nilai"] = float(r.get("nilai", 0.0)) + float(x["nilai"])
			r["terbaik"] = int(r.get("terbaik", 0)) + int(terbaik == int(x["i"]))
			p["rapor"] = r
			if preload("res://scripts/bursa.gd").tumbuh(p, float(x["nilai"])):
				p["naik"] = int(p.get("naik", 0)) + 1
			break

## Tim yang sama memakai seragam kandang (0) atau tandang (1). Tim yang belum punya seragam tandang dibuatkan: putih, atau gelap kalau kandangnya sudah terang.
func berseragam(t: Dictionary, kit: int) -> Dictionary:
	if kit == 0:
		return t
	var o := t.duplicate()      # daftar pemainnya tetap yang sama
	var td = t.get("tandang")
	if td is Dictionary:
		o.merge(td, true)
	else:
		var asal := warna(t.get("jersey", "c8102e"))
		var terang := asal.get_luminance() > 0.45
		o["jersey"] = "1b2333" if terang else "f4f4f4"
		o["kaos"] = o["jersey"]
		o["celana"] = String(t.get("jersey", "c8102e"))
	return o

## Data tim untuk pertandingan (warna sebagai Color, daftar pemain).
func tim_laga(t: Dictionary) -> Dictionary:
	Skuad.lengkap(t)
	return {"id": String(t.get("id", "")), "wajah": t["pemain"].map(func(p: Dictionary) -> int: return int(p["wajah"])), "nama": String(t.get("nama", "Tim")), "kode": String(t.get("kode", "TIM")),
		"jersey": warna(t.get("jersey", "c8102e")), "celana": warna(t.get("celana", "f4f4f4")),
		"kaos": warna(t.get("kaos", t.get("jersey", "c8102e"))), "gk": warna(t.get("kiper", "1fa34a")),
		"logo_bentuk": int(t.get("logo_bentuk", 0)), "logo_isi": int(t.get("logo_isi", 0)), "aksen": warna(t.get("aksen", t.get("logo_warna", "f2b705"))),
		"hias": t.get("hias", {}), "gk_motif": int(t.get("kiper_motif", 0)), "gk_celana": warna(t["kiper_celana"]) if t.has("kiper_celana") else warna(t.get("kiper", "1fa34a")).darkened(0.35), "gk_kaos": warna(t.get("kiper_kaos", t.get("kiper", "1fa34a"))), "logo_warna": warna(t.get("logo_warna", "f2b705")),
		"motif": int(t.get("motif", 0)), "tampil": tampil_tim(t), "gocekan": preload("res://scripts/gaya.gd").sah(t.get("gocekan")), "gaya": String(t.get("gaya", "")), "latih": t.get("latih", {}), "jurus": jurus.duplicate() if t.get("id", "") == "kamu" else [], "benih": int(t.get("benih", 0)),
		"pemain": t.get("pemain", []), "taktik": preload("res://scripts/taktik.gd").untuk(t), "kekuatan": mutu_teman(t) if t.get("id", "") == "kamu" else float(t.get("kekuatan", 0.5))}

## Temanmu di lapangan makin pintar kalau timnya rajin dilatih.
func mutu_teman(t: Dictionary) -> float:
	var n := 0
	for k in t.get("latih", {}):
		n += int(t["latih"][k])
	return clampf(0.55 + 0.018 * n + (Skuad.rata(t) - 62) / 90.0, 0.3, 0.97)
