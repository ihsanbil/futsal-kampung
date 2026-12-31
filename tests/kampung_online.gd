extends Node
## Uji kampung online: dua proses permainan lewat server lokal. PERAN=0|1, CATAT=folder dari tools/uji/kampung.sh.
## Saling terlihat, gerak mulus, sepeda, bola, gaya, sapaan, lalu yang satu mengajak tanding dan keduanya masuk ruang yang sama.
const App = preload("res://scripts/main.gd")
var _app = null
var j = null
var aku := int(OS.get_environment("PERAN"))
var folder := OS.get_environment("CATAT")
var _salah := 0

func _cek(ok: bool, teks: String) -> void:
	print("KAMPUNG %d: %s %s" % [aku, "ok" if ok else "GAGAL", teks])
	_salah += int(not ok)

func _sampai(f: Callable, teks: String, detik := 20.0) -> void:
	var batas := Time.get_ticks_msec() + int(detik * 1000.0)
	while not f.call() and Time.get_ticks_msec() < batas:
		await get_tree().process_frame
	_cek(f.call(), teks)

func _tunggu(detik: float) -> void:
	await get_tree().create_timer(detik).timeout

func _dia():
	return j.online.orang.values()[0] if not j.online.orang.is_empty() else null

## Dua proses melangkah bersama lewat berkas penanda.
func _tahap(n: String) -> void:
	FileAccess.open("%s/%s_%d" % [folder, n, aku], FileAccess.WRITE).store_string("1")
	await _sampai(func() -> bool: return FileAccess.file_exists("%s/%s_%d" % [folder, n, 1 - aku]), "tahap " + n, 40.0)

func _ready() -> void:
	seed(5 + aku)
	get_viewport().disable_3d = true
	Settings.kampung_online = true      # tes sebelumnya berakhir dengan mematikannya
	Data.awal_selesai = true
	Data.jelajah = {"cerita": 5, "preman": 9}
	_app = App.new()
	add_child(_app)
	await _tunggu(0.5)
	Online.server = OS.get_environment("FUTSAL_SERVER")
	Online.username = "regu%d" % aku
	Online._token = FileAccess.get_file_as_string("%s/token%d" % [folder, aku]).strip_edges()
	_app.mode = "online"
	_app.buka_jelajah()
	j = _app._match
	j.hud.set_process(false)
	j.me.taruh(Vector3(-50.0 + 3.0 * aku, 0, 7.0), Vector3(1, 0, 0))
	await _sampai(func() -> bool: return _dia() != null and j.online.tersambung, "bertemu pemain lain", 40.0)
	if _dia() == null:
		get_tree().quit(1)
		return
	_cek(_dia().nama == "regu%d" % (1 - aku), "namanya " + _dia().nama)
	_cek(_dia().kit["Jersey"].to_html(false) == j.me.kit["Jersey"].to_html(false), "bajunya sampai")
	_cek(j.hud.peta.tanda().any(func(t: Dictionary) -> bool: return t["nama"] == _dia().nama), "ada di radar")
	await _tahap("temu")
	# yang 1 berlari, yang 0 mengamati
	if aku == 1:
		j.hud.joy = Vector2(0, -1)
		j.hud._down["lari"] = true
		j.arahkan_kamera(Vector3(-1, 0, 0))
		await _tunggu(3.0)
		j.hud.joy = Vector2.ZERO
		j.hud._down["lari"] = false
	else:
		var p = _dia()
		var lalu: Vector3 = p.global_position
		var jauh := 0.0
		var sentak := 0.0
		var laju_lalu := 0.0
		var puncak := 0.0
		var mulai := Time.get_ticks_msec()
		while Time.get_ticks_msec() - mulai < 3600:
			await get_tree().physics_frame
			var v: float = p.global_position.distance_to(lalu) * Engine.physics_ticks_per_second
			lalu = p.global_position
			jauh += v / Engine.physics_ticks_per_second
			sentak = maxf(sentak, absf(v - laju_lalu))
			laju_lalu = v
			puncak = maxf(puncak, v)
		_cek(jauh > 9.0 and puncak < 8.5, "larinya terlihat: %.1f m, paling cepat %.1f m/detik" % [jauh, puncak])
		_cek(sentak < 1.6, "tidak tersentak: loncatan laju terbesar %.2f m/detik" % sentak)
	await _tahap("lari")
	await _tunggu(0.6)
	FileAccess.open("%s/di_%d" % [folder, aku], FileAccess.WRITE).store_string(var_to_str(j.me.global_position))
	await _tahap("diam")
	var asli: Vector3 = str_to_var(FileAccess.get_file_as_string("%s/di_%d" % [folder, 1 - aku]))
	_cek(_dia().global_position.distance_to(asli) < 0.15, "letaknya sama di dua layar (beda %.2f m)" % _dia().global_position.distance_to(asli))
	# sepeda dan bola
	if aku == 1:
		j.keluarkan_bola(true)
		j.ball.place(j.me.global_position + j.me.facing * 0.4)
		await _sampai(func() -> bool: return j.ball.holder == j.me, "memegang bola", 6.0)
	else:
		await _sampai(func() -> bool: return _dia()._bola != null, "bolanya terlihat di kakinya", 8.0)
	await _tahap("bola")
	if aku == 1:
		j.simpan_bola()
		var b = j.ramai.pinjam(j.me.global_position + Vector3(0, 0, 0.8), Vector3(1, 0, 0))
		j.naiki(b)
	await _sampai(func() -> bool: return (j.me.naik != null) if aku == 1 else _dia().naik != null, "naik sepeda, terlihat di layar lain", 8.0)
	await _tahap("sepeda")
	if aku == 1:
		j.turun()
	await _sampai(func() -> bool: return _dia().naik == null and j.me.naik == null, "turun lagi", 8.0)
	await _tahap("turun")
	# motor sendiri: jenis dan catnya sama di layar lain
	if aku == 1:
		Data.jelajah["garasi"] = [["skuter", 3]]
		j.naiki(j.ramai.bawa("skuter", j.me.global_position + Vector3(0, 0, 0.8), 0.0))
	else:
		await _sampai(func() -> bool: return _dia()._roda != null and _dia()._roda.get_meta("id") == "skuter" and _dia()._roda.get_meta("cat") == 3, "motornya skuter dengan cat yang sama", 8.0)
	await _tahap("motor")
	if aku == 1:
		j.turun()
	await _sampai(func() -> bool: return _dia().naik == null and j.me.naik == null, "turun dari motor", 8.0)
	await _tahap("turun2")
	# sapaan dan gaya
	if aku == 1:
		j.me.taruh(_dia().global_position + Vector3(1.4, 0, 0), Vector3(-1, 0, 0))
		await _tunggu(0.4)
		_cek(j.sasaran() == _dia() and j.hud.rupa_tombol("bicara")[1] == "SAPA", "tombolnya jadi SAPA")
		j.bicara_dengan(_dia())
		_cek(j.pilihan.size() == 4, "empat pilihan")
		j.pilih("ol_sapa")
		j.pilih("ol_ucap1")
		_cek(j.ngobrol == null, "selesai menyapa")
	else:
		await _sampai(func() -> bool: return _dia().bicara == "Main yuk!", "sapaannya terdengar", 8.0)
	await _tahap("sapa")
	# ditolak dulu, lalu diterima
	for ke in 2:
		if aku == 1:
			j.bicara_dengan(_dia())
			j.pilih("ol_tanding")
			if ke == 0:
				await _sampai(func() -> bool: return j.online._ruang.has("kode"), "ajakan terkirim", 8.0)
				await _sampai(func() -> bool: return j.online._ruang.is_empty(), "jawaban nanti dulu sampai", 10.0)
				_cek(_app._match == j, "tetap di kampung")
		else:
			await _sampai(func() -> bool: return j.ngobrol == _dia() and j.online.menawar(), "ajakan %d muncul" % ke, 12.0)
			j.pilih("tutup" if ke == 0 else "ol_terima")
		if ke == 0:
			await _tahap("tolak")
			await _tunggu(5.2)      # jeda antar ajakan di server
	await _sampai(func() -> bool: return _app._match == null or not is_instance_valid(j) or j.is_queued_for_deletion(), "pindah ke ruang tanding", 12.0)
	await _sampai(func() -> bool: return Mabar.ada_teman() and _app._last_screen == "mabar", "bertemu di ruang yang sama", 20.0)
	_cek(_app._dari_kampung, "sesudahnya pulang ke kampung")
	await _tahap("ruang")
	if aku == 0:      # laganya usai: pulang ke kampung, ruangnya ditutup
		_app._last_cfg = {"jaringan": "tamu"}
		_app._on_keluar("beranda")
		await get_tree().process_frame
		_cek(_app._match != null and _app._match.get_script() == preload("res://scripts/jelajah.gd") and Mabar.peran == "" and not _app._dari_kampung, "kembali ke kampung sesudah laga")
		await _sampai(func() -> bool: return _app._match.online.tersambung, "tersambung lagi ke kampung", 12.0)
		_app._match.online.set_nyala(false)
		_cek(not _app._match.online.tersambung, "bisa dimatikan")
		Settings.kampung_online = true
	print("SELESAI salah=%d" % _salah)
	get_tree().quit(int(_salah > 0))
