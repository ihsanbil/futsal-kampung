extends Node
## Uji main bareng: dua proses permainan di satu mesin. PERAN=tuan|tamu JENIS=0 (lawan)|1 (satu tim) CATAT=folder
## Tuan membuat ruang, tamu mencarinya lewat jaringan, keduanya bermain, lalu catatan posisi dibandingkan tests/mabar.py.
const App = preload("res://scripts/main.gd")
var _app = null
var _tuan := OS.get_environment("PERAN") == "tuan"
var _catat := {}
var _aksi := {}
var _tekan := 0
var _ganti := 0
var _mulai := 0
var _lalu = null
var _tahap := 0
var _t := 0.0
var _ambil := false
var _gol := false
var _ulang := false
var _ulangan := 0

func _ready() -> void:
	seed(5 if _tuan else 9)
	get_viewport().disable_3d = OS.get_environment("FOTO") != ""      # render perangkat lunak terlalu lambat untuk seluruh laga
	Settings.half_minutes = 1
	_app = App.new()
	add_child(_app)
	await get_tree().create_timer(0.5).timeout
	_app.show_screen("mabar")
	if _tuan:
		assert(Mabar.buat())
		_app._mabar["langkah"] = "tuan"
		_app._mabar["jenis"] = int(OS.get_environment("JENIS"))
		_app._mabar["lapangan"] = 2
		_app.show_screen("mabar")
		while not Mabar.ada_teman():
			await get_tree().process_frame
		print("MABAR tuan: %s masuk" % Mabar.teman_tim["nama"])
		_app._mulai_mabar()
	else:
		Mabar.cari()
		_app._mabar["langkah"] = "cari"
		while Mabar.ruang.is_empty():
			await get_tree().process_frame
		print("MABAR tamu: ruang ditemukan ", Mabar.ruang.size() > 0)
		_app._gabung_mabar(Mabar.ruang.keys()[0])

func _process(dt: float) -> void:
	_t += dt
	if _t > 85.0:
		print("GAGAL: MABAR tidak selesai, tahap ", _tahap)
		get_tree().quit(1)

func _physics_process(_dt: float) -> void:
	var m = _app._match if _app != null else null
	if m == null or not is_instance_valid(m) or m.hud == null:
		if _tahap == 3 and not _tuan or _tahap == 4:
			_selesai()
		return
	if m != _lalu:
		_lalu = m
		_mulai += 1
		print("MABAR %s: laga %d dimulai, tim %d, aku %s" % [m.jar, _mulai, m.timku, m.human])
	var w: float = m._t if _tuan else m._tamu.waktu
	if _mulai == 1 and w > 0.0 and m.state != "ulang":
		var d := []
		for p in m.players:
			d.append([snappedf(p.global_position.x, 0.001), snappedf(p.global_position.z, 0.001)])
		_catat["%.3f" % w] = {"p": d, "b": [m.ball.global_position.x, m.ball.global_position.z], "s": m.state, "skor": m.score, "aku": m.players.find(m.orang2 if _tuan else m.human)}
	if OS.get_environment("FOTO") != "" and _mulai == 1 and w > 9.0 and not m.has_meta("foto"):
		m.set_meta("foto", true)
		_foto()
	# dua pemain yang asal bergerak dan menekan tombol
	if m.human != null and m.state != "end":
		var tuju: Vector3 = m.ball.global_position - m.human.global_position if m.ball.holder != m.human else Vector3(m.attack_sign(m.timku) * 5.0, 0, -m.human.global_position.z)
		var maju: Vector3 = -m.cam.global_transform.basis.z
		maju.y = 0
		maju = maju.normalized()
		var kanan := Vector3(-maju.z, 0, maju.x)
		tuju = tuju.normalized()
		m.hud.joy = Vector2(tuju.dot(kanan), -tuju.dot(maju))
		_tekan += 1
		var tombol: String = ["tendang", "oper", "tendang", "terobos", "gocek", "tendang"][(_tekan / 50) % 6]
		if _tekan % 50 == 10:
			m.hud._press(tombol, 7)
		elif _tekan % 50 == 35:
			m.hud._release_idx(7)
	# satu gol dipastikan terjadi, supaya tayangan ulang di kedua HP ikut diuji
	if _tuan and _mulai == 1 and not _gol and m._t > 7.0 and m.state == "play":
		_gol = true
		m._antre.clear()
		m.gk_of(1).taruh(Vector3(17.0, 0, -5.0), Vector3(-1, 0, 0))      # kiper disingkirkan supaya pasti gol
		m.ball.place(Vector3(18.5, 0, 0.8))
		m.ball.kick(Vector3(14, 1.5, 0), m.role_of(0, 4))
	if m.ulangan != null and m.ulangan.aktif != _ulang:
		_ulang = m.ulangan.aktif
		_ulangan += 1
		print("MABAR %s: ulangan %s pada %.1f" % [m.jar, "mulai" if _ulang else "selesai", w])
	if _tuan and _tahap == 0 and m._t > 26.0 and m.state in ["play", "setpiece", "ambil"]:
		_tahap = 1
		m.half = 2
		m.clock = 0.4
		m.state = "play"
	if m.state == "end" and _tahap < 2 and _mulai == 1:
		if m.papan != null and m.papan.jenis == "hasil":
			_tahap = 2
			print("MABAR %s: komentar %s" % [m.jar, ", ".join(m.komentar.riwayat) if not m.komentar.riwayat.is_empty() else "GAGAL kosong"])
			print("MABAR %s: selesai %s, terbaik %s" % [m.jar, m.score, str(m.nilai_akhir[1]) if m.nilai_akhir.size() == 2 else "GAGAL kosong"])
			if _tuan:
				await get_tree().create_timer(1.5).timeout
				_app._on_keluar("ulang")
	if _mulai == 2 and _tahap == 2 and m._t > 3.0:
		_tahap = 3 if not _tuan else 4
		if _tuan:
			m._quit()
	if _tuan and _tahap == 4:
		_selesai()

func _selesai() -> void:
	if _ambil:
		return
	_ambil = true
	var f := FileAccess.open(OS.get_environment("CATAT") + "/" + OS.get_environment("PERAN") + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(_catat))
	f.close()
	if _ulangan == 0:
		print("GAGAL: tidak ada tayangan ulang di ", OS.get_environment("PERAN"))
	print("MABAR %s: SELESAI, layar %s" % [OS.get_environment("PERAN"), _app._last_screen])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

## FOTO=berkas.png: potret layar di tengah laga (perlu layar, jangan --headless).
func _foto() -> void:
	get_viewport().disable_3d = false
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("FOTO"))
	get_viewport().disable_3d = true
	print("MABAR: foto tersimpan")
