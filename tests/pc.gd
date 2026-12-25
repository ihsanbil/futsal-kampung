extends Node
## Komputer: papan ketik menggantikan tombol layar, menu dipilih dengan panah, Enter, dan Esc, dan grafis awal mengikuti kartunya.
const App = preload("res://scripts/main.gd")
const Match = preload("res://scripts/match.gd")
var salah := 0

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _bingkai(n := 3) -> void:
	for i in n:
		await get_tree().process_frame

func _tuts(k: Key, turun := true) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = turun
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _ketuk(k: Key) -> void:
	_tuts(k)
	_tuts(k, false)
	await _bingkai()

func _sentuh(pos: Vector2, turun: bool, alat: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = get_tree().root.get_final_transform() * pos      # letak di jendela, bukan di kanvas
	e.pressed = turun
	e.device = alat
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _ready() -> void:
	for it in [["Intel(R) UHD Graphics", 1], ["Intel(R) Iris(R) Xe Graphics", 1], ["AMD Radeon(TM) Graphics", 1], ["AMD Radeon(TM) RX Vega 10 Graphics", 1], ["AMD Radeon(TM) 610M", 1], ["Intel(R) Arc(TM) Graphics", 1],
			["NVIDIA GeForce MX350", 2], ["NVIDIA GeForce RTX 3050 Laptop GPU", 2], ["AMD Radeon RX 6600", 2], ["Intel(R) Arc(TM) A750 Graphics", 2], ["Microsoft Basic Render Driver", 0], ["llvmpipe (LLVM 20)", 0], ["", 1]]:
		_cek(PC.anjuran(it[0]) == it[1], "%s: %s" % [it[0], Settings.GRAFIS[it[1]]])
	PC.aktif = true
	PC.ketik = true
	PC.set_process_input(true)

	# menu
	var app = App.new()
	add_child(app)
	await _bingkai(6)
	_cek(get_viewport().gui_get_focus_owner() == null, "menu belum memilih apa-apa sebelum papan ketik dipakai")
	await _ketuk(KEY_DOWN)
	var f := get_viewport().gui_get_focus_owner()
	_cek(Pad.papan and f != null and f.is_in_group(Pad.GRUP), "panah menampilkan pilihan")
	var pindah := false
	for k in [KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP]:
		await _ketuk(k)
		pindah = pindah or get_viewport().gui_get_focus_owner() != f
	_cek(pindah, "panah memindah pilihan")
	app.show_screen("atur")
	await _bingkai(6)
	await _ketuk(KEY_ESCAPE)
	await _bingkai(4)
	_cek(app._last_screen == "beranda", "Esc kembali ke beranda")
	await _ketuk(KEY_ESCAPE)
	_cek(app._last_screen == "beranda", "Esc di beranda tidak menutup game")
	await _ketuk(KEY_ENTER)
	await _bingkai(6)
	_cek(app._last_screen != "beranda", "Enter membuka pilihan: %s" % app._last_screen)
	_sentuh(Vector2(5, 5), true, InputEvent.DEVICE_ID_EMULATION)
	_sentuh(Vector2(5, 5), false, InputEvent.DEVICE_ID_EMULATION)
	await _bingkai()
	_cek(not Pad.papan, "klik tetikus menutup bingkai pilihan")
	app.queue_free()
	await _bingkai(4)

	# laga
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var m = Match.new({"mode": "laga", "lapangan": "gor", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	for i in 30:
		await get_tree().physics_frame
	var h = m.hud
	_cek(h.pakai_ketik(), "laga memakai petunjuk papan ketik")
	_sentuh(h.btn_center("tendang"), true, InputEvent.DEVICE_ID_EMULATION)
	_cek(not h.is_down("tendang"), "klik di tempat tombol tembak tidak menembak")
	_sentuh(h.btn_center("tendang"), false, InputEvent.DEVICE_ID_EMULATION)
	_tuts(KEY_J)
	_cek(h.is_down("tendang"), "J menekan tembak")
	_tuts(KEY_J, false)
	_cek(not h.is_down("tendang"), "J dilepas")
	await _ketuk(KEY_ESCAPE)
	_cek(get_tree().paused and m.papan != null, "Esc menjeda laga dan menunya tetap terbuka")
	await _ketuk(KEY_DOWN)
	_cek(Pad.papan and get_viewport().gui_get_focus_owner() != null, "menu jeda bisa dipilih dengan panah")
	await _ketuk(KEY_ESCAPE)
	_cek(not get_tree().paused, "Esc melanjutkan laga")
	_sentuh(h.btn_center("oper"), true, 0)
	await _bingkai()
	_cek(not h.pakai_ketik() and h.is_down("oper"), "layar laptop yang disentuh memunculkan tombol layar")
	_sentuh(h.btn_center("oper"), false, 0)
	await _ketuk(KEY_K)
	_cek(h.pakai_ketik(), "papan ketik dipakai lagi")
	# stik: getar masuk ke stik yang dipegang, dan laga berhenti kalau stiknya terlepas
	Input.joy_connection_changed.emit(3, true)
	var jb := InputEventJoypadButton.new()
	jb.device = 3
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	Input.parse_input_event(jb)
	Input.flush_buffered_events()
	await _bingkai()
	_cek(Pad.aktif and h.pakai_pad() and not h.pakai_ketik(), "stik mengambil alih dari papan ketik")
	m._getar(m.human, 0.5, 0.8, 0.5)
	_cek(Input.get_joy_vibration_strength(3).is_equal_approx(Vector2(0.5, 0.8)), "stik bergetar")
	Settings.getar_pad = false
	m._getar(m.human, 0.1, 0.1, 0.5)
	_cek(Input.get_joy_vibration_strength(3).is_equal_approx(Vector2(0.5, 0.8)), "getar bisa dimatikan")
	Settings.getar_pad = true
	Input.joy_connection_changed.emit(3, false)
	await _bingkai()
	_cek(get_tree().paused and not Pad.aktif, "stik terlepas: laga dijeda")
	await _ketuk(KEY_ESCAPE)
	get_window().focus_exited.emit()
	await _bingkai()
	_cek(get_tree().paused, "pindah jendela: laga dijeda")
	await _ketuk(KEY_ESCAPE)
	_cek(not get_tree().paused, "lanjut lagi")
	PC.aktif = false
	PC.ketik = false
	PC.set_process_input(false)
	_cek(not h.pakai_ketik(), "di HP tombol layar tetap ada")
	print("PC: ", "SEMUA LULUS" if salah == 0 else "%d GAGAL" % salah)
	get_tree().quit(salah)
