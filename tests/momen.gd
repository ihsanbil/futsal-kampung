extends Node
## Foto momen laga yang jarang muncul: MOMEN=bidik,rebut,rawan,bebas,penalti,sepuluh,gol  FOTO_DIR=/folder
const Match = preload("res://scripts/match.gd")
var m

## Selama menunggu dunia 3D tidak digambar, supaya cepat di komputer tanpa kartu grafis.
func _tunggu(d: float) -> void:
	get_viewport().disable_3d = d > 0.06
	for i in int(d * 60.0):
		if i == int(d * 60.0) - 2:
			get_viewport().disable_3d = false
		await get_tree().physics_frame
	get_viewport().disable_3d = false

func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/momen-%s.png" % [OS.get_environment("FOTO_DIR"), n])

func _ready() -> void:
	seed(5)
	if OS.get_environment("KUALITAS") != "":
		Settings.quality = int(OS.get_environment("KUALITAS"))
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
			"stik", "stik-ps", "jeda":
				aku.taruh(Vector3(2.0, 0, 1.0), Vector3(1, 0, 0))
				m.ball.place(Vector3(2.5, 0, 1.0))
				m._give(aku)
				m.human = aku
				Pad._nyala(0)
				Pad.ps = n == "stik-ps"
				if n == "jeda":
					m.toggle_pause()
				m._update_camera(100.0)
				get_viewport().disable_3d = true
				for i in 45:
					await get_tree().process_frame
				get_viewport().disable_3d = false
				await get_tree().process_frame
			"turun", "hasil", "nilai", "berdua":
				# angka contoh supaya papannya terisi
				m.kuasa = [82.0, 61.0]
				for it in [["tembak", 8, 6], ["ke_gawang", 5, 3], ["oper", 34, 27], ["oper_sampai", 29, 21], ["kecele", 6, 4], ["rebut_bersih", 7, 5], ["tepis", 2, 3], ["sudut", 3, 1], ["langgar", 1, 2]]:
					m.catatan[it[0]] = [it[1], it[2]]
				m.daftar_gol = [[0, "Asep", 4], [0, "Asep", 18], [1, "Yudi", 9]]
				m.score = [2, 1]
				m.segar[0] = [0.95, 0.76, 0.38, 0.72, 0.78, 1.0, 1.0, 1.0, 1.0, 1.0]
				for i in 2:
					m.rapor.catat(m.role_of(0, 4), "gol")
				m.rapor.catat(m.role_of(0, 2), "umpan_gol")
				if n == "turun":
					m.state = "half"
					m._buka_papan("turun")
				else:
					m.half = 2
					m.cfg["hasil_cb"] = func(_r: Dictionary) -> Dictionary: return {"judul": "Menang!", "baris": ["KMR 2 - 1 PLS"], "koin": 120, "runtun": 3,
						"xp": {"level0": 11, "level1": 12, "isi0": 0.62, "isi1": 0.2, "dapat": 185, "koin": 50, "terbuka": ["Jurus Palu"]}}
					m._finish()
					if n == "nilai":
						m.papan.tab_hasil = 1
						m.papan._susun()
				get_viewport().disable_3d = true
				var mulai := Time.get_ticks_msec()
				while Time.get_ticks_msec() - mulai < 2600:
					await get_tree().process_frame
				get_viewport().disable_3d = false
				await get_tree().process_frame
			"rebut", "rawan":
				lawan.taruh(Vector3(-2, 0, 0), Vector3(-1, 0, 0))
				m.ball.place(Vector3(-2.5, 0, 0))
				m._give(lawan)
				aku.taruh(Vector3(-3.3, 0, 0.1) if n == "rebut" else Vector3(-0.7, 0, 0), Vector3(1, 0, 0) if n == "rebut" else Vector3(-1, 0, 0))
				m.human = aku
				m._update_camera(100.0)
				await _tunggu(0.05)
			"kuning", "kedua", "merah":
				# lawan melanggar pembawa bola kita; wasit masuk dan mengangkat kartu
				aku.taruh(Vector3(9.0, 0, float(OS.get_environment("Z"))), Vector3(1, 0, 0))
				m.ball.place(aku.global_position + Vector3(0.5, 0, 0))
				m._give(aku)
				lawan.taruh(aku.global_position + Vector3(-1.0, 0, 0.2), Vector3(1, 0, 0))
				m._pelanggaran(lawan, aku)
				m.kartu.kini["jenis"] = n
				m.kartu.kini["alasan"] = {"kuning": "Menyapu dari belakang", "kedua": "Kartu kuning kedua", "merah": "Menggagalkan peluang gol"}[n]
				# pose dihitung terus, gambarnya baru dibuat saat dipotret
				get_viewport().disable_3d = true
				await _tunggu(m.kartu.SOROT + 0.1)
				for u in ([0.55, 1.3] if n != "kedua" else [1.6, 1.9]):
					await _tunggu(u)
					get_viewport().disable_3d = false
					await _foto("%s-%.1f" % [n, u])
					get_viewport().disable_3d = true
				get_viewport().disable_3d = false
			"bebas", "penalti", "sepuluh":
				var x: float = {"bebas": 9.0, "penalti": 16.0, "sepuluh": 2.0}[n]
				if n == "sepuluh":
					m.langgar[1] = m.BATAS_LANGGAR
				aku.taruh(Vector3(x, 0, -2.0), Vector3(1, 0, 0))
				m.ball.place(Vector3(x + 0.5, 0, -2.0))
				m._give(aku)
				m._pelanggaran(lawan, aku)
				await _tunggu(0.5)
				await _foto(n + "-a")
				if n == "bebas":
					await _tunggu(1.6)
					await _foto(n + "-b")
				else:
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
			"juggling", "salto", "pelangi", "putar", "elastico", "cungkil", "rayakan":
				for o in m.players:
					if o != aku and o.role != 0:
						o.taruh(Vector3(-14.0 + o.role, 0, 8.0 if o.team == 0 else -8.0))
				aku.taruh(Vector3(8, 0, 0), Vector3(1, 0, 0))
				m.ball.place(Vector3(8.45, 0, 0))
				m._give(aku)
				m.hud.joy = Vector2.ZERO
				var jeda := 0.13
				if n in ["juggling", "salto", "cungkil"]:
					m._on_press("gocek_tahan")
					jeda = 0.29
					await _tunggu(1.75 if n != "juggling" else 0.3)
					if n == "salto":
						m._on_press("tendang")
						await _tunggu(0.4)
						m._on_release("tendang", 0.4)
						jeda = 0.15
					elif n == "cungkil":
						m.hud.joy = Vector2(1, 0)
						m._on_release("gocek_tahan", 1.0)
						jeda = 0.15
				elif n == "rayakan":
					aku.aksi("salto_gol")
					jeda = 0.17
				else:
					aku.velocity = Vector3(4, 0, 0)
					m.hud.joy = Vector2(1, 0)
					m.gocek(aku, Vector3(0, 0, 1), n)
				var deret := []
				var kam := Camera3D.new()
				m.add_child(kam)
				kam.fov = 30.0
				kam.make_current()
				for i in 10:
					kam.global_position = aku.global_position + Vector3(1.6, 1.9, 7.0)
					kam.look_at(aku.global_position + Vector3(0, 1.15, 0))
					kam.reset_physics_interpolation()
					await RenderingServer.frame_post_draw
					var g := get_viewport().get_texture().get_image()
					deret.append(g.get_region(Rect2i((g.get_width() - g.get_height() * 8 / 10) / 2, 0, g.get_height() * 8 / 10, g.get_height())))
					print("  %s %d lintas=%s t=%.2f gocek=%.2f bola=%.2v pemain=%.2v keadaan=%s" % [n, i, aku.lintas, aku.lintas_t, aku.gocek_t, m.ball.global_position - aku.global_position, aku.global_position, m.state])
					await _tunggu(jeda)
				var w: int = deret[0].get_width()
				var lembar := Image.create(w * 5, deret[0].get_height() * 2, false, deret[0].get_format())
				for i in 10:
					lembar.blit_rect(deret[i], Rect2i(Vector2i.ZERO, deret[i].get_size()), Vector2i(w * (i % 5), deret[0].get_height() * (i / 5)))
				lembar.save_png(OS.get_environment("FOTO_DIR") + "/deret-" + n + ".png")
				kam.queue_free()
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
			"gol-lutut", "gol-pukul", "gol-bola", "gol-ejek", "gol-bangga", "gol-lambai", "gol-panggil", "gol-jempol":
				m._last_kicker = aku
				m._last_kind = "tembak"
				aku.taruh(Vector3(14, 0, -3), Vector3(1, 0, 0))
				m.ball.place(Vector3(20.5, 0, 0.5))
				m.ball.last_touch = aku
				m._goal(0)
				m._gaya_rayakan = {"gol-panggil": "ejek", "gol-jempol": "bangga"}.get(n, n.trim_prefix("gol-"))
				get_viewport().disable_3d = true
				for i in 500:
					await get_tree().physics_frame
					if m._rayakan_t > 0.0 and m.state_t - m._rayakan_t > {"gol-pukul": 0.3, "gol-panggil": 1.7, "gol-jempol": 1.75}.get(n, 0.75):
						break
				get_viewport().disable_3d = false
				await _tunggu(0.05)
			"ulangan", "nilai":
				m.rng.seed = 7 if OS.get_environment("SUDUT") == "" else int(OS.get_environment("SUDUT"))
				aku.selebrasi = "lambai"
				lawan.taruh(Vector3(9.0, 0, 3.0), Vector3(-1, 0, 0))
				aku.taruh(Vector3(5.0, 0, -3.0), Vector3(1, 0, 0))
				m.ball.place(Vector3(5.5, 0, -3.0))
				m._give(aku)
				m.hud.joy = Vector2(1, 0.1)
				for x in 3:
					m.rapor.catat(m.players[2], "oper")
				m.rapor.catat(m.players[6], "rebut")
				await _tunggu(1.3)
				for o in m.team_players[1]:
					o.taruh(Vector3(18.6 - o.role * 1.5, 0, 1.9 + o.role * 0.8), Vector3(-1, 0, 0))
					o.stun = 1.5
				aku.taruh(Vector3(11.0, 0, -1.5), Vector3(1, 0, 0))
				m.ball.place(Vector3(11.5, 0, -1.5))
				m._give(aku)
				m.shoot(aku, 0.6, -0.5, true)
				print("  tembak pada ", Time.get_ticks_msec())
				await _tunggu(0.1)
				m.hud.joy = Vector2.ZERO
				get_viewport().disable_3d = true
				for i in 900:
					await get_tree().physics_frame
					if m.state == "ulang" and m.state_t > 0.55 or n == "nilai" and m.state == "goal" and m.state_t > 2.0:
						break
				print("  siap pada ", Time.get_ticks_msec(), " ", m.state, " ", m.state_t)
				if n == "nilai":
					m._finish()
					await _tunggu(1.6)
				else:
					get_viewport().disable_3d = false
					m.ulangan._kamera = int(OS.get_environment("SUDUT")) % 2
					var deret := []
					for i in 8:
						await RenderingServer.frame_post_draw
						deret.append(get_viewport().get_texture().get_image())
						print("  ulangan %d waktu=%.2f tembak=%.2f gol=%.2f laju=%.2f sudut=%d keadaan=%s" % [i, m.ulangan.waktu, m.ulangan._tembak, m.ulangan._gol, m.ulangan._laju, m.ulangan._kamera, m.state])
						get_viewport().disable_3d = true
						for f in 40:
							await get_tree().process_frame
						get_viewport().disable_3d = false
						await get_tree().process_frame
					var g0: Image = deret[0]
					var lb := Image.create(g0.get_width() * 2, g0.get_height() * 4, false, g0.get_format())
					for i in 8:
						lb.blit_rect(deret[i], Rect2i(Vector2i.ZERO, g0.get_size()), Vector2i(g0.get_width() * (i % 2), g0.get_height() * (i / 2)))
					lb.save_png(OS.get_environment("FOTO_DIR") + "/deret-ulangan%s.png" % OS.get_environment("SUDUT"))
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
