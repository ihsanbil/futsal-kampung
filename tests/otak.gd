extends Node
## Teman satu tim tidak boleh melamun: ada yang menekan walau pemain yang kamu pegang diam, dua orang saat diminta,
## kendali pindah sendiri saat bertahan, dan semua formasi menempati lapangan dengan benar.
const Match = preload("res://scripts/match.gd")
const Taktik = preload("res://scripts/taktik.gd")
var salah := 0
var m

func _laga(taktik := {}) -> void:
	if m != null:
		m.free()
	var aku := Data.tim_laga(Data.tim_awal())
	aku["taktik"] = Taktik.sah(taktik)
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [aku, Data.tim_laga(Data.lawan(3, 1, RandomNumberGenerator.new()))]})
	add_child(m)
	m.rng.seed = 7
	m.set_process(false)
	m._on_press("oper")

## Lawan membawa bola di titik ini; pemain yang kamu pegang jauh dan stiknya tidak disentuh.
func _dibawa_lawan(pos: Vector3):
	for f in 40:
		await get_tree().physics_frame
	m._antre.clear()
	m.state = "play"
	for p in m.players:
		p.siap = false
	var c = m.role_of(1, 3)
	c.taruh(pos, Vector3(-1, 0, 0))
	m.ball.place(pos + c.facing * 0.5)
	m._give(c)
	m.human = m.role_of(0, 4)
	m.human.taruh(Vector3(15, 0, 8), Vector3(-1, 0, 0))
	return c

func _dekat(jarak: float) -> int:
	return m.team_players[0].filter(func(p) -> bool: return p.role != 0 and m.flat_dist(p.global_position, m.ball.global_position) < jarak).size()

func _ready() -> void:
	seed(4)
	_laga()
	await _dibawa_lawan(Vector3(-3, 0, 3))
	var pindah := false
	var t := 0.0
	while _dekat(2.2) < 1 and t < 4.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	_cek(t < 2.2, "ada teman yang menekan sesudah %.1f detik" % t)
	for i in 90:
		pindah = pindah or m.human != m.role_of(0, 4)
		await get_tree().physics_frame
	_cek(pindah or m.has_possession(0), "kendali pindah sendiri saat bertahan")
	_laga()
	Settings.ganti_otomatis = 0
	var awal
	var jejak := [[], []]      # jarak orang kedua terdekat ke bola tiap langkah, selama lawan masih membawa bola: tanpa dan dengan diminta
	var menekan := [0.0, 0.0]
	var n := 0
	for ke in 36:      # enam tempat, tiga kali, masing-masing tanpa lalu dengan diminta
		var minta := ke % 2
		_laga()
		m.rng.seed = 20 + ke / 2
		await _dibawa_lawan(Vector3(-2.0 + ((ke / 2) % 6) * 1.5, 0, [3.0, -5.0, 0.0][(ke / 2) % 3]))
		awal = m.human
		if minta == 1:
			m._on_press("p_tembak")      # kotak ditahan: teman ikut menekan
		else:
			m._on_release("p_tembak", 0.1)
		await get_tree().physics_frame
		if m.otak.pengejar(0).size() != 1 + minta:
			_cek(false, "%d orang ditugasi menekan" % (1 + minta))
		jejak[minta] = []
		for i in 80:
			await get_tree().physics_frame
			if m.ball.holder == null or m.ball.holder.team != 1:
				break
			var d: Array = m.team_players[0].filter(func(p) -> bool: return p.role != 0).map(func(p) -> float: return m.flat_dist(p.global_position, m.ball.global_position))
			d.sort()
			jejak[minta].append(d[1])
		if minta == 1:      # dibandingkan di tempat dan saat yang sama; setengah detik pertama semua baru mulai berlari
			for i in range(30, mini(jejak[0].size(), jejak[1].size())):
				menekan[0] += jejak[0][i]
				menekan[1] += jejak[1][i]
				n += 1
		if m.human != awal and not m.has_possession(0) and m.ball.last_team != 0:
			_cek(false, "ganti otomatis dimatikan: kendali tetap")
	_cek(n > 200 and menekan[1] / n < menekan[0] / n - 0.2, "orang kedua lebih dekat saat diminta: %.2f m, tanpa diminta %.2f m (%d langkah)" % [menekan[1] / n, menekan[0] / n, n])
	Settings.ganti_otomatis = 1
	for f in Taktik.FORMASI:
		_laga({"formasi": f, "tekanan": 2, "garis": 2, "tempo": 2})
		var sah := true
		for r in 5:
			var k: Vector2 = m.tempat_mulai(0, r)
			var j: Vector2 = m.tempat_jaga(0, r)
			sah = sah and k.x < 0.0 and absf(k.y) < 9.5 and j.x > -19.5 and j.x < 8.0 and absf(j.y) < 9.5
		for i in 240:
			await get_tree().physics_frame
		var rapat := 99.0
		for a in m.team_players[0]:
			for b in m.team_players[0]:
				if a != b:
					rapat = minf(rapat, m.flat_dist(a.global_position, b.global_position))
		_cek(sah and rapat > 0.5, "formasi %s: jarak antarkawan terdekat %.1f m" % [f, rapat])
	_cek(Taktik.sah({"formasi": "9-9", "tekanan": 77, "tempo": "x", "sudut": 9, "penendang": -3}) == {"formasi": "1-2-1", "tekanan": 2, "tempo": 1, "garis": 1, "sudut": 2, "bebas": 0, "penendang": 0}, "taktik rusak dirapikan")
	print("OTAK: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)

func _cek(ok: bool, n: String) -> void:
	print("  " if ok else "  GAGAL ", n)
	if not ok:
		salah += 1
