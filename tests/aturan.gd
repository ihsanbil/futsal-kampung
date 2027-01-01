extends Node
## Tes aturan laga dengan susunan pemain yang sudah pasti: rebutan, sapuan, pelanggaran, geledek, kiper.
## Jalankan: godot --headless --fixed-fps 60 --path . res://tests/aturan.tscn
const Match = preload("res://scripts/match.gd")
var m
var _gagal := 0

func _cek(benar: bool, ket: String) -> void:
	print("ATURAN: ", "benar  " if benar else "GAGAL  ", ket)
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
	m.rng.seed = int(OS.get_environment("BENIH")) if OS.get_environment("BENIH") != "" else 11
	m.set_process(false)
	m._on_press("oper")
	await _tunggu(1.2)
	m._antre.clear()
	m.ball.holder = null
	m.state = "play"
	for p in m.players:
		p.stun = 0.0
		p.tackle_cool = 0.0
		if p.role != 0:
			p.taruh(Vector3(-15.0 + p.role * 1.5, 0, 8.5 if p.team == 0 else -8.5), Vector3(1, 0, 0))

func _bola_ke(p, pos: Vector3, hadap: Vector3) -> void:
	p.taruh(pos, hadap)
	m.ball.place(pos + hadap * 0.5)
	m._give(p)

## Penggiring lawan menghadap kiri; perebut dari sudut tertentu. Mengembalikan pemegang bola sesudahnya.
func _rebut(jarak: Vector3, hadap: Vector3) -> Dictionary:
	await _baru()
	var c = m.role_of(1, 4)
	var a = m.role_of(0, 4)
	_bola_ke(c, Vector3.ZERO, Vector3(-1, 0, 0))
	a.taruh(jarak, hadap)
	m.human = a
	var nilai: String = m.nilai_rebut(a)
	m.try_tackle(a, false)
	await _tunggu(0.3)
	return {"nilai": nilai, "lepas": m.ball.holder != c, "langgar": m.langgar[0]}

func _sapu(asal: Vector3, hadap: Vector3, tempat := Vector3.ZERO, sudah := 0) -> void:
	await _baru()
	var c = m.role_of(1, 4)
	var a = m.role_of(0, 4)
	m.langgar[0] = sudah
	_bola_ke(c, tempat, Vector3(-1, 0, 0))
	a.taruh(tempat + asal, hadap)
	m.human = a
	m.slide(a)
	await _tunggu(0.35)

func _ready() -> void:
	seed(5)
	var r: Dictionary = await _rebut(Vector3(-1.3, 0, 0.1), Vector3(1, 0, 0))
	_cek(r["nilai"] in ["bersih", "colek"] and r["lepas"], "rebut dari depan berhasil (%s)" % r["nilai"])
	r = await _rebut(Vector3(0.45, 0, 0), Vector3(-1, 0, 0))
	_cek(r["nilai"] == "tertutup" and not r["lepas"], "rebut dari belakang tertutup badan (%s)" % r["nilai"])
	r = await _rebut(Vector3(-4.0, 0, 0), Vector3(1, 0, 0))
	_cek(r["nilai"] == "jauh" and not r["lepas"] and r["langgar"] == 0, "rebut dari jauh meleset tanpa pelanggaran")

	await _sapu(Vector3(-2.0, 0, 0), Vector3(1, 0, 0))
	_cek(m.langgar[0] == 0 and m.ball.holder != m.role_of(1, 4), "sapu dari depan kena bola dan bersih")
	await _sapu(Vector3(1.6, 0, 0), Vector3(-1, 0, 0))
	_cek(m.langgar[0] == 1 and m._jenis_mati == "bebas", "sapu dari belakang: pelanggaran, tendangan bebas")
	# dilanggar saat kaki sedang mengayun: dulu penendangnya terkunci selamanya
	await _baru()
	var kena = m.role_of(1, 4)
	_bola_ke(kena, Vector3.ZERO, Vector3(-1, 0, 0))
	m.do_pass(kena, Vector3(-1, 0, 0), "biasa")
	m._pelanggaran(m.role_of(0, 4), kena)
	for i in 80:
		await _tunggu(0.1)
		if m.state == "play":
			break
	_cek(m.state == "play", "lawan yang dilanggar saat mengayun tetap menendang bebas")
	await _sapu(Vector3(1.6, 0, 0), Vector3(-1, 0, 0), Vector3.ZERO, m.BATAS_LANGGAR)
	_cek(m._jenis_mati == "sepuluh", "pelanggaran keenam: titik 10 meter")
	await _sapu(Vector3(1.6, 0, 0), Vector3(-1, 0, 0), Vector3(-17.0, 0, 0))
	_cek(m._jenis_mati == "penalti", "pelanggaran di kotak sendiri: penalti")
	await _tunggu(14.0)      # wasit memperlihatkan kartu dulu
	_cek(m.catatan.get("tembak", [0, 0])[1] > 0, "komputer menendang penaltinya")

	# gocek: [lawan menjulur?, lawan berlari?, kecele?]
	for u in [["menjulur", "kecele"], ["menyerbu", "kecele"], ["sabar", "tidak tertipu"]]:
		await _baru()
		var g = m.role_of(0, 4)
		var o = m.role_of(1, 1)
		m.human = g
		_bola_ke(g, Vector3.ZERO, Vector3(1, 0, 0))
		o.taruh(Vector3(1.5, 0, 0), Vector3(-1, 0, 0))
		o.tackle_cool = 9.0
		m._bahu_t = m._t + 5.0      # adu bahu itu aturan lain, hasilnya diundi; di sini yang diuji gocekannya
		if u[0] == "menjulur":
			o.rebut_t = 0.26
		elif u[0] == "menyerbu":
			o.velocity = Vector3(-4, 0, 0)
		_cek(m.gocek(g, Vector3(0, 0, 1)), "gocek geser jalan")
		_cek((o.stun > 0.0) == (u[1] == "kecele"), "lawan %s: %s" % u)
		await _tunggu(0.6)
		_cek(m.ball.holder == g and g.global_position.z > 0.6, "bola tetap di kaki, badan pindah ke samping %.1f m" % g.global_position.z)
	await _baru()
	var t = m.role_of(0, 4)
	m.human = t
	_bola_ke(t, Vector3.ZERO, Vector3(1, 0, 0))
	m.gocek(t, Vector3(-1, 0, 0))
	await _tunggu(0.7)
	_cek(t.gocek_jenis == "tarik" and t.facing.x < -0.7 and m.ball.holder == t, "tarik bola berbalik arah (hadap %.2f)" % t.facing.x)
	t.stamina = 0.05
	t.gocek_cool = 0.0
	_cek(not m.gocek(t, Vector3.ZERO), "tidak bisa gocek saat napas habis")

	await _baru()
	var a = m.role_of(0, 4)
	m.human = a
	_bola_ke(a, Vector3(8, 0, 0), Vector3(1, 0, 0))
	m.semangat[0] = 1.0
	_cek(m.geledek_siap(0), "geledek siap saat meter penuh")
	m.shoot(a, 0.7)
	await _tunggu(1.0)
	_cek(m._last_kind == "geledek" or m.geledek_pakai[0], "tembakan dengan meter penuh jadi geledek")
	m.semangat[0] = 1.0
	_cek(not m.geledek_siap(0), "geledek hanya sekali tiap laga")

	# tenaga penuh melambung di atas mistar, tenaga sedang ke tengah ditangkap kiper
	for u in [[1.0, false, "tenaga penuh melambung"], [0.5, false, "tembakan pelan ke tengah ditahan kiper"]]:
		await _baru()
		a = m.role_of(0, 4)
		m.human = a
		_bola_ke(a, Vector3(9.5, 0, 0), Vector3(1, 0, 0))
		await _tunggu(0.4)
		m.hud.joy = Vector2(1, 0)
		m.shoot(a, u[0])
		await _tunggu(1.6)
		_cek((m.score[0] > 0) == u[1], u[2] + " (%s)" % str(m.shot_eval.values()))

	# bola yang ditendang naik benar-benar naik, juga di semen retak
	var rendah := 0
	for i in 60:
		m.ball.place(Vector3(-8, 0, 0))
		m.ball._gelinding = 0.0
		m.ball.kick(Vector3(20, 4.0, 0), null)
		for f in 3:
			await get_tree().physics_frame
		rendah += int(m.ball.linear_velocity.y < 3.0)
	_cek(rendah == 0, "tendangan naik tidak ditahan retakan semen (%d dari 60)" % rendah)

	# susunan bola mati: kawan berdiri di tempatnya, penendang sesuai pilihan, dan bola tetap jalan
	for u in [["sudut", 0, Vector3(19.7, 0, 9.7)], ["sudut", 1, Vector3(19.7, 0, -9.7)], ["sudut", 2, Vector3(19.7, 0, 9.7)], ["bebas", 0, Vector3(11, 0, 2)], ["bebas", 1, Vector3(11, 0, -3)], ["bebas", 2, Vector3(11, 0, 4)]]:
		await _baru()
		var tk: Dictionary = m.Taktik.untuk(m.teams[0])
		tk[u[0]] = u[1]
		tk["penendang"] = m.no_punggung(m.role_of(0, 2))
		m.ganti_taktik(0, tk)
		m.auto = true
		m._setpiece(0, u[0], u[2])
		if u[0] == "bebas":
			_cek(m.setpiece_taker.role == 2, "penendang bebas sesuai pilihan")
		var tuju = m.tujuan_susunan()
		_cek((tuju == null) == (u[0] == "bebas" and u[1] == 0 or tuju == null and m.setpiece_taker.role == m.Taktik.UTAMA[u[0]][u[1]]), "%s %d punya tujuan" % [u[0], u[1]])
		await _tunggu(2.6)
		var jauh := 0.0
		for p in m.team_players[0]:
			if p != m.setpiece_taker and p.role != 0:
				var x: Vector3 = m.tempat_mati(p)
				_cek(absf(x.x) < 20.0 and absf(x.z) < 10.0, "tempat di dalam lapangan")
				jauh = maxf(jauh, m.flat_dist(m.ball.global_position, x))
		_cek(jauh > 5.0, "kawan menyebar")
		var n := 0
		while m.state in ["ambil", "setpiece"] and n < 600:
			await get_tree().physics_frame
			n += 1
		_cek(n < 600, "%s %d diambil" % [u[0], u[1]])

	# umpan balik kawan ke kiper: hanya kaki, lalu orang yang bermain memegang kipernya
	await _baru()
	m.auto = false
	var gk = m.gk_of(0)
	var kw = m.role_of(0, 1)
	gk.taruh(Vector3(-18.4, 0, 0), Vector3(1, 0, 0))
	m.human = kw
	_bola_ke(kw, Vector3(-10, 0, 0), Vector3(-1, 0, 0))
	m.do_pass(kw, Vector3(-1, 0, 0), "biasa", gk)
	for i in 200:
		await get_tree().physics_frame
		if m.ball.holder == gk:
			break
	_cek(m.ball.holder == gk and not m.ball.in_hands, "umpan balik diterima kiper dengan kaki")
	_cek(m.human == gk, "kiper yang menerima bola langsung bisa digerakkan")
	var x0: float = gk.global_position.z
	m.hud.joy = Vector2(0, 1)
	await _tunggu(0.8)
	m.hud.joy = Vector2.ZERO
	_cek(absf(gk.global_position.z - x0) > 1.0 and m.ball.holder == gk, "kiper menggiring %.1f m" % absf(gk.global_position.z - x0))
	m._on_press("oper")
	await _tunggu(0.3)
	_cek(m.human != gk and m.human.role != 0 and m.ball.holder != gk, "sesudah kiper mengoper, kendali pindah ke penerima")
	_cek(m.best_mate(m.human, (gk.global_position - m.human.global_position).normalized()) != gk, "bola tidak bisa langsung dikembalikan ke kiper")
	# tangkapan: kendali pindah, bola di tangan tidak keluar kotak, bisa diturunkan, dan batas 4 detik
	await _baru()
	m.auto = false
	gk = m.gk_of(0)
	gk.taruh(Vector3(-18.4, 0, 0), Vector3(1, 0, 0))
	m.ball.last_team = 1
	m.ball.global_position = gk.global_position + Vector3(0.5, 1.0, 0)
	m._keeper_hold(gk)
	_cek(m.human == gk and m.ball.in_hands, "kiper menangkap: langsung dipegang orang")
	m.hud.joy = m._ke_layar(Vector3(1, 0, 0))
	await _tunggu(2.6)
	m.hud.joy = Vector2.ZERO
	_cek(m.ball.holder == gk and m.in_area(gk.global_position, 0) and gk.global_position.x > -15.0, "kiper berjalan membawa bola, tetap di kotak (x %.1f)" % gk.global_position.x)
	m._on_press("tendang")
	_cek(not m.ball.in_hands and m.ball.holder == gk, "bola diturunkan ke kaki")
	for p in m.team_players[1]:      # lawan disingkirkan: yang diuji hitungannya, bukan rebutannya
		p.stun = 5.0
	await _tunggu(2.6)
	_cek(m.state != "play" and m.setpiece_taker != null and m.setpiece_taker.team == 1, "menahan bola lewat 4 detik: tendangan bebas lawan (%s, tahan %.1f, pemegang kiper %s, x %.1f)" % [m.state, gk.hold_t, m.ball.holder == gk, gk.global_position.x])
	# bola muntah dari mistar jatuh di belakang kiper: ia berbalik dulu, tidak memungutnya lewat punggung
	for samping in [0.0, 0.5, -0.5]:
		await _baru()
		gk = m.gk_of(1)
		var depan := Vector3(m.attack_sign(1), 0, 0)
		gk.taruh(Vector3(-depan.x * 17.1, 0, 0), depan)
		m.ball.place(gk.global_position - depan * 0.75 + Vector3(0, 1.2, samping))
		m.ball.last_touch = m.role_of(0, 4)
		m.ball.last_team = 0
		m.ball.linear_velocity = depan * 1.2
		var lihat := 1.0
		var n_punggung := 0
		while m.ball.holder == null and n_punggung < 180:
			var ke_muntah: Vector3 = m.ball.global_position - gk.global_position
			ke_muntah.y = 0
			lihat = gk.facing.dot(ke_muntah.normalized()) if ke_muntah.length() > 0.3 else 1.0
			await get_tree().physics_frame
			n_punggung += 1
		_cek(m.ball.holder == gk and lihat > 0.3, "bola muntah di belakang kiper: berbalik dulu baru diambil (%.2f, %.1f detik)" % [lihat, n_punggung / 60.0])
	# kick off: lawan menjauh dan tidak langsung menyerbu
	await _baru()
	m.auto = false
	m.start_kickoff(0)
	await _tunggu(1.0)
	var dekat_ := 99.0
	for p in m.team_players[1]:
		dekat_ = minf(dekat_, m.flat_dist(p.global_position, Vector3.ZERO))
	_cek(dekat_ > 5.0, "kick off: lawan terdekat %.1f m" % dekat_)
	m._on_press("oper")
	await _tunggu(1.2)
	dekat_ = 99.0
	for p in m.team_players[1]:
		if p.role != 0:
			dekat_ = minf(dekat_, m.flat_dist(p.global_position, m.ball.global_position))
	_cek(dekat_ > 3.0, "1,2 detik sesudah kick off: lawan terdekat %.1f m dari bola" % dekat_)
	# umpan terobosan: kursor pindah ke penerima, dan ia menjemput bolanya sendiri
	await _baru()
	m.auto = false
	var dari = m.role_of(0, 1)
	var ke = m.role_of(0, 4)
	ke.taruh(Vector3(1, 0, 2), Vector3(1, 0, 0))
	m.human = dari
	_bola_ke(dari, Vector3(-6, 0, 0), Vector3(1, 0, 0))
	m.do_pass(dari, Vector3(1, 0, 0.3), "terobos", ke)
	await _tunggu(0.25)
	_cek(m.human == ke, "umpan terobosan: kursor langsung pindah ke penerima")
	for i in 240:
		await get_tree().physics_frame
		if m.ball.holder != null:
			break
	_cek(m.ball.holder == ke, "penerima menjemput bola tanpa menyentuh stik")

	# penalti dan titik 10 meter di sisa jam pendek: jam berhenti selama bidikan,
	# tendangannya tetap terjadi sebelum babak berakhir
	for jenis_uji in ["penalti", "sepuluh"]:
		await _baru()
		m._tempo = 1.0
		m.half = 2
		m.clock = 0.4
		m._setpiece(1, jenis_uji, Vector3(-(m.HX - (m.SPOT if jenis_uji == "penalti" else m.SPOT2)), 0, 0))
		var n_uji := 0
		while m.catatan.get("tembak", [0, 0])[1] == 0 and m.state != "end" and n_uji < 900:
			await get_tree().physics_frame
			n_uji += 1
		_cek(m.catatan.get("tembak", [0, 0])[1] > 0 and m.state != "end", "%s sisa jam 0,4 detik tetap ditendang sebelum babak berakhir (%s, sisa %.2f)" % [jenis_uji, m.state, m.clock])
		_cek(is_equal_approx(m.clock, 0.4), "jam berhenti selama bidikan %s (sisa %.2f)" % [jenis_uji, m.clock])
	# penalti pemain yang menahan tombol tenaga: pengaman 9 detik menendangkannya, bukan membatalkannya
	await _baru()
	m._tempo = 1.0
	m.half = 2
	m.clock = 0.4
	m._setpiece(0, "penalti", Vector3(m.HX - m.SPOT, 0, 0))
	var n_tahan := 0
	while m.state != "setpiece" and n_tahan < 600:
		await get_tree().physics_frame
		n_tahan += 1
	n_tahan = 0
	while m.catatan.get("tembak", [0, 0])[0] == 0 and m.state != "end" and n_tahan < 1200:
		m.charge = 0.5
		await get_tree().physics_frame
		n_tahan += 1
	_cek(m.catatan.get("tembak", [0, 0])[0] > 0 and m.state != "end", "penalti pemain yang ditahan tenaganya tetap ditendang pengaman (%s, sisa %.2f)" % [m.state, m.clock])
	_cek(is_equal_approx(m.clock, 0.4), "jam berhenti selama bidikan penalti pemain (sisa %.2f)" % m.clock)
	# gol yang melewati garis pada tick jam habis tetap dihitung
	await _baru()
	m._tempo = 1.0
	m.half = 2
	m.clock = 0.01
	for p in m.players:
		p.stun = 5.0
	var skor_uji: int = m.score[0]
	m.ball.place(Vector3(m.HX - 0.05, 0, 0))
	m.ball.kick(Vector3(18, 1.5, 0), m.role_of(0, 4))
	var n_gol := 0
	while not m.state in ["goal", "end", "half"] and n_gol < 120:
		await get_tree().physics_frame
		n_gol += 1
	_cek(m.score[0] == skor_uji + 1 and m.state == "goal", "gol pada tick jam habis tetap dihitung (skor %s, %s)" % [str(m.score), m.state])
	# tendangan bebas biasa tidak bisa mengulur: jam tetap berjalan dan pengaman 9 detik tetap bekerja
	await _baru()
	m._tempo = 1.0
	m.half = 2
	m.clock = 60.0
	m._setpiece(0, "bebas", Vector3(11, 0, 2))
	var n_bebas := 0
	while m.state != "setpiece" and n_bebas < 600:
		await get_tree().physics_frame
		n_bebas += 1
	var jam_bebas: float = m.clock
	n_bebas = 0
	while m.state == "setpiece" and n_bebas < 900:
		m.charge = 0.5
		await get_tree().physics_frame
		n_bebas += 1
	_cek(m.state == "play" and m.catatan.get("tembak", [0, 0])[0] == 0, "tendangan bebas yang ditahan kena pengaman 9 detik (%s)" % m.state)
	_cek(m.clock < jam_bebas - 8.0, "jam tetap berjalan selama bidikan bebas (%.1f ke %.1f)" % [jam_bebas, m.clock])

	m.queue_free()
	print("ATURAN: SELESAI" if _gagal == 0 else "ATURAN: %d GAGAL" % _gagal)
	get_tree().quit(0 if _gagal == 0 else 1)
