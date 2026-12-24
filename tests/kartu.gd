extends Node
## Tes wasit dan kartu: kapan kuning, kapan merah, siapa keluar, kapan timnya lengkap lagi.
## Jalankan: godot --headless --fixed-fps 60 --path . res://tests/kartu.tscn
const Match = preload("res://scripts/match.gd")
var m
var _gagal := 0

func _cek(benar: bool, ket: String) -> void:
	print("KARTU: ", "benar  " if benar else "GAGAL  ", ket)
	if not benar:
		_gagal += 1

func _tunggu(d: float) -> void:
	for i in int(d * 60.0):
		await get_tree().physics_frame

func _sampai(syarat: Callable, batas: float) -> bool:
	for i in int(batas * 60.0):
		if syarat.call():
			return true
		await get_tree().physics_frame
	return syarat.call()

func _baru(babak := 180.0) -> void:
	if m != null:
		m.queue_free()
		await _tunggu(0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "babak_detik": babak, "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(2, 2, rng))]})
	add_child(m)
	m.rng.seed = 11
	m._on_press("oper")
	await _tunggu(1.2)
	m._antre.clear()
	m.ball.holder = null
	m.state = "play"

## Tim 0 melanggar pembawa bola tim 1, yang menyerang ke kiri. halang: berapa kawan pelanggar berdiri di depan gawangnya.
func _langgar(p, x: float, belakang: bool, kencang: bool, halang: int, c = null) -> void:
	if c == null:
		c = m.role_of(1, 4)
	m.state = "play"
	m._antre.clear()
	var n := 0
	for o in m.players:
		o.stun = 0.0
		if o.role != 0 and o != p and o != c:
			o.taruh(Vector3(17.0 - o.role, 0, 8.5 * (1 if o.team == 0 else -1)), Vector3(1, 0, 0))
			if o.team == 0 and n < halang:
				o.taruh(Vector3(x - 2.5 - n * 1.5, 0, 0.8 - n * 1.4), Vector3(1, 0, 0))
				n += 1
	c.taruh(Vector3(x, 0, 0), Vector3(-1, 0, 0))
	m.ball.place(c.global_position + Vector3(-0.5, 0, 0))
	m._give(c)
	p.taruh(Vector3(x + (1.0 if belakang else -1.0), 0, 0), Vector3(-1.0 if belakang else 1.0, 0, 0))
	p.velocity = p.facing * (7.0 if kencang else 1.0)
	m.half_time = 180.0
	m._pelanggaran(p, c)

func _main_lagi() -> bool:
	return await _sampai(func() -> bool: return m.state == "play", 22.0)

func _ready() -> void:
	seed(5)
	Settings.ulangan = false
	# --- pelanggaran biasa
	await _baru()
	var a = m.role_of(0, 2)
	_langgar(a, 4.0, false, false, 3)
	_cek(m.state == "ambil" and m.kartu.kini.is_empty(), "senggolan biasa di tengah lapangan: tendangan bebas tanpa kartu")
	_cek(await _main_lagi(), "laga jalan lagi")

	# --- kuning, lalu kuning kedua
	_langgar(a, 4.0, true, true, 3)
	_cek(m.state == "kartu" and m.kartu.kini.get("jenis") == "kuning" and m.kartu.punya_kuning(a), "menyapu keras dari belakang: kuning (%s)" % m.kartu.kini.get("alasan", ""))
	await _tunggu(m.kartu.SOROT + 1.3)
	var w = m.wasit.orang[0]
	_cek(m.flat_dist(w.global_position, a.global_position) < 1.6 and w.aksi_nama == "kartu" and m.wasit._kartu.visible, "wasit berdiri di depannya dan mengangkat kartu")
	_cek(w.facing.dot((a.global_position - w.global_position).normalized()) > 0.95 and a.facing.dot(w.facing) < -0.9, "wasit dan pemain berhadapan (%.2f, %.2f)" % [w.facing.dot((a.global_position - w.global_position).normalized()), a.facing.dot(w.facing)])
	_cek(m.cam.global_position.distance_to(a.global_position) < 5.0, "kamera mendekat")
	var halang := []
	for o in m.players:
		var v: Vector3 = o.global_position + Vector3(0, 1.1, 0)
		if o != a and m.cam.is_position_in_frustum(v) and m.cam.global_position.distance_to(v) < 4.2:
			halang.append(o.nama)
	_cek(halang.is_empty(), "tidak ada yang menghalangi kamera %s" % [halang])
	_cek(await _main_lagi() and m.kartu.kini.is_empty() and m.team_players[0].size() == 5, "sesudah kuning tetap berlima dan laga jalan lagi")
	_cek(absf(w.global_position.z) > m.HZ + 0.4, "wasit kembali ke pinggir lapangan (z %.1f)" % w.global_position.z)
	_cek(m.catatan["kuning"] == [1, 0] and m.papan_statistik().size() == m.STATISTIK.size() * 2 + 2, "tercatat di statistik")

	m.human = a
	var orang: Dictionary = a.data
	_langgar(a, 4.0, true, true, 3)
	_cek(m.kartu.kini.get("jenis") == "kedua", "kuning kedua")
	_cek(await _main_lagi(), "laga jalan lagi sesudah kartu merah")
	_cek(m.team_players[0].size() == 4 and m.players.size() == 9 and a.keluar and not a in m.players, "tim tinggal berempat")
	_cek(m.human != null and m.human != a and m.human.team == 0 and not m.human.keluar, "kendali pindah ke kawan")
	_cek(await _sampai(func() -> bool: return not a.visible, 14.0), "yang dikeluarkan pergi dari lapangan (%.1v, tampak %s)" % [a.global_position, a.tampak])
	_cek(absf(m.kartu.sisa(0) - 90.0) < 30.0, "hitungan berjalan: %d detik" % m.kartu.sisa(0))
	_cek(m.kartu.sisa(1) == 0, "tim lawan tidak dihitung")
	var masih: float = m.kartu.keluar[0]["sisa"]
	m.state = "ambil"
	m.setpiece_taker = m.role_of(0, 4)
	m.clock = 100.0
	m.kartu.keluar[0]["sisa"] = 1.0
	m.state = "play"
	_cek(await _sampai(func() -> bool: return m.team_players[0].size() == 5, 12.0), "waktu habis: berlima lagi")
	_cek(a.visible and a.data != orang and not m.kartu.kena_merah(0, a.role), "yang masuk orang lain: %s menggantikan %s" % [a.nama, orang["nama"]])
	var no: int = m.teams[0]["pemain"].find(orang)
	_cek(no >= 5 and m.kartu.kena_merah(0, no), "yang kena merah tercatat di bangku cadangan")
	for r in range(1, 5):
		_cek(m.saran_ganti(0, r) != no, "pelatih tidak memasukkannya lagi (tempat %d)" % r)
	_cek(masih > 0.0, "sisa %.0f" % masih)

	# --- merah langsung dan kebobolan
	await _baru()
	a = m.role_of(0, 4)
	_langgar(a, -9.0, true, false, 0)
	_cek(m.kartu.kini.get("jenis") == "merah" and m._jenis_mati == "bebas", "menggagalkan peluang gol di luar kotak: merah")
	_cek(await _main_lagi() and m.team_players[0].size() == 4, "berempat")
	m.start_kickoff(0)
	_cek(m.setpiece_taker != null and m.setpiece_taker.role != 0 and not m.setpiece_taker.keluar and m.ball.holder == m.setpiece_taker, "kick off tetap ada penendangnya")
	await _tunggu(0.2)
	m.state = "play"
	m.ball.last_touch = m.role_of(1, 4)
	m._goal(0)
	_cek(m.kartu.sisa(0) > 0, "mencetak gol saat kalah jumlah: tetap berempat")
	m.start_kickoff(1)
	m.state = "play"
	m._goal(1)
	m.start_kickoff(0)
	_cek(m.team_players[0].size() == 5 and m.kartu.keluar.is_empty(), "kebobolan saat kalah jumlah: berlima lagi")
	_cek(m.role_of(0, 4).global_position.length() < 1.0, "yang baru masuk ikut kick off")

	# --- kotak penalti
	await _baru()
	a = m.role_of(0, 1)
	_langgar(a, -16.0, true, false, 0)
	_cek(m._jenis_mati == "penalti" and m.kartu.kini.get("jenis") == "kuning", "di kotak penalti: penalti dan kuning, bukan merah")
	_cek(await _sampai(func() -> bool: return m.catatan.get("tembak", [0, 0])[1] > 0, 18.0), "penaltinya tetap ditendang")

	# --- pelanggaran berulang
	await _baru()
	a = m.role_of(0, 3)
	for i in 3:
		_langgar(a, 6.0, false, false, 3)
		if i < 2:
			_cek(m.state == "ambil", "pelanggaran ke-%d: belum kartu" % (i + 1))
			m.state = "play"
	_cek(m.kartu.kini.get("alasan") == "Pelanggaran berulang", "pelanggaran ketiga orang yang sama: kuning")

	# --- kiper
	await _baru()
	var gk = m.gk_of(0)
	var nama_gk: String = gk.nama
	_langgar(gk, -11.0, false, false, 0)
	_cek(m.kartu.kini.get("jenis") == "merah", "kiper menjatuhkan penyerang yang tinggal berhadapan: merah")
	_cek(await _main_lagi(), "laga jalan lagi")
	_cek(m.gk_of(0) != null and m.gk_of(0).nama != nama_gk and m.team_players[0].size() == 4, "kiper cadangan masuk (%s), satu pemain lapangan keluar" % m.gk_of(0).nama)
	for k in m.kartu.keluar:
		k["sisa"] = 0.1
	_cek(await _sampai(func() -> bool: return m.team_players[0].size() == 5, 12.0) and m.gk_of(0).nama != nama_gk, "lengkap lagi, kiper lama tetap di luar")

	# --- paling sedikit tiga orang
	await _baru()
	for r in [1, 2, 3]:
		_langgar(m.role_of(0, r), -9.0, true, false, 0)
		await _main_lagi()
	_cek(m.team_players[0].size() == 3, "tidak pernah kurang dari tiga orang (%d)" % m.team_players[0].size())
	_cek(await _sampai(func() -> bool: return m.state == "play", 5.0), "laga tiga lawan lima tetap jalan")
	m.auto = true
	m.human = null
	await _tunggu(12.0)
	_cek(m.state != "", "komputer meneruskan laga tanpa galat")

	# --- adu penalti
	m.kartu.keluar.map(func(k) -> void: k["sisa"] = 50.0)
	m.cfg["gugur"] = true
	m.pen_kicks = [0, 0]
	m._adu_berikut()
	_cek(m.team_players[0].size() == 5 and m.setpiece_taker.team == 0, "adu penalti: tim lengkap kembali")

	print("KARTU: SELESAI" if _gagal == 0 else "KARTU: %d GAGAL" % _gagal)
	get_tree().quit(0 if _gagal == 0 else 1)
