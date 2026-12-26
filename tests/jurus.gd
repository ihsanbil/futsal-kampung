extends Node
## Tes jurus tombol JURUS: Sodok Lewat dan Congkel Putar, jeda dan napas anti spam,
## bola terkendali pada timing benar dan lepas pada timing buruk, pemain kedua dan tamu.
## Jalankan: godot --headless --fixed-fps 60 --path . res://tests/jurus.tscn
const Match = preload("res://scripts/match.gd")
const Hud = preload("res://scripts/hud.gd")
var m
var _gagal := 0

func _cek(benar: bool, ket: String) -> void:
	print("JURUS: ", "benar  " if benar else "GAGAL  ", ket)
	if not benar:
		_gagal += 1

func _tunggu(d: float) -> void:
	for i in int(d * 60.0):
		await get_tree().physics_frame

## Laga baru yang sudah berjalan, semua pemain dipinggirkan supaya tidak ikut campur.
func _baru() -> void:
	if m != null:
		m.queue_free()
		await _tunggu(0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(2, 2, rng))]})
	add_child(m)
	m.rng.seed = 11
	m.set_process(false)
	m._on_press("oper")
	await _tunggu(1.2)
	m._antre.clear()
	m.ball.holder = null
	m.state = "play"
	for p in m.players:
		p.stun = 0.0
		p.tackle_cool = 0.0
		p.jurus_cool = 0.0
		p.stamina = 1.0
		if p.role != 0:
			p.taruh(Vector3(-15.0 + p.role * 1.5, 0, 8.5 if p.team == 0 else -8.5), Vector3(1, 0, 0))

func _bola_ke(p, pos: Vector3, hadap: Vector3) -> void:
	p.taruh(pos, hadap)
	m.ball.place(pos + hadap * 0.5)
	m._give(p)

func _ready() -> void:
	seed(5)
	# tombol JURUS ada di HUD dan tidak menimpa tombol GOCEK di kedua susunan bawaan
	_cek(Hud.BTN.has("jurus"), "tombol JURUS ada di HUD")
	for sus in Hud.SUSUNAN:
		var j: Vector2 = Hud.SUSUNAN[sus]["jurus"][0]
		var g: Vector2 = Hud.SUSUNAN[sus]["gocek"][0]
		_cek(j.distance_to(g) > Hud.SUSUNAN[sus]["jurus"][1] + Hud.SUSUNAN[sus]["gocek"][1], "tombol JURUS tidak menimpa GOCEK (%s)" % sus)

	# Sodok Lewat terpicu: bola lepas bebas ke depan, napas terkuras, jeda jurus mulai
	await _baru()
	var p = m.role_of(0, 4)
	m.human = m.role_of(0, 1)
	_bola_ke(p, Vector3.ZERO, Vector3(1, 0, 0))
	var napas0: float = p.stamina
	_cek(m.jurus_sodok(p, Vector3(1, 0, 0)), "Sodok Lewat terpicu")
	_cek(m.ball.holder == null and m.ball.linear_velocity.x > 8.0, "bola disodok bebas ke depan (laju %.1f)" % m.ball.linear_velocity.x)
	_cek(p.stamina < napas0 - 0.1, "napas terkuras %.2f" % (napas0 - p.stamina))
	_cek(p.jurus_cool > 1.5, "jeda jurus mulai (%.1f detik)" % p.jurus_cool)
	_cek(p.kick_cool > 0.3, "penyodok tidak bisa langsung mengambil lagi")

	# anti spam: bola dikembalikan paksa, jurus tetap ditolak selama jeda
	m.ball.place(p.global_position + Vector3(0.5, 0, 0))
	m.ball.linear_velocity = Vector3.ZERO
	m._give(p)
	_cek(not m.jurus_sodok(p, Vector3(1, 0, 0)), "Sodok Lewat ditolak selama jeda")
	# napas habis juga menolak
	p.jurus_cool = 0.0
	p.stamina = 0.05
	_cek(not m.jurus_sodok(p, Vector3(1, 0, 0)), "Sodok Lewat ditolak saat napas habis")

	# timing benar: sodok ke ruang kosong, penyodok mengejar dan menguasai lagi
	await _baru()
	p = m.role_of(0, 4)
	m.human = m.role_of(0, 1)
	_bola_ke(p, Vector3(-4, 0, 0), Vector3(1, 0, 0))
	m.jurus_sodok(p, Vector3(1, 0, 0))
	await _tunggu(2.2)
	_cek(m.ball.holder == p, "sodokan ke ruang kosong dikuasai lagi penyodoknya")

	# timing buruk: sodok lurus ke lawan sabar yang membaca arahnya, bola jadi milik lawan
	await _baru()
	p = m.role_of(0, 4)
	var o = m.role_of(1, 4)
	_bola_ke(p, Vector3.ZERO, Vector3(1, 0, 0))
	o.taruh(Vector3(3.2, 0, 0), Vector3(-1, 0, 0))
	m.human = o      # lawan sabar: diam membaca arah sodokan, tidak menyerbu
	m.jurus_sodok(p, Vector3(1, 0, 0))
	await _tunggu(1.2)
	_cek(m.ball.holder == o, "sodokan ke lawan sabar direbut lawan")

	# lawan yang terlanjur menjulurkan kaki kecele oleh sodokan yang melewatinya
	await _baru()
	p = m.role_of(0, 4)
	o = m.role_of(1, 4)
	m.human = m.role_of(0, 1)
	_bola_ke(p, Vector3.ZERO, Vector3(1, 0, 0))
	o.taruh(Vector3(1.6, 0, 0.3), Vector3(-1, 0, 0))
	o.rebut_t = 0.2
	m.jurus_sodok(p, Vector3(1, 0, 0.25))
	_cek(o.stun > 0.0, "lawan menjulur kecele oleh Sodok Lewat")

	# pemain kedua (dan tamu mabar, yang masuk lewat _sebagai_teman yang sama) bisa memakai jurus
	await _baru()
	var q = m.role_of(1, 4)
	m.orang2 = q
	_bola_ke(q, Vector3.ZERO, Vector3(-1, 0, 0))
	m._sebagai_teman(m._on_press.bind("jurus"))
	_cek(m.ball.holder == null and m.ball.linear_velocity.x < -8.0, "pemain kedua bisa Sodok Lewat lewat tombol jurus")
	_cek(Mabar.VERSI >= 9, "protokol mabar naik versi untuk kiriman jurus tamu (versi %d)" % Mabar.VERSI)

	# Congkel Putar terpicu: bola melayang, badan berbalik arah, bola tetap dikuasai
	await _baru()
	p = m.role_of(0, 4)
	m.human = m.role_of(0, 1)
	_bola_ke(p, Vector3.ZERO, Vector3(1, 0, 0))
	napas0 = p.stamina
	_cek(m.jurus_congkel(p, Vector3(0.2, 0, -1)), "Congkel Putar terpicu")
	_cek(p.gocek_jenis == "congkel_putar" and p.jurus_cool > 1.5, "jeda jurus mulai sesudah Congkel Putar")
	_cek(p.stamina < napas0 - 0.13, "napas Congkel Putar terkuras %.2f" % (napas0 - p.stamina))
	await _tunggu(0.36)
	_cek(m.ball.global_position.y > 0.4, "bola Congkel Putar melayang (tinggi %.2f)" % m.ball.global_position.y)
	await _tunggu(0.6)
	_cek(m.ball.holder == p and p.facing.x < -0.5, "keluar Congkel Putar menghadap berlawanan, bola dikuasai (hadap %.2f)" % p.facing.x)

	# jeda bersama: sesudah Congkel Putar, Sodok Lewat dan Congkel Putar berikutnya ditolak
	_cek(not m.jurus_sodok(p, Vector3(-1, 0, 0)), "Sodok Lewat ditolak selama jeda Congkel Putar")
	p.gocek_cool = 0.0
	p.rantai_t = 0.0
	_cek(not m.jurus_congkel(p, Vector3.ZERO), "Congkel Putar ditolak selama jeda")

	# timing buruk: lawan sabar menunggu di sisi tujuan dan merebut saat bola turun
	await _baru()
	p = m.role_of(0, 4)
	o = m.role_of(1, 4)
	_bola_ke(p, Vector3.ZERO, Vector3(1, 0, 0))
	o.taruh(Vector3(-1.05, 0, -0.85), Vector3(0.9, 0, 0.4).normalized())
	m.human = o      # lawan sabar menunggu di sisi tujuan congkelan
	m.jurus_congkel(p, Vector3(0.2, 0, -1))
	await _tunggu(0.45)
	m.try_tackle(o, false)
	await _tunggu(0.6)
	_cek(m.ball.holder != p, "Congkel Putar ke sisi yang dijaga lawan sabar bisa direbut")

	# pemain kedua bisa Congkel Putar lewat tombol jurus ditahan
	await _baru()
	q = m.role_of(1, 4)
	m.orang2 = q
	_bola_ke(q, Vector3.ZERO, Vector3(-1, 0, 0))
	m._sebagai_teman(m._on_press.bind("jurus_tahan"))
	_cek(q.gocek_jenis == "congkel_putar", "pemain kedua bisa Congkel Putar lewat jurus_tahan")

	print("JURUS: SELESAI salah %d" % _gagal)
	get_tree().quit(1 if _gagal > 0 else 0)
