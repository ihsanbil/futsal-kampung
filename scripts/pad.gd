extends CanvasLayer
## Stik sungguhan (Bluetooth atau USB). Begitu dipakai, tombol layar di laga berganti petunjuk tombol stik dan
## menu bisa dipilih dengan arah dan A. Begitu layar disentuh, semuanya kembali seperti biasa.
## Di komputer, menu juga bisa dipilih dengan tombol panah, Enter, dan Esc (`papan`).
## Baru dianggap ada saat ditekan, bukan saat tersambung: di beberapa HP sensor sidik jari terbaca sebagai stik.

signal kembali             # tombol B atau Esc di menu
signal asing               # tersambung stik yang tidak ada di daftar mesin
signal putus               # stik yang sedang dipakai terlepas atau baterainya habis

const UI = preload("res://scripts/ui.gd")
const Stik = preload("res://scripts/stik.gd")
const Kenal = preload("res://scripts/kenal.gd")
const GRUP := "pilihan"    # tombol dan kolom menu yang bisa dipilih

var aktif := false
var ps := false            # tombolnya bergambar silang, kotak, segitiga
var tangkap := Callable()  # layar Atur sedang menunggu satu tombol untuk dijadikan fungsi baru
var papan := false         # menu sedang dipilih dengan papan ketik
var kenal = null           # stik sedang dikenalkan: semua tombolnya milik layar itu
var alat_terakhir := -1
var _alat := -1
var _kotak := Rect2()      # tempat pilihan terakhir; menu sering ditata ulang dan pilihannya harus tetap
var _fokus: Control = null
var _pindai_t := 0.0
var _bingkai := Control.new()

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bingkai.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bingkai.draw.connect(_gambar)
	add_child(_bingkai)
	# bawaan Godot: A belum memilih tombol, dan arah hanya dibaca dari stik pertama
	for it in [["ui_accept", JOY_BUTTON_A, -1, 0.0], ["ui_up", JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
			["ui_left", JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0], ["ui_right", JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0]]:
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = it[1]
		InputMap.action_add_event(it[0], b)
		if it[3] != 0.0:
			var g := InputEventJoypadMotion.new()
			g.device = -1
			g.axis = it[2]
			g.axis_value = it[3]
			InputMap.action_add_event(it[0], g)
	Input.joy_connection_changed.connect(func(alat: int, ada: bool) -> void:
		if not ada and alat == _alat:
			_mati()
			putus.emit()
		if ada and PC.aktif:
			var g := Input.get_joy_guid(alat)
			if Settings.stik_kenal.has(g):
				Kenal.pasang(alat, Settings.stik_kenal[g])
			elif Kenal.asing(alat):
				asing.emit())

## Isi menu yang sedang tampil. Kosong berarti laga sedang berjalan.
## Lapis modal (tanya, panel chat, update) mengurung pilihan: stik dan
## papan ketik tidak boleh memilih tombol di belakangnya, sama seperti
## sentuhan yang tertahan gelap modal.
func menu() -> Array:
	var isi := get_tree().get_nodes_in_group(GRUP).filter(func(c: Control) -> bool:
		return c.is_visible_in_tree() and not c.is_queued_for_deletion() and not (c is BaseButton and c.disabled))
	var lapis := get_tree().get_nodes_in_group("lapis").filter(func(c: Node) -> bool:
		return c is Control and c.is_visible_in_tree() and not c.is_queued_for_deletion())
	if lapis.is_empty():
		return isi
	var atas: Node = lapis[lapis.size() - 1]
	return isi.filter(func(c: Control) -> bool: return atas.is_ancestor_of(c))

## Jempol jarang jatuh tepat di tombol kecil. Sentuhan yang meleset sedikit digeser ke tombol terdekat, jadi
## tombol setinggi 44 satuan terasa 88 (48 dp di HP 6,7 inci) tanpa mengubah tata letak menunya.
const JANGKAU := 22.0
const GESERAN := -7            # tanda sentuhan yang sudah digeser, jangan digeser lagi
var _geser := Vector2.ZERO

func _magnet(e: InputEventMouse) -> void:
	var tekan := e as InputEventMouseButton
	if tekan != null and tekan.pressed and tekan.button_index == MOUSE_BUTTON_LEFT:
		_geser = geser_ke_tombol(e.position)
	if _geser != Vector2.ZERO:      # sampai jarinya diangkat, supaya tombolnya tidak batal sendiri
		var g: InputEventMouse = e.duplicate()
		g.position += _geser
		g.global_position += _geser
		g.device = GESERAN
		get_viewport().push_input(g, true)
		get_viewport().set_input_as_handled()
	if tekan != null and not tekan.pressed:
		_geser = Vector2.ZERO

func geser_ke_tombol(p: Vector2) -> Vector2:
	var dekat := JANGKAU
	var hasil := Vector2.ZERO
	for c: Control in menu():
		var r := c.get_global_rect()
		var o := c.get_parent()
		while o is Control:      # daftar yang digulir: bagian yang tidak kelihatan tidak ikut
			if o.clip_contents:
				r = r.intersection(o.get_global_rect())
			o = o.get_parent()
		if not r.has_area():
			continue
		if r.has_point(p):
			return Vector2.ZERO
		if c is BaseButton:
			var ke := p.clamp(r.position + Vector2.ONE, r.end - Vector2.ONE) - p
			if ke.length() < dekat:
				dekat = ke.length()
				hasil = ke
	return hasil

func _input(e: InputEvent) -> void:
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		_magnet(e)
		return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		alat_terakhir = e.device
		if kenal != null:
			kenal.masuk(e)
			get_viewport().set_input_as_handled()
			return
	if e is InputEventScreenTouch:
		if e.pressed and (aktif or papan):
			_mati()
	elif e is InputEventKey:
		_ketik(e)
	elif e is InputEventJoypadButton and e.pressed or e is InputEventJoypadMotion and absf(e.axis_value) > 0.5 and (e.axis < JOY_AXIS_TRIGGER_LEFT or e.axis_value > 0.0):
		if not aktif:
			_nyala(e.device)
		if tangkap.is_valid():
			var n := ""
			if e is InputEventJoypadButton:
				n = Stik.TOMBOL.get(e.button_index, "")
			elif e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				n = "RT" if e.axis == JOY_AXIS_TRIGGER_RIGHT else "LT"
			if n != "":
				var cb := tangkap
				tangkap = Callable()
				cb.call(n)
			get_viewport().set_input_as_handled()
			return
		if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B and not menu().is_empty():
			var f := get_viewport().gui_get_focus_owner()
			if f is LineEdit and f.is_editing():
				f.unedit()
			else:
				Suara.main("klik", 0.5)
				kembali.emit()
			get_viewport().set_input_as_handled()

## Panah pertama hanya menampilkan pilihannya; berikutnya digerakkan Godot sendiri lewat ui_up dan kawan-kawan.
func _ketik(e: InputEventKey) -> void:
	if not PC.aktif or not e.pressed or menu().is_empty():
		return
	var f := get_viewport().gui_get_focus_owner()
	var mengetik := f is LineEdit and (f as LineEdit).is_editing()
	if e.keycode == KEY_ESCAPE:
		if mengetik:
			f.unedit()
		else:
			Suara.main("klik", 0.5)
			kembali.emit()
		get_viewport().set_input_as_handled()
	elif not mengetik and not papan and e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_TAB]:
		papan = true
		get_viewport().set_input_as_handled()

func lepas() -> void:
	_mati()

## Nomor stik yang sedang dipakai, -1 kalau belum ada. Layar yang membaca
## sumbu stik langsung harus memakai nomor ini, bukan selalu 0: stik bisa
## jadi alat kedua (mis. sensor sidik jari terbaca alat pertama di HP).
func alat() -> int:
	return _alat

## alat -1: stik yang sedang dipakai. Halus motor kecil, berat motor besar, 0 sampai 1. Hanya di komputer.
func getar(alat: int, halus: float, berat: float, lama: float) -> void:
	if not PC.aktif or not Settings.getar_pad or alat < 0 and not aktif:
		return
	Input.start_joy_vibration(_alat if alat < 0 else alat, clampf(halus, 0.0, 1.0), clampf(berat, 0.0, 1.0), lama)

func _nyala(alat: int) -> void:
	aktif = true
	papan = false
	_alat = alat
	var n := Input.get_joy_name(alat).to_lower()
	ps = _ps(n)

static func _ps(n: String) -> bool:
	if Settings.gambar_pad > 0:
		return Settings.gambar_pad == 2
	return ["ps1", "ps2", "psx", "twin usb", "twinshock", "ps3", "ps4", "ps5", "sony", "dualshock", "dualsense", "playstation"].any(func(x: String) -> bool: return n.contains(x))

func segarkan() -> void:
	ps = _ps(Input.get_joy_name(_alat).to_lower() if _alat >= 0 else "")

func _mati() -> void:
	aktif = false
	papan = false
	_alat = -1
	_fokus = null
	for c in get_tree().get_nodes_in_group(GRUP):
		if c is BaseButton:
			c.focus_mode = Control.FOCUS_NONE      # sekaligus melepas pilihannya
	_bingkai.queue_redraw()

func _process(dt: float) -> void:
	if not aktif and not papan:
		return
	# Fokus diam tidak perlu dipindai dan digambar ulang tiap bingkai;
	# pindai berkala tetap menangkap tombol baru atau yang baru aktif.
	_pindai_t += dt
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f == _fokus and f.is_visible_in_tree() \
			and not (f is BaseButton and f.disabled) \
			and f.get_global_rect() == _kotak and _pindai_t < 0.25:
		return
	_pindai_t = 0.0
	var isi := menu()
	if isi.is_empty():
		_fokus = null
		_bingkai.queue_redraw()
		return
	for c in isi:
		c.focus_mode = Control.FOCUS_ALL
	if f == null or not f in isi:
		f = _pilih(isi)
		f.grab_focus()
	if f != _fokus or f.get_global_rect() != _kotak:
		_bingkai.queue_redraw()
	_fokus = f
	_kotak = f.get_global_rect()

func _pilih(isi: Array) -> Control:
	var besar: Control = isi[0]
	for c: Control in isi:
		if c.get_global_rect().get_center().distance_to(_kotak.get_center()) < 24.0:
			return c
		if c is BaseButton and c.size.x * c.size.y > besar.size.x * besar.size.y:
			besar = c
	return besar

func _gambar() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if not (aktif or papan) or f == null or not f.is_in_group(GRUP) or not f.is_visible_in_tree() or f.has_meta("bingkai_sendiri"):
		return
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = UI.KAIN
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(8)
	_bingkai.draw_style_box(sb, (f.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, f.size)).grow(6.0))

## Gambar tombol stik: huruf seperti Xbox, atau lambang PlayStation.
func nama_tombol(tombol: String, alat := -1) -> String:
	var n := Input.get_joy_name(alat).to_lower() if alat >= 0 else ""
	return {"A": "X", "B": "O", "X": "kotak", "Y": "segitiga"}.get(tombol, tombol) if (_ps(n) if alat >= 0 else ps) else tombol

func lambang(ci: CanvasItem, tombol: String, c: Vector2, r: float, ps := ps) -> void:
	var warna: Color = {"A": Color("3fae49"), "B": Color("d8343a"), "X": Color("2b7de0"), "Y": Color("e0a81c")}.get(tombol, Color("3b4454"))
	ci.draw_circle(c, r, Color("11151d") if ps else warna, true, -1.0, true)
	ci.draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.8), 1.5, true)
	var q := r * 0.46
	if ps and tombol in ["A", "B", "X", "Y"]:
		match tombol:
			"A":
				for s in [-1.0, 1.0]:
					ci.draw_line(c + Vector2(-q, -q * s), c + Vector2(q, q * s), Color("8fb4f0"), 2.5, true)
			"B":
				ci.draw_arc(c, q, 0, TAU, 24, Color("f0787c"), 2.5, true)
			"X":
				ci.draw_rect(Rect2(c - Vector2(q, q) * 0.9, Vector2(q, q) * 1.8), Color("e79bd0"), false, 2.5)
			"Y":
				ci.draw_polyline(PackedVector2Array([c + Vector2(0, -q), c + Vector2(q, q * 0.75), c + Vector2(-q, q * 0.75), c + Vector2(0, -q)]), Color("6fd0a8"), 2.5, true)
		return
	var t: String = {"RB": "R1", "LB": "L1", "RT": "R2", "LT": "L2"}.get(tombol, tombol) if ps else tombol
	var sz := int(r * (1.25 if t.length() == 1 else 0.95))
	var f := UI.badan(800)
	ci.draw_string(f, c + Vector2(-f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 0.5, sz * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color.WHITE)
