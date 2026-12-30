extends SkeletonModifier3D
## Badan di atas sepeda: panggul di sadel, telapak kaki di pedal, tangan di setang. Dihitung tiap bingkai dari letak
## engkol dan setang yang sebenarnya, jadi kaki tidak pernah lepas dari pedal walau setangnya berbelok.
## influence 0..1 meleburkannya dengan berdiri biasa saat naik dan turun.

var sepeda = null               # sepeda.gd
var ayun := 0.0                 # 0 duduk, 1 berdiri di pedal (ngebut)
var _r := {}                    # tulang -> letak istirahatnya di ruang kerangka
var _i := {}
var _jari := {}                 # arah jari saat istirahat
var _paha := 0.0
var _betis := 0.0
var _atas := 0.0
var _bawah := 0.0
const TULANG := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r",
	"hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]

func _siapkan(sk: Skeleton3D) -> void:
	for n in TULANG:
		_i[n] = sk.find_bone(n)
		_r[n] = sk.get_bone_global_rest(_i[n])
	for s in ["l", "r"]:
		_jari[s] = (sk.get_bone_global_rest(sk.find_bone("middle_01_" + s)).origin - _r["hand_" + s].origin).normalized()
	_paha = _r["thigh_l"].origin.distance_to(_r["calf_l"].origin)
	_betis = _r["calf_l"].origin.distance_to(_r["foot_l"].origin)
	_atas = _r["upperarm_l"].origin.distance_to(_r["lowerarm_l"].origin)
	_bawah = _r["lowerarm_l"].origin.distance_to(_r["hand_l"].origin)

static func _bingkai(d: Vector3, pole: Vector3) -> Basis:
	var y := d.normalized()
	var z := (pole - y * y.dot(pole)).normalized()
	return Basis(y.cross(z), y, z)

func _ruas(n: String, anak: String, d: Vector3, pole: Vector3, o: Vector3) -> Transform3D:
	return Transform3D(_bingkai(d, pole) * _bingkai(_r[anak].origin - _r[n].origin, Vector3.BACK).inverse() * _r[n].basis, o)

## Dua ruas menjangkau satu titik; pole = arah lutut atau siku. Mengembalikan [arah ruas atas, arah ruas bawah, titik ujungnya].
static func _jangkau(dari: Vector3, ke: Vector3, a: float, b: float, pole: Vector3) -> Array:
	var v := ke - dari
	var L := clampf(v.length(), absf(a - b) + 0.02, (a + b) * 0.998)
	var u := v.normalized()
	var p := (pole - u * pole.dot(u)).normalized()
	var c := clampf((a * a + L * L - b * b) / (2.0 * a * L), -1.0, 1.0)
	var d1 := u * c + p * sqrt(1.0 - c * c)
	var ujung := dari + u * L
	return [d1, (ujung - dari - d1 * a).normalized(), ujung]

func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or sepeda == null or sepeda.orang == null:
		return
	if _r.is_empty():
		_siapkan(sk)
	var G := {}
	var sudut: float = sepeda.engkol
	var kayuh: float = sepeda.tenaga_kayuh
	ayun = lerpf(ayun, sepeda.berdiri, 1.0 - exp(-dt * 5.0))
	var K: Transform3D = sepeda.ke_kerangka()      # ruang sepeda (x depan) ke ruang kerangka (z depan)
	var naik_turun := sin(sudut * 2.0) * 0.004 * kayuh
	var goyang := sin(sudut) * (0.03 + 0.10 * ayun) * kayuh
	var duduk: Vector3 = sepeda.tempat_duduk().lerp(Vector3(-0.10, 1.06 + 0.03 * absf(cos(sudut)) * kayuh, goyang * 0.55), ayun)
	var condong: float = sepeda.condong() + 0.22 * ayun
	var pel := Basis(Vector3.UP, sin(sudut) * 0.05 * kayuh) * Basis(Vector3.RIGHT, condong * 0.42) * Basis(Vector3.BACK, goyang * 0.6)
	var pinggul: Vector3 = (_r["thigh_l"].origin + _r["thigh_r"].origin) * 0.5
	var o: Vector3 = K * (duduk + Vector3(0, naik_turun + 0.075, 0))
	G["pelvis"] = Transform3D(pel * _r["pelvis"].basis, o - pel * (pinggul - _r["pelvis"].origin))
	var lalu := "pelvis"
	var b := pel
	var f := [0.30, 0.66, 1.0]
	for i in 3:
		var n: String = ["spine_01", "spine_02", "spine_03"][i]
		var ox: Vector3 = G[lalu].origin + b * (_r[n].origin - _r[lalu].origin)
		b = pel * Basis(Vector3.RIGHT, condong * 0.62 * f[i]) * Basis(Vector3.BACK, -goyang * 0.75 * f[i]) * Basis(Vector3.UP, -sin(sudut) * 0.05 * kayuh * f[i])
		G[n] = Transform3D(b * _r[n].basis, ox)
		lalu = n
	var dada: Vector3 = G["spine_03"].origin
	# kepala tetap tegak memandang jalan, sedikit ke arah belokan
	var lirik := Basis(Vector3.UP, clampf(sepeda.stang * 0.9, -0.5, 0.5))
	var leher := b.slerp(lirik, 0.55)
	var kep := lirik * Basis(Vector3.RIGHT, 0.10 * ayun)
	var lo: Vector3 = dada + b * (_r["neck_01"].origin - _r["spine_03"].origin)
	G["neck_01"] = Transform3D(leher * _r["neck_01"].basis, lo)
	G["Head"] = Transform3D(kep * _r["Head"].basis, lo + leher * (_r["Head"].origin - _r["neck_01"].origin))
	for s in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		# lengan: telapak menggenggam ujung setang
		var pegang: Vector3 = K * sepeda.gagang(-sg)
		var jari: Vector3 = (K.basis.orthonormalized() * Basis(Vector3.UP, sepeda.stang) * sepeda.arah_jari(-sg)).normalized()
		var cb := b * Basis(Vector3.UP, -sg * 0.10)
		var co: Vector3 = dada + b * (_r["clavicle_" + s].origin - _r["spine_03"].origin)
		G["clavicle_" + s] = Transform3D(cb * _r["clavicle_" + s].basis, co)
		var bahu: Vector3 = co + cb * (_r["upperarm_" + s].origin - _r["clavicle_" + s].origin)
		var sk_ := K.basis.get_scale().x
		var ke: Vector3 = pegang - jari * 0.098 * sk_ + Vector3.UP * 0.034 * sk_
		var t := _jangkau(bahu, ke, _atas, _bawah, Vector3(sg * 0.75, -0.55, -0.45))
		var tekuk: Vector3 = (Vector3(-sg * 0.35, 0.35, 1.0)).normalized()      # sisi depan lengan: lipat siku menghadap depan
		G["upperarm_" + s] = _ruas("upperarm_" + s, "lowerarm_" + s, t[0], tekuk, bahu)
		G["lowerarm_" + s] = _ruas("lowerarm_" + s, "hand_" + s, t[1], tekuk, bahu + t[0] * _atas)
		var tb := _bingkai(jari, Vector3(-sg, 0, 0)) * _bingkai(_jari[s], Vector3.BACK).inverse()      # punggung tangan di atas, jempol ke dalam
		G["hand_" + s] = Transform3D(tb * _r["hand_" + s].basis, t[2])
		# kaki: bola kaki di pedal, tumit turun naik mengikuti putaran
		var a := sudut + (PI if s == "l" else 0.0)
		var pedal: Vector3 = K * sepeda.pedal(-sg)
		var jinjit: float = 0.20 - 0.24 * cos(a - 0.5) if sepeda.berpedal() else 0.0
		var kb := Basis(Vector3.UP, sg * 0.10) * Basis(Vector3.RIGHT, jinjit)
		var perg: Vector3 = pedal + Vector3.UP * 0.045 * sk_ + kb * (_r["foot_" + s].origin - _r["ball_" + s].origin)
		var ph: Vector3 = o + pel * (_r["thigh_" + s].origin - pinggul)
		var kk := _jangkau(ph, perg, _paha, _betis, Vector3(sg * 0.10, 0.25, 1.0))
		var depan := Vector3(sg * 0.10, 0.0, 1.0)
		var d1: Vector3 = kk[0]
		var d2: Vector3 = kk[1]
		var p1 := (depan - d1 * depan.dot(d1)).normalized() if absf(d1.z) < 0.97 else Vector3.UP
		var p2 := (p1 * d1.dot(d2) - d1 * p1.dot(d2)).normalized()
		G["thigh_" + s] = _ruas("thigh_" + s, "calf_" + s, d1, p1, ph)
		G["calf_" + s] = _ruas("calf_" + s, "foot_" + s, d2, p2, ph + d1 * _paha)
		G["foot_" + s] = Transform3D(kb * _r["foot_" + s].basis, kk[2])
		G["ball_" + s] = Transform3D(kb * Basis(Vector3.RIGHT, -maxf(0.0, jinjit) * 0.6) * _r["ball_" + s].basis, kk[2] + kb * (_r["ball_" + s].origin - _r["foot_" + s].origin))
	for n in TULANG:
		sk.set_bone_global_pose(_i[n], G[n])
