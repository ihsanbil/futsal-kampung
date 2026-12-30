extends RefCounted
## Jenjang permainan: level tim, jurus yang dipasang, dan mode Tantangan. Hanya angka dan aturan;
## simpanannya di Data, layarnya di main.gd, pengaruhnya di match.gd.

const LEVEL_MAKS := 40

const GELAR := [[1, "Anak gang"], [4, "Bintang RT"], [8, "Jagoan kampung"], [12, "Idola kelurahan"], [17, "Andalan kecamatan"],
	[22, "Kebanggaan kota"], [28, "Bintang nasional"], [35, "Legenda futsal"]]

## Jurus: terbuka di level tertentu, tapi hanya sedikit yang boleh dipasang sekaligus.
const JURUS := {
	"kilat": {"nama": "Napas kuda", "arti": "Lari kencang lebih tahan lama", "level": 2, "ikon": "lari"},
	"warga": {"nama": "Didukung warga", "arti": "Meter geledek terisi lebih cepat", "level": 3, "ikon": "bola"},
	"laser": {"nama": "Umpan laser", "arti": "Operan lebih deras, susah dipotong", "level": 5, "ikon": "oper"},
	"lem": {"nama": "Sepatu lem", "arti": "Bola lebih susah direbut darimu", "level": 7, "ikon": "sepatu"},
	"palu": {"nama": "Kaki palu", "arti": "Tembakan lebih kencang", "level": 9, "ikon": "latihan"},
	"sarung": {"nama": "Sarung sakti", "arti": "Kiper lebih sigap menepis", "level": 12, "ikon": "latihan"},
	"maut": {"nama": "Gocekan maut", "arti": "Lawan yang kecele lebih lama bengong", "level": 15, "ikon": "gocek"},
	"baja": {"nama": "Kaki panjang", "arti": "Jangkauan merebut bola lebih jauh", "level": 18, "ikon": "sapu"},
	"bangkit": {"nama": "Pantang pulang", "arti": "Seluruh tim lebih cepat saat tertinggal", "level": 22, "ikon": "terobos"},
}
const PETAK := [2, 10, 20]      # level terbukanya petak jurus ke-1, 2, 3

## Babak tantangan: nama, lawan [tingkat, urutan], kekuatan, gaya, detik, skor awal, lalu tiga syarat bintang.
## Tiap bintang berdiri sendiri: syarat mana pun yang tercapai langsung dapat bintangnya.
const BABAK := [
	{"nama": "Pemanasan", "lawan": [1, 0], "kuat": 0.02, "gaya": "oper", "detik": 100, "skor": [0, 0], "syarat": [["gol", 1], ["menang", 1], ["gol", 3]]},
	{"nama": "Oper dulu, bos", "lawan": [1, 1], "kuat": 0.04, "gaya": "rapat", "detik": 110, "skor": [0, 0], "syarat": [["oper", 14], ["menang", 1], ["oper", 26]]},
	{"nama": "Rebut!", "lawan": [1, 2], "kuat": 0.06, "gaya": "oper", "detik": 120, "skor": [0, 0], "syarat": [["rebut", 5], ["menang", 1], ["rebut", 9]]},
	{"nama": "Bikin kecele", "lawan": [1, 3], "kuat": 0.08, "gaya": "keras", "detik": 120, "skor": [0, 0], "syarat": [["kecele", 2], ["menang", 1], ["kecele", 5]]},
	{"nama": "Jagoan RT", "lawan": [1, 7], "kuat": 0.22, "gaya": "jauh", "detik": 150, "skor": [0, 0], "jago": true, "syarat": [["menang", 1], ["selisih", 2], ["nirbobol", 1]]},
	{"nama": "Tertinggal satu", "lawan": [2, 0], "kuat": 0.14, "gaya": "rapat", "detik": 110, "skor": [0, 1], "syarat": [["tak_kalah", 1], ["menang", 1], ["selisih", 2]]},
	{"nama": "Jaga gawang", "lawan": [2, 1], "kuat": 0.18, "gaya": "jauh", "detik": 90, "skor": [1, 0], "syarat": [["menang", 1], ["nirbobol", 1], ["rebut", 6]]},
	{"nama": "Meriam kampung", "lawan": [2, 2], "kuat": 0.18, "gaya": "rapat", "detik": 130, "skor": [0, 0], "syarat": [["gol_jauh", 1], ["menang", 1], ["gol_jauh", 2]]},
	{"nama": "Satu menit saja", "lawan": [2, 3], "kuat": 0.2, "gaya": "oper", "detik": 60, "skor": [0, 0], "syarat": [["gol", 1], ["menang", 1], ["selisih", 2]]},
	{"nama": "Jagoan kelurahan", "lawan": [2, 7], "kuat": 0.36, "gaya": "keras", "detik": 160, "skor": [0, 0], "jago": true, "syarat": [["menang", 1], ["selisih", 2], ["kecele", 6]]},
	{"nama": "Lantai kayu", "lawan": [3, 0], "kuat": 0.28, "gaya": "oper", "detik": 120, "skor": [0, 0], "syarat": [["menang", 1], ["oper", 24], ["selisih", 2]]},
	{"nama": "Ditinggal dua", "lawan": [3, 1], "kuat": 0.26, "gaya": "rapat", "detik": 150, "skor": [0, 2], "syarat": [["gol", 2], ["tak_kalah", 1], ["menang", 1]]},
	{"nama": "Penggocek", "lawan": [3, 2], "kuat": 0.32, "gaya": "keras", "detik": 130, "skor": [0, 0], "syarat": [["kecele", 6], ["menang", 1], ["kecele", 11]]},
	{"nama": "Tembok hidup", "lawan": [3, 3], "kuat": 0.36, "gaya": "jauh", "detik": 100, "skor": [1, 0], "syarat": [["menang", 1], ["nirbobol", 1], ["selisih", 3]]},
	{"nama": "Jagoan kecamatan", "lawan": [3, 7], "kuat": 0.52, "gaya": "oper", "detik": 170, "skor": [0, 0], "jago": true, "syarat": [["menang", 1], ["rebut", 10], ["selisih", 2]]},
	{"nama": "Hujan gol", "lawan": [4, 0], "kuat": 0.38, "gaya": "jauh", "detik": 160, "skor": [0, 0], "syarat": [["gol", 3], ["menang", 1], ["gol", 5]]},
	{"nama": "Geledek!", "lawan": [4, 1], "kuat": 0.42, "gaya": "oper", "detik": 170, "skor": [0, 0], "syarat": [["menang", 1], ["geledek", 1], ["selisih", 2]]},
	{"nama": "Menit terakhir", "lawan": [4, 2], "kuat": 0.44, "gaya": "rapat", "detik": 60, "skor": [1, 2], "syarat": [["gol", 1], ["tak_kalah", 1], ["menang", 1]]},
	{"nama": "Kunci pertahanan", "lawan": [4, 3], "kuat": 0.48, "gaya": "keras", "detik": 140, "skor": [0, 0], "syarat": [["rebut", 9], ["menang", 1], ["nirbobol", 1]]},
	{"nama": "Jagoan kota", "lawan": [4, 7], "kuat": 0.66, "gaya": "jauh", "detik": 180, "skor": [0, 0], "jago": true, "syarat": [["menang", 1], ["gol_jauh", 1], ["selisih", 2]]},
	{"nama": "Lampu arena", "lawan": [5, 0], "kuat": 0.54, "gaya": "oper", "detik": 130, "skor": [0, 0], "syarat": [["menang", 1], ["oper", 26], ["nirbobol", 1]]},
	{"nama": "Terjepit", "lawan": [5, 1], "kuat": 0.54, "gaya": "keras", "detik": 120, "skor": [0, 1], "syarat": [["tak_kalah", 1], ["menang", 1], ["kecele", 8]]},
	{"nama": "Penembak jitu", "lawan": [5, 2], "kuat": 0.58, "gaya": "rapat", "detik": 160, "skor": [0, 0], "syarat": [["gol_jauh", 1], ["menang", 1], ["gol_jauh", 2]]},
	{"nama": "Selisih tipis", "lawan": [5, 3], "kuat": 0.64, "gaya": "jauh", "detik": 90, "skor": [2, 1], "syarat": [["menang", 1], ["rebut", 7], ["selisih", 3]]},
	{"nama": "Jagoan provinsi", "lawan": [5, 5], "kuat": 0.8, "gaya": "keras", "detik": 180, "skor": [0, 0], "jago": true, "syarat": [["menang", 1], ["kecele", 12], ["selisih", 2]]},
	{"nama": "Ngejar tiga", "lawan": [5, 4], "kuat": 0.6, "gaya": "rapat", "detik": 200, "skor": [0, 3], "syarat": [["gol", 3], ["tak_kalah", 1], ["menang", 1]]},
	{"nama": "Tanpa cela", "lawan": [5, 1], "kuat": 0.72, "gaya": "oper", "detik": 150, "skor": [0, 0], "syarat": [["menang", 1], ["nirbobol", 1], ["selisih", 3]]},
	{"nama": "Panggung geledek", "lawan": [5, 2], "kuat": 0.78, "gaya": "jauh", "detik": 180, "skor": [0, 0], "syarat": [["geledek", 1], ["menang", 1], ["gol", 4]]},
	{"nama": "Empat puluh lima detik", "lawan": [5, 6], "kuat": 0.8, "gaya": "keras", "detik": 45, "skor": [1, 1], "syarat": [["menang", 1], ["selisih", 2], ["nirbobol", 1]]},
	{"nama": "Raja futsal", "lawan": [5, 7], "kuat": 1.0, "gaya": "oper", "detik": 200, "skor": [0, 0], "jago": true, "syarat": [["menang", 1], ["selisih", 2], ["selisih", 3]]},
]

# ------------------------------------------------------------------ level
## XP yang dibutuhkan untuk naik dari level ini.
static func butuh(level: int) -> int:
	return 120 + 45 * (level - 1)

static func petak(level: int) -> int:
	return PETAK.filter(func(x: int) -> bool: return level >= x).size()

static func hadiah_level(level: int) -> int:
	return 40 + 10 * level

## Yang terbuka persis di level ini, untuk papan hasil.
static func buka_di(level: int) -> Array:
	var out := []
	for x in GELAR:
		if x[0] == level and level > 1:
			out.append("Gelar baru: %s" % x[1])
	for j in JURUS:
		if JURUS[j]["level"] == level:
			out.append("Jurus terbuka: %s" % JURUS[j]["nama"])
	if level in PETAK:
		out.append("Petak jurus bertambah")
	return out

## XP satu laga: main bagus dihargai walau kalah, lawan kuat dan menang beruntun memberi lebih.
static func xp_laga(menang: bool, skor: Array, st: Dictionary, kuat_lawan: float, runtun: int) -> int:
	var x := 30.0 + 14.0 * mini(int(st.get("gol", 0)), 6) + 1.5 * mini(int(st.get("oper", 0)), 20) + 4.0 * mini(int(st.get("rebut", 0)), 8) + 8.0 * mini(int(st.get("kecele", 0)), 6)
	if menang:
		x += 55.0 + (15.0 if skor[1] == 0 else 0.0)
	return roundi(x * (0.85 + 0.6 * kuat_lawan) * (1.0 + 0.1 * mini(runtun, 5)))

# ------------------------------------------------------------------ tantangan
## Isi tantangan yang sedang dimainkan: dari daftar di atas, atau dibawa sendiri (Perjalanan di Jelajah Kampung).
static func isi_babak(cfg: Dictionary) -> Dictionary:
	return cfg["babak_isi"] if cfg.has("babak_isi") else BABAK[cfg["babak"]]

static func lapangan(i: int) -> String:
	return ["gang", "gor", "arena"][clampi(i / 10, 0, 2)]

static func teks(s: Array) -> String:
	var n: int = s[1]
	match String(s[0]):
		"menang": return "Menangkan laga"
		"tak_kalah": return "Jangan sampai kalah"
		"nirbobol": return "Tidak kebobolan"
		"selisih": return "Menang selisih %d gol" % n
		"gol": return "Cetak %d gol" % n
		"gol_jauh": return "Cetak %d gol dari jauh" % n
		"oper": return "Selesaikan %d operan" % n
		"rebut": return "Rebut bola %d kali" % n
		"kecele": return "Bikin %d lawan kecele" % n
		"geledek": return "Cetak gol geledek"
	return ""

## Sudah sejauh mana satu syarat: [nilai sekarang, sasaran]. awal = skor saat laga dimulai.
static func maju(s: Array, skor: Array, st: Dictionary, awal: Array) -> Array:
	var d: int = skor[0] - skor[1]
	match String(s[0]):
		"menang": return [1 if d > 0 else 0, 1]
		"tak_kalah": return [1 if d >= 0 else 0, 1]
		"nirbobol": return [1 if skor[1] <= awal[1] else 0, 1]
		"selisih": return [clampi(d, 0, s[1]), s[1]]
	return [mini(int(st.get(s[0], 0)), s[1]), s[1]]

## Tiga bintang: [bool, bool, bool]. Tidak harus berurutan: menang tanpa memenuhi syarat
## pertama tetap dapat bintang menangnya, jangan sampai pemain pulang dengan nol bintang.
static func nilai(i: int, skor: Array, st: Dictionary) -> Array:
	var b: Dictionary = BABAK[i]
	var out := []
	for s in b["syarat"]:
		var m := maju(s, skor, st, b["skor"])
		out.append(m[0] >= m[1])
	return out

static func hadiah_bintang(i: int) -> int:
	return (30 + 5 * i) * (2 if BABAK[i].get("jago", false) else 1)
