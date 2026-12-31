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
const LANTAI := 0.040
const LUNAK_LANTAI := 0.012     # makin besar makin empuk mendaratnya
const LAYANG := Vector2(0.058, 0.115)      # ujung kaki terendah paling tinggi sekian meter: saat berjalan (selalu ada kaki di lantai), saat berlari
const REDAM_PANTUL := 0.6        # bagian pantulan lari yang diredam, dan mulai setinggi mana ujung kaki terendahnya
const BATAS_PANTUL := 0.070
const LUNAK_PANTUL := 0.010
const REM_TELAPAK := 28.0
const ULUR := 0.3               # sejauh ini kaki boleh tertinggal sebelum dilepas
const REBAH := {0: 0.10, 5: 0.10, 7: 0.095, 11: 0.095, 14: 0.09, 17: 0.09}      # tebal badan saat rebah: panggul, kepala, bahu, pinggul
const EMPUK := 0.008
const TAPAK_TUMPU := 0.045      # tinggi ujung kaki yang sedang menapak
const ULUR_TUMPU := 0.46        # kaki tumpu dilewati badan sejauh ini sebelum dilepas
const TEBAL_BETIS := 0.105
const PUNTIR := Vector2(0.60, 0.90)     # paha terpuntir pada sumbunya: mulai ditahan, paling jauh (radian); sendi pinggul orang sekitar 45 derajat
const RAPI := 0.10              # berdiri dengan kaki melenceng sejauh ini dirapikan dengan satu langkah kecil
const LANGKAH_KECIL := 0.30     # detik

var alas := 0.0                # lantai yang diinjak (gang, trotoar, teras) setinggi ini di atas tanah
var tapak := true               # kunci telapak; dimatikan saat meluncur, terbang, atau grafis ringan
## Menggiring: kaki yang menyentuh bola dituntun sampai benar-benar kena, badan merendah dan berat pindah ke kaki tumpu.
var membumi := false            # lari biasa: kedua kaki tidak boleh lepas dari lantai lebih tinggi daripada pelari sungguhan
var laju_badan := 0.0            # m/s
var ajek := 0.0                  # sedang memakai putaran langkah yang ajek (siklus.gd): layangnya memang begitu, jangan diturunkan
var belok := 0.0                 # laju putar badan, rad/s
var fase := 0.0
var _belok := 0.0
var _belok_v := 0.0
## Menendang sambil bergerak: kaki tumpu mendarat di samping tempat bola akan ditendang, menancap, lalu badan lewat di atasnya.
var tumpu := -1                 # 0 kiri, 1 kanan, -1 tidak sedang menendang
var tumpu_t := 0.0              # detik lagi sampai kaki lain mengenai bola
var laju_dunia := Vector3.ZERO
## Kaki yang menendang: seluruh ayunannya digeser halus sampai lewat tepat di bola, lajunya tetap laju ayunan di klip.
var tendang := -1               # 0 kiri, 1 kanan
var tendang_t := 0.0            # detik lagi mengenai bola
var tendang_cara := "punggung"
var tendang_laju := 1.0         # cepatnya klip diputar
var tendang_jejak := PackedVector3Array()     # jalan ujung kakinya di klip, 30 titik per detik
var _kena := 0.0                # detik di klip saat mengenai bola
var _ke_bola := Vector3.ZERO
var _lepas := false             # bola sudah melesat
var _bola_tadi := Vector3.INF
var _bola_tadi_v := Vector3.INF
var _titik_tumpu := Vector3.INF
var _lama_tumpu := 0.1
var _naik_tumpu := 0.0
var _tinggi_tumpu := Vector2.ZERO     # tinggi dan laju naik kaki tumpu saat mulai melangkah
var _di_tempat := false
var _angkat := 0.0
var _dasar := 0.045
var _pisah := Vector3.ZERO
var _paha := []                 # kebalikan arah diam tulang paha, arah pangkal paha ke lutut saat diam
var _panggul_diam := Basis.IDENTITY
var _pisah_arah := Vector3.LEFT
var _pisah_v := Vector3.ZERO
var _pisah_w := 0.5
var _julur := [[1.0, 0.0], [1.0, 0.0]]      # per kaki: tekukan lutut bingkai lalu (radian), cepatnya lutut meluruskan diri (rad/s)
var giring := 0.0               # 0 tidak membawa bola, 1 membawa bola
var bola := Vector3.ZERO
var merunduk := false           # sedang menguasai bola: badan rendah melindunginya
var napas := 0.25               # 0 tenang, 1 terengah
var _t := randf() * 9.0
## Berdiri atau berjalan pelan: berat badan berpindah dari kaki ke kaki, bahu ikut, lengan setengah tertekuk siap
## menjaga badan. Tanpa ini pemain yang berhenti membawa bola mematung dengan lengan lurus menggantung.
var siaga := 0.0                # 0 sedang berlari atau beraksi, 1 siap penuh di tempat
var kuda := 0.0                 # pemain laga yang menunggu: panggul turun, dada condong, berat badan berpindah lebih lebar
var _kuda := 0.0
var _siaga := 0.0
var _siaga_v := 0.0
var _th := randf() * 20.0
var _dada_diam := Basis.IDENTITY
var jongkok := 0.0              # kiper mengambil bola rendah
var arah := Vector3.BACK        # arah hadap pemain
var colek := []                 # [kiri, kanan], masing-masing [bobot, cara], dari ball.colek()
var _bobot := [[0.0, "punggung", Vector3.ZERO, Vector2.ZERO, false, 0.0, Vector3.ZERO], [0.0, "punggung", Vector3.ZERO, Vector2.ZERO, false, 0.0, Vector3.ZERO]]      # per kaki: bobot, cara, titik di bola, sudut telapak, sedang di bola, laju bobot, laju titik
var _bola_lalu := Vector3.INF
var _bola_laju := Vector3.ZERO
var _bola_sisa := Vector3.ZERO      # bola yang mendadak berganti laju tidak menyentak kaki yang sedang di dekatnya
var _bola_sisa_v := Vector3.ZERO
var _badan := Vector3.ZERO
var _badan_v := Vector3.ZERO
var _id := PackedInt32Array()
var _keluar: Array[Quaternion] = []
var _mentah: Array[Quaternion] = []     # pose klip sebelum dihaluskan, bingkai lalu
var _baru := false                      # klipnya berganti di bingkai lalu
var _pos_mentah := Vector3.ZERO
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
var _kaki := []                 # per kaki: [paha, betis, telapak, ujung, terkunci, titik, geser, posisi lalu, laju geser, lama melenceng, sisa langkah kecil, arah depan paha,
                                #           sisa luncur, laju luncur, titik ujung yang terlihat tadi, lajunya]

## Panggil tepat saat klip diganti. kaku besar berarti pose baru tercapai lebih cepat.
func picu(kaku := 16.0) -> void:
	_picu = true
	_w = kaku

func menumpu(kaki: int, lagi: float) -> void:
	tumpu = kaki
	tumpu_t = lagi
	tendang_t = lagi
	_ke_bola = Vector3.ZERO
	_lepas = false
	_bola_tadi = Vector3.INF
	_bola_tadi_v = Vector3.INF
	_kena = lagi * tendang_laju
	_titik_tumpu = Vector3.INF

## Kaki yang sekian detik lagi berada paling depan terhadap badan: yang baru menapak, atau yang sedang terayun maju.
func kaki_menapak(maju: Vector3, lagi: float) -> int:
	if _kaki.size() < 2:
		return 0
	var nanti := []
	for k in _kaki:
		nanti.append((k[14] as Vector3).dot(maju) + (k[15] as Vector3).dot(maju) * lagi)
	return 0 if nanti[0] >= nanti[1] else 1

## Berapa detik lagi kaki itu sampai di samping badan bagian depan, tempatnya menapak.
func sampai_tapak(kaki: int, maju: Vector3, pusat: Vector3) -> float:
	var k: Array = _kaki[kaki]
	var kurang: float = 0.1 - ((k[14] as Vector3) - pusat).dot(maju)
	return maxf(kurang, 0.0) / clampf(((k[15] as Vector3) - laju_dunia).dot(maju), 4.0, 9.0)

## Letak ujung kaki penendang di klip pada detik itu, di ruang rangka.
func _di_jejak(detik: float) -> Vector3:
	var x := clampf(detik * 30.0, 0.0, tendang_jejak.size() - 1.001)
	return tendang_jejak[int(x)].lerp(tendang_jejak[int(x) + 1], fposmod(x, 1.0))

func _sambut(ujung: Vector3, dt: float, b: Basis) -> Vector3:
	tendang_t -= dt
	if tendang_t < -0.16 or tendang_jejak.size() < 3:
		tendang = -1
		return Vector3.ZERO
	if tendang_t < 0.0:      # bola sudah pergi: sisa geserannya luruh, kaki tidak mengejar bola
		return _ke_bola * (1.0 - smoothstep(0.0, 0.16, -tendang_t))
	var luar := arah.cross(Vector3.UP) * (-1.0 if tendang == 0 else 1.0)
	var kurang := _titik_colek(tendang_cara, luar) - ujung - b * (_di_jejak(_kena) - _di_jejak(_kena - tendang_t * tendang_laju))
	var ke := kurang.limit_length(0.35) * (1.0 - smoothstep(0.6, 1.0, kurang.length()))
	# bola bisa melesat sebingkai dua bingkai sebelum hitungannya habis: kaki meneruskan ayunannya, tidak ikut tertarik bola
	var laju := (bola - _bola_tadi) / dt if _bola_tadi != Vector3.INF else Vector3.INF
	if laju != Vector3.INF and _bola_tadi_v != Vector3.INF and tendang_t < 0.06 and laju.distance_to(_bola_tadi_v) > 4.0:
		_lepas = true
	_bola_tadi = bola
	_bola_tadi_v = laju
	if not _lepas:
		_ke_bola = ke
	return _ke_bola * (1.0 - smoothstep(0.0, 0.11, tendang_t))

func mulai_ulang() -> void:
	tumpu = -1
	tendang = -1
	_siap = false
	_aktif = false
	_picu = false
	_baru = false
	_pisah = Vector3.ZERO
	_pisah_v = Vector3.ZERO
	_julur = [[1.0, 0.0], [1.0, 0.0]]
	for k in _kaki:
		k[4] = false
		k[6] = Vector3.ZERO
		k[8] = Vector3.ZERO
		k[7] = null
		k[9] = 0.0
		k[10] = 0.0

static func _log(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var s := v.length()
	return v * 2.0 if s < 0.0001 else v * (2.0 * atan2(s, q.w) / s)

static func _exp(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion.IDENTITY if a < 0.00001 else Quaternion(v / a, a)

## Kaki yang hampir lurus melambat ke panjang penuhnya, jadi lutut tidak mengunci mendadak.
static func lunak(p: float, maks: float, asal := 0.0) -> float:
	var a := minf(maxf(maks * 0.965, asal), maks - 0.001)
	return p if p < a else a + (maks - a) * (1.0 - exp(-(p - a) / (maks - a)))

func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or dt <= 0.0:
		return
	if _id.is_empty():
		for n in TULANG:
			_id.append(sk.find_bone(n))
			_keluar.append(Quaternion.IDENTITY)
			_mentah.append(Quaternion.IDENTITY)
			_putar.append(Vector3.ZERO)
			_sisa.append(Vector3.ZERO)
			_sisa_v.append(Vector3.ZERO)
		for s in ["l", "r"]:
			_paha.append([sk.get_bone_global_rest(sk.find_bone("thigh_" + s)).basis.orthonormalized().inverse(),
				(sk.get_bone_global_rest(sk.find_bone("calf_" + s)).origin - sk.get_bone_global_rest(sk.find_bone("thigh_" + s)).origin).normalized()])
			_kaki.append([sk.find_bone("thigh_" + s), sk.find_bone("calf_" + s), sk.find_bone("foot_" + s), sk.find_bone("ball_" + s), false, Vector3.ZERO, Vector3.ZERO, null, Vector3.ZERO, 0.0, 0.0,
				sk.get_bone_global_rest(sk.find_bone("thigh_" + s)).basis.orthonormalized().inverse() * Vector3.BACK, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		_panggul_diam = sk.get_bone_global_rest(_id[0]).basis.orthonormalized()
		_dada_diam = sk.get_bone_global_rest(_id[3]).basis.orthonormalized().inverse()
	_momentum(sk, dt)
	for i in 2:
		_puntir(sk, _kaki[i], _paha[i])
		_lutut(sk, _kaki[i], _julur[i], dt)
	_hidupkan(sk, dt)
	_liukkan(sk, dt)
	_rendahkan(sk, dt)
	_telapak(sk, dt)

## Ayunan pelan yang tidak pernah berulang persis: dua gelombang yang iramanya tidak sejalan.
func _ayun(irama: float) -> float:
	return 0.68 * sin(_th * irama * TAU) + 0.32 * sin(_th * irama * 1.71 * TAU + 1.3)

func _hidupkan(sk: Skeleton3D, dt: float) -> void:
	# bobotnya naik turun dengan pegas redam kritis, jadi lengan tidak tersentak saat mulai lari lagi
	var w := 7.0
	var x := _siaga - siaga
	var g := (_siaga_v + x * w) * dt
	var l := exp(-w * dt)
	_siaga_v = (_siaga_v - g * w) * l
	_siaga = siaga + (x + g) * l
	if _siaga < 0.01:
		return
	_th += dt
	var pinggang := sk.get_bone_global_pose(_id[2])
	pinggang.basis = Basis(Vector3.UP, 0.075 * _ayun(0.41) * _siaga) * Basis(Vector3.BACK, 0.030 * _ayun(0.62) * _siaga) * pinggang.basis
	sk.set_bone_global_pose(_id[2], pinggang)
	var dada := sk.get_bone_global_pose(_id[3]).basis.orthonormalized() * _dada_diam
	var maju := dada * Vector3.BACK
	for i in 2:
		var sisi := 1.0 if i == 0 else -1.0
		var bahu: int = _id[7 + 4 * i]
		var siku: int = _id[8 + 4 * i]
		var a := sk.get_bone_global_pose(bahu)
		var b := sk.get_bone_global_pose(siku)
		var c := sk.get_bone_global_pose(_id[9 + 4 * i])
		var atas := (b.origin - a.origin).normalized()
		# hanya lengan yang menggantung dekat badan yang dibuka; yang sudah terangkat dibiarkan
		var buka := (dada.inverse() * atas).x * sisi
		var kurang := clampf((0.52 - buka) / 0.52, 0.0, 1.0) * smoothstep(0.35, 0.8, -atas.y)
		var gerak := _ayun(0.62 if i == 0 else 0.55)
		a.basis = Basis(maju, sisi * (0.24 + 0.05 * gerak) * kurang * _siaga) * a.basis
		sk.set_bone_global_pose(bahu, a)
		b = sk.get_bone_global_pose(siku)
		c = sk.get_bone_global_pose(_id[9 + 4 * i])
		atas = (b.origin - a.origin).normalized()
		var bawah := (c.origin - b.origin).normalized()
		var tekuk := atas.angle_to(bawah)
		var tambah := maxf(0.0, 0.95 + 0.10 * gerak - tekuk) * smoothstep(0.35, 0.8, -atas.y) * _siaga
		var poros := bawah.cross((maju - dada.x * sisi * 0.35).normalized())
		if tambah > 0.005 and poros.length() > 0.1:
			b.basis = Basis(poros.normalized(), tambah) * b.basis
			sk.set_bone_global_pose(siku, b)

## Bahu dan dada memimpin belokan, pinggul menyusul; lengan dan bahu tiap langkah sedikit berbeda, jadi langkah
## yang berulang tidak kelihatan seperti rekaman yang diputar-putar.
func _liukkan(sk: Skeleton3D, dt: float) -> void:
	var w := 9.0
	var tuju := clampf(belok * 0.075, -0.30, 0.30) if membumi else 0.0
	var x := _belok - tuju
	var g := (_belok_v + x * w) * dt
	var l := exp(-w * dt)
	_belok_v = (_belok_v - g * w) * l
	_belok = tuju + (x + g) * l
	if siaga <= 0.0:
		_th += dt
	var r := ajek * 0.9
	if absf(_belok) < 0.002 and r <= 0.01:
		return
	for i in 3:
		var t := sk.get_bone_global_pose(_id[1 + i])
		t.basis = Basis(Vector3.UP, _belok * 0.34 + 0.012 * r * _ayun(0.21 + 0.05 * i)) * Basis(Vector3.BACK, -_belok * 0.10 + 0.010 * r * _ayun(0.17)) \
			* Basis(Vector3.RIGHT, 0.010 * r * _ayun(0.13)) * t.basis
		sk.set_bone_global_pose(_id[1 + i], t)
	if r > 0.01:
		for i in 2:
			var a := sk.get_bone_global_pose(_id[7 + 4 * i])
			a.basis = Basis(Vector3.RIGHT, 0.075 * r * _ayun(0.23 + 0.06 * i)) * Basis(Vector3.BACK, 0.03 * r * _ayun(0.19 + 0.05 * i)) * a.basis
			sk.set_bone_global_pose(_id[7 + 4 * i], a)

## Panggul turun sedikit dan bergeser ke kaki tumpu saat kaki lain mencolek bola; badan condong menjaga bola.
func _rendahkan(sk: Skeleton3D, dt: float) -> void:
	var tuju := Vector3.ZERO
	if giring > 0.0 and colek.size() == 2:
		tuju = Vector3(0.05 * (float(colek[1][0]) - float(colek[0][0])), -0.055 if merunduk else -0.02, 0.0) * giring
	tuju.y -= 0.30 * jongkok
	_kuda = move_toward(_kuda, kuda, dt * 2.2)
	var kd := smoothstep(0.0, 1.0, _kuda)
	tuju += Vector3((0.026 + 0.024 * kd) * _ayun(0.62), -0.016 - 0.052 * kd - (0.010 + 0.010 * kd) * _ayun(1.24), 0.0) * _siaga
	var w := 9.0
	var x := _badan - tuju
	var g := (_badan_v + x * w) * dt
	var l := exp(-w * dt)
	_badan_v = (_badan_v - g * w) * l
	_badan = tuju + (x + g) * l
	if napas > 0.0:
		_t += dt * lerpf(1.6, 4.6, napas)
		var dada := sk.get_bone_global_pose(_id[3])
		dada.basis = Basis(Vector3.RIGHT, sin(_t) * lerpf(0.008, 0.045, napas)) * dada.basis
		sk.set_bone_global_pose(_id[3], dada)
	if _badan.length_squared() < 0.000004 and absf(jongkok) < 0.01:
		_badan = Vector3.ZERO
		return
	var pg := sk.get_bone_global_pose(_id[0])
	pg.origin += _badan
	sk.set_bone_global_pose(_id[0], pg)
	var sp := sk.get_bone_global_pose(_id[1])
	sp.basis = Basis(Vector3.RIGHT, -_badan.y * 1.6 + 0.45 * jongkok + 0.05 * kd * _siaga) * Basis(Vector3.BACK, _badan.x * 1.7) * sp.basis
	sk.set_bone_global_pose(_id[1], sp)

## Titik yang dituju ujung kaki dan putaran telapaknya untuk tiap cara menyentuh bola. luar: arah ke sisi luar kaki.
func _titik_colek(cara: String, luar: Vector3) -> Vector3:
	match cara:
		"dalam":
			return bola - arah * 0.08 + luar * 0.115
		"luar":
			return bola - arah * 0.10 - luar * 0.09
		"sol":
			return bola + Vector3(0, 0.145, 0) + arah * 0.03
		"tumit":      # telapak sudah lewat di atas bola, tumitnya memukul dari depan
			return bola + arah * 0.27 - Vector3(0, 0.05, 0)
	return bola - arah * 0.13 - Vector3(0, 0.03, 0)

func _momentum(sk: Skeleton3D, dt: float) -> void:
	var mulai := _picu and _siap
	_picu = false
	if mulai:
		_aktif = true
	# Bingkai pertama meneruskan laju lama apa adanya. Laju klip baru baru diketahui sebingkai kemudian, dan yang
	# diluruhkan hanya selisihnya; kalau laju lama dipakai utuh, kaki berayun dua kali lipat dan pemain tampak melompat.
	var ukur := _baru and not mulai
	var luruh := exp(-_w * dt)
	var terbesar := 0.0
	for i in _id.size():
		var q := sk.get_bone_pose_rotation(_id[i])
		var tampil := q
		if _aktif:
			var r := _sisa[i]
			var v := _sisa_v[i]
			if mulai:
				r = _log(_exp(_putar[i].limit_length(30.0) * dt) * _keluar[i] * q.inverse())
				v = Vector3.ZERO
			else:
				if ukur:
					v = (_putar[i] - _log(q * _mentah[i].inverse()) / dt).limit_length(20.0)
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
		_mentah[i] = q
	var p := sk.get_bone_pose_position(_id[0])
	var pt := p
	if _aktif:
		if mulai:
			_pos_sisa = _pos_keluar + _pos_v.limit_length(2.5) * dt - p
			_pos_sisa_v = Vector3.ZERO
		else:
			if ukur:
				_pos_sisa_v = (_pos_v - (p - _pos_mentah) / dt).limit_length(2.0)
			var g2 := (_pos_sisa_v + _pos_sisa * _w) * dt
			_pos_sisa_v = (_pos_sisa_v - g2 * _w) * luruh
			_pos_sisa = (_pos_sisa + g2) * luruh
		pt = p + _pos_sisa
		sk.set_bone_pose_position(_id[0], pt)
		if not mulai and not ukur and terbesar < 0.00002:
			_aktif = false
	_pos_v = (pt - _pos_keluar) / dt if _siap else Vector3.ZERO
	_pos_keluar = pt
	_pos_mentah = p
	_baru = mulai
	_siap = true

## Badan yang jatuh berhenti di lantai: laju jatuhnya tidak membawa bahu, pinggul, atau kepala menembusnya.
func _tahan_lantai(sk: Skeleton3D) -> void:
	var pg := sk.get_bone_global_pose(_id[0])
	if pg.origin.y > 0.7:
		return
	var kurang := -1.0
	for i in REBAH:
		kurang = maxf(kurang, REBAH[i] - sk.get_bone_global_pose(_id[i]).origin.y)
	if kurang < -4.0 * EMPUK:
		return
	pg.origin.y += EMPUK * log(1.0 + exp(kurang / EMPUK))      # mulai menahan sedikit sebelum menyentuh
	sk.set_bone_global_pose(_id[0], pg)

func _telapak(sk: Skeleton3D, dt: float) -> void:
	var G := sk.get_global_transform_interpolated()
	G.origin.y -= alas
	var Gi := G.affine_inverse()
	var tanah := []
	var turun := 0.0
	var badan := G.basis * _badan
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
	var lebih := 0.0
	if membumi:
		# kaki yang sedang dituntun ke bola tidak dihitung: yang harus dekat lantai adalah kaki tumpunya
		var rendah := 9.0
		for i in 2:
			# badan yang merunduk (_badan) tidak menurunkan telapak, jadi tidak boleh ikut terhitung di sini
			rendah = minf(rendah, (G * sk.get_bone_global_pose(_kaki[i][3]).origin).y - badan.y + 0.3 * float(_bobot[i][0]))
		# titik terendah beberapa langkah terakhir: kalau kaki tumpu pun tidak pernah sampai lantai, seluruh badan diturunkan
		_dasar = minf(rendah, _dasar + 0.06 * dt)
		lebih = maxf(clampf(rendah - lerpf(LAYANG.x, LAYANG.y, smoothstep(2.2, 4.6, laju_badan)), 0.0, 0.22), clampf(_dasar - TAPAK_TUMPU - 0.006, 0.0, 0.08)) * (1.0 - ajek)
		# langkah ajek hanya diredam: badan tidak memantul tinggi, tetapi tetap ada saat melayangnya
		lebih += ajek * REDAM_PANTUL * LUNAK_PANTUL * log(1.0 + exp((minf(rendah, 0.3) - BATAS_PANTUL) / LUNAK_PANTUL))
	else:
		_dasar = TAPAK_TUMPU
	_angkat = lerpf(_angkat, lebih, 1.0 - exp(-dt * (34.0 if lebih > _angkat else lerpf(14.0, 34.0, ajek))))
	if _angkat > 0.002:
		var pl := sk.get_bone_global_pose(_id[0])
		pl.origin -= Gi.basis * Vector3(0, _angkat, 0)
		sk.set_bone_global_pose(_id[0], pl)
	_tahan_lantai(sk)
	_ikuti_bola(dt)
	for i in _kaki.size():
		var k: Array = _kaki[i]
		var ujung := G * sk.get_bone_global_pose(k[3]).origin
		var laju := 99.0
		if k[7] != null:
			laju = Vector2(ujung.x - badan.x - k[7].x, ujung.z - badan.z - k[7].z).length() / dt
		k[7] = ujung - badan
		# bobotnya dihaluskan: fase langkah bisa meloncat saat pindah potongan gerak
		var cw: float = colek[i][0] * giring if giring > 0.0 and colek.size() == 2 else 0.0
		var lalu: Array = _bobot[i]
		if cw > 0.0:
			lalu[1] = colek[i][1]
		# naik turunnya punya kelembaman, jadi kaki yang mulai dituntun atau dilepas tidak tersentak
		var wb := 60.0 if tendang >= 0 else 38.0
		var xb: float = lalu[0] - cw
		var gb: float = (float(lalu[5]) + xb * wb) * dt
		lalu[5] = clampf((float(lalu[5]) - gb * wb) * exp(-wb * dt), -15.0 if tendang >= 0 else -7.0, 7.5)
		cw = clampf(lalu[0] + float(lalu[5]) * dt, 0.0, 1.0)
		if cw < 0.004 and float(lalu[5]) <= 0.0:
			cw = 0.0
			lalu[5] = 0.0
		lalu[0] = cw
		ujung -= badan      # kaki tetap di tempatnya walau panggul digeser
		var tancap := i == tumpu and _tancap(k, ujung, dt)
		var menapak: bool = tapak and ujung.y < TINGGI_TAPAK and cw < 0.05
		if tancap:
			k[4] = true
			k[9] = 0.0
			k[10] = 0.0
			k[12] = Vector3.ZERO
			k[13] = Vector3.ZERO
			k[5] = ujung + k[6]
		elif k[4]:
			# mendarat: sisa laju kaki diredam pegas dalam beberapa sentimeter, bukan dihentikan seketika
			var gl: Vector3 = (k[13] + k[12] * REM_TELAPAK) * dt
			var ll := exp(-REM_TELAPAK * dt)
			k[13] = (k[13] - gl * REM_TELAPAK) * ll
			k[12] = (k[12] + gl) * ll
			var e: Vector3 = k[5] + k[12] - ujung
			e.y = 0.0
			k[9] = k[9] + dt if e.length() > RAPI and laju < 0.5 else 0.0
			if k[9] > 0.12 and (_kaki[1 - i] as Array)[10] <= 0.0:
				k[4] = false
				k[8] = Vector3.ZERO
				k[9] = 0.0
				k[10] = LANGKAH_KECIL
			elif not menapak or e.length() > ULUR or laju > 4.5:
				k[4] = false
			else:
				k[8] = (e - k[6]) / dt
				k[6] = e
		elif menapak and laju < 2.2 and k[10] <= 0.0:
			k[4] = true
			k[8] = Vector3.ZERO
			k[13] = (ujung + k[6] - (k[14] as Vector3)) / dt
			k[13].y = 0.0
			k[13] = (k[13] as Vector3).limit_length(6.0)
			k[12] = (k[13] as Vector3) * (-0.6 / REM_TELAPAK)      # berhenti di depan, bukan maju lalu tertarik balik
			k[5] = ujung + k[6] - k[12]
		if not k[4]:
			# setelah terangkat, kaki mengejar klip dengan pegas, meneruskan laju terakhirnya
			var w := 17.0
			var g: Vector3 = (k[8] + k[6] * w) * dt
			var l := exp(-w * dt)
			k[8] = (k[8] - g * w) * l
			k[6] = (k[6] + g) * l
		k[15] = (ujung + k[6] - k[14]) / dt
		k[14] = ujung + k[6]
		var geser: Vector3 = k[6]
		if k[10] > 0.0:
			k[10] -= dt
			geser.y += 0.06 * pow(sin(PI * clampf(k[10] / LANGKAH_KECIL, 0.0, 1.0)), 2.0)
		if tancap and tumpu_t > 0.0:
			geser.y += _naik_tumpu * pow(sin(PI * clampf(tumpu_t / _lama_tumpu, 0.0, 1.0)), 2.0)
		if tapak and ujung.y < LANTAI + 0.05:      # peralihan antarpotongan gerak bisa mendorong ujung kaki menembus lantai
			geser.y += LUNAK_LANTAI * log(1.0 + exp((LANTAI - ujung.y) / LUNAK_LANTAI))
		if not tanah.is_empty():
			geser.y += tanah[i][0] - _panggul
			var berat: float = tanah[i][2]
			if berat > 0.01:
				# pergelangan memutar telapak sejajar tanah
				var n: Vector3 = (Gi.basis * (tanah[i][1] as Vector3)).normalized()
				var fp := sk.get_bone_global_pose(k[2])
				fp.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, n), berat)) * fp.basis
				sk.set_bone_global_pose(k[2], fp)
		if cw > 0.01:
			var luar := arah.cross(Vector3.UP) * (-1.0 if i == 0 else 1.0)
			var cara: String = lalu[1]
			# bagian kaki yang dipakai bisa berganti selagi kaki masih di bola: titiknya bergeser, tidak meloncat
			var titik := _titik_colek(cara, luar) - bola
			var sudut: Vector2 = {"dalam": Vector2(0.75, -0.1), "luar": Vector2(-0.5, 0.25), "sol": Vector2(0.0, -0.3)}.get(cara, Vector2(0.0, 0.35))
			var alih := 1.0 - exp(-dt * 24.0) if lalu[4] else 1.0
			if lalu[4]:
				var xt: Vector3 = lalu[2] - titik
				var gt: Vector3 = (lalu[6] + xt * 26.0) * dt
				lalu[6] = (lalu[6] - gt * 26.0) * exp(-26.0 * dt)
				lalu[2] = titik + (xt + gt) * exp(-26.0 * dt)
			else:
				lalu[2] = titik
				lalu[6] = Vector3.ZERO
			lalu[3] = (lalu[3] as Vector2).lerp(sudut, alih)
			lalu[4] = true
			sudut = lalu[3]
			var ke: Vector3 = bola + _bola_sisa + lalu[2] - ujung
			ke = ke.limit_length(0.42 if cara == "sol" else 0.30)
			geser = geser.lerp(ke, cw)
			var fp2 := sk.get_bone_global_pose(k[2])
			fp2.basis = Basis(Vector3.UP, sudut.x * cw * (1.0 if i == 0 else -1.0)) * Basis(Vector3.RIGHT, sudut.y * cw) * fp2.basis
			sk.set_bone_global_pose(k[2], fp2)
		else:
			lalu[4] = false
		if i == tendang:
			geser += _sambut(ujung, dt, G.basis)
		geser -= badan
		if geser.length_squared() < 0.000004:
			continue
		_ik(sk, k, Gi.basis * geser, cw)
	if tapak:
		_pisahkan(sk, dt)

func _ikuti_bola(dt: float) -> void:
	if giring <= 0.0 or _bola_lalu == Vector3.INF or bola.distance_to(_bola_lalu) > 0.6:
		_bola_lalu = bola if giring > 0.0 else Vector3.INF
		_bola_laju = laju_dunia
		_bola_sisa = Vector3.ZERO
		_bola_sisa_v = Vector3.ZERO
		return
	var v := (bola - _bola_lalu) / dt
	var beda := v - _bola_laju
	if beda.length() > 1.0:
		_bola_sisa_v -= beda * (1.0 - 1.0 / beda.length())
	_bola_lalu = bola
	_bola_laju = v
	var w := 15.0
	var g := (_bola_sisa_v + _bola_sisa * w) * dt
	var l := exp(-w * dt)
	_bola_sisa_v = (_bola_sisa_v - g * w) * l
	_bola_sisa = ((_bola_sisa + g) * l).limit_length(0.25)

## Betis kiri dan kanan tidak saling menembus saat melangkah menyilang: kaki yang sedang di udara lewat di sampingnya.
func _pisahkan(sk: Skeleton3D, dt: float) -> void:
	var a: Array = _kaki[0]
	var b: Array = _kaki[1]
	var la := sk.get_bone_global_pose(a[1]).origin
	var pa := sk.get_bone_global_pose(a[2]).origin
	var lb := sk.get_bone_global_pose(b[1]).origin
	var pb := sk.get_bone_global_pose(b[2]).origin
	var dekat := Geometry3D.get_closest_points_between_segments(la, pa, lb, pb)
	var d := dekat[1] - dekat[0]
	d.y = 0.0
	var tuju := Vector3.ZERO
	var kurang := TEBAL_BETIS - d.length()
	if kurang > -0.05:
		if kurang > 0.0:
			_pisah_arah = (d + _pisah_arah * 0.05).normalized()      # arahnya bertahan saat kedua betis tepat berimpit
		else:
			_pisah_arah = d.normalized()
		tuju = _pisah_arah * 0.012 * log(1.0 + exp(kurang / 0.012))
	elif d.length() < 0.4:
		_pisah_arah = d.normalized()
	var w := 34.0
	var x := _pisah - tuju
	var g := (_pisah_v + x * w) * dt
	var l := exp(-w * dt)
	_pisah_v = (_pisah_v - g * w) * l
	_pisah = tuju + (x + g) * l
	# yang menapak tetap di tempat, yang melayang menyingkir
	_pisah_w = lerpf(_pisah_w, 0.5 if a[4] == b[4] else (1.0 if a[4] else 0.0), 1.0 - exp(-dt * 20.0))
	if _pisah.length_squared() < 0.000009:
		return
	var ta := clampf((dekat[0] - la).length() / maxf(la.distance_to(pa), 0.01), 0.5, 1.0)
	var tb := clampf((dekat[1] - lb).length() / maxf(lb.distance_to(pb), 0.01), 0.5, 1.0)
	_ik(sk, a, -_pisah * (1.0 - _pisah_w) / ta)
	_ik(sk, b, _pisah * _pisah_w / tb)

## Kaki tumpu saat menendang. Hasil false berarti sudah dilepas dan kembali mengikuti langkah biasa.
func _tancap(k: Array, ujung: Vector3, dt: float) -> bool:
	tumpu_t -= dt
	var v := Vector3(laju_dunia.x, 0, laju_dunia.z)
	var nanti := ujung + (v * maxf(tumpu_t, 0.0)).limit_length(0.42)
	if not tapak:
		tumpu = -1
		return false
	if _titik_tumpu == Vector3.INF:
		_titik_tumpu = nanti
		_lama_tumpu = maxf(tumpu_t, 0.05)
		var kini: Vector3 = k[14]
		var sisa := kini - nanti
		sisa.y = 0.0
		_di_tempat = kini.y < TINGGI_TAPAK and sisa.length() < 0.3      # sudah menapak di tempat yang pantas: tidak usah melangkah lagi
		if _di_tempat:
			_titik_tumpu = kini
		_naik_tumpu = 0.0 if _di_tempat else clampf(sisa.length() * 0.2, 0.0, 0.07)
		_tinggi_tumpu = Vector2(kini.y, clampf((k[15] as Vector3).y, -4.0, 1.0))
	elif tumpu_t > 0.05 and not _di_tempat:
		_titik_tumpu = _titik_tumpu.lerp(nanti, 1.0 - exp(-dt * 20.0))
	var e := _titik_tumpu - ujung
	e.y = 0.0
	if e.length() > 0.5 and tumpu_t < 0.05 or tumpu_t < 0.0 and (e.length() > ULUR_TUMPU or tumpu_t < -0.22):
		tumpu = -1
		k[4] = false
		var ek: Vector3 = (e - (k[6] as Vector3) * Vector3(1, 0, 1)) / dt      # telapaknya masih diam: mulai bergerak dari diam
		k[8] = ek.limit_length(8.0) if tumpu_t < 0.0 else -v
		k[10] = LANGKAH_KECIL * 0.7      # terangkat, tidak diseret
		return false
	# di ruang lapangan: titik yang terlihat tadi mendekati titik tumpunya lalu diam
	var x: Vector3 = k[14] - _titik_tumpu
	x.y = 0.0
	var u: Vector3 = k[15]
	u.y = 0.0
	var w := 42.0
	var g := (u.limit_length(9.0) + x * w) * dt
	k[6] = (x + g) * exp(-w * dt) + e
	# turunnya juga dituntun: tepat menyentuh lantai saat kaki lain mengenai bola, dari setinggi apa pun ia terayun
	var s := clampf(1.0 - tumpu_t / _lama_tumpu, 0.0, 1.0)
	var y := lerpf(_tinggi_tumpu.x + _tinggi_tumpu.y * _lama_tumpu * s * (1.0 - s), TAPAK_TUMPU, s * s * (3.0 - 2.0 * s))
	k[6].y = minf(y - ujung.y, 0.0)
	k[8] = Vector3.ZERO
	return true

## Paha tidak terpuntir melewati sendi pinggulnya. Telapak tetap di tempat dan arahnya, lututnya yang kembali menghadap wajar.
func _puntir(sk: Skeleton3D, k: Array, diam: Array) -> void:
	var a := sk.get_bone_global_pose(k[0])
	var pg := sk.get_bone_global_pose(_id[0]).basis.orthonormalized() * _panggul_diam.inverse()
	var q := (pg.inverse() * a.basis.orthonormalized() * (diam[0] as Basis)).get_rotation_quaternion()
	var d: Vector3 = diam[1]
	var p := wrapf(2.0 * atan2(q.x * d.x + q.y * d.y + q.z * d.z, q.w), -PI, PI)
	if absf(p) <= PUNTIR.x:
		return
	var ruang := PUNTIR.y - PUNTIR.x
	var jadi := signf(p) * (PUNTIR.x + ruang * (1.0 - exp((PUNTIR.x - absf(p)) / ruang)))
	var ayun := (q * Quaternion(d, p).inverse()).get_angle()      # kaki terangkat lewat kepala (salto): sumbunya tidak bermakna lagi
	var putar := (jadi - p) * (1.0 - smoothstep(1.7, 2.3, minf(ayun, TAU - ayun)))
	var c := sk.get_bone_global_pose(k[2])
	var t := (sk.get_bone_global_pose(k[1]).origin - a.origin).normalized()
	sk.set_bone_global_pose(k[0], Transform3D(Basis(t, putar) * a.basis, a.origin))
	var baru := sk.get_bone_global_pose(k[2])
	sk.set_bone_global_pose(k[2], Transform3D(c.basis, baru.origin))
	_ik(sk, k, c.origin - baru.origin)

## Lutut tidak boleh menekuk ke belakang. Batasnya lunak supaya kaki lurus dengan halus, bukan berhenti mendadak.
## Makin cepat kaki dijulurkan, makin awal lutut menahannya, seperti otot paha belakang mengerem ayunan.
func _lutut(sk: Skeleton3D, k: Array, julur: Array, dt: float) -> void:
	var a := sk.get_bone_global_pose(k[0])
	var b := sk.get_bone_global_pose(k[1])
	var t := (b.origin - a.origin).normalized()
	var v := (sk.get_bone_global_pose(k[2]).origin - b.origin).normalized()
	var f := a.basis.orthonormalized() * (k[11] as Vector3)
	f = (f - t * f.dot(t)).normalized()
	var tekuk := atan2(-v.dot(f), v.dot(t))
	julur[1] = lerpf(julur[1], maxf(0.0, (float(julur[0]) - tekuk) / dt), 1.0 - exp(-dt * 30.0))
	julur[0] = tekuk
	if tekuk > 1.2:
		return
	var empuk := lerpf(0.05, 0.17, smoothstep(2.0, 12.0, julur[1]))
	var tambah := empuk * log(1.0 + exp((0.07 - tekuk) / empuk))
	b.basis = Basis(t.cross(f).normalized(), -tambah) * b.basis
	sk.set_bone_global_pose(k[1], b)

func _ik(sk: Skeleton3D, k: Array, geser: Vector3, bantu := 0.0) -> void:
	var a := sk.get_bone_global_pose(k[0])
	var b := sk.get_bone_global_pose(k[1])
	var c := sk.get_bone_global_pose(k[2])
	var h := a.origin
	var la := h.distance_to(b.origin)
	var lb := b.origin.distance_to(c.origin)
	var u := c.origin + geser - h
	var L := maxf(absf(la - lb) + 0.02, lunak(u.length(), (la + lb) * 0.998, h.distance_to(c.origin)))
	u = u.normalized()
	var tuju := h + u * L
	# bidang lutut ikut berputar bersama kakinya, jadi arah lutut tidak pernah terbalik
	var asal := (c.origin - h).normalized()
	var tekuk := b.origin - h
	tekuk -= asal * tekuk.dot(asal)
	if asal.dot(u) > -0.99:
		tekuk = Quaternion(asal, u) * tekuk
	if bantu > 0.0:      # kaki yang diangkat ke bola selalu menekuk ke depan badan
		tekuk += (Vector3.BACK - u * u.z) * 0.35 * bantu
	tekuk = tekuk.normalized()
	var ca := clampf((la * la + L * L - lb * lb) / (2.0 * la * L), -1.0, 1.0)
	var lutut := h + (u * ca + tekuk * sqrt(1.0 - ca * ca)) * la
	var q1 := Quaternion((b.origin - h).normalized(), (lutut - h).normalized())
	var q2 := Quaternion((c.origin - b.origin).normalized(), (tuju - lutut).normalized())
	sk.set_bone_global_pose(k[0], Transform3D(Basis(q1) * a.basis, h))
	sk.set_bone_global_pose(k[1], Transform3D(Basis(q2) * b.basis, lutut))
	sk.set_bone_global_pose(k[2], Transform3D(c.basis, tuju))
