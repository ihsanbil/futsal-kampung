extends "res://tests/gaya.gd"
## Operan gaya, adu bahu, potong operan, blok, jatuh, dan semua selebrasi.
## godot --headless --fixed-fps 60 --path . res://tests/aksi.tscn

func _ready() -> void:
	seed(4)
	# tumit: teman di belakang; bola harus melaju ke teman itu
	var a = await _baru()
	var b = m.role_of(0, 2)
	b.taruh(Vector3(2, 0, 0.5), Vector3(1, 0, 0))
	m.do_pass(a, Vector3(-1, 0, 0), "oper", b)
	await _maju(25)
	_cek(a.aksi_nama == "tumit_oper" and m.ball.linear_velocity.x < -5.0, "tumit: %s, bola %.1f m/dtk" % [a.aksi_nama, m.ball.linear_velocity.x])
	# umpan pantul papan, kembali ke teman di depan
	a = await _baru()
	b = m.role_of(0, 2)
	a.taruh(Vector3(-4, 0, 7.5), Vector3(1, 0, 0))
	m.ball.place(Vector3(-3.55, 0, 7.5))
	m._give(a)
	b.taruh(Vector3(3, 0, 4.0), Vector3(1, 0, 0))
	b.stun = 0.0
	m.human = a
	m.do_pass(a, Vector3(0.2, 0, 1), "oper")
	var jauh := 0.0
	var sampai := false
	for i in 150:
		await get_tree().physics_frame
		jauh = maxf(jauh, m.ball.global_position.z)
		if m.ball.holder == b:
			sampai = true
			break
	_cek(sampai and jauh > 11.5 and m.state == "play", "umpan pantul: bola sampai z %.1f, diterima teman %s, %s" % [jauh, sampai, m.state])
	# adu bahu
	var menang := 0
	var adu := 0
	a = await _baru()
	var l = m.role_of(1, 4)
	for k in 300:      # menang rebutan itu undian sekitar 1 dari 7, jadi perlu banyak percobaan
		m._bahu_t = 0.0
		a.taruh(Vector3(-6, 0, 0), Vector3(1, 0, 0))
		l.taruh(Vector3(-6, 0, 0.8), Vector3(1, 0, 0))
		m.ball.place(Vector3(-5.55, 0, 0))
		m._give(a)
		a.velocity = Vector3(5, 0, 0)
		l.velocity = Vector3(5, 0, 0)
		a.kebal_t = 0.0
		a.stamina = 0.6      # agak lelah, supaya peluangnya jauh dari batas terendah
		m._adu_bahu()
		adu += int(l.aksi_nama.begins_with("bahu"))
		menang += int(m.ball.holder == null)
	_cek(adu == 300 and menang > 15 and menang < 150, "adu bahu: %d kali, bola lepas %d" % [adu, menang])
	# melompat memotong operan
	a = await _baru()
	b = m.role_of(0, 2)
	var d = m.role_of(1, 4)
	a.taruh(Vector3(-6, 0, 0), Vector3(1, 0, 0))
	m.ball.place(Vector3(-5.5, 0, 0))
	m._give(a)
	b.taruh(Vector3(6, 0, 0), Vector3(-1, 0, 0))
	d.taruh(Vector3(0, 0, 1.4), Vector3(-1, 0, 0))
	m.do_pass(a, Vector3(1, 0, 0), "oper", b)
	var lompat := false
	for i in 90:
		await get_tree().physics_frame
		if not lompat and not m._bisa_terkam(d).is_empty():
			lompat = true
			m.slide(d)
		lompat = lompat or d.aksi_nama == "intersep"
		if m.ball.last_touch == d:
			break
	_cek(lompat and m.ball.last_touch == d, "potong operan: melompat %s, kena %s" % [lompat, m.ball.last_touch == d])
	# sapuan bersih menjatuhkan lawan
	a = await _baru()
	d = m.role_of(1, 4)
	d.taruh(Vector3(10.4, 0, 0), Vector3(-1, 0, 0))
	m.slide(d)
	m._slides()
	_cek(a.aksi_nama == "jatuh" and a.stun > 1.0, "sapuan: lawan %s" % a.aksi_nama)
	# semua selebrasi berjalan, lalu kickoff bersih
	for g in ["lutut", "samba", "bola", "ejek", "pukul", "salto_gol", "bangga", "lambai"]:
		a = await _baru()
		m.ball.last_touch = a
		m._goal(0)
		m._gaya_rayakan = g
		var pernah := {}
		for i in 1200:
			await get_tree().physics_frame
			pernah[a.aksi_nama] = true
			if m.state != "goal":
				break
		await _maju(20)
		var ada: bool = pernah.has("juggling" if g == "bola" else g)
		_cek(ada and m.state == "kickoff" and a.lintas == "" and a.lutut_t <= 0.0 and Engine.time_scale == 1.0 and m.ball.global_position.length() < 1.5, "selebrasi %s: tampil %s, lalu %s, bola %s" % [g, ada, m.state, m.ball.global_position.snapped(Vector3.ONE * 0.1)])
	print("AKSI: ", "SEMUA LULUS" if salah == 0 else "%d GAGAL" % salah)
	get_tree().quit(1 if salah > 0 else 0)

func _maju(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
