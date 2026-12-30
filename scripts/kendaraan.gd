extends Node3D
## Angkot dan pikap yang lewat di Jalan Raya: mengerem dan mengklakson kalau ada orang di depannya, singgah di pangkalan.

const Lapangan = preload("res://scripts/field.gd")
const Sepeda = preload("res://scripts/sepeda.gd")
const UJUNG := 150.0
const HALTE := -20.5

static var _roda: ArrayMesh = null
var g
var arah := 1.0                 # 1 ke timur (jalur selatan), -1 ke barat
var laju := 0.0
var cepat := 9.0
var singgah := true
var _henti_t := 0.0
var _klakson_t := 0.0
var _rd := []
var _goyang := 0.0
var _badan: Node3D

static func _pangkas(tk, x0: float, x1: float, y0: float, y1: float, l0: float, l1: float, w: Color) -> void:
	# kotak yang menyempit ke atas: dinding, kap, atap
	var a := [Vector3(x0, y0, -l0), Vector3(x1, y0, -l0), Vector3(x1, y0, l0), Vector3(x0, y0, l0)]
	var b := [Vector3(x0, y1, -l1), Vector3(x1, y1, -l1), Vector3(x1, y1, l1), Vector3(x0, y1, l1)]
	for i in 4:
		tk.segi(a[(i + 1) % 4], a[i], b[i], b[(i + 1) % 4], w)
	tk.segi(b[3], b[2], b[1], b[0], w)
	tk.segi(a[0], a[1], a[2], a[3], w.darkened(0.5))

func siap(jelajah, jenis: String, w: Color, x: float, ke: float) -> void:
	g = jelajah
	arah = ke
	var kaca := Color("1b2a33")
	var tk = Lapangan.Tukang.new()
	var pikap := jenis == "pikap"
	singgah = not pikap
	_pangkas(tk, -1.95, 1.95, 0.30, 0.98, 0.78, 0.80, w)                      # badan bawah
	_pangkas(tk, -1.97, 1.97, 0.26, 0.40, 0.76, 0.79, Color("26282b"))        # lis bawah
	if pikap:
		# kabin di depan, bak terbuka di belakang
		_kabin(tk, 0.25, 1.62, 1.92, w, kaca)
		for s in [-1.0, 1.0]:
			tk.kotak(Vector3(2.2, 0.38, 0.05), Vector3(-0.86, 1.15, s * 0.77), w)
		tk.kotak(Vector3(0.05, 0.38, 1.5), Vector3(-1.93, 1.15, 0), w)
		tk.kotak(Vector3(2.1, 0.04, 1.5), Vector3(-0.86, 1.0, 0), Color("4a4d50"))
		for i in 6:
			tk.bola(Vector3(-1.6 + (i % 3) * 0.7, 1.2, -0.35 + (i / 3) * 0.7), Vector3(0.32, 0.28, 0.3), Color("cdb98d"), 9, 7)
	else:
		_kabin(tk, -1.88, 1.62, 1.92, w, kaca)
		tk.kotak(Vector3(2.7, 0.24, 0.06), Vector3(-0.4, 0.62, 0.802), Color("f2c230"))
		tk.kotak(Vector3(2.7, 0.24, 0.06), Vector3(-0.4, 0.62, -0.802), Color("f2c230"))
		tk.kotak(Vector3(1.0, 0.86, 0.02), Vector3(-0.35, 1.26, 0.795), Color("0d1114"))      # pintu samping terbuka
	for s in [-1.0, 1.0]:
		tk.bola(Vector3(1.95, 0.72, s * 0.56), Vector3(0.04, 0.10, 0.13), Color("fff6dc"), 10, 8)
		tk.kotak(Vector3(0.04, 0.12, 0.22), Vector3(-1.96, 0.78, s * 0.6), Color("b3262a"))
		tk.kotak(Vector3(0.10, 0.12, 0.14), Vector3(1.25, 1.28, s * 0.92), Color("1b1c1f"))      # spion
		for xr in [-1.18, 1.18]:
			tk.tabung(Vector3(xr, 0.31, s * 0.70), Vector3(xr, 0.31, s * 0.80), 0.37, 0.37, Color("17181a"), 16)
	for xb in [1.98, -1.98]:
		tk.kotak(Vector3(0.10, 0.14, 1.5), Vector3(xb, 0.42, 0), Color("2a2c2f"))
		tk.kotak(Vector3(0.02, 0.10, 0.36), Vector3(xb + signf(xb) * 0.055, 0.44, 0), Color("14161a"))
	tk.kotak(Vector3(0.03, 0.16, 0.8), Vector3(1.96, 0.80, 0), Color("202327"))
	_badan = Node3D.new()
	add_child(_badan)
	_isi(tk, _badan)
	if _roda == null:
		var r = Lapangan.Tukang.new()
		r.tabung(Vector3(0, 0, -0.09), Vector3(0, 0, 0.09), 0.30, 0.30, Color("1c1d1f"), 20)
		for s in [-1.0, 1.0]:
			r.tabung(Vector3(0, 0, s * 0.085), Vector3(0, 0, s * 0.096), 0.18, 0.16, Color("b9bdc0"), 14)
			for i in 5:
				var a := TAU * i / 5.0
				r.bola(Vector3(cos(a) * 0.10, sin(a) * 0.10, s * 0.096), Vector3(0.022, 0.022, 0.012), Color("55585c"), 6, 5)
		r.st.index()
		_roda = r.st.commit()
	for xr in [-1.18, 1.18]:
		for s in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = _roda
			mi.material_override = Sepeda.bahan()
			mi.position = Vector3(xr, 0.30, s * 0.70)
			mi.visibility_range_end = 90.0
			add_child(mi)
			_rd.append(mi)
	if not pikap:
		for r in [0.0, PI]:
			var l: Label3D = Lapangan.tulis(_badan, "MELATI - KALI", Vector3(-0.4, 0.62, 0.84 if r == 0.0 else -0.84), 0.17, Color("16202b"), Color(0, 0, 0, 0), r)
			l.visibility_range_end = 45.0
	var bd := AnimatableBody3D.new()
	bd.sync_to_physics = false
	bd.collision_layer = 9
	bd.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.9, 1.8, 1.64)
	cs.shape = bx
	cs.position.y = 1.0
	bd.add_child(cs)
	add_child(bd)
	position = Vector3(x, 0, 52.0 + arah * 2.15)
	rotation.y = 0.0 if arah > 0.0 else PI
	laju = cepat

func _isi(tk, induk: Node3D) -> void:
	var mi := MeshInstance3D.new()
	tk.st.index()
	mi.mesh = tk.st.commit()
	mi.material_override = Sepeda.bahan()
	mi.visibility_range_end = 150.0
	induk.add_child(mi)

## Kabin berkaca: rangka sewarna badan, kaca gelap sedikit menonjol di sela tiangnya.
func _kabin(tk, x0: float, x1: float, atas: float, w: Color, kaca: Color) -> void:
	var y0 := 0.98
	var lb := 0.80
	var la := 0.68
	var dp := x1 - 0.42      # kaca depan rebah
	for s in [-1.0, 1.0]:
		var p := func(x: float, u: float, luar := 0.0) -> Vector3: return Vector3(x, lerpf(y0, atas, u), s * (lerpf(lb, la, u) + luar))
		var urut := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: Color) -> void:
			if s > 0.0:
				tk.segi(b, a, d, c, k)
			else:
				tk.segi(a, b, c, d, k)
		urut.call(p.call(x0, 0.0), p.call(x1, 0.0), p.call(dp, 1.0), p.call(x0, 1.0), w)
		var n := maxi(1, int((dp - x0) / 0.95))
		for i in n:
			var a := lerpf(x0 + 0.06, dp - 0.02, i / float(n)) + 0.05
			var b := lerpf(x0 + 0.06, dp - 0.02, (i + 1) / float(n)) - 0.04
			urut.call(p.call(a, 0.14, 0.012), p.call(b + (0.24 if i == n - 1 else 0.0), 0.14, 0.012), p.call(b, 0.86, 0.012), p.call(a, 0.86, 0.012), kaca)
	tk.segi(Vector3(x1, y0, -lb), Vector3(x1, y0, lb), Vector3(dp, atas, la), Vector3(dp, atas, -la), w)
	tk.segi(Vector3(x1 - 0.02, y0 + 0.08, -lb + 0.08), Vector3(x1 - 0.02, y0 + 0.08, lb - 0.08), Vector3(dp + 0.06, atas - 0.08, la - 0.05), Vector3(dp + 0.06, atas - 0.08, -la + 0.05), kaca)
	tk.segi(Vector3(x0, y0, lb), Vector3(x0, y0, -lb), Vector3(x0, atas, -la), Vector3(x0, atas, la), w)
	tk.segi(Vector3(x0 - 0.012, y0 + 0.2, lb - 0.12), Vector3(x0 - 0.012, y0 + 0.2, -lb + 0.12), Vector3(x0 - 0.012, atas - 0.14, -la + 0.1), Vector3(x0 - 0.012, atas - 0.14, la - 0.1), kaca)
	tk.segi(Vector3(x0, atas, -la), Vector3(dp, atas, -la), Vector3(dp, atas, la), Vector3(x0, atas, la), w.lightened(0.08))
	tk.segi(Vector3(x1, y0, lb), Vector3(x1, y0, -lb), Vector3(1.95, 0.96, -lb), Vector3(1.95, 0.96, lb), w)

func _physics_process(dt: float) -> void:
	if g.laga != null:
		return
	_klakson_t = maxf(0.0, _klakson_t - dt)
	var mau := cepat
	if singgah and arah < 0.0 and _henti_t > -40.0:
		var j := (position.x - (HALTE - 4.0)) * -arah * -1.0
		if _henti_t > 0.0:
			_henti_t -= dt
			mau = 0.0
			if _henti_t <= 0.0:
				_henti_t = -100.0
		elif j > 0.0 and j < 14.0:
			mau = maxf(0.0, (j - 0.4) * 0.9)
			if j < 0.7:
				_henti_t = 5.0
	# orang di depan: rem, lalu klakson
	var aku: Vector3 = g.badan().global_position
	var dx := (aku.x - position.x) * arah
	if absf(aku.z - position.z) < 1.35 and dx > 1.0 and dx < 12.0:
		mau = minf(mau, maxf(0.0, (dx - 4.0) * 1.3))
		if dx < 8.0 and _klakson_t <= 0.0:
			_klakson_t = _acak()
			Suara.main("klakson", 0.9, 1.0 if singgah else 0.86, global_position)
	laju = move_toward(laju, mau, dt * (11.0 if mau < laju else 2.6))
	position.x += arah * laju * dt
	if absf(position.x) > UJUNG:
		position.x = -arah * UJUNG
		_henti_t = 0.0
	for r in _rd:
		(r as Node3D).rotate_object_local(Vector3.BACK, -laju / 0.30 * dt)
	_goyang = lerpf(_goyang, clampf((mau - laju) * 0.004, -0.03, 0.02), 1.0 - exp(-dt * 6.0))
	_badan.rotation.z = _goyang
	_badan.position.y = 0.006 * sin(g.waktu * 23.0 + position.x)

func _acak() -> float:
	return randf_range(1.6, 3.0)
