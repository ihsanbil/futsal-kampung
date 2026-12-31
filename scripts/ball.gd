extends RigidBody3D
## Bola futsal: memantul, menggelinding, menempel di kaki saat digiring, dipegang kiper.

const R := 0.11
const Medan = preload("res://scripts/medan.gd")
const Toko = preload("res://scripts/toko.gd")
const FASE_SENTUH := [0.93, 0.43]     # fase langkah saat kaki kiri dan kanan terayun ke depan, sesaat sebelum menapak
const SISI := {"punggung": 0.10, "dalam": 0.05, "luar": 0.15, "sol": 0.10}      # letak bola dari tengah badan

var corak := -1          # corak bola laga ini; -1 = pilihan toko sendiri, mabar diisi pilihan tuan rumah
var boneka := false      # tablet tamu: posisinya datang dari tuan rumah
var laju := Vector3.ZERO  # kecepatan kiriman saat boneka
var holder = null        # pemain yang menguasai bola
var last_touch = null
var last_team := -1
var in_hands := false
var shot_id := 0
var _t := 0.0
var _pantul_t := 0.0
var _laju_lalu := 0.0       # laju sebelum benturan terakhir; jaring meredam bola sampai diam, jadi laju sesudahnya nol
var _arah_sentuh := Vector3.ZERO      # arah dorongan sentuhan terakhir
var kaki := 1                         # kaki yang akan menyentuh berikutnya: 0 kiri, 1 kanan
var jenis := "punggung"               # bagian kaki yang dipakai: punggung, dalam, luar, sol
var kaki_lalu := 1
var jenis_lalu := "punggung"
var injak := 0.0                      # 1 = bola diam di bawah sol
var _siklus := 1.0                    # jarak ke sentuhan berikutnya dalam putaran langkah
var _sisa := 0.0
var _sisi := -0.09
var _sisi_lalu := -0.09
var _diam_t := 0.0
var _dipegang := false
var _diayun := false
var _geser := Vector3.ZERO
var _turun := 0.0              # tinggi bola di atas dada saat ditangkap
var _gelinding := 0.0

func setup() -> void:
	mass = 0.43
	continuous_cd = true
	linear_damp = 0.32
	angular_damp = 0.8
	collision_layer = 4
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35      # bola futsal memang sengaja kurang memantul
	pm.friction = 0.7
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = R
	cs.shape = sh
	add_child(cs)
	wujud = bentuk(corak)
	add_child(wujud)
	if preload("res://scripts/rupa.gd").cermin:
		var pm2 := ShaderMaterial.new()
		pm2.shader = preload("res://shaders/pantul_bola.gdshader")
		pm2.set_shader_parameter("gambar", wujud.material_override.albedo_texture)
		pm2.render_priority = 0
		var c := MeshInstance3D.new()
		c.mesh = wujud.mesh
		c.material_override = pm2
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_pantul)

## Corak yang benar-benar dipakai bola ini, dan apakah itu bola panda bercap.
func corak_pakai() -> int:
	return corak if corak >= 0 else Toko.pakai("bola")

func panda() -> bool:
	return corak_pakai() == Toko.PANDA

## Wujud bola saja, dipakai juga di menu.
static func bentuk(corak := -1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = R
	sm.height = R * 2
	sm.radial_segments = 40
	sm.rings = 20
	mi.mesh = sm
	mi.material_override = bahan(Toko.pakai("bola") if corak < 0 else corak)
	return mi

static var _bahan := {}
## Bahan bola menurut coraknya di toko.
static func bahan(n: int) -> StandardMaterial3D:
	n = clampi(n, 0, Toko.BARANG["bola"].size() - 1)
	if not _bahan.has(n):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/bola/bola%d.png" % n)
		m.normal_enabled = true
		m.normal_texture = load("res://assets/bola/jahitan.png")
		m.normal_scale = 0.8
		m.roughness = 0.3 if n in [2, 4, 6, 8] else 0.42
		m.metallic = 0.35 if n == 4 else 0.0
		_bahan[n] = m
	return _bahan[n]

## Bola mengenai lantai, tiang gawang, atau dinding.
func _pantul(b: Node) -> void:
	if b.get_meta("bunyi", "papan") != "pantul":
		lengkung_t = 0.0
	if holder != null or _t - _pantul_t < 0.09:
		return
	var v := linear_velocity
	var bunyi: String = b.get_meta("bunyi", "papan")
	if bunyi == "pantul":
		if absf(v.y) > 0.7:
			_pantul_t = _t
			Suara.main("pantul", clampf(absf(v.y) / 5.0, 0.12, 1.0), randf_range(0.94, 1.08), global_position)
	elif maxf(v.length(), _laju_lalu if bunyi == "jaring" else 0.0) > 1.5:
		_pantul_t = _t
		Suara.main(bunyi, clampf(maxf(v.length(), _laju_lalu if bunyi == "jaring" else 0.0) / 12.0, 0.25, 1.0), randf_range(0.96, 1.05), global_position)

func place(pos: Vector3) -> void:
	lengkung_t = 0.0
	holder = null
	in_hands = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = Vector3(pos.x, R, pos.z)
	reset_physics_interpolation()

## Dorongan ke samping selama bola terbang, untuk tembakan melengkung. Hilang begitu bola disentuh atau membentur sesuatu.
var lengkung := Vector3.ZERO
var lengkung_t := 0.0

func kick(vel: Vector3, by) -> void:
	lengkung_t = 0.0
	holder = null
	in_hands = false
	freeze = false
	linear_velocity = vel
	var side := Vector3(vel.z, 0, -vel.x)
	angular_velocity = side.normalized() * (vel.length() / R) * 0.5 if side.length() > 0.01 else Vector3.ZERO
	if by != null:
		last_touch = by
		last_team = by.team
		by.kick_cool = 0.35
	shot_id += 1

## Kecepatan yang terlihat, dari fisika atau dari kiriman tuan rumah.
func kecepatan() -> Vector3:
	return laju if boneka else linear_velocity

var wujud: MeshInstance3D
var alas := 0.0      # Jelajah: gambarnya naik setinggi lantai yang dilewati, letaknya tetap di tanah

func _physics_process(dt: float) -> void:
	if Medan.berlapis():
		alas = lerpf(alas, 0.0 if freeze else Medan.alas(global_position.x, global_position.z), 1.0 - exp(-dt * 16.0))
		wujud.position = global_basis.inverse() * Vector3(0, alas, 0)
	if boneka:
		return
	_t += dt
	_laju_lalu = linear_velocity.length()
	if not in_hands:
		_dipegang = false
	if holder == null:
		_arah_sentuh = Vector3.ZERO
		_semen_kasar(dt)
		if lengkung_t > 0.0:
			lengkung_t -= dt
			linear_velocity += lengkung * dt
		return
	lengkung_t = 0.0
	var p = holder
	if in_hands:
		freeze = true
		# dari titik ditangkap, bola ditarik ke dada; saat melempar, ke telapak. Tidak pernah berpindah seketika.
		var di: Vector3 = p.titik_pegang()
		if not _dipegang or _diayun != p.siap:
			_geser = (global_position - di).limit_length(1.4)
			_turun = 0.0 if p.siap else maxf(_geser.y, 0.0)
		_dipegang = true
		_diayun = p.siap
		_geser *= exp(-dt * (30.0 if p.siap else (5.5 if p.aksi_nama == "tangkap_atas" else 9.0)))
		global_position = di + _geser
		if _turun > 0.1 and _geser.y > 0.0:      # turun ke dada lewat depan muka, bukan menggesek muka
			global_position += p.facing * _geser.y * (1.0 - minf(_geser.y / _turun, 1.0))
		linear_velocity = Vector3.ZERO
		return
	freeze = false
	var jalur = p.jalur_bola(dt)
	if jalur != null:
		# bola melayang mengikuti gaya; gravitasi langkah ini dilunasi supaya tepat bertemu kaki, paha, atau kepala
		linear_velocity = (((jalur as Vector3) - global_position) / dt).limit_length(24.0) + Vector3(0, 9.8 * gravity_scale * dt, 0)
		angular_velocity = p.kiri() * -7.0
		_arah_sentuh = p.facing
		return
	var pv := Vector3(p.velocity.x, 0, p.velocity.z)
	var spd := pv.length()
	# Dribel sentuhan demi sentuhan. Bola terdorong lebih cepat dari pemain, melambat oleh gesekan, lalu tersusul tepat
	# di sentuhan berikutnya. Jaraknya parabola: 4 x puncak x tau x (1 - tau). Arah dorongan dikunci saat disentuh,
	# jadi bola tidak ikut berputar seperti ditempel di badan. Kaki dan cara sentuhnya dipilih _pilih_sentuh().
	var sisa := fposmod(FASE_SENTUH[kaki] - p.gait_phase, 1.0)
	var belok: float = _arah_sentuh.signed_angle_to(p.facing, Vector3.UP) if _arah_sentuh != Vector3.ZERO else 0.0
	var paksa: bool = _arah_sentuh == Vector3.ZERO or absf(belok) > 0.64
	if paksa or (sisa > 0.75 and _sisa < 0.25):
		_arah_sentuh = p.facing
		if spd > 1.2:
			Suara.main("sentuh", clampf(0.35 + spd / 9.0, 0.0, 1.0), randf_range(0.93, 1.08), global_position)
		if spd > 1.5 and global_position.y < R + 0.03:
			linear_velocity.y = randf_range(0.25, 0.4) + spd * (0.055 if Medan.aktif else 0.025)
		_pilih_sentuh(p, spd, belok if paksa else 0.0)
		sisa = fposmod(FASE_SENTUH[kaki] - p.gait_phase, 1.0)
	elif spd < 1.0:
		_arah_sentuh = _arah_sentuh.lerp(p.facing, 1.0 - exp(-dt * 12.0)).normalized()
	_sisa = sisa
	_diam_t = _diam_t + dt if spd < 0.4 and not p.siap and p.gocek_t <= 0.0 else 0.0
	injak = move_toward(injak, 1.0 if _diam_t > 0.45 else 0.0, dt * 3.5)
	var tau := clampf(1.0 - sisa / _siklus, 0.0, 1.0)
	var puncak := clampf((spd - 0.8) / 6.0, 0.0, 1.0) * 0.36 * lerpf(0.55, 1.0, _siklus * 2.0 - 1.0)
	var reach := 0.42 + 4.0 * puncak * tau * (1.0 - tau)
	if not p.siap:
		_sisi = lerpf(_sisi_lalu, SISI[jenis] * (1.0 if kaki == 0 else -1.0), smoothstep(0.0, 1.0, tau))
	if p.siap:
		reach = lerpf(0.44, 0.24, smoothstep(1.0, 4.0, spd)) if p.aksi_nama == "tumit_oper" else 0.44      # sambil lari, bola yang akan ditumit disusul dulu
		# di depan kaki yang akan menendang; untuk rabona di sebelah luar kaki tumpunya
		_sisi = lerpf(_sisi, (0.09 if p.kaki_tendang == 0 else -0.09) * (-3.2 if p.aksi_nama.begins_with("rabona") else 1.0), 1.0 - exp(-dt * 24.0))
	elif injak > 0.0:
		# berhenti: bola ditahan sol dan digulir pelan maju mundur
		reach = lerpf(reach, 0.33 + 0.045 * sin(_t * 2.3), injak)
		_sisi = lerpf(_sisi, -0.11, injak)
	var target: Vector3 = p.global_position + (p.facing if p.siap else _arah_sentuh) * reach + p.kiri() * _sisi
	if p.gocek_t > 0.0 and not p.siap:
		target = p.bola_gocek()
	var to := target - global_position
	to.y = 0
	var v := pv + to * (16.0 if p.siap else (20.0 if p.gocek_t > 0.0 else 14.0))
	linear_velocity = Vector3(v.x, minf(linear_velocity.y, 0.8), v.z)
	if global_position.y > R + 0.05:
		linear_velocity.y -= 9.8 * dt
	if spd > 0.2:
		angular_velocity = Vector3(pv.z, 0, -pv.x) / R

## Sentuhan berikutnya: pelan memakai dua kaki bergantian, kencang memakai satu kaki dan didorong lebih jauh,
## berbelok memakai kaki dalam atau kaki luar menurut arahnya.
func _pilih_sentuh(p, spd: float, belok: float) -> void:
	kaki_lalu = kaki
	jenis_lalu = jenis
	_sisi_lalu = _sisi
	var r := randf()
	if absf(belok) > 0.3:
		# kaki yang lebih dulu terayun; ke kiri = kaki kanan bagian dalam atau kaki kiri bagian luar
		kaki = 0 if fposmod(FASE_SENTUH[0] - p.gait_phase, 1.0) < fposmod(FASE_SENTUH[1] - p.gait_phase, 1.0) else 1
		jenis = "dalam" if (belok > 0.0) == (kaki == 1) else "luar"
	elif spd < 3.4:
		kaki = 1 - kaki
		jenis = "dalam" if r < 0.6 else ("sol" if r < 0.85 and spd < 2.6 else "luar")
	elif spd < 5.2 and r < 0.45:
		kaki = 1 - kaki
		jenis = "dalam" if r < 0.2 else "punggung"
	else:
		jenis = "luar" if r > 0.8 else "punggung"
	var sisa := fposmod(FASE_SENTUH[kaki] - p.gait_phase, 1.0)
	if sisa < 0.1:
		sisa += 1.0
	_siklus = clampf(sisa, 0.4, 1.0)

## Seberapa dekat tiap kaki dengan saat menyentuh bola: [kiri, kanan], masing-masing [bobot, cara].
func colek(fase: float, spd: float) -> Array:
	var hasil := [[0.0, jenis], [0.0, jenis]]
	var kuat := smoothstep(0.5, 1.3, spd)
	hasil[kaki] = [(1.0 - smoothstep(0.02, 0.2, fposmod(FASE_SENTUH[kaki] - fase, 1.0))) * kuat, jenis]
	var lepas := (1.0 - smoothstep(0.0, 0.11, fposmod(fase - FASE_SENTUH[kaki_lalu], 1.0))) * kuat
	if lepas > hasil[kaki_lalu][0]:
		hasil[kaki_lalu] = [lepas, jenis_lalu]
	if injak > hasil[1][0]:
		hasil[1] = [injak, "sol"]
	return hasil

## Bola yang menggelinding di semen tua melompat kecil dan sedikit berbelok saat mengenai retakan.
## Bola yang baru ditendang naik dibiarkan, supaya tembakan dan umpan lambungnya tidak jadi menyusur tanah.
func _semen_kasar(dt: float) -> void:
	if not Medan.aktif or freeze or global_position.y > R + 0.02 or linear_velocity.y > 0.6:
		return
	var v := Vector2(linear_velocity.x, linear_velocity.z)
	var laju := v.length()
	_gelinding -= laju * dt
	if laju > 2.0 and _gelinding <= 0.0:
		_gelinding = randf_range(0.5, 1.6)
		linear_velocity.y = randf_range(0.12, 0.30) + laju * 0.022
		v = v.rotated(randfn(0.0, 0.012))
		linear_velocity.x = v.x
		linear_velocity.z = v.y
