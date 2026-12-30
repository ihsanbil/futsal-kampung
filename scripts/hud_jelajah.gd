extends "res://scripts/hud.gd"
## Tampilan Jelajah Kampung: stik kiri, tiga tombol kanan, ucapan warga, papan obrolan, dan jeda.
## Kotak alat gambarnya (kaca, lingkaran, ikon, tulisan) memakai yang sudah ada di hud.gd.

const Perjalanan = preload("res://scripts/perjalanan.gd")
const Roda = preload("res://scripts/roda_tas.gd")
const Peta = preload("res://scripts/peta.gd")
const Sepeda = preload("res://scripts/sepeda.gd")
const LETAK := {"bola": [Vector2(102, 212), 58.0], "bicara": [Vector2(222, 112), 54.0], "lari": [Vector2(88, 84), 50.0], "tas": [Vector2(232, 232), 42.0]}
const MERAH := Color("e3262e")
const HIJAU := Color("1b9a45")
const KUNING := Color("ffc21a")
const ONLINE := Color("7fd6ff")       # nama dan titik pemain online
const IKON_UJIAN := {"juggling": "bola", "oper": "oper", "tembok": "latihan", "giring": "gocek"}
const IKON_PILIH := {"lanjut": "chat", "ujian": "main", "es": "es", "dadah": "keluar", "tutup": "kembali", "tantang": "bola", "ribut": "kepal", "mundur": "kembali", "naskah": "main", "naskah_lewat": "lewati", "misi_ulang": "ulang", "misi_batal": "keluar", "angkot": "angkot"}
## Susunannya seperti GTA V: A lari, Y naik dan bicara, B/X/R2 memukul dan menendang, L1 roda tas, R3 kamera ke belakang badan.
const STIK_JALAN := {JOY_BUTTON_A: "lari", JOY_BUTTON_RIGHT_SHOULDER: "lari", JOY_BUTTON_X: "bola", JOY_BUTTON_B: "bola", JOY_BUTTON_Y: "bicara", JOY_BUTTON_LEFT_SHOULDER: "tas"}
const TUTS_JALAN := {KEY_F: "bicara", KEY_E: "bicara", KEY_K: "bicara", KEY_J: "bola", KEY_SPACE: "bola", KEY_SHIFT: "lari", KEY_Q: "tas", KEY_TAB: "tas", KEY_T: "tas"}
const LAMBANG_PAD := {"bola": "X", "bicara": "Y", "lari": "A", "tas": "LB"}
const LAMBANG_TUTS := {"bola": "Klik", "bicara": "F", "lari": "Shift", "tas": "Tab"}
const PEKA := [["pelan", 0.6], ["sedang", 1.0], ["cepat", 1.6]]

var roda                        # roda_tas.gd
var peta                        # peta.gd: radar dan peta besar
var angka := 0                  # sentuhan juggling
var angka_t := 0.0
var _geser := -1                # jari yang memutar kamera
var _tetikus := false
var _kiri_tahan := false
var _lapis_tata: CanvasLayer = null
var _kenal_t := 40.0            # selama ini semua petunjuk tombol ditampilkan (stik dan papan ketik)
var _judul := ""
var _judul_kecil := ""
var _judul_t := 0.0
var _hitam := 0.0
var _hitam_ke := 0.0
var _hitam_cb := Callable()
var _papan: Control = null      # obrolan atau jeda
var _sentil := ""
var _sentil_t := 0.0
var _ketuk_t := 0.0
var _ucap_akhir := {}           # warga -> ucapannya, tetap tertulis selagi gelembungnya menutup
var _gelembung := {}            # warga -> pegas gelembung ucapannya
var _angkat := {}               # warga -> naiknya gelembung supaya tidak menutupi gelembung orang yang lebih dekat
var _pg := {}                   # pegas tombol dan angka: nama -> [nilai, laju]
var _rupa_t := {}               # ikon tombol yang terakhir digambar, supaya pergantiannya terasa
var _awal := Vector2.ZERO       # tempat jari mulai menahan tombol TAS
var _koin_tampil := -1.0
var _ketik: Tween = null
var _teks_papan: Label = null

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	peta = Peta.new()
	peta.hud = self
	add_child(peta)
	roda = Roda.new()
	roda.hud = self
	add_child(roda)

func _exit_tree() -> void:
	PC.pegang = false

## Dengan sentuhan pojok kiri bawah dipakai jempol, jadi radarnya di atas; dengan stik dan komputer di bawah.
func radar_bawah() -> bool:
	return Pad.aktif or Settings.pc

func teks_di(ci: CanvasItem, t: String, pos: Vector2, sz: int, col: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, tepi := true) -> void:
	var f := UI.badan(800)
	if tepi:
		ci.draw_string_outline(f, pos, t, al, w, sz, int(sz * 0.3), Color(UI.TINTA, 0.85 * col.a))
	ci.draw_string(f, pos, t, al, w, sz, col)

func teks_tengah(ci: CanvasItem, t: String, c: Vector2, sz: int, col: Color, tepi := true) -> void:
	var w := UI.badan(800).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	teks_di(ci, t, c + Vector2(-w * 0.5, sz * 0.36), sz, col, -1.0, HORIZONTAL_ALIGNMENT_LEFT, tepi)

func btn_center(n: String) -> Vector2:
	return Settings.letak["j_" + n] * size if Settings.letak.has("j_" + n) else size - (LETAK[n][0] as Vector2) * k()

func btn_radius(n: String) -> float:
	return float(LETAK[n][1]) * k() * besar("j_" + n)

func joy_home() -> Vector2:
	return Settings.letak["j_stik"] * size if Settings.letak.has("j_stik") else super()

func pause_rect() -> Rect2:
	var s := 58.0 * k()
	return Rect2(Vector2(size.x - s - 18.0, 16), Vector2(s, s))

func is_down(n: String) -> bool:
	return _down.get(n, false)

func ada(n: String) -> bool:
	match game.sikap():
		"ribut":
			return n != "tas"
		"naik":
			return n != "tas"
		"ujian":
			return n == "bola" and (game.ujian.jenis == "juggling" or game.ball.holder == game.me or game.flat_dist(game.me.global_position, game.ball.global_position) > 3.0) \
				or n == "lari" and game.ujian.jenis != "juggling"
	match n:
		"bicara":
			return game.ngobrol == null and game.sasaran() != null
		"bola":
			return game.di_tas or game.ball.holder == game.me or game.flat_dist(game.me.global_position, game.ball.global_position) > 9.0
	return true

## Ikon, tulisan, dan warna satu tombol menurut keadaan.
func rupa_tombol(n: String) -> Array:
	if n == "tas":      # masih digambar sebentar selagi mengecil, juga saat naik sepeda atau berantem
		return ["tas", "TAS", Color("5b4a8c")]
	if game.sikap() == "ribut":
		return {"bola": ["kepal", "PUKUL", MERAH], "bicara": ["sepatu", "TENDANG", Color("d9730d")], "lari": ["perisai", "TANGKIS", Color("2f74c0")]}[n]
	if n == "bicara" and game.sikap() == "naik" and game.ditunggu() != null:
		return ["chat", "BICARA", KUNING]
	if game.sikap() == "naik":
		return {"bola": ["lonceng", "BEL", KUNING], "bicara": ["kembali", "TURUN", HIJAU], "lari": ["lari", "NGEBUT", Color("2f74c0")]}[n]
	match n:
		"lari":
			return ["lari", "LARI", KUNING]
		"bola":
			if game.sikap() == "ujian" and game.ujian.jenis == "juggling":
				return ["bola", "KETUK", HIJAU]
			return ["bola", "KELUARKAN" if game.di_tas else ("TENDANG" if game.ball.holder == game.me else "AMBIL"), MERAH]
	var p = game.sasaran()
	if p is Sepeda:
		return ["sepeda", "NAIK", HIJAU]
	if p != null and game.menunggu(p):
		return ["chat", "BICARA", KUNING]
	if p != null and p.jenis == "online":
		return ["teman", "SAPA", Color("1f7fb8")]
	if p != null and p.jenis == "penantang":
		return ["main", "TANTANG", HIJAU]
	if p != null and p.jenis == "preman" and Perjalanan.dihadang():
		return ["kepal", "HADAPI", MERAH]
	return ["chat", "NGOBROL", HIJAU]

## Nilai yang bergerak seperti pegas; tiap nama punya pegasnya sendiri.
func _ayun(n: String, ke: float, dt: float, kaku := 420.0, redam := 22.0) -> void:
	var p: Vector2 = _pg.get(n, Vector2(ke, 0.0))
	var q := ceili(dt / 0.01)
	for i in q:
		p = Roda._pegas(p, ke, kaku, redam, dt / q)
	_pg[n] = p

func _nilai(n: String, bawaan := 0.0) -> float:
	return (_pg[n] as Vector2).x if _pg.has(n) else bawaan

func _colek(n: String, laju: float) -> void:
	var p: Vector2 = _pg.get(n, Vector2.ZERO)
	_pg[n] = Vector2(p.x, laju if not Settings.kurangi_gerak else 0.0)

func pesan(besar_: String, kecil := "") -> void:
	_judul = besar_
	_judul_kecil = kecil
	_judul_t = 4.0

## Kata pendek yang lewat: "Tepat!", "Kena!", "Habis napas".
func sentil(t: String) -> void:
	_sentil = t
	_sentil_t = 0.8

func ketuk_benar() -> void:
	_ketuk_t = 0.25
	_colek("tekan_bola", 9.0)

func set_angka(n: int) -> void:
	angka = n
	angka_t = 1.4
	_colek("angka", 7.0)

## Layar menggelap sebentar, lalu cb dipanggil saat gelap penuh.
func gelap(cb: Callable) -> void:
	_hitam_ke = 1.0
	_hitam_cb = cb

func terang() -> void:
	_hitam = 1.0
	_hitam_ke = 0.0

func _process(dt: float) -> void:
	dt = minf(dt / maxf(0.02, Engine.time_scale), 0.1)      # tampilan tidak ikut melambat
	_clock += dt
	_judul_t = maxf(0.0, _judul_t - dt)
	angka_t = maxf(0.0, angka_t - dt)
	_sentil_t = maxf(0.0, _sentil_t - dt)
	_ketuk_t = maxf(0.0, _ketuk_t - dt)
	if _papan == null and game.sikap() == "jalan":
		_kenal_t = maxf(0.0, _kenal_t - dt)
	PC.pegang = Settings.pc and not Pad.aktif and _papan == null and not roda.terbuka and not peta.besar and not get_tree().paused \
		and game.laga == null and is_visible_in_tree() and get_window().has_focus()
	_hitam = move_toward(_hitam, _hitam_ke, dt * 3.2)
	if _hitam >= 1.0 and _hitam_cb.is_valid():
		var cb := _hitam_cb
		_hitam_cb = Callable()
		cb.call()
	if Pad.aktif and _joy_touch == -1:
		var a := Vector2(Input.get_joy_axis(Pad.alat(), JOY_AXIS_LEFT_X), Input.get_joy_axis(Pad.alat(), JOY_AXIS_LEFT_Y))
		var m := a.length()
		joy = a / m * clampf((m - 0.18) / 0.78, 0.0, 1.0) if m > 0.18 else Vector2.ZERO
		var b := Vector2(Input.get_joy_axis(Pad.alat(), JOY_AXIS_RIGHT_X), Input.get_joy_axis(Pad.alat(), JOY_AXIS_RIGHT_Y))
		if roda.terbuka:
			var v := a if a.length() > b.length() else b
			if v.length() > 0.45:
				roda.arah(v)
			joy = Vector2.ZERO
		elif b.length() > 0.2 and not get_tree().paused:
			game.putar_kamera(Vector2(b.x * 2.6, b.y * 1.4) * dt * Settings.peka)
	elif _joy_touch == -1:
		var a := Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		joy = a.normalized() if a != Vector2.ZERO else Vector2.ZERO
		if roda.terbuka:
			roda.arah(joy)
			joy = Vector2.ZERO
	for p in game.orang:
		if p.bicara != "":
			_ucap_akhir[p] = p.bicara
		var g: Vector2 = _gelembung.get(p, Vector2.ZERO)
		if p.bicara != "" and p.visible and game.ngobrol == null:
			_gelembung[p] = Roda._pegas(g, 1.0, 380.0, 24.0, minf(dt, 0.03))
		else:
			_gelembung[p] = Vector2(move_toward(g.x, 0.0, dt * 6.0), 0.0)
	for n in LETAK:
		var tampil: bool = _papan == null and ada(n)
		_ayun("ada_" + n, 1.0 if tampil else 0.0, dt, 460.0, 27.0 if tampil else 42.0)
		_ayun("tekan_" + n, 1.0 if is_down(n) else 0.0, dt, 700.0, 26.0)
		if tampil:
			var ik: String = rupa_tombol(n)[0]
			if _rupa_t.get(n, ik) != ik:
				_colek("tekan_" + n, -11.0)
			_rupa_t[n] = ik
	_ayun("judul", 1.0 if _judul_t > 0.45 else 0.0, dt, 260.0, 21.0)
	_ayun("angka", 1.0, dt, 520.0, 20.0)
	_ayun("koin", 1.0, dt, 480.0, 20.0)
	_ayun("kartu", 1.0 if _papan == null and game.sikap() == "jalan" else 0.0, dt, 300.0, 26.0)
	if _koin_tampil < 0.0:
		_koin_tampil = Data.koin
	if roundi(_koin_tampil) != Data.koin:
		var tadi := roundi(_koin_tampil)
		_koin_tampil = lerpf(_koin_tampil, Data.koin, 1.0 - exp(-dt * 7.0))
		if absf(_koin_tampil - Data.koin) < 0.6:
			_koin_tampil = Data.koin
		if tadi != roundi(_koin_tampil) and absf(_nilai("koin", 1.0) - 1.0) < 0.04:
			_colek("koin", 5.0)
	queue_redraw()

# ------------------------------------------------------------------ masukan
func _input(e: InputEvent) -> void:
	if not visible or menata:
		return
	if peta.masukan(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadButton:
		if e.pressed and e.button_index == JOY_BUTTON_START:
			jeda_ditekan.emit()
			get_viewport().set_input_as_handled()
		elif e.pressed and e.button_index == JOY_BUTTON_BACK:
			game.buka_peta()
		elif e.pressed and e.button_index == JOY_BUTTON_RIGHT_STICK and _papan == null:
			game.arahkan_kamera(game.me.facing)
		elif roda.terbuka and not roda.tahan:
			if e.pressed and e.button_index in [JOY_BUTTON_A, JOY_BUTTON_LEFT_SHOULDER]:
				if roda.pilih >= 0:
					roda.ambil()
				elif e.button_index != JOY_BUTTON_A:
					roda.tutup()
			elif e.pressed and e.button_index == JOY_BUTTON_B:
				roda.mundur()
		elif _papan == null and STIK_JALAN.has(e.button_index) and (not roda.terbuka or not e.pressed):
			_ubah(STIK_JALAN[e.button_index], e.pressed)
		return
	if e is InputEventJoypadMotion:
		if e.axis == JOY_AXIS_TRIGGER_RIGHT and _papan == null and not roda.terbuka and absf(e.axis_value - 0.45) > 0.1:
			_ubah("bola", e.axis_value > 0.45)
		elif e.axis == JOY_AXIS_TRIGGER_LEFT and _papan == null and absf(e.axis_value - 0.45) > 0.1:      # L2 menangkis
			if _kiri_tahan != (e.axis_value > 0.45) and (_kiri_tahan or game.sikap() == "ribut"):
				_kiri_tahan = not _kiri_tahan
				_ubah("lari", _kiri_tahan)
		return
	if e is InputEventKey and not e.echo:
		if e.pressed and e.physical_keycode == KEY_M:
			game.buka_peta()
		elif e.pressed and e.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if roda.terbuka:
				roda.mundur()
			elif _papan != null and _papan.has_meta("mundur"):
				_papan.get_meta("mundur").call()
			else:
				jeda_ditekan.emit()
		elif roda.terbuka and not roda.tahan:
			if e.pressed and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E, KEY_F, KEY_J, KEY_T, KEY_Q, KEY_TAB]:
				if roda.pilih >= 0:
					roda.ambil()
				else:
					roda.tutup()
		elif _papan == null and TUTS_JALAN.has(e.physical_keycode) and (not roda.terbuka or not e.pressed):
			_ubah(TUTS_JALAN[e.physical_keycode], e.pressed)
		return
	if PC.pegang:
		if e is InputEventMouseMotion:
			game.putar_kamera(e.relative * 0.0028 * Settings.peka)
			return
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_LEFT:
				_ubah("bola", e.pressed)
			elif e.button_index == MOUSE_BUTTON_RIGHT and (game.sikap() == "ribut" or not e.pressed):
				_ubah("lari", e.pressed)
			return
		if (e is InputEventScreenTouch or e is InputEventScreenDrag) and e.device == InputEvent.DEVICE_ID_EMULATION:
			return      # klik yang sama, sudah diterima di atas
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		_tetikus = e.pressed
		return
	if e is InputEventMouseMotion and roda.terbuka:
		if Settings.pc and _btn_touch.is_empty():
			roda.tetikus(e.position)
		return
	if e is InputEventMouseMotion and _tetikus:
		game.putar_kamera(e.relative * 0.005)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if pause_rect().grow(10).has_point(e.position):
				get_viewport().set_input_as_handled()
				jeda_ditekan.emit()
				return
			if _papan != null or get_tree().paused:
				return
			if roda.terbuka and Settings.pc and _btn_touch.is_empty():      # tombolnya ditahan di papan ketik, pilihannya diklik
				roda.tahan = false
			if roda.terbuka and not roda.tahan:
				roda.sentuh(e.position, true)
				_btn_touch[e.index] = "roda"
				return
			if not roda.terbuka and peta.kotak_radar().grow(6).has_point(e.position) and game.sikap() == "jalan":
				game.buka_peta()
				return
			for n in LETAK:
				if ada(n) and not roda.terbuka and e.position.distance_to(btn_center(n)) < btn_radius(n) * 1.25:
					_btn_touch[e.index] = n
					_awal = e.position
					_ubah(n, true)
					return
			if e.position.x < size.x * 0.48 and _joy_touch == -1:
				_joy_touch = e.index
				_joy_center = e.position
				joy_active = true
				joy = Vector2.ZERO
			elif _geser == -1:
				_geser = e.index
		else:
			if e.index == _joy_touch:
				_joy_touch = -1
				joy_active = false
				joy = Vector2.ZERO
			if e.index == _geser:
				_geser = -1
			if _btn_touch.get(e.index, "") == "roda":
				_btn_touch.erase(e.index)
				roda.sentuh(e.position, false)
			elif _btn_touch.has(e.index):
				_ubah(_btn_touch[e.index], false)
				_btn_touch.erase(e.index)
	elif e is InputEventScreenDrag:
		if roda.terbuka and _btn_touch.get(e.index, "") == "tas":
			roda.arah((e.position - _awal) / (74.0 * k()), true)
		elif roda.terbuka and _btn_touch.get(e.index, "") == "roda":
			roda.geser(e.position)
		elif e.index == _geser and _papan == null:
			game.putar_kamera(e.relative * 0.0052 * Settings.peka * 720.0 / maxf(size.y, 1.0))
		elif e.index == _joy_touch:
			var r := 100.0 * k()
			var off: Vector2 = e.position - _joy_center
			if off.length() > r:
				_joy_center = e.position - off.normalized() * r
				off = e.position - _joy_center
			var m := off.length() / r
			joy = off.normalized() * clampf((m - 0.1) / 0.85, 0.0, 1.0) if m > 0.1 else Vector2.ZERO

func _ubah(n: String, tekan: bool) -> void:
	if tekan == bool(_down.get(n, false)):
		return
	_down[n] = tekan
	if tekan:
		_btn_start[n] = _clock
		aksi_tekan.emit(n)
	else:
		aksi_lepas.emit(n, _clock - float(_btn_start.get(n, _clock)))
		if n == "tas":
			roda.lepas()

func _lepas_semua() -> void:
	roda.tutup()
	for n in LETAK:
		_ubah(n, false)
	_btn_touch.clear()
	_joy_touch = -1
	_geser = -1
	joy_active = false
	joy = Vector2.ZERO

# ------------------------------------------------------------------ papan
## seketika: papan berikutnya langsung menggantikan, tidak perlu menutup pelan.
func _tutup_papan(seketika := false) -> void:
	roda.tutup()
	if _papan == null:
		return
	var p := _papan
	_papan = null
	_teks_papan = null
	p.remove_from_group("lapis")
	for b in p.find_children("*", "Button", true, false):
		b.remove_from_group("pilihan")
		b.disabled = true
	if seketika or Settings.kurangi_gerak or not is_inside_tree():
		p.queue_free()
		return
	var tw := _gerak(p).set_parallel()
	tw.tween_property(p, "modulate:a", 0.0, 0.13)
	tw.tween_property(p, "scale", Vector2(0.95, 0.95), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(p.queue_free)

## Tween papan berjalan menurut waktu nyata, walau dunianya sedang melambat atau dijeda.
func _gerak(p: Node) -> Tween:
	return p.create_tween().set_ignore_time_scale(true)

func dialog(nama: String, teks: String, pil: Array) -> void:
	var lanjutan: bool = _papan != null and String(_papan.get_meta("orang", "")) == nama
	_tutup_papan(nama != "")
	if nama == "":
		return
	_lepas_semua()
	var p := PanelContainer.new()
	p.set_meta("orang", nama)
	p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.13, 0.90), 16, 22))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_tulis(nama, 20, UI.KUNYIT, 800))
	var l := _tulis(teks, 25, Color.WHITE, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(680.0, size.x - 120.0)
	_teks_papan = l
	v.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	for i in pil.size():
		h.add_child(_tombol_papan(pil[i][0], i == 0, game.pilih.bind(pil[i][1]), IKON_PILIH.get(pil[i][1], "")))
	# papannya bisa diketuk: teksnya langsung penuh
	p.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and _ketik != null and _ketik.is_running():
			_ketik.custom_step(10.0))
	_pasang_papan(p, 0.94, lanjutan)
	if not Settings.kurangi_gerak:
		l.visible_ratio = 0.0
		_ketik = _gerak(p)
		_ketik.tween_property(l, "visible_ratio", 1.0, clampf(teks.length() * 0.018, 0.25, 1.4))

func papan_jeda(buka: bool) -> void:
	var ulang := _papan != null and buka
	_tutup_papan(ulang)
	if not buka:
		return
	_lepas_semua()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.13, 0.94), 16, 28))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(_tulis("Perjalananmu", 28, Color.WHITE, 800))
	v.add_child(_tulis(Perjalanan.tujuan(), 20, Color(1, 0.88, 0.5), 700))
	v.add_child(_daftar_bab())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	h.add_child(_tombol_papan("Lanjut", true, func() -> void: game.toggle_pause(), "main"))
	if game.misi != null:
		h.add_child(_tombol_papan("Tinggalkan misi", false, func() -> void:
			game.toggle_pause()
			game.misi.batal(), "keluar"))
	h.add_child(_tombol_papan("Peta", false, func() -> void: game.buka_peta(), "peta"))
	h.add_child(_tombol_papan("Ke menu", false, func() -> void: game.pulang(), "rumah"))
	h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	if not pakai_pad():
		h.add_child(_tombol_papan("Letak tombol", false, menata_tombol, "atur"))
	h.add_child(_tombol_papan("Darah: %s" % ("nyala" if Settings.darah else "mati"), false, func() -> void:
		Settings.darah = not Settings.darah
		Settings.save_settings()
		game.set_darah(game.darah_muka)
		papan_jeda(true), "mata" if Settings.darah else "mata_tutup"))
	if Online.sudah_masuk():
		h.add_child(_tombol_papan("Online: %s" % (("%d pemain" % game.online.banyak() if game.online.tersambung else "menyambung") if Settings.kampung_online else "mati"), false, func() -> void:
			game.online.set_nyala(not Settings.kampung_online)
			papan_jeda(true), "teman"))
	h.add_child(_tombol_papan("Kamera: %s" % _peka()[0], false, func() -> void:
		var i := PEKA.find(_peka())
		Settings.peka = PEKA[(i + 1) % PEKA.size()][1]
		Settings.save_settings()
		papan_jeda(true), "kamera"))
	_pasang_papan(p, 0.5, ulang)

func _peka() -> Array:
	for p in PEKA:
		if absf(p[1] - Settings.peka) < 0.05:
			return p
	return PEKA[1]

## Menggeser dan mengubah ukuran tombol di atas permainannya.
func menata_tombol() -> void:
	if menata or _papan == null:
		return
	menata = true
	_papan.visible = false
	_lapis_tata = CanvasLayer.new()
	_lapis_tata.layer = 20
	_lapis_tata.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_lapis_tata)
	var t = load("res://scripts/tata_jelajah.gd").new()
	_lapis_tata.add_child(t)
	t.selesai.connect(selesai_menata)

func selesai_menata() -> void:
	if not menata:
		return
	menata = false
	_lapis_tata.queue_free()
	if _papan != null:
		_papan.visible = true

## Enam bab: yang lewat, yang sedang dijalani, dan yang masih terkunci, dengan bajunya.
func _daftar_bab() -> Control:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 8)
	for i in Perjalanan.BAB.size():
		var kini: bool = i == Perjalanan.bab()
		var lewat: bool = i < Perjalanan.bab()
		var w := Color.WHITE if kini else (Color("7fdc9a") if lewat else Color(1, 1, 1, 0.42))
		var a := HBoxContainer.new()
		a.add_theme_constant_override("separation", 10)
		a.set_meta("baris", true)
		a.add_child(UI.icon("cek" if lewat else ("main" if kini else "kunci"), 24, w))
		a.add_child(_tulis("Bab %d: %s" % [i + 1, Perjalanan.BAB[i]["nama"]], 20, w, 800 if kini else 600))
		g.add_child(a)
		g.add_child(_tulis("tamat" if lewat else ("lawan %d dari 5, ujian %d dari 4" % [Perjalanan.laga() + 1, Perjalanan.ujian().size()] if kini else "terkunci"), 18, w, 600))
		g.add_child(_tulis("Hadiah: %s" % Perjalanan.BAJU[i + 1].to_lower(), 18, w, 600))
	return g

## lanjutan: papan yang sama berganti isi, jadi hanya berdenyut kecil.
func _pasang_papan(p: Control, bawah: float, lanjutan := false) -> void:
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.add_to_group("lapis")
	p.set_meta("mundur", func() -> void: game.toggle_pause())
	add_child(p)
	_papan = p
	_judul_t = minf(_judul_t, 0.25)      # judul besar tidak menumpuk di balik papan
	p.reset_size()
	var s := p.get_combined_minimum_size()
	p.position = Vector2((size.x - s.x) * 0.5, (size.y - s.y) * bawah)
	p.pivot_offset = Vector2(s.x * 0.5, s.y * bawah)
	if Settings.kurangi_gerak:
		return
	var tw := _gerak(p).set_parallel()
	if lanjutan:
		tw.tween_property(p, "scale", Vector2.ONE, 0.26).from(Vector2(0.975, 0.975)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		p.modulate.a = 0.0
		tw.tween_property(p, "modulate:a", 1.0, 0.12)
		tw.tween_property(p, "scale", Vector2.ONE, 0.34).from(Vector2(0.86, 0.86)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# isinya menyusul satu per satu: baris daftar dulu, lalu tombolnya
	var i := 0
	for b in p.find_children("*", "", true, false):
		if b is Button or b.has_meta("baris"):
			b.modulate.a = 0.0
			b.set_meta("lahir", true)
			var t := _gerak(b).set_parallel()
			t.tween_property(b, "modulate:a", 1.0, 0.12).set_delay(0.05 + 0.05 * i)
			t.tween_method(_membal.bind(b), 0.0, 1.0, 0.34).set_delay(0.05 + 0.05 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			i += 1

func _membal(u: float, b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	b.scale = Vector2.ONE * lerpf(0.72, 1.0, u)

func _sb(w: Color, sudut: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = w
	sb.set_corner_radius_all(sudut)
	sb.set_content_margin_all(pad)
	sb.border_color = Color(1, 1, 1, 0.16)
	sb.set_border_width_all(2)
	return sb

func _tulis(t: String, sz: int, w: Color, tebal: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UI.badan(tebal))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", w)
	return l

func _tombol_papan(t: String, utama: bool, cb: Callable, ikon := "") -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("pilihan")
	b.custom_minimum_size = Vector2(190, 58)
	b.add_theme_font_override("font", UI.badan(800))
	b.add_theme_font_size_override("font_size", 21)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var w := HIJAU if utama else Color(1, 1, 1, 0.12)
		var sb := _sb(w if s in ["normal", "disabled"] else w.lightened(0.12), 10, 14)
		if ikon != "":
			sb.content_margin_left = 50.0
			sb.content_margin_right = 20.0
		b.add_theme_stylebox_override(s, sb)
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(s, Color.WHITE)
	if ikon != "":
		var i: Control = UI.icon(ikon, 28, Color.WHITE)
		i.size = Vector2(28, 28)
		i.position = Vector2(15, 15)
		b.add_child(i)
	UI.kenyal(b)
	b.pressed.connect(cb)
	return b

# ------------------------------------------------------------------ gambar
func _draw() -> void:
	if game == null:
		return
	_ci = self
	var kk := k()
	if _papan == null:
		_susun_gelembung(kk)
		for p in game.orang:
			if game.sikap() == "ribut":
				break
			if (_gelembung.get(p, Vector2.ZERO) as Vector2).x > 0.02 or p.visible and (p == game.terdekat() or p.jenis == "online"):
				_ucapan(p, kk)
			elif p.visible and game.sikap() == "jalan" and _penting(p):
				_tanda_seru(p, kk)
		if game.sikap() == "ribut":
			_gambar_ribut(kk)
	var pr := pause_rect()
	if not pakai_pad() and not menata:
		_kaca(pr, 10 * kk)
	for s in [-1.0, 1.0] if not pakai_pad() and not menata else []:
		draw_rect(Rect2(pr.get_center() + Vector2(s * 7.5 * kk - 3.5 * kk, -11 * kk), Vector2(7, 22) * kk), Color.WHITE)
	_koin(kk)
	if game.sikap() == "ujian":
		_gambar_ujian(kk)
	if game.misi != null and _papan == null and game.sikap() in ["jalan", "naik"]:
		_gambar_misi(kk)
	if _papan == null and not Pad.aktif and not Settings.pc:
		_stik(kk)
	if pakai_pad() and _papan == null:
		_petunjuk(kk)
	if not menata:
		_tombol3(kk)
	if angka_t > 0.0:
		var m := _nilai("angka", 1.0)
		var c := Vector2(size.x * 0.5, size.y * 0.24)
		draw_set_transform(c, 0.06 * (m - 1.0) * (1.0 if angka % 2 == 0 else -1.0), Vector2.ONE * m)
		_tengah("%dx" % angka, Vector2.ZERO, int(54 * kk), Color(1, 1, 1, clampf(angka_t * 2.0, 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO)
	var u0 := _nilai("judul")
	if u0 > 0.02 and _judul != "":
		var a := clampf(u0, 0.0, 1.0)
		var c := Vector2(size.x * 0.5, size.y * 0.2)
		draw_set_transform(c, 0.0, Vector2.ONE * lerpf(0.7, 1.0, u0))
		_text(_judul, Vector2(-size.x * 0.5, 0), int(46 * kk), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		draw_set_transform(Vector2.ZERO)
		var a2 := smoothstep(0.55, 1.0, u0)
		_text(_judul_kecil, c + Vector2(-size.x * 0.5, (34 + 14.0 * (1.0 - a2)) * kk), int(21 * kk), Color(1, 1, 1, a2), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if _sentil_t > 0.0:
		var u := 1.0 - _sentil_t / 0.8
		_tengah(_sentil, Vector2(size.x * 0.5, size.y * (0.36 - 0.05 * u)), int(38 * kk * (1.0 + 0.25 * maxf(0.0, 1.0 - u * 5.0))), Color(1, 0.86, 0.3, clampf(_sentil_t * 4.0, 0.0, 1.0)))
	if _hitam > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, smoothstep(0.0, 1.0, _hitam)))

## Koin di kanan atas, di sebelah tombol jeda, seperti uang di GTA V.
func _koin(kk: float) -> void:
	var t := UI.ribuan(roundi(_koin_tampil) if _koin_tampil >= 0.0 else Data.koin)
	var lb := UI.badan(800).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * kk)).x + 54 * kk
	var o := Vector2(pause_rect().position.x - lb - 12 * kk, 16 + 8 * kk)
	_kaca(Rect2(o, Vector2(lb, 42 * kk)), 21 * kk)
	var m := _nilai("koin", 1.0)
	_bulat(o + Vector2(22, 21) * kk, 12 * kk * m, KUNING)
	_cincin(o + Vector2(22, 21) * kk, 8 * kk * m, Color("a86d00"), 2 * kk)
	_text(t, o + Vector2(41, 28) * kk, int(20 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)

## Dengan stik dan papan ketik layarnya bersih: hanya tulisan kecil di kanan bawah untuk yang bisa dilakukan sekarang.
## Yang selalu ada (bola, tas, lari) hanya ditunjukkan di awal.
func _petunjuk(kk: float) -> void:
	var y := size.y - 34.0 * kk
	var f := UI.badan(700)
	var sz := int(20 * kk)
	for n in ["lari", "tas", "bola", "bicara"]:
		if roda.visible or not ada(n) or _ketuk_juggling() or game.sikap() == "jalan" and n != "bicara" and _kenal_t <= 0.0 and not Settings.petunjuk_tombol:
			continue
		var t: String = String(rupa_tombol(n)[1]).capitalize()
		var h: String = LAMBANG_TUTS[n]
		var lh := 34.0 * kk if Pad.aktif else maxf(34.0 * kk, f.get_string_size(h, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 18 * kk)
		var lt := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var x := size.x - 26.0 * kk - lh
		_kaca(Rect2(x - lt - 26 * kk, y - 21 * kk, lt + lh + 34 * kk, 42 * kk), 12 * kk)
		_text(t, Vector2(x - lt - 10 * kk, y + 7 * kk), sz, Color.WHITE if n != "bicara" else Color(1, 0.9, 0.55), HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
		if Pad.aktif:
			Pad.lambang(self, LAMBANG_PAD[n], Vector2(x + 17 * kk, y), 15.0 * kk)
		else:
			var r := Rect2(x, y - 15 * kk, lh, 30 * kk)
			draw_style_box(_sb(Color(1, 1, 1, 0.93), int(7 * kk), 0), r)
			draw_string(f, Vector2(x, y + 7 * kk), h, HORIZONTAL_ALIGNMENT_CENTER, lh, sz, Color("16202b"))
		y -= 48.0 * kk

func _ketuk_juggling() -> bool:
	return game.sikap() == "ujian" and game.ujian.jenis == "juggling"

func _tombol3(kk: float) -> void:
	for n in LETAK:
		if pakai_pad() and not (n == "bola" and _ketuk_juggling()):
			continue
		var muncul := _nilai("ada_" + n)
		if muncul < 0.2 or roda.visible and n != "tas" or not _rupa_t.has(n) or not ada(n) and _papan == null and muncul < 0.3:
			continue
		var c := btn_center(n)
		var t0 := clampf(_nilai("tekan_" + n), -0.6, 1.3)
		var r := btn_radius(n) * muncul * (1.0 - 0.09 * t0)
		var isi := rupa_tombol(n)
		_kaca_bulat(c, r, kk, isi[2], lerpf(0.42, 0.74, clampf(t0, 0.0, 1.0)))
		_isi_tombol(isi[0], isi[1], c, r, Color.WHITE)
		if n == "bola" and game.sikap() == "ujian" and game.ujian.jenis == "juggling":
			# lingkaran menyusut; begitu menempel di tombol, itu saatnya mengetuk
			var t: float = clampf(game.ujian.berikut() / 0.6, 0.0, 1.0)
			_cincin(c, r * (1.0 + 0.85 * t), Color(1, 1, 1, 0.9 - 0.5 * t), 5.0 * kk)
			if _ketuk_t > 0.0:
				_cincin(c, r * (1.0 + (0.25 - _ketuk_t) * 2.4), Color(0.4, 1.0, 0.6, _ketuk_t * 4.0), 8.0 * kk)
		if Pad.aktif:
			Pad.lambang(self, LAMBANG_PAD[n], c + Vector2(-r * 0.78, -r * 0.78), 17.0 * kk)

## Tujuan misi di bawah tengah, seperti teks tujuan di GTA: satu kalimat, hitungannya, dan sisa waktu.
func _gambar_misi(kk: float) -> void:
	var m = game.misi
	var t: String = m.teks()
	if t == "":
		return
	var h: String = m.hitungan()
	var sz := int(22 * kk)
	var f := UI.badan(700)
	var lt := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var lh := f.get_string_size(h, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 16 * kk if h != "" else 0.0
	var waktu: String = ""
	if m.sisa >= 0.0:
		waktu = "%d:%02d" % [int(m.sisa) / 60, int(m.sisa) % 60]
	var lw := f.get_string_size("0:00", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 16 * kk if waktu != "" else 0.0
	var lb := lt + lh + lw + 36 * kk
	var a := Rect2((size.x - lb) * 0.5, size.y - 62 * kk, lb, 42 * kk)
	_kaca(a, 12 * kk)
	var x := a.position.x + 18 * kk
	var y := a.position.y + 29 * kk
	_text(t, Vector2(x, y), sz, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
	if h != "":
		_text(h, Vector2(x + lt + 16 * kk, y), sz, KUNING, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
	if waktu != "":
		var w := Color("ff6a5a") if m.sisa < 10.0 else Color(1, 1, 1, 0.85)
		_text(waktu, Vector2(x + lt + lh + 16 * kk, y), sz, w, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
		draw_rect(Rect2(a.position + Vector2(14 * kk, 38 * kk), Vector2((lb - 28 * kk) * clampf(m.sisa / m.penuh, 0.0, 1.0), 2.5 * kk)), w)
	if m.L.get("j") == "ikuti":      # mata: seberapa curiga orang yang diikuti
		var c := Vector2(size.x * 0.5, a.position.y - 26 * kk)
		_bulat(c, 17 * kk, Color(0.05, 0.07, 0.1, 0.7))
		Ikon.draw(self, "mata" if m.curiga > 0.05 else "mata_tutup", c, 22 * kk, Color.WHITE.lerp(MERAH.lightened(0.25), m.curiga))
		if m.curiga > 0.02:
			draw_arc(c, 20 * kk, -PI * 0.5, -PI * 0.5 + TAU * m.curiga, 40, MERAH.lightened(0.2), 4.0 * kk, true)

func _gambar_ujian(kk: float) -> void:
	var u = game.ujian
	var n := int(u.soal["n"])
	var lb := 340.0 * kk
	var x := (size.x - lb) * 0.5
	_kaca(Rect2(x, 18, lb, 84 * kk), 14 * kk)
	_text(u.judul(), Vector2(x + 18 * kk, 18 + 31 * kk), int(22 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
	_text("%d/%d" % [u.maju, n], Vector2(x, 18 + 31 * kk), int(22 * kk), KUNING, HORIZONTAL_ALIGNMENT_RIGHT, lb - 18 * kk, false)
	var penuh := Rect2(x + 18 * kk, 18 + 45 * kk, lb - 36 * kk, 9 * kk)
	draw_rect(penuh, Color(1, 1, 1, 0.18))
	draw_rect(Rect2(penuh.position, Vector2(penuh.size.x * u.maju / float(n), penuh.size.y)), Color("3ecf6c"))
	if u.jenis != "juggling":
		var w := clampf(u.sisa / float(u.soal["detik"]), 0.0, 1.0)
		var r2 := Rect2(penuh.position + Vector2(0, 17 * kk), Vector2(penuh.size.x * w, 5 * kk))
		draw_rect(r2, Color("ff5a4d") if w < 0.3 else Color(1, 1, 1, 0.75))

## Yang punya urusan denganmu: ujian yang belum lulus, lawan yang menunggu, atau preman yang menghadang.
func _penting(p) -> bool:
	if p.jenis == "online":
		return false
	if game.misi != null:
		return game.misi.menunggu(p)
	var m := Perjalanan.misi()
	if not m.is_empty() and m["dari"] == p.nama:
		return p.hadir
	if p.jenis == "preman":
		return Perjalanan.dihadang()
	if p.jenis == "penantang":
		return m.is_empty() and not Perjalanan.dihadang() and not Perjalanan.terkunci()
	return p.ujian != "" and not Perjalanan.tamat() and not Perjalanan.ujian().has(p.ujian) and not (p.ujian in ["tembok", "giring"] and Perjalanan.dihadang())

func _tanda_seru(p, kk: float) -> void:
	var di: Vector3 = p.get_global_transform_interpolated().origin + Vector3(0, 2.12 * p.ukuran, 0)
	var j: float = di.distance_to(game.cam.global_position)
	if game.cam.is_position_behind(di) or j > 42.0:
		return
	var c: Vector2 = game.cam.unproject_position(di) + Vector2(0, -6.0 - 4.0 * absf(sin(_clock * 3.0))) * kk
	var r := kk * clampf(90.0 / maxf(j, 1.0), 9.0, 19.0)
	_bulat(c, r, MERAH if p.jenis == "preman" else KUNING)
	var w := Color.WHITE if p.jenis == "preman" else UI.TINTA
	draw_rect(Rect2(c + Vector2(-0.13, -0.6) * r, Vector2(0.26, 0.7) * r), w)
	draw_circle(c + Vector2(0, 0.42) * r, 0.17 * r, w)

## Tenaga kita di bawah tengah, tenaga lawan di atas kepalanya, dan tanda ancang-ancang.
func _gambar_ribut(kk: float) -> void:
	var lb := 380.0 * kk
	var x := (size.x - lb) * 0.5
	var y := size.y - 62.0 * kk
	_kaca(Rect2(x - 12 * kk, y - 12 * kk, lb + 24 * kk, 50 * kk), 12 * kk)
	draw_rect(Rect2(x, y, lb, 14 * kk), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(x, y, lb * clampf(game.tenaga / 100.0, 0.0, 1.0), 14 * kk), Color("ff4b3e") if game.tenaga < 30.0 else Color("3ecf6c"))
	draw_rect(Rect2(x, y + 19 * kk, lb, 6 * kk), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(x, y + 19 * kk, lb * clampf(game.ribut.napas / 100.0, 0.0, 1.0), 6 * kk), Color("57b6ff"))
	for p in game.ribut.lawan:
		if p.kalah:
			continue
		var di: Vector3 = p.get_global_transform_interpolated().origin + Vector3(0, 1.98, 0)
		if game.cam.is_position_behind(di):
			continue
		var c: Vector2 = game.cam.unproject_position(di)
		var w := 120.0 * kk
		draw_rect(Rect2(c.x - w * 0.5 - 2, c.y - 2, w + 4, 9 * kk + 4), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(c.x - w * 0.5, c.y, w * clampf(p.hp / p.hp_penuh, 0.0, 1.0), 9 * kk), Color("ff5a4d"))
		_tengah(p.nama, c + Vector2(0, -14 * kk), int(17 * kk), Color.WHITE)
		if not p.serang.is_empty():
			var bahaya: bool = p.serang["klip"] == "dorong_kaki"
			var t: float = clampf(p.serang["t"] / p.serang["lama"], 0.0, 1.0)
			var q := c + Vector2(0, -48 * kk)
			var wr := MERAH if bahaya else KUNING
			_bulat(q, 17 * kk, wr)
			_cincin(q, (17 + 20 * t) * kk, Color(wr, 0.9), 4 * kk)
			Ikon.draw(self, "lari" if bahaya else "perisai", q, 21 * kk, Color.WHITE if bahaya else UI.TINTA)

func _atas_kepala(p) -> Vector3:
	return p.get_global_transform_interpolated().origin + Vector3(0, 1.98 * p.ukuran, 0)

func _skala_ucapan(di: Vector3, kk: float) -> float:
	return kk * clampf(7.0 / maxf(di.distance_to(game.cam.global_position), 1.0), 0.62, 1.12)

func _kotak_ucapan(isi: String, c: Vector2, sk: float, a: float) -> Rect2:
	var lb := UI.badan(700).get_string_size(isi, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * sk)).x
	var kt := Rect2(c.x - lb * 0.5 - 15 * sk, c.y - 44 * sk - 8.0 * a * sk, lb + 30 * sk, 40 * sk)
	kt.position.x = clampf(kt.position.x, 10.0, size.x - kt.size.x - 10.0)
	return kt

## Yang paling dekat tetap di tempatnya; gelembung di belakangnya naik ke atas yang sudah ada, pelan-pelan supaya tidak melompat.
func _susun_gelembung(kk: float) -> void:
	var isi := []
	for p in _gelembung:
		if is_instance_valid(p) and (_gelembung[p] as Vector2).x > 0.02:
			var di: Vector3 = _atas_kepala(p)
			if not game.cam.is_position_behind(di):
				isi.append([di.distance_squared_to(game.cam.global_position), p, _kotak_ucapan(_ucap_akhir.get(p, ""), game.cam.unproject_position(di), _skala_ucapan(di, kk), 1.0)])
	isi.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	var dt := minf(get_process_delta_time(), 0.05)
	var baru := {}
	var ada: Array[Rect2] = []
	for it in isi:
		var kt: Rect2 = it[2]
		for lagi in ada.size():
			for r in ada:
				if kt.grow(4.0 * kk).intersects(r):
					kt.position.y = r.position.y - kt.size.y - 6.0 * kk
		if kt.position.y < 8.0:      # sudah mentok di atas layar
			kt.position.y = 8.0
		ada.append(kt)
		var tuju: float = (it[2] as Rect2).position.y - kt.position.y
		baru[it[1]] = lerpf(_angkat.get(it[1], tuju), maxf(tuju, 0.0), 1.0 - exp(-12.0 * dt))
	_angkat = baru

## Nama kecil di atas kepala yang terdekat, dan gelembung kalau ia sedang bicara.
func _ucapan(p, kk: float) -> void:
	var di: Vector3 = _atas_kepala(p)
	if game.cam.is_position_behind(di):
		return
	var c: Vector2 = game.cam.unproject_position(di)
	var sk := _skala_ucapan(di, kk)
	var pg: float = (_gelembung.get(p, Vector2.ZERO) as Vector2).x
	var a := clampf(pg * 1.3, 0.0, 1.0)
	if a > 0.02:
		var isi: String = _ucap_akhir.get(p, "")
		var f := UI.badan(700)
		var sz := int(20 * sk)
		var kt := _kotak_ucapan(isi, c, sk, a)
		var naik: float = _angkat.get(p, 0.0)
		kt.position.y -= naik
		draw_set_transform(c, 0.0, Vector2.ONE * lerpf(0.35, 1.0, pg))      # membal dari ekornya
		kt.position -= c
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.95 * a)
		sb.set_corner_radius_all(int(20 * sk))
		sb.shadow_color = Color(0, 0, 0, 0.22 * a)
		sb.shadow_size = int(5 * sk)
		draw_style_box(sb, kt)
		draw_colored_polygon(PackedVector2Array([Vector2(-8 * sk, kt.end.y - 1), Vector2(8 * sk, kt.end.y - 1), Vector2(0, kt.end.y + 9 * sk + naik)]), Color(1, 1, 1, 0.95 * a))
		draw_string(f, kt.position + Vector2(15 * sk, 27 * sk), isi, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(UI.TINTA, a))
		draw_set_transform(Vector2.ZERO)
	elif p.jenis == "online" or p == game.terdekat() and game.sikap() == "jalan":
		_tengah(p.nama, c + Vector2(0, -10 * sk), int(19 * sk), ONLINE if p.jenis == "online" else Color(1, 1, 1, 0.95))
