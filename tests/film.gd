extends Node
## Rekam laga ke video: godot --write-movie keluar.avi --fixed-fps 60 --path . res://tests/film.tscn
## KAMERA=dekat|kiper|main|ikut (menempel pembawa bola, atau SIAPA=tim/peran), rute (satu pemain lari-rem-balik-geser), giring (rute sambil membawa bola), tendang (mengoper, menembak, melambung sambil lari), POLOS=1 tanpa latar supaya cepat, DETIK=10, MULAI=2, LAPANGAN=gang
const Match = preload("res://scripts/match.gd")
const RUTE := [[0.8, Vector3.ZERO, false, false], [2.4, Vector3(1, 0, 0), true, false], [3.6, Vector3.ZERO, false, false],
	[4.8, Vector3(1, 0, 0), false, false], [6.2, Vector3(-1, 0, 0), true, false], [7.0, Vector3(0, 0, 1), true, false], [7.8, Vector3(1, 0, 0), true, false],
	[9.0, Vector3(1, 0, 0), false, true], [10.2, Vector3(-1, 0, 0), false, true], [11.4, Vector3(0, 0, -1), false, true], [99, Vector3.ZERO, false, false]]
const GIRING := [[1.2, Vector3.ZERO, false, false], [3.4, Vector3(0.42, 0, 0), false, false], [5.0, Vector3(1, 0, 0), false, false], [5.8, Vector3(0, 0, 1), false, false],
	[7.2, Vector3(-0.6, 0, 0), false, false], [8.8, Vector3(-1, 0, 0), true, false], [9.6, Vector3(0, 0, -0.6), false, false], [99, Vector3.ZERO, false, false]]
# kiper: [y awal, y tuju, z tuju, laju, jarak penendang, lemparan sesudah tertangkap (meter, 0: tidak)]
const SARUNG := [[0.11, 0.11, 0.1, 12.0, 9.4, 7.0], [0.3, 1.45, 1.05, 12.5, 9.4, 0.0], [0.11, 0.5, 0.25, 17.0, 4.6, 0.0], [0.3, 1.1, 0.1, 15.0, 9.4, 15.0],
	[0.11, 2.0, 0.1, 11.0, 9.4, 0.0], [0.11, 0.2, 1.1, 14.0, 9.4, 0.0], [0.3, 1.2, -1.2, 14.0, 9.4, 0.0], [0.11, 0.7, -0.75, 13.0, 9.4, 0.0]]
var _bola_ke := -1
var _tendang := false
func _ready() -> void:
	var kam := OS.get_environment("KAMERA")
	var lama := float(OS.get_environment("DETIK"))
	if OS.get_environment("ULTRA") != "":      # seperti di HP: grafis Ultra, tanpa turun sendiri
		Settings.pilih_grafis(3)
		Settings.otomatis = false
	seed(7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var v := OS.get_environment("LAPANGAN")
	var m = Match.new({"mode": "penalti" if kam == "kiper" else "laga", "auto": true, "lapangan": v if v != "" else "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	m.rng.seed = 11
	if kam == "sarung":
		m.auto = false
	if kam == "sarung":
		m.set_physics_process(true)
	m.hud.visible = kam == "main"
	if OS.get_environment("POLOS") != "":
		_polos(m)
	var fokus := Vector3.ZERO
	var t := 0.0
	var mulai := float(OS.get_environment("MULAI"))      # detik awal yang dilewati tanpa digambar
	while t < lama:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		get_viewport().disable_3d = t < mulai
		if kam == "main":
			continue
		m.set_process(false)
		m._process(dt)
		var c: Vector3 = m.ball.global_position
		if kam == "kiper":
			c = Vector3(17.5, 0, 0)
			m.cam.global_position = Vector3(12.0, 1.7, 4.0)
			m.cam.fov = 40
			m.cam.look_at(Vector3(18.8, 0.8, 0))
			continue
		if kam == "sarung":      # kiper menghadapi bola ke berbagai titik: [y awal, y tuju, z tuju, laju]
			var gk = m.team_players[0][0]
			for q in m.players:
				if q != gk:
					q.stun = 1.0
					q.visible = false
					q.global_position = Vector3(5.0 - q.role * 0.5, 0, -9 if q.team == 0 else 9)
			m.state = "play"
			var ke := int(t / 2.6) + int(OS.get_environment("DARI"))
			var kini := fposmod(t, 2.6)
			var u: Array = SARUNG[mini(ke, SARUNG.size() - 1)]
			var pen = m.team_players[1][4]
			var asal := Vector3(-18.4 + float(u[4]), 0, 0)
			if ke != _bola_ke and ke < SARUNG.size():
				_bola_ke = ke
				gk.taruh(Vector3(-18.4, 0, 0), Vector3(1, 0, 0))
				m.ball.in_hands = false
				m.ball.holder = pen
				_tendang = false
			if kini < 0.5:      # penendang mengambil ancang: kiper bersiap
				pen.stun = 0.0
				pen.global_position = asal + Vector3(0.4, 0, 0)
				m.ball.global_position = asal + Vector3(0, u[0], 0)
				m._antre.clear()
				gk.global_position = Vector3(-18.4, 0, 0)
				pen.siap = kini > 0.32
			elif not _tendang:
				_tendang = true
				pen.siap = false
				m.ball.place(asal + Vector3(0, u[0], 0))
				var lama_ := float(u[4]) / float(u[3])
				m.ball.kick(Vector3(-float(u[3]), (float(u[1]) - float(u[0])) / lama_ + 4.9 * lama_, float(u[2]) / lama_) * 1.08, pen)
			elif kini > 1.7 and float(u[5]) > 0.0 and m.ball.holder == gk and not gk.siap:
				var kawan = m.team_players[0][2]
				kawan.global_position = Vector3(-18.4 + float(u[5]), 0, -1.5)
				m.do_pass(gk, Vector3(1, 0, 0), "biasa", kawan)
			m.cam.global_position = Vector3(-14.6, 1.3, 3.4)
			m.cam.fov = 38
			m.cam.look_at(Vector3(-18.0, 0.8, 0))
			continue
		if kam == "tendang":      # sambil lari: mengoper di detik 1, menembak di detik 2.6, melambung di detik 4.2, lalu mengoper dan rabona dari diam
			m.set_physics_process(false)
			var r = m.team_players[0][3]
			if t < 0.1:
				r.taruh(Vector3(-12, 0, 0), Vector3(1, 0, 0))
			for q in m.players:
				q.move_dir = Vector3.ZERO
				if q != r:
					q.visible = false
					q.global_position = Vector3(20, 0, -10)
			r.move_dir = Vector3(0.8, 0, 0) if t < 5.4 else Vector3.ZERO
			for x in [[1.0, "oper"], [2.6, "tembak"], [4.2, "lambung"], [7.0, "oper"], [8.6, "rabona_ki"]]:
				if t >= x[0] and t - dt < x[0]:
					m._ayunkan(r, x[1], Vector3(1, 0, 0), func() -> void:
						m.ball.kick(Vector3(14, 1, 0), r)
						r.kick_cool = 0.5)
			m.state = "play"
			m._proses_ayunan(dt)
			if m.ball.holder != r and r.kick_cool <= 0.0 and fposmod(t, 1.6) > 0.1 and fposmod(t, 1.6) < 0.2:
				m.ball.place(r.global_position + r.facing * 0.45)
				m.ball.holder = r
			c = r.global_position
			fokus = Vector3(c.x, 0, c.z) if t < 0.2 else fokus.lerp(Vector3(c.x, 0, c.z), 1.0 - exp(-dt * 12.0))
			m.cam.global_position = fokus + Vector3(0.3, 1.0, 4.6)
			m.cam.fov = 32
			m.cam.look_at(fokus + Vector3(0.3, 0.85, 0))
			continue
		if kam in ["rute", "giring"]:
			m.set_physics_process(false)
			var r = m.team_players[0][3]
			for q in m.players:
				q.move_dir = Vector3.ZERO
				if q != r:
					q.visible = false
					q.global_position = Vector3(20, 0, -10)
			if t < 0.1:
				r.taruh(Vector3(-6, 0, 0), Vector3(1, 0, 0))
				m.ball.global_position = Vector3(18, 0.11, -9)
			if kam == "giring" and m.ball.holder != r:
				m.ball.place(r.global_position + r.facing * 0.45)
				m.ball.holder = r
			# [sampai detik, arah, lari kencang, hadap titik]
			for x in GIRING if kam == "giring" else RUTE:
				if t < x[0]:
					r.move_dir = x[1]
					r.sprinting = x[2]
					r.hadap = r.global_position + Vector3(0, 0, 5) if x[3] else null
					break
			c = r.global_position
			fokus = fokus.lerp(Vector3(c.x, 0, c.z), 1.0 - exp(-dt * 9.0))
			m.cam.global_position = fokus + Vector3(0, 1.15, 5.2)
			m.cam.fov = 34 if kam == "rute" else 26
			m.cam.look_at(fokus + Vector3(0, 0.9, 0))
			continue
		if kam == "ikut":
			var p = m.ball.holder if m.ball.holder != null else m.ball.last_touch
			if p == null or p.role == 0:
				p = m.team_players[0][3]
			if OS.get_environment("SIAPA") != "":      # SIAPA=1/3: tim 1 peran 3, walau tanpa bola
				var si := OS.get_environment("SIAPA").split("/")
				p = m.role_atau(int(si[0]), int(si[1]))
			c = p.global_position
			fokus = fokus.lerp(Vector3(c.x, 0, c.z), 1.0 - exp(-dt * 7.0))
			m.cam.global_position = fokus + Vector3(0, 1.25, 4.6)
			m.cam.fov = 36
			m.cam.look_at(fokus + Vector3(0, 0.9, 0))
			continue
		fokus = fokus.lerp(Vector3(c.x, 0, c.z), 1.0 - exp(-dt * 4.0))
		m.cam.global_position = fokus + Vector3(0, 2.3, 6.2)
		m.cam.fov = 42
		m.cam.look_at(fokus + Vector3(0, 0.85, 0))
	get_tree().quit()

func _polos(m: Node) -> void:
	Settings.pilih_grafis(0)
	Settings.otomatis = false
	for l in m.find_children("*", "Light3D", true, false):
		(l as Light3D).shadow_enabled = false
	for n in m.find_children("*", "GeometryInstance3D", true, false):
		var q: Node = n
		var orang := false
		while q != null and q != m:
			if q is CharacterBody3D or q is RigidBody3D:
				orang = true
			q = q.get_parent()
		if not orang:
			n.visible = false
	var f := MeshInstance3D.new()
	f.mesh = PlaneMesh.new()
	f.mesh.size = Vector2(60, 40)
	f.mesh.subdivide_width = 0
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial; varying vec3 w; void vertex(){w=VERTEX;} void fragment(){vec2 g=step(vec2(0.97),fract(w.xz)); ALBEDO=mix(vec3(0.10,0.22,0.17),vec3(0.3),max(g.x,g.y)); ROUGHNESS=0.9;}"
	f.material_override = sm
	m.add_child(f)
