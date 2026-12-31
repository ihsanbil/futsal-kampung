extends Node3D
## Ayam kampung: mematuk, jalan pelan, dan kabur kalau didekati. Titik larinya menyusuri gang dan kebun, jadi tidak menembus tembok.

const Lapangan = preload("res://scripts/field.gd")
const Sepeda = preload("res://scripts/sepeda.gd")
const TITIK := [Vector2(-50.4, -9.4), Vector2(-47.6, -9.2), Vector2(-44.2, -9.4), Vector2(-41.4, -9.4), Vector2(-39.0, -8.6), Vector2(-46.0, -5.2), Vector2(-49.6, -5.0), Vector2(-42.6, -5.0),
	Vector2(-52.6, -7.4), Vector2(-54.9, -7.4), Vector2(-54.0, -1.6), Vector2(-55.8, 3.0), Vector2(-54.2, -13.0), Vector2(-55.8, -18.0), Vector2(-54.2, -23.0), Vector2(-54.6, -28.0),
	Vector2(-50.0, -28.6), Vector2(-45.0, -27.6), Vector2(-39.0, -28.4), Vector2(-55.6, -33.0), Vector2(-54.2, -38.0)]
const SAMBUNG := [[1, 6], [0, 2, 5], [1, 3], [2, 4, 7], [3, 7], [1, 6, 7], [0, 5, 8], [5, 3, 4], [0, 6, 9], [8, 10, 12], [9, 11], [10], [9, 13], [12, 14], [13, 15], [14, 16, 19], [15, 17], [16, 18], [17], [15, 20], [19]]

static var _bentuk := {}
var g
var titik := 0
var tertangkap := false
var lari := false
var kabur_t := 0.0
var _ke := 0
var _diam_t := 0.0
var _fase := 0.0
var _laju := 0.0
var _badan: Node3D
var _kepala: Node3D
var _sayap := []
var _kaki := []
var _r := RandomNumberGenerator.new()

static func _isi(jago: bool) -> Array:
	if _bentuk.has(jago):
		return _bentuk[jago]
	var w := Color("8a4a22") if jago else Color("e9e1cf")
	var ekor := Color("1f3a34") if jago else Color("cfc4ab")
	var T = Lapangan.Tukang
	var b = T.new()
	b.bola(Vector3(0, 0.22, 0), Vector3(0.10, 0.10, 0.15), w, 12, 9)
	b.bola(Vector3(0, 0.27, 0.10), Vector3(0.062, 0.085, 0.062), w.lightened(0.1), 10, 8)
	for i in 5:
		var a := -0.5 + i * 0.25
		b.segi(Vector3(a * 0.05 - 0.012, 0.25, -0.12), Vector3(a * 0.05 + 0.012, 0.25, -0.12), Vector3(a * 0.16 + 0.02, 0.42 - absf(a) * 0.12, -0.27 - 0.05 * (i % 2)), Vector3(a * 0.16 - 0.02, 0.42 - absf(a) * 0.12, -0.27 - 0.05 * (i % 2)), ekor)
	var k = T.new()
	k.tabung(Vector3(0, -0.06, -0.02), Vector3(0, 0.05, 0.015), 0.045, 0.03, w.lightened(0.12), 9)
	k.bola(Vector3(0, 0.07, 0.025), Vector3(0.035, 0.038, 0.042), w.lightened(0.12), 10, 8)
	k.tabung(Vector3(0, 0.065, 0.06), Vector3(0, 0.055, 0.105), 0.014, 0.002, Color("e0a02c"), 6)
	for i in 3:
		k.bola(Vector3(0, 0.112 - 0.006 * absf(i - 1.0), 0.045 - i * 0.026), Vector3(0.007, 0.022, 0.016), Color("c8202a"), 7, 5)
	k.bola(Vector3(0, 0.03, 0.062), Vector3(0.010, 0.02, 0.01), Color("c8202a"), 7, 5)
	for s in [-1.0, 1.0]:
		k.bola(Vector3(s * 0.031, 0.078, 0.042), Vector3.ONE * 0.007, Color("16120e"), 6, 5)
	var y = T.new()
	y.bola(Vector3(0, -0.03, -0.03), Vector3(0.02, 0.055, 0.10), w.darkened(0.12), 9, 7)
	var c = T.new()
	c.tabung(Vector3.ZERO, Vector3(0, -0.13, 0), 0.009, 0.007, Color("d9962c"), 6)
	for a in [-0.5, 0.0, 0.5]:
		c.tabung(Vector3(0, -0.13, 0), Vector3(sin(a) * 0.055, -0.135, cos(a) * 0.055), 0.006, 0.003, Color("d9962c"), 5)
	_bentuk[jago] = [b, k, y, c].map(func(t) -> ArrayMesh:
		t.st.index()
		return t.st.commit())
	return _bentuk[jago]

func siap(jelajah, di: int, jago := false) -> void:
	g = jelajah
	_r.randomize()
	titik = di
	_ke = di
	var m := _isi(jago)
	scale = Vector3.ONE * (1.18 if jago else _r.randf_range(0.92, 1.06))
	_badan = Node3D.new()
	add_child(_badan)
	_bagian(m[0], _badan)
	_kepala = _bagian(m[1], _badan)
	_kepala.position = Vector3(0, 0.33, 0.13)
	for s in [-1.0, 1.0]:
		var y := _bagian(m[2], _badan)
		y.position = Vector3(s * 0.095, 0.27, 0.02)
		_sayap.append(y)
		var c := _bagian(m[3], self)
		c.position = Vector3(s * 0.045, 0.145, 0)
		_kaki.append(c)
	position = Vector3(TITIK[di].x + _r.randf_range(-0.5, 0.5), 0, TITIK[di].y + _r.randf_range(-0.5, 0.5))
	rotation.y = _r.randf() * TAU

func _bagian(m: ArrayMesh, induk: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Sepeda.bahan()
	mi.visibility_range_end = 38.0
	induk.add_child(mi)
	return mi

func tangkap() -> void:
	tertangkap = true
	Suara.main("ayam", 1.0, 1.2, global_position)
	var tw := create_tween()
	tw.tween_property(self, "position", position.lerp(g.badan().global_position, 0.7) + Vector3(0, 0.75, 0), 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: visible = false)

func lepas_semua() -> void:
	if tertangkap:
		position = Vector3(TITIK[titik].x, 0, TITIK[titik].y)
		reset_physics_interpolation()
	tertangkap = false
	lari = false
	visible = true

func _physics_process(dt: float) -> void:
	if tertangkap or g.laga != null:
		return
	var aku: Vector3 = g.badan().global_position
	var j := position - aku
	j.y = 0
	var d := j.length()
	if d > 45.0:
		return
	kabur_t = maxf(0.0, kabur_t - dt)
	if d < (4.6 if lari else 2.6) and kabur_t <= 0.0:
		kabur_t = 0.7
		if randf() < 0.5:
			Suara.main("ayam", 0.8, _r.randf_range(0.9, 1.2), global_position)
		_ke = _menjauh(aku)
	var t := Vector3(TITIK[_ke].x, 0, TITIK[_ke].y)
	var v := t - position
	var mau := 0.0
	if kabur_t > 0.0 or lari and d < 9.0:
		mau = 5.6 if d < 2.2 else 3.7
		if v.length() < 0.5:
			titik = _ke
			_ke = _menjauh(aku)
	elif _diam_t > 0.0:
		_diam_t -= dt
	elif v.length() < 0.4:
		titik = _ke
		_diam_t = _r.randf_range(2.0, 7.0)
		var s: Array = SAMBUNG[titik]
		_ke = s[_r.randi() % s.size()] if titik != 4 or _r.randf() < 0.5 else titik
		if _ke == 8 and not lari:      # tanpa dikejar mereka betah di kebun
			_ke = 0
	else:
		mau = 0.7
	_laju = move_toward(_laju, mau, dt * (14.0 if mau > 2.0 else 3.0))
	if _laju > 0.05 and v.length() > 0.05:
		var ke := atan2(v.x, v.z)
		rotation.y = lerp_angle(rotation.y, ke, 1.0 - exp(-dt * (12.0 if _laju > 2.0 else 5.0)))
		position += Vector3(sin(rotation.y), 0, cos(rotation.y)) * _laju * dt
	_fase += dt * (4.0 + _laju * 4.6)

func _process(_dt: float) -> void:
	if tertangkap:
		return
	var jalan := clampf(_laju / 0.7, 0.0, 1.0)
	var kencang := clampf((_laju - 1.5) / 2.0, 0.0, 1.0)
	for i in 2:
		(_kaki[i] as Node3D).rotation.x = sin(_fase + PI * i) * (0.55 + 0.35 * kencang) * jalan
	position.y = preload("res://scripts/medan.gd").alas(position.x, position.z)
	_badan.position.y = absf(sin(_fase)) * 0.018 * jalan
	_badan.rotation = Vector3(0.22 * kencang, 0, sin(_fase) * 0.09 * jalan)
	# kepala tersentak maju tiap langkah; waktu berdiri ia mematuk tanah
	var patuk := smoothstep(0.55, 0.9, sin(_fase * 0.42)) * (1.0 - jalan) * (0.6 + 0.4 * sin(_fase * 5.0))
	_kepala.position = Vector3(0, 0.33 - 0.19 * patuk, 0.13 + 0.03 * sin(_fase * 2.0) * jalan + 0.07 * patuk)
	_kepala.rotation.x = 1.25 * patuk
	for i in 2:
		(_sayap[i] as Node3D).rotation.z = (1.0 if i == 1 else -1.0) * kencang * (0.8 + 0.7 * sin(_fase * 2.3))

func _menjauh(aku: Vector3) -> int:
	var pilih := titik
	var baik := -1e9
	for n in SAMBUNG[titik]:
		var p := Vector3(TITIK[n].x, 0, TITIK[n].y)
		var arah := (p - position).normalized()
		var s: float = p.distance_to(aku) - 5.0 * maxf(0.0, arah.dot((aku - position).normalized())) + _r.randf() * 1.5
		if s > baik:
			baik = s
			pilih = n
	return pilih
