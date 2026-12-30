extends RefCounted
## Tayangan ulang gol. Selama laga, pose tulang, tempat pemain, dan bola direkam 30 kali sedetik untuk beberapa detik
## terakhir. Sesudah selebrasi rekaman itu diputar lagi dengan kamera rendah dan gerak lambat di sekitar tembakan.
## Yang direkam pose jadinya, jadi ulangan persis sama dengan yang terjadi, juga di HP teman saat mabar.

const Lembut = preload("res://scripts/lembut.gd")
const Efek = preload("res://scripts/fx.gd")
const Lapangan = preload("res://scripts/field.gd")
const JEDA := 1.0 / 60.0         # 60 foto per detik; grafis ringan 30
const SIMPAN := 6.5
const SESUDAH := 0.75          # sepanjang ini sesudah bola masuk masih direkam

var m                          # match.gd
var aktif := false
var habis := false
var waktu := 0.0               # waktu rekaman yang sedang tampil
var _jam := 0.0
var _foto := []                # {t, bola: Transform3D, pos, panggul: PackedVector3Array, arah: PackedFloat32Array, condong, pose: Array}
var _pose := []                # pose terbaru tiap pemain
var _panggul := PackedVector3Array()
var _isi := -1                 # nomor bingkai saat foto terakhir diambil
var _badan := []               # sepuluh pemain, lalu wasit
var _sk: Array[Skeleton3D] = []
var _tulang := PackedInt32Array()
var _gol := -1.0
var _tembak := -1.0
var _gol_x := 1.0
var _pencetak := 0
var _tampil := []
var _jaring := Vector3.ZERO
var _kamera := 0
var _i := 0
var _laju := 1.0
var _kam_pos := Vector3.ZERO
var _kam_liat := Vector3.ZERO
var _tahap := -1
var _bunyi := 0
var dipinjam := false          # sedang dipakai membuat gambar atau video: laga tidak ikut memutar atau menghentikannya
var tegak := false             # kamera untuk layar tegak

func _init(laga) -> void:
	m = laga
	_badan = m.semua + (m.wasit.orang if m.wasit != null else [])
	for i in _badan.size():
		var sk: Skeleton3D = _badan[i].model.find_children("*", "Skeleton3D", true, false)[0]
		_sk.append(sk)
		_pose.append(PackedVector4Array())
		_panggul.append(Vector3.ZERO)
		sk.skeleton_updated.connect(_ambil_pose.bind(i))
	for n in Lembut.TULANG + ["ball_l", "ball_r"]:
		_tulang.append(_sk[0].find_bone(n))

# ------------------------------------------------------------------ merekam
func kosongkan() -> void:
	_putar = -1
	_foto = []
	_gol = -1.0

## Di gambar layar ini baru saja diambil satu foto.
func memotret() -> bool:
	return _isi == Engine.get_process_frames()

## Dipanggil sesudah penghalus gerakan dan kunci telapak selesai, tepat sebelum pose digambar.
func _ambil_pose(i: int) -> void:
	if aktif or _isi != Engine.get_process_frames():
		return
	var sk := _sk[i]
	var a := PackedVector4Array()
	a.resize(_tulang.size())
	for b in _tulang.size():
		var q := sk.get_bone_pose_rotation(_tulang[b])
		a[b] = Vector4(q.x, q.y, q.z, q.w)
	_pose[i] = a
	_panggul[i] = sk.get_bone_pose_position(_tulang[0])
	_foto[-1]["pose"][i] = a
	_foto[-1]["panggul"][i] = _panggul[i]

func rekam(dt: float) -> void:
	_jam += dt
	if _gol >= 0.0 and _jam > _gol + SESUDAH or not _foto.is_empty() and _jam < _foto[-1]["t"] + (JEDA if Settings.quality > 0 else JEDA * 2.0) - 0.002:
		return
	var pos := PackedVector3Array()
	var arah := PackedFloat32Array()
	var condong := []          # miring badan saat belok dan mengerem
	var tampil := []
	for p in _badan:
		tampil.append(p.visible)
		var x: Transform3D = p.get_global_transform_interpolated()
		pos.append(x.origin)
		arah.append(x.basis.get_euler().y)
		condong.append(p.model.quaternion)
	_foto.append({"t": _jam, "bola": m.ball.get_global_transform_interpolated(), "pos": pos, "arah": arah, "condong": condong, "tampil": tampil, "panggul": _panggul.duplicate(), "pose": _pose.duplicate()})
	_isi = Engine.get_process_frames()
	if _jam - _foto[0]["t"] > SIMPAN:
		_foto.pop_front()

## Bola baru saja masuk. sejak: berapa detik lalu bola ditembak.
func tandai_gol(pencetak, sejak: float, laju: Vector3) -> void:
	_gol = _jam
	_tembak = _jam - (clampf(sejak, 0.1, 2.0) if sejak < 2.5 else 0.5)
	_gol_x = signf(m.ball.global_position.x)
	_pencetak = maxi(0, m.semua.find(pencetak))
	_jaring = laju

## Gol yang rekamannya sudah lengkap disimpan untuk papan turun minum dan hasil akhir.
const SIMPAN_GOL := 10
var simpanan := []
var _putar := -1
var _bisu := false
func simpan() -> void:
	if siap() and _jam > _gol + SESUDAH and (simpanan.is_empty() or simpanan[-1]["gol"] != _gol) and simpanan.size() < SIMPAN_GOL:
		simpanan.append({"foto": _foto.duplicate(), "gol": _gol, "tembak": _tembak, "gol_x": _gol_x, "pencetak": _pencetak, "jaring": _jaring, "skor": m.score.duplicate(), "nama": "%d  %s" % [m.semua[_pencetak].number, m.semua[_pencetak].nama],
			"tim": m.daftar_gol[-1][0] if not m.daftar_gol.is_empty() else m.semua[_pencetak].team, "menit": m.daftar_gol[-1][2] if not m.daftar_gol.is_empty() else 1, "orang": m.daftar_gol[-1][1] if not m.daftar_gol.is_empty() else m.semua[_pencetak].nama})

func mulai_simpanan(i: int) -> void:
	_putar = i
	var s: Dictionary = simpanan[i]
	_foto = s["foto"]
	_gol = s["gol"]
	_tembak = s["tembak"]
	_gol_x = s["gol_x"]
	_pencetak = s["pencetak"]
	_jaring = s["jaring"]
	mulai()

func lanjut_simpanan() -> bool:
	if _putar < 0 or _putar + 1 >= simpanan.size():
		return false
	mulai_simpanan(_putar + 1)
	return true

## Satu saat dari gol yang disimpan, diam dan tanpa suara, untuk gambar yang dibagikan. Hasilnya penembaknya.
func berhenti_di(i: int):
	_bisu = true
	mulai_simpanan(i)
	waktu = _tembak + 0.05
	langkah(0.0)
	_bisu = false
	return m.semua[_pencetak]

## Gol yang disimpan diputar untuk video, tanpa suara: pemanggilnya yang menjalankan langkah(). sudut: 0 dari belakang
## penembak, 1 dari balik gawang.
func pinjam(i: int, sudut: int) -> void:
	dipinjam = true
	tegak = true
	_bisu = true
	mulai_simpanan(i)
	_kamera = sudut
	_tahap = -1
	langkah(0.0)

func kembalikan() -> void:
	selesai()
	dipinjam = false
	tegak = false
	_bisu = false

## 0 sebelum bola ditembak, 1 sesudah ditembak, 2 sesudah bola masuk.
func babak() -> int:
	return _bunyi

func arah_gawang() -> float:
	return _gol_x

func nama_pencetak() -> String:
	return simpanan[_putar]["nama"] if _putar >= 0 else ""

func siap() -> bool:
	return _gol >= 0.0 and _foto.size() > 30 and _foto[0]["t"] < _tembak - 0.4 and not (_pose as Array).has(PackedVector4Array())

# ------------------------------------------------------------------ memutar
func mulai() -> void:
	aktif = true
	habis = false
	waktu = maxf(_foto[0]["t"], _tembak - 2.3)
	_i = 0
	_laju = 1.0
	_tahap = -1
	_bunyi = 0
	_kamera = m.rng.randi_range(0, 1)
	_tampil = _badan.map(func(p) -> bool: return p.visible)
	for p in _badan:
		_hidup(p, false)
	m.ball.set_physics_process(false)
	m.ball.freeze = true
	m.ball.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	langkah(0.0)

func selesai() -> void:
	if not aktif:
		return
	aktif = false
	for i in _badan.size():
		_badan[i].visible = _tampil[i]
		_hidup(_badan[i], true)
	m.ball.set_physics_process(true)
	m.ball.freeze = m.ball.boneka
	m.ball.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	m.ball.reset_physics_interpolation()
	kosongkan()

func _hidup(p, ya: bool) -> void:
	p.set_process(ya)
	p.set_physics_process(ya)
	p.lembut.active = ya
	p.lirik.active = ya
	p.lembut.mulai_ulang()
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT if ya else Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.reset_physics_interpolation()

func langkah(dt: float) -> void:
	# lambat sejak kaki mengayun, paling lambat saat bola melewati garis gawang
	var mau := 1.0
	if waktu > _gol - 0.12:
		mau = 0.3
	elif waktu > _tembak - 0.3:
		mau = 0.42
	_laju = lerpf(_laju, mau, 1.0 - exp(-dt * 9.0))
	var akhir: float = _foto[-1]["t"]
	waktu = minf(waktu + dt * _laju, akhir)
	habis = habis or waktu >= akhir - 0.001
	while _i < _foto.size() - 2 and _foto[_i + 1]["t"] <= waktu:
		_i += 1
	var a: Dictionary = _foto[_i]
	var b: Dictionary = _foto[mini(_i + 1, _foto.size() - 1)]
	var u := clampf((waktu - a["t"]) / maxf(0.001, b["t"] - a["t"]), 0.0, 1.0)
	# foto sebelum dan sesudahnya menentukan lengkung geraknya
	var z: Dictionary = _foto[maxi(_i - 1, 0)]
	var c: Dictionary = _foto[mini(_i + 2, _foto.size() - 1)]
	var sela: float = maxf(0.001, b["t"] - a["t"])
	var ka: float = sela / maxf(0.001, b["t"] - z["t"])
	var kb: float = sela / maxf(0.001, c["t"] - a["t"])
	for i in _badan.size():
		_pasang(i, z, a, b, c, u, ka, kb)
	var ba: Transform3D = a["bola"]
	var bb: Transform3D = b["bola"]
	m.ball.global_transform = bb if ba.origin.distance_to(bb.origin) > 2.5 else Transform3D(Basis(ba.basis.get_rotation_quaternion().slerp(bb.basis.get_rotation_quaternion(), u)), ba.origin.lerp(bb.origin, u))
	if _bunyi == 0 and waktu >= _tembak:
		_bunyi = 1
		_suara("tendang", 0.8, 0.8)
	if _bunyi == 1 and waktu >= _gol:
		_bunyi = 2
		_suara("sorak", 0.45, 0.9)
		Lapangan.kena_jaring(m.ball.global_position, _jaring)
	_atur_kamera(dt)

func _suara(n: String, keras: float, nada: float) -> void:
	if _bisu:
		return
	var s := Mabar.siaran      # HP teman membunyikan ulangannya sendiri
	Mabar.siaran = false
	Suara.main(n, keras, nada)
	Mabar.siaran = s

## Gerak di antara foto a dan b mengikuti lengkung yang melewati empat foto, jadi ayunan kaki tidak patah saat gerak lambat.
func _pasang(i: int, z: Dictionary, a: Dictionary, b: Dictionary, c: Dictionary, u: float, ka: float, kb: float) -> void:
	var p = _badan[i]
	p.visible = a["tampil"][i]
	var pz: Vector3 = z["pos"][i]
	var pa: Vector3 = a["pos"][i]
	var pb: Vector3 = b["pos"][i]
	var pc: Vector3 = c["pos"][i]
	if pa.distance_to(pb) > 1.2:      # dipindahkan, bukan berlari
		u = 1.0
	var uu := u * u
	var hb := uu * (3.0 - 2.0 * u)
	var ha := 1.0 - hb
	var ga := u * (1.0 - u) * (1.0 - u) * (ka if pz.distance_to(pa) < 1.2 else 0.0)
	var gb := uu * (u - 1.0) * (kb if pb.distance_to(pc) < 1.2 else 0.0)
	p.global_position = pa * ha + pb * hb + (pb - pz) * ga + (pc - pa) * gb
	p.rotation.y = lerp_angle(a["arah"][i], b["arah"][i], u)
	p.model.quaternion = (a["condong"][i] as Quaternion).slerp(b["condong"][i], u)
	var sk := _sk[i]
	var qz: PackedVector4Array = z["pose"][i]
	var qa: PackedVector4Array = a["pose"][i]
	var qb: PackedVector4Array = b["pose"][i]
	var qc: PackedVector4Array = c["pose"][i]
	for t in _tulang.size():
		# putaran yang sama bisa ditulis dengan dua tanda; semuanya disamakan dengan foto a dan b
		var a4 := qa[t]
		var b4 := qb[t] if a4.dot(qb[t]) >= 0.0 else -qb[t]
		var z4 := qz[t] if a4.dot(qz[t]) >= 0.0 else -qz[t]
		var c4 := qc[t] if b4.dot(qc[t]) >= 0.0 else -qc[t]
		var h := (a4 * ha + b4 * hb + (b4 - z4) * ga + (c4 - a4) * gb).normalized()
		sk.set_bone_pose_rotation(_tulang[t], Quaternion(h.x, h.y, h.z, h.w))
	sk.set_bone_pose_position(_tulang[0], (a["panggul"][i] as Vector3) * ha + (b["panggul"][i] as Vector3) * hb + ((b["panggul"][i] as Vector3) - (z["panggul"][i] as Vector3)) * ga + ((c["panggul"][i] as Vector3) - (a["panggul"][i] as Vector3)) * gb)

## Dua sudut: rendah dari samping sampai bola ditembak, lalu dari belakang penembak atau dari balik gawang.
func _atur_kamera(dt: float) -> void:
	var b: Vector3 = m.ball.global_position
	var p: Vector3 = m.semua[_pencetak].global_position
	var tahap := 0 if waktu < _tembak - 0.05 else 1
	var pos: Vector3
	var liat: Vector3
	var fov := 36.0
	if tahap == 0:
		var sisi := 1.0 if b.z < 2.0 else -1.0
		if _tahap == 0:
			sisi = signf(_kam_pos.z - _kam_liat.z)
		pos = Vector3(b.x - _gol_x * 1.6, 1.65, b.z + sisi * 7.0)
		liat = Vector3(b.x + _gol_x * 0.7, 0.95, b.z)
	elif _kamera == 0:
		var ke := Vector3(_gol_x * m.HX, 0, 0) - p
		ke.y = 0
		ke = ke.normalized()
		pos = p - ke * 4.2 + Vector3(-ke.z, 0, ke.x) * 1.1 + Vector3(0, 1.75, 0)
		liat = b.lerp(Vector3(_gol_x * m.HX, 0.9, 0), 0.45)
		fov = 42.0
	else:
		pos = Vector3(_gol_x * (m.HX + 3.0), 2.5, -signf(b.z + 0.01) * 2.4)
		if _tahap == 1:
			pos.z = _kam_pos.z
		liat = b + Vector3(0, 0.25, 0)
		fov = 44.0
	if tegak:      # layar sempit: lebih dekat, dan orangnya di atas tulisan skor
		if tahap == 0:
			pos = b + (pos - b) * Vector3(1.0, 1.0, 0.86)
			liat.y = 0.45
			fov = 47.0
		else:      # mendekat ke gawang bersama bolanya, atau dari penembak ke bola yang datang
			var u := smoothstep(_tembak + 0.05, _gol + 0.25, waktu)
			if _kamera == 0:
				liat = liat.lerp(b, 0.75 * u)
				fov = lerpf(56.0, 36.0, u)
			else:
				fov = lerpf(30.0, 58.0, u)
			liat.y -= 0.5
	var k := 1.0 if tahap != _tahap else 1.0 - exp(-dt * 5.0)
	_tahap = tahap
	if tahap == 1 and k < 1.0:
		pos = _kam_pos      # kamera kedua diam, hanya menoleh mengikuti bola
	_kam_pos = _kam_pos.lerp(pos, k)
	_kam_liat = _kam_liat.lerp(liat, k)
	m.cam.fov = fov
	m.cam.global_position = _kam_pos
	m.cam.look_at(_kam_liat, Vector3.UP)
