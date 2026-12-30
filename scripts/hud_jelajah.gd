extends "res://scripts/hud.gd"
## Tampilan Jelajah Kampung: stik kiri, tiga tombol kanan, ucapan warga, papan obrolan, dan jeda.
## Kotak alat gambarnya (kaca, lingkaran, ikon, tulisan) memakai yang sudah ada di hud.gd.

const Perjalanan = preload("res://scripts/perjalanan.gd")
const LETAK := {"bola": [Vector2(102, 212), 58.0], "bicara": [Vector2(222, 112), 54.0], "lari": [Vector2(88, 84), 50.0], "tas": [Vector2(232, 232), 42.0]}
const MERAH := Color("e3262e")
const HIJAU := Color("1b9a45")
const KUNING := Color("ffc21a")
const IKON_UJIAN := {"juggling": "bola", "oper": "oper", "tembok": "latihan", "giring": "gocek"}
const STIK_JALAN := {JOY_BUTTON_A: "bicara", JOY_BUTTON_X: "bola", JOY_BUTTON_RIGHT_SHOULDER: "lari", JOY_BUTTON_Y: "tas"}
const TUTS_JALAN := {KEY_E: "bicara", KEY_J: "bola", KEY_SHIFT: "lari", KEY_T: "tas", KEY_K: "bicara"}

var angka := 0                  # sentuhan juggling
var angka_t := 0.0
var _geser := -1                # jari yang memutar kamera
var _tetikus := false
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
var _gelembung := {}            # warga -> seberapa terbuka gelembung ucapannya

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	pass

func btn_center(n: String) -> Vector2:
	return size - (LETAK[n][0] as Vector2) * k()

func btn_radius(n: String) -> float:
	return float(LETAK[n][1]) * k()

func pause_rect() -> Rect2:
	var s := 58.0 * k()
	return Rect2(Vector2(size.x - s - 18.0, 16), Vector2(s, s))

func is_down(n: String) -> bool:
	return _down.get(n, false)

func ada(n: String) -> bool:
	match game.sikap():
		"ribut":
			return n != "tas"
		"ujian":
			return n == "bola" and (game.ujian.jenis == "juggling" or game.ball.holder == game.me or game.flat_dist(game.me.global_position, game.ball.global_position) > 3.0) \
				or n == "lari" and game.ujian.jenis != "juggling"
	match n:
		"bicara":
			return game.ngobrol == null and game.terdekat() != null
		"bola":
			return game.di_tas or game.ball.holder == game.me or game.flat_dist(game.me.global_position, game.ball.global_position) > 9.0
	return true

## Ikon, tulisan, dan warna satu tombol menurut keadaan.
func rupa_tombol(n: String) -> Array:
	if game.sikap() == "ribut":
		return {"bola": ["kepal", "PUKUL", MERAH], "bicara": ["sepatu", "TENDANG", Color("d9730d")], "lari": ["perisai", "TANGKIS", Color("2f74c0")]}[n]
	match n:
		"tas":
			return ["tas", "TAS", Color("5b4a8c")]
		"lari":
			return ["lari", "LARI", KUNING]
		"bola":
			if game.sikap() == "ujian" and game.ujian.jenis == "juggling":
				return ["bola", "KETUK", HIJAU]
			return ["bola", "KELUARKAN" if game.di_tas else ("TENDANG" if game.ball.holder == game.me else "AMBIL"), MERAH]
	var p = game.terdekat()
	if p != null and p.jenis == "penantang":
		return ["main", "TANTANG", HIJAU]
	if p != null and p.jenis == "preman" and Perjalanan.dihadang():
		return ["kepal", "HADAPI", MERAH]
	return ["chat", "NGOBROL", HIJAU]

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

## Layar menggelap sebentar, lalu cb dipanggil saat gelap penuh.
func gelap(cb: Callable) -> void:
	_hitam_ke = 1.0
	_hitam_cb = cb

func terang() -> void:
	_hitam = 1.0
	_hitam_ke = 0.0

func _process(dt: float) -> void:
	_clock += dt
	_judul_t = maxf(0.0, _judul_t - dt)
	angka_t = maxf(0.0, angka_t - dt)
	_sentil_t = maxf(0.0, _sentil_t - dt)
	_ketuk_t = maxf(0.0, _ketuk_t - dt)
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
		if b.length() > 0.2 and not get_tree().paused:
			game.putar_kamera(Vector2(b.x * 2.6, b.y * 1.4) * dt)
	elif _joy_touch == -1:
		var a := Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		joy = a.normalized() if a != Vector2.ZERO else Vector2.ZERO
	for p in game.orang:
		if p.bicara != "":
			_ucap_akhir[p] = p.bicara
		_gelembung[p] = move_toward(float(_gelembung.get(p, 0.0)), 1.0 if p.bicara != "" and p.visible and game.ngobrol == null else 0.0, dt * 5.0)
	queue_redraw()

# ------------------------------------------------------------------ masukan
func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventJoypadButton:
		if e.pressed and e.button_index == JOY_BUTTON_START:
			jeda_ditekan.emit()
			get_viewport().set_input_as_handled()
		elif _papan == null and STIK_JALAN.has(e.button_index):
			_ubah(STIK_JALAN[e.button_index], e.pressed)
		return
	if e is InputEventKey and not e.echo:
		if e.pressed and e.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if _papan != null and _papan.has_meta("mundur"):
				_papan.get_meta("mundur").call()
			else:
				jeda_ditekan.emit()
		elif _papan == null and TUTS_JALAN.has(e.physical_keycode):
			_ubah(TUTS_JALAN[e.physical_keycode], e.pressed)
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		_tetikus = e.pressed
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
			for n in LETAK:
				if ada(n) and e.position.distance_to(btn_center(n)) < btn_radius(n) * 1.25:
					_btn_touch[e.index] = n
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
			if _btn_touch.has(e.index):
				_ubah(_btn_touch[e.index], false)
				_btn_touch.erase(e.index)
	elif e is InputEventScreenDrag:
		if e.index == _geser and _papan == null:
			game.putar_kamera(e.relative * 0.0052 * 720.0 / maxf(size.y, 1.0))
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

func _lepas_semua() -> void:
	for n in LETAK:
		_ubah(n, false)
	_btn_touch.clear()
	_joy_touch = -1
	_geser = -1
	joy_active = false
	joy = Vector2.ZERO

# ------------------------------------------------------------------ papan
func _tutup_papan() -> void:
	if _papan != null:
		_papan.queue_free()
		_papan = null

func dialog(nama: String, teks: String, pil: Array) -> void:
	_tutup_papan()
	if nama == "":
		return
	_lepas_semua()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.13, 0.90), 16, 22))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_tulis(nama, 20, UI.KUNYIT, 800))
	var l := _tulis(teks, 25, Color.WHITE, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(680.0, size.x - 120.0)
	l.visible_ratio = 0.0
	create_tween().tween_property(l, "visible_ratio", 1.0, clampf(teks.length() * 0.018, 0.25, 1.4))
	v.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	for i in pil.size():
		h.add_child(_tombol_papan(pil[i][0], i == 0, game.pilih.bind(pil[i][1])))
	_pasang_papan(p, 0.94)

func papan_jeda(buka: bool) -> void:
	_tutup_papan()
	if not buka:
		return
	_lepas_semua()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.13, 0.94), 16, 28))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(_tulis("Perjalananmu", 28, Color.WHITE, 800))
	v.add_child(_daftar_bab())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	h.add_child(_tombol_papan("Lanjut", true, func() -> void: game.toggle_pause()))
	h.add_child(_tombol_papan("Ke menu", false, func() -> void: game.pulang()))
	h.add_child(_tombol_papan("Darah: %s" % ("nyala" if Settings.darah else "mati"), false, func() -> void:
		Settings.darah = not Settings.darah
		Settings.save_settings()
		game.set_darah(game.darah_muka)
		papan_jeda(true)))
	_pasang_papan(p, 0.5)

## Empat bab: yang lewat, yang sedang dijalani, dan yang masih terkunci, dengan bajunya.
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
		a.add_child(UI.icon("cek" if lewat else ("main" if kini else "kunci"), 24, w))
		a.add_child(_tulis("Bab %d: %s" % [i + 1, Perjalanan.BAB[i]["nama"]], 20, w, 800 if kini else 600))
		g.add_child(a)
		g.add_child(_tulis("tamat" if lewat else ("lawan %d dari 5, ujian %d dari 4" % [Perjalanan.laga() + 1, Perjalanan.ujian().size()] if kini else "terkunci"), 18, w, 600))
		g.add_child(_tulis("Hadiah: %s" % Perjalanan.BAJU[i + 1].to_lower(), 18, w, 600))
	return g

## Isi tas: bola, baju yang sudah terbuka, dan es teh.
func papan_tas() -> void:
	_tutup_papan()
	_lepas_semua()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.13, 0.94), 16, 24))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var kp := HBoxContainer.new()
	kp.add_theme_constant_override("separation", 12)
	kp.add_child(UI.icon("tas", 32, UI.KUNYIT))
	kp.add_child(_tulis("Isi tas", 26, Color.WHITE, 800))
	v.add_child(kp)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	h.add_child(_petak_tas("bola", "Bola", "di dalam tas" if game.di_tas else "di luar", "Keluarkan" if game.di_tas else "Simpan", func() -> void:
		_tutup_papan()
		if game.di_tas:
			game.keluarkan_bola()
		else:
			game.simpan_bola()))
	var bj := Perjalanan.baju()
	h.add_child(_petak_tas("baju", "Baju", Perjalanan.BAJU[bj].to_lower(), "Ganti" if Perjalanan.bab() > 0 else "", func() -> void:
		Data.jelajah["pakai"] = (bj + 1) % (Perjalanan.bab() + 1)
		Data.simpan()
		game.ganti_baju()
		papan_tas()))
	var es := int(Data.jelajah.get("es", 0))
	h.add_child(_petak_tas("es", "Es teh", "%d gelas, tenaga %d%%" % [es, roundi(game.tenaga)], "Minum" if es > 0 and game.tenaga < 100.0 else "", func() -> void:
		game.minum()
		papan_tas()))
	v.add_child(_tombol_papan("Tutup", false, _tutup_papan))
	_pasang_papan(p, 0.6)
	p.set_meta("mundur", _tutup_papan)

func _petak_tas(ikon: String, nama: String, isi: String, tombol: String, cb: Callable) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.07), 12, 14))
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(200, 206)
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var i: Control = UI.icon(ikon, 58, Color.WHITE)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(i)
	for t in [[nama, 21, Color.WHITE, 800], [isi, 17, Color(1, 1, 1, 0.72), 600]]:
		var l := _tulis(t[0], t[1], t[2], t[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var s := Control.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(s)
	if tombol != "":
		var b := _tombol_papan(tombol, true, cb)
		b.custom_minimum_size = Vector2(0, 50)
		v.add_child(b)
	return p

func _pasang_papan(p: Control, bawah: float) -> void:
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.add_to_group("lapis")
	p.set_meta("mundur", func() -> void: game.toggle_pause())
	add_child(p)
	_papan = p
	_judul_t = minf(_judul_t, 0.25)      # judul besar tidak menumpuk di balik papan
	p.reset_size()
	var s := p.get_combined_minimum_size()
	p.position = Vector2((size.x - s.x) * 0.5, (size.y - s.y) * bawah)
	p.modulate.a = 0.0
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, 0.14)
	tw.tween_property(p, "position:y", p.position.y, 0.18).from(p.position.y + 18.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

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

func _tombol_papan(t: String, utama: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("pilihan")
	b.custom_minimum_size = Vector2(190, 58)
	b.add_theme_font_override("font", UI.badan(800))
	b.add_theme_font_size_override("font_size", 21)
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		var w := Color("1b9a45") if utama else Color(1, 1, 1, 0.12)
		b.add_theme_stylebox_override(s, _sb(w if s == "normal" else w.lightened(0.12), 10, 14))
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(s, Color.WHITE)
	b.pressed.connect(cb)
	return b

# ------------------------------------------------------------------ gambar
func _draw() -> void:
	if game == null:
		return
	_ci = self
	var kk := k()
	if _papan == null:
		for p in game.orang:
			if game.sikap() == "ribut":
				break
			if float(_gelembung.get(p, 0.0)) > 0.02 or p.visible and p == game.terdekat():
				_ucapan(p, kk)
			elif p.visible and game.sikap() == "jalan" and _penting(p):
				_tanda_seru(p, kk)
		if game.sikap() == "ribut":
			_gambar_ribut(kk)
	var pr := pause_rect()
	_kaca(pr, 10 * kk)
	for s in [-1.0, 1.0]:
		draw_rect(Rect2(pr.get_center() + Vector2(s * 7.5 * kk - 3.5 * kk, -11 * kk), Vector2(7, 22) * kk), Color.WHITE)
	_koin(kk)
	if game.sikap() == "jalan" and _papan == null:
		_perjalanan(kk)
	elif game.sikap() == "ujian":
		_gambar_ujian(kk)
	if _papan == null:
		if not Pad.aktif and not Settings.pc:
			_stik(kk)
		_tombol3(kk)
	if angka_t > 0.0:
		_tengah("%dx" % angka, Vector2(size.x * 0.5, size.y * 0.24), int(54 * kk), Color(1, 1, 1, clampf(angka_t * 2.0, 0.0, 1.0)))
	if _judul_t > 0.0:
		var a := clampf(_judul_t, 0.0, 1.0) * clampf((4.0 - _judul_t) * 3.0, 0.0, 1.0)
		_text(_judul, Vector2(0, size.y * 0.2), int(46 * kk), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_text(_judul_kecil, Vector2(0, size.y * 0.2 + 34 * kk), int(21 * kk), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if _sentil_t > 0.0:
		var u := 1.0 - _sentil_t / 0.8
		_tengah(_sentil, Vector2(size.x * 0.5, size.y * (0.36 - 0.05 * u)), int(38 * kk * (1.0 + 0.25 * maxf(0.0, 1.0 - u * 5.0))), Color(1, 0.86, 0.3, clampf(_sentil_t * 4.0, 0.0, 1.0)))
	if _hitam > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, smoothstep(0.0, 1.0, _hitam)))

func _koin(kk: float) -> void:
	var t := UI.ribuan(Data.koin)
	var lb := UI.badan(800).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * kk)).x + 54 * kk
	_kaca(Rect2(18, 18, lb, 42 * kk), 21 * kk)
	_bulat(Vector2(18 + 22 * kk, 18 + 21 * kk), 12 * kk, UI.KUNYIT)
	_cincin(Vector2(18 + 22 * kk, 18 + 21 * kk), 8 * kk, Color("a86d00"), 2 * kk)
	_text(t, Vector2(18 + 41 * kk, 18 + 28 * kk), int(20 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)

func _tombol3(kk: float) -> void:
	for n in LETAK:
		if not ada(n):
			continue
		var c := btn_center(n)
		var r := btn_radius(n)
		var isi := rupa_tombol(n)
		var tekan := is_down(n)
		_kaca_bulat(c, r * (0.94 if tekan else 1.0), kk, isi[2], 0.72 if tekan else 0.42)
		_isi_tombol(isi[0], isi[1], c, r, Color.WHITE)
		if n == "bola" and game.sikap() == "ujian" and game.ujian.jenis == "juggling":
			# lingkaran menyusut; begitu menempel di tombol, itu saatnya mengetuk
			var t: float = clampf(game.ujian.berikut() / 0.6, 0.0, 1.0)
			_cincin(c, r * (1.0 + 0.85 * t), Color(1, 1, 1, 0.9 - 0.5 * t), 5.0 * kk)
			if _ketuk_t > 0.0:
				_cincin(c, r * (1.0 + (0.25 - _ketuk_t) * 2.4), Color(0.4, 1.0, 0.6, _ketuk_t * 4.0), 8.0 * kk)
		if Pad.aktif:
			Pad.lambang(self, {"bola": "X", "bicara": "A", "lari": "RB", "tas": "Y"}[n], c + Vector2(-r * 0.78, -r * 0.78), 17.0 * kk)

## Sudah sampai mana: bab, lima lawan, empat ujian, dan apa yang harus dilakukan sekarang.
func _perjalanan(kk: float) -> void:
	var x := 18.0
	var y := 18.0 + 52.0 * kk
	var tj := Perjalanan.tujuan()
	var f := UI.badan(700)
	var lb := maxf(f.get_string_size(tj, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * kk)).x + 30 * kk, 250 * kk)
	_kaca(Rect2(x, y, lb, 104 * kk), 14 * kk)
	_text(Perjalanan.nama_bab(), Vector2(x + 15 * kk, y + 27 * kk), int(20 * kk), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
	for i in 5:
		var c := Vector2(x + (24 + i * 24) * kk, y + 51 * kk)
		var sudah: bool = Perjalanan.tamat() or i < Perjalanan.laga()
		_bulat(c, (9.0 if i < 4 else 11.0) * kk, Color("3ecf6c") if sudah else Color(1, 1, 1, 0.22))
		if not sudah and i == Perjalanan.laga():
			_cincin(c, (9.0 if i < 4 else 11.0) * kk, KUNING, 2.5 * kk)
		if i == 4:
			Ikon.draw(self, "piala", c, 13 * kk, Color.WHITE)
	for i in 4:
		var u: String = Perjalanan.UJIAN[i]
		var c := Vector2(x + (162 + i * 27) * kk, y + 51 * kk)
		Ikon.draw(self, IKON_UJIAN[u], c, 21 * kk, Color("3ecf6c") if Perjalanan.tamat() or Perjalanan.ujian().has(u) else Color(1, 1, 1, 0.4))
	draw_string(f, Vector2(x + 15 * kk, y + 86 * kk), tj, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * kk), Color(1, 0.88, 0.5))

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
	if p.jenis == "preman":
		return Perjalanan.dihadang()
	if p.jenis == "penantang":
		return not Perjalanan.dihadang() and not Perjalanan.terkunci()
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

## Nama kecil di atas kepala yang terdekat, dan gelembung kalau ia sedang bicara.
func _ucapan(p, kk: float) -> void:
	var di: Vector3 = p.get_global_transform_interpolated().origin + Vector3(0, 1.98 * p.ukuran, 0)
	if game.cam.is_position_behind(di):
		return
	var c: Vector2 = game.cam.unproject_position(di)
	var j: float = di.distance_to(game.cam.global_position)
	var sk := kk * clampf(7.0 / maxf(j, 1.0), 0.62, 1.12)
	var a := smoothstep(0.0, 1.0, float(_gelembung.get(p, 0.0)))
	if a > 0.02:
		var isi: String = _ucap_akhir.get(p, "")
		var f := UI.badan(700)
		var sz := int(20 * sk)
		var lb := f.get_string_size(isi, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var kt := Rect2(c.x - lb * 0.5 - 15 * sk, c.y - 44 * sk - 8.0 * a * sk, lb + 30 * sk, 40 * sk)
		kt.position.x = clampf(kt.position.x, 10.0, size.x - kt.size.x - 10.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.95 * a)
		sb.set_corner_radius_all(int(20 * sk))
		sb.shadow_color = Color(0, 0, 0, 0.22 * a)
		sb.shadow_size = int(5 * sk)
		draw_style_box(sb, kt)
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 8 * sk, kt.end.y - 1), Vector2(c.x + 8 * sk, kt.end.y - 1), Vector2(c.x, kt.end.y + 9 * sk)]), Color(1, 1, 1, 0.95 * a))
		draw_string(f, kt.position + Vector2(15 * sk, 27 * sk), isi, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(UI.TINTA, a))
	elif p == game.terdekat() and game.sikap() == "jalan":
		_tengah(p.nama, c + Vector2(0, -10 * sk), int(19 * sk), Color(1, 1, 1, 0.95))
