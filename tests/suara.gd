extends Node
## Suara dan musik: semua berkas ada, yang berulang tersambung, tiap kejadian laga berbunyi, dan pengaturannya bekerja.
const Match = preload("res://scripts/match.gd")
const Pemain = preload("res://scripts/player.gd")
var salah := 0
var m

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _bingkai(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _bunyi(nama: Array, f: Callable) -> void:
	Suara.riwayat.clear()
	f.call()
	var kurang := nama.filter(func(n) -> bool: return not Suara.riwayat.has(n))
	_cek(kurang.is_empty(), "%s berbunyi %s" % [nama, "" if kurang.is_empty() else str(Suara.riwayat)])

func _ready() -> void:
	seed(5)
	Settings.suara = true
	Settings.komentar = false
	var kosong := []
	var sunyi := []
	var berkas := 0
	for n in Suara.DAFTAR:
		if not Suara._klip.has(n):
			kosong.append(n)
			continue
		for a in Suara._klip[n]:
			berkas += 1
			if a.get_length() < 0.04 or a.get_length() > 9.0:
				sunyi.append(n)
	_cek(kosong.is_empty() and sunyi.is_empty(), "%d rekaman untuk %d macam suara %s %s" % [berkas, Suara.DAFTAR.size(), kosong, sunyi])
	for n in ["tendang", "oper", "sentuh", "pantul", "langkah"]:
		_cek(Suara._klip.get(n, []).size() >= 5, "%s punya banyak variasi" % n)
	_cek(Suara._latar.size() == 3 and Suara._latar.values().all(func(p) -> bool: return p.stream.loop), "suara latar berputar terus")
	for l in ["menu", "tim", "masuk", "tabuh", "menang", "kalah"]:
		_cek(ResourceLoader.exists("res://assets/musik/%s.ogg" % l), "musik " + l)

	# musik
	Suara.musik("menu")
	await _bingkai(80)
	_cek(Suara._musik[Suara._m].playing and Suara._musik[Suara._m].volume_db > -3.0, "musik menu terdengar")
	Suara.musik("menang")
	await _bingkai(110)
	_cek(Suara._musik.filter(func(p) -> bool: return p.playing).size() == 1, "musik lama padam sesudah berganti")
	Suara.musik("")
	await _bingkai(110)
	_cek(Suara._musik.all(func(p) -> bool: return not p.playing), "musik berhenti")

	# pengaturan
	var lama := [Settings.keras_musik, Settings.keras_efek, Settings.keras_penonton]
	Settings.keras_musik = 0
	Settings.keras_efek = 1
	Suara.pasang()
	_cek(AudioServer.is_bus_mute(AudioServer.get_bus_index("Musik")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Efek")), "musik saja yang dimatikan")
	_cek(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Efek")) < -6.0, "efek dikecilkan")
	Settings.keras_penonton = 0
	Suara.pasang()
	_cek(AudioServer.is_bus_mute(AudioServer.get_bus_index("Penonton")), "penonton saja yang dimatikan")
	# volume dan mute tersimpan, lalu terbaca lagi apa adanya
	Settings.suara = false
	Settings.keras_musik = 1
	Settings.keras_efek = 2
	Settings.keras_penonton = 0
	_cek(Settings.save_settings("user://tes_suara.cfg"), "pengaturan suara tersimpan")
	Settings.suara = true
	Settings.keras_musik = 3
	Settings.keras_efek = 3
	Settings.keras_penonton = 3
	_cek(Settings.load_settings("user://tes_suara.cfg") and not Settings.suara and Settings.keras_musik == 1 and Settings.keras_efek == 2 and Settings.keras_penonton == 0, "volume dan mute terbaca lagi dari simpanan")
	Settings.suara = true
	Settings.keras_musik = lama[0]
	Settings.keras_efek = lama[1]
	Settings.keras_penonton = lama[2]
	Suara.pasang()

	# decit sepatu: berbelok tajam dan berhenti dari lari berbunyi, jalan biasa tidak
	_cek(Pemain.decit_perlu(Vector3(5, 0, 0), Vector3(0, 0, 4)), "berbelok tajam dari lari: sepatu berdecit")
	_cek(Pemain.decit_perlu(Vector3(5, 0, 0), Vector3(0.5, 0, 0)), "berhenti mendadak dari lari: sepatu berdecit")
	_cek(not Pemain.decit_perlu(Vector3(2, 0, 0), Vector3(0, 0, 2)), "jalan pelan berbelok: tidak berdecit")
	_cek(not Pemain.decit_perlu(Vector3(5, 0, 0), Vector3(4.5, 0, 1)), "lari lurus sedikit miring: tidak berdecit")

	# kejadian laga
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gor", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(3, 2, rng))]})
	add_child(m)
	await _bingkai(20)
	_cek(Suara.dalam_gedung, "GOR bergema")
	Suara.musik("menu")
	Suara.riwayat.clear()
	m.buka_suara()
	_cek(Suara.kini == "" and Suara.riwayat.has("tepuk"), "musik menu berhenti dan penonton bertepuk saat laga mulai")
	m.state = "play"
	m.setpiece_taker = null
	var aku = m.role_of(0, 4)
	var teman = m.role_of(0, 3)
	var lawan = m.role_of(1, 4)
	aku.taruh(Vector3(4, 0, 0), Vector3.RIGHT)
	teman.taruh(Vector3(9, 0, 3), Vector3.RIGHT)
	m._give(aku)
	_bunyi(["tendang"], func() -> void: m._lepas_tembak(aku, 0.7, 0.3, false, false))
	m._give(aku)
	_bunyi(["geledek"], func() -> void: m._lepas_tembak(aku, 1.0, 0.3, false, true))
	m._give(aku)
	_bunyi(["oper"], func() -> void: m._lepas_oper(aku, Vector3.RIGHT, "oper", teman))
	m.state = "play"
	m.ball.linear_velocity = Vector3(9, 0, 2)
	_bunyi(["kontrol"], func() -> void: m._give(teman))
	m.state = "play"
	_bunyi(["sapu"], func() -> void: lawan.tackle_cool = 0.0; lawan.stun = 0.0; m.slide(lawan))
	m.state = "play"
	_bunyi(["peluit", "jatuh", "cemooh"], func() -> void: m._pelanggaran(lawan, aku))
	m.state = "play"
	_bunyi(["jaring", "sorak", "peluit"], func() -> void: m._goal(0))
	m.state = "play"
	_bunyi(["ooh"], func() -> void: m._komentari("tiang"))
	_bunyi(["ooh", "tepuk"], func() -> void: m._komentari("blok", 1))
	_bunyi(["ooh"], func() -> void: m._komentari("adu_gagal", m.timku))
	Suara.main("sorak", 1.4)
	_cek(Suara._pemutar[(Suara._i + Suara._pemutar.size() - 1) % Suara._pemutar.size()].volume_db > 2.0, "sorak gol lebih keras dari sorak biasa")
	m.state = "play"
	_bunyi(["peluit_panjang"], func() -> void: m._end_half())
	for it in [["tiang", Vector3(17.0, 1.0, m.GOAL_HW), Vector3(22, 1.5, 0)], ["pantul", Vector3(0, 1.6, 4), Vector3(0, -7, 0)], ["jaring", Vector3(19.0, 1.0, 0.0), Vector3(16, 0, 0)]]:
		Suara.riwayat.clear()
		m.state = "goal"
		m.ball.holder = null
		m.ball.in_hands = false
		m.ball.global_position = it[1]
		m.ball.linear_velocity = it[2]
		for i in 50:
			await get_tree().physics_frame
			m.ball.last_touch = null
			if Suara.riwayat.has(it[0]):
				break
		_cek(Suara.riwayat.has(it[0]), "bola kena %s %s" % [it[0], "" if Suara.riwayat.has(it[0]) else str(Suara.riwayat)])
	m.score = [3, 1]
	m._finish()
	_cek(Suara.kini == "menang", "musik kemenangan")
	Settings.komentar = true
	print("SUARA: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
