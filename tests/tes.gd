extends Node
## Tes tanpa layar di GitHub Actions: menu, pertandingan otomatis, dan mode latihan
## dijalankan beberapa detik; kesalahan skrip membuat langkah CI gagal.

const Match = preload("res://scripts/match.gd")
const MainMenu = preload("res://scripts/main.gd")

var _frames := 0
var _m = null
var _stage := 0

func _ready() -> void:
	Engine.time_scale = 3.0
	var menu = MainMenu.new()
	add_child(menu)
	await get_tree().create_timer(0.5).timeout
	menu.queue_free()
	_m = Match.new()
	_m.auto = true
	add_child(_m)
	print("TES: pertandingan otomatis dimulai")

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _m == null:
		return
	if _stage == 0 and _frames > 7200:
		print("TES: skor ", _m.score, " waktu ", snappedf(_m.clock, 0.1), " keadaan ", _m.state, " babak ", _m.half)
		for g in _m.log_goals:
			print("TES: ", g)
		_m.queue_free()
		_m = Match.new()
		_m.practice = true
		add_child(_m)
		_stage = 1
		_frames = 0
		print("TES: latihan dimulai")
	elif _stage == 1 and _frames > 600:
		_m._on_press("tendang")
		_m.charge = 0.8
		_m._on_release("tendang", 0.6)
		_stage = 2
		_frames = 0
	elif _stage == 2 and _frames > 300:
		print("TES: latihan gol ", _m.score[0], " tembakan ", _m.shots)
		print("TES: SELESAI")
		get_tree().quit(0)
