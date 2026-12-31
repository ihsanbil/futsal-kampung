extends Node
## Tombol laga memudar saat menutupi pemain, dan petunjuk laga pertama muncul lalu hilang begitu dipakai.
const Match = preload("res://scripts/match.gd")
const KenalTombol = preload("res://scripts/kenal_tombol.gd")
var salah := 0
var m

func _cek(ok: bool, n: String) -> void:
	print("LULUS " if ok else "GAGAL ", n)
	salah += int(not ok)

func _bingkai(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _foto(n: String) -> void:
	if OS.get_environment("FOTO") != "":      # hanya bingkai yang difoto yang digambar: jauh lebih cepat tanpa kartu grafis
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FOTO") + "/" + n + ".png")
		RenderingServer.render_loop_enabled = false

## Kamera laga diam; pemain ditaruh sehingga badannya di bawah tombol ini.
func _taruh_di(p, tombol: String) -> void:
	var c: Vector2 = m.hud.btn_center(tombol)
	var asal: Vector3 = m.cam.project_ray_origin(c)
	var arah: Vector3 = m.cam.project_ray_normal(c)
	p.taruh((asal - arah * ((asal.y - 0.9) / arah.y)) * Vector3(1, 0, 1))

func _ready() -> void:
	get_window().size = Vector2i(1600, 720)
	seed(5)
	RenderingServer.render_loop_enabled = OS.get_environment("FOTO") == ""
	Settings.kenal_tombol = {}
	Settings.nama_pemain = 0
	Data.klub["catatan"]["main"] = 0
	_cek(KenalTombol.perlu("laga") and not KenalTombol.perlu("tutorial"), "petunjuk hanya untuk laga pemain baru")
	Data.klub["catatan"]["main"] = 5
	_cek(not KenalTombol.perlu("laga"), "pemain lama tidak diganggu petunjuk")
	Data.klub["catatan"]["main"] = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gor", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, rng))]})
	add_child(m)
	m._on_press("oper")
	await _bingkai(90)
	var hud = m.hud
	_cek(hud._kenal != null, "petunjuk menyala di laga pertama")
	for p in m.semua:      # lapangan dikosongkan dari pojok tombol
		if p != m.human:
			p.taruh(Vector3(-14.0, 0, -6.0 + m.semua.find(p)))
			p.stun = 9.0
	m.human.taruh(Vector3(-4.0, 0, 0), Vector3(1, 0, 0))
	m.ball.place(Vector3(-3.5, 0, 0))
	m._give(m.human)
	await _bingkai(20)
	_cek(hud._pudar.values().all(func(a) -> bool: return a > 0.95), "tombol terang selama tidak menutupi siapa pun")
	hud._kenal._jeda = 0.0
	for i in 60:
		await get_tree().process_frame
		if hud._kenal.kini != "":
			break
	_cek(hud._kenal.kini == "oper", "membawa bola: petunjuk OPER (%s)" % hud._kenal.kini)
	await _bingkai(25)
	await _foto("petunjuk")
	hud._press("oper", 9)
	await _bingkai(2)
	_cek(hud._kenal.kini == "" and Settings.kenal_tombol.has("oper"), "petunjuk hilang begitu tombolnya dipakai")
	hud._release_idx(9)
	var orang = m.team_players[1][2]
	for i in 24:
		_taruh_di(orang, "terobos")
		orang.stun = 9.0
		await get_tree().process_frame
	_cek(hud._pudar["terobos"] < 0.6, "tombol yang menutupi pemain memudar (%.2f)" % hud._pudar["terobos"])
	await _foto("pudar")
	orang.taruh(Vector3(-14.0, 0, 5.0))
	await _bingkai(24)
	_cek(hud._pudar["terobos"] > 0.95, "terang lagi sesudah pemainnya lewat (%.2f)" % hud._pudar["terobos"])
	print("KENAL: SELESAI, salah %d" % salah)
	get_tree().quit(int(salah > 0))
