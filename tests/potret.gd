extends Node
## Foto diam satu laga dari beberapa kamera, untuk menilai tampilan.
## KELUAR=folder LAPANGAN=gang KAM=main,dekat,tribun,rumah,akhir BABAK=5 (papan tantangan) godot --path . res://tests/potret.tscn
const Match = preload("res://scripts/match.gd")
func _ready() -> void:
	seed(7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var v := OS.get_environment("LAPANGAN")
	var cfg := {"mode": "laga", "auto": true, "lapangan": v if v != "" else "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]}
	if OS.get_environment("MARKAS") != "":      # lantai,tribun,lampu,papan
		var n := OS.get_environment("MARKAS").split(",")
		cfg["markas"] = {"lantai": int(n[0]), "tribun": int(n[1]), "lampu": int(n[2]), "papan": int(n[3]), "nama": "Garuda Gang 27", "warna": "c8102e", "isi": 0.8,
			"spanduk": [["Es Teh Bu Ratna", "f3e6c8", "8a3b12"], ["Warung Mak Yati", "1f6b4a", "fff3c4"], ["Bengkel Jaya", "1d2a4d", "ffb52e"], ["Toko Bintang", "b3202b", "ffffff"], ["Melati Motor", "f2f4f6", "17365f"]].slice(0, 2 + int(n[1]))}
	if OS.get_environment("BABAK") != "":
		cfg["babak"] = int(OS.get_environment("BABAK"))
		cfg["hasil_cb"] = func(_r: Dictionary) -> Dictionary:
			return {"judul": "Lulus!", "baris": ["Jagoan RT   3 - 0"], "koin": 180, "bintang": [["Menangkan laga", true], ["Menang selisih 2 gol", true], ["Tidak kebobolan", false]],
				"xp": {"dapat": 214, "level0": 2, "level1": 3, "isi0": 0.6, "isi1": 0.4, "koin": 70, "terbuka": ["Jurus terbuka: Didukung warga"]}}
	var m = Match.new(cfg)
	add_child(m)
	m.rng.seed = 11
	for i in 130:
		await get_tree().physics_frame
		if i == 0:
			get_viewport().disable_3d = true
		if i == 126:
			get_viewport().disable_3d = false
	for k in OS.get_environment("KAM").split(","):
		m.set_process(k in ["main", "akhir", "tenaga"])
		m.hud.visible = k in ["main", "akhir", "tenaga"]
		var c: Vector3 = m.ball.global_position
		match k:
			"akhir":
				m.stats["gol"] = 3
				m._finish()
				get_viewport().disable_3d = true
				await get_tree().create_timer(3.4).timeout
			"kam0", "kam1", "kam2", "kam3", "tenaga":      # jenis kamera laga; tenaga: bilah tembakan dan papan pemain
				if k == "tenaga":
					m.human = m.role_of(0, 4)
					m.charge = 0.84
				else:
					Settings.kamera = int(k.right(1))
				for i in 60:
					m._update_camera(0.2)
			"dekat":
				var p = m.role_of(0, 4)
				m.cam.fov = 32
				m.cam.global_position = p.global_position + p.facing * 3.2 + Vector3(0.9, 1.5, 0.6)
				m.cam.look_at(p.global_position + Vector3(0, 1.0, 0))
			"tribun":
				m.cam.fov = 38
				m.cam.global_position = Vector3(4, 1.9, -4)
				m.cam.look_at(Vector3(7, 1.4, -14))
			"rumah":
				m.cam.fov = 55
				m.cam.global_position = Vector3(-8, 3.0, 6)
				m.cam.look_at(Vector3(-2, 2.6, -14))
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("KELUAR") + "/" + OS.get_environment("NAMA") + k + ".png")
	get_tree().quit()
