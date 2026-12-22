extends Node
## Latihan menembak dan penalti dengan bidikan tetap: berapa persen masuk untuk tiap arah dan tenaga.
## Jalankan: MODE=penalti godot --headless --fixed-fps 60 --path . res://tests/ukur_tembak.tscn
const Match = preload("res://scripts/match.gd")
var m
var mode := "tembak"
var susunan := []
var ke := 0
var masuk := 0
var ulang := 0

func _ready() -> void:
	if OS.get_environment("MODE") != "":
		mode = OS.get_environment("MODE")
	seed(4)
	for arah in [0.0, 0.45, 0.8]:
		for tenaga in [0.4, 0.65, 0.85, 1.0]:
			susunan.append([arah, tenaga])
	_mulai()

func _mulai() -> void:
	m = Match.new({"mode": mode, "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(2, 1, RandomNumberGenerator.new()))]})
	add_child(m)
	m.set_process(false)
	m.hud.set_process(false)
	m.hud.visible = false

func _physics_process(dt: float) -> void:
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	if m == null:
		return
	m.hud._clock += dt
	if m.state in ["play", "siap_penalti"] and m.state_t > 0.7 and m.ball.holder == m.human and not m.human.siap:
		var s: Array = susunan[ke]
		var sisi := 1.0 if m.shots % 2 == 0 else -1.0
		# cari dorongan stik yang di layar ini berarti arah tersebut
		var mau := Vector3(sqrt(1.0 - s[0] * s[0]), 0, s[0] * sisi)
		m.hud.joy = Vector2(mau.dot(m.ke_dunia(Vector2(1, 0))), mau.dot(m.ke_dunia(Vector2(0, 1))))
		m.shoot(m.human, s[1])
	if m.state == "end":
		masuk += m.drill_score
		m.queue_free()
		m = null
		ulang += 1
		if ulang >= 4:
			var n := ulang * (10 if mode == "tembak" else 5)
			print("%s arah %.2f tenaga %.2f: nilai %d dari %d tembakan" % [mode, susunan[ke][0], susunan[ke][1], masuk, n])
			ulang = 0
			masuk = 0
			ke += 1
		if ke >= susunan.size():
			get_tree().quit()
		else:
			_mulai.call_deferred()
