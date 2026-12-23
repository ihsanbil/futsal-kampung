extends Node
## Gaya bola: kaki, paha, kepala, dan kaki salto harus benar-benar bertemu bola; bola kembali ke kaki sesudahnya.
## godot --headless --fixed-fps 60 --path . res://tests/gaya.tscn
const Gaya = preload("res://scripts/gaya.gd")
const Pemain = preload("res://scripts/player.gd")
const Match = preload("res://scripts/match.gd")
var m
var salah := 0

func _cek(ok: bool, n: String) -> void:
	print("  ", "ok    " if ok else "GAGAL ", n)
	if not ok:
		salah += 1

func _tulang(p, n: String) -> Vector3:
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin

func _baru() -> Object:
	if m != null:
		m.queue_free()
		await get_tree().physics_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 2, rng))]})
	add_child(m)
	await get_tree().physics_frame
	m._antre.clear()
	m.state = "play"
	m.setpiece_taker = null
	var a = m.role_of(0, 4)
	for o in m.players:
		if o != a and o.role != 0:
			o.taruh(Vector3(-14.0 + o.role, 0, 8.0 if o.team == 0 else -8.0))
			o.stun = 30.0
	a.taruh(Vector3(9, 0, 0), Vector3(1, 0, 0))
	m.ball.place(Vector3(9.45, 0, 0))
	m._give(a)
	return a

func _ready() -> void:
	seed(5)
	var a = await _baru()
	m._on_press("gocek_tahan")
	var dekat := {}
	for i in 400:
		await get_tree().process_frame
		var b: Vector3 = m.ball.global_position
		if a.lintas != "juggling":
			continue
		for u in [[0.0, "ball_r", "kaki kanan"], [0.6, "ball_l", "kaki kiri"], [1.2, "calf_r", "paha"], [1.95, "Head", "kepala"]]:
			if absf(a.lintas_t - u[0]) < 0.05:
				dekat[u[2]] = minf(dekat.get(u[2], 9.0), _tulang(a, u[1]).distance_to(b))
	for k in {"kaki kanan": 0.24, "kaki kiri": 0.24, "paha": 0.3, "kepala": 0.36}:
		_cek(dekat.get(k, 9.0) < {"kaki kanan": 0.24, "kaki kiri": 0.24, "paha": 0.3, "kepala": 0.36}[k], "juggling menyentuh %s (jarak %.2f m)" % [k, dekat.get(k, 9.0)])
	_cek(a.sentuhan >= 7 and m.ball.holder == a, "juggling berlanjut selama ditahan: %d sentuhan" % a.sentuhan)
	m._on_release("gocek_tahan", 6.0)
	for i in 70:
		await get_tree().physics_frame
	_cek(a.lintas == "" and m.ball.holder == a and m.ball.global_position.y < 0.25, "dilepas: bola turun ke kaki (tinggi %.2f)" % m.ball.global_position.y)

	a = await _baru()
	m._on_press("gocek_tahan")
	for i in 100:
		await get_tree().physics_frame
	m._on_press("tendang")
	for i in 30:
		await get_tree().physics_frame
	m._on_release("tendang", 0.5)
	var d := 9.0
	var kapan := 0.0
	var jejak := ""
	for i in 60:
		await get_tree().process_frame
		var j: float = _tulang(a, "ball_r").distance_to(m.ball.global_position)
		if a.lintas == "salto" and a.lintas_t > 0.5:
			var r: Vector3 = _tulang(a, "ball_r") - a.global_position
			jejak += "%.2f: kaki maju %.2f tinggi %.2f kiri %.2f, bola maju %.2f tinggi %.2f\n" % [a.lintas_t, r.dot(a.facing), r.y, r.dot(a.kiri()), (m.ball.global_position - a.global_position).dot(a.facing), m.ball.global_position.y]
		if j < d:
			d = j
			kapan = a.lintas_t
	if OS.get_environment("RINCI") != "":
		print(jejak)
	_cek(d < 0.26, "kaki salto bertemu bola (jarak %.2f m, detik %.2f)" % [d, kapan])
	_cek(m.ball.linear_velocity.x > 6.0 or m.state == "goal" or m.ball.holder != a, "bola salto melaju ke gawang")
	for i in 90:
		await get_tree().physics_frame
	_cek(a.stun <= 0.0 and a.lintas == "" and not a.siap, "bangun lagi sesudah salto")

	for g in Gaya.DAFTAR.keys() + ["cungkil"]:
		a = await _baru()
		a.velocity = Vector3(4, 0, 0)
		var zz := 7.6 if g == "tembok" else 0.0
		a.taruh(Vector3(-6, 0, zz), Vector3(1, 0, 0))
		m.ball.place(Vector3(-5.55, 0, zz))
		m._give(a)
		m.hud.joy = Vector2(1, 0)
		a.gocek_cool = 0.0
		var jadi: bool = m.gocek(a, Vector3(0, 0, 1), g)
		var puncak := 0.0
		for i in int((maxf(1.0, a.gocek_t) + 0.6) * 60.0):
			await get_tree().physics_frame
			puncak = maxf(puncak, m.ball.global_position.y)
		m.hud.joy = Vector2.ZERO
		var pj: float = (m.ball.global_position - a.global_position).length()
		_cek(jadi and m.ball.holder == a and m.ball.global_position.y < 0.35 and pj < 1.1 and m.state == "play" and a.gocek_t <= 0.0, "%s: bola kembali ke kaki (%.2f m), puncak %.2f m, maju %.1f m" % [g, pj, puncak, a.global_position.x + 6.0])

	# ketukan beruntun menyambung gaya
	a = await _baru()
	a.stamina = 1.0
	var urut := []
	for i in 3:
		m._on_press("gocek") if i > 0 else m.gocek(a, Vector3.ZERO)
		m._on_release("gocek", 0.05)
		urut.append(a.gocek_jenis)
		while a.gocek_t > 0.0:
			await get_tree().physics_frame
		for j in 4:
			await get_tree().physics_frame
	_cek(urut == ["gunting", "putar", "sombrero"], "ketuk beruntun: %s" % str(urut))

	# umpan melayang disambar langsung
	a = await _baru()
	m.ball.holder = null
	m.ball.global_position = Vector3(9.6, 1.9, 0.2)
	m.ball.linear_velocity = Vector3(-1, 0, 0)
	m.human = a
	m._on_press("tendang")
	_cek(a.siap and a.lintas == "salto", "umpan melayang disambar salto")
	# leher: kepala tidak boleh menekuk jauh dari dada di gerakan mana pun
	var sk: Skeleton3D = a.model.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = Pemain.find_anim(a.model)
	var model: Node3D = Pemain.MODEL.instantiate()
	add_child(model)
	ap = Pemain.pasang_gerakan(model)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	var ih := sk.find_bone("Head")
	var id := sk.find_bone("spine_03")
	var awal := sk.get_bone_global_rest(id).basis.inverse() * sk.get_bone_global_rest(ih).basis
	var patah := []
	for n in Pemain.GERAKAN.get_animation_list():
		var an: Animation = Pemain.GERAKAN.get_animation(n)
		ap.play("g/" + n)
		var besar := 0.0
		for i in 25:
			ap.seek(an.length * i / 24.0, true)
			var kini := sk.get_bone_global_pose(id).basis.orthonormalized().inverse() * sk.get_bone_global_pose(ih).basis.orthonormalized()
			besar = maxf(besar, rad_to_deg((awal.orthonormalized().inverse() * kini).get_rotation_quaternion().get_angle()))
		if besar > 75.0:
			patah.append("%s %d" % [n, besar])
	_cek(patah.is_empty(), "leher wajar di %d gerakan %s" % [Pemain.GERAKAN.get_animation_list().size(), patah])
	print("GAYA: ", "LULUS" if salah == 0 else "%d GAGAL" % salah)
	get_tree().quit(1 if salah > 0 else 0)
