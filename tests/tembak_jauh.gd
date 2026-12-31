extends Node
## Tembakan dari jauh ke kiper yang berdiri wajar: berapa persen masuk menurut jarak, dan apakah kiper menghadap bola
## saat menangkap, menepis, atau terbang. TINGKAT=1..5 lawan, KALI=ulangan tiap susunan, JEJAK=1 mencetak yang membelakangi.
## godot --headless --fixed-fps 60 --path . res://tests/tembak_jauh.tscn
const Match = preload("res://scripts/match.gd")
const JARAK := [9.0, 14.0, 20.0, 26.0, 32.0, 37.0]
var m
var salah := 0

func _cek(ok: bool, t: String) -> void:
	print("JAUH: ", "" if ok else "GAGAL ", t)
	salah += int(not ok)

func _tunggu(d: float) -> void:
	for i in int(d * 60.0):
		await get_tree().physics_frame

## Dipercepat 6 kali dengan langkah tetap 1/60 detik. Laga mengatur time_scale sendiri, jadi dipasang tiap langkah.
func _physics_process(_dt: float) -> void:
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360

func _ready() -> void:
	seed(4)
	get_tree().create_timer(900.0, true, false, true).timeout.connect(func() -> void:
		print("JAUH GAGAL: berhenti di tengah")
		get_tree().quit(1))
	var env := func(n: String, d: String) -> String: return OS.get_environment(n) if OS.get_environment(n) != "" else d
	var tingkat := int(env.call("TINGKAT", "3"))
	var kali := int(env.call("KALI", "2"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "babak_detik": 99999.0, "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(tingkat, 2, rng))]})
	add_child(m)
	m.set_process(false)
	m.hud.set_process(false)
	m._on_press("oper")
	await _tunggu(1.0)
	var p = m.role_of(0, 4)
	var gk = m.gk_of(1)
	var s: float = m.attack_sign(0)
	var hasil := {}
	var hadap := []      # [cos sudut ke bola, keterangan] saat menyentuh atau terbang
	for d in JARAK:
		hasil[d] = {}
		for tenaga in [0.5, 0.7, 0.85, 0.95]:
			for tz in [0.0, 0.7, -1.1]:
				for ke in kali:
					m._antre.clear()
					m.ball.holder = null
					m.ball.in_hands = false
					m.ball.freeze = false
					m._pantul = {}
					m.setpiece_taker = null
					m.state = "play"
					for q in m.players:
						q.stun = 0.0
						q.dive_t = 0.0
						if q.role != 0 and q != p:
							q.taruh(Vector3(-s * 17.0, 0, (5.0 + q.role * 0.9) * (1.0 if q.team == 0 else -1.0)), Vector3(s, 0, 0))
							q.stun = 9.0
					var asal := Vector3(s * (20.0 - d), 0, [0.0, 3.5, -3.5][ke % 3])
					p.taruh(asal, Vector3(s, 0, 0))
					m.ball.place(asal + Vector3(s * 0.5, 0, 0))
					m._give(p)
					# kiper diberi waktu menempati tempat jaganya
					for i in 50:
						await get_tree().physics_frame
						p.move_dir = Vector3.ZERO
					if m.ball.holder != p:
						continue
					m._lepas_tembak(p, tenaga, tz, true, false)
					var id: int = m.ball.shot_id
					var akhir := "lewat"
					var jejak := []
					var terbang := false
					for i in 260:
						var tadi: bool = gk.dive_t > 0.0
						var ke_bola: Vector3 = m.ball.global_position - gk.global_position
						var laju: float = m.ball.linear_velocity.x * s
						var gk_sentuh: bool = m.ball.last_touch == gk
						# yang lewat di luar tiang bukan tembakan lagi: kiper menjemput bola liar, menghadap bolanya
						var bv: Vector3 = m.ball.linear_velocity
						var luar: bool = laju > 0.5 and absf(m.ball.global_position.z + bv.z * (20.0 - m.ball.global_position.x * s) / laju) > m.GOAL_HW + 0.35
						ke_bola.y = 0
						await get_tree().physics_frame
						if i % 5 == 0:
							jejak.append("%d bola (%.1f %.2f %.2f) laju %.1f kiper (%.2f %.2f) hadap %.2f terbang %.2f stun %.2f tuju %s" % [i, m.ball.global_position.x, m.ball.global_position.y, m.ball.global_position.z, m.ball.linear_velocity.x, gk.global_position.x, gk.global_position.z, gk.facing.x, gk.dive_t, gk.stun, gk.jenis_terbang])
						var arah: Vector3 = asal - gk.global_position
						arah.y = 0
						var c: float = gk.facing.dot(arah.normalized())
						var ket := "%s jarak %.0f tenaga %.2f arah %.1f" % [gk.jenis_terbang if gk.dive_t > 0.0 else "berdiri", d, tenaga, tz]
						if gk.dive_t > 0.0 and not tadi and not terbang:
							terbang = true
							hadap.append([c, "terbang " + ket])
						if m.state == "goal":
							akhir = "gol " + String(m.shot_eval.get(id, "?"))
							if OS.get_environment("JEJAK") == "gol":
								print("JEJAK ", akhir, " jarak ", d, " tenaga ", tenaga, " arah ", tz, "\n   ", "\n   ".join(jejak.slice(-14)))
							break
						if m.ball.holder == gk:
							akhir = "tangkap"
							# tembakan langsung: dada ke arah penendang. Bola muntah atau melenceng boleh dijemput ke samping, asal menghadap bolanya
							if laju < 4.0 or gk_sentuh or luar:
								c = gk.facing.dot(ke_bola.normalized()) if ke_bola.length() > 0.7 else 1.0
							hadap.append([c, "tangkap " + ket])
							if c < 0.35 and OS.get_environment("JEJAK") != "":
								print("JEJAK belakang ", ket, "\n   ", "\n   ".join(jejak.slice(-14)))
							break
						if m.ball.last_touch == gk:
							akhir = "tepis"
							if not terbang:
								hadap.append([c, "tepis " + ket])
							break
						if m.state != "play":
							break
					hasil[d][akhir] = int(hasil[d].get(akhir, 0)) + 1
					if m.state == "goal":
						m.state = "play"
						m.celebrate_p = null
	var jauh := [0, 0]
	for d in JARAK:
		var h: Dictionary = hasil[d]
		var semua := 0
		var gol := 0
		var tepat := 0
		for k in h:
			semua += h[k]
			gol += h[k] if String(k).begins_with("gol") else 0
			tepat += h[k] if k != "lewat" else 0
		print("JAUH: %2.0f m gol %2d%% dari semua, %2d%% dari yang tepat sasaran (%d) %s" % [d, 100 * gol / maxi(semua, 1), 100 * gol / maxi(tepat, 1), tepat, str(h)])
		if d >= 20.0:
			jauh[0] += gol
			jauh[1] += semua
	_cek(jauh[0] <= jauh[1] * 0.1, "dari 20 meter ke atas jarang masuk: %d gol dari %d tembakan" % jauh)
	var buruk := hadap.filter(func(x: Array) -> bool: return x[0] < 0.35)
	_cek(buruk.size() <= hadap.size() * 0.02, "kiper menghadap bola: %d dari %d kali membelakangi atau menyamping %s" % [buruk.size(), hadap.size(), str(buruk.slice(0, 6).map(func(x: Array) -> String: return "%.2f %s" % x))])
	print("JAUH ", "OK" if salah == 0 else "GAGAL %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
