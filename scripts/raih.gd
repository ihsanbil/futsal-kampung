extends SkeletonModifier3D
## Lengan yang bertemu sasarannya. Kiper: menyambut bola yang datang, menepis sambil terbang, mendekapnya di dada.
## Pemain lapangan: satu tangan menahan badan lawan yang menempel, untuk menjaga jarak dan melindungi bola.
## Dihitung paling akhir, di atas klip mana pun, jadi tangan selalu benar-benar bertemu bola.

const GENGGAM := 0.135          # jarak pergelangan dari tengah bola
const LENGAN := 0.545
const ULUR_BAHU := 0.95         # titik lebih jauh dari ini tidak dikejar

var pemain = null
var titik := Vector3.ZERO       # titik dunia yang dituju
var kuat := 0.0                 # 0 lengan mengikuti klip, 1 mengejar titik
var dekap := false              # bola sudah di tangan
var dada := Vector3(0, 1.1, 0.33)       # tempat bola saat didekap, dalam ruang pemain
var tangan := Vector3(-0.2, 0.8, 0.4)   # tempat bola di telapak kanan, dalam ruang pemain
var tahan := [0.0, 0.0]         # pemain lapangan: seberapa kuat tangan kiri dan kanan menahan lawan
var lawan := Vector3.ZERO       # dada lawan yang ditahan
var segar := false              # dada dan tangan masih berlaku (pose sedang dihitung)
var _w := [0.0, 0.0]
var _l := []                    # per lengan: [atas, bawah, telapak, putaran asal telapak, arah jari asal, bahu]
var _sp := -1
var _depan := Vector3.BACK
var _atas := Vector3.UP

func _siapkan(sk: Skeleton3D) -> void:
	_sp = sk.find_bone("spine_03")
	var b := sk.get_bone_global_rest(_sp).basis.orthonormalized().inverse()
	_depan = b * Vector3.BACK
	_atas = b * Vector3.UP
	for s in ["l", "r"]:
		var h := sk.find_bone("hand_" + s)
		var g := sk.get_bone_global_rest(h)
		var jari := (sk.get_bone_global_rest(sk.find_bone("middle_01_" + s)).origin - g.origin).normalized()
		_l.append([sk.find_bone("upperarm_" + s), sk.find_bone("lowerarm_" + s), h, _bingkai(jari, Vector3.DOWN).inverse() * g.basis.orthonormalized()])

## Kerangka dengan sumbu z searah jari dan sumbu y keluar dari telapak.
static func _bingkai(jari: Vector3, telapak: Vector3) -> Basis:
	var y := (telapak - jari * telapak.dot(jari)).normalized()
	return Basis(y.cross(jari), y, jari)

func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or pemain == null:
		return
	if _sp < 0:
		_siapkan(sk)
	if pemain.role != 0:
		_tahan_lawan(sk, dt)
		return
	var G := sk.get_global_transform_interpolated()
	var bd := sk.get_bone_global_pose(_sp)
	var depan := (bd.basis.orthonormalized() * _depan).normalized()
	var atas := (bd.basis.orthonormalized() * _atas).normalized()
	var kiri := atas.cross(depan)
	var b := G.affine_inverse() * titik
	var pusat := bd.origin + atas * 0.1
	for i in 2:
		var sisi := kiri * (1.0 if i == 0 else -1.0)
		var a := sk.get_bone_global_pose(_l[i][0])
		var jauh := a.origin.distance_to(b)
		var tuju: float = kuat * (1.0 if dekap else 1.0 - smoothstep(0.72, ULUR_BAHU, jauh))
		_w[i] = move_toward(_w[i], tuju, dt * (9.0 if tuju > _w[i] else 5.0))
		var w: float = smoothstep(0.0, 1.0, _w[i])
		if w < 0.005:
			continue
		var ke := (b - pusat).normalized()
		# mendekap: telapak di sisi dan bawah bola; menyambut: dua telapak di belakang bola, terbuka
		var asal := (sisi * 0.86 - depan * 0.22 - atas * 0.46 if dekap else sisi * 0.72 - ke * 0.69).normalized()
		var pergelangan := b + asal * GENGGAM - (depan * 0.05 if dekap else ke * 0.05)
		var jari := (depan * 0.75 - sisi * 0.55 + atas * 0.1 if dekap else atas * 0.75 + ke * 0.55 - sisi * 0.2).normalized()
		_lengan(sk, _l[i], pergelangan, _bingkai(jari, -asal) * (_l[i][3] as Basis), (sisi * 0.75 - atas * 0.75 - depan * 0.35).normalized(), w)
	var Pi: Transform3D = (pemain as Node3D).get_global_transform_interpolated().affine_inverse() * G
	dada = Pi * (bd.origin - atas * 0.03 + depan * 0.31)
	var tk := sk.get_bone_global_pose(_l[1][2])
	var bt: Basis = tk.basis.orthonormalized() * (_l[1][3] as Basis).inverse()
	tangan = Pi * (tk.origin + bt.z * 0.09 + bt.y * 0.12)
	segar = true

func _tahan_lawan(sk: Skeleton3D, dt: float) -> void:
	for i in 2:
		_w[i] = move_toward(_w[i], tahan[i], dt * 4.5)
	if _w[0] < 0.005 and _w[1] < 0.005:
		return
	var b := sk.get_global_transform_interpolated().affine_inverse() * lawan
	for i in 2:
		var w: float = smoothstep(0.0, 1.0, _w[i])
		if w < 0.005:
			continue
		var sisi := Vector3(1.0 if i == 0 else -1.0, 0, 0)
		var ke := b - sk.get_bone_global_pose(_l[i][0]).origin
		ke.y = 0.0
		ke = ke.normalized()
		var telapak := ke
		_lengan(sk, _l[i], b - ke * 0.20, _bingkai((Vector3.UP * 0.8 + ke * 0.45).normalized(), telapak) * (_l[i][3] as Basis), (sisi * 0.6 - Vector3.UP * 0.9).normalized(), w)

func _lengan(sk: Skeleton3D, l: Array, tuju: Vector3, telapak: Basis, siku: Vector3, w: float) -> void:
	var a := sk.get_bone_global_pose(l[0])
	var b := sk.get_bone_global_pose(l[1])
	var c := sk.get_bone_global_pose(l[2])
	tuju = c.origin.lerp(tuju, w)
	var la := a.origin.distance_to(b.origin)
	var lb := b.origin.distance_to(c.origin)
	var u := tuju - a.origin
	var L := clampf(u.length(), absf(la - lb) + 0.03, (la + lb) * 0.985)
	u = u.normalized()
	var tekuk := b.origin - a.origin
	tekuk -= u * tekuk.dot(u)
	tekuk = tekuk.normalized().lerp((siku - u * siku.dot(u)).normalized(), w * 0.85).normalized()
	var ca := clampf((la * la + L * L - lb * lb) / (2.0 * la * L), -1.0, 1.0)
	var s := a.origin + (u * ca + tekuk * sqrt(1.0 - ca * ca)) * la
	var t := a.origin + u * L
	var q1 := Quaternion((b.origin - a.origin).normalized(), (s - a.origin).normalized())
	var q2 := Quaternion((c.origin - b.origin).normalized(), (t - s).normalized())
	sk.set_bone_global_pose(l[0], Transform3D(Basis(q1) * a.basis, a.origin))
	sk.set_bone_global_pose(l[1], Transform3D(Basis(q2) * b.basis, s))
	var q := c.basis.orthonormalized().get_rotation_quaternion().slerp(telapak.orthonormalized().get_rotation_quaternion(), w)
	sk.set_bone_global_pose(l[2], Transform3D(Basis(q), t))
