extends RefCounted
## Perjalanan: satu jalan dari gang sampai nasional yang merangkai latihan, tantangan, dan piala.
## Tidak menyimpan kemajuan sendiri: selesai atau belum dibaca dari bintang, nilai latihan, dan lemari piala.

const Jenjang = preload("res://scripts/jenjang.gd")
const Latihan = preload("res://scripts/latihan.gd")

## Nama wilayah, latihan di tengahnya, dan nilai yang diminta.
const WILAYAH := [["Gang", "giring", "C"], ["Kelurahan", "rondo", "B"], ["Kecamatan", "tembak", "B"], ["Kota", "bebas", "B"], ["Nasional", "penalti", "A"], ["Legenda", "gocek", "A"]]
const PETI := [200, 350, 550, 800, 1200, 2000]

## Perhentian di satu wilayah, urut: {jenis: latihan|babak|piala, isi, nama}.
static func perhentian(w: int) -> Array:
	var out := []
	if w == 0:
		out.append({"jenis": "latihan", "isi": "tutorial", "nama": "Belajar main"})
	for k in 5:
		if k == 2:
			var l: String = WILAYAH[w][1]
			out.append({"jenis": "latihan", "isi": l, "nama": Latihan.JENIS[l]["nama"]})
		out.append({"jenis": "babak", "isi": w * 5 + k, "nama": Jenjang.BABAK[w * 5 + k]["nama"]})
	if w < 5:
		out.append({"jenis": "piala", "isi": w + 1, "nama": Data.TINGKAT[w]["nama"]})
	return out

static func selesai(w: int, p: Dictionary) -> bool:
	match String(p["jenis"]):
		"babak":
			return Data.bintang_babak(p["isi"]) > 0
		"piala":
			return Data.juara.has(p["isi"]) or int(Data.klub.get("piala", {}).get(str(p["isi"]), 0)) > 0
	var c: Dictionary = (Data.klub.get("latih", {}) as Dictionary).get(p["isi"], {})
	if p["isi"] == "tutorial":      # yang sudah pernah main tidak disuruh belajar lagi
		return int(c.get("main", 0)) > 0 or Data.bintang_babak(0) > 0 or Data.level > 2
	return Latihan.HURUF.find(String(c.get("huruf", "-"))) >= Latihan.HURUF.find(WILAYAH[w][2])

static func terbuka(w: int, p: Dictionary) -> bool:
	match String(p["jenis"]):
		"babak":
			return Data.babak_terbuka(p["isi"])
		"piala":
			return p["isi"] <= Data.tingkat_terbuka
	return wilayah_terbuka(w)

static func wilayah_terbuka(w: int) -> bool:
	return w == 0 or Data.babak_terbuka(w * 5)

static func maju(w: int) -> Array:
	var s := perhentian(w)
	return [s.filter(func(p: Dictionary) -> bool: return selesai(w, p)).size(), s.size()]

static func persen() -> float:
	var a := 0
	var b := 0
	for w in WILAYAH.size():
		var m := maju(w)
		a += m[0]
		b += m[1]
	return float(a) / b

## Perhentian berikutnya: [wilayah, urutan], atau [] kalau semuanya tamat.
static func berikut() -> Array:
	for w in WILAYAH.size():
		var s := perhentian(w)
		for i in s.size():
			if not selesai(w, s[i]):
				return [w, i]
	return []

static func nama_berikut() -> String:
	var b := berikut()
	return "Tamat! Semua sudah ditaklukkan" if b.is_empty() else String(perhentian(b[0])[b[1]]["nama"])

# ------------------------------------------------------------------ peti
static func peti_diambil(w: int) -> bool:
	return (Data.klub.get("peti", []) as Array).any(func(x) -> bool: return int(x) == w)

static func peti_siap(w: int) -> bool:
	var m := maju(w)
	return m[0] == m[1] and not peti_diambil(w)

static func ambil_peti(w: int) -> int:
	if not peti_siap(w):
		return 0
	if not Data.klub.has("peti"):
		Data.klub["peti"] = []
	Data.klub["peti"].append(w)
	Data.koin += PETI[w]
	Data.simpan()
	return PETI[w]
