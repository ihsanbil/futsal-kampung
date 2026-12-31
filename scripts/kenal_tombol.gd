extends RefCounted
## Petunjuk tombol di laga pertama: satu kalimat, muncul tepat saat tombolnya berguna, hilang begitu dipakai.
## Yang sudah dipakai tidak pernah muncul lagi (Settings.kenal_tombol); pemain lama tidak melihatnya sama sekali.

const Klub = preload("res://scripts/klub.gd")
## nama -> [tombol di layar, ikon, kalimat]
const ISI := {
	"oper": ["oper", "oper", "Ketuk OPER untuk mengumpan"],
	"tembak": ["tendang", "bola", "Tahan TEMBAK, lepas untuk menendang"],
	"gocek": ["gocek", "gocek", "Ketuk GOCEK untuk melewati lawan"],
	"lari": ["lari", "lari", "Tahan LARI untuk mengejar"],
	"rebut": ["tendang", "sepatu", "Dekati lawan, lalu ketuk REBUT"],
	"ganti": ["oper", "ganti", "Ketuk GANTI untuk pindah pemain"],
}
const LAMA := 6.0            # tidak dihiraukan selama ini: disimpan dulu
const JEDA := 3.0
const ULANG := 2             # sesudah tampil sebanyak ini dianggap sudah tahu

var kini := ""
var umur := 0.0
var _jeda := 2.0
var _tampil := {}

static func perlu(mode: String) -> bool:
	return mode == "laga" and Klub.nilai_catatan("main") < 3 and Settings.kenal_tombol.size() < ISI.size()

func langkah(dt: float, game) -> void:
	umur += dt
	if kini != "":
		if umur > LAMA:
			_tampil[kini] = int(_tampil.get(kini, 0)) + 1
			if _tampil[kini] >= ULANG:
				_tahu(kini)
			_tutup()
		return
	_jeda -= dt
	if _jeda > 0.0 or game.state != "play" or game.human == null:
		return
	kini = _cocok(game)
	umur = 0.0

## Pemain menekan tombol n. bawa: ia sedang memegang bola.
func ditekan(n: String, bawa: bool) -> void:
	for p in {"oper": ["oper" if bawa else "ganti"], "tendang": ["tembak" if bawa else "rebut"], "gocek": ["gocek"], "lari": ["lari"]}.get(n.get_slice("_", 0), []):
		_tahu(p)
		if p == kini:
			_tutup()

func _tahu(p: String) -> void:
	if not Settings.kenal_tombol.has(p):
		Settings.kenal_tombol[p] = true
		Settings.save_settings.call_deferred()

func _tutup() -> void:
	kini = ""
	_jeda = JEDA

func _cocok(game) -> String:
	var aku = game.human
	if game.ball.holder == aku:
		if _baru("tembak") and game.flat_dist(aku.global_position, Vector3(game.HX * game.attack_sign(aku.team), 0, 0)) < 9.0:
			return "tembak"
		if _baru("oper"):
			return "oper"
		if _baru("gocek") and game.hud.ada_gocek() and game.team_players[1 - aku.team].any(func(o) -> bool: return game.flat_dist(o.global_position, aku.global_position) < 3.0):
			return "gocek"
		return ""
	var lawan = game.ball.holder
	if lawan == null or lawan.team == aku.team:
		return ""
	var jauh: float = game.flat_dist(lawan.global_position, aku.global_position)
	if _baru("rebut") and jauh < 3.0:
		return "rebut"
	if _baru("ganti") and jauh > 8.0:
		return "ganti"
	return "lari" if _baru("lari") and jauh > 4.0 else ""

func _baru(p: String) -> bool:
	return not Settings.kenal_tombol.has(p)
