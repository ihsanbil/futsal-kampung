extends Node
## Kiper ditembaki dari banyak tempat: saat menepis sambil terbang, dua tangan harus di bola, dan pergelangannya tidak patah.
const Match = preload("res://scripts/match.gd")
const N := 70
var tangan := [Vector3.ZERO, Vector3.ZERO]
var tekuk := 0.0
var rendah := 9.0
var bahu := 9.0

func _ready() -> void:
	seed(5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var m = Match.new({"mode": "laga", "auto": true, "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	m.rng.seed = 5
	m.auto = false
	rng.seed = 5
	var gk = m.team_players[0][0]
	var sk: Skeleton3D = gk.find_children("*", "Skeleton3D", true, false)[0]
	sk.skeleton_updated.connect(func() -> void:
		for i in 2:
			var s: String = ["_l", "_r"][i]
			var o := []
			for n in ["lowerarm", "hand", "middle_01"]:
				o.append(sk.get_bone_global_pose(sk.find_bone(n + s)).origin)
			tangan[i] = sk.global_transform * (o[2] as Vector3)
			if gk.stun > 0.0:
				rendah = minf(rendah, (sk.global_transform * (o[1] as Vector3)).y)
				rendah = minf(rendah, (sk.global_transform * (o[0] as Vector3)).y)
				bahu = minf(bahu, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm" + s)).origin).y)
			if gk.raih.terbang_t > 0.0:
				tekuk = maxf(tekuk, rad_to_deg((o[1] - o[0]).angle_to(o[2] - o[1]))))
	var tepis := 0
	var jauh := []
	for ke in N:
		gk.stun = 0.0
		m.penalti_t = 0.0
		var b := Vector3(-m.HX + rng.randf_range(6.0, 12.0), 0.11, rng.randf_range(-4.5, 4.5))
		var tp: Vector3 = m.kiper._tempat(b, -m.HX, 1.0)
		gk.taruh(tp, (b - tp).normalized())
		m.ball.holder = null
		m.ball.in_hands = false
		var tuju := Vector3(-m.HX, rng.randf_range(0.11, 1.85), rng.randf_range(-1.35, 1.35))
		var laju := rng.randf_range(12.0, 22.0)
		var titik := Vector3.ZERO
		var terbang := false
		for i in 130:
			for q in m.players:
				if q != gk:
					q.stun = 1.0
					q.global_position = Vector3(9.0 - q.role * 0.5, 0, -9 if q.team == 0 else 9)
			m.state = "play"
			if i < 14:
				m.ball.place(b)
			elif i == 14:
				var d := tuju - b
				var t := Vector2(d.x, d.z).length() / laju
				m.ball.kick(Vector3(d.x / t, d.y / t + 4.9 * t, d.z / t) * 1.04, m.team_players[1][4])
			elif i > 16:
				if m.kiper._t[0].get("selesai", false):
					var hasil: String = m.shot_eval.get(m.kiper._t[0]["id"], "")
					tepis += int(hasil == "ditepis")
					if hasil == "ditepis" and terbang:
						jauh.append(maxf(tangan[0].distance_to(titik), tangan[1].distance_to(titik)))
					break
				var bidang: float = gk.global_position.x + 0.22
				var r: Vector3 = m.kiper.ramal(m.ball.global_position, m.ball.linear_velocity, bidang)
				if r.x >= 0.0:
					titik = Vector3(bidang, r.y, r.z)
				terbang = terbang or gk.dive_t > 0.0
			await get_tree().physics_frame
			await get_tree().process_frame
		for i in 20:
			await get_tree().process_frame
	# Bola lambung dari tengah lapangan: melayang sekitar dua detik, kiper harus mundur dan menangkapnya,
	# bukan diam di depan lalu kebobolan lewat atas kepala.
	var lambung_ditepis := 0
	var lambung_n := 20
	for ke in lambung_n:
		gk.stun = 0.0
		gk.dive_t = 0.0
		m.penalti_t = 0.0
		var b2 := Vector3(rng.randf_range(-2.0, 2.0), 0.11, rng.randf_range(-2.0, 2.0))
		var tp2: Vector3 = m.kiper._tempat(b2, -m.HX, 1.0)
		gk.taruh(tp2, (b2 - tp2).normalized())
		m.ball.holder = null
		m.ball.in_hands = false
		# seperti tembakan tenaga kecil dari tengah: pelan, melambung tinggi di atas kiper, turun masuk gawang
		var tuju2 := Vector3(-m.HX, rng.randf_range(0.2, 1.1), rng.randf_range(-1.2, 1.2))
		var laju2 := rng.randf_range(14.0, 16.5)
		var jarak2 := Vector2(tuju2.x - b2.x, tuju2.z - b2.z).length()
		var lama: float = -log(maxf(0.1, 1.0 - jarak2 * m.ball.linear_damp / laju2)) / m.ball.linear_damp
		for i in 220:
			for q in m.players:
				if q != gk:
					q.stun = 1.0
					q.global_position = Vector3(9.0 - q.role * 0.5, 0, -9 if q.team == 0 else 9)
			m.state = "play"
			if i < 14:
				m.ball.place(b2)
			elif i == 14:
				var redam: float = m.ball.linear_damp
				var f := (1.0 - exp(-lama * redam)) / redam
				var v := Vector3((tuju2.x - b2.x) / f, (tuju2.y - b2.y + 4.9 * lama * lama) / f, (tuju2.z - b2.z) / f)
				m.ball.kick(v, m.team_players[1][4])
			elif i > 16:
				if m.ball.holder == gk or m.kiper._t[0].get("selesai", false):
					lambung_ditepis += int(m.ball.holder == gk or m.shot_eval.get(m.kiper._t[0]["id"], "") == "ditepis")
					break
				if m.ball.global_position.x < -m.HX - 0.5:
					break
			await get_tree().physics_frame
			await get_tree().process_frame
		for i in 20:
			await get_tree().process_frame
	print("LAMBUNG %d ditepis atau ditangkap dari %d tembakan lambung tengah lapangan" % [lambung_ditepis, lambung_n])
	# Umpan silang lambung ke tiang jauh: lintasannya tidak masuk mulut gawang,
	# jadi kiper harus keluar menjemputnya, bukan mundur atau terbang seperti
	# menghadap tembakan lalu meninggalkannya untuk penyerang tiang jauh.
	var silang_ditangkap := 0
	var silang_terbang := 0
	var silang_n := 12
	for ke in silang_n:
		gk.stun = 0.0
		gk.dive_t = 0.0
		m.penalti_t = 0.0
		var sisi := 1.0 if ke % 2 == 0 else -1.0
		var b3 := Vector3(-14.5, 0.11, sisi * 7.0)
		var tp3: Vector3 = m.kiper._tempat(b3, -m.HX, 1.0)
		gk.taruh(tp3, (b3 - tp3).normalized())
		m.ball.holder = null
		m.ball.in_hands = false
		var tuju3 := Vector3(-18.7, rng.randf_range(1.0, 1.5), -sisi * rng.randf_range(2.2, 2.8))
		var lama3 := rng.randf_range(1.25, 1.55)
		var terbang3 := false
		for i in 220:
			for q in m.players:
				if q != gk:
					q.stun = 1.0
					q.global_position = Vector3(9.0 - q.role * 0.5, 0, -9 if q.team == 0 else 9)
			m.state = "play"
			if i < 14:
				m.ball.place(b3)
			elif i == 14:
				var redam3: float = m.ball.linear_damp
				var f3 := (1.0 - exp(-lama3 * redam3)) / redam3
				m.ball.kick(Vector3((tuju3.x - b3.x) / f3, (tuju3.y - b3.y + 4.9 * lama3 * lama3) / f3, (tuju3.z - b3.z) / f3), m.team_players[1][4])
			elif i > 16:
				terbang3 = terbang3 or gk.dive_t > 0.0
				if m.ball.holder == gk:
					silang_ditangkap += 1
					break
				if m.ball.global_position.x < -m.HX - 0.3 or (m.ball.global_position.z * -sisi > absf(tuju3.z) + 0.6 and m.ball.global_position.x < -17.0):
					break
			await get_tree().physics_frame
			await get_tree().process_frame
		silang_terbang += int(terbang3)
		for i in 20:
			await get_tree().process_frame
	print("SILANG %d ditangkap kiper dari %d umpan silang lambung ke tiang jauh, %d kali kiper terbang" % [silang_ditangkap, silang_n, silang_terbang])
	jauh.sort()
	var tengah: float = jauh[jauh.size() / 2] if jauh.size() > 0 else 9.0
	var hampir: float = jauh[int(jauh.size() * 0.85)] if jauh.size() > 0 else 9.0
	print("TERBANG %d ditepis dari %d, %d sambil terbang; tangan terjauh dari bola: separuhnya < %.2f m, 85%% < %.2f m; pergelangan paling menekuk %d derajat; siku atau tangan terendah %.2f m, bahu %.2f m" % [tepis, N, jauh.size(), tengah, hampir, tekuk, rendah, bahu])
	var gagal := 0
	if lambung_ditepis < lambung_n * 0.8:
		gagal += 1
		print("GAGAL: bola lambung tengah lapangan masih jadi gol mudah")
	if silang_ditangkap < silang_n * 0.75 or silang_terbang > 0:
		gagal += 1
		print("GAGAL: umpan silang lambung ditinggalkan kiper atau dikira tembakan")
	if jauh.size() < 12 or tepis < N * 0.6 or tepis > N * 0.92:
		gagal += 1
		print("GAGAL: tepisan kiper di luar kewajaran")
	if tengah > 0.32 or hampir > 0.5:
		gagal += 1
		print("GAGAL: tangan kiper tidak sampai ke bola yang ditepisnya")
	if tekuk > 65.0:
		gagal += 1
		print("GAGAL: pergelangan kiper menekuk patah")
	if rendah < 0.03:
		gagal += 1
		print("GAGAL: tangan kiper menembus lantai")
	if bahu < 0.05:
		gagal += 1
		print("GAGAL: bahu kiper menembus lantai")
	get_tree().quit(gagal)
