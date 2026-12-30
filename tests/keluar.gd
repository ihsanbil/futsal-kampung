extends Node
## Bola yang sudah keluar tidak boleh jadi gol: bola dilambungkan ke belakang gawang dari banyak arah,
## lalu laga dibiarkan jalan sampai tendangan gawang atau sudut selesai. Tembakan yang benar benar masuk tetap gol.
## BAGIAN=0..2 menjalankan sepertiganya. godot --headless --fixed-fps 60 --path . res://tests/keluar.tscn
const Match = preload("res://scripts/match.gd")
var m
var salah := 0

func _cek(ok: bool, t: String) -> void:
	print("KELUAR: ", "" if ok else "GAGAL ", t)
	salah += int(not ok)

func _tunggu(d: float) -> void:
	for i in int(d * 60.0):
		await get_tree().physics_frame

func _baru(benih: int) -> void:
	if m != null:
		m.queue_free()
		await _tunggu(0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(2, 2, rng))]})
	add_child(m)
	m.rng.seed = benih
	m.set_process(false)
	m._on_press("oper")
	await _tunggu(1.0)

func _siap(sisi: float) -> void:
	m._antre.clear()
	m.ball.holder = null
	m.ball.in_hands = false
	m.ball.freeze = false
	m._pantul = {}
	m.setpiece_taker = null
	m.state = "play"
	for p in m.players:
		p.stun = 0.0
		if p.role != 0:
			p.taruh(Vector3(-sisi * (4.0 + p.role * 1.5), 0, 6.0 if p.team == 0 else -6.0), Vector3(1, 0, 0))
		else:      # kiper maju dari garisnya: bola ini harus keluar, bukan ditangkapnya lebih dulu
			p.taruh(Vector3(signf(p.global_position.x) * (m.HX - 4.5), 0, 0), Vector3(-signf(p.global_position.x), 0, 0))

## Melepas bola dari dekat gawang, seolah ditendang tim itu.
func _lepas(dari: Vector3, laju: Vector3, tim: int) -> void:
	m.ball.place(dari)
	m.ball.global_position = dari
	m._bola_kini = dari      # bola memang sudah di sana, bukan melompat dari dalam lapangan
	m._bola_lalu = dari
	m.ball.linear_velocity = laju
	m.ball.last_team = tim
	m.ball.last_touch = m.role_of(tim, 4)

## Kiper dan pemain disingkirkan: hanya garis gawangnya yang diuji.
func _garis(dari: Vector3, laju: Vector3) -> String:
	await _baru(5)
	_siap(signf(dari.x))
	for p in m.players:
		p.stun = 9.0
		if p.role == 0:
			p.taruh(Vector3(p.global_position.x * 0.5, 0, 9.0), Vector3(1, 0, 0))
	await _tunggu(0.05)
	_lepas(dari, laju, 0)
	for t in 150:
		await get_tree().physics_frame
		if m.state == "goal":
			return "gol"
		if m.state == "ambil":
			return m._jenis_mati
	return m.state

func _masuk() -> void:
	for sisi in [1.0, -1.0]:
		for it in [["menyusur tanah", Vector3(17, 0.11, 0), Vector3(12, 0, 0)], ["pelan sekali", Vector3(19.4, 0.11, 0.6), Vector3(1.6, 0, 0)],
				["geledek", Vector3(12, 0.3, 0), Vector3(34, 2.5, 0)], ["pojok atas", Vector3(16, 1.2, 0.6), Vector3(22, 3.2, 2.9)],
				["dekat tiang", Vector3(17, 0.11, -1.2), Vector3(14, 0, 0)], ["melambung turun ke gawang", Vector3(17.0, 2.6, 0), Vector3(6, 0.4, 0)]]:
			var h: String = await _garis(it[1] * Vector3(sisi, 1, 1), it[2] * Vector3(sisi, 1, 1))
			_cek(h == "gol", "%s di sisi %d: %s" % [it[0], sisi, h])
		for it in [["di atas mistar", Vector3(16, 1.6, 0), Vector3(20, 6, 0)], ["di samping tiang", Vector3(17, 0.11, 1.9), Vector3(12, 0, 0)]]:
			var h: String = await _garis(it[1] * Vector3(sisi, 1, 1), it[2] * Vector3(sisi, 1, 1))
			_cek(h in ["gawang", "sudut"], "%s di sisi %d: %s" % [it[0], sisi, h])
		# laga dipaksa jalan lagi selagi bola menggelinding di belakang gawang
		var h: String = await _garis(Vector3(23.0 * sisi, 0.11, 0.2), Vector3(-6.0 * sisi, 0, 0))
		_cek(h in ["gawang", "sudut"], "menggelinding ke jaring dari belakang, sisi %d: %s" % [sisi, h])

func _ready() -> void:
	seed(4)
	get_tree().create_timer(400.0, true, false, true).timeout.connect(func() -> void:
		print("KELUAR GAGAL: berhenti di tengah")
		get_tree().quit(1))
	var bagian := OS.get_environment("BAGIAN")
	await _baru(11)
	var kasus := []
	for sisi in [1.0, -1.0]:
		for z in [-2.4, -0.9, 0.0, 1.1, 2.6]:
			for v in [Vector3(5, 7.0, 0), Vector3(9, 5.5, -signf(z) * 1.5), Vector3(3.2, 6.5, 0)]:
				for tim in [0, 1]:
					kasus.append([sisi, z, v, tim])
	var gol_salah := []
	var jenis := {}
	for i in kasus.size():
		if bagian != "" and i % 3 != int(bagian):
			continue
		var k: Array = kasus[i]
		_siap(k[0])
		var skor: Array = m.score.duplicate()
		_lepas(Vector3(k[0] * 18.6, 0.5, k[1]), Vector3(k[0] * k[2].x, k[2].y, k[2].z), k[3])
		var keluar := false
		var jejak := []
		for t in 420:
			await get_tree().physics_frame
			jejak.append("%s%.1f %s%s (%.1f %.1f %.1f)" % [m.state, m.state_t, "tangan" if m.ball.in_hands else "", "kaki" if m.ball.holder != null and not m.ball.in_hands else "", m.ball.global_position.x, m.ball.global_position.y, m.ball.global_position.z])
			if m.state in ["ambil", "kartu"] and m._jenis_mati == "bebas" and not keluar:
				break      # kiper menerima umpan balik kawan: urusan lain
			if m.state == "ambil" and not keluar:
				keluar = true
				jenis[m._jenis_mati] = int(jenis.get(m._jenis_mati, 0)) + 1
			# pemain yang memegang kiper langsung bergerak dan melempar begitu bola di tangannya
			if keluar and m.state == "setpiece" and m.setpiece_taker == m.human and int(m.state_t * 60.0) == 6:
				m.human.move_dir = Vector3(-k[0], 0, 0.4)
				m._on_press("oper")
				m._on_release("oper", 0.1)
			if m.score != skor:
				if keluar:
					gol_salah.append("%s keadaan %s bola %s" % [str(k), m.state, str(m.ball.global_position)])
					if OS.get_environment("JEJAK") != "":
						for x in range(maxi(0, jejak.size() - 90), jejak.size(), 6):
							print("  ", jejak[x])
				break
			if keluar and m.state == "play" and m.state_t > 0.8:
				break
		if m.score != skor or m.state == "goal":
			await _baru(11 + i)
	_cek(int(jenis.get("gawang", 0)) > 2 and int(jenis.get("sudut", 0)) > 2, "bola keluar jadi tendangan gawang dan sudut: %s" % str(jenis))
	_cek(gol_salah.is_empty(), "bola yang sudah keluar tidak pernah jadi gol, salah %d %s" % [gol_salah.size(), str(gol_salah.slice(0, 4))])
	if bagian in ["", "0"]:
		await _masuk()
	print("KELUAR ", "OK" if salah == 0 else "GAGAL %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
