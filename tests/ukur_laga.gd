extends Node
## Ukur jalannya laga: berapa gol, dari jarak berapa, dengan cara apa, dan seberapa sering rebutan berhasil.
## LAGA=4 jumlah laga, TINGKAT=1..5 lawan, BENIH=angka acak.
## ROBOT=kosong (komputer lawan komputer) atau cara main pengganti jari kamu:
##   sapu (selalu menyapu), serbu (lari lurus lalu tembak), wajar (membidik dan mengoper), diam (tidak menyentuh layar).
## BABAK=0,5,29 mengukur babak mode Tantangan itu, LAGA kali masing-masing, dan mencetak bintangnya. JURUS=lem,palu LATIH=0..5
## LEVEL=0 mudah, 1 normal, 2 sulit.
## Jalankan: LAGA=4 godot --headless --fixed-fps 60 --path . res://tests/ukur_laga.tscn
const Jenjang = preload("res://scripts/jenjang.gd")
const App = preload("res://scripts/main.gd")
const Match = preload("res://scripts/match.gd")
var m
var ke := 0
var jumlah := 4
var tingkat := 2
var robot := ""
var t_robot := 0.0
var tahan := 0.0
var t_oper := 0.0
var hasil := []
var babak := -1
var jaga := [[], []]

func _env(n: String, d: String) -> String:
	return OS.get_environment(n) if OS.get_environment(n) != "" else d

func _ready() -> void:
	jumlah = int(_env("LAGA", "4"))
	tingkat = int(_env("TINGKAT", "2"))
	robot = _env("ROBOT", "")
	seed(int(_env("BENIH", "1")))
	_mulai()

func _mulai() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_env("BENIH", "1")) * 100 + ke
	var me := Data.tim_awal()
	var n := int(_env("LATIH", "0"))
	me["latih"] = {"lari": n, "tembak": n, "rebut": n, "kiper": n}
	var cfg := {"mode": "laga", "auto": robot == "", "lapangan": "gang", "babak_detik": 120.0,
		"tim": [Data.tim_laga(me), Data.tim_laga(Data.lawan(tingkat, rng.randi_range(0, 7), rng))]}
	var daftar := OS.get_environment("BABAK").split(",", false)
	if not daftar.is_empty():
		babak = int(daftar[ke / jumlah])
		var app := App.new()
		cfg["tim"][1] = Data.tim_laga(app._lawan_babak(babak))
		app.free()
		cfg["babak"] = babak
		cfg["babak_detik"] = float(Jenjang.BABAK[babak]["detik"])
	Settings.level = int(_env("LEVEL", "1"))
	if daftar.is_empty():
		cfg["tim"][1]["kekuatan"] = Settings.kuat_lawan(cfg["tim"][1]["kekuatan"])
	cfg["tim"][0]["jurus"] = Array(OS.get_environment("JURUS").split(",", false))
	m = Match.new(cfg)
	add_child(m)
	m.rng.seed = rng.seed
	for p in m.players:
		p.tree.active = false      # yang diukur keputusan, bukan pose
		p.lembut.active = false
		p.lirik.active = false
		p.set_process(false)
	m.set_process(false)
	m.hud.set_process(false)
	m.hud.visible = false

func _physics_process(dt: float) -> void:
	# Godot mengalikan besar langkah fisika dengan time_scale. Tick dinaikkan sama banyak supaya tiap
	# langkah tetap 1/60 detik, persis seperti di tablet.
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	if dt > 1.0 / 60.0 + 0.0005 and Engine.get_physics_frames() > 20:
		push_error("SCRIPT ERROR: langkah fisika %.4f, ukuran tidak sah" % dt)
	if m == null:
		return
	for p in m.players:
		p.maju_fase(dt)
	if m._tirai:
		m.hud._process(dt)
	# seberapa rapat komputer menjaga: jarak pemain (yang bukan dipegang orang) terdekat ke pembawa bola lawan
	var c = m.ball.holder
	if m.state == "play" and c != null and c.role != 0:
		var dekat := 99.0
		for p in m.team_players[1 - c.team]:
			if p.role != 0 and not m.dikendali(p):
				dekat = minf(dekat, m.flat_dist(p.global_position, c.global_position))
		jaga[1 - c.team].append(dekat)
	if robot != "" and m.human != null:
		_robot(dt)
	if m.state != "end":
		return
	for g in m.log_goals:
		print("GOL ", g)
	print("LAGA skor %d-%d gaya %s " % [m.score[0], m.score[1], m.gaya(1)], JSON.stringify(m.get("catatan")) if m.get("catatan") != null else "")
	if babak >= 0:
		print("BABAK %d %s" % [babak + 1, JSON.stringify(Jenjang.nilai(babak, m.score, m.stats).map(func(x: bool) -> int: return int(x)))], " skor %d-%d " % m.score, JSON.stringify(m.stats))
	hasil.append(m.score.duplicate())
	m.queue_free()
	m = null
	ke += 1
	if ke >= jumlah * maxi(1, OS.get_environment("BABAK").split(",", false).size()):
		_ringkas()
		get_tree().quit()
	else:
		_mulai.call_deferred()

func _ringkas() -> void:
	for t in 2:
		var a: Array = jaga[t]
		a.sort()
		if a.size() > 0:
			print("JAGA tim%d jarak tengah %.1f m, dalam 2,5 m %d%%" % [t, a[a.size() / 2], 100 * a.filter(func(x: float) -> bool: return x < 2.5).size() / a.size()])

func _tombol(n: String) -> void:
	m._on_press(n)
	m._on_release(n, 0.05)

func _robot(dt: float) -> void:
	# gocek: seperti wajar, mengocek saat diserbu. curang: menekan gocek terus-menerus
	var cerdas: bool = robot in ["wajar", "gocek", "curang"]
	t_robot -= dt
	t_oper -= dt
	var h = m.human
	var b: Vector3 = m.ball.global_position
	var punya: bool = m.ball.holder == h and not m.ball.in_hands
	var gol := Vector3(20, 0, 0)
	var arah := Vector3.ZERO
	m.hud._down["lari"] = false
	if robot == "diam":
		return
	if m.is_locked(h):
		if t_robot <= 0.0 and m.state_t > 0.8:
			t_robot = 1.0
			m.hud.joy = Vector2(0.6, 0.6 if randf() < 0.5 else -0.6)
			if String(m._jenis_mati) in ["penalti", "sepuluh"] or m.state == "adu_siap":
				m._on_press("tendang")
				m.charge = 0.6
				m._on_release("tendang", 0.5)
			else:
				_tombol("oper")
		return
	if punya and robot in ["gocek", "curang"] and m.state == "play" and h.gocek_cool <= 0.0 and h.gocek_t <= 0.0:
		for o in m.team_players[1]:
			var ke: Vector3 = h.global_position - o.global_position
			if o.role != 0 and (robot == "curang" or (ke.length() < 1.9 and o.velocity.dot(ke.normalized()) > 1.5 and h.facing.dot(-ke.normalized()) > 0.2)):
				var sisi := Vector3(h.facing.z, 0, -h.facing.x) * (1.0 if randf() < 0.5 else -1.0)
				m.hud.joy = Vector2(sisi.x, sisi.z)
				_tombol("gocek")
				break
	if punya:
		var d: float = m.flat_dist(h.global_position, gol)
		arah = (gol - h.global_position).normalized()
		if cerdas:
			for o in m.team_players[1]:
				var off: Vector3 = h.global_position - o.global_position
				if off.length() < 3.0:
					arah += off.normalized() * (3.0 - off.length()) * 0.7
			arah = arah.normalized()
			if t_robot <= 0.0:
				t_robot = 0.4      # kira-kira secepat orang berpikir
				var dekat: float = m.openness(h.global_position, 0)
				var kawan = null
				var nilai := 0.0
				for k in m.team_players[0]:
					if k == h or k.role == 0:
						continue
					var kp: Vector3 = k.global_position
					var bebas: float = minf(m.openness(kp, 0), 4.0)
					if m.lane_free(h.global_position, kp, 0) < 0.8 or bebas < 1.2:
						continue
					var n: float = bebas * 0.5 + (kp.x - h.global_position.x) * 0.15 + randf() * 0.8
					if n > nilai:
						nilai = n
						kawan = k
				if kawan != null and m.charge < 0.0 and (dekat < 2.2 or (nilai > 3.0 and d > 9.0 and t_oper <= 0.0)):
					var ke: Vector3 = (kawan.global_position - h.global_position).normalized()
					m.hud.joy = Vector2(ke.x, ke.z)
					t_oper = 1.4
					_tombol("oper")
					return
		if d < (7.0 if not cerdas else 11.0) or (cerdas and tahan > 0.0):
			tahan += dt
			if m.charge < 0.0:
				m._on_press("tendang")
			var gk = m.gk_of(1)
			arah = Vector3(0.6, 0, -0.8 if (gk.global_position.z > 0.0 if cerdas else false) else (0.8 if cerdas else 0.0))
			if m.charge > 0.55:
				m.hud.joy = Vector2(arah.x, arah.z)
				m._on_release("tendang", 0.5)
				tahan = 0.0
		m.hud._down["lari"] = m.openness(h.global_position, 0) > 2.5
	else:
		tahan = 0.0
		m.charge = -1.0
		var to: Vector3 = b - h.global_position
		if cerdas and m.ball.holder != null and m.ball.holder.team == 1:
			to += (Vector3(-20, 0, 0) - b).normalized() * 0.9
		arah = to.normalized() if to.length() > 0.3 else Vector3.ZERO
		var db: float = m.flat_dist(h.global_position, b)
		m.hud._down["lari"] = db > 3.0
		if t_robot <= 0.0 and m.ball.holder != null and m.ball.holder.team == 1 and m.state == "play":
			if robot == "sapu" and db < 1.8:
				t_robot = 0.3
				_tombol("terobos")
			elif robot != "sapu" and db < 1.15:
				t_robot = 0.45 if robot == "serbu" else randf_range(0.5, 0.9)
				_tombol("tendang")
			elif db > 9.0:
				t_robot = 0.6
				_tombol("oper")
	m.hud.joy = Vector2(arah.x, arah.z)
