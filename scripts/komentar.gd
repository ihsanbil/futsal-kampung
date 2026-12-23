extends AudioStreamPlayer
## Komentator laga. Satu suara, satu kalimat pada satu waktu: yang lebih penting memotong yang kurang penting,
## dan kalimat yang baru dipakai tidak diulang. Rekamannya di assets/komentar
## dibuat dengan ElevenLabs, lihat CREDITS.md.

## jenis: [berapa kalimat, penting, jarak ke komentar sebelumnya, peluang bicara]
const DAFTAR := {
	"gol": [4, 5, 0.0, 1.0], "gol_geledek": [2, 5, 0.0, 1.0], "gol_salto": [2, 5, 0.0, 1.0], "gol_jauh": [1, 5, 0.0, 1.0], "gol_umpan": [1, 5, 0.0, 1.0],
	"kebobolan": [3, 5, 0.0, 1.0], "menang": [2, 6, 0.0, 1.0], "kalah": [1, 6, 0.0, 1.0], "seri": [1, 6, 0.0, 1.0], "adu": [1, 6, 0.0, 1.0],
	"mulai": [2, 4, 0.0, 1.0], "babak2": [1, 4, 0.0, 1.0], "penalti": [2, 4, 0.0, 1.0], "langgar": [2, 3, 2.0, 0.8],
	"tepis": [4, 3, 1.5, 0.9], "tiang": [2, 3, 0.5, 1.0], "tipis": [1, 2, 2.0, 0.9], "tinggi": [1, 2, 2.0, 0.9], "melebar": [1, 2, 2.0, 0.8],
	"kecele": [4, 1, 7.0, 0.5],
}

var _terakhir := {}            # jenis -> kalimat yang baru dipakai
var _penting := 0
var _tunggu := -1.0
var _siap: AudioStream = null
var _diam := 99.0              # detik sejak kalimat terakhir selesai
var _rng := RandomNumberGenerator.new()
var riwayat := []              # untuk tests/komentar.gd

func _ready() -> void:
	_rng.randomize()
	volume_db = 2.0

static func jalan(jenis: String, i: int) -> String:
	return "res://assets/komentar/%s_%d.ogg" % [jenis, i]

## Gol dilihat dari pihak pemain HP ini: gol sendiri dirayakan, gol lawan disesali.
func gol(untuk_kita: bool, cara: String) -> void:
	if not untuk_kita:
		kata("kebobolan", 0.5)
		return
	var khusus: String = {"tendangan geledek": "gol_geledek", "tendangan salto": "gol_salto", "tembakan jauh": "gol_jauh", "umpan matang": "gol_umpan", "satu-dua": "gol_umpan", "umpan terobosan": "gol_umpan"}.get(cara, "gol")
	# yang kalimatnya cuma satu diselingi kalimat gol biasa
	kata("gol" if DAFTAR[khusus][0] == 1 and _rng.randf() < 0.5 else khusus, 0.15)

## nomor: paksa kalimat tertentu, 0 berarti acak.
func kata(jenis: String, tunda := 0.0, nomor := 0) -> void:
	var d: Array = DAFTAR.get(jenis, [])
	if d.is_empty() or not Settings.suara or not Settings.komentar:
		return
	var sibuk := playing or _siap != null
	if sibuk and d[1] <= _penting or not sibuk and _diam < d[2] or _rng.randf() > d[3]:
		return
	var i := _rng.randi_range(1, d[0])
	if d[0] > 1 and i == _terakhir.get(jenis, 0):
		i = i % int(d[0]) + 1
	if nomor > 0:
		i = nomor
	if not ResourceLoader.exists(jalan(jenis, i)):
		return
	_terakhir[jenis] = i
	_penting = d[1]
	_siap = load(jalan(jenis, i))
	_tunggu = tunda
	riwayat.append("%s_%d" % [jenis, i])

func _process(dt: float) -> void:
	_diam = 0.0 if playing else _diam + dt
	if _siap == null:
		return
	_tunggu -= dt / maxf(0.05, Engine.time_scale)      # gerak lambat sesudah gol tidak menunda suara
	if _tunggu <= 0.0:
		stream = _siap
		_siap = null
		play()
