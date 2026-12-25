extends Node
## Stik: kombinasi seperti PES, dan stik tak dikenal (PS2 lewat konverter USB) yang dikenalkan tombol demi tombol.
const Match = preload("res://scripts/match.gd")
const Kenal = preload("res://scripts/kenal.gd")
const Stik = preload("res://scripts/stik.gd")
var salah := 0
var m

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _b(i: int, turun := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = i
	e.pressed = turun
	return e

func _s(i: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = i
	e.axis_value = v
	return e

## urut: jawaban tiap langkah: bilangan = tombol, [sumbu, nilai] atau [sumbu, nilai, diam] = sumbu, null = dilewati.
func _kenalkan(urut: Array) -> PackedStringArray:
	var k = Kenal.new(0)
	var hasil := [""]
	k.selesai.connect(func(p: String) -> void: hasil[0] = p)
	for j in urut:
		var i: int = k.i
		if j == null:
			k.lewati()
		elif j is Array:
			if j.size() > 2:
				k.masuk(_s(j[0], j[2]))
			k.masuk(_s(j[0], j[1] * 0.5))
			k.detik(0.05)
			if k.i != i:
				_cek(false, "langkah %d terlalu cepat" % i)
			k.masuk(_s(j[0], j[1]))
			for n in 30:
				k.detik(0.02)
				if k.i != i:
					break
			k.masuk(_s(j[0], j[2] if j.size() > 2 else 0.0))
			k.detik(0.02)
		else:
			k.masuk(_b(j))
			k.masuk(_b(j, false))
		if k.i != i + 1:
			_cek(false, "langkah %d (%s) tidak maju" % [i, Kenal.LANGKAH[i][0]])
	return hasil[0].split(",")

func _punya(p: PackedStringArray, isi: Array) -> bool:
	for x in isi:
		if not x in p:
			print("   tidak ada ", x, " di ", ",".join(p))
			return false
	return true

func _pad(i: int, turun := true) -> void:
	m.hud.pad1.baca(_b(i, turun), true)

func _laga(jarak: float, z := 0.0, tanpa_kiper := true) -> void:
	if m != null:
		m.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	m = Match.new({"mode": "laga", "lapangan": "gor", "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(3, 1, rng))]})
	add_child(m)
	m.rng.seed = 7
	m.set_process(false)
	m._on_press("oper")
	for f in 40:
		await get_tree().physics_frame
	m._antre.clear()
	m.state = "play"
	for p in m.players:
		p.siap = false
		if p.team == 1 and (tanpa_kiper or p.role != 0):
			p.taruh(Vector3(-15 + p.role, 0, 8), Vector3(1, 0, 0))
	var c = m.role_of(0, 4)
	var s: float = m.attack_sign(0)
	c.taruh(Vector3((Match.HX - jarak) * s, 0, z), Vector3(s, 0, 0))
	m.ball.place(c.global_position + c.facing * 0.5)
	m._give(c)
	m.human = c
	m.hud.pad1.bersih()
	await get_tree().physics_frame

## Menembak dengan tombol yang diberikan, lalu mengikuti bolanya sampai garis gawang.
func _tembakan(jarak: float, z: float, tekan: Array, tahan: float) -> Dictionary:
	await _laga(jarak, z)
	for t in tekan:
		_pad(t)
	var skor: int = m.score[0]
	m.charge = tahan
	_pad(JOY_BUTTON_X, false)
	var h := {"puncak": 0.0, "gol": false, "laju": 0.0, "belok": 0.0, "cara": m.human.cara_tembak}
	var awal := Vector3.INF
	var arah := Vector3.ZERO
	for f in 150:
		await get_tree().physics_frame
		if m.ball.holder != null:
			continue
		if awal == Vector3.INF:
			awal = m.ball.global_position
			arah = m.ball.linear_velocity
			arah.y = 0
			h["laju"] = arah.length()
			arah = arah.normalized()
		var d: Vector3 = m.ball.global_position - awal
		if absf(m.ball.global_position.x) < Match.HX:
			h["puncak"] = maxf(h["puncak"], m.ball.global_position.y)
			h["belok"] = maxf(h["belok"], absf(d.x * arah.z - d.z * arah.x))
		if m.score[0] > skor:
			h["gol"] = true
			break
	return h

func _ready() -> void:
	# konverter PS2 umum: segitiga 0, bulat 1, silang 2, kotak 3, L2 4, R2 5, L1 6, R1 7, Select 8, Start 9, L3 10, R3 11, arah lewat topi (11..14)
	var p := _kenalkan([2, 1, 3, 0, 6, 7, 4, 5, 9, 11, null, null, [2, 1.0], [3, -1.0]])
	_cek(_punya(p, ["a:b2", "b:b1", "x:b3", "y:b0", "leftshoulder:b6", "rightshoulder:b7", "lefttrigger:b4", "righttrigger:b5", "start:b9", "rightstick:b11", "leftstick:b10",
		"rightx:a2", "righty:a3", "leftx:a0", "lefty:a1", "dpup:h0.1", "dpleft:h0.8"]) and not "dpup:b11" in p, "konverter PS2 dengan arah topi")
	# arah sebagai tombol 12 atas, 13 kanan, 14 bawah, 15 kiri; stik kanan memakai sumbu 5 dan 2
	p = _kenalkan([2, 1, 3, 0, 6, 7, 4, 5, 8, 11, 12, 13, [5, 1.0], [2, -1.0]])
	_cek(_punya(p, ["dpup:b12", "dpright:b13", "dpdown:b14", "dpleft:b15", "rightx:a5", "righty:a2"]), "konverter PS2 dengan arah tombol")
	# arah 10 atas, 11 bawah, 12 kiri, 13 kanan; pelatuk analog diam di -1; stik kanan terbalik
	p = _kenalkan([0, 1, 2, 3, 4, 5, [4, 1.0, -1.0], [5, 1.0, -1.0], 7, 9, 10, 13, [2, -1.0], [3, 1.0]])
	_cek(_punya(p, ["dpup:b10", "dpdown:b11", "dpleft:b12", "dpright:b13", "lefttrigger:a4", "righttrigger:a5", "rightx:a2~", "righty:a3~"]), "pelatuk analog dan stik kanan terbalik")
	# dua pelatuk berbagi satu sumbu
	p = _kenalkan([0, 1, 2, 3, 4, 5, [2, 1.0], [2, -1.0], 7, 9, null, null, [3, 1.0], [4, -1.0]])
	_cek(_punya(p, ["lefttrigger:+a2", "righttrigger:-a2", "rightx:a3", "righty:a4"]), "dua pelatuk di satu sumbu")
	for n in [["PS2 Controller", true], ["TwinShock PS2 Controller", true], ["Twin USB Joystick", true], ["Xbox 360 Controller", false], ["Generic USB Joystick", false]]:
		_cek(Pad._ps(n[0].to_lower()) == n[1], "gambar tombol %s: %s" % [n[0], "PlayStation" if n[1] else "Xbox"])

	# kombinasi, sampai ke tujuan lewat tombol sungguhan
	var biasa := await _tembakan(9.0, 0.0, [JOY_BUTTON_X], 0.5)
	var cungkil := await _tembakan(9.0, 0.0, [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_X], 0.5)
	_cek(cungkil["cara"] == "cungkil" and cungkil["puncak"] > 2.3 and cungkil["gol"] and cungkil["laju"] < biasa["laju"] * 0.75,
		"L1 + kotak: cungkil naik %.1f m lalu masuk (tembakan biasa %.1f m)" % [cungkil["puncak"], biasa["puncak"]])
	for j in [6.0, 13.0]:
		var c := await _tembakan(j, 1.0, [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_X], 0.4)
		_cek(c["puncak"] > 2.2 and c["gol"], "cungkil dari %d m masuk, naik %.1f m" % [j, c["puncak"]])
	m.hud.pad1.baca(_s(JOY_AXIS_TRIGGER_RIGHT, 0.0), true)
	await _laga(12.0)
	_pad(JOY_BUTTON_X)
	m.hud.pad1.baca(_s(JOY_AXIS_TRIGGER_RIGHT, 1.0), true)
	_cek(m.charge >= 0.0 and m.human.cara_tembak == "terarah", "kotak + R2: tembakan terarah, tidak jadi gocek")
	var masuk := 0
	var belok := 0.0
	for i in 6:
		await _laga(12.0)
		m.rng.seed = 30 + i
		m.human.cara_tembak = "terarah"
		m._lepas_tembak(m.human, 0.55, 1.0 if i % 2 == 0 else -1.0, false, false)
		var skor: int = m.score[0]
		var awal: Vector3 = m.ball.global_position
		var arah: Vector3 = m.ball.linear_velocity.normalized()
		for f in 90:
			await get_tree().physics_frame
			var d: Vector3 = m.ball.global_position - awal
			if absf(m.ball.global_position.x) < Match.HX:
				belok = maxf(belok, absf(d.x * arah.z - d.z * arah.x))
			if m.score[0] > skor:
				masuk += 1
				break
	_cek(masuk >= 5 and belok > 0.35, "tembakan terarah: %d dari 6 masuk, berbelok %.1f m" % [masuk, belok])
	await _laga(10.0)
	_pad(JOY_BUTTON_X)
	m.charge = 0.4
	_pad(JOY_BUTTON_A)
	_cek(m.charge < 0.0 and m.human.gocek_jenis == "palsu_tembak" and m.human.gocek_t > 0.0, "kotak lalu silang: tipuan tembak")
	_pad(JOY_BUTTON_X, false)
	_pad(JOY_BUTTON_A, false)
	_cek(m.ball.holder == m.human, "bolanya tetap di kaki")
	await _laga(16.0)
	var c = m.human
	var x0: float = c.global_position.x * m.attack_sign(0)
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	_pad(JOY_BUTTON_A)
	for f in 110:
		await get_tree().physics_frame
	var maju: float = c.global_position.x * m.attack_sign(0) - x0
	_cek(m.human != c and maju > 5.0, "L1 + silang: pengoper berlari maju %.1f m" % maju)
	print("STIK: ", "SEMUA LULUS" if salah == 0 else "%d GAGAL" % salah)
	get_tree().quit(salah)
