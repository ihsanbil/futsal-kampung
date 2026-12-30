extends Node
## Semua suara permainan: efek, penonton, dan musik, masing-masing dengan jalur dan volumenya sendiri.
## Efek dan penonton dibuat tools/bikin_suara.py, musik oleh tools/bikin_musik.py. Tiap efek punya beberapa rekaman
## (nama_1, nama_2, ...) yang dipilih bergantian, dan yang terjadi di lapangan terdengar dari arahnya.

## nama -> desibel dasar
const DAFTAR := {
	"tendang": 0.0, "geledek": 1.0, "oper": -2.0, "sentuh": -9.0, "kontrol": -6.0, "pantul": -4.0, "tiang": 0.0, "jaring": -1.0, "papan": -3.0,
	"tepis": 0.0, "tangkap": -2.0, "sapu": -4.0, "jatuh": -3.0, "langkah": -15.0, "decit": -11.0,
	"peluit": -5.0, "peluit_panjang": -5.0, "sorak": 0.0, "ooh": -2.0, "tepuk": -4.0, "cemooh": -4.0,
	"bel": -7.0, "ayam": -9.0, "klakson": -6.0, "cebur": -3.0,
	"kereta": -4.0, "pesawat": -4.0,
	"kentongan": -6.0, "klik": -9.0, "koin": -6.0, "naik": -5.0, "sobek": -5.0, "kartu": -9.0,
}
const ORANG := ["sorak", "ooh", "tepuk", "cemooh"]      # suara penonton: tidak punya arah, ikut volume penonton
const LAYAR := ["klik", "koin", "naik", "kentongan", "sobek", "kartu"]
const SENDIRI := ["klik", "koin", "naik", "langkah", "sobek", "kartu"]    # tidak dikirim ke HP teman
const LATAR := {"latar": "res://assets/suara/latar_1.ogg", "ramai": "res://assets/suara/ramai_1.ogg", "tabuh": "res://assets/musik/tabuh.ogg"}
const LAGU := ["menu", "tim"]                           # diputar bergantian selama di menu
const TINGKAT := [0.0, 0.3, 0.6, 1.0]                   # Mati, Kecil, Sedang, Penuh

var dalam_gedung := false      # GOR dan arena: bergema, sepatunya berdecit
var bicara := 0.0              # 0 sampai 1, komentator sedang bicara: penonton dan musik mengecil
var riwayat := {}              # nama -> berapa kali berbunyi, untuk tests/suara.gd
var kini := ""                 # musik yang sedang diminta: "", "menu", "masuk", "menang", "kalah"

var _klip := {}
var _lalu := {}
var _pemutar: Array[AudioStreamPlayer] = []
var _tempat: Array[AudioStreamPlayer3D] = []
var _i := 0
var _j := 0
var _latar := {}               # nama -> pemutar
var _tujuan := 0.0
var _kini := 0.0
var _musik: Array[AudioStreamPlayer] = []
var _m := 0                    # pemutar musik yang sedang dipakai
var _giliran := 0
var _redam := 0.0
var _gema: AudioEffectReverb

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Musik", "Penonton", "Efek"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_gema = AudioEffectReverb.new()
	_gema.room_size = 0.55
	_gema.damping = 0.55
	_gema.wet = 0.14
	_gema.hipass = 0.2
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Efek"), _gema)
	gema(false)
	# puncak yang bertumpuk (gol, peluit, dan musik bersamaan) tidak pecah di pengeras suara HP
	var batas := AudioEffectHardLimiter.new()
	batas.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, batas)
	for n in DAFTAR:
		var isi := []
		for i in range(1, 9):
			var jalan := "res://assets/suara/%s_%d.%s" % [n, i, "ogg" if n in ORANG or n in ["kereta", "pesawat"] else "wav"]
			if not ResourceLoader.exists(jalan):      # belum ada saat impor pertama
				break
			isi.append(load(jalan))
		if not isi.is_empty():
			_klip[n] = isi
	for k in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pemutar.append(p)
	for k in 14:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Efek"
		p.unit_size = 16.0
		p.max_db = 3.0
		p.panning_strength = 0.8
		p.attenuation_filter_cutoff_hz = 20500.0
		add_child(p)
		_tempat.append(p)
	for n in LATAR:
		if ResourceLoader.exists(LATAR[n]):
			var p := AudioStreamPlayer.new()
			p.stream = load(LATAR[n])
			p.stream.loop = true
			p.bus = "Penonton"
			p.volume_db = -80.0
			add_child(p)
			_latar[n] = p
	for k in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musik"
		p.volume_db = -80.0
		add_child(p)
		_musik.append(p)
	pasang()

## Volume tiap jalur menurut pengaturan.
func pasang() -> void:
	for it in [["Musik", Settings.keras_musik, 0.0], ["Penonton", Settings.keras_penonton, 0.0], ["Efek", Settings.keras_efek, 0.0]]:
		var i := AudioServer.get_bus_index(it[0])
		var k: float = TINGKAT[it[1]]
		AudioServer.set_bus_mute(i, k <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(k, 0.001)))
	AudioServer.set_bus_mute(0, not Settings.suara)

## Gema gedung, untuk GOR dan arena.
func gema(nyala: bool) -> void:
	dalam_gedung = nyala
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Efek"), 0, nyala)

# ------------------------------------------------------------------ efek
## di: Vector3 tempat kejadiannya di lapangan, atau null.
func main(n: String, keras := 1.0, nada := 1.0, di = null) -> void:
	if Mabar.siaran and not n in SENDIRI:
		Mabar.kabar("suara", [n, keras, nada, di] if di != null else [n, keras, nada])
	riwayat[n] = int(riwayat.get(n, 0)) + 1
	if not Settings.suara or not _klip.has(n) or keras <= 0.0:
		return
	var isi: Array = _klip[n]
	var i := randi() % isi.size()
	if isi.size() > 1 and i == _lalu.get(n, -1):
		i = (i + 1) % isi.size()
	_lalu[n] = i
	var db: float = linear_to_db(clampf(keras, 0.02, 1.4 if n in ORANG else 1.0)) + DAFTAR[n]      # sorak gol boleh lewat 1, pembatas di Master menjaga puncaknya
	if di is Vector3 and not n in ORANG:
		var q := _tempat[_j]
		_j = (_j + 1) % _tempat.size()
		q.stream = isi[i]
		q.volume_db = db
		q.pitch_scale = nada
		q.global_position = di
		q.play()
		return
	var p := _pemutar[_i]
	_i = (_i + 1) % _pemutar.size()
	p.stream = isi[i]
	p.bus = "Penonton" if n in ORANG else "Efek"
	p.volume_db = db
	p.pitch_scale = nada
	p.play()

# ------------------------------------------------------------------ penonton
## Penonton: 0 senyap sampai 1 ramai. Makin seru laganya, sorak dan tabuhannya makin terdengar.
func sorak_latar(n: float) -> void:
	_tujuan = n

func _langkah_latar(dt: float) -> void:
	_kini = move_toward(_kini, _tujuan if Settings.suara else 0.0, dt * 0.8)
	for n in _latar:
		var k := 0.0
		match n:
			"latar":
				k = 0.75 * _kini + 0.15 * minf(_kini * 6.0, 1.0)
			"ramai":
				k = 0.8 * smoothstep(0.4, 1.0, _kini)
			"tabuh":
				k = 0.5 * smoothstep(0.2, 0.75, _kini)
		var p: AudioStreamPlayer = _latar[n]
		if k > 0.004:
			if not p.playing:
				p.play(randf() * p.stream.get_length() if n != "tabuh" else 0.0)
			p.volume_db = linear_to_db(k)
		elif p.playing and _kini <= 0.004:
			p.stop()
		elif p.playing:
			p.volume_db = -80.0

# ------------------------------------------------------------------ musik
## "menu" memutar lagu menu bergantian, "" berhenti pelan. "menang" dan "kalah" sekali saja, lalu lagu menu.
func musik(n: String) -> void:
	if n == kini:
		return
	kini = n
	if n == "":
		return
	_putar(LAGU[_giliran] if n == "menu" else n)

func _putar(lagu: String) -> void:
	var jalan := "res://assets/musik/%s.ogg" % lagu
	if not ResourceLoader.exists(jalan):
		return
	_m = 1 - _m
	var p := _musik[_m]
	p.stream = load(jalan)
	p.stream.loop = false
	p.volume_db = -80.0 if lagu in LAGU else 0.0
	p.play()

func _langkah_musik(dt: float) -> void:
	for i in 2:
		var p := _musik[i]
		if not p.playing:
			continue
		var tuju := 1.0 if i == _m and kini != "" else 0.0
		var k := move_toward(db_to_linear(p.volume_db), tuju, dt / (0.9 if tuju > 0.0 else 1.4))
		p.volume_db = linear_to_db(maxf(k, 0.0001))
		if tuju == 0.0 and k <= 0.001:
			p.stop()
	if kini == "":
		return
	var p := _musik[_m]
	if p.stream == null:
		return
	var sisa := p.stream.get_length() - p.get_playback_position() if p.playing else 0.0
	if kini == "menu" and sisa < 1.5:
		_giliran = (_giliran + 1) % LAGU.size()
		_putar(LAGU[_giliran])
	elif kini in ["menang", "kalah"] and sisa < 0.5:
		musik("menu")

func _process(dt: float) -> void:
	dt = minf(dt / maxf(Engine.time_scale, 0.05), 0.1)      # gerak lambat tidak ikut melambatkan musik
	_langkah_latar(dt)
	_langkah_musik(dt)
	var r := move_toward(_redam, bicara, dt * (5.0 if bicara > _redam else 1.5))
	if r != _redam:
		_redam = r
		for it in [["Penonton", Settings.keras_penonton, 5.0], ["Musik", Settings.keras_musik, 6.0]]:
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index(it[0]), linear_to_db(maxf(TINGKAT[it[1]], 0.001)) - it[2] * _redam)
