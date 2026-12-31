extends Node
## Tayangan ulang gol, selebrasi pilihan, dan nilai pemain. Ulangan harus sama persis dengan yang terjadi.
const Match = preload("res://scripts/match.gd")
var m
var salah := 0
var _asli := []          # [waktu, telapak tiap pemain], tiap gambar layar
var _bola := []          # [waktu, letak bola], tiap foto rekaman
var _t_pindah := []       # kapan tes ini memindahkan orang dan bola
var _t_masuk := {}        # kapan tiap pemain masuk kamera

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	if not ok:
		salah += 1

func _titik(i: int) -> Vector3:
	var sk: Skeleton3D = m.ulangan._sk[i]
	var p = m.players[i]
	var x: Transform3D = p.global_transform if m.ulangan.aktif else p.get_global_transform_interpolated()
	return x * p.model.transform * sk.get_bone_global_pose(m.ulangan._tulang[16]).origin

func _tandai(i: int) -> void:
	if m.ulangan.aktif or m.ulangan._foto.is_empty():
		return
	# di luar kamera penghalus gerakan dimatikan, jadi 0,1 detik sebelum keluar dan sesudah masuk kamera tidak dibandingkan
	if not m.players[i].tampak:
		if m.ulangan._jam >= _t_masuk.get(i, 0.0):
			for q in _asli:
				if q[0] > m.ulangan._jam - 0.1:
					q[1].erase(i)
		_t_masuk[i] = m.ulangan._jam + 0.1
	if m.ulangan._jam < _t_masuk.get(i, 0.0):
		return
	# dicatat tiap gambar, dua kali lebih rapat daripada rekamannya, jadi saat di antara dua foto pun ada pembanding sungguhan
	if _asli.is_empty() or _asli[-1][0] != m.ulangan._jam:
		_asli.append([m.ulangan._jam, {}])
	if m.ulangan.memotret() and (_bola.is_empty() or _bola[-1][0] != m.ulangan._jam):
		_bola.append([m.ulangan._jam, m.ball.get_global_transform_interpolated().origin])
	_asli[-1][1][i] = _titik(i)

## Potongan yang memuat pemindahan oleh tes ini sendiri: tidak ada gerak yang bisa dibandingkan.
func _pindah(j: int) -> bool:
	return _t_pindah.any(func(t: float) -> bool: return _asli[j][0] < t + 0.05 and _asli[j + 1][0] > t - 0.05)

func _sampai(keadaan: String, detik: float) -> bool:
	for i in int(detik * 60.0):
		if m.state == keadaan:
			return true
		await get_tree().process_frame
	return m.state == keadaan

func _gol(aku) -> void:
	_t_pindah.append(m.ulangan._jam)
	for o in m.team_players[1]:      # jauh dari pembawa bola: pelanggaran dan kartu merah di sini membatalkan golnya
		o.taruh(Vector3(-4.0 - o.role, 0, 6.0))
	aku.taruh(Vector3(7.0, 0, -3.0), Vector3(1, 0, 0))
	m.ball.place(Vector3(7.5, 0, -3.0))
	m._give(aku)
	m.hud.joy = Vector2(1, 0.1)
	for i in 90:      # cukup lama supaya rekamannya memuat lebih dari 500 langkah orang
		await get_tree().physics_frame
	_t_pindah.append(m.ulangan._jam)
	for o in m.team_players[1]:      # gawang dikosongkan, yang diuji ulangannya
		o.taruh(Vector3(16.0 - o.role, 0, 8.0))
		o.stun = 3.0
	aku.taruh(Vector3(11.0, 0, -1.0), Vector3(1, 0, 0))
	m.ball.place(Vector3(11.5, 0, -1.0))
	m._give(aku)
	m.shoot(aku, 0.6, 0.0, true)
	m.hud.joy = Vector2.ZERO

func _ready() -> void:
	seed(4)
	Settings.ulangan = true
	var mutu := Settings.quality
	Settings.quality = 0      # Ringan menyembunyikan yang di luar layar; kamera ulangan lain, jadi semuanya harus tampak lagi
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, rng))]})
	add_child(m)
	for i in m.players.size():
		m.ulangan._sk[i].skeleton_updated.connect(_tandai.bind(i))
	m._on_press("oper")
	for i in 90:
		await get_tree().physics_frame
	m._antre.clear()
	m.ball.holder = null
	var aku = m.role_of(0, 4)
	aku.selebrasi = "lambai"
	await _gol(aku)
	_cek(await _sampai("goal", 4.0), "bola masuk")
	_cek(m.celebrate_p == aku and m._gaya_rayakan == "lambai", "selebrasi pilihan dipakai: " + m._gaya_rayakan)
	_cek(m.rapor.berapa(aku, "gol") == 1 and m.rapor.nilai(aku) >= 7.0, "nilai pencetak gol %.1f" % m.rapor.nilai(aku))
	var hilang: int = m.semua.filter(func(p) -> bool: return not p.model.visible).size()
	_cek(await _sampai("ulang", 9.0), "ulangan diputar")
	await get_tree().process_frame
	await get_tree().process_frame
	_cek(m.semua.all(func(p) -> bool: return p.model.visible), "semua pemain tampak di ulangan (%d sempat di luar layar)" % hilang)
	Settings.quality = mutu
	var u = m.ulangan
	# orang yang bergeser harus berganti pose di tiap foto, juga yang di luar kamera waktu itu
	var diam := 0
	var geser := 0
	for k in range(1, u._foto.size()):
		for i in m.players.size():
			var jarak: float = (u._foto[k]["pos"][i] as Vector3).distance_to(u._foto[k - 1]["pos"][i])
			if jarak > 0.06 and jarak < 1.0:
				geser += 1
				diam += int(u._foto[k]["pose"][i] == u._foto[k - 1]["pose"][i])
	_cek(geser > 500 and diam == 0, "pose semua orang baru di tiap foto (%d dari %d tidak berganti)" % [diam, geser])
	var beda := 0.0
	var beda_bola := 0.0
	var lama := 0.0
	var j := 0
	var jb := 0
	var banding := 0
	while m.state == "ulang" and lama < 20.0:
		lama += 1.0 / 60.0
		while j < _asli.size() - 2 and _asli[j + 1][0] <= u.waktu:
			j += 1
		var a: Array = _asli[j]
		var b: Array = _asli[j + 1]
		var w := clampf((u.waktu - a[0]) / (b[0] - a[0]), 0.0, 1.0)
		if u.aktif and a[0] <= u.waktu and b[0] - a[0] < 0.06:
			for i in a[1]:
				if b[1].has(i) and not _pindah(j):
					var d := (a[1][i] as Vector3).lerp(b[1][i], w).distance_to(_titik(i))
					if d > 0.03 and OS.get_environment("RINCI") != "":
						print("  beda %.3f pemain %d w %.2f gerak %.2f t %.3f gol %.3f" % [d, i, w, (a[1][i] as Vector3).distance_to(b[1][i]), u.waktu, u._gol])
					# pembandingnya garis lurus antara dua potret, padahal kaki mengayun melengkung (jari-jari sekitar 0,45 m dari lutut)
					var gerak: float = (a[1][i] as Vector3).distance_to(b[1][i])
					beda = maxf(beda, d - gerak * gerak / (8.0 * 0.45))
					banding += 1
		while jb < _bola.size() - 2 and _bola[jb + 1][0] <= u.waktu:
			jb += 1
		var c: Array = _bola[jb]
		var e: Array = _bola[jb + 1]
		if u.aktif and c[0] <= u.waktu and e[0] - c[0] < 0.06 and (c[1] as Vector3).distance_to(e[1]) < 1.5:
			beda_bola = maxf(beda_bola, (c[1] as Vector3).lerp(e[1], clampf((u.waktu - c[0]) / (e[0] - c[0]), 0.0, 1.0)).distance_to(m.ball.global_position))
		await get_tree().process_frame
	_cek(banding > 1000 and beda < 0.03, "telapak kaki di ulangan meleset paling jauh %.1f cm (%d titik)" % [beda * 100.0, banding])
	_cek(beda_bola < 0.02, "bola di ulangan meleset paling jauh %.1f cm" % (beda_bola * 100.0))
	_cek(lama > 3.0 and lama < 9.0, "lama ulangan %.1f detik" % lama)
	_cek(m.state == "kickoff" and not u.aktif and aku.is_processing() and aku.is_physics_processing() and aku.lembut.active, "laga lanjut dari tengah")
	for i in 30:
		await get_tree().physics_frame
	_cek(m.state in ["kickoff", "play"] and m.ball.is_physics_processing(), "bola hidup lagi")
	# gol kedua: dilewati dengan ketukan
	m.state = "play"
	m.setpiece_taker = null
	m._antre.clear()
	await _gol(aku)
	await _sampai("ulang", 14.0)
	for i in 50:
		await get_tree().process_frame
	var jam_sebelum: float = m.clock
	m.lewati_ulangan()
	lama = 0.0
	while m.state == "ulang" and lama < 5.0:
		lama += 1.0 / 60.0
		await get_tree().process_frame
	_cek(m.score[0] == 2 and m.state == "kickoff" and lama < 1.0, "ketuk melewati ulangan dalam %.1f detik" % lama)
	_cek(absf(m.clock - jam_sebelum) < 0.05 and absf(Engine.time_scale - m._tempo) < 0.001, "jam dan tempo tidak berubah oleh ulangan: %.2f, %.2f" % [m.clock, Engine.time_scale])
	# tamu mabar tidak melewati sendiri; permintaannya diputuskan tuan rumah
	m.state = "ulang"
	m.ulangan.habis = false
	m.jar = "tamu"
	m.lewati_ulangan()
	_cek(not m.ulangan.habis, "tamu meminta lewati, tidak memotong ulangannya sendiri")
	m.jar = "tuan"
	m._tombol_teman("lewati_ulangan", true, 0.0)
	_cek(m.ulangan.habis, "tuan rumah menerima permintaan lewati dari tamu")
	m.jar = ""
	m.state = "kickoff"
	m.ulangan.habis = false
	# beban merekam: 10 pemain, satu foto
	var t0 := Time.get_ticks_usec()
	for i in 100:
		m.ulangan._jam += 1.0
		m.ulangan.rekam(0.0)
		for q in m.players.size():
			m.ulangan._ambil_pose(q)
	var us := (Time.get_ticks_usec() - t0) / 100.0
	_cek(us < 1500.0, "merekam satu foto %.0f mikrodetik, 60 kali sedetik" % us)
	m._finish()
	var n: Array = m.nilai_akhir
	_cek(n.size() == 2 and m.players[n[1]] == aku and n[0][n[1]][1] == 2, "pemain terbaik: " + String(m.players[n[1]].nama))
	_cek(m._sah_nilai(n) == n and m._sah_nilai([[], 3]).is_empty() and m._sah_nilai([]).is_empty(), "kiriman nilai mabar diperiksa")
	# kiper rebah yang belum pernah terbang tidak boleh menangkap bola yang lewat jauh darinya
	var gk = m.gk_of(1)
	gk.dive_side = 0.0
	gk.stun = 1.0
	_cek(m.kiper._jangkauan(gk, {"t": 1.0, "reaksi": 0.2}, 6.0, 0.3) < 0.0 and m.kiper._jangkauan(gk, {"t": 1.0, "reaksi": 0.2}, 0.4, 0.3) > 0.0, "jangkauan kiper rebah masuk akal")
	var kunci: Dictionary = Data.tim["pemain"][4]
	for x in m.nilai_tim(0):
		if x["nama"] == aku.nama:
			x["nomor"] = int(kunci["nomor"])
			x["nama"] = kunci["nama"]
			Data.catat_rapor([x], x["i"])
	_cek(int(Data.tim["pemain"][4]["rapor"]["gol"]) >= 2, "rapor pemain tersimpan")
	print("ULANGAN: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
