extends AudioStreamPlayer
## Suara mesin kendaraan yang sedang dinaiki pemain: nadanya mengikuti laju, lebih keras waktu digas.

const REKAMAN := {"motor": "res://assets/suara/mesin_motor_1.wav", "mobil": "res://assets/suara/mesin_mobil_1.wav"}
var _jenis := ""
var _lalu := 0.0
var _gas := 0.0

func _ready() -> void:
	bus = "Efek"
	volume_db = -60.0

## jenis: motor, mobil, atau kosong kalau turun.
func langkah(jenis: String, laju: float, dt: float) -> void:
	if jenis == "" or not Settings.suara:
		if playing:
			volume_db = move_toward(volume_db, -60.0, dt * 90.0)
			if volume_db < -50.0:
				stop()
				_jenis = ""
		return
	if jenis != _jenis:
		_jenis = jenis
		stream = load(REKAMAN[jenis])
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		volume_db = -40.0
		play()
	_gas = lerpf(_gas, clampf((laju - _lalu) / maxf(dt, 0.001) * 0.3, 0.0, 1.0), 1.0 - exp(-dt * 5.0))
	_lalu = laju
	# nadanya turun sedikit tiap ganti gigi
	var gigi := 5.0 if jenis == "motor" else 6.5
	var u := laju / gigi
	var nada := 0.62 + 0.42 * (u - floorf(u) * 0.62) * 0.9 + 0.10 * _gas if u >= 1.0 else 0.55 + 0.50 * u + 0.10 * _gas
	pitch_scale = lerpf(pitch_scale, nada, 1.0 - exp(-dt * 7.0))
	volume_db = lerpf(volume_db, lerpf(-23.0, -13.0, clampf(laju / 11.0 * 0.6 + _gas * 0.5, 0.0, 1.0)), 1.0 - exp(-dt * 6.0))
