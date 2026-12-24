extends Node
## Dua orang di satu HP: stik pemain 2 menggerakkan badannya sendiri, stik lepas menghentikan laga, dan pemain bisa diganti.
const Match = preload("res://scripts/match.gd")
var gagal := 0
var m

func _cek(b: bool, t: String) -> void:
	print("%s %s" % ["ok   " if b else "GAGAL", t])
	gagal += int(not b)

func _tunggu(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _sumbu(alat: int, s: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = alat
	e.axis = s
	e.axis_value = v
	Input.parse_input_event(e)

func _tombol(alat: int, b: int, turun: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = alat
	e.button_index = b
	e.pressed = turun
	Input.parse_input_event(e)

func _laga(tim2: int, alat: Array) -> void:
	if m != null:
		m.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 2, rng))], "berdua": {"tim2": tim2, "alat": alat}})
	add_child(m)
	await _tunggu(5)
	m._on_press("oper")
	await _tunggu(60)

func _ready() -> void:
	seed(4)
	for tim2 in [1, 0]:
		await _laga(tim2, [0, 1])
		_cek(m.orang2 != null and m.orang2.team == tim2 and m.orang2 != m.human, "pemain 2 memegang tim %d" % tim2)
		m.state = "play"
		m._antre.clear()
		m.ball.place(Vector3(0, 0, 8))
		m.ball.holder = null
		# yang lain dipinggirkan: yang diuji kendalinya, bukan adu badan dengan lawan yang kebetulan berdiri di situ
		var ke := 0
		for p in m.players:
			if p != m.human and p != m.orang2:
				p.taruh(Vector3(-14.0 + ke * 4.0, 0, 8.5), Vector3(0, 0, -1))
				ke += 1
		m.human.taruh(Vector3(-6, 0, -4), Vector3(1, 0, 0))
		m.orang2.taruh(Vector3(6, 0, -4), Vector3(1, 0, 0))
		var a = m.human
		var b = m.orang2
		m._ganti_t = [-9.0, -9.0]
		var xa: float = a.global_position.x
		var xb: float = b.global_position.x
		_sumbu(0, JOY_AXIS_LEFT_X, -1.0)
		_sumbu(1, JOY_AXIS_LEFT_X, 1.0)
		await _tunggu(40)
		_cek(a.global_position.x < xa - 0.8, "stik 1 ke kiri: pemain 1 ke kiri (%.1f m)" % (a.global_position.x - xa))
		_cek(b.global_position.x > xb + 0.8, "stik 2 ke kanan: pemain 2 ke kanan (%.1f m)" % (b.global_position.x - xb))
		_tombol(1, JOY_BUTTON_RIGHT_SHOULDER, true)
		await _tunggu(20)
		_cek(b.sprinting and not a.sprinting, "R1 di stik 2 hanya membuat pemain 2 lari")
		_tombol(1, JOY_BUTTON_RIGHT_SHOULDER, false)
		_sumbu(0, JOY_AXIS_LEFT_X, 0.0)
		_sumbu(1, JOY_AXIS_LEFT_X, 0.0)
		# menembak dari stik 2
		var s: float = m.attack_sign(tim2)
		b = m.orang2
		b.taruh(Vector3(s * 9.0, 0, 0), Vector3(s, 0, 0))
		m.ball.place(Vector3(s * 9.5, 0, 0))
		m._give(b)
		m.state = "play"
		await _tunggu(3)
		_tombol(1, JOY_BUTTON_X, true)
		await _tunggu(20)
		_cek(m.charge2 > 0.1 and m.charge < 0.0, "tenaga tembakan milik pemain 2 sendiri")
		_tombol(1, JOY_BUTTON_X, false)
		await _tunggu(25)
		_cek(m._last_kicker == b and m._last_kind in ["tembak", "geledek"], "pemain 2 menembak")
	# stik 2 lepas
	m.hud._stik_berubah(1, false)
	await get_tree().process_frame
	_cek(get_tree().paused and m.papan != null, "stik lepas: laga berhenti")
	m.lanjutkan()
	_cek(not get_tree().paused and m.orang2 == null, "lanjut: badannya dipegang komputer")
	await _tunggu(30)
	m.hud._stik_berubah(1, true)
	_cek(m.orang2 != null, "stik kembali: pemain 2 memegang lagi")
	# ganti pemain
	m.toggle_pause()
	var lama: String = m.teams[0]["pemain"][2]["nama"]
	var baru: String = m.teams[0]["pemain"][7]["nama"]
	m.papan._ketuk(2)
	m.papan._ketuk(7)
	m.lanjutkan()
	_cek(m.role_of(0, 2).nama == baru and m.role_of(0, 2).no_skuad == 7, "pengganti sudah di lapangan")
	_cek(Data.tim["pemain"][2]["nama"] == lama, "susunan tersimpan tidak ikut berubah")
	await _tunggu(60)
	# kemampuan
	var p = m.role_of(0, 4)
	p.data = p.data.duplicate(true)
	p.data["mampu"]["tembak"] = 97
	_cek(m.beda(p, "tembak") > 0.5, "penembak jago terasa di laga")
	m.segar[0][4] = 0.1
	_cek(m.lelah(p) > 0.9 and m.mutu(p, "oper") < m.strength(0), "pemain lelah menurun")
	print("BERDUA %s" % ("lulus" if gagal == 0 else "%d gagal" % gagal))
	get_tree().quit(mini(gagal, 1))
