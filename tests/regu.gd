extends Node
## Uji 2 lawan 2 online: empat proses permainan lewat server-online lokal. PERAN=0..3 (0 tuan rumah) CATAT=folder dari tools/uji/regu.sh.
## Semua duduk, siap, laga jalan dengan empat stik; satu orang keluar di tengah laga, lalu yang lain kembali ke ruang yang sama.
const App = preload("res://scripts/main.gd")
var _app = null
var aku := int(OS.get_environment("PERAN"))
var folder := OS.get_environment("CATAT")
var _t := 0.0
var _tahap := 0
var _tekan := 0
var _jarak := 0.0
var _lalu := Vector3.INF
var _pegang := {}
var _tenaga := 0
var _salah := 0
var _bentrok := 0
var _sampel := 0
var _beri := 0

func _cek(ok: bool, teks: String) -> void:
	print("REGU %d: %s %s" % [aku, "ok" if ok else "GAGAL", teks])
	_salah += int(not ok)

func _sampai(f: Callable, teks: String, detik := 20.0) -> void:
	var mulai := _t
	while not f.call() and _t - mulai < detik:
		await get_tree().process_frame
	_cek(f.call(), teks)

func _ready() -> void:
	seed(5 + aku)
	get_viewport().disable_3d = true
	Settings.half_minutes = 1
	Data.awal_selesai = true
	_app = App.new()
	add_child(_app)
	await get_tree().create_timer(0.5).timeout
	Online.server = OS.get_environment("FUTSAL_SERVER")
	Online.username = "regu%d" % aku
	Online._token = FileAccess.get_file_as_string("%s/token%d" % [folder, aku]).strip_edges()
	_app.mode = "online"
	_app._mabar["tab"] = 1
	_app._mabar["lapangan"] = 2
	_app.show_screen("mabar")
	await get_tree().process_frame
	var layar = _app._screen.get_children().filter(func(c: Node) -> bool: return c.has_method("_buat_regu"))[0]
	if aku == 0:
		await layar._buat_regu()
		var f := FileAccess.open(folder + "/kode", FileAccess.WRITE)
		f.store_string(_app._mabar["kode"])
		f.close()
	else:
		await _sampai(func() -> bool: return FileAccess.file_exists(folder + "/kode"), "kode dibagikan")
		await get_tree().create_timer(0.4 * aku).timeout      # urut masuk: lawan, kawan, lawan
		await layar._gabung_online(FileAccess.get_file_as_string(folder + "/kode"))      # kolom kode yang sama dengan 1 lawan 1
	_cek(_app._mabar["langkah"] == "regu", "masuk ruang")
	await _sampai(func() -> bool: return Mabar.kursi.all(func(k) -> bool: return k != null and k["ada"]) and Mabar.ada_teman(), "empat kursi terisi")
	_cek(Mabar.kursiku == [0, 2, 1, 3][aku], "duduk di kursi %d" % Mabar.kursiku)
	if aku == 0:
		await _sampai(func() -> bool: return Mabar._tim_orang.size() == 3, "tiga tim sampai di tuan rumah")
	await get_tree().create_timer(0.3 + 0.2 * aku).timeout
	Mabar.siap_regu(true)
	await _sampai(func() -> bool: return _app._match != null and _app._match.hud != null, "laga dimulai bersama", 30.0)
	_tahap = 1

func _process(dt: float) -> void:
	_t += dt
	if (_t > 75.0 or _tahap == 0 and (_t > 45.0 or _salah > 0)) and _tahap < 9:
		_cek(false, "berhenti di tahap %d" % _tahap)
		_tahap = 9
		_tutup()

func _physics_process(_dt: float) -> void:
	var m = _app._match if _app != null else null
	if _tahap != 1 or m == null or m.hud == null:
		return
	if m.human != null and m.state != "end":
		var tuju: Vector3 = (m.ball.global_position - m.human.global_position if m.ball.holder != m.human else Vector3(m.attack_sign(m.timku) * 5.0, 0, -m.human.global_position.z)).normalized()
		var maju: Vector3 = -m.cam.global_transform.basis.z
		maju = Vector3(maju.x, 0, maju.z).normalized()
		m.hud.joy = Vector2(tuju.dot(Vector3(-maju.z, 0, maju.x)), -tuju.dot(maju))
		_tekan += 1
		# memegang bola: tahan tendang; selain itu tombol bergantian
		if _tekan % 40 == 10 or _tekan % 40 == 20 and m.ball.holder == m.human:
			m.hud._press("tendang" if m.ball.holder == m.human else ["oper", "terobos", "gocek"][(_tekan / 40) % 3], 7)
		elif _tekan % 40 == 39:
			m.hud._release_idx(7)
		_pegang[m.semua.find(m.human)] = true
		if m.state == "play":
			if _lalu != Vector3.INF:
				_jarak += minf(0.5, _lalu.distance_to(m.human.global_position))
			_lalu = m.human.global_position
		_tenaga += int(m.charge > 0.05)
	# tiap teman bergantian diberi bola di depan kakinya, supaya tembakannya sempat diisi
	if aku == 0 and m.state == "play" and m._t > 3.0 + 3.0 * _beri and _beri < 6:
		var p = m.pengendali()[1 + _beri % 3]
		_beri += 1
		if p != null:
			m._give(p)
	var orang: Array = m.pengendali()
	var isi := orang.filter(func(p) -> bool: return p != null)
	_sampel += 1
	for i in isi.size():
		for j in i:
			_bentrok += int(isi[i] == isi[j])
	for i in 4:
		if orang[i] != null and m.kursi[i] >= 0 and orang[i].team != m.kursi[i]:
			_bentrok += 1
	var w: float = m._t if aku == 0 else m._tamu.waktu
	if aku == 3 and w > 14.0:      # orang keempat keluar di tengah laga
		_tahap = 9
		_hasil(m)
		m._quit()
		_cek(_app._match == null and Mabar.peran == "", "keluar dari laga")
		_tutup()
		return
	if aku == 0 and w > 24.0 and m.state in ["play", "setpiece", "ambil"]:
		_cek(m.rekan.size() == 2 and int(m.kursi[3]) == -1, "kursi yang ditinggal dipegang komputer")
		m.half = 2
		m.clock = 0.4
		m.state = "play"
		_tahap = 2
		_akhir()
	elif aku in [1, 2] and w > 23.0:
		_tahap = 2
		_akhir()

func _hasil(m) -> void:
	_cek(m.timku == [0, 1, 0, 1][aku], "tim %d" % m.timku)
	_cek(_jarak > 12.0, "berlari %.0f m" % _jarak)
	_cek(_tenaga > 10, "tenaga tembakan tampil (%d)" % _tenaga)
	_cek(_pegang.size() >= 2, "memegang %d pemain bergantian" % _pegang.size())
	_cek(_bentrok <= _sampel / 200, "satu badan satu orang (%d bentrok dari %d)" % [_bentrok, _sampel])

func _akhir() -> void:
	var m = _app._match
	_hasil(m)
	await _sampai(func() -> bool: return m.state == "end" and m.papan != null and m.papan.jenis == "hasil", "papan hasil", 30.0)
	await get_tree().create_timer(1.0 if aku != 0 else 2.5).timeout
	if is_instance_valid(m):
		m._lanjut()
	await _sampai(func() -> bool: return _app._match == null and _app._last_screen == "mabar" and Mabar.peran != "" and not Mabar.regu_mulai, "kembali ke ruang yang sama")
	_cek(Mabar.kursi[0] != null and Mabar.kursi[1] != null and Mabar.kursi[2] != null and Mabar.kursi[3] == null, "teman masih di ruang")
	_cek(not Mabar.kursi[0]["siap"], "tanda siap mulai dari awal")
	await get_tree().create_timer(2.0).timeout
	_tahap = 9
	_tutup()

func _tutup() -> void:
	print("REGU %d: SELESAI salah=%d" % [aku, _salah])
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(int(_salah > 0))
