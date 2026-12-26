extends Node
## Tiap latihan dijalankan: skor, hitungan waktu, hadiah sekali, dan tutorial sampai tuntas.
## godot --headless --fixed-fps 60 --path . res://tests/latihan.tscn   (FOTO=folder untuk memotret)
const Match = preload("res://scripts/match.gd")
const Latihan = preload("res://scripts/latihan.gd")
var m
var salah := 0

func _cek(ok: bool, t: String) -> void:
	print("LATIHAN: ", "" if ok else "GAGAL ", t)
	salah += int(not ok)

func _mulai(mode: String, sulit := 0) -> void:
	if m != null:
		m.queue_free()
		await get_tree().process_frame
	m = Match.new()
	m.cfg = {"mode": mode, "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 0, RandomNumberGenerator.new()))], "sulit": sulit, "lapangan": "gor",
		"hasil_cb": func(r: Dictionary) -> Dictionary: return Data.hasil_latihan(mode, int(r["skor_latihan"]), sulit)}
	add_child(m)
	await _maju(20)

func _maju(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _foto(n: String) -> void:
	var d := OS.get_environment("FOTO")
	if d != "":
		await _maju(30)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/latihan-%s.png" % [d, n])
		get_tree().quit()
		await _maju(999)

func _ready() -> void:
	seed(3)
	if OS.get_environment("FOTO") != "":
		Settings.quality = 0
	Data.klub.erase("latih")
	Data.klub.erase("gocek")
	var hanya := OS.get_environment("HANYA")
	for t in ["giring", "bebas", "tembak", "rondo", "gocek", "santai", "tutorial"]:
		if hanya == "" or t in hanya.split(","):
			await call("_" + t)
	if hanya == "":
		_hadiah()
	print("LATIHAN: selesai, salah ", salah)
	get_tree().quit(mini(salah, 1))

func _giring() -> void:
	await _mulai("giring")
	await _foto("giring")
	var l = m.latihan
	for i in 8:
		m.human.taruh(l._titik - Vector3(0.5, 0, 0), Vector3(1, 0, 0))
		m.ball.place(l._titik)
		m._give(m.human)
		await _maju(4)
	_cek(m.drill_score >= 8, "giring: %d lingkaran" % m.drill_score)
	m.ball.place(Vector3(0, 0, 12.0))
	m.ball.holder = null
	await _maju(10)
	_cek(m.state == "play" and absf(m.ball.global_position.z) < 9.0, "giring: bola keluar kembali ke lapangan")
	l.waktu = 0.05
	await _maju(20)
	_cek(m.state == "end", "giring: selesai saat waktu habis")

func _bebas() -> void:
	await _mulai("bebas")
	await _foto("bebas")
	var jauh: float = m.flat_dist(m.ball.global_position, Vector3(20, 0, 0))
	_cek(m.state == "siap_penalti" and m.latihan._pagar.size() == 2 and jauh > 7.0, "bebas: pagar %d, jarak %.1f" % [m.latihan._pagar.size(), jauh])
	for i in 5:
		for k in 400:
			if m.state == "siap_penalti" and m.state_t > 0.3:
				break
			await get_tree().physics_frame
		m.shoot(m.human, 0.55, m.rng.randf_range(-1.2, 1.2), true)
		await _maju(30)
	for k in 500:
		if m.state == "end":
			break
		await get_tree().physics_frame
	_cek(m.state == "end" and m.shots == 5, "bebas: %d tendangan, %d gol, %s" % [m.shots, m.drill_score, m.state])

func _tembak() -> void:
	await _mulai("tembak")
	await _foto("tembak")
	var c: Vector3 = m.latihan._cincin[0].global_position
	_cek(m.latihan.nilai_tembak(c) == 3 and m.latihan.nilai_tembak(Vector3(20, 1.0, 0)) == 1, "sasaran bernilai 3, gol biasa 1")

## Jarak pengejar dari jalur operan ke p.
func _lapang(p) -> float:
	var c: Vector3 = m.team_players[1][0].global_position
	return Geometry3D.get_closest_point_to_segment(c, m.human.global_position, p.global_position).distance_to(c)

func _rondo() -> void:
	await _mulai("rondo")
	_cek(m.team_players[1].size() == 1, "kucing-kucingan mudah: satu pengejar")
	await _foto("rondo")
	var ganti := 0
	for i in 900:
		await get_tree().physics_frame
		if i % 45 == 0 and m.ball.holder == m.human and m.state == "play" and m.latihan._jeda <= 0.0:
			var t = null
			for p in m.team_players[0]:
				if p != m.human and (t == null or _lapang(p) > _lapang(t)):
					t = p
			m.do_pass(m.human, (t.global_position - m.human.global_position).normalized(), "oper", t)
			ganti += 1
	_cek(m.drill_score >= 4 and m.state == "play", "kucing-kucingan: %d operan sampai dari %d" % [m.drill_score, ganti])
	await _mulai("rondo", 2)
	await _maju(500)
	_cek(m.state == "play" and m.team_players[1].size() == 2, "kucing-kucingan sulit: dua pengejar, laga tetap jalan")

func _gocek() -> void:
	await _mulai("gocek")
	await _foto("gocek")
	for i in 5:
		var l = m.latihan
		m._gocek_tombol(m.human, {"depan": "ketuk", "samping": "ketuk", "belakang": "ketuk", "atas": "atas", "bawah": "bawah", "geser": "kiri"}[l.isyarat])
		if m.drill_score <= i:      # isyarat yang butuh stik: panggil langsung
			m.latihan.digocek(l.minta)
		await _maju(110)
	_cek(m.drill_score >= 5 and (Data.klub["gocek"] as Dictionary).size() >= 4, "gocekan: %d berhasil, %d dikuasai" % [m.drill_score, Data.klub["gocek"].size()])

func _santai() -> void:
	await _mulai("santai")
	await _foto("santai")
	m.human.taruh(Vector3(15, 0, 2), Vector3(1, 0, 0))
	m.ball.holder = null
	m.ball.place(Vector3(20.3, 0.5, 0.4))
	await _maju(6)
	_cek(m.drill_score == 1, "main bebas: gol terhitung")
	await _maju(120)
	_cek(m.state == "play" and m.ball.holder == m.human, "main bebas: mulai lagi, %s" % m.state)

func _tutorial() -> void:
	await _mulai("tutorial")
	await _foto("tutorial")
	var l = m.latihan
	for i in Latihan.TUTORIAL.size():
		var t: String = l._tugas()
		match t:
			"gerak", "lari":
				l._curi = 1.0
				m.human.taruh(l._titik, Vector3(1, 0, 0))
			"oper", "terobos":
				var b = m.role_of(0, 2)
				m.do_pass(m.human, (b.global_position - m.human.global_position).normalized(), t, b)
			"tembak":
				m.ball.holder = null
				m.ball.place(Vector3(20.3, 0.5, 0.0))
			"gocek":
				m._gocek_tombol(m.human, "ketuk")
			"jurus":
				m.jurus_sodok(m.human, Vector3(1, 0, 0))
			"ganti":
				m.switch_player()
			"rebut":
				m._give(m.human)
		for k in 420:
			await get_tree().physics_frame
			if l._tugas() != t or m.state == "end":
				break
		if l._tugas() == t:
			print(m.state, " ", m.ball.global_position, " ", m.ball.holder, " ", m.pass_target)
		_cek(l._tugas() != t, "tutorial: %s" % t)
	_cek(m.state == "end" and Data.klub["latih"]["tutorial"].has("poin"), "tutorial selesai dan dicatat")

func _hadiah() -> void:
	Data.klub["latih"] = {}
	var koin: int = Data.koin
	var asal: int = Data.tim["pemain"][0]["mampu"]["oper"]
	var a := Data.hasil_latihan("rondo", 20, 0)
	var b := Data.hasil_latihan("rondo", 20, 0)
	_cek(a["huruf"] == "A" and int(a["koin"]) == 190 + 40 and int(b["koin"]) == 40, "hadiah nilai A hanya sekali: %d lalu %d" % [a["koin"], b["koin"]])
	_cek(int(Data.tim["pemain"][0]["mampu"]["oper"]) == mini(99, asal + 1), "kemampuan naik satu kali")
	_cek(Latihan.huruf("rondo", Latihan.poin(18, 2)) == "S" and Latihan.huruf("rondo", 0) == "-", "tingkat sulit memberi poin lebih")
	_cek(Data.koin > koin, "koin bertambah")
