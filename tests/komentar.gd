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
	m.komentar.bungkam()

## Ucapan yang baru diterima meja komentar: yang antre lebih dulu, lalu yang sudah diucapkan.
func _baru() -> Array:
	var k = m.komentar
	return k._antre[0]["klip"] if not k._antre.is_empty() else k._kini.get("klip", [])

func _akhir() -> String:
	return "" if _baru().is_empty() else String(_baru()[0]).rsplit("_", true, 1)[0]

## Semua klip yang diucapkan dan menunggu sejak _diam().
func _isi() -> Array:
	var out: Array = m.komentar._kini.get("klip", []).duplicate()
	for x in m.komentar._antre:
		out.append_array(x["klip"])
	return out

func _ada(kunci: String) -> bool:
	return _isi().any(func(x) -> bool: return String(x).trim_prefix("rekan/").begins_with(kunci))

## Rekan Gilang: tiap kejadian memicu kalimat yang cocok dengan keadaan laga.
func _coba(teks: String, kunci: Array, f: Callable, detik := 0.4, ulang := 14) -> void:
	var o = m.pengamat
	var isi := []
	for i in ulang:      # sebagian kalimat memang tidak selalu diucapkan
		_diam()
		o._pakai.clear()
		f.call()
		m.set_process(false)
		for j in int(detik * 60.0):
			o.langkah(1.0 / 60.0)
		m.set_process(true)
		isi = _isi()
		if kunci.all(_ada):
			break
	_cek(kunci.all(_ada), "%s: %s" % [teks, isi])

func _rekan() -> void:
	var o = m.pengamat
	var aku = m.role_of(0, 4)
	var teman = m.role_of(0, 3)
	var lawan = m.role_of(1, 4)
	m.set_physics_process(false)
	aku.set_nama("Agus", 9)
	teman.set_nama("Xqzw", 17)
	_cek(o.nama(aku, true) == "rekan/nama_agus_2" and o.nama(teman) == "rekan/nomor_17_1", "nama yang tidak ada rekamannya diganti nomor punggung")
	var main := func(a: int, b: int) -> void:
		m.score = [a, b]
		m.clock = m.half_time * 0.6
		m.state = "play"
		o._state = "play"
		o._gol_baru = []
		o._gol = {}
		o._bawa = null
		m.celebrate_p = aku
	_coba("operan", ["nama_agus"], func() -> void: main.call(0, 0); o.terima("pegang", 0, aku, ""))
	_coba("gocekan disebut namanya", ["gocek_elastico"], func() -> void: main.call(0, 0); o.terima("gocek", 0, aku, "elastico"))
	_coba("bola direbut", ["rebut"], func() -> void: main.call(0, 0); o.terima("rebut", 0, aku, ""))
	_coba("bola hilang", ["rebut_lawan"], func() -> void: main.call(0, 0); o.terima("rebut", 1, lawan, ""))
	_coba("gol pembuka", ["nama_agus", "gol_pertama"], func() -> void: main.call(1, 0); o.ikut("gol", 0, "umpan matang"))
	_coba("gol penyama", ["gol_samakan"], func() -> void: main.call(2, 2); o.ikut("gol", 0, "umpan matang"))
	_coba("gol ketiga orang yang sama", ["tiga_gol"], func() -> void: main.call(3, 1); o._gol = {"0/%d" % aku.no_skuad: 2}; o.ikut("gol", 0, "umpan matang"))
	_coba("kebobolan dan tertinggal", ["bobol_balik"], func() -> void: main.call(1, 2); o.ikut("gol", 1, "umpan matang"))
	_coba("skor disebut sebelum bola dimainkan lagi", ["unggul_2_1"], func() -> void: main.call(2, 1); o._sebut_skor = true; m.state = "kickoff")
	_coba("pelanggaran kelima", ["lima"], func() -> void: main.call(0, 0); m.langgar = [5, 0]; o.terima("langgar", 0, aku, ""))
	_coba("kartu merah", ["nama_agus", "merah"], func() -> void: main.call(0, 0); o.terima("kartu", 0, aku, "merah"))
	_coba("sudut lawan", ["sudut_lawan"], func() -> void: main.call(0, 0); o.terima("mati", 1, lawan, "sudut"))
	_coba("menit terakhir, tertinggal", ["menit2", "tanya", "butuh_gol"], func() -> void: main.call(0, 1); m.half = 2; m.half_time = 180.0; o._jam_lalu = 60.1; m.clock = 59.9)
	m.half = 1
	_coba("lama tidak menembak", ["saran_tembak"], func() -> void: main.call(0, 0); m.clock = 100.0; o._tembakan = [0, 0]; o._tim = 0; o._tembak_t = -99.0, 0.2, 60)
	_coba("turun minum", ["jeda_unggul"], func() -> void: main.call(2, 0); m.state = "half")
	o.netral = true
	_diam()
	o._pakai.clear()
	o.terima("mati", 0, aku, "sudut")
	_cek(_isi().is_empty() and o.sisi("rebut", 1) == "rebut", "dua orang beradu di satu HP: tidak memihak")
	o.netral = false
	Settings.komentar_ramai = false
	_diam()
	o._pakai.clear()
	for i in 20:
		o._bawa = null
		o.terima("pegang", 0, aku, "")
	_cek(_isi().is_empty(), "pilihan Momen besar: tidak mengobrol")
	Settings.komentar_ramai = true
	# dua orang menyahut bergantian, tidak bertumpuk
	_diam()
	k_urut = []
	m.komentar.ucapkan(["rekan/tanya_1", "lihat_1"], 4)
	var kapan := []
	for i in 600:
		await get_tree().process_frame
		var suara: Array = m.komentar._orang.map(func(p) -> bool: return p.playing)
		tumpuk += int(suara[0] and suara[1])
		var ke: int = m.komentar._ke if m.komentar.bicara() else -1
		if ke >= 0 and ke >= kapan.size():
			kapan.append(m.komentar._jam)
			k_urut.append(1 if suara[1] else 0)
		if ke < 0 and not kapan.is_empty():
			break
	var panjang: float = m.komentar.rekaman("rekan/tanya_1").get_length()
	_cek(k_urut == [1, 0] and tumpuk == 0 and kapan[1] - kapan[0] >= panjang - 0.05, "rekan bertanya, Gilang menjawab sesudah dia selesai %s %s" % [k_urut, kapan])
	m.set_physics_process(true)

var k_urut := []
var tumpuk := 0

func _ready() -> void:
	seed(4)
	Settings.suara = true
	Settings.komentar = true
	var kurang := []
	var berkas := 0
	for j in Komentar.DAFTAR:
		for i in range(1, Komentar.DAFTAR[j][0] + 1):
			berkas += 1
			var a: AudioStream = load(Komentar.jalan("%s_%d" % [j, i])) if ResourceLoader.exists(Komentar.jalan("%s_%d" % [j, i])) else null
			if a == null or a.get_length() < 0.5 or a.get_length() > 5.0:
				kurang.append("%s_%d" % [j, i])
	_cek(kurang.is_empty(), "%d rekaman lengkap %s" % [berkas, kurang])
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, rng))]})
	add_child(m)
	await _bingkai(70)
	var k = m.komentar
	_cek(not k.riwayat.is_empty() and String(k.riwayat[0]).begins_with("mulai") and _ada("sapa_gang"), "Gilang membuka laga, rekannya menyapa %s" % [_isi()])
	_diam()
	k.ucapkan([k.pilih("langgar")], 3)
	await _bingkai(2)
	_cek(k.bicara() and not k.kata("tepis") and k._antre.is_empty(), "kalimat sama penting tidak menimpa")
	k.gol(true, "tendangan salto")
	await _bingkai(20)
	_cek(String(k._kini["klip"][0]).begins_with("gol_salto"), "gol memotong kalimat lain")
	var lalu := ""
	var ulang := 0
	for i in 40:
		_diam()
		k.gol(true, "bola liar")
		ulang += int(_baru()[0] == lalu)
		lalu = _baru()[0]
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
		if _baru()[0] != "penalti_2":
			salah += 1
	_cek(_baru()[0] == "penalti_2", "penalti lawan memakai kalimat netral")
	await _rekan()
	_diam()
	m.score = [3, 1]
	m._finish()
	_cek(_akhir() == "menang", "akhir laga: " + _akhir())
	await _bingkai(75)
	_cek(k._orang[0].playing, "suara benar-benar diputar")
	_diam()
	Settings.komentar = false
	k.gol(true, "")
	_cek(_isi().is_empty(), "bisa dimatikan")
	Settings.komentar = true
	print("KOMENTAR: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
