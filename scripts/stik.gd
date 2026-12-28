extends RefCounted
## Satu stik sungguhan selama laga: membaca tombolnya dan mengubahnya jadi perintah, dengan susunan seperti PES.
## Arti tombol bergantung pada siapa yang membawa bola, itu diputuskan match.gd (_pad_tekan).

signal tekan(nama: String)
signal lepas(nama: String, lama: float)

## fungsi -> [tombol awal, arti saat membawa bola, arti saat bertahan]
const FUNGSI := {
	"oper": ["A", "Oper pendek", "Tekan lawan (tahan)"],
	"umpan": ["B", "Umpan jauh (tahan)", "Sapu bola"],
	"tembak": ["X", "Tembak (tahan)", "Teman ikut menekan (tahan)"],
	"terobos": ["Y", "Terobos (tahan)", "Kiper maju (tahan)"],
	"lari": ["RB", "Lari", "Lari"],
	"gocek": ["RT", "Gocek, tahan: juggling", "Kuda-kuda (tahan)"],
	"ganti": ["LB", "Tahan untuk kombinasi", "Ganti pemain"],
	"jurus": ["R3", "Jurus: ketuk Sodok Lewat, tahan Congkel Putar", ""],
	"power": ["LT", "Kiper powerplay maju atau pulang", "Kiper powerplay pulang"],
}
## Kombinasi yang sama dengan PES: [fungsi yang ditahan, fungsi yang ditekan, artinya]
const KOMBINASI := [["ganti", "oper", "Satu-dua"], ["ganti", "tembak", "Tembakan cungkil"], ["ganti", "terobos", "Terobosan lambung"],
	["tembak", "gocek", "Tembakan terarah"], ["tembak", "oper", "Tipuan tembak"]]
const TOMBOL := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_RIGHT_STICK: "R3"}
const ARAH := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const TAHAN := 0.16

var alat := -1                 # -1: stik mana pun
var arah := Vector2.ZERO
var bawa := Callable()         # apakah pemain yang dipegang sedang membawa bola dan boleh mengocek
var _turun := {}               # fungsi -> saat ditekan
var _kirim := {}               # fungsi -> perintah yang dikirim waktu ditekan
var _sumbu := {}
var _dpad := {}
var _kanan_siap := true
var _gocek_t := -1.0
var _jurus_t := -1.0
var _t := 0.0

static func awal() -> Dictionary:
	var d := {}
	for f in FUNGSI:
		d[f] = FUNGSI[f][0]
	return d

func milikku(e: InputEvent) -> bool:
	return alat < 0 or e.device == alat

func ditekan(f: String) -> bool:
	return _turun.has(f)

func _fungsi(tombol: String) -> String:
	for f in Settings.pad_tombol:
		if Settings.pad_tombol[f] == tombol:
			return f
	return ""

## bebas: laga sedang berjalan dan tidak ada menu yang terbuka.
func baca(e: InputEvent, bebas: bool) -> void:
	if e is InputEventJoypadMotion:
		_sumbu[e.axis] = e.axis_value
		match e.axis:
			JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
				_kanan(bebas)
			JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT:
				var n := "RT" if e.axis == JOY_AXIS_TRIGGER_RIGHT else "LT"
				var f := _fungsi(n)
				if e.axis_value > 0.5 and not _turun.has(f):
					_pencet(f, bebas)
				elif e.axis_value < 0.3:
					_angkat(f)
	elif e is InputEventJoypadButton:
		if e.button_index in ARAH:
			_dpad[e.button_index] = e.pressed
		elif TOMBOL.has(e.button_index) or e.button_index == JOY_BUTTON_LEFT_STICK:
			var f := "lari" if e.button_index == JOY_BUTTON_LEFT_STICK else _fungsi(TOMBOL[e.button_index])
			if e.pressed:
				_pencet(f, bebas)
			else:
				_angkat(f)

func _pencet(f: String, bebas: bool) -> void:
	if f == "" or not bebas:
		return
	_turun[f] = _t
	match f:
		"lari":
			return
		"gocek":
			if bawa.call() and _turun.has("tembak"):
				tekan.emit("p_terarah")      # kotak ditahan lalu R2, seperti di PES
			elif bawa.call():
				_gocek_t = _t
			else:
				_mulai(f, "p_kuda")
		"power":
			_mulai(f, "power")
		"jurus":
			if bawa.call():
				_jurus_t = _t
		"terobos":
			_mulai(f, "p_lambung" if _turun.has("ganti") else "p_terobos")
		"oper":
			if bawa.call() and _turun.has("tembak"):
				_kirim.erase("tembak")
				tekan.emit("p_tipu")         # kotak lalu silang: tendangannya batal, bola dipotong ke samping
				return
			if _turun.has("ganti"):
				tekan.emit("p_satu_dua")
			_mulai(f, "p_oper")
		"tembak":
			if _turun.has("ganti"):
				tekan.emit("p_cungkil")
			_mulai(f, "p_tembak")
		_:
			_mulai(f, "p_" + f)

func _mulai(f: String, n: String) -> void:
	_kirim[f] = n
	tekan.emit(n)

func _angkat(f: String) -> void:
	if not _turun.has(f):
		return
	var lama: float = _t - _turun[f]
	_turun.erase(f)
	if f == "gocek" and _gocek_t >= 0.0:
		_gocek_t = -1.0
		tekan.emit("gocek")
	if f == "jurus" and _jurus_t >= 0.0:
		_jurus_t = -1.0
		tekan.emit("jurus")
	if _kirim.has(f):
		var n: String = _kirim[f]
		_kirim.erase(f)
		lepas.emit(n, lama)

## Stik kanan: gocek ke empat arah kalau membawa bola, ganti pemain ke arah itu kalau tidak. Sekali tiap dorongan.
func _kanan(bebas: bool) -> void:
	var r := Vector2(_sumbu.get(JOY_AXIS_RIGHT_X, 0.0), _sumbu.get(JOY_AXIS_RIGHT_Y, 0.0))
	if r.length() < 0.35:
		_kanan_siap = true
	elif r.length() > 0.7 and _kanan_siap:
		_kanan_siap = false
		if not bebas:
			return
		if bawa.call():
			tekan.emit(("gocek_kanan" if r.x > 0.0 else "gocek_kiri") if absf(r.x) > absf(r.y) else ("gocek_bawah" if r.y > 0.0 else "gocek_atas"))
		else:
			lepas.emit("p_arah", fposmod(r.angle(), TAU) / TAU)

func langkah(dt: float, bebas: bool) -> void:
	_t += dt
	if _gocek_t >= 0.0 and _t - _gocek_t > TAHAN:
		_gocek_t = -1.0
		_mulai("gocek", "gocek_tahan")
	if _jurus_t >= 0.0 and _t - _jurus_t > TAHAN:
		_jurus_t = -1.0
		_mulai("jurus", "jurus_tahan")
	var v := Vector2(float(_dpad.get(JOY_BUTTON_DPAD_RIGHT, false)) - float(_dpad.get(JOY_BUTTON_DPAD_LEFT, false)),
		float(_dpad.get(JOY_BUTTON_DPAD_DOWN, false)) - float(_dpad.get(JOY_BUTTON_DPAD_UP, false))).normalized()
	if v == Vector2.ZERO:
		v = Vector2(_sumbu.get(JOY_AXIS_LEFT_X, 0.0), _sumbu.get(JOY_AXIS_LEFT_Y, 0.0))
	var m := v.length()
	arah = v / m * pow(clampf((m - 0.18) / 0.74, 0.0, 1.0), 1.2) if m > 0.18 and bebas else Vector2.ZERO

## Stiknya putus atau layar disentuh: semua yang masih tertekan dilepas.
func bersih() -> void:
	_gocek_t = -1.0
	_jurus_t = -1.0
	for f in _turun.keys():
		_angkat(f)
	_sumbu.clear()
	_dpad.clear()
	arah = Vector2.ZERO
