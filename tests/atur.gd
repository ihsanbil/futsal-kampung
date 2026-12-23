extends Node
## Menu yang diisi pemain: mengetik nama saat keyboard HP mengubah ukuran layar, dan menata letak tombol laga.
const App = preload("res://scripts/main.gd")
const Match = preload("res://scripts/match.gd")
var salah := 0

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _bingkai(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ketik(t: String) -> void:
	for c in t:
		var e := InputEventKey.new()
		e.unicode = c.unicode_at(0)
		e.keycode = c.to_upper().unicode_at(0) as Key
		e.pressed = true
		get_viewport().push_input(e)

func _kolom_ketik(app: Node) -> LineEdit:
	var d := app.find_children("*", "LineEdit", true, false).filter(func(e: Node) -> bool: return not e.is_queued_for_deletion() and not e.get_parent().is_queued_for_deletion())
	return d[0] if not d.is_empty() else null

func _jari(titik: Array) -> void:
	for i in titik.size() + 1:
		var e: InputEventMouse
		if i in [0, titik.size()]:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = i == 0
		else:
			e = InputEventMouseMotion.new()
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = titik[mini(i, titik.size() - 1)]
		e.global_position = e.position
		get_viewport().push_input(e, true)

func _sentuh(h: Node, pos: Vector2, tekan: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 3
	e.position = pos
	e.pressed = tekan
	h._input(e)

func _pencet(b: int, tekan := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = tekan
	get_viewport().push_input(e)
	await _bingkai(2)

func _dorong(sumbu: int, nilai: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = sumbu as JoyAxis
	e.axis_value = nilai
	get_viewport().push_input(e)
	await _bingkai(2)

func _pad_menu(app: Node) -> void:
	app.show_screen("beranda")
	await _bingkai(3)
	_cek(not Pad.aktif and get_viewport().gui_get_focus_owner() == null, "tanpa stik, menu seperti biasa")
	await _pencet(JOY_BUTTON_DPAD_DOWN)
	await _pencet(JOY_BUTTON_DPAD_DOWN, false)
	_cek(Pad.aktif and get_viewport().gui_get_focus_owner() != null, "stik ditekan, pilihan menu muncul")
	app.show_screen("atur")
	await _bingkai(3)
	var kena := {}
	for i in 40:      # semua tombol di layar Atur bisa dicapai dengan tombol arah
		kena[get_viewport().gui_get_focus_owner()] = true
		var a: int = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN][int(i >= 12)] if i % 4 != 3 else [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT][int(i / 4) % 2]
		await _pencet(a)
		await _pencet(a, false)
	_cek(kena.size() >= 10, "tombol arah menjelajah menu: %d pilihan" % kena.size())
	Settings.level = 1
	app.show_screen("atur")
	await _bingkai(3)
	for b in Pad.menu():
		if b is Button and b.text == "Sulit":
			b.grab_focus()
	await _bingkai(1)
	await _pencet(JOY_BUTTON_A)
	await _pencet(JOY_BUTTON_A, false)
	await _bingkai(2)
	var f = get_viewport().gui_get_focus_owner()
	_cek(Settings.level == 2 and f is Button and f.text == "Sulit", "A memilih, dan pilihannya tidak lompat")
	Settings.level = 1
	Settings.save_settings()
	await _pencet(JOY_BUTTON_B)
	_cek(app._last_screen == "beranda", "B kembali")
	await _pencet(JOY_BUTTON_B)
	_cek(app._last_screen == "beranda", "B di beranda tidak menutup game")
	Pad._mati()

func _pad(m: Node) -> void:
	var h = m.hud
	m.state = "play"
	m.setpiece_taker = null
	m.ball.place(m.human.global_position)
	m._give(m.human)
	var tekan := []
	h.aksi_tekan.connect(func(n: String) -> void: tekan.append(n))
	await _dorong(JOY_AXIS_LEFT_X, 0.1)
	_cek(not Pad.aktif and h.joy == Vector2.ZERO, "stik goyang sedikit diabaikan")
	await _dorong(JOY_AXIS_LEFT_X, 1.0)
	_cek(Pad.aktif and h.joy.x > 0.95 and h.btn_radius("oper") < 60.0, "stik kiri menggerakkan pemain, tombol layar mengecil")
	await _pencet(JOY_BUTTON_RIGHT_SHOULDER)
	_cek(h.is_down("lari"), "RB lari")
	await _pencet(JOY_BUTTON_RIGHT_SHOULDER, false)
	_cek(not h.is_down("lari"), "RB dilepas")
	m._give(m.human)
	await _dorong(JOY_AXIS_RIGHT_Y, -1.0)
	await _dorong(JOY_AXIS_RIGHT_Y, -0.9)
	_cek(tekan.count("gocek_atas") == 1, "stik kanan gocek sekali: %s" % [tekan])
	await _dorong(JOY_AXIS_RIGHT_Y, 0.0)
	await _pencet(JOY_BUTTON_START)
	_cek(get_tree().paused and h.joy == Vector2.ZERO, "Start menjeda")
	tekan.clear()
	await _pencet(JOY_BUTTON_X)
	await _pencet(JOY_BUTTON_X, false)
	_cek(tekan.is_empty() and get_viewport().gui_get_focus_owner() != null, "saat jeda stik memilih menu, tidak menendang")
	await _pencet(JOY_BUTTON_START)
	await _bingkai(2)
	_cek(not get_tree().paused and h.joy.x > 0.95, "lanjut main, arah stik masih terbaca")
	await _pencet(JOY_BUTTON_X)
	_cek("tendang" in tekan and h.is_down("tendang"), "X menendang")
	var s := InputEventScreenTouch.new()
	s.position = Vector2(640, 300)
	s.pressed = true
	Pad._input(s)
	await _bingkai(2)
	_cek(not Pad.aktif and h.joy == Vector2.ZERO and not h.is_down("tendang"), "layar disentuh, tombol layar kembali")

func _tombol(app: Node) -> void:
	app.show_screen("tombol")
	await _bingkai(3)
	var t = app.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.get_script() == app.TataTombol and not c.is_queued_for_deletion())[0]
	t.bawaan()
	await _bingkai(1)
	var vs: Vector2 = t.size
	_cek(t.NAMA.keys().all(func(n: String) -> bool: return t._muat(n, t.pusat(n))), "letak bawaan rapi")
	for n in t.NAMA:      # semua tombol bisa dipindah; ditaruh berderet di tengah layar
		var i: int = t.NAMA.keys().find(n)
		_jari([t.pusat(n), t.pusat(n) + Vector2(-20, 0), Vector2(110 + i * 190, 330)])
	var pas := true
	for n in t.NAMA:
		pas = pas and t.pusat(n).distance_to(Vector2(110 + t.NAMA.keys().find(n) * 190, 330)) < 1.0
	_cek(pas, "semua tombol bisa digeser")
	var dulu: Vector2 = t.pusat("oper")
	_jari([dulu, dulu + Vector2(-30, 0), t.pusat("tendang")])
	_cek(t.pusat("oper").distance_to(t.pusat("tendang")) >= t.jari("oper") + t.jari("tendang") - 1.0, "tombol tidak bisa ditumpuk")
	_jari([t.pusat("lari"), t.pusat("lari") + Vector2(0, 30), Vector2(700, 4000)])
	_cek(t.pusat("lari").y <= vs.y, "tombol tidak keluar layar")
	_jari([t.pusat("lari"), t.pusat("lari") + Vector2(0, -30), Vector2(620, 560)])
	_jari([t.pusat("lari")])
	var r: float = t.jari("lari")
	t.ubah(1)
	_cek(t.pilih == "lari" and t.jari("lari") > r, "ukuran satu tombol")
	for i in 20:
		t.ubah(1)
	_cek(t.NAMA.keys().all(func(n: String) -> bool: return t._muat(n, t.pusat(n))), "dibesarkan terus tetap tidak bertumpuk")
	# stik di kanan, tembak di kiri: untuk yang kidal
	t.bawaan()
	_jari([t.pusat("stik"), t.pusat("stik") + Vector2(30, 0), Vector2(vs.x * 0.55, vs.y - 110)])
	_jari([t.pusat("tendang"), t.pusat("tendang") + Vector2(-30, 0), Vector2(150, vs.y - 110)])
	var simpan := [Settings.letak.duplicate(), Settings.besar.duplicate()]
	Settings.letak = {}
	Settings.load_settings()
	_cek(Settings.letak.size() == 6 and Settings.letak["tendang"].distance_to(simpan[0]["tendang"]) < 0.001, "letak tersimpan")
	app.queue_free()
	await _bingkai(2)
	var rng := RandomNumberGenerator.new()
	var m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, rng))]})
	add_child(m)
	await _bingkai(60)
	var h = m.hud
	_sentuh(h, Vector2(150, vs.y - 110), true)
	_cek(h.is_down("tendang"), "di laga, tombol tembak ada di tempat barunya")
	_sentuh(h, Vector2(150, vs.y - 110), false)
	_sentuh(h, Vector2(vs.x * 0.55, vs.y - 110), true)
	_cek(h.joy_active, "di laga, stik ada di tempat barunya")
	_sentuh(h, Vector2(vs.x * 0.55, vs.y - 110), false)
	await _pad(m)
	m.toggle_pause()
	m._atur_tombol()
	_cek(h.menata and not m._pause_panel.visible, "buka dari jeda")
	m.toggle_pause()
	_cek(not h.menata and m._pause_panel.visible and get_tree().paused, "tombol kembali menutup pengaturannya dulu")
	m.toggle_pause()
	_cek(not get_tree().paused, "laga lanjut")
	Settings.letak = {}
	Settings.besar = {}
	Settings.save_settings()

func _ready() -> void:
	var asli := Vector2i(1280, 720)
	get_window().size = asli
	var app = App.new()
	add_child(app)
	await _bingkai(3)
	for tab in [[0, "nama tim"], [1, "nama pemain"]]:
		app._tab_tim = tab[0]
		app.show_screen("tim")
		await _bingkai(3)
		var e := _kolom_ketik(app)
		e.grab_focus()
		e.edit()
		e.select_all()
		_ketik("Garuda")
		get_window().size = asli + Vector2i(90, 0)      # bilah HP muncul bersama keyboard
		await _bingkai(3)
		_ketik(" Muda")
		await _bingkai(2)
		var jadi := String(Data.tim["nama"] if tab[0] == 0 else Data.tim["pemain"][app._orang]["nama"])
		_cek(jadi == "Garuda Muda" and is_instance_valid(e) and e.has_focus(), "mengetik %s: \"%s\"" % [tab[1], jadi])
		get_window().size = asli
		await _bingkai(3)
	await _pad_menu(app)
	await _tombol(app)
	print("ATUR: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
