extends Node
## Meja komentar, dua orang: Gilang meneriakkan momen besar, rekannya menyebut nama, skor, waktu, dan memberi saran.
## Mereka tidak pernah bicara bersamaan. Satu ucapan bisa terdiri dari beberapa rekaman yang disambung, juga dari
## dua orang yang saling menyahut. Yang lebih penting memotong; yang bisa menunggu masuk antrean sampai batas waktunya.
## Kapan dan apa yang diucapkan rekan dipilih scripts/pengamat.gd. Rekaman Gilang: assets/komentar (ElevenLabs),
## rekan: assets/komentar/rekan (tools/komentar). Lihat CREDITS.md.

## Kalimat Gilang. jenis: [berapa kalimat, penting, jarak ke komentar sebelumnya, peluang bicara]
const DAFTAR := {
	"gol": [4, 5, 0.0, 1.0], "gol_geledek": [2, 5, 0.0, 1.0], "gol_salto": [2, 5, 0.0, 1.0], "gol_jauh": [1, 5, 0.0, 1.0], "gol_umpan": [1, 5, 0.0, 1.0],
	"kebobolan": [3, 5, 0.0, 1.0], "menang": [2, 6, 0.0, 1.0], "kalah": [1, 6, 0.0, 1.0], "seri": [1, 6, 0.0, 1.0], "adu": [1, 6, 0.0, 1.0],
	"mulai": [2, 4, 0.0, 1.0], "babak2": [1, 4, 0.0, 1.0], "penalti": [2, 4, 0.0, 1.0], "langgar": [2, 3, 1.0, 0.8],
	"tepis": [4, 3, 0.0, 0.9], "tiang": [2, 3, 0.0, 1.0], "tipis": [1, 3, 0.0, 0.9], "tinggi": [1, 3, 0.0, 0.9], "melebar": [1, 3, 0.0, 0.8],
	"kecele": [4, 2, 5.0, 0.4],
	"setuju": [2, 1, 0.0, 1.0], "gila": [1, 2, 0.0, 1.0], "tanya": [1, 1, 0.0, 1.0], "lihat": [1, 1, 0.0, 1.0], "ayo_tembak": [1, 2, 0.6, 1.0], "awas": [1, 2, 0.3, 1.0],
}
const SAMBUNG := 0.05          # ekor rekaman yang boleh tertimpa kata berikutnya dari orang yang sama
const GANTIAN := 0.12          # jeda sebelum orang yang lain menyahut
const PALING_BANYAK := 4       # ucapan dalam antrean

var _antre: Array[Dictionary] = []      # {"klip", "penting", "mulai", "batas", "no"}
var _kini := {}                # yang sedang diucapkan
var _ke := 0
var _sisa := 0.0               # detik sampai rekaman yang sedang diputar selesai
var _jam := 0.0
var _no := 0
var _diam := 99.0              # detik sejak ucapan terakhir selesai
var _terakhir := {}            # kunci -> nomor kalimat yang baru dipakai
var _ada := {}                 # klip -> AudioStream atau null
var _banyak := {}              # kunci -> berapa kalimat
var _orang: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()
var riwayat := []              # klip yang sudah diucapkan, untuk tests/komentar.gd

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # sudah menyapa selagi tim berjalan di lorong
	_rng.randomize()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = 2.0
		add_child(p)
		_orang.append(p)

func _exit_tree() -> void:
	Suara.bicara = 0.0

static func jalan(klip: String) -> String:
	return "res://assets/komentar/%s.ogg" % klip

func rekaman(klip: String) -> AudioStream:
	if not _ada.has(klip):
		_ada[klip] = load(jalan(klip)) if ResourceLoader.exists(jalan(klip)) else null
	return _ada[klip]

## Satu kalimat dari kunci ini, bukan yang baru saja dipakai. "" kalau tidak ada rekamannya.
func pilih(kunci: String) -> String:
	if not _banyak.has(kunci):
		var n := 0
		while ResourceLoader.exists(jalan("%s_%d" % [kunci, n + 1])):
			n += 1
		_banyak[kunci] = n
	var n: int = _banyak[kunci]
	if n == 0:
		return ""
	var i := _rng.randi_range(1, n)
	if n > 1 and i == _terakhir.get(kunci, 0):
		i = i % n + 1
	_terakhir[kunci] = i
	return "%s_%d" % [kunci, i]

func bicara() -> bool:
	return not _kini.is_empty()

## Detik sejak kalimat terakhir; 0 kalau sedang bicara atau sebentar lagi bicara.
func diam() -> float:
	return 0.0 if bicara() or not _antre.is_empty() else _diam

func penting() -> int:
	return int(_kini.get("penting", -1))

func bungkam() -> void:
	_antre.clear()
	_henti()
	_diam = 99.0

func _henti() -> void:
	_kini = {}
	for p in _orang:
		p.stop()

# ------------------------------------------------------------------ Gilang
## Gol dilihat dari pihak pemain HP ini: gol sendiri dirayakan, gol lawan disesali.
func gol(untuk_kita: bool, cara: String) -> void:
	if not untuk_kita:
		kata("kebobolan", 0.5)
		return
	var khusus: String = {"tendangan geledek": "gol_geledek", "tendangan salto": "gol_salto", "tembakan jauh": "gol_jauh", "umpan matang": "gol_umpan", "satu-dua": "gol_umpan", "umpan terobosan": "gol_umpan"}.get(cara, "gol")
	# yang kalimatnya cuma satu diselingi kalimat gol biasa
	kata("gol" if DAFTAR[khusus][0] == 1 and _rng.randf() < 0.5 else khusus, 0.15)

## nomor: paksa kalimat tertentu, 0 berarti acak.
func kata(jenis: String, tunda := 0.0, nomor := 0) -> bool:
	var d: Array = DAFTAR.get(jenis, [])
	if d.is_empty() or not bicara() and _diam < d[2] or _rng.randf() > d[3]:
		return false
	return ucapkan([pilih(jenis) if nomor == 0 else "%s_%d" % [jenis, nomor]], d[1], tunda)

# ------------------------------------------------------------------ meja bersama
## klip: rekaman yang disambung. umur: berapa detik boleh menunggu giliran; 0 berarti sekarang atau tidak sama sekali.
func ucapkan(klip: Array, berat: int, tunda := 0.0, umur := 0.0) -> bool:
	if not Settings.suara or not Settings.komentar:
		return false
	klip = klip.filter(func(x) -> bool: return x != "" and rekaman(x) != null)
	if klip.is_empty():
		return false
	if umur <= 0.0 and (penting() >= berat or _antre.any(func(x) -> bool: return x["penting"] >= berat)):
		return false
	if berat >= 3:      # keadaannya sudah berganti: obrolan yang menunggu tidak cocok lagi
		_antre = _antre.filter(func(x) -> bool: return x["penting"] >= 3)
	_no += 1
	_antre.append({"klip": klip, "penting": berat, "mulai": _jam + tunda, "batas": _jam + tunda + umur + 0.35, "no": _no})
	_antre.sort_custom(func(a, b) -> bool: return a["no"] < b["no"] if a["penting"] == b["penting"] else a["penting"] > b["penting"])
	if _antre.size() > PALING_BANYAK:
		_antre.resize(PALING_BANYAK)
	return true

func _process(dt: float) -> void:
	var henti := get_tree().paused
	for p in _orang:
		p.stream_paused = henti
	if henti:
		return
	dt /= maxf(0.05, Engine.time_scale)      # gerak lambat sesudah gol tidak menunda suara
	_jam += dt
	_sisa -= dt
	if _kini.is_empty():
		_diam += dt
	elif _sisa <= 0.0:
		_lanjut()
	_antre = _antre.filter(func(x) -> bool: return x["batas"] > _jam)
	for x in _antre:
		if x["mulai"] > _jam:
			continue
		# kata yang hampir selesai dibiarkan selesai
		if _kini.is_empty() or x["penting"] > penting() and not (_sisa < 0.3 and _ke + 1 >= _kini["klip"].size()):
			_antre.erase(x)
			_mulai(x)
		break
	Suara.bicara = 0.0 if _kini.is_empty() else (1.0 if penting() >= 3 else 0.5)

func _mulai(x: Dictionary) -> void:
	_henti()
	_kini = x
	_ke = -1
	_diam = 0.0
	riwayat.append_array(x["klip"])
	_lanjut()

func _lanjut() -> void:
	_ke += 1
	if _ke >= _kini["klip"].size():
		_kini = {}
		_diam = 0.0
		return
	var k: String = _kini["klip"][_ke]
	var s := rekaman(k)
	var siapa := int(k.begins_with("rekan/"))
	_sisa = s.get_length() - SAMBUNG
	if _ke + 1 < _kini["klip"].size() and int(String(_kini["klip"][_ke + 1]).begins_with("rekan/")) != siapa:
		_sisa += GANTIAN
	_orang[1 - siapa].stop()
	_orang[siapa].stream = s
	_orang[siapa].play()
