extends Node3D
## Kendaraan roda empat yang menyusuri jalan sungguhan di lajur kiri: mengerem di tikungan dan di belakang kendaraan lain,
## mengklakson kalau ada orang di depannya. Angkot singgah di pangkalan. Jalannya dari jalur.gd, lalu lintasnya dari lalu_lintas.gd.

const Jalur = preload("res://scripts/jalur.gd")
const UJUNG := 150.0
const HALTE := Vector2(-23.0, 49.85)      # tempat angkot berhenti, di sisi pangkalan

var g
var arah := 1.0                 # di kampung tanpa peta daerah: 1 ke timur, -1 ke barat
var jalur = null
var lain := []                  # kendaraan lain yang mungkin ada di depannya
var diam := false               # menunggu penumpang
var terobos := 0.0             # detik tersisa mengabaikan kendaraan yang mogok di depannya
var sewa := false               # sedang dipakai tumpangan.gd, jangan dipindah lalu_lintas.gd
var tujuan := -1.0              # sisa meter sampai tempat berhentinya, kalau ada
var laju := 0.0
var cepat := 9.0
var singgah := true
var _henti_t := 0.0
var _klakson_t := 0.0
var _rd := []
var _setir := []                # poros kedua roda depan
var _belok := 0.0
var _yaw := 0.0
var _goyang := 0.0
var _bagi := [0.0, 99.0, false]      # lalu_lintas.berbagi: geser ke kanan, laju paling besar, terhalang pemain
var _geser := 0.0               # sedang bergeser ke kanan sekian meter untuk menyalip
var _badan: Node3D
var tubuh: PhysicsBody3D

## Model Asia 3D Assets (Pandhu Wibowo, CC BY 4.0), diringankan tools/aset_asia.py. Sumbu model +z ke depan.
## model, papan warna pengganti, jarak sumbu depan dan belakang dari tengah, jari-jari roda, panjang, lebar, tinggi, cepat
const JENIS := {
	"angkot": ["angkot", "", 1.23, 1.17, 0.282, 3.93, 1.52, 1.86, 9.0],
	"angkot_oranye": ["angkot_b", "", 1.23, 1.17, 0.282, 3.93, 1.52, 1.86, 9.0],
	"pikap": ["pikap", "", 0.744, 1.457, 0.291, 4.19, 1.56, 1.77, 9.5],
	"taksi": ["mobil", "k_mobil_taksi_warna.png", 1.53, 1.47, 0.37, 5.0, 1.88, 1.97, 11.5],
	"mobil_hitam": ["mobil", "k_mobil_hitam_warna.png", 1.53, 1.47, 0.37, 5.0, 1.88, 1.97, 11.5],
	"mobil_perak": ["mobil", "k_mobil_perak_warna.png", 1.53, 1.47, 0.37, 5.0, 1.88, 1.97, 11.5],
	"mobil_merah": ["mobil", "k_mobil_merah_warna.png", 1.53, 1.47, 0.37, 5.0, 1.88, 1.97, 11.5],
	"mobil_putih": ["mobil", "", 1.53, 1.47, 0.37, 5.0, 1.88, 1.97, 11.5],
	"bus": ["bus", "", 3.35, 2.75, 0.50, 12.25, 2.5, 3.5, 10.5]}
const DIR := "res://assets/asia/"
static var _cat := {}           # gambar papan -> bahan

var jenis := ""
var sumbu := 1.2                # setengah jarak sumbu roda
var panjang := 3.93
var lebar := 1.6
var _rr := 0.3

static func _bahan(asal: BaseMaterial3D, papan: String) -> BaseMaterial3D:
	asal.metallic_specular = 0.5
	if papan == "" or asal.resource_name != "papan":
		return asal
	if not _cat.has(papan):
		var m := asal.duplicate() as BaseMaterial3D
		m.albedo_texture = load(DIR + papan)
		_cat[papan] = m
	return _cat[papan]

func siap(jelajah, jns: String, x: float, ke: float) -> void:
	g = jelajah
	jenis = jns
	arah = ke
	var q: Array = JENIS[jns]
	singgah = jns.begins_with("angkot")
	sumbu = (float(q[2]) + float(q[3])) * 0.5
	_rr = q[4]
	panjang = q[5]
	lebar = q[6]
	cepat = q[8]
	var geser := (float(q[3]) - float(q[2])) * 0.5      # tengah sumbu roda jadi titik putar
	_badan = Node3D.new()
	add_child(_badan)
	var s: Node = (load(DIR + q[0] + ".gltf") as PackedScene).instantiate()
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var di: Vector3 = mi.position
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.visibility_range_end = 170.0 if String(mi.name) == "bodywork" else 110.0
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, _bahan(mi.mesh.surface_get_material(i), q[1]))
		var putar := Basis(Vector3.UP, PI * 0.5)
		if String(mi.name).begins_with("wheel"):
			var ps := Node3D.new()      # poros kemudi; di dalamnya poros gelinding
			ps.position = Vector3(di.z + geser, di.y, -di.x)
			add_child(ps)
			var gl := Node3D.new()
			ps.add_child(gl)
			gl.add_child(mi)
			mi.transform = Transform3D(putar, Vector3.ZERO)
			if di.z > 0.0:
				_setir.append(ps)
			_rd.append(gl)
		else:
			_badan.add_child(mi)
			mi.transform = Transform3D(putar, Vector3(geser, 0, 0))
	s.free()
	var bd := AnimatableBody3D.new()
	tubuh = bd
	bd.sync_to_physics = false
	bd.collision_layer = 9
	bd.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(panjang, float(q[7]), lebar + 0.1)
	cs.shape = bx
	cs.position = Vector3(geser, float(q[7]) * 0.5 + 0.08, 0)
	bd.add_child(cs)
	add_child(bd)
	jalur = Jalur.new(RandomNumberGenerator.new())
	jalur.pakai(PackedVector2Array([Vector2(-arah * UJUNG, 52), Vector2(arah * UJUNG, 52)]), 8.6)
	taruh(Vector2(x, 52.0 - arah * 2.15), Vector2(arah, 0))
	laju = cepat

## Dipindah ke tempat itu, menghadap arah itu.
func taruh(p: Vector2, hadap: Vector2) -> void:
	position = Vector3(p.x, 0, p.y)
	_yaw = atan2(-hadap.y, hadap.x)
	rotation.y = _yaw
	_belok = 0.0
	_geser = 0.0
	_bagi = [0.0, 99.0, false]
	jalur.ikut(p)
	reset_physics_interpolation()

func depan() -> Vector2:
	return Vector2(cos(_yaw), -sin(_yaw))

func _physics_process(dt: float) -> void:
	if g.laga != null:
		return
	_klakson_t = maxf(0.0, _klakson_t - dt)
	var p := Vector2(position.x, position.z)
	jalur.ikut(p)
	var L := clampf(3.4 + laju * 0.55, 3.8, 10.0) + (sumbu - 1.2) * 1.4
	var muka := depan()
	var mau: float = cepat if float(jalur.di(0.0)[2]) > 4.5 else cepat * 0.62
	if g.lalin != null:
		if (Engine.get_physics_frames() + get_index()) % 4 == 0:
			_bagi = g.lalin.berbagi(self, p, laju, mau, jalur)
		_geser = move_toward(_geser, _bagi[0], dt * clampf(laju * 0.3, 0.3, 2.0))
	var ke: Vector2 = jalur.lajur(L, lebar + 0.15, _geser)
	# tikungan di depan: makin tajam makin pelan
	var tikung := maxf(absf(muka.angle_to(jalur.di(L + laju * 0.8)[1])), absf(muka.angle_to(ke - p)) * 1.2)
	mau = minf(mau, lerpf(cepat, 2.6, clampf((tikung - 0.10) / 0.95, 0.0, 1.0)))
	if singgah and _henti_t > -40.0:
		var j := (HALTE - p).dot(muka)
		if _henti_t > 0.0:
			_henti_t -= dt
			mau = 0.0
			if _henti_t <= 0.0:
				_henti_t = -100.0
		elif j > 0.0 and j < 14.0 and absf((HALTE - p).cross(muka)) < 1.6 and muka.x > 0.8:
			mau = minf(mau, maxf(0.0, (j - 0.4) * 0.9))
			if j < 0.7:
				_henti_t = 5.0
	elif singgah and p.distance_squared_to(HALTE) > 3600.0:
		_henti_t = 0.0
	if tujuan >= 0.0:
		tujuan = maxf(0.0, jalur.sisa() if jalur.ekor > 0.0 else tujuan - laju * dt)
		mau = minf(mau, maxf(0.0, (tujuan - 0.2) * 0.8))
	if diam or jalur.habis:
		mau = 0.0
	# yang di depan: rem, lalu klakson kalau itu orang
	var aku: Vector3 = g.badan().global_position
	var j := Vector2(aku.x, aku.z) - p
	var maju := j.dot(muka)
	if g.me.naik == null and absf(j.cross(muka)) < lebar * 0.5 + 0.55 and maju > 1.0 and maju < 12.0 + panjang * 0.5:
		mau = minf(mau, maxf(0.0, (maju - 2.0 - panjang * 0.5) * 1.3))
		if maju < 6.0 + panjang * 0.5 and _klakson_t <= 0.0:
			_klakson_t = _acak()
			Suara.main("klakson", 0.9, 1.0 if singgah else 0.86, global_position)
	terobos = maxf(0.0, terobos - dt)
	if terobos <= 0.0 or _bagi[2]:
		mau = minf(mau, _bagi[1])
	if _bagi[2] and float(_bagi[1]) < 3.0 and _klakson_t <= 0.0:
		_klakson_t = _acak()
		Suara.main("klakson", 0.9, 1.0 if singgah else 0.86, global_position)
	for o in lain if terobos <= 0.0 else []:
		if o != self and o.visible:
			var q: Vector2 = Vector2(o.global_position.x, o.global_position.z) - p
			var m := q.dot(muka)
			if m > 1.0 and m < 14.0 + panjang and absf(q.cross(muka)) < 1.6:
				mau = minf(mau, maxf(0.0, (m - 1.5 - (panjang + o.panjang) * 0.5) * 0.9))
	laju = move_toward(laju, mau, dt * (11.0 if mau < laju else 2.6))
	# menyetir: roda belakang mengikuti arah badan, roda depan menuju titik di lajurnya
	var poros := p - muka * sumbu
	var v := ke - poros
	var lengkung := clampf(2.0 * sin(-muka.angle_to(v)) / maxf(v.length(), 2.0), -0.24, 0.24)
	_belok = lerpf(_belok, lengkung, 1.0 - exp(-dt * 6.0))
	poros += muka * laju * dt
	_yaw += _belok * laju * dt
	p = poros + depan() * sumbu
	position = Vector3(p.x, 0, p.y)
	rotation.y = _yaw
	if jalur.d == null and not sewa and absf(p.x) > UJUNG - 1.0:
		taruh(Vector2(-arah * (UJUNG - 1.0), 52.0 - arah * 2.15), Vector2(arah, 0))
		jalur.pakai(jalur.titik, 8.6)
		_henti_t = 0.0
	for r in _rd:
		(r as Node3D).rotate_object_local(Vector3.BACK, -laju / _rr * dt)
	for s in _setir:
		s.rotation.y = atan(_belok * sumbu * 2.0)
	_goyang = lerpf(_goyang, clampf((mau - laju) * 0.004, -0.03, 0.02), 1.0 - exp(-dt * 6.0))
	_badan.rotation.z = _goyang
	_badan.rotation.x = lerpf(_badan.rotation.x, clampf(-_belok * laju * laju * 0.012, -0.05, 0.05), 1.0 - exp(-dt * 5.0))
	_badan.position.y = 0.006 * sin(g.waktu * 23.0 + position.x)

func _acak() -> float:
	return randf_range(1.6, 3.0)
