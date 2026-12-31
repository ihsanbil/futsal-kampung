extends "res://scripts/tetangga.gd"
## Badan pemain lain di kampung. Letaknya datang dari jaringan sepuluh kali per detik dan ditampilkan sedikit terlambat,
## lalu dihaluskan, jadi langkahnya tetap mulus. Geraknya memakai padan gerak yang sama dengan pemain sendiri.

const Hidup = preload("res://scripts/hidup.gd")
const Motor = preload("res://scripts/motor.gd")
const Topi = preload("res://scripts/topi.gd")
const Tas = preload("res://scripts/tas.gd")
const BolaBentuk = preload("res://scripts/ball.gd")
const TUNDA := 0.16            # detik di belakang kabar terakhir
const HALUS := 0.09

var nomor_kampung := 0
var _kabar := []               # [detik, letak, hadap, laju, keadaan]
var _laju := Vector3.ZERO
var _yaw := 0.0
var _roda = null
var _jenis_roda := -1          # nomor kendaraannya, -1 jalan kaki
var _bola: MeshInstance3D = null

func siap_online(g, kit_: Dictionary, benih_: int) -> void:
	jenis = "online"
	setup(g, 0, 4, kit_, benih_)
	set_nama(String(kit_["Nama"]), int(kit_["Nomor"]))
	Tas.pasang(model, int(kit_["Tampil"].get("tas", 0)))
	pakai_luwes()
	boneka = true
	batas = Vector2(200, 200)
	collision_layer = 0
	collision_mask = 0

func berganti(kit_: Dictionary, benih_: int) -> void:
	kit = kit_
	benih = benih_
	dandani(model, kit, benih)
	Tas.lepas(model)
	Tas.pasang(model, int(kit["Tampil"].get("tas", 0)))
	set_nama(String(kit["Nama"]), int(kit["Nomor"]))

func terima(s: Array) -> void:
	if _kabar.is_empty():
		_yaw = s[2]
		taruh(s[1], Vector3(-sin(_yaw), 0, -cos(_yaw)))
	elif s[0] - _kabar[-1][0] > 0.25:      # tadi diam: jangan merayap pelan ke letak barunya
		var d: Array = _kabar[-1].duplicate()
		d[0] = s[0] - 0.1
		_kabar.append(d)
	_kabar.append(s)
	while _kabar.size() > 12:
		_kabar.pop_front()

func gaya(klip: String) -> void:
	if naik == null and visible:
		aksi(klip)

## Selalu berjalan, juga waktu badannya terlalu jauh untuk digambar, supaya jaraknya tetap benar.
func ikuti_kabar(dt: float) -> void:
	bicara_t = maxf(0.0, bicara_t - dt)
	if bicara_t <= 0.0:
		bicara = ""
	action_t = maxf(0.0, action_t - dt)
	if _kabar.is_empty():
		return
	var t := Time.get_ticks_msec() * 0.001 - TUNDA
	while _kabar.size() > 2 and _kabar[1][0] <= t:
		_kabar.pop_front()
	var a: Array = _kabar[0]
	var b: Array = _kabar[1] if _kabar.size() > 1 else a
	var u: float = clampf((t - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0)
	var ke: Vector3 = (a[1] as Vector3).lerp(b[1], u)
	var keadaan: int = b[4] if u > 0.5 else a[4]
	hadir = keadaan & 4 == 0
	_naik_turun(keadaan >> 3 if keadaan & 1 != 0 and hadir else -1)
	var p := global_position
	if p.distance_to(ke) > 4.0:      # menumpang angkot atau baru pulang laga
		_laju = Vector3.ZERO
		p = ke
	# pegas teredam kritis: tidak pernah melewati sasaran, lajunya selalu menyambung
	var w := 2.0 / HALUS
	var x := w * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var beda := p - ke
	var tmp := (_laju + beda * w) * dt
	_laju = (_laju - tmp * w) * e
	p = ke + (beda + tmp) * e
	_yaw = lerp_angle(_yaw, lerp_angle(a[2], b[2], u), 1.0 - exp(-dt * 16.0))
	if _roda != null:
		_roda.ikuti(p, _yaw, Vector2(_laju.x, _laju.z).length(), dt)
	else:
		ikut(p, _laju, _yaw, dt)
	_atur_bola(keadaan & 2 != 0 and hadir and visible, dt)

func langkah_warga(_dt: float) -> void:
	var aku: Vector3 = game.me.global_position
	tatap = aku + Vector3(0, 1.62, 0) if global_position.distance_to(aku) < 4.0 and flat_speed() < 1.0 else null

func _naik_turun(no: int) -> void:
	if no == _jenis_roda:
		return
	if _roda != null:
		var r = _roda
		_roda = null
		if r is Motor:
			Topi.lepas(model)
		r.turuni()
		r.queue_free()
	_jenis_roda = no
	if no >= 0:
		var x: Array = Hidup.dari_nomor(no)
		_roda = Hidup.buat(x[0], x[1])
		game.add_child(_roda)
		_roda.global_transform = Transform3D(Basis(Vector3.UP, _yaw + PI * 0.5), global_position)
		_roda.naiki(self)
		if _roda is Motor:
			Topi.helm(model, "hitam")

func _atur_bola(ya: bool, dt: float) -> void:
	if ya and _bola == null:
		_bola = BolaBentuk.bentuk()
		_bola.top_level = true
		add_child(_bola)
		_bola.global_position = global_position + facing * 0.6 + Vector3(0, 0.11, 0)
	elif not ya and _bola != null:
		_bola.queue_free()
		_bola = null
	if _bola != null:
		var j := flat_speed()
		var ke := global_position + facing * (0.5 + 0.05 * j + 0.08 * sin(Time.get_ticks_msec() * 0.012) * minf(j, 1.0)) + kiri() * -0.08 + Vector3(0, 0.11, 0)
		var geser := ke - _bola.global_position
		_bola.global_position = _bola.global_position.lerp(ke, 1.0 - exp(-dt * 14.0))
		if j > 0.2:
			_bola.global_basis = Basis(facing.cross(Vector3.UP).normalized() * -1.0, j / 0.11 * dt) * _bola.global_basis

func pulang() -> void:
	if _roda != null:
		_naik_turun(-1)
	queue_free()

# warga biasa menanggapi pemain di sini; pemain lain mengatur dirinya sendiri
func tonton(_klip: String) -> void:
	pass

func minggir() -> void:
	pass

func mulai_bicara() -> void:
	pass
