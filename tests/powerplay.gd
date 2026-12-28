extends Node
## Tes kiper powerplay: tombol, titik dukung, mati sendiri saat bola hilang,
## AI tertinggal ikut maju, dan operan ke kiper melewati garis tengah sah.
## Jalankan: godot --headless --fixed-fps 60 --path . res://tests/powerplay.tscn
## FOTO_DIR=/folder juga memotret laga dengan tombol POWER menyala (perlu layar).
const Match = preload("res://scripts/match.gd")
const Hud = preload("res://scripts/hud.gd")
var m
var _gagal := 0

func _cek(benar: bool, ket: String) -> void:
	print("POWERPLAY: ", "benar  " if benar else "GAGAL  ", ket)
	if not benar:
		_gagal += 1

func _tunggu(d: float) -> void:
	for i in int(d * 60.0):
		await get_tree().physics_frame

func _baru() -> void:
	if m != null:
		m.queue_free()
		await _tunggu(0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gor", "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(2, 2, rng))]})
	add_child(m)
	m.rng.seed = 11
	m._on_press("oper")
	await _tunggu(1.2)
	m._antre.clear()
	m.ball.holder = null
	m.state = "play"
	for p in m.players:
		p.stun = 0.0

func _bola_ke(p, pos: Vector3, hadap: Vector3) -> void:
	p.taruh(pos, hadap)
	m.ball.place(pos + hadap * 0.5)
	m._give(p)

func _ready() -> void:
	seed(5)
	_cek(Hud.BTN.has("power"), "tombol POWER ada di HUD")
	for sus in Hud.SUSUNAN:
		_cek(Hud.SUSUNAN[sus].has("power"), "tombol POWER ada di susunan %s" % sus)

	# Menyalakan saat tim menguasai bola di daerah lawan
	await _baru()
	var pivo = m.role_of(0, 4)
	var gk = m.gk_of(0)
	_bola_ke(pivo, Vector3(8, 0, 2), Vector3(1, 0, 0))
	m.human = pivo
	_cek(m.kiper.boleh_power(0), "boleh powerplay saat menguasai bola")
	m._on_press("power")
	_cek(m.kiper.power[0], "tombol POWER menyalakan powerplay")
	_cek(m.hud.ada_power(), "tombol POWER tampil saat menyerang")
	var titik: Vector3 = m.kiper.titik_power(0)
	_cek(titik.x > -6.0 and titik.x < 8.0, "titik dukung di belakang bola, tidak menempel gawang lawan (x %.1f)" % titik.x)
	var awal: float = gk.global_position.x
	await _tunggu(2.5)
	_cek(gk.global_position.x > awal + 4.0, "kiper maju jauh dari gawangnya (%.1f ke %.1f)" % [awal, gk.global_position.x])

	# Bola hilang ke lawan: powerplay mati sendiri, kiper pulang
	var lawan = m.role_of(1, 4)
	_bola_ke(lawan, Vector3(6, 0, -2), Vector3(-1, 0, 0))
	await _tunggu(0.2)
	_cek(not m.kiper.power[0], "powerplay mati sendiri saat bola hilang")

	# Tidak boleh menyalakan saat lawan menguasai bola
	_cek(not m.kiper.boleh_power(0), "tidak boleh powerplay saat bertahan")
	m._on_press("power")
	_cek(not m.kiper.power[0], "tombol POWER ditolak saat bertahan")

	# Operan ke kiper powerplay melewati garis tengah: pilihan sah
	await _baru()
	pivo = m.role_of(0, 4)
	gk = m.gk_of(0)
	_bola_ke(pivo, Vector3(9, 0, 0), Vector3(1, 0, 0))
	m.human = pivo
	m._on_press("power")
	gk.taruh(Vector3(3, 0, 0), Vector3(1, 0, 0))
	m._lepas_kiper[0] = true
	var mate = m.best_mate(pivo, Vector3(-1, 0, 0))
	_cek(mate == gk, "oper balik ke kiper powerplay melewati garis tengah dipilih")

	# AI tertinggal di babak kedua ikut powerplay
	await _baru()
	m.auto = true
	m.half = 2
	m.clock = 60.0
	m.score = [1, 0]
	var pivo1 = m.role_of(1, 4)
	_bola_ke(pivo1, Vector3(-8, 0, 0), Vector3(-1, 0, 0))
	m.kiper._power_cek = 0.0
	m.kiper._ai_power(0.1)
	_cek(m.kiper.power[1], "AI tertinggal akhir babak menyalakan powerplay")

	# AI yang sedang unggul tidak ikut maju
	await _baru()
	m.auto = true
	m.half = 2
	m.clock = 60.0
	m.score = [0, 1]
	pivo1 = m.role_of(1, 4)
	_bola_ke(pivo1, Vector3(-8, 0, 0), Vector3(-1, 0, 0))
	m.kiper._power_cek = 0.0
	m.kiper._ai_power(0.1)
	_cek(not m.kiper.power[1], "AI unggul tidak powerplay")

	# Foto laga dengan tombol POWER menyala
	var dir := OS.get_environment("FOTO_DIR")
	if dir != "" and DisplayServer.get_name() != "headless":
		await _baru()
		pivo = m.role_of(0, 4)
		_bola_ke(pivo, Vector3(8, 0, 2), Vector3(1, 0, 0))
		m.human = pivo
		m._on_press("power")
		await _tunggu(2.0)
		DirAccess.make_dir_recursive_absolute(dir)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/powerplay.png")
		print("FOTO: powerplay")

	print("POWERPLAY ", "OK" if _gagal == 0 else "GAGAL %d" % _gagal)
	get_tree().quit(0 if _gagal == 0 else 1)
