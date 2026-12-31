extends SkeletonModifier3D
## Lengan yang bertemu sasarannya. Kiper: menyambut bola yang datang, menepis sambil terbang, mendekapnya di dada.
## Pemain lapangan: satu tangan menahan badan lawan yang menempel, untuk menjaga jarak dan melindungi bola.
## Dihitung paling akhir, di atas klip mana pun, jadi tangan selalu benar-benar bertemu bola.

const GENGGAM := 0.135          # jarak pergelangan dari tengah bola
const LENGAN := 0.545
const Lembut = preload("res://scripts/lembut.gd")
const PEGAS := 20.0
const TEKUK := 0.8              # tekukan pergelangan paling besar (radian): menyambut dan menahan lawan
const TEKUK_TERBANG := 0.4
const TEKUK_PELUK := 1.1
const LURUS := 0.92             # lengan kiper yang terbang paling pendek sekian dari panjang penuhnya
const PUNTIR := 1.25            # telapak berputar terhadap lengan bawah
const LANTAI := 0.06            # siku dan telapak kiper yang rebah paling rendah setinggi ini
const ANCANG := 0.28            # siku kiper yang jatuh mulai diputar naik dari ketinggian ini di atas lantai
const ULUR_BAHU := 0.95         # titik lebih jauh dari ini tidak dikejar

var pemain = null
var titik := Vector3.ZERO       # titik dunia yang dituju
var kuat := 0.0                 # 0 lengan mengikuti klip, 1 mengejar titik
var terbang_t := 0.0            # sedang terbang: dua tangan sama-sama menjulur ke bola walau belum terjangkau
var lepas := false              # bola sudah lewat atau tertepis dalam terbang ini
var _ingat := Vector3.ZERO
var _ingat_t := 0.0
var kurang := 0.0               # bola akan lolos sejauh ini (meter): ujung tangan tidak sampai
var sigap := false              # klip menangkap sedang jalan: lengannya bergerak cepat, jadi tangan tidak boleh tertinggal
var dekap := false              # bola sudah di tangan
var dada := Vector3(0, 1.1, 0.33)       # tempat bola saat didekap, dalam ruang pemain
var tangan := Vector3(-0.2, 0.8, 0.4)   # tempat bola di telapak kanan, dalam ruang pemain
var tahan := [0.0, 0.0]         # pemain lapangan: seberapa kuat tangan kiri dan kanan menahan lawan
var lawan := Vector3.ZERO       # dada lawan yang ditahan
var segar := false              # dada dan tangan masih berlaku (pose sedang dihitung)
var _w := [0.0, 0.0]
var _l := []                    # per lengan: [atas, bawah, telapak, bingkai telapak, putaran asal telapak, arah jari asal, engsel siku di ruang lengan atas]
var _sp := -1
var _depan := Vector3.BACK
var _atas := Vector3.UP

var _lawan := Vector3.ZERO
var _mati := true
var _rengkuh := 0.0             # 0 telapak terbuka menyambut, 1 memeluk bola
const LONCAT := 0.2              # radian per bingkai kuadrat: perubahan laju sendi di atas ini adalah loncatan pose, bukan gerak
var _b_lalu := Vector3.INF      # sasaran bingkai lalu di ruang badan, dan sisa lompatannya
var _b_sisa := Vector3.ZERO
var _b_laju := Vector3.ZERO
var _kaku := PEGAS              # pegas dan ambang loncatan yang sedang berlaku untuk _luwes
var _loncat := LONCAT
var _lantai := [_pegas_baru(), _pegas_baru()]
var _siku_lantai := [Vector3.INF, Vector3.INF]      # arah siku dari garis lengan selama menyentuh lantai, dan laju putarnya
var _siku_laju := [0.0, 0.0]
var _pegas := [_pegas_baru(), _pegas_baru()]      # per lengan, per sendi: [putaran tambahan yang sedang tampil, lajunya]

static func _pegas_baru() -> Array:
	return [[Quaternion.IDENTITY, Vector3.ZERO], [Quaternion.IDENTITY, Vector3.ZERO], [Quaternion.IDENTITY, Vector3.ZERO]]

static func _diam(p: Array) -> bool:
	for x in p:
		if absf((x[0] as Quaternion).w) < 0.99995:
			return false
	return true

func sibuk() -> bool:
	return _w[0] > 0.0 or _w[1] > 0.0 or not _mati

func _siapkan(sk: Skeleton3D) -> void:
	_sp = sk.find_bone("spine_03")
	var b := sk.get_bone_global_rest(_sp).basis.orthonormalized().inverse()
	_depan = b * Vector3.BACK
	_atas = b * Vector3.UP
	for s in ["l", "r"]:
		var h := sk.find_bone("hand_" + s)
		var g := sk.get_bone_global_rest(h)
		var jari := (sk.get_bone_global_rest(sk.find_bone("middle_01_" + s)).origin - g.origin).normalized()
		_l.append([sk.find_bone("upperarm_" + s), sk.find_bone("lowerarm_" + s), h, _bingkai(jari, Vector3.DOWN).inverse() * g.basis.orthonormalized(),
			sk.get_bone_rest(h).basis.get_rotation_quaternion(), sk.get_bone_rest(h).origin.normalized(), Vector3.ZERO])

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
	# bola yang masih di atas dada dijepit dua telapak dulu, baru dipeluk sesudah ditarik turun
	_rengkuh = move_toward(_rengkuh, 1.0 - smoothstep(0.15, 0.5, (b - pusat).dot(atas)) if dekap else 0.0, dt * 6.0)
	var rk := smoothstep(0.0, 1.0, _rengkuh)
	terbang_t = maxf(0.0, terbang_t - dt)
	var melayang := terbang_t > 0.0 and not dekap
	if melayang:
		# sesudah bola lewat atau tertepis, tangan tetap terulur ke tempat tadi menyentuhnya, lalu baru turun
		if kuat > 0.0 and not lepas:
			_ingat = bd.affine_inverse() * b
			_ingat_t = 0.16
		else:
			lepas = true
			_ingat_t -= dt
			b = bd * _ingat
	else:
		lepas = false
	var tarik := 1.0 if (melayang and lepas and _ingat_t > 0.0) else (0.0 if melayang and lepas else kuat)
	# sasaran yang berpindah mendadak (bola tertangkap, terpental) dikejar tangan, bukan diloncati
	var bl := bd.affine_inverse() * b
	if tarik > 0.0 and _b_lalu != Vector3.INF and terbang_t <= 0.0:
		var loncat := bl - _b_lalu - _b_laju * dt
		if loncat.length() > 0.05:
			_b_sisa = (_b_sisa - loncat).limit_length(0.6)
		else:
			_b_laju = (bl - _b_lalu) / dt
		_b_sisa *= exp(-dt * 16.0)
	else:
		_b_sisa = Vector3.ZERO
		_b_laju = Vector3.ZERO
	_b_lalu = bl if tarik > 0.0 else Vector3.INF
	b += bd.basis * _b_sisa
	var terdekat := minf(sk.get_bone_global_pose(_l[0][0]).origin.distance_to(b), sk.get_bone_global_pose(_l[1][0]).origin.distance_to(b))
	# terbang itu memang mendadak: tangan harus sampai ke bola. Mendekap dan mengayun lemparan boleh lebih luwes
	_kaku = 60.0 if terbang_t > 0.0 else (52.0 if sigap else 26.0)
	_loncat = 0.14
	# tangkapan di udara: pergelangan baru boleh menekuk sepenuhnya sesudah mendarat
	var batas := (lerpf(TEKUK_TERBANG, TEKUK, rk) if dekap else TEKUK_TERBANG) if terbang_t > 0.0 else (TEKUK_PELUK if dekap else TEKUK)
	for i in 2:
		var sisi := kiri * (1.0 if i == 0 else -1.0)
		var a := sk.get_bone_global_pose(_l[i][0])
		var jauh := a.origin.distance_to(b)
		var tuju: float = tarik * (1.0 if dekap else 1.0 - smoothstep(0.72, ULUR_BAHU, jauh))
		if melayang:
			tuju = tarik * (1.0 - smoothstep(1.3, 2.0, terdekat)) * lerpf(1.0, 0.25, clampf(kurang / 0.15, 0.0, 1.0))
			# tangan atas tidak merogoh menyeberang badan ke arah kaki: bahunya akan terlipat
			var arah := (b - a.origin).normalized()
			tuju *= 1.0 - smoothstep(0.1, 0.6, -arah.dot(atas)) * smoothstep(0.0, 0.5, -arah.dot(sisi))
		_w[i] = move_toward(_w[i], tuju, dt * (9.0 if tuju > _w[i] else 5.0))
		var w: float = smoothstep(0.0, 1.0, _w[i])
		if w < 0.005 and _diam(_pegas[i]):
			_pegas[i] = _pegas_baru()
			continue
		var ke := (b - pusat).normalized()
		# mendekap: telapak di sisi dan bawah bola; menyambut: dua telapak di belakang bola, terbuka
		var asal := (sisi * 0.72 - ke * 0.69).lerp(sisi * 0.86 - depan * 0.22 - atas * 0.46, rk).normalized()
		var pergelangan := b + asal * GENGGAM - (ke * 0.05).lerp(depan * 0.05, rk)
		var jari := (atas * 0.75 + ke * 0.55 - sisi * 0.2).lerp(depan * 0.75 - sisi * 0.55 + atas * 0.1, rk).normalized()
		var siku := (sisi * 0.75 - atas * 0.75 + depan * lerpf(-0.35, 0.75, smoothstep(0.1, 0.5, pergelangan.y - a.origin.y))).lerp(sisi * 0.5 - atas - depan * 0.1, rk)
		var lurus := 0.0
		if melayang:
			# siku tidak melipat di udara; lengan yang menyeberang badan lewat di depan dada
			lurus = LURUS
			var silang := smoothstep(0.0, 0.5, -(b - a.origin).normalized().dot(sisi))
			siku = siku.normalized().lerp((depan + sisi * 0.35 - atas * 0.2).normalized(), silang)
			pergelangan += depan * 0.07 * silang
		_lengan(sk, _l[i], pergelangan, _bingkai(jari, -asal) * (_l[i][3] as Basis), siku.normalized(), w, _pegas[i], dt, batas, lurus)
	_kaku = 60.0
	_loncat = 0.14
	var rebah: bool = pemain.stun > 0.0 or terbang_t > 0.0
	var dasar: float = (G.affine_inverse() * Vector3(G.origin.x, 0.0, G.origin.z)).y + LANTAI
	for i in 2:
		if rebah or not _diam(_lantai[i]):
			_di_atas_lantai(sk, i, dasar if rebah else -99.0, _lantai[i], dt)
			if rebah:      # sisa beberapa sentimeter yang belum terkejar pegas
				_di_atas_lantai(sk, i, dasar - 0.01, [], 0.0)
	var Pi: Transform3D = (pemain as Node3D).get_global_transform_interpolated().affine_inverse() * G
	dada = Pi * (bd.origin + atas * 0.07 + depan * 0.31)
	var tk := sk.get_bone_global_pose(_l[1][2])
	var bt: Basis = tk.basis.orthonormalized() * (_l[1][3] as Basis).inverse()
	tangan = Pi * (tk.origin + bt.z * 0.09 + bt.y * 0.12)
	segar = true

func _tahan_lawan(sk: Skeleton3D, dt: float) -> void:
	for i in 2:
		_w[i] = move_toward(_w[i], tahan[i], dt * 4.5)
	if _mati:
		_pegas = [_pegas_baru(), _pegas_baru()]
	if _w[0] < 0.005 and _w[1] < 0.005 and _diam(_pegas[0]) and _diam(_pegas[1]):
		_mati = true
		return
	var b := sk.get_global_transform_interpolated().affine_inverse() * lawan
	# lawan bisa berganti seketika; tangan pindah ke sana dengan halus
	_lawan = b if _mati else _lawan.lerp(b, 1.0 - exp(-dt * 12.0))
	_mati = false
	b = _lawan
	for i in 2:
		var w: float = smoothstep(0.0, 1.0, _w[i])
		if w < 0.005 and _diam(_pegas[i]):
			continue
		var sisi := Vector3(1.0 if i == 0 else -1.0, 0, 0)
		var ke := b - sk.get_bone_global_pose(_l[i][0]).origin
		ke.y = 0.0
		var ulur := maxf(ke.length() - 0.20, 0.24)      # lawan yang menempel tidak membuat lengan terlipat ke bahu
		ke = ke.normalized()
		var telapak := ke
		_lengan(sk, _l[i], sk.get_bone_global_pose(_l[i][0]).origin * Vector3(1, 0, 1) + Vector3(0, b.y, 0) + ke * ulur, _bingkai((Vector3.UP * 0.8 + ke * 0.45).normalized(), telapak) * (_l[i][3] as Basis), (sisi * 0.6 - Vector3.UP * 0.9).normalized(), w, _pegas[i], dt)

## Putaran tambahan lengan mengikuti sasarannya seperti pegas: berganti lawan atau arah siku tidak menyentak.
func _luwes(x: Array, tuju: Quaternion, dt: float) -> Quaternion:
	if pemain.role == 0:
		return _luwes_kiper(x, tuju, dt)
	var q: Quaternion = x[0]
	var e := Lembut._log(tuju * q.inverse())
	var v: Vector3 = x[1]
	var l := exp(-_kaku * dt)
	var g := (v - e * _kaku) * dt
	x[1] = (v - g * _kaku) * l
	x[0] = (Lembut._exp(e - (e - g) * l) * q).normalized()
	return x[0]

## Tangan kiper harus tepat bertemu bola, jadi sasarannya diikuti tanpa tertinggal. Yang dibatasi hanya berubahnya
## kecepatan sendi per bingkai: lonjakan di atas _loncat disimpan sebagai selisih, lalu diluruhkan pegas.
func _luwes_kiper(x: Array, tuju: Quaternion, dt: float) -> Quaternion:
	if x.size() == 2:
		x.append_array([x[0], x[1] * dt, Vector3.ZERO, Vector3.ZERO])
	var maju: Vector3 = x[3]
	var beda := Lembut._log(tuju * (x[2] as Quaternion).inverse()) - maju
	var boleh := beda.limit_length(_loncat)
	var d: Vector3 = x[4] - (beda - boleh)
	var v: Vector3 = x[5]
	var l := exp(-_kaku * dt)
	var g := (v + d * _kaku) * dt
	x[5] = (v - g * _kaku) * l
	x[4] = (d + g) * l
	x[3] = maju + boleh
	x[2] = tuju
	var q := (Lembut._exp(x[4]) * tuju).normalized()
	x[1] = Lembut._log(q * (x[0] as Quaternion).inverse()) / dt
	x[0] = q
	return q

## Kerangka dengan sumbu y searah tulang dan sumbu z searah engselnya.
static func _poros(arah: Vector3, engsel: Vector3) -> Basis:
	var y := arah.normalized()
	var z := (engsel - y * engsel.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

## Sumbu engsel siku dari pose klip. Lengan yang nyaris lurus tidak punya bidang lipat yang jelas dan bisa tampak terbalik,
## jadi di sana dipakai sumbu yang tercatat waktu sikunya jelas menekuk: di ruang lengan atas sumbu itu tetap.
static func _engsel(l: Array, qa: Quaternion, silang: Vector3) -> Vector3:
	var tekuk := silang.length()
	if tekuk > 0.35:
		l[6] = qa.inverse() * (silang / tekuk)
	var ingat: Vector3 = l[6]
	if ingat == Vector3.ZERO:
		return silang
	return (qa * ingat).lerp(silang / maxf(tekuk, 0.0001), smoothstep(0.15, 0.35, tekuk))

## Tangan terhadap lengan bawah tetap dalam batas sendi manusia: tidak terpuntir balik dan tidak menekuk patah.
static func _batasi(hb: Quaternion, q: Quaternion, l: Array, tekuk_maks: float) -> Quaternion:
	var asal: Quaternion = l[4]
	var sumbu: Vector3 = l[5]
	var beda := hb.inverse() * q * asal.inverse()
	var puntir := wrapf(2.0 * atan2(Vector3(beda.x, beda.y, beda.z).dot(sumbu), beda.w), -PI, PI)
	var ayun := beda * Quaternion(sumbu, puntir).inverse()
	if ayun.w < 0.0:
		ayun = -ayun
	var sudut := ayun.get_angle()
	if sudut > tekuk_maks + 0.1:
		ayun = Quaternion.IDENTITY.slerp(ayun, (tekuk_maks + 0.1) / sudut)
	return (hb * ayun * Quaternion(sumbu, clampf(puntir, -PUNTIR, PUNTIR)) * asal).normalized()

## Siku dan telapak tidak menembus lantai: telapak diangkat, lalu siku diputar mengelilingi lengan sampai di atasnya.
func _di_atas_lantai(sk: Skeleton3D, i: int, dasar: float, pegas: Array, dt: float) -> void:
	var l: Array = _l[i]
	var a := sk.get_bone_global_pose(l[0]).origin
	var e := sk.get_bone_global_pose(l[1]).origin
	var h := sk.get_bone_global_pose(l[2])
	var tapak := h.basis.orthonormalized()
	var ujung := (tapak * (l[3] as Basis).inverse() * Vector3.BACK).normalized() * 0.15
	var celah := minf(minf(e.y, h.origin.y), h.origin.y + ujung.y) - dasar
	if celah >= (ANCANG if dt > 0.0 else 0.0):
		if dt > 0.0:
			_siku_lantai[i] = Vector3.INF
		if not pegas.is_empty() and not _diam(pegas):      # baru lepas dari lantai: koreksinya diluruhkan
			_lengan(sk, l, h.origin, tapak, (e - a).normalized(), 0.0, pegas, dt)
		return
	var t := h.origin
	t.y = maxf(t.y, dasar)
	if t.y + ujung.y < dasar:
		# jari sejajar lantai
		var rata := Vector3(ujung.x, dasar - t.y, ujung.z)
		tapak = Basis(Quaternion(ujung.normalized(), rata.normalized())) * tapak
	var la := a.distance_to(e)
	var lb := e.distance_to(h.origin)
	var u := t - a
	var L := clampf(u.length(), absf(la - lb) + 0.03, (la + lb) * 0.985)
	u = u.normalized()
	var ca := clampf((la * la + L * L - lb * lb) / (2.0 * la * L), -1.0, 1.0)
	var r := la * sqrt(1.0 - ca * ca)
	# arah siku diambil dari engselnya, bukan dari letaknya: lengan yang nyaris lurus pun punya arah siku yang jelas
	var p := u.cross(_engsel(l, sk.get_bone_global_pose(l[0]).basis.get_rotation_quaternion(), (e - a).normalized().cross((h.origin - e).normalized())))
	p = p.normalized() if p.length() > 0.005 else Vector3.UP
	var naik := (Vector3.UP - u * u.y).normalized()
	var samping := u.cross(naik)
	# batas putaran siku mengelilingi lengan supaya tetap di atas lantai, diukur dari titik teratasnya
	var paling := acos(clampf((dasar - a.y - u.y * ca * la) / maxf(0.01, r * naik.y), -1.0, 1.0))
	var putar := atan2(p.dot(samping), p.dot(naik))
	var lunak := minf(paling, lerpf(1.3, PI, clampf(celah / ANCANG, 0.0, 1.0)))
	var lalu: Vector3 = _siku_lantai[i]
	if lalu != Vector3.INF:
		var dari := atan2(lalu.dot(samping), lalu.dot(naik))
		if dt > 0.0:
			# siku yang sudah di satu sisi lengan tetap di sana selama klipnya menunjuk ke bawah lantai, dan kalau
			# harus pindah ia lewat atas pelan-pelan: tidak meloncat menembus lantai
			if absf(putar) > 1.9 and putar * dari < 0.0:
				putar = -putar
			_siku_laju[i] = clampf((clampf(putar, -lunak, lunak) - dari) * 0.35, _siku_laju[i] - 0.12, _siku_laju[i] + 0.12)
			putar = dari + _siku_laju[i]
		else:
			putar = dari
	elif dt > 0.0:
		_siku_laju[i] = 0.0
	putar = clampf(putar, -paling, paling)
	p = naik * cos(putar) + samping * sin(putar)
	if dt > 0.0:
		_siku_lantai[i] = p
	_lengan(sk, l, t, tapak, p, 1.0, pegas, dt, TEKUK_TERBANG if terbang_t > 0.0 else TEKUK)      # telapak rata ke lantai pun tidak menekuk patah

func _lengan(sk: Skeleton3D, l: Array, tuju: Vector3, telapak: Basis, siku: Vector3, w: float, pegas := [], dt := 0.0, tekuk_maks := TEKUK, lurus := 0.0) -> void:
	var a := sk.get_bone_global_pose(l[0])
	var b := sk.get_bone_global_pose(l[1])
	var c := sk.get_bone_global_pose(l[2])
	var la := a.origin.distance_to(b.origin)
	var lb := b.origin.distance_to(c.origin)
	var u := tuju - a.origin
	var L := clampf(u.length(), maxf(absf(la - lb) + 0.03, (la + lb) * lurus), (la + lb) * 0.985)
	u = u.normalized()
	var tekuk := (siku - u * siku.dot(u)).normalized()
	var ca := clampf((la * la + L * L - lb * lb) / (2.0 * la * L), -1.0, 1.0)
	var s := a.origin + (u * ca + tekuk * sqrt(1.0 - ca * ca)) * la
	var t := a.origin + u * L
	# pose lengan yang diminta dihitung utuh, lalu tiap sendi diputar ke sana sebesar w: siku tidak pernah terlempar
	var qa := a.basis.get_rotation_quaternion()
	var qb := b.basis.get_rotation_quaternion()
	# siku bekerja seperti engsel: lengan atas dicocokkan arah dan bidang tekuknya, lengan bawah tinggal menekuk
	var engsel := _engsel(l, qa, (b.origin - a.origin).normalized().cross((c.origin - b.origin).normalized()))
	var bidang := (s - a.origin).cross(t - s)
	var ta := (_poros(s - a.origin, bidang) * _poros(b.origin - a.origin, engsel).inverse()).get_rotation_quaternion() * qa
	var tb := (_poros(t - s, bidang) * _poros(c.origin - b.origin, engsel).inverse()).get_rotation_quaternion() * qb
	var ha := qa.slerp(ta, w)
	var asli := qa.inverse() * qb
	var tekukan := asli.slerp(ta.inverse() * tb, w)
	if not pegas.is_empty():
		ha = _luwes(pegas[0], ha * qa.inverse(), dt) * qa
		tekukan = _luwes(pegas[1], tekukan * asli.inverse(), dt) * asli
	var hb := ha * tekukan
	var pb := a.origin + ha * (qa.inverse() * (b.origin - a.origin))
	var pc := pb + hb * (qb.inverse() * (c.origin - b.origin))
	sk.set_bone_global_pose(l[0], Transform3D(Basis(ha * qa.inverse()) * a.basis, a.origin))
	sk.set_bone_global_pose(l[1], Transform3D(Basis(hb * qb.inverse()) * b.basis, pb))
	# pergelangan tidak menekuk melebihi manusia: jari dibawa kembali mendekati arah lengan bawah
	var jari := telapak.orthonormalized() * (l[3] as Basis).inverse() * Vector3.BACK
	var arah := (t - s).normalized()
	var lebih := jari.angle_to(arah) - tekuk_maks
	if lebih > 0.0:
		telapak = Basis(jari.cross(arah).normalized(), lebih) * telapak
	var qc := c.basis.orthonormalized().get_rotation_quaternion()
	var q := qc.slerp(telapak.orthonormalized().get_rotation_quaternion(), w)
	if not pegas.is_empty():
		q = _luwes(pegas[2], q * qc.inverse(), dt) * qc
	if pegas.is_empty() or pemain.role == 0:
		q = _batasi(hb, q, l, tekuk_maks)
	sk.set_bone_global_pose(l[2], Transform3D(Basis(q), pc))
