extends Node
## Suara pertandingan: gemuruh penonton yang berulang, sorak, tendangan, peluit.

const S := {
	"penonton": preload("res://assets/suara/penonton.wav"),
	"sorak": preload("res://assets/suara/sorak_gol.wav"),
	"uuh": preload("res://assets/suara/uuh.wav"),
	"tendang": preload("res://assets/suara/tendang.wav"),
	"oper": preload("res://assets/suara/oper.wav"),
	"tiang": preload("res://assets/suara/tiang.wav"),
	"peluit": preload("res://assets/suara/peluit_pendek.wav"),
	"peluit_panjang": preload("res://assets/suara/peluit_panjang.wav"),
	"peluit_akhir": preload("res://assets/suara/peluit_akhir.wav"),
}

var _pool := []
var _amb: AudioStreamPlayer
var _amb_db := -14.0

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_amb = AudioStreamPlayer.new()
	add_child(_amb)

## venue: gang (sepi), gor (sedang), arena (ramai)
func ambience(venue: String) -> void:
	if not Settings.sound:
		return
	var st: AudioStreamWAV = (S["penonton"] as AudioStreamWAV).duplicate()
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(st.get_length() * st.mix_rate)
	_amb.stream = st
	_amb_db = {"gang": -24.0, "gor": -17.0}.get(venue, -12.0)
	_amb.volume_db = _amb_db
	_amb.pitch_scale = 1.05 if venue == "gang" else 1.0
	_amb.play()

func play(n: String, db := 0.0, pitch := 1.0) -> void:
	if not Settings.sound or not S.has(n):
		return
	for p in _pool:
		if not p.playing:
			p.stream = S[n]
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return

## Penonton bergemuruh lebih keras sebentar (gol, peluang).
func surge(amount_db := 6.0, dur := 2.5) -> void:
	if _amb == null or not _amb.playing:
		return
	var tw := create_tween()
	tw.tween_property(_amb, "volume_db", _amb_db + amount_db, 0.3)
	tw.tween_property(_amb, "volume_db", _amb_db, dur)

func stop_all() -> void:
	_amb.stop()
	for p in _pool:
		p.stop()
