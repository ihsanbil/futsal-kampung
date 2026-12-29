extends Node
## Menu yang diisi pemain: mengetik nama saat keyboard HP mengubah ukuran layar, dan menata letak tombol laga.
const h_stik = preload("res://scripts/stik.gd")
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

## Semua pemain dipinggirkan, lalu bola diberikan ke pemain yang dipegang (0) atau ke lawan di dekatnya (1).
func _atur_laga(m: Node, siapa: int, jarak := 3.0) -> void:
	m.state = "play"
	m.setpiece_taker = null
	m._antre.clear()
	m.pass_target = null
	for p in m.players:
		p.siap = false
		p.stun = 0.0
		p.tackle_cool = 0.0
		p.kick_cool = 0.0
		if p.role != 0:
			p.taruh(Vector3(-14.0 + p.role * 2.0, 0, 8.6 if p.team == 0 else -8.6), Vector3(1, 0, 0))
	m.human = m.role_of(0, 4)
	m.human.taruh(Vector3.ZERO, Vector3(1, 0, 0))
	var c = m.human if siapa == 0 else m.role_of(1, 4)
	if siapa == 1:
		c.taruh(Vector3(jarak, 0, 0), Vector3(-1, 0, 0))
	m.ball.holder = null
	m.ball.place(c.global_position + c.facing * 0.5)
	m._give(c)

func _maju(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _pad_pes(m: Node) -> void:
	await _dorong(JOY_AXIS_LEFT_X, 0.0)
	# O: makin lama ditahan makin jauh jatuhnya
	var jauh := []
	for tahan in [14, 54]:
		_atur_laga(m, 0)
		for r in [1, 2, 3]:
			m.role_of(0, r).taruh(Vector3([0, 6.0, 9.0, 17.0][r], 0, [0, 3.0, -3.0, 1.0][r]), Vector3(1, 0, 0))
		await _pencet(JOY_BUTTON_B)
		await _maju(tahan)
		_cek(m.isi[0] > 0.1, "O ditahan: bilah tenaga %.2f" % m.isi[0])
		await _pencet(JOY_BUTTON_B, false)
		var tinggi := 0.0
		# ditunggu sampai bola jatuh atau diterima kawan: umpan panjang masih di puncak lambungannya pada bingkai ke-70
		var turun := false
		for i in 180:
			await get_tree().physics_frame
			tinggi = maxf(tinggi, m.ball.global_position.y)
			if i > 25 and (m.ball.holder != null or m.ball.global_position.y < 0.3):
				turun = true
				break
		_cek(turun, "umpan jauh turun dalam 3 detik")
		jauh.append(m.ball.global_position.x)
		_cek(tinggi > 0.8, "umpan jauh melambung %.1f m" % tinggi)
	_cek(jauh[1] > jauh[0] + 7.0, "umpan ditahan lebih lama jatuh lebih jauh: %.1f lalu %.1f m" % jauh)
	# X ditahan: mendatangi bola sendiri. R1+X lebih cepat
	var lama := []
	for lari in [false, true]:
		_atur_laga(m, 1, 9.0)
		m.role_of(1, 4).stun = 3.0
		if lari:
			await _pencet(JOY_BUTTON_RIGHT_SHOULDER)
		await _pencet(JOY_BUTTON_A)
		var n := 0
		while n < 240 and m.ball.holder != null and m.ball.holder.team == 1 and m.flat_dist(m.human.global_position, m.ball.global_position) > 1.3:
			await get_tree().physics_frame
			n += 1
		lama.append(m.human.global_position.length() / maxf(n, 1) * 60.0)
		await _pencet(JOY_BUTTON_A, false)
		await _pencet(JOY_BUTTON_RIGHT_SHOULDER, false)
	_cek(lama[0] > 2.0 and lama[1] > lama[0] + 0.3, "X mengejar %.1f m/dtk, R1+X %.1f m/dtk" % lama)
	# kotak: teman ikut menekan; segitiga: kiper maju
	_atur_laga(m, 1, 9.0)
	await _pencet(JOY_BUTTON_X)
	await _maju(2)
	_cek(m.bantu_tekan[0], "kotak ditahan: teman ikut menekan")
	await _pencet(JOY_BUTTON_X, false)
	await _maju(2)
	_cek(not m.bantu_tekan[0], "kotak dilepas")
	var gk: Node = m.gk_of(0)
	var maju := []
	for tekan in [false, true]:
		_atur_laga(m, 1, 4.0)
		gk.taruh(Vector3(-19.0, 0, 0), Vector3(1, 0, 0))
		if tekan:
			await _pencet(JOY_BUTTON_Y)
		m.role_of(1, 4).stun = 2.0
		await _maju(75)
		maju.append(gk.global_position.x)
		await _pencet(JOY_BUTTON_Y, false)
	_cek(maju[1] > maju[0] + 1.5, "segitiga ditahan: kiper maju dari %.1f ke %.1f" % maju)
	# L1 dan stik kanan mengganti pemain
	_atur_laga(m, 1, 9.0)
	var awal = m.human
	await _pencet(JOY_BUTTON_LEFT_SHOULDER)
	await _pencet(JOY_BUTTON_LEFT_SHOULDER, false)
	_cek(m.human != awal, "L1 mengganti pemain")
	_atur_laga(m, 1, 9.0)
	m.role_of(0, 2).taruh(Vector3(0, 0, -7.0), Vector3(1, 0, 0))
	m.role_of(0, 3).taruh(Vector3(0, 0, 7.0), Vector3(1, 0, 0))
	var ke: Vector3 = m.ke_dunia(Vector2(0, -1))
	await _dorong(JOY_AXIS_RIGHT_Y, -1.0)
	await _dorong(JOY_AXIS_RIGHT_Y, 0.0)
	_cek(m.human == m.role_of(0, 2 if ke.z < 0.0 else 3), "stik kanan ke atas: ganti ke pemain di atas")
	# operan ditekan sebelum bola sampai: langsung dioper lagi
	_atur_laga(m, 0)
	m.role_of(0, 2).taruh(Vector3(7.0, 0, 2.0), Vector3(-1, 0, 0))
	m.do_pass(m.human, Vector3(1, 0, 0.25), "biasa", m.role_of(0, 2))
	await _maju(14)
	await _pencet(JOY_BUTTON_A)
	await _pencet(JOY_BUTTON_A, false)
	var sentuh := false
	for i in 70:
		await _maju(1)
		sentuh = sentuh or m._last_kicker == m.role_of(0, 2)
	_cek(sentuh, "X sebelum bola sampai: satu sentuhan")
	await _dorong(JOY_AXIS_LEFT_X, 1.0)
	# tombol ditukar dari Atur
	Settings.pad_tombol["oper"] = "B"
	Settings.pad_tombol["umpan"] = "A"
	_atur_laga(m, 0)
	await _pencet(JOY_BUTTON_A)
	_cek(m.isi_jenis[0] == "p_umpan" and m.isi[0] >= 0.0, "tombol yang ditukar di Atur dipakai di laga")
	await _pencet(JOY_BUTTON_A, false)
	Settings.pad_tombol = h_stik.awal()
	await _maju(30)
	_atur_laga(m, 0)

func _pad(m: Node) -> void:
	var h = m.hud
	while m.human.siap:      # umpan dari uji sebelumnya masih diayunkan
		await _bingkai(1)
	m.state = "play"
	m.setpiece_taker = null
	m.ball.place(m.human.global_position)
	m._give(m.human)
	var tekan := []
	h.aksi_tekan.connect(func(n: String) -> void: tekan.append(n))
	await _dorong(JOY_AXIS_LEFT_X, 0.1)
	_cek(not Pad.aktif and h.joy == Vector2.ZERO, "stik goyang sedikit diabaikan")
	await _dorong(JOY_AXIS_LEFT_X, 1.0)
	_cek(Pad.aktif and h.joy.x > 0.95 and h.pakai_pad(), "stik kiri menggerakkan pemain, tombol layar berganti petunjuk")
	await _pencet(JOY_BUTTON_RIGHT_SHOULDER)
	_cek(h.is_down("lari"), "R1 lari")
	await _pencet(JOY_BUTTON_RIGHT_SHOULDER, false)
	_cek(not h.is_down("lari"), "R1 dilepas")
	m._give(m.human)
	await _dorong(JOY_AXIS_RIGHT_Y, -1.0)
	await _dorong(JOY_AXIS_RIGHT_Y, -0.9)
	_cek(tekan.count("gocek_atas") == 1, "stik kanan gocek sekali: %s" % [tekan])
	await _dorong(JOY_AXIS_RIGHT_Y, 0.0)
	tekan.clear()
	await _dorong(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _dorong(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_cek(tekan == ["gocek"], "R2 diketuk: gocek %s" % [tekan])
	await _pencet(JOY_BUTTON_START)
	_cek(get_tree().paused and h.joy == Vector2.ZERO, "Start menjeda")
	tekan.clear()
	await _pencet(JOY_BUTTON_X)
	await _pencet(JOY_BUTTON_X, false)
	_cek(tekan.is_empty() and get_viewport().gui_get_focus_owner() != null, "saat jeda stik memilih menu, tidak menendang")
	await _pencet(JOY_BUTTON_START)
	await _bingkai(2)
	_cek(not get_tree().paused and h.joy.x > 0.95, "lanjut main, arah stik masih terbaca")
	await _pad_pes(m)
	m._give(m.human)
	await _pencet(JOY_BUTTON_X)
	_cek(m.charge >= 0.0, "kotak mengisi tenaga tembakan")
	var s := InputEventScreenTouch.new()
	s.position = Vector2(640, 300)
	s.pressed = true
	Pad._input(s)
	await _bingkai(2)
	_cek(not Pad.aktif and h.joy == Vector2.ZERO and not h.pad1.ditekan("tembak"), "layar disentuh, tombol layar kembali")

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
		_jari([t.pusat(n), t.pusat(n) + Vector2(-20, 0), Vector2(90 + (i % 4) * 170, 250 + (i / 4) * 170)])
	var pas := true
	for n in t.NAMA:
		pas = pas and t.pusat(n).distance_to(Vector2(90 + (t.NAMA.keys().find(n) % 4) * 170, 250 + (t.NAMA.keys().find(n) / 4) * 170)) < 1.0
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
	_jari([t.pusat("stik"), t.pusat("stik") + Vector2(30, 0), Vector2(vs.x * 0.45, vs.y - 110)])
	_jari([t.pusat("tendang"), t.pusat("tendang") + Vector2(-30, 0), Vector2(150, vs.y - 110)])
	var simpan := [Settings.letak.duplicate(), Settings.besar.duplicate()]
	Settings.letak = {}
	Settings.load_settings()
	_cek(Settings.letak.size() == 8 and Settings.letak["tendang"].distance_to(simpan[0]["tendang"]) < 0.001, "letak tersimpan")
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
	_sentuh(h, Vector2(vs.x * 0.45, vs.y - 110), true)
	_cek(h.joy_active, "di laga, stik ada di tempat barunya")
	_sentuh(h, Vector2(vs.x * 0.45, vs.y - 110), false)
	await _pad(m)
	# tombol kamera di HUD: sudut berganti berurutan, kembali ke awal, dan tersimpan
	Settings.kamera = 0
	var kr: Rect2 = h.kamera_rect()
	_cek(kr.size.x > 0.0 and not kr.intersects(h.pause_rect()), "tombol kamera di samping tombol jeda")
	_sentuh(h, kr.get_center(), true)
	_sentuh(h, kr.get_center(), false)
	_cek(Settings.kamera == 1, "ketuk tombol kamera mengganti sudut")
	for i in 4:
		m.ganti_kamera()
	_cek(Settings.kamera == 0, "sudut kamera berputar melewati Dekat kembali ke Siaran")
	Settings.kamera = 4
	Settings.save_settings()
	Settings.kamera = 0
	Settings.load_settings()
	_cek(Settings.kamera == 4, "sudut Dekat tersimpan")
	Settings.kamera = 0
	Settings.save_settings()
	m.toggle_pause()
	m._atur_tombol()
	_cek(h.menata and not m.papan.visible, "buka dari jeda")
	m.toggle_pause()
	_cek(not h.menata and m.papan.visible and get_tree().paused, "tombol kembali menutup pengaturannya dulu")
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
	for tab in [[0, "nama tim"], [2, "nama pemain"]]:
		App.LAYAR["tim"]._kini = tab[0]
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
