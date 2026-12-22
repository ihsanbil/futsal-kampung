extends Node
## Tes tanpa layar di GitHub Actions: semua layar menu, laga karier otomatis, adu penalti,
## tanding cepat, dan ketiga latihan. Kesalahan skrip membuat langkah CI gagal.

const App = preload("res://scripts/main.gd")

var _app = null
var _frames := 0
var _stage := 0
var _forced := false

func _m():
	return _app._match

func _ready() -> void:
	# besar langkah fisika ikut dikalikan time_scale; tick dinaikkan supaya tetap 1/60 detik
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	Settings.half_minutes = 2
	_app = App.new()
	add_child(_app)
	await get_tree().create_timer(0.3).timeout
	for n in ["karier", "cepat", "latihan", "tim", "tim", "tim", "atur", "beranda"]:
		if n == "tim":
			_app._tab_tim = (_app._tab_tim + 1) % 3
		_app.show_screen(n)
		await get_tree().process_frame
		print("TES: layar ", n, " anak ", _app._screen.get_child_count())
	print("TES: koin awal ", Data.koin, " tingkat ", Data.karier["tingkat"], " fase ", Data.karier["fase"])
	if not _tes_data():
		return
	# simpanan putaran lalu bisa berisi karier yang sudah tamat; selalu mulai dari piala baru
	Data.mulai_karier(1)
	_app._main_karier({"auto": true})
	if _m() == null:
		_gagal("laga karier tidak dimulai")
		return
	print("TES: laga karier otomatis dimulai di ", _m().cfg.get("lapangan"))

## Latihan tim dan gaya lawan: aturan yang tidak terlihat dari jalannya laga.
func _tes_data() -> bool:
	var koin: int = Data.koin
	var latih = Data.tim.get("latih", {}).duplicate()
	Data.tim["latih"] = {}
	Data.koin = 100
	if Data.beli_latih("lari"):
		_gagal("latihan terbeli padahal koin kurang")
		return false
	Data.koin = 100000
	for i in Data.LATIH_MAKS:
		var harga: int = Data.harga_latih("lari")
		var awal: int = Data.koin
		if not Data.beli_latih("lari") or awal - Data.koin != harga:
			_gagal("harga latihan tidak terpotong benar di tingkat %d" % i)
			return false
	if Data.beli_latih("lari") or Data.tingkat_latih("lari") != Data.LATIH_MAKS:
		_gagal("latihan melewati tingkat tertinggi")
		return false
	Data.tim["latih"] = latih
	Data.koin = koin
	for t in Data.karier["tim"]:
		if String(t["id"]) != "kamu" and not Data.GAYA.has(t.get("gaya", "")):
			_gagal("lawan karier tanpa gaya main: %s" % t["nama"])
			return false
	print("TES: latihan tim dan gaya lawan benar")
	return true

## Meter penuh: tembakan kuat berikutnya harus jadi tendangan geledek dan meter kembali kosong.
var _geledek_tahap := 0
func _tes_geledek(m) -> void:
	if _geledek_tahap == 0 and m.state == "play" and m.ball.holder != null and m.ball.holder.team == 0 and m.ball.holder.role != 0 and not m.ball.holder.siap:
		m.semangat[0] = 1.0
		m.shoot(m.ball.holder, 0.9, 0.0, true)
		_geledek_tahap = 1
		if m.semangat[0] != 0.0:
			_gagal("meter semangat tidak kosong setelah geledek")
	elif _geledek_tahap == 1 and m._last_kind == "geledek":
		_geledek_tahap = 2
		print("TES: tendangan geledek ", m._last_kick)

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _app == null or _app._match == null:
		return
	var m = _m()
	match _stage:
		0:
			if m.state == "end":
				print("TES: karier skor ", m.score, " babak ", m.half, " koin ", Data.koin, " fase ", Data.karier["fase"])
				for g in m.log_goals:
					print("TES: ", g)
				m._lanjut()
				_app._main_karier({"auto": true, "gugur": true})
				_stage = 1
				_frames = 0
			elif _frames > 30000:
				_gagal("laga karier tidak selesai, keadaan " + str(m.state))
		1:
			# paksa skor seri di akhir untuk menguji adu penalti
			if not _forced and _frames > 200 and m.state == "play":
				_forced = true
				m.score = [1, 1]
				m.half = 2
				m.clock = 0.5
			if m.state == "end":
				print("TES: laga 2 skor ", m.score, " penalti ", m.pen, " tendangan ", m.pen_kicks, " fase ", Data.karier["fase"])
				_app.show_screen("karier")
				_app.show_screen("cepat")
				_app.start_match({"mode": "laga", "auto": true, "babak_detik": 30.0, "lapangan": "gor", "hasil_cb": _app._hasil_cepat})
				_stage = 2
				_frames = 0
			elif _frames > 40000:
				_gagal("adu penalti tidak selesai, keadaan " + str(m.state))
		2:
			_tes_geledek(m)
			if m.state == "end":
				if _geledek_tahap == 0:
					_gagal("tendangan geledek tidak pernah sempat dicoba")
					return
				print("TES: tanding cepat skor ", m.score, " koin ", Data.koin)
				_app._main_latihan("tembak", {"auto": true})
				_stage = 3
				_frames = 0
			elif _frames > 20000:
				_gagal("tanding cepat tidak selesai")
		3:
			if _frames % 240 == 120 and m.state != "end":
				m._on_press("tendang")
				m.charge = 0.8
				m._on_release("tendang", 0.6)
			if m.state == "end":
				print("TES: latihan tembak skor ", m.drill_score, " tembakan ", m.shots, " rekor ", Data.rekor)
				_app._main_latihan("penalti", {"auto": true})
				_stage = 4
				_frames = 0
			elif _frames > 12000:
				_gagal("latihan tembak tidak selesai, keadaan " + str(m.state))
		4:
			if _frames % 240 == 120 and m.state != "end":
				m._on_press("tendang")
				m.charge = 0.7
				m._on_release("tendang", 0.6)
			if m.state == "end":
				print("TES: latihan penalti skor ", m.drill_score, " tembakan ", m.shots)
				_app._main_latihan("oper")
				_stage = 5
				_frames = 0
			elif _frames > 12000:
				_gagal("latihan penalti tidak selesai, keadaan " + str(m.state))
		5:
			if _frames % 90 == 45 and m.state != "end":
				m._on_press("oper")
				m._on_release("oper", 0.1)
			if m.state == "end":
				print("TES: latihan oper skor ", m.drill_score, " misi ", Data.misi)
				m._quit()
				_stage = 6
				_frames = 0
			elif _frames > 12000:
				_gagal("latihan oper tidak selesai")

func _process(_dt: float) -> void:
	if _stage == 6 and _app._match == null and _app._screen != null:
		print("TES: kembali ke beranda, koin ", Data.koin)
		print("TES: SELESAI")
		get_tree().quit(0)

func _gagal(msg: String) -> void:
	push_error("TES GAGAL: " + msg)
	print("TES GAGAL: ", msg)
	get_tree().quit(1)
