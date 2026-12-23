extends Node
## Semua suara permainan. Berkas dibuat sendiri oleh tools/bikin_suara.py.

const NAMA := ["tendang", "oper", "pantul", "peluit", "peluit_panjang", "sorak", "sapu", "tepis", "kentongan", "klik"]

var _klip := {}
var _pemutar: Array[AudioStreamPlayer] = []
var _latar: AudioStreamPlayer
var _tujuan := 0.0
var _kini := 0.0
var _i := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMA:
		var jalan := "res://assets/suara/%s.wav" % n
		if ResourceLoader.exists(jalan):      # belum ada saat impor pertama
			_klip[n] = load(jalan)
	for k in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pemutar.append(p)
	_latar = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/suara/latar.wav"):
		var w: AudioStreamWAV = load("res://assets/suara/latar.wav")
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		_latar.stream = w
	_latar.volume_db = -80.0
	add_child(_latar)

func main(n: String, keras := 1.0, nada := 1.0) -> void:
	if Mabar.siaran and n != "klik":
		Mabar.kabar("suara", [n, keras, nada])
	if not Settings.suara or not _klip.has(n):
		return
	var p := _pemutar[_i]
	_i = (_i + 1) % _pemutar.size()
	p.stream = _klip[n]
	p.volume_db = linear_to_db(clampf(keras, 0.02, 1.0))
	p.pitch_scale = nada
	p.play()

## Gumam penonton: 0 senyap sampai 1 ramai.
func sorak_latar(n: float) -> void:
	_tujuan = n

func _process(dt: float) -> void:
	_kini = move_toward(_kini, _tujuan if Settings.suara else 0.0, dt * 0.8)
	if _kini > 0.005 and _latar.stream != null:
		if not _latar.playing:
			_latar.play()
		_latar.volume_db = linear_to_db(_kini * 0.55)
	elif _latar.playing:
		_latar.stop()
