extends SkeletonModifier3D
## Penghalus gerakan, dihitung setelah klip dan sebelum pandangan (lirik.gd).
##
## 1. Momentum: saat klip berganti, selisih pose lama dan baru disimpan bersama kecepatannya lalu
##    diluruhkan dengan pegas redam kritis. Badan meneruskan geraknya, tidak meloncat ke pose baru.
## 2. Telapak: kaki yang menapak dikunci di titik lantainya (IK dua ruas) sampai terangkat lagi,
##    jadi belok, mengerem, dan bergeser tidak terlihat meluncur.
## 3. Tanah: telapak naik turun mengikuti tinggi semen (medan.gd), pergelangan ikut miring, dan panggul turun
##    mengikuti kaki yang lebih rendah supaya lutut tidak terkunci.

const Medan = preload("res://scripts/medan.gd")

const TULANG := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
const TINGGI_TAPAK := 0.062     # ujung kaki di bawah ini dianggap menapak
const ULUR := 0.3               # sejauh ini kaki boleh tertinggal sebelum dilepas

var tapak := true               # kunci telapak; dimatikan saat meluncur, terbang, atau grafis ringan
var _id := PackedInt32Array()
var _keluar: Array[Quaternion] = []
var _putar: Array[Vector3] = []     # kecepatan sudut pose yang terlihat, rad/s
var _sisa: Array[Vector3] = []
var _sisa_v: Array[Vector3] = []
var _pos_keluar := Vector3.ZERO
var _pos_v := Vector3.ZERO
var _pos_sisa := Vector3.ZERO
var _pos_sisa_v := Vector3.ZERO
var _w := 16.0
var _panggul := 0.0
var _picu := false
var _aktif := false
var _siap := false
var _kaki := []                 # per kaki: [paha, betis, telapak, ujung, terkunci, titik, geser, posisi lalu, laju geser]

## Panggil tepat saat klip diganti. kaku besar berarti pose baru tercapai lebih cepat.
func picu(kaku := 16.0) -> void:
	_picu = true
	_w = kaku

func mulai_ulang() -> void:
	_siap = false
	_aktif = false
	_picu = false
	for k in _kaki:
		k[4] = false
		k[6] = Vector3.ZERO
		k[8] = Vector3.ZERO
		k[7] = null

static func _log(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var s := v.length()
	return v * 2.0 if s < 0.0001 else v * (2.0 * atan2(s, q.w) / s)

static func _exp(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion.IDENTITY if a < 0.00001 else Quaternion(v / a, a)

func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or dt <= 0.0:
		return
	if _id.is_empty():
		for n in TULANG:
			_id.append(sk.find_bone(n))
			_keluar.append(Quaternion.IDENTITY)
			_putar.append(Vector3.ZERO)
			_sisa.append(Vector3.ZERO)
			_sisa_v.append(Vector3.ZERO)
		for s in ["l", "r"]:
			_kaki.append([sk.find_bone("thigh_" + s), sk.find_bone("calf_" + s), sk.find_bone("foot_" + s), sk.find_bone("ball_" + s), false, Vector3.ZERO, Vector3.ZERO, null, Vector3.ZERO])
	_momentum(sk, dt)
	_telapak(sk, dt)

func _momentum(sk: Skeleton3D, dt: float) -> void:
	var mulai := _picu and _siap
	_picu = false
	if mulai:
		_aktif = true
	var luruh := exp(-_w * dt)
	var terbesar := 0.0
	for i in _id.size():
		var q := sk.get_bone_pose_rotation(_id[i])
		var tampil := q
		if _aktif:
			var r := _sisa[i]
			var v := _sisa_v[i]
			if mulai:
				r = _log(_keluar[i] * q.inverse())
				v = _putar[i].limit_length(16.0)
			var g := (v + r * _w) * dt
			v = (v - g * _w) * luruh
			r = (r + g) * luruh
			_sisa[i] = r
			_sisa_v[i] = v
			terbesar = maxf(terbesar, r.length_squared())
			tampil = _exp(r) * q
			sk.set_bone_pose_rotation(_id[i], tampil)
		if _siap:
			_putar[i] = _log(tampil * _keluar[i].inverse()) / dt
		_keluar[i] = tampil
	var p := sk.get_bone_pose_position(_id[0])
	var pt := p
	if _aktif:
		if mulai:
			_pos_sisa = _pos_keluar - p
			_pos_sisa_v = _pos_v.limit_length(2.5)
		var g2 := (_pos_sisa_v + _pos_sisa * _w) * dt
		_pos_sisa_v = (_pos_sisa_v - g2 * _w) * luruh
		_pos_sisa = (_pos_sisa + g2) * luruh
		pt = p + _pos_sisa
		sk.set_bone_pose_position(_id[0], pt)
		if not mulai and terbesar < 0.00002:
			_aktif = false
	_pos_v = (pt - _pos_keluar) / dt if _siap else Vector3.ZERO
	_pos_keluar = pt
	_siap = true

func _telapak(sk: Skeleton3D, dt: float) -> void:
	var G := sk.get_global_transform_interpolated()
	var Gi := G.affine_inverse()
	var tanah := []
	var turun := 0.0
	if tapak and Medan.aktif:
		for k in _kaki:
			var u: Vector3 = G * sk.get_bone_global_pose(k[3]).origin
			var berat := 1.0 - smoothstep(0.07, 0.24, u.y)
			var h := Medan.tinggi(u.x, u.z)
			tanah.append([h * berat, Medan.normal(u.x, u.z), berat])
			turun = minf(turun, h * berat)
		_panggul = lerpf(_panggul, turun, 1.0 - exp(-dt * 14.0))
		var pg := sk.get_bone_global_pose(_id[0])
		pg.origin += Gi.basis * Vector3(0, _panggul, 0)
		sk.set_bone_global_pose(_id[0], pg)
	for i in _kaki.size():
		var k: Array = _kaki[i]
		var ujung := G * sk.get_bone_global_pose(k[3]).origin
		var laju := 99.0
		if k[7] != null:
			laju = Vector2(ujung.x - k[7].x, ujung.z - k[7].z).length() / dt
		k[7] = ujung
		var menapak: bool = tapak and ujung.y < TINGGI_TAPAK
		if k[4]:
			var e: Vector3 = k[5] - ujung
			e.y = 0.0
			if not menapak or e.length() > ULUR or laju > 4.5:
				k[4] = false
			else:
				k[8] = (e - k[6]) / dt
				k[6] = e
		elif menapak and laju < 2.2:
			k[4] = true
			k[8] = Vector3.ZERO
			k[5] = ujung + k[6]
		if not k[4]:
			# setelah terangkat, kaki mengejar klip dengan pegas, meneruskan laju terakhirnya
			var w := 17.0
			var g: Vector3 = (k[8] + k[6] * w) * dt
			var l := exp(-w * dt)
			k[8] = (k[8] - g * w) * l
			k[6] = (k[6] + g) * l
		var geser: Vector3 = k[6]
		if not tanah.is_empty():
			geser.y += tanah[i][0] - _panggul
			var berat: float = tanah[i][2]
			if berat > 0.01:
				# pergelangan memutar telapak sejajar tanah
				var n: Vector3 = (Gi.basis * (tanah[i][1] as Vector3)).normalized()
				var fp := sk.get_bone_global_pose(k[2])
				fp.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, n), berat)) * fp.basis
				sk.set_bone_global_pose(k[2], fp)
		if geser.length_squared() < 0.000004:
			continue
		_ik(sk, k, Gi.basis * geser)

func _ik(sk: Skeleton3D, k: Array, geser: Vector3) -> void:
	var a := sk.get_bone_global_pose(k[0])
	var b := sk.get_bone_global_pose(k[1])
	var c := sk.get_bone_global_pose(k[2])
	var h := a.origin
	var la := h.distance_to(b.origin)
	var lb := b.origin.distance_to(c.origin)
	var u := c.origin + geser - h
	var L := clampf(u.length(), absf(la - lb) + 0.02, (la + lb) * 0.998)
	u = u.normalized()
	var tuju := h + u * L
	var tekuk := b.origin - h
	tekuk -= u * tekuk.dot(u)
	if tekuk.length() < 0.004:
		tekuk = Vector3.BACK - u * u.z
	tekuk = tekuk.normalized()
	var ca := clampf((la * la + L * L - lb * lb) / (2.0 * la * L), -1.0, 1.0)
	var lutut := h + (u * ca + tekuk * sqrt(1.0 - ca * ca)) * la
	var q1 := Quaternion((b.origin - h).normalized(), (lutut - h).normalized())
	var q2 := Quaternion((c.origin - b.origin).normalized(), (tuju - lutut).normalized())
	sk.set_bone_global_pose(k[0], Transform3D(Basis(q1) * a.basis, h))
	sk.set_bone_global_pose(k[1], Transform3D(Basis(q2) * b.basis, lutut))
	sk.set_bone_global_pose(k[2], Transform3D(c.basis, tuju))
