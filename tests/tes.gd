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
	Engine.time_scale = 3.0
	Settings.half_minutes = 2
	_app = App.new()
	add_child(_app)
	await get_tree().create_timer(0.3).timeout
	for n in ["karier", "cepat", "latihan", "tim", "atur", "beranda"]:
		_app.show_screen(n)
		await get_tree().process_frame
		print("TES: layar ", n, " anak ", _app._screen.get_child_count())
	print("TES: koin awal ", Data.koin, " tingkat ", Data.karier["tingkat"], " fase ", Data.karier["fase"])
	_app._main_karier({"auto": true})
	print("TES: laga karier otomatis dimulai di ", _m().cfg.get("lapangan"))

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _app == null or _app._match == null:
		return
	var m = _m()
	match _stage:
		0:
			if m.state == "end":
				print("TES: karier skor ", m.score, " pelanggaran ", m.fouls, " kartu ", m.cards.size(), " babak ", m.half, " koin ", Data.koin, " fase ", Data.karier["fase"])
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
			if m.state == "end":
				print("TES: tanding cepat skor ", m.score, " pelanggaran ", m.fouls, " gocek ", m.trik_count, " koin ", Data.koin)
				_app._main_jalanan({"auto": true, "babak_detik": 40.0})
				_stage = 20
				_frames = 0
			elif _frames > 20000:
				_gagal("tanding cepat tidak selesai")
		20:
			if m.state == "end":
				print("TES: jalanan skor ", m.score, " gocek ", m.trik_count, " gaya ", m.gaya, " pelanggaran ", m.fouls, " koin ", Data.koin)
				if m.trik_count[0] + m.trik_count[1] == 0:
					_gagal("tidak ada gocek di laga jalanan")
				_app._main_latihan("tembak", {"auto": true})
				_stage = 3
				_frames = 0
			elif _frames > 30000:
				_gagal("laga jalanan tidak selesai")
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
