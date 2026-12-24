extends RefCounted
## Nilai tiap pemain dalam satu laga, 3 sampai 10. Semua mulai dari 6, lalu naik turun oleh yang mereka lakukan.

const BOBOT := {"gol": 1.0, "umpan_gol": 0.7, "ke_gawang": 0.15, "tepis": 0.4, "sambar": 0.3, "rebut": 0.2, "blok": 0.2, "kecele": 0.15,
	"oper": 0.04, "direbut": -0.08, "langgar": -0.3, "kuning": -0.4, "merah": -1.5, "bobol_kiper": -0.3, "bobol": -0.1, "menang": 0.4, "kalah": -0.2}
const BATAS := {"oper": 1.0, "rebut": 1.4, "kecele": 0.9, "direbut": -0.6, "tepis": 2.4}      # sumbangan terbanyak tiap jenis

var _angka := {}               # "tim/urutan di skuad" -> {jenis: berapa kali}

static func _k(p) -> String:
	return "%d/%d" % [p.team, p.no_skuad]

func ada(t: int, i: int) -> bool:
	return _angka.has("%d/%d" % [t, i])

## [nilai, gol, umpan gol] pemain ke-i di skuad tim t.
func isi(t: int, i: int) -> Array:
	var k := "%d/%d" % [t, i]
	var d: Dictionary = _angka.get(k, {})
	return [_nilai(k), int(d.get("gol", 0)), int(d.get("umpan_gol", 0))]

func catat(p, jenis: String) -> void:
	if p == null:
		return
	var k := _k(p)
	if not _angka.has(k):
		_angka[k] = {}
	_angka[k][jenis] = int(_angka[k].get(jenis, 0)) + 1

func berapa(p, jenis: String) -> int:
	return int((_angka.get(_k(p), {}) as Dictionary).get(jenis, 0))

func nilai(p) -> float:
	return _nilai(_k(p))

func _nilai(k: String) -> float:
	var n := 6.0
	var d: Dictionary = _angka.get(k, {})
	for j in d:
		var x: float = BOBOT[j] * d[j]
		if BATAS.has(j):
			x = minf(x, BATAS[j]) if BATAS[j] > 0.0 else maxf(x, BATAS[j])
		n += x
	return snappedf(clampf(n, 3.0, 10.0), 0.1)

## Untuk papan akhir: [[nilai, gol, umpan gol] tiap pemain, nomor pemain terbaik].
func hasil(pemain: Array, juara: int) -> Array:
	var semua := []
	var terbaik := 0
	for i in pemain.size():
		var p = pemain[i]
		if juara >= 0:
			catat(p, "menang" if p.team == juara else "kalah")
		semua.append([nilai(p), berapa(p, "gol"), berapa(p, "umpan_gol")])
		# nilai sama: yang mencetak gol lebih banyak, lalu yang timnya menang
		var a: Array = [semua[i][0], semua[i][1], int(p.team == juara)]
		var b: Array = [semua[terbaik][0], semua[terbaik][1], int(pemain[terbaik].team == juara)]
		if a > b:
			terbaik = i
	return [semua, terbaik]
