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
	jauh.sort()
	var tengah: float = jauh[jauh.size() / 2] if jauh.size() > 0 else 9.0
	var hampir: float = jauh[int(jauh.size() * 0.85)] if jauh.size() > 0 else 9.0
	print("TERBANG %d ditepis dari %d, %d sambil terbang; tangan terjauh dari bola: separuhnya < %.2f m, 85%% < %.2f m; pergelangan paling menekuk %d derajat; siku atau tangan terendah %.2f m, bahu %.2f m" % [tepis, N, jauh.size(), tengah, hampir, tekuk, rendah, bahu])
	var gagal := 0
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
