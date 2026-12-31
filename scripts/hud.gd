extends Control
## Tampilan pertandingan: skor, waktu, peta mini, stik kiri, lima tombol ikon kanan.
## Semua sentuhan dibaca di sini (bisa banyak jari sekaligus).

signal aksi_tekan(nama: String)
signal aksi_lepas(nama: String, lama: float)
signal jeda_ditekan
signal kamera_ditekan
signal stik_lepas(siapa: int)      # stik pemain 1 atau 2 terputus saat main berdua

const Jenjang = preload("res://scripts/jenjang.gd")
const Ikon = preload("res://scripts/icons.gd")
const Logo = preload("res://scripts/logo.gd")
const Potret = preload("res://scripts/potret.gd")
const UI = preload("res://scripts/ui.gd")
const KenalTombol = preload("res://scripts/kenal_tombol.gd")
const ROLE_NAMES := ["Kiper", "Fixo", "Ala kiri", "Ala kanan", "Pivo"]

var game = null
var joy := Vector2.ZERO
var joy_active := false
var _joy_touch := -1
var menata := false        # tombol sedang ditata pemain di atas laga ini
var _joy_center := Vector2.ZERO
var _btn_touch := {}      # index sentuhan -> nama tombol
var _btn_start := {}      # nama tombol -> waktu mulai
var _down := {}
var _msg := ""
var _msg_col := Color.WHITE
var _msg_t := 0.0
var _clock := 0.0
var _fps_t := 0.0
var _fps := 0
var _gol := {}
var _sorot := []
var _gol_t := -1.0
var _tirai_t := -1.0
var _tirai_cb := Callable()
var _skor_t := 0.0
var _wajah := {}          # pemain -> Potret (tidak tampil; hanya menyiapkan fotonya)
var _skor_lama := [0, 0]
var _tanda_utama := []     # keadaan diam lapis utama terakhir digambar
var _fps_baru := false

const BTN := {
	"tendang": {"col": Color("e3262e"), "icon": "bola", "teks": "TEMBAK"},
	"oper": {"col": Color("1c6fc4"), "icon": "oper", "teks": "OPER"},
	"terobos": {"col": Color("1b9a45"), "icon": "terobos", "teks": "TEROBOS"},
	"lari": {"col": Color("ffc21a"), "icon": "lari", "teks": "LARI"},
	"gocek": {"col": Color("7a3fb8"), "icon": "gocek", "teks": "GOCEK"},
	"jurus": {"col": Color("d6336c"), "icon": "bintang", "teks": "JURUS"},
	"power": {"col": Color("f07a1a"), "icon": "power", "teks": "POWER"},
}
## Letak bawaan: [jarak dari pojok kanan bawah, jari-jari]. "umum" sama dengan kebanyakan game bola di HP:
## lari di pojok tempat jempol beristirahat, tembak di atasnya, oper di kiri, terobos di atas oper.
## Tombolnya sengaja rapat ke pojok dan tidak besar supaya lapangan di kanan bawah tetap terlihat; daerah
## sentuhnya seperempat lebih lebar dari gambarnya (tombol_di), jadi tetap mudah kena di HP kecil.
const SUSUNAN := {
	"umum": {"tendang": [Vector2(102, 212), 58.0], "oper": [Vector2(212, 74), 50.0], "terobos": [Vector2(218, 184), 46.0], "lari": [Vector2(88, 84), 50.0], "gocek": [Vector2(316, 122), 42.0], "jurus": [Vector2(318, 220), 38.0], "power": [Vector2(74, 322), 36.0]},
	"lama": {"tendang": [Vector2(102, 98), 62.0], "oper": [Vector2(226, 70), 48.0], "terobos": [Vector2(212, 178), 46.0], "lari": [Vector2(88, 222), 44.0], "gocek": [Vector2(318, 128), 42.0], "jurus": [Vector2(306, 226), 38.0], "power": [Vector2(74, 322), 36.0]},
}
const BERTAHAN := {"tendang": ["sepatu", "REBUT"], "oper": ["ganti", "GANTI"], "terobos": ["sapu", "SAPU"], "lari": ["lari", "LARI"]}

const LOGO_GAME := preload("res://assets/menu/logo.png")
const BULAT := preload("res://assets/bulat.png")      # tools/bikin_bulat.py
const CINCIN := [0.02, 0.03, 0.045, 0.065, 0.095, 0.14, 0.2, 0.3]

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	pad1.bawa = ada_gocek
	aksi_tekan.connect(func(n: String) -> void:
		if _kenal != null and game != null and game.human != null:
			_kenal.ditekan(n, game.ball.holder == game.human))
	pad1.tekan.connect(func(n: String) -> void: aksi_tekan.emit(n))
	pad1.lepas.connect(func(n: String, lama: float) -> void: aksi_lepas.emit(n, lama))

func k() -> float:
	return Settings.button_scale * clampf(size.y / 720.0, 0.75, 1.6)

## Tombol gocek dan jurus hanya ada saat pemain membawa bola.
func ada_gocek() -> bool:
	return _boleh_gocek(game.human if game != null else null)

## Tombol POWER hanya tampil saat menyerang atau powerplay sedang jalan,
## supaya layar bertahan tidak tambah ramai.
func ada_power() -> bool:
	return game != null and game.mode in ["laga", "santai"] and game.state == "play" \
		and (game.kiper.power[game.timku] or game.kiper.boleh_power(game.timku))

func _boleh_gocek(p) -> bool:
	return p != null and game.mode in ["laga", "oper", "giring", "rondo", "gocek", "santai", "tutorial"] and game.ball.holder == p and not game.sedang_penalti()

## Tulisan kecil yang melayang di atas seorang pemain.
func sorot(t: String, p, col: Color) -> void:
	if Mabar.siaran:
		Mabar.kabar("sorot", [t, game.semua.find(p), col])
	_sorot.append({"t": t, "p": p, "col": col, "u": 0.0})

## Stik sungguhan dibaca stik.gd; tombol layar berganti petunjuk kecil selama stik dipakai.
const Stik = preload("res://scripts/stik.gd")
const PAD := {"terobos": Vector2(150, 176), "tembak": Vector2(212, 118), "umpan": Vector2(88, 118), "oper": Vector2(150, 60),
	"ganti": Vector2(300, 60), "gocek": Vector2(300, 118), "lari": Vector2(300, 176), "jurus": Vector2(392, 118)}
const PAD_TEKS := {"oper": ["OPER", "TEKAN"], "umpan": ["UMPAN", "SAPU"], "tembak": ["TEMBAK", "BANTU"], "terobos": ["TEROBOS", "KIPER"],
	"lari": ["LARI", "LARI"], "gocek": ["GOCEK", "JAGA"], "ganti": ["KOMBINASI", "GANTI"], "jurus": ["JURUS", "JURUS"]}
const PADUAN_TEKS := {"ganti": {"oper": "SATU-DUA", "tembak": "CUNGKIL", "terobos": "LAMBUNG"}, "tembak": {"gocek": "TERARAH", "oper": "TIPU"}}
var pad1 := Stik.new()
var _pad_lalu := false

func pakai_pad() -> bool:
	return pad1.alat >= 0 if pad2 != null else Pad.aktif

## Pemain 1 memakai papan ketik: tombol layar diganti petunjuk huruf. Letaknya seperti di papan ketik, dari pojok kanan bawah.
const TUTS := {"tendang": ["J", Vector2(256, 58)], "oper": ["K", Vector2(166, 58)], "terobos": ["L", Vector2(76, 58)], "gocek": ["I", Vector2(166, 136)], "lari": ["Shift", Vector2(346, 58)], "jurus": ["P", Vector2(76, 136)], "power": ["G", Vector2(256, 136)]}
func pakai_ketik() -> bool:
	return PC.ketik and not pakai_pad()

# Main berdua di satu HP: tiap orang punya stik sendiri, atau pemain 1 memakai layar sentuh.
var pad2 = null
var joy2 := Vector2.ZERO
func berdua(alat: Array) -> void:
	pad2 = Stik.new()
	pad1.alat = alat[0] if alat[0] >= 0 else -2      # -2: tidak membaca stik apa pun
	pad2.alat = alat[1] if alat[1] >= 0 else -2
	pad2.bawa = func() -> bool: return _boleh_gocek(game.orang2)
	Input.joy_connection_changed.connect(_stik_berubah)

func _exit_tree() -> void:
	if pad2 != null and Input.joy_connection_changed.is_connected(_stik_berubah):
		Input.joy_connection_changed.disconnect(_stik_berubah)

func ada_stik2() -> bool:
	return pad2 != null and pad2.alat >= 0

func _stik_berubah(alat: int, ada: bool) -> void:
	if ada:
		if pad2.alat < 0:
			pad2.alat = alat
			game._cek_orang2()
		elif pad1.alat < 0 and alat != pad2.alat:
			pad1.alat = alat
		return
	for i in 2:
		var p = [pad1, pad2][i]
		if p.alat == alat:
			p.bersih()
			p.alat = -2
			if i == 1:
				joy2 = Vector2.ZERO
			stik_lepas.emit(i)

func lupakan(p) -> void:
	if _wajah.has(p):
		_wajah[p].queue_free()
		_wajah.erase(p)

func _lewati() -> void:
	if game.state == "ulang":
		game.lewati_ulangan()
	else:
		game.lewati_kartu()

func _bebas() -> bool:
	return not get_tree().paused and not menata and Pad.menu().is_empty()

func _pad(e: InputEvent) -> void:
	if not pad1.milikku(e) and (pad2 == null or not pad2.milikku(e)):
		return
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_START:
			jeda_ditekan.emit()
			get_viewport().set_input_as_handled()
			return
		if _bebas() and game != null and game.state in ["ulang", "kartu"]:
			_lewati()
			return
	(pad1 if pad1.milikku(e) else pad2).baca(e, _bebas())

## Arah lari dari stik kiri atau tombol arah, dibaca tiap bingkai supaya tetap benar sesudah jeda.
func _joy_pad(dt: float) -> void:
	if pad2 != null:
		pad2.langkah(dt, _bebas())
		joy2 = pad2.arah
		if pad1.alat >= 0 and not joy_active:
			pad1.langkah(dt, _bebas())
			joy = pad1.arah
		return
	if Pad.aktif != _pad_lalu:
		_pad_lalu = Pad.aktif
		if Pad.aktif:
			_msg = "Stik tersambung"
			_msg_col = Color.WHITE
			_msg_t = 1.4
		else:      # layar disentuh atau stiknya putus
			pad1.bersih()
			if not joy_active:
				joy = Vector2.ZERO
	if not Pad.aktif or joy_active:
		return
	pad1.langkah(dt, _bebas())
	joy = pad1.arah

func btn_center(n: String) -> Vector2:
	if Settings.letak.has(n):
		return Settings.letak[n] * size
	var off: Vector2 = SUSUNAN[Settings.susunan][n][0]
	return Vector2(size.x, size.y) - off * k()

func btn_radius(n: String) -> float:
	return float(SUSUNAN[Settings.susunan][n][1]) * k() * besar(n)

func besar(n: String) -> float:
	return Settings.besar.get(n, 1.0)

func pause_rect() -> Rect2:
	var s := 58.0 * k()
	return Rect2(Vector2(size.x - 206.0 * k() - s - 16.0, 16), Vector2(s, s))

## Tombol ganti sudut kamera, di kiri tombol jeda. Hanya di laga dan latihan oper, tempat sudut pilihan dipakai.
func kamera_rect() -> Rect2:
	if game == null or menata or not visible or not game.mode in ["laga", "oper"]:
		return Rect2()
	var pr := pause_rect()
	return Rect2(Vector2(pr.position.x - pr.size.x - 10.0 * k(), 16), pr.size)

var _kam_t := 0.0
var _kam_nama := ""
## Nama sudut yang baru dipilih ditunjukkan sebentar di bawah tombolnya.
func tandai_kamera(nama: String) -> void:
	_kam_nama = nama
	_kam_t = 1.4

## Tombol yang paling dekat dengan jari; kosong kalau tidak ada yang kena.
func tombol_di(pos: Vector2) -> String:
	var pilih := ""
	var dekat := 1.25
	for n in BTN:
		var d := pos.distance_to(btn_center(n)) / btn_radius(n)
		if d < dekat and (n not in ["gocek", "jurus"] or ada_gocek()) and (n != "power" or ada_power() or menata):
			dekat = d
			pilih = n
	return pilih

## Stik mengikuti jempol di separuh layar tempat stiknya ditaruh.
func daerah_stik(pos: Vector2) -> bool:
	var h := joy_home()
	if pos.distance_to(h) < 92.0 * k() * besar("stik") * (1.35 if Settings.stik_diam else 1.0):
		return true
	if Settings.stik_diam:
		return false
	return pos.y > size.y * 0.3 and (pos.x < size.x * 0.48 if h.x < size.x * 0.5 else pos.x > size.x * 0.52)

func joy_home() -> Vector2:
	if Settings.letak.has("stik"):
		return Settings.letak["stik"] * size
	return Vector2(172.0 * k(), size.y - 168.0 * k())

func is_down(n: String) -> bool:
	return _down.get(n, false) or (n == "lari" and pad1.ditekan("lari"))

func held(n: String) -> float:
	if not _down.get(n, false):
		return 0.0
	return _clock - float(_btn_start.get(n, _clock))

func show_msg(t: String, col := Color.WHITE, dur := 2.2) -> void:
	if Mabar.siaran:
		Mabar.kabar("pesan", [t, col, dur])
	_msg = t
	_msg_col = col
	_msg_t = dur

## Spanduk gol turun dari atas layar.
func gol(tim: Dictionary, nama: String, no: int, geledek: bool, cara := "", assist := "") -> void:
	_gol = {"tim": tim, "nama": nama, "no": no, "geledek": geledek, "cara": cara, "assist": assist}
	_gol_t = 0.0

## Bidang gelap menyapu layar; isi ditata ulang di baliknya, lalu bidangnya menyapu keluar.
func tirai(cb: Callable) -> void:
	if Mabar.siaran:
		Mabar.kabar("tirai", [])
	_tirai_cb = cb
	_tirai_t = 0.0

func _process(dt: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	_clock += dt
	_joy_pad(dt)
	for s in _sorot:
		s["u"] += dt
	_sorot = _sorot.filter(func(s) -> bool: return s["u"] < 0.9 and is_instance_valid(s["p"]))
	_msg_t = maxf(0.0, _msg_t - dt)
	_kam_t = maxf(0.0, _kam_t - dt)
	_skor_t = maxf(0.0, _skor_t - dt)
	if _gol_t >= 0.0:
		_gol_t += dt / maxf(0.2, Engine.time_scale)
		if _gol_t > 4.3:
			_gol_t = -1.0
	if _tirai_t >= 0.0:
		_tirai_t += dt
		if _tirai_t > 0.42 and _tirai_cb.is_valid():
			var cb := _tirai_cb
			_tirai_cb = Callable()
			cb.call()
		if _tirai_t > 0.95:
			_tirai_t = -1.0
	if game != null and _skor_lama != game.score:
		_skor_lama = game.score.duplicate()
		_skor_t = 0.6
	if _gocek_idx != -1 and _clock - _gocek_mulai > TAHAN:
		var i := _gocek_idx
		_gocek_idx = -1
		_press("gocek_tahan", i)
	if _jurus_idx != -1 and _clock - _jurus_mulai > TAHAN:
		var j := _jurus_idx
		_jurus_idx = -1
		_press("jurus_tahan", j)
	_fps_t += dt
	if _fps_t > 0.5:
		_fps_t = 0.0
		_fps = Engine.get_frames_per_second()
		_fps_baru = true
	_perbarui_lapis(dt)
	# Lapis utama hanya digambar ulang bila ada yang bergerak atau
	# keadaan diamnya berubah; dulu queue_redraw tanpa syarat tiap
	# bingkai, termasuk saat tidak ada laga sama sekali.
	var tanda := [game.state if game != null else "", size, Settings.nama_pemain,
		Settings.show_fps, Settings.button_scale, menata, _msg_t > 0.0,
		_gol_t >= 0.0, _kam_t > 0.0, _tirai_t >= 0.0, not _sorot.is_empty()]
	if _perlu_gambar_utama() or tanda != _tanda_utama or (Settings.show_fps and _fps_baru):
		_tanda_utama = tanda
		_fps_baru = false
		queue_redraw()

## Yang di lapis utama benar benar bergerak bingkai ini: nama di atas
## kepala mengikuti pemain, bidikan dan tenaga, pesan, gol, tirai,
## ulangan, dan spanduk kartu. Di luar itu gambar lama tetap sah.
func _perlu_gambar_utama() -> bool:
	if game == null:
		return false
	if _tirai_t >= 0.0 or _gol_t >= 0.0 or _msg_t > 0.0 or _kam_t > 0.0:
		return true
	if game.state in ["ulang", "kartu"]:
		return true
	if not _main():
		return false
	if Settings.nama_pemain != 0 or not _sorot.is_empty():
		return true
	if (game.charge >= 0.0 and game.human != null) or game.bidik_aktif():
		return true
	if game.isi[0] > 0.12 and game.human != null:
		return true
	return game.berdua and game.orang2 != null and \
		(game.charge2 >= 0.0 or game.bidik_aktif(1) or game.isi[1] > 0.12)

# Tombol gocek: ketuk, geser ke empat arah, atau tahan. Diputuskan paling lama 0,16 detik sesudah disentuh.
const TAHAN := 0.16
var _gocek_idx := -1
var _gocek_awal := Vector2.ZERO
var _gocek_mulai := 0.0

func _mulai_gocek(idx: int, di: Vector2) -> void:
	_gocek_idx = idx
	_gocek_awal = di
	_gocek_mulai = _clock

func _geser_gocek(d: Vector2) -> void:
	if d.length() < 26.0 * k():
		return
	_gocek_idx = -1
	if absf(d.x) > absf(d.y):
		aksi_tekan.emit("gocek_kanan" if d.x > 0.0 else "gocek_kiri")
	else:
		aksi_tekan.emit("gocek_bawah" if d.y > 0.0 else "gocek_atas")

func _lepas_gocek(idx: int) -> void:
	if idx == _gocek_idx:
		_gocek_idx = -1
		aksi_tekan.emit("gocek")

# Tombol jurus: ketuk Sodok Lewat, tahan Congkel Putar. Diputuskan paling lama 0,16 detik sesudah disentuh.
var _jurus_idx := -1
var _jurus_mulai := 0.0

func _mulai_jurus(idx: int) -> void:
	_jurus_idx = idx
	_jurus_mulai = _clock

func _lepas_jurus(idx: int) -> void:
	if idx == _jurus_idx:
		_jurus_idx = -1
		aksi_tekan.emit("jurus")

func _press(n: String, idx: int) -> void:
	_btn_touch[idx] = n
	_down[n] = true
	_btn_start[n] = _clock
	aksi_tekan.emit(n)

func _release_idx(idx: int) -> void:
	if not _btn_touch.has(idx):
		return
	var n: String = _btn_touch[idx]
	_btn_touch.erase(idx)
	var lama := _clock - float(_btn_start.get(n, _clock))
	_down[n] = false
	aksi_lepas.emit(n, lama)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad(event)
		return
	if menata and not event.is_released():
		return
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		if pakai_ketik() and e.device == InputEvent.DEVICE_ID_EMULATION and (game == null or game.pinggir == null) and not (e.pressed and (pause_rect().grow(10).has_point(e.position) or kamera_rect().grow(10).has_point(e.position) or (game != null and game.state in ["ulang", "kartu"]))):
			return      # klik tetikus bukan jempol
		if e.pressed:
			if pause_rect().grow(10).has_point(e.position):
				jeda_ditekan.emit()
				get_viewport().set_input_as_handled()
				return
			if kamera_rect().grow(10).has_point(e.position) and not menata:
				kamera_ditekan.emit()
				get_viewport().set_input_as_handled()
				return
			if get_tree().paused:
				return
			if game != null and game.state in ["ulang", "kartu"]:
				_lewati()
				get_viewport().set_input_as_handled()
				return
			var melatih: bool = game != null and game.pinggir != null
			if melatih and game.pinggir.papan.sentuh(e.position):
				return
			var n := tombol_di(e.position) if not melatih else ""
			if n == "gocek":
				_mulai_gocek(e.index, e.position)
				return
			if n == "jurus":
				_mulai_jurus(e.index)
				return
			if n != "":
				_press(n, e.index)
				return
			if _joy_touch == -1 and daerah_stik(e.position):
				_joy_touch = e.index
				_joy_center = joy_home() if Settings.stik_diam else e.position
				joy_active = true
				joy = Vector2.ZERO
		else:
			if e.index == _joy_touch:
				_joy_touch = -1
				joy_active = false
				joy = Vector2.ZERO
			_lepas_gocek(e.index)
			_lepas_jurus(e.index)
			_release_idx(e.index)
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == _gocek_idx:
			_geser_gocek(d.position - _gocek_awal)
		if d.index == _joy_touch:
			var r := 100.0 * k() * besar("stik")
			var off := d.position - _joy_center
			if off.length() > r and not Settings.stik_diam:
				_joy_center = d.position - off.normalized() * r
				off = d.position - _joy_center
			var raw := (off / r).limit_length(1.0)
			var m := raw.length()
			# zona mati kecil lalu kurva halus: dorongan kecil untuk jalan, penuh untuk lari
			if m < 0.1:
				joy = Vector2.ZERO
			else:
				var mm := clampf((m - 0.1) / 0.85, 0.0, 1.0)
				joy = raw / m * pow(mm, 1.35)
	elif event is InputEventKey:
		var ke: InputEventKey = event
		if ke.echo:
			return
		var map := {KEY_J: "tendang", KEY_K: "oper", KEY_L: "terobos", KEY_I: "gocek", KEY_SHIFT: "lari", KEY_P: "jurus", KEY_G: "power"}
		if map.has(ke.physical_keycode):
			var n: String = map[ke.physical_keycode]
			var idx := 1000 + int(ke.physical_keycode)
			if ke.pressed and n == "gocek":
				_mulai_gocek(idx, Vector2.ZERO)
			elif ke.pressed and n == "jurus":
				_mulai_jurus(idx)
			elif ke.pressed:
				_press(n, idx)
			else:
				_lepas_gocek(idx)
				_lepas_jurus(idx)
				_release_idx(idx)
		elif ke.pressed and ke.physical_keycode in [KEY_Y, KEY_H, KEY_U, KEY_O]:
			aksi_tekan.emit({KEY_Y: "gocek_atas", KEY_H: "gocek_bawah", KEY_U: "gocek_kiri", KEY_O: "gocek_kanan"}[ke.physical_keycode])
		elif ke.pressed and ke.physical_keycode == KEY_C and _bebas():
			kamera_ditekan.emit()
			get_viewport().set_input_as_handled()
		elif ke.pressed and ke.physical_keycode in [KEY_SPACE, KEY_ENTER] and game != null and game.state in ["ulang", "kartu"] and _bebas():
			_lewati()
			get_viewport().set_input_as_handled()
		elif ke.pressed and ke.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()      # kalau tidak, menu jeda yang baru terbuka langsung ditutup lagi oleh Pad
			jeda_ditekan.emit()

func _text(t: String, pos: Vector2, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, tepi := true) -> void:
	var f := UI.badan(800)
	if tepi:
		_ci.draw_string_outline(f, pos, t, align, w, sz, int(sz * 0.3), Color(UI.TINTA, 0.85 * col.a))
	_ci.draw_string(f, pos, t, align, w, sz, col)

## Lingkaran dan cincin dari satu gambar: puluhan buah terkirim ke kartu grafis dalam sekali gambar.
func _bulat(c: Vector2, r: float, col: Color, petak := 0) -> void:
	var s := r * 256.0 / 248.0
	_ci.draw_texture_rect_region(BULAT, Rect2(c.x - s, c.y - s, s * 2.0, s * 2.0), Rect2((petak % 3) * 256, (petak / 3) * 256, 256, 256), col)

func _cincin(c: Vector2, r: float, col: Color, tebal: float) -> void:
	var luar := r + tebal * 0.5
	var pas := 0
	for i in CINCIN.size():
		if absf(log(tebal / luar / CINCIN[i])) < absf(log(tebal / luar / CINCIN[pas])):
			pas = i
	_bulat(c, luar, col, pas + 1)

func _kotak(r: Rect2, col: Color, radius := 8.0, tepi := 3) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.border_color = UI.TINTA
	sb.set_border_width_all(tepi)
	_ci.draw_style_box(sb, r)

## Bidang miring seperti papan skor siaran televisi.
func _miring(x: float, y: float, w: float, h: float, m: float, col: Color, bawah := Color(0, 0, 0, 0)) -> void:
	var c2 := bawah if bawah.a > 0.0 else col
	_ci.draw_polygon(PackedVector2Array([Vector2(x + m, y), Vector2(x + w + m, y), Vector2(x + w, y + h), Vector2(x, y + h)]), PackedColorArray([col, col, c2, c2]))

## Bidang kaca gelap tembus pandang dengan tepi terang tipis.
func _kaca(r: Rect2, radius: float, col := Color(0.10, 0.14, 0.20, 0.55)) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.border_color = Color(1, 1, 1, 0.38)
	sb.set_border_width_all(2)
	sb.anti_aliasing_size = 1.2
	_ci.draw_style_box(sb, r)

func _tengah(t: String, c: Vector2, sz: int, col: Color, berat := 800) -> void:
	var f := UI.badan(berat)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_ci.draw_string(f, c + Vector2(-w * 0.5, sz * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

# Yang jarang berubah digambar di lapis sendiri dan hanya diperbarui bila perlu: dulu semuanya digambar ulang
# tiap bingkai, dan itu sepertiga dari kerja prosesor selama laga.
var _ci: CanvasItem = self          # tempat menggambar saat ini
var _papan_l: Control               # papan skor, peta, jeda
var _tombol_l: Control              # tombol dan papan pemain
var _stik_l: Control
var _papan_t := 0.0
var _tombol_t := 0.0
var _tanda_tombol := []
var _tanda_stik := []
var _tanda_papan := []

func _lapis(isi: Callable) -> Control:
	var l := Control.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.show_behind_parent = true
	l.draw.connect(func() -> void:
		if game != null:
			_ci = l
			isi.call(k())
			_ci = self)
	add_child(l)
	return l

func _main() -> bool:
	return not game.state in ["goal", "end", "ulang", "kartu", "timeout"] and not menata

func _perbarui_lapis(dt: float) -> void:
	if game == null:
		return
	if _papan_l == null:
		_papan_l = _lapis(func(kk: float) -> void:
			if not game.state in ["end", "ulang"]:
				_papan_skor(kk)
				_peta(kk))
		_stik_l = _lapis(func(kk: float) -> void:
			if _main() and not pakai_pad() and not pakai_ketik():
				_stik(kk * besar("stik")))
		_tombol_l = _lapis(func(kk: float) -> void:
			if _main() and game.pinggir == null:
				_tombol(kk)
				if game.kiperku_dijajal() and game.state != "play":
					_petunjuk_kiper(kk)
				else:
					_pemain(kk))
	_papan_t += dt
	_tombol_t += dt
	if _main() and not pakai_pad() and not pakai_ketik():
		_pudar_t += dt
		if _pudar_t > 0.05:
			_hitung_pudar(_pudar_t)
			_pudar_t = 0.0
		if _kenal == null and KenalTombol.perlu(game.mode):
			_kenal = KenalTombol.new()
		if _kenal != null:
			_kenal.langkah(dt, game)
	_tombol_l.modulate.a = Settings.tembus
	_stik_l.modulate.a = Settings.tembus
	var papan := [game.state, size, Settings.button_scale, game.score.duplicate(), int(game.clock)]
	if papan != _tanda_papan or ((_papan_t > 0.066 or _skor_t > 0.0) and not game.state in ["end", "ulang"]):
		_tanda_papan = papan
		_papan_t = 0.0
		_papan_l.queue_redraw()
	var stik := [_main(), pakai_pad(), pakai_ketik(), size, Settings.button_scale, joy, joy_active, _joy_center]
	if stik != _tanda_stik:
		_tanda_stik = stik
		_stik_l.queue_redraw()
	# sentuhan, ganti pemain, dan pindah bola langsung terlihat; denyut warnanya cukup 20 kali sedetik
	var tombol := [_main(), size, Settings.button_scale, _down.duplicate(), _gocek_idx, _jurus_idx, game.human, game.ball.holder, pad1._turun.size(), pakai_pad(), pakai_ketik(), game.orang2]
	if tombol != _tanda_tombol or (_tombol_t > 0.05 and _main()):
		_tanda_tombol = tombol
		_tombol_t = 0.0
		_tombol_l.queue_redraw()

func _draw() -> void:
	if game == null:
		return
	_ci = self
	var kk := k()
	if _main():
		_nama_kepala(kk)
		_gambar_sorot(kk)
		if game.charge >= 0.0 and game.human != null or game.bidik_aktif():
			_bidikan(kk)
			if game.charge >= 0.0:
				_tenaga(kk, game.charge, "TEMBAK", game.human)
		elif game.isi[0] > 0.12 and game.human != null:
			_tenaga(kk, game.isi[0], "UMPAN" if game.isi_jenis[0] == "p_umpan" else "TEROBOS", game.human)
		if game.berdua and game.orang2 != null:
			if game.charge2 >= 0.0 or game.bidik_aktif(1):
				_bidikan(kk, 1)
			if game.charge2 >= 0.0:
				_tenaga(kk, game.charge2, "TEMBAK", game.orang2)
			elif game.isi[1] > 0.12:
				_tenaga(kk, game.isi[1], "UMPAN" if game.isi_jenis[1] == "p_umpan" else "TEROBOS", game.orang2)
	if _kam_t > 0.0 and kamera_rect().size.x > 0.0:
		var kr := kamera_rect()
		var w := 150.0 * kk
		var r := Rect2(Vector2(kr.get_center().x - w * 0.5, kr.end.y + 8.0 * kk), Vector2(w, 34.0 * kk))
		_kaca(r, 8 * kk)
		_tengah("Kamera " + _kam_nama, r.get_center(), int(18 * kk), Color.WHITE)
	if game.state == "ulang":
		_bingkai_ulangan(kk)
	if game.state == "kartu" and game.kartu.kini.has("arah"):
		_spanduk_kartu(kk)
	else:
		_pesan(kk)
	if Settings.show_fps:
		_text("%d fps   skrip %.0f   fisika %.0f   gpu %.0f ms   gambar %d%%   %s %s" % [_fps, game.lancar.skrip, game.lancar.fisika, game.lancar.gpu, roundi(game.lancar.skala * 100), Jaga.jalur(), RenderingServer.get_video_adapter_name()], Vector2(18, 124 * kk), int(16 * kk), Color(1, 1, 1, 0.8))
	_gambar_tirai()

## Penalti lawan: stik memilih ke mana kiper terbang. Pilihan yang sedang ditahan diberi warna.
func _petunjuk_kiper(kk: float) -> void:
	var vs := get_viewport_rect().size
	var w := 420.0 * kk
	var h := 58.0 * kk
	var r := Rect2((vs.x - w) * 0.5, vs.y - h - 18.0 * kk, w, h)
	_kotak(r, UI.KAIN)
	var ke: float = game.pilihan_kiper()
	for s in [-1.0, 1.0]:
		var c := Vector2(r.position.x + (34.0 * kk if s < 0.0 else w - 34.0 * kk), r.get_center().y)
		var q := 13.0 * kk
		_ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * q, 0), c + Vector2(-s * q * 0.7, -q), c + Vector2(-s * q * 0.7, q)]), UI.CABAI if ke == s else UI.TINTA)
	_text("Tahan stik: arah kiper terbang", Vector2(r.position.x + 62.0 * kk, r.position.y + h * 0.63), int(20 * kk), UI.TINTA, HORIZONTAL_ALIGNMENT_CENTER, w - 124.0 * kk, false)

## Nama melayang di atas kepala, seperti siaran. Pemain yang dikendalikan paling besar dan punya garis tenaga;
## nama lain dilewati bila akan menimpa nama yang sudah tergambar.
func _nama_kepala(kk: float) -> void:
	if Settings.nama_pemain == 0:
		return
	var urut := []
	for p in game.players:
		var aktif: bool = p == game.human or game.berdua and p == game.orang2
		if aktif or Settings.nama_pemain == 3 or (Settings.nama_pemain == 2 and p.team == game.timku):
			var pos: Vector3 = p.get_global_transform_interpolated().origin
			if not game.cam.is_position_behind(pos):
				urut.append([-1.0 if aktif else game.cam.global_position.distance_to(pos), p, pos])
	urut.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var huruf := UI.badan(800)
	var terpakai := []
	for it in urut:
		var p = it[1]
		var aktif: bool = it[0] < 0.0
		var sz := int((18.0 if aktif else 13.0) * kk)
		var t := "%d  %s" % [p.number, p.nama]
		var w := huruf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var c: Vector2 = game.screen_pos(it[2] + Vector3(0, 2.62 if aktif else 2.02, 0))
		var r := Rect2(c.x - w * 0.5 - 4.0 * kk, c.y - sz, w + 8.0 * kk, sz * 1.25)
		var timpa := false
		for q in terpakai:
			timpa = timpa or (q as Rect2).intersects(r)
		if timpa:
			continue
		terpakai.append(r)
		if game.kartu != null and game.kartu.punya_kuning(p):
			_gambar_kartu(Vector2(r.position.x - 3.0 * kk, c.y - sz * 0.36), sz * 0.86, false)
		var a := 1.0 if aktif else 0.86
		_ci.draw_string_outline(huruf, c - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, int(5 * kk), Color(0.04, 0.06, 0.10, 0.75 * a))
		_ci.draw_string(huruf, c - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, (Color("5fe0ff") if p == game.human else Color("ff9a5a")) if aktif and game.berdua else (Color(1, 1, 1, a) if p.team == game.timku else Color(1.0, 0.86, 0.62, a)))
		if aktif:
			var g := 52.0 * kk
			var b := Rect2(c.x - g * 0.5, c.y + 5.0 * kk, g, 4.0 * kk)
			_ci.draw_rect(b.grow(1.0 * kk), Color(0.04, 0.06, 0.10, 0.65))
			_ci.draw_rect(Rect2(b.position, Vector2(g * p.stamina, b.size.y)), Color("4be36a") if p.stamina > 0.35 else Color("ff5a3c"))

func _gambar_sorot(kk: float) -> void:
	for s in _sorot:
		var u: float = s["u"] / 0.9
		var p: Vector2 = game.screen_pos(s["p"].global_position + Vector3(0, 2.1 + 0.5 * u, 0)) - Vector2(0, 34.0 * kk if game.satu != null and s["p"] == game.human else 0.0)
		var col: Color = s["col"]
		col.a = clampf((1.0 - u) * 3.0, 0.0, 1.0)
		var sz := int(26 * kk * (1.0 + 0.5 * maxf(0.0, 1.0 - u * 7.0)))
		_text(s["t"], p - Vector2(150 * kk, 0), sz, col, HORIZONTAL_ALIGNMENT_CENTER, 300 * kk)

func _papan_skor(kk: float) -> void:
	var x := 18.0
	var y := 16.0
	var h := 50.0 * kk
	if game.practice:
		_kotak(Rect2(x, y, 372 * kk, h), UI.KAIN)
		Ikon.draw(_ci, "latihan", Vector2(x + 28 * kk, y + h * 0.5), 32 * kk, UI.CABAI)
		_text(game.drill_text(), Vector2(x + 54 * kk, y + h * 0.66), int(22 * kk), UI.TINTA, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		return
	# [lambang permainan][KODE][skor][KODE], waktu di atasnya
	var lw := 74.0 * kk
	_lambang(Vector2(x + lw * 0.5, y + 38.0 * kk), 37.0 * kk)
	x += lw + 6.0 * kk
	y += 24.0 * kk
	h = 40.0 * kk
	var w := 330.0 * kk
	var m := 14.0 * kk
	var c := maxf(0.0, game.clock)
	_miring(x + 108 * kk, y - 24 * kk, 118 * kk, 24 * kk, m * 0.6, Color(0.09, 0.14, 0.22, 0.92))
	_tengah("%d:%02d" % [int(c) / 60, int(c) % 60], Vector2(x + 146 * kk, y - 12 * kk), int(19 * kk), Color.WHITE)
	_tengah("Babak %d" % game.half if not game.cfg.has("babak") else "Tantangan", Vector2(x + 199 * kk, y - 12 * kk), int(11 * kk), Color(0.78, 0.86, 0.96), 700)
	_miring(x - 7 * kk, y, w + 14 * kk, h, m, Color(0.95, 0.97, 1.0))
	for t in 2:
		var td: Dictionary = game.teams[t]
		var jw: Color = td["jersey"]
		var bx: float = x + (0.0 if t == 0 else 214.0 * kk)
		_miring(bx, y, 116 * kk, h, m, jw.lightened(0.08), jw.darkened(0.22))
		var terang := jw.get_luminance() > 0.55
		_tengah(String(td.get("kode", "")), Vector2(bx + 65 * kk, y + h * 0.5), int(25 * kk), Color("14202f") if terang else Color.WHITE)
	var besar := 1.0 + 0.35 * sin(PI * clampf(_skor_t / 0.6, 0.0, 1.0))
	_tengah("%d - %d" % [game.score[0], game.score[1]], Vector2(x + 172 * kk, y + h * 0.5), int(27 * kk * besar), Color("14202f"))
	# pelanggaran babak ini: lima titik; yang keenam berbuah tendangan 10 meter
	for t in 2:
		for i in game.BATAS_LANGGAR:
			var bx: float = x + (6.0 + i * 20.0 if t == 0 else 316.0 - i * 20.0) * kk
			_miring(bx, y + h + 5.0 * kk, 15.0 * kk, 5.0 * kk, 2.0 * kk, Color("ff5a3c") if game.langgar[t] > i else Color(1, 1, 1, 0.42))
		# kurang orang: hitungan sampai boleh lengkap lagi
		var sisa: int = game.kartu.sisa(t) if game.kartu != null else 0
		if sisa > 0:
			var px: float = x + (2.0 if t == 0 else 254.0) * kk
			_miring(px, y + h + 14.0 * kk, 76.0 * kk, 24.0 * kk, 6.0 * kk, Color(0.09, 0.14, 0.22, 0.92))
			_gambar_kartu(Vector2(px + 17.0 * kk, y + h + 26.0 * kk), 15.0 * kk, true)
			_tengah("%d:%02d" % [sisa / 60, sisa % 60], Vector2(px + 49.0 * kk, y + h + 26.0 * kk), int(15 * kk), Color.WHITE)
	if game.cfg.has("babak"):
		_syarat(kk, Vector2(24.0, y + h + (26.0 if game.kartu == null or game.kartu.sisa(0) + game.kartu.sisa(1) == 0 else 48.0) * kk))
	if game.satu != null:
		_nilai_satu(kk, Vector2(24.0, y + h + (26.0 if game.kartu == null or game.kartu.sisa(0) + game.kartu.sisa(1) == 0 else 48.0) * kk))
	if game.pen_kicks[0] > 0:
		_miring(x + 106 * kk, y + h, 118 * kk, 26 * kk, 8 * kk, UI.KUNYIT)
		_tengah("Penalti %d-%d" % [game.pen[0], game.pen[1]], Vector2(x + 169 * kk, y + h + 13 * kk), int(14 * kk), Color("14202f"))

## Lambang permainan di pojok, seperti lambang siaran.
func _lambang(c: Vector2, r: float) -> void:
	for it in [[1.0, Color(0.95, 0.97, 1.0)], [0.9, Color("0c1c30")]]:
		var q: float = r * it[0]
		_ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -q), c + Vector2(q * 0.95, -q * 0.72), c + Vector2(q * 0.86, q * 0.35), c + Vector2(0, q), c + Vector2(-q * 0.86, q * 0.35), c + Vector2(-q * 0.95, -q * 0.72)]), it[1])
	_miring(c.x - r * 0.86, c.y + r * 0.06, r * 1.62, r * 0.36, r * 0.1, Color("ff6a2a"))
	_tengah("FUTSAL", c + Vector2(0, -r * 0.24), int(r * 0.42), Color.WHITE)
	_tengah("27", c + Vector2(0, r * 0.235), int(r * 0.42), Color.WHITE)

## Tiga syarat bintang babak tantangan dengan kemajuannya.
func _syarat(kk: float, pos: Vector2) -> void:
	var b: Dictionary = Jenjang.isi_babak(game.cfg)
	_ci.draw_style_box(UI.style(Color(UI.TINTA, 0.62), int(10 * kk), 0), Rect2(pos - Vector2(6, 5) * kk, Vector2(262, 9 + 25 * b["syarat"].size()) * kk))
	for i in b["syarat"].size():
		var s: Array = b["syarat"][i]
		var m := Jenjang.maju(s, game.score, game.stats, b["skor"])
		var beres: bool = m[0] >= m[1]
		var c := pos + Vector2(12 * kk, (12 + i * 25) * kk)
		_bulat(c, 12.5 * kk, Color(UI.TINTA, 0.75))
		Ikon.draw(_ci, "bintang", c, 20 * kk, UI.KUNYIT if beres else Color(UI.KAIN, 0.45))
		var t := Jenjang.teks(s)
		if m[1] > 1:
			t += "  %d/%d" % [m[0], m[1]]
		_text(t, c + Vector2(20, 6) * kk, int(16 * kk), UI.KUNYIT if beres else UI.KAIN)

## Karier pemain: nilaimu sejauh ini dan tugas dari pelatih.
func _nilai_satu(kk: float, pos: Vector2) -> void:
	var t: Dictionary = game.satu.tugas
	var n: float = game.satu.nilai()
	var maju: int = mini(game.satu.maju(), int(t.get("sasaran", 0)))
	var beres: bool = not t.is_empty() and maju >= int(t["sasaran"])
	var teks: String = game.satu.Legenda.teks_tugas(t) if not t.is_empty() else ""
	if not beres and int(t.get("sasaran", 1)) > 1:
		teks += "  %d/%d" % [maju, int(t["sasaran"])]
	var lb := maxf(150.0, UI.badan(700).get_string_size(teks, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 84.0)
	_ci.draw_style_box(UI.style(Color(UI.TINTA, 0.62), int(10 * kk), 0), Rect2(pos - Vector2(6, 5) * kk, Vector2(lb, 44) * kk))
	_tengah("%.1f" % n, pos + Vector2(26, 17) * kk, int(25 * kk), UI.DAUN if n >= 7.0 else (UI.CABAI if n < 5.6 else UI.KAIN))
	_text(teks, pos + Vector2(60, 23) * kk, int(16 * kk), UI.KUNYIT if beres else UI.KAIN)

func _peta(kk: float) -> void:
	var pr := pause_rect()
	_kaca(pr, 10 * kk)
	for s in [-1.0, 1.0]:
		_ci.draw_rect(Rect2(pr.get_center() + Vector2(s * 7.5 * kk - 3.5 * kk, -11 * kk), Vector2(7, 22) * kk), Color.WHITE)
	var kr := kamera_rect()
	if kr.size.x > 0.0:
		_kaca(kr, 10 * kk)
		Ikon.draw(_ci, "kamera", kr.get_center(), 34 * kk, Color.WHITE)
	if game.practice and not game.mode in ["oper", "rondo", "santai"]:
		return
	var mm := Rect2(size.x - 206.0 * kk, 16, 188.0 * kk, 96.0 * kk)
	_kaca(mm, 6 * kk, Color(0.10, 0.14, 0.20, 0.5))
	var inner := mm.grow(-6 * kk)
	var gr := Color(1, 1, 1, 0.6)
	_ci.draw_rect(inner, gr, false, 1.5)
	var tg := inner.get_center()
	_ci.draw_line(Vector2(tg.x, inner.position.y), Vector2(tg.x, inner.end.y), gr, 1.5)
	_cincin(tg, inner.size.y * 0.15, gr, 1.5)
	for s in [-1.0, 1.0]:
		var ux := inner.position.x if s < 0.0 else inner.end.x
		_ci.draw_arc(Vector2(ux, tg.y), inner.size.y * 0.34, -PI / 2 if s < 0.0 else PI / 2, PI / 2 if s < 0.0 else PI * 1.5, 24, gr, 1.5, true)
	for p in game.players:
		var mp := _map(inner, p.global_position)
		var pc: Color = game.teams[p.team]["jersey"] if p.role != 0 else game.teams[p.team]["gk"]
		if p == game.oper_target:
			_bulat(mp, 9.0 * kk, Color(0.2, 0.95, 1.0, 0.8))
		var dua: bool = game.berdua and p == game.orang2
		_bulat(mp, 6.4 * kk if p == game.human or dua else 4.8 * kk, UI.KUNYIT if p == game.human else (UI.CABAI if dua else Color(1, 1, 1, 0.85)))
		_bulat(mp, 3.7 * kk, pc)
	_bulat(_map(inner, game.ball.global_position), 3.0 * kk, Color.WHITE)

func _stik(kk: float) -> void:
	var jc := _joy_center if joy_active else joy_home()
	var jr := 92.0 * kk
	_bulat(jc, jr, Color(0.10, 0.14, 0.20, 0.30))
	_cincin(jc, jr, Color(1, 1, 1, 0.55 if joy_active else 0.38), 2.5)
	for i in 4:
		var d := Vector2.RIGHT.rotated(i * PI / 2)
		var o := jc + d * jr * 0.82
		var n := d.orthogonal()
		_ci.draw_colored_polygon(PackedVector2Array([o + d * 8 * kk, o + n * 9 * kk - d * 5 * kk, o - n * 9 * kk - d * 5 * kk]), Color(1, 1, 1, 0.5))
	var kp := jc + joy * jr * 0.72
	_bulat(kp, 40.0 * kk, Color(1, 1, 1, 0.55 if joy_active else 0.36))
	_bulat(kp + Vector2(0, -3 * kk), 33.0 * kk, Color(1, 1, 1, 0.20))
	_cincin(kp, 40.0 * kk, Color(1, 1, 1, 0.7), 2.0)

## Tombol kaca: dasar gelap kebiruan, kilau di atas, tepi terang; warna tombol hanya tipis di dalamnya.
func _kaca_bulat(o: Vector2, r: float, kk: float, col: Color, isi: float, mati := false, tampak := 1.0) -> void:
	var dasar := Color(0.16, 0.24, 0.34, 0.50).lerp(Color(col, 0.92), isi)
	_bulat(o, r, Color(dasar, dasar.a * tampak))
	_bulat(o - Vector2(0, r * 0.10), r * 0.84, Color(1, 1, 1, (0.10 if not mati else 0.03) * tampak))
	_cincin(o, r - 1.5 * kk, Color(1, 1, 1, (0.62 if not mati else 0.25) * tampak), 2.6 * kk)
	_cincin(o, r - 6.0 * kk, Color(1, 1, 1, 0.16 * tampak), 1.5 * kk)

## Ikon besar dengan nama kecil di bawahnya; nama panjang dikecilkan supaya tidak keluar lingkaran.
func _isi_tombol(ikon: String, teks: String, c: Vector2, r: float, fg: Color) -> void:
	Ikon.draw(_ci, ikon, c + Vector2(0, -r * 0.18), r * 0.92, fg)
	var sz := maxi(int(r * 0.29), 11)
	var w := UI.badan(800).get_string_size(teks, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_tengah(teks, c + Vector2(0, r * 0.52), int(sz * minf(1.0, r * 1.62 / maxf(w, 1.0))), fg)

func _petunjuk_pad(kk: float) -> void:
	var bertahan := 0 if game.has_possession(game.timku) or (game.human != null and game.ball.holder == game.human) else 1
	var sk := clampf(size.y / 720.0, 0.75, 1.6)
	var paduan := {}      # selama satu tombol ditahan, tombol lain menampilkan arti kombinasinya
	if bertahan == 0:
		for it in Stik.KOMBINASI:
			if pad1.ditekan(it[0]):
				paduan[it[1]] = PADUAN_TEKS[it[0]][it[1]]
	for f in PAD:
		var c: Vector2 = size - PAD[f] * sk
		var tekan := pad1.ditekan(f)
		if tekan:
			_bulat(c, 25.0 * sk, Color(UI.KUNYIT, 0.55))
		Pad.lambang(_ci, Settings.pad_tombol[f], c, 17.0 * sk)
		var geledek: bool = f == "tembak" and bertahan == 0 and game.geledek_siap(game.timku)
		var teks: String = PAD_TEKS[f][bertahan]
		if game.satu != null and game.ball.holder != game.human:
			teks = ({"oper": "MINTA", "tembak": "MINTA", "umpan": "DEPAN", "terobos": "DEPAN", "ganti": "MINTA"} if bertahan == 0 else {"ganti": ""}).get(f, teks)
		if paduan.has(f):
			teks = paduan[f]
			geledek = false
		_tengah("GELEDEK" if geledek else teks, c + Vector2(0, 27.0 * sk), int(12.0 * sk), UI.CABAI if geledek else (UI.KUNYIT if paduan.has(f) else Color(1, 1, 1, 0.85)))

## Tombol yang sedang menutupi bola atau pemain dibuat tembus supaya permainannya tetap kelihatan.
const PUDAR := 0.26           # bola dan pemain yang dikendalikan
const PUDAR_LAIN := 0.5       # pemain lain
var _pudar := {}
var _pudar_t := 0.0
var _kenal = null

func _hitung_pudar(dt: float) -> void:
	var tempat := []      # [titik di layar, seterang apa tombolnya kalau menutupinya]
	tempat.append([game.screen_pos(game.ball.global_position), PUDAR])
	for p in game.semua:
		var utama: bool = p == game.human or p == game.ball.holder
		for tinggi in [0.1, 0.9, 1.6]:
			tempat.append([game.screen_pos(p.global_position + Vector3(0, tinggi, 0)), PUDAR if utama else PUDAR_LAIN])
	for n in BTN:
		var c := btn_center(n)
		var r := btn_radius(n) * 1.05
		var tuju := 1.0
		if not is_down(n):
			for t in tempat:
				if t[1] < tuju and c.distance_squared_to(t[0]) < r * r:
					tuju = t[1]
		_pudar[n] = move_toward(float(_pudar.get(n, 1.0)), tuju, dt / 0.18)

## Kalimat petunjuk di atas kumpulan tombol, dengan cincin berdenyut di tombol yang dimaksud.
func _petunjuk_kenal(kk: float) -> void:
	var p: Array = KenalTombol.ISI[_kenal.kini]
	var masuk := clampf(minf(_kenal.umur / 0.25, (KenalTombol.LAMA - _kenal.umur) / 0.25), 0.0, 1.0)
	var c := btn_center(p[0])
	var denyut := 0.5 + 0.5 * sin(_clock * 6.0)
	_cincin(c, btn_radius(p[0]) + (7.0 + denyut * 7.0) * kk, Color(UI.KUNYIT, masuk * (0.55 + 0.45 * denyut)), 4.5 * kk)
	var sz := int(22.0 * kk)
	var lebar := UI.badan(700).get_string_size(p[2], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 74.0 * kk
	var atas := size.y
	for n in BTN:
		if (n not in ["gocek", "jurus"] or ada_gocek()) and (n != "power" or ada_power()):
			atas = minf(atas, btn_center(n).y - btn_radius(n))
	var r := Rect2(size.x - lebar - 26.0 * kk, maxf(atas - 74.0 * kk, 96.0 * kk), lebar, 50.0 * kk)
	_kaca(r, 14.0 * kk, Color(0.05, 0.08, 0.13, 0.82 * masuk))
	Ikon.draw(_ci, p[1], Vector2(r.position.x + 30.0 * kk, r.get_center().y), 30.0 * kk, Color(UI.KUNYIT, masuk))
	_tengah(p[2], Vector2(r.position.x + 56.0 * kk + (lebar - 74.0 * kk) * 0.5, r.get_center().y), sz, Color(1, 1, 1, masuk))

func _tombol(kk: float) -> void:
	var ketik := pakai_ketik()
	if pakai_pad() or ketik:      # layar bersih; tombolnya hanya ditunjukkan saat belajar atau kalau diminta
		if not (Settings.petunjuk_tombol or game.mode in ["tutorial", "gocek"]):
			return
		if not ketik:
			_petunjuk_pad(kk)
			return
	var bertahan: bool = game.human != null and game.ball.holder != game.human and not (game.pass_target == game.human and game.state == "play")
	var siap: bool = game.geledek_siap(game.timku)
	var rebut: String = game.nilai_rebut(game.human) if bertahan else ""
	var penalti: bool = game.sedang_penalti()
	var kiperku: bool = game.kiperku_dijajal()
	var lawan = game.ball.holder
	var rawan: bool = bertahan and lawan != null and lawan.team != game.timku and not game.ball.in_hands and \
		game.flat_dist(game.human.global_position, lawan.global_position) < 3.0 and game.dari_belakang(game.human, lawan)
	var sk := clampf(size.y / 720.0, 0.75, 1.6)
	for n in BTN:
		if n in ["gocek", "jurus"] and not ada_gocek():
			continue
		if n == "power" and not ada_power():
			continue
		var c := btn_center(n)
		var r := btn_radius(n)
		var b: Dictionary = BTN[n]
		var tekan: bool = is_down(n) or (n == "gocek" and (_gocek_idx != -1 or is_down("gocek_tahan"))) or (n == "jurus" and (_jurus_idx != -1 or is_down("jurus_tahan")))
		var col: Color = b["col"]
		var fg := Color.WHITE
		var nyala := 0.0      # seberapa tombol berwarna; biasanya kaca bening
		var teks: String = BERTAHAN[n][1] if bertahan and BERTAHAN.has(n) else b["teks"]
		if bertahan and game.satu != null:
			if game.satu.bisa_minta():
				teks = {"oper": "MINTA", "tendang": "MINTA", "terobos": "KE DEPAN"}.get(n, teks)
				nyala = 0.6 if n == "oper" or game.satu.diminta() and n != "lari" else 0.0
			elif n == "oper":
				teks = "BANTU"
		if bertahan and (n == "tendang" or n == "terobos"):
			# tombol memberi tahu kapan rebutan akan berhasil, jadi gagal selalu ada sebabnya
			if game.satu != null and game.satu.bisa_minta():
				pass
			elif n == "tendang" and rebut in ["bersih", "colek"]:
				col = UI.KUNYIT if rebut == "bersih" else Color("f07a1a")
				nyala = 0.85
				_cincin(c, r + (9.0 + 4.0 * sin(_clock * 16.0)) * kk, Color(1, 1, 1, 0.9), 5.0 * kk)
			elif n == "tendang" and rebut == "tertutup":
				teks = "TERTUTUP"
			elif n == "terobos" and rawan:
				teks = "RAWAN"
				col = Color("8a8f8c")
		if not bertahan and game.human != null:
			# tombol memberi tahu gaya apa yang keluar kalau ditekan sekarang
			if n == "gocek":
				if game.human.lintas == "juggling":
					teks = "TAHAN"
				elif game.human.rantai_t > 0.0:
					teks = "LAGI!" if game.human.rantai in [1, 2] else "GOCEK"
			elif game.ball.in_hands:
				teks = {"oper": "LEMPAR", "terobos": "JAUH", "tendang": "TURUNKAN"}.get(n, teks) if game.state != "setpiece" else {"oper": "LEMPAR", "terobos": "JAUH", "tendang": "JAUH"}.get(n, teks)
			elif n == "tendang" and game.human.lintas == "juggling":
				teks = "SALTO"
				nyala = 0.85
		if n == "power" and game.kiper.power[game.timku]:
			teks = "PULANG"
			nyala = 0.85
		var mati: bool = penalti and (n != "tendang" or kiperku)
		if n == "gocek" and ((game.human.gocek_cool > 0.0 and game.human.rantai_t <= 0.0 and game.human.lintas == "") or game.human.stamina < game.NAPAS_GOCEK):
			mati = true
		if n == "jurus" and game.human != null and (game.human.jurus_cool > 0.0 or game.human.stamina < game.NAPAS_SODOK):
			mati = true
			teks = "JEDA" if game.human.jurus_cool > 0.0 else "NAPAS"
		if mati:
			col = Color("6d716f")
			fg = Color(1, 1, 1, 0.4)
		if n == "tendang" and siap and not bertahan:
			col = UI.CABAI.lerp(Color("ff8a00"), 0.5 + 0.5 * sin(_clock * 9.0))
			teks = "GELEDEK"
			nyala = 0.85
		if ketik:
			_tuts(TUTS[n][0], size - TUTS[n][1] * sk, sk, teks, col, nyala, tekan, mati)
			continue
		var turun := Vector2(0, 5 * kk) if tekan else Vector2.ZERO
		var tampak: float = _pudar.get(n, 1.0)
		fg.a *= tampak
		_kaca_bulat(c + turun * 0.4, r, kk, col, maxf(nyala, 0.75 if tekan and not mati else 0.14), mati, tampak)
		_isi_tombol(String(BERTAHAN[n][0]) if bertahan and BERTAHAN.has(n) else String(b["icon"]), teks, c + turun * 0.4, r, fg)
		if game.wants_action_hint() and not mati and (n == "oper" or n == "tendang"):
			var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
			_cincin(c, r + 8 * kk + pulse * 6 * kk, Color(UI.KAIN, 0.5 + 0.4 * pulse), 4.0)
	if _kenal != null and _kenal.kini != "" and not ketik:
		_petunjuk_kenal(kk)
	# semangat warga mengelilingi tombol tembak
	var ct := btn_center("tendang")
	var rt := btn_radius("tendang") + 11 * kk
	if ketik:
		ct = size - (TUTS["tendang"][1] + Vector2(0, 78)) * sk      # di atas huruf J, supaya tidak menutupinya
		rt = 22.0 * sk
	if game.mode == "laga":
		_cincin(ct, rt, Color(0.08, 0.12, 0.18, 0.5), 8.0 * kk)
		if game.semangat[game.timku] > 0.01:
			# sesudah geledek terpakai, sorakan tetap menambah napas pemain
			_ci.draw_arc(ct, rt, -PI / 2, -PI / 2 + TAU * game.semangat[game.timku], 64, Color("ffb21a") if not game.geledek_pakai[game.timku] else Color("3ecf6e"), 5.0 * kk, true)

## Satu tuts papan ketik; fungsinya tertulis di kartu gelap yang sama supaya terbaca di lantai terang.
func _tuts(huruf: String, c: Vector2, sk: float, teks: String, col: Color, nyala: float, tekan: bool, mati: bool) -> void:
	var kartu := Rect2(c - Vector2(40, 34) * sk, Vector2(80, 68) * sk)
	_kotak(kartu, Color(0.05, 0.08, 0.13, 0.66), 10.0 * sk, 0)
	var u := Vector2(38.0 if huruf.length() == 1 else 62.0, 34.0) * sk
	var o := c + Vector2(0, (-10.0 + (2.0 if tekan else 0.0)) * sk)
	if not tekan:
		_kotak(Rect2(o - u * 0.5 + Vector2(0, 3.5 * sk), u), Color(1, 1, 1, 0.28), 7.0 * sk, 0)
	_kotak(Rect2(o - u * 0.5, u), Color("e9edf3").lerp(col, maxf(nyala, 0.9 if tekan and not mati else 0.0)) * Color(1, 1, 1, 0.35 if mati else 1.0), 7.0 * sk, 0)
	_tengah(huruf, o, int(19.0 * sk), Color("141a24") if nyala < 0.5 and not tekan else Color.WHITE)
	_tengah(teks, c + Vector2(0, 21.0 * sk), int((12.0 if teks.length() < 9 else 10.5) * sk), Color(1, 1, 1, 0.45 if mati else 1.0))

## Bilah tenaga melengkung di sisi pemain, dengan angka persennya.
func _tenaga(kk: float, isi: float, nama: String, siapa) -> void:
	var p: Vector3 = siapa.get_global_transform_interpolated().origin
	var bawah: Vector2 = game.screen_pos(p)
	var atas: Vector2 = game.screen_pos(p + Vector3(0, 1.9, 0))
	var j := maxf(bawah.distance_to(atas) * 0.95, 62.0 * kk)
	var c := (bawah + atas) * 0.5 + Vector2(j * 0.42, 0)
	var a0 := PI * 0.76          # ujung bawah
	var a1 := PI * 1.24          # ujung atas
	_ci.draw_arc(c, j, a0 - 0.03, a1 + 0.03, 28, Color(1, 1, 1, 0.92), 16.0 * kk, true)
	_ci.draw_arc(c, j, a0, a1, 28, Color(0.12, 0.16, 0.22), 12.0 * kk, true)
	var n := 24
	for i in n:
		var u := float(i) / n
		if u >= isi:
			break
		var col := Color("ffd23a").lerp(Color("ff4a2a"), u)
		_ci.draw_arc(c, j, lerpf(a0, a1, u), lerpf(a0, a1, minf(u + 1.05 / n, isi)), 3, col, 12.0 * kk)
	# lewat garis ini tembakan melambung di atas mistar
	var g := Vector2.from_angle(lerpf(a0, a1, 0.93))
	if nama == "TEMBAK":
		_ci.draw_line(c + g * (j - 8.0 * kk), c + g * (j + 8.0 * kk), Color.WHITE, 3.0 * kk, true)
	var tp := c + Vector2(-j - 60.0 * kk, 0)
	_tengah(nama, tp + Vector2(0, -2.0 * kk), int(17 * kk), Color.WHITE)
	_tengah("%d%%" % int(clampf(isi, 0.0, 1.0) * 100.0), tp + Vector2(0, 20.0 * kk), int(20 * kk), Color("ffd23a") if isi < 0.93 else Color("ff5a3c"))

## Titik jatuh tembakan di mulut gawang: kiri kanan mengikuti stik, tinggi mengikuti tenaga.
## siapa: pengendali pemilik penanda ini; di mabar bidikan tamu tidak digambar di layar tuan rumah.
func _bidikan(kk: float, siapa := 0) -> void:
	var t: Vector3 = game.titik_bidik(siapa)
	if game.cam.is_position_behind(t):
		return
	var p: Vector2 = game.screen_pos(t)
	if not get_viewport_rect().has_point(p):
		return
	var masuk: bool = t.y < game.GOAL_H - 0.1 and absf(t.z) < game.GOAL_HW - 0.1
	var col: Color = UI.KUNYIT if masuk else UI.CABAI
	_cincin(p, 15.0 * kk, UI.TINTA, 8.0 * kk)
	_cincin(p, 15.0 * kk, col, 4.0 * kk)
	_bulat(p, 4.0 * kk, col)
	if game.bidik_aktif(siapa) and (game.charge if siapa == 0 else game.charge2) < 0.0:
		_tengah("Geser stik untuk membidik, tahan TEMBAK untuk tenaga", Vector2(size.x * 0.5, size.y - 118.0 * kk), int(19 * kk), Color.WHITE)

func _pemain(kk: float) -> void:
	if game.berdua and game.orang2 != null:
		_kartu_orang(kk, game.human, -160.0, UI.KUNYIT)
		_kartu_orang(kk, game.orang2, 160.0, UI.CABAI)
	else:
		_kartu_orang(kk, game.human, 0.0, Color(1, 1, 1, 0.75))

func _kartu_orang(kk: float, orang, geser: float, tepi: Color) -> void:
	if orang == null:
		return
	var sw := 214.0 * kk
	var sp := Rect2(size.x * 0.5 - sw * 0.5 + (30.0 + geser) * kk, size.y - 58.0 * kk, sw, 42.0 * kk)
	var nm: String = orang.nama if orang.nama != "" else ROLE_NAMES[orang.role]
	_kaca(sp, 5 * kk, Color(0.09, 0.14, 0.22, 0.78))
	var fr := Rect2(sp.position + Vector2(-62, -18) * kk, Vector2(60, 60) * kk)
	if not _wajah.has(orang):
		var w := Potret.new()
		w.visible = false
		add_child(w)
		w.pasang(orang.kit, orang.benih)
		_wajah[orang] = w
	Potret.lukis(_ci, fr, _wajah[orang].gambar, game.teams[orang.team]["jersey"], false, tepi)
	_tengah("%d  %s" % [orang.number, nm.to_upper()], sp.get_center() - Vector2(0, 5 * kk), int(17 * kk), Color.WHITE)
	var bar := Rect2(sp.position + Vector2(8, 32) * kk, Vector2(sw - 16 * kk, 4 * kk))
	if game.kartu != null and game.kartu.punya_kuning(orang):
		_gambar_kartu(sp.position + Vector2(sw - 14.0 * kk, 15.0 * kk), 19.0 * kk, false)
	_ci.draw_rect(bar, Color(1, 1, 1, 0.2))
	_ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * orang.stamina, bar.size.y)), Color("ff5a3c").lerp(Color("ffc02e"), clampf(orang.stamina * 2.0, 0.0, 1.0)))

func _pesan(kk: float) -> void:
	if _gol_t >= 0.0:
		var t := _gol_t
		var masuk := 1.0 - pow(1.0 - clampf(t / 0.45, 0.0, 1.0), 3.0)
		var pantul := sin(clampf((t - 0.35) / 0.5, 0.0, 1.0) * PI * 2.0) * 10.0 * (1.0 - clampf((t - 0.35) / 0.5, 0.0, 1.0))
		var keluar := pow(clampf((t - 3.8) / 0.5, 0.0, 1.0), 2.0)
		var w := 620.0 * kk
		var h := 178.0 * kk
		var y := lerpf(-h - 60.0, 74.0 * kk, masuk) + pantul - keluar * (h + 160.0 * kk)
		var r := Rect2((size.x - w) * 0.5, y, w, h)
		var tim: Dictionary = _gol["tim"]
		UI.gambar_spanduk(self, r, UI.KAIN, 12.0 * kk, 0.0 if Settings.kurangi_gerak else _clock * 3.0, 200.0 * kk)
		UI.tulis_judul(self, "GOL!" if not _gol["geledek"] else "GOL GELEDEK!", Vector2(r.position.x, y + (112.0 if not _gol["geledek"] else 98.0) * kk), w, int((96 if not _gol["geledek"] else 58) * kk), UI.KUNYIT if (tim["jersey"] as Color).get_luminance() > 0.6 else tim["jersey"])
		var bawah := "%d  %s   ·   %s" % [_gol["no"], _gol["nama"], String(_gol["cara"]).capitalize() if _gol["cara"] != "" and not _gol["geledek"] else tim["nama"]]
		if String(_gol.get("assist", "")) != "":
			bawah += "   ·   Umpan %s" % _gol["assist"]
		var sz_bawah := int(25 * kk)
		var lebar_bawah := UI.badan(800).get_string_size(bawah, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_bawah).x
		if lebar_bawah > w - 36.0 * kk:
			sz_bawah = maxi(12, int(sz_bawah * (w - 36.0 * kk) / lebar_bawah))
		_text(bawah, Vector2(r.position.x, y + 158 * kk), sz_bawah, UI.TINTA, HORIZONTAL_ALIGNMENT_CENTER, w, false)
	elif _msg_t > 0.0:
		var a := clampf(_msg_t / 0.3, 0.0, 1.0)
		var sz := int((58 if _msg.length() > 9 else 84) * kk)
		UI.tulis_judul(self, _msg, Vector2(0, size.y * 0.36), size.x, sz, Color(_msg_col, a), Color(UI.TINTA, a))

## Kartu kecil: kuning atau merah, sedikit miring.
func _gambar_kartu(c: Vector2, tinggi: float, merah: bool) -> void:
	var w := tinggi * 0.68
	_ci.draw_set_transform(c, 0.14)
	var r := Rect2(-w * 0.5, -tinggi * 0.5, w, tinggi)
	_ci.draw_rect(r.grow(maxf(1.0, tinggi * 0.07)), Color(0.04, 0.06, 0.10, 0.7))
	_ci.draw_rect(r, Color("e0182d") if merah else Color("ffd21a"))
	_ci.draw_set_transform(Vector2.ZERO)

## Siapa yang kena kartu dan sebabnya, selama wasit memperlihatkannya.
func _spanduk_kartu(kk: float) -> void:
	var d: Dictionary = game.kartu.kini
	var p = d["p"]
	var t: float = game.state_t - game.kartu.SOROT
	var masuk := 1.0 - pow(1.0 - clampf((t - 0.35) / 0.35, 0.0, 1.0), 3.0)
	var w := 560.0 * kk
	var h := 92.0 * kk
	var r := Rect2((size.x - w) * 0.5, lerpf(size.y + 10.0, size.y - h - 34.0 * kk, masuk), w, h)
	var tim: Dictionary = game.teams[p.team]
	_miring(r.position.x, r.position.y, w, h, 20.0 * kk, Color(0.07, 0.11, 0.18, 0.94))
	_miring(r.position.x - 12.0 * kk, r.position.y, 12.0 * kk, h, 20.0 * kk, tim["jersey"])
	var y := r.get_center().y
	var x := r.position.x + 62.0 * kk
	if d["jenis"] == "kedua":
		_gambar_kartu(Vector2(x - 9.0 * kk, y), 50.0 * kk, false)
		if t > 2.4:
			_gambar_kartu(Vector2(x + 11.0 * kk, y + 3.0 * kk), 50.0 * kk, true)
	else:
		_gambar_kartu(Vector2(x, y), 54.0 * kk, d["jenis"] == "merah")
	var nm: String = p.nama if p.nama != "" else ROLE_NAMES[p.role]
	var tx := r.position.x + 112.0 * kk
	_text("%d  %s" % [p.number, nm.to_upper()], Vector2(tx, y - 4.0 * kk), int(29 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, w - 130.0 * kk, false)
	_text(d["alasan"], Vector2(tx, y + 27.0 * kk), int(19 * kk), Color(0.80, 0.87, 0.96), HORIZONTAL_ALIGNMENT_LEFT, w - 130.0 * kk, false)

## Pita gelap atas bawah, tanda ulangan, dan nama pencetak gol.
func _bingkai_ulangan(kk: float) -> void:
	var h := 58.0 * kk
	for y in [0.0, size.y - h]:
		draw_rect(Rect2(0, y, size.x, h), Color(UI.TINTA, 0.85))
	draw_circle(Vector2(38 * kk, h * 0.5), 9.0 * kk, Color(UI.CABAI, 0.55 + 0.45 * sin(_clock * 5.0)))
	_text("Ulangan", Vector2(58 * kk, h * 0.5 + 9 * kk), int(24 * kk), Color.WHITE)
	var c = game.celebrate_p
	var nm: String = game.ulangan.nama_pencetak()
	if nm == "" and c != null:
		nm = "%d  %s" % [c.number, c.nama]
	if nm != "":
		_text(nm, Vector2(0, size.y - h * 0.5 + 9 * kk), int(24 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_text("Ketuk untuk lewati", Vector2(0, h * 0.5 + 8 * kk), int(19 * kk), Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 30 * kk)

## Peralihan siaran: bidang gelap bertepi miring menyapu dari kiri, logo sekejap di tengah, lalu menyapu keluar ke kanan.
func _gambar_tirai() -> void:
	if _tirai_t < 0.0:
		return
	var miring := size.y * 0.32
	var jauh := size.x + miring + 90.0
	var a := clampf(_tirai_t / 0.32, 0.0, 1.0)
	var b := clampf((_tirai_t - 0.54) / 0.34, 0.0, 1.0)
	var depan := jauh * (1.0 - pow(1.0 - a, 2.6))      # letak tepi depan dan belakang di sisi atas layar
	var belakang := jauh * b * b * (3.0 - 2.0 * b)
	if belakang >= jauh:
		return
	var tebal := size.y * 0.018
	_bidang_miring(belakang, depan, miring, UI.TINTA)
	if b <= 0.0:
		_bidang_miring(depan - tebal * 5.0, depan - tebal * 2.2, miring, Color("12304a"))
		_bidang_miring(depan - tebal, depan, miring, UI.KUNYIT)
	else:
		_bidang_miring(belakang + tebal * 2.2, belakang + tebal * 5.0, miring, Color("12304a"))
		_bidang_miring(belakang, belakang + tebal, miring, UI.KUNYIT)
	var terang := smoothstep(0.16, 0.30, _tirai_t) * (1.0 - smoothstep(0.52, 0.62, _tirai_t))
	if terang > 0.0:
		var l := size.y * 0.62 * lerpf(0.94, 1.0, smoothstep(0.16, 0.6, _tirai_t))
		var t := l * LOGO_GAME.get_height() / LOGO_GAME.get_width()
		_ci.draw_texture_rect(LOGO_GAME, Rect2((size.x - l) * 0.5, (size.y - t) * 0.5, l, t), false, Color(1, 1, 1, terang))

## Bidang dari x1 ke x2 (diukur di sisi atas layar) yang tepinya condong ke kiri bawah.
func _bidang_miring(x1: float, x2: float, miring: float, warna: Color) -> void:
	if x2 - x1 < 0.5:
		return
	# tepi kiri yang belum bergerak ditarik jauh ke luar layar, supaya sudut kiri bawah ikut tertutup
	var kiri := x1 if x1 > 0.0 else -miring
	_ci.draw_colored_polygon(PackedVector2Array([Vector2(kiri, 0), Vector2(x2, 0), Vector2(x2 - miring, size.y), Vector2(kiri - miring, size.y)]), warna)

func _map(r: Rect2, p: Vector3) -> Vector2:
	return Vector2(r.position.x + (p.x + 20.0) / 40.0 * r.size.x, r.position.y + (p.z + 10.0) / 20.0 * r.size.y)
