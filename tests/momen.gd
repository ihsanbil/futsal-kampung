extends Node
## Foto momen laga yang jarang muncul: MOMEN=bidik,rebut,rawan,bebas,penalti,sepuluh,gol  FOTO_DIR=/folder
const Match = preload("res://scripts/match.gd")
var m

func _tunggu(d: float) -> void:
	for i in int(d * 60.0):
		await get_tree().physics_frame

func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/momen-%s.png" % [OS.get_environment("FOTO_DIR"), n])

func _ready() -> void:
	seed(5)
	for n in OS.get_environment("MOMEN").split(","):
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 2, rng))]})
		add_child(m)
		m._on_press("oper")
		await _tunggu(1.6)
		m._antre.clear()
		m.ball.holder = null
		var aku = m.human if m.human != null else m.role_of(0, 4)
		var lawan = m.role_of(1, 4)
		match n:
			"bidik":
				aku.taruh(Vector3(10.5, 0, -2.5), Vector3(1, 0, 0.2))
				m.ball.place(Vector3(11.0, 0, -2.5))
				m._give(aku)
				m.hud.joy = Vector2(0.75, 0.66)
				m._update_camera(100.0)
				m._intip = 4.6
				m._on_press("tendang")
				await _tunggu(0.55)
			"rebut", "rawan":
				lawan.taruh(Vector3(-2, 0, 0), Vector3(-1, 0, 0))
				m.ball.place(Vector3(-2.5, 0, 0))
				m._give(lawan)
				aku.taruh(Vector3(-3.3, 0, 0.1) if n == "rebut" else Vector3(-0.7, 0, 0), Vector3(1, 0, 0) if n == "rebut" else Vector3(-1, 0, 0))
				m.human = aku
				m._update_camera(100.0)
				await _tunggu(0.05)
			"bebas", "penalti", "sepuluh":
				var x: float = {"bebas": 9.0, "penalti": 16.0, "sepuluh": 2.0}[n]
				if n == "sepuluh":
					m.langgar[1] = 3
				aku.taruh(Vector3(x, 0, -2.0), Vector3(1, 0, 0))
				m.ball.place(Vector3(x + 0.5, 0, -2.0))
				m._give(aku)
				m._pelanggaran(lawan, aku)
				await _tunggu(0.5)
				await _foto(n + "-a")
				await _tunggu(4.0)
			"kiper":
				lawan.taruh(Vector3(-16.0, 0, -2.0), Vector3(-1, 0, 0))
				m.ball.place(Vector3(-16.5, 0, -2.0))
				m._give(lawan)
				m.human = aku
				m._pelanggaran(aku, lawan)
				m.hud.joy = Vector2(0.9, 0)
				for i in 600:
					await get_tree().physics_frame
					if m.state == "setpiece" and m.state_t > 0.4:
						break
				await _foto("kiper-a")
				for i in 600:
					await get_tree().physics_frame
					if m.gk_of(0).dive_t > 0.0 and m.gk_of(0).dive_t < 0.2:
						break
			"gocek", "gunting", "tarik":
				for o in m.players:
					if o != aku and o.role != 0:
						o.taruh(Vector3(-14.0 + o.role, 0, 8.0 if o.team == 0 else -8.0))
				lawan = m.role_of(1, 1)
				lawan.taruh(Vector3(3.4, 0, 0), Vector3(-1, 0, 0))
				lawan.tackle_cool = 9.0
				aku.taruh(Vector3(-2, 0, 0), Vector3(1, 0, 0))
				m.ball.place(Vector3(-1.5, 0, 0))
				m._give(aku)
				m.hud.joy = Vector2(1, 0)
				m._update_camera(100.0)
				for i in 90:
					await get_tree().physics_frame
					if aku.global_position.distance_to(lawan.global_position) < 2.1:
						break
				m.hud.joy = {"gocek": Vector2(0.2, 1), "gunting": Vector2.ZERO, "tarik": Vector2(-1, 0)}[n]
				m._on_press("gocek")
				for i in 5:
					await _tunggu(0.1)
					if i == 1:
						m.hud.joy = Vector2(1, 0) if n != "tarik" else Vector2(-1, 0)
					await _foto("%s-%d" % [n, i])
			"gol":
				m._last_kicker = aku
				m._last_kind = "tembak"
				m._jarak_tembak = 12.5
				m._tembak_t = m._t
				aku.taruh(Vector3(12, 0, 2), Vector3(1, 0, 0))
				m.ball.place(Vector3(20.5, 0, 0.5))
				m.ball.last_touch = aku
				m._goal(0)
				await _tunggu(2.2)
		await _foto(n)
		print("MOMEN ", n, " keadaan ", m.state)
		m.queue_free()
		await _tunggu(0.1)
	get_tree().quit()
