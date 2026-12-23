extends Node
## Komentator: semua rekaman ada, kalimat tidak berulang, yang penting memotong, dan tiap kejadian laga memicu kalimat yang benar.
const Match = preload("res://scripts/match.gd")
const Komentar = preload("res://scripts/komentar.gd")
var salah := 0
var m

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _bingkai(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _diam() -> void:
	m.komentar.stop()
	m.komentar._siap = null
	m.komentar._diam = 99.0

func _akhir() -> String:
	return "" if m.komentar.riwayat.is_empty() else String(m.komentar.riwayat[-1]).rsplit("_", true, 1)[0]

func _ready() -> void:
	seed(4)
	Settings.suara = true
	Settings.komentar = true
	var kurang := []
	var berkas := 0
	for j in Komentar.DAFTAR:
		for i in range(1, Komentar.DAFTAR[j][0] + 1):
			berkas += 1
			var a: AudioStream = load(Komentar.jalan(j, i)) if ResourceLoader.exists(Komentar.jalan(j, i)) else null
			if a == null or a.get_length() < 1.0 or a.get_length() > 5.0:
				kurang.append("%s_%d" % [j, i])
	_cek(kurang.is_empty(), "%d rekaman lengkap %s" % [berkas, kurang])
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, rng))]})
	add_child(m)
	await _bingkai(70)
	_cek(_akhir() == "mulai", "sambutan awal laga")
	var k = m.komentar
	_diam()
	k.kata("langgar")
	k.riwayat.clear()
	k._penting = 3
	k.play()
	k.kata("tepis")
	_cek(k.riwayat.is_empty(), "kalimat sama penting tidak menimpa")
	k.gol(true, "tendangan salto")
	_cek(_akhir() == "gol_salto", "gol memotong kalimat lain")
	var lalu := ""
	var ulang := 0
	for i in 40:
		_diam()
		k.gol(true, "bola liar")
		ulang += int(k.riwayat[-1] == lalu)
		lalu = k.riwayat[-1]
	_cek(ulang == 0, "kalimat gol tidak berulang berturut-turut")
	# kejadian laga sungguhan
	m.state = "play"
	m.setpiece_taker = null
	var aku = m.role_of(0, 4)
	var lawan = m.role_of(1, 4)
	for coba in [["melebar", Vector3(20.3, 0.3, 5.0)], ["tipis", Vector3(20.3, 0.3, 2.0)], ["tinggi", Vector3(20.3, 2.8, 0.0)]]:
		var kena := false
		for i in 12:
			_diam()
			m.state = "play"
			m.ball.holder = null
			m.ball.place(coba[1])
			m.ball.global_position = coba[1]
			m.ball.last_team = 0
			m._last_kind = "tembak"
			m._last_kicker = aku
			m._tembak_t = m._t
			m._ball_rules()
			kena = kena or _akhir() == coba[0]
		_cek(kena, "tembakan " + coba[0])
	for t in 2:
		_diam()
		m.state = "play"
		m._last_kicker = null
		m._goal(t)
		_cek(_akhir().begins_with("gol") if t == 0 else _akhir() == "kebobolan", "gol tim %d: %s" % [t, _akhir()])
	for i in 8:
		_diam()
		aku.taruh(Vector3(17.0, 0, 0))
		m._pelanggaran(lawan, aku)
	_cek(_akhir() == "penalti", "penalti")
	for i in 8:
		_diam()
		lawan.taruh(Vector3(-17.0, 0, 0))
		m._pelanggaran(aku, lawan)
		if k.riwayat[-1] != "penalti_2":
			salah += 1
	_cek(k.riwayat[-1] == "penalti_2", "penalti lawan memakai kalimat netral")
	_diam()
	m.score = [3, 1]
	m._finish()
	_cek(_akhir() == "menang", "akhir laga: " + _akhir())
	await _bingkai(75)
	_cek(k.playing, "suara benar-benar diputar")
	_diam()
	k.riwayat.clear()
	Settings.komentar = false
	k.gol(true, "")
	_cek(k.riwayat.is_empty(), "bisa dimatikan")
	Settings.komentar = true
	print("KOMENTAR: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
