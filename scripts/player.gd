extends CharacterBody3D
## Satu pemain: badan, seragam, gerak, stamina, dan lapisan gerakan.
##
## Kaki dan badan digerakkan klip di assets/gerakan.res (dibuat tools/bake_gerakan.gd):
##  - langkah: ruang campur 2D menurut kecepatan maju dan samping terhadap arah badan, jadi pemain
##    bisa mundur dan bergeser sambil tetap menghadap bola
##  - aksi: dua slot bergantian supaya aksi baru melebur dari aksi sebelumnya
##  - di atas semuanya kepala dan bahu mengikuti bola (lirik.gd)

const MODEL := preload("res://assets/pemain.glb")
const GERAKAN := preload("res://assets/gerakan.res")
const KAIN := preload("res://shaders/kain.gdshader")
const KULIT := preload("res://shaders/kulit.gdshader")
const FONT := preload("res://assets/font/BowlbyOne-Regular.ttf")
const Efek = preload("res://scripts/fx.gd")
const Lembut = preload("res://scripts/lembut.gd")
const LIPATAN := preload("res://assets/bahan/kain.png")
const Lirik = preload("res://scripts/lirik.gd")

const CYCLE := 0.8        # semua siklus langkah 24 bingkai pada 30 fps
# [klip, arah (samping kiri, maju), kecepatan m/s saat kaki pas di lantai pada skala waktu 1]
# (angka ketiga dicetak tools/bake_gerakan.gd dari rekaman gerak orang asli)
const LANGKAH := [["jalan", Vector2(0, 1.4), 1.56], ["joging", Vector2(0, 3.0), 2.97], ["lari", Vector2(0, 5.1), 4.44], ["sprint", Vector2(0, 7.1), 4.96],
	["mundur", Vector2(0, -2.2), 1.25], ["geser_ki", Vector2(2.4, 0), 1.70], ["geser_ka", Vector2(-2.4, 0), 1.70]]
const GIRING := [["jalan", 1.2, 1.56], ["giring", 3.4, 2.97], ["lari", 5.2, 4.44], ["sprint", 7.4, 4.96]]
const LAMA_GOCEK := {"geser": 0.38, "gunting": 0.48, "tarik": 0.46}
const LENGAN := ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

# aksi: [klip, skala waktu, kekakuan pegas saat masuk (lembut.gd), lebur keluar, berapa detik badan terkunci]
const AKSI := {
	"tembak": ["tembak", 1.0, 26.0, 0.22, 0.34], "oper": ["oper", 1.0, 26.0, 0.18, 0.2], "lambung": ["lambung", 1.0, 26.0, 0.2, 0.26],
	"rebut": ["rebut", 1.0, 22.0, 0.2, 0.0], "sapu": ["sapu", 1.0, 20.0, 0.2, 0.0], "sandung": ["sandung", 1.0, 20.0, 0.2, 0.0],
	"gocek_ki": ["gocek_ki", 1.0, 24.0, 0.14, 0.0], "gocek_ka": ["gocek_ka", 1.0, 24.0, 0.14, 0.0],
	"gunting_ki": ["gunting_ki", 1.0, 22.0, 0.14, 0.0], "gunting_ka": ["gunting_ka", 1.0, 22.0, 0.14, 0.0], "tarik": ["tarik", 1.0, 22.0, 0.16, 0.0],
	"rem_ki": ["rem_ki", 1.0, 20.0, 0.22, 0.0], "rem_ka": ["rem_ka", 1.0, 20.0, 0.22, 0.0],
	"kontrol": ["kontrol", 1.0, 20.0, 0.14, 0.0], "terbang_ki": ["terbang_ki", 1.0, 26.0, 0.25, 0.0], "terbang_ka": ["terbang_ka", 1.0, 26.0, 0.25, 0.0],
	"tangkap": ["tangkap", 1.0, 24.0, 0.2, 0.3], "lempar": ["lempar", 1.0, 16.0, 0.25, 0.5],
	"tinju": ["tinju", 1.0, 12.0, 0.35, 2.0], "kecewa": ["kecewa", 1.0, 7.0, 0.5, 2.6],
	"joget": ["joget", 1.0, 9.0, 0.4, 3.0], "sorak": ["sorak", 1.0, 12.0, 0.3, 1.6],
}

var team := 0
var role := 0
var number := 10
var nama := ""
var game = null
var facing := Vector3(1, 0, 0)
var move_dir := Vector3.ZERO
var sprinting := false
var hadap = null          # Vector3: tetap menghadap titik ini sambil bergerak (bertahan, kiper)
var stamina := 1.0
var kick_cool := 0.0
var tackle_cool := 0.0
var stun := 0.0
var slide_t := 0.0
var hold_t := 0.0
var action_t := 0.0
var dive_t := 0.0
var dive_side := 0.0
var dive_laju := 4.7
var rebut_t := 0.0        # kaki sedang menjulur merebut bola
var kebal_t := 0.0        # baru menguasai bola, belum bisa direbut
var gocek_t := 0.0        # sedang mengocek: gerak badan dan bola ditentukan gocekannya
var gocek_cool := 0.0
var _rem_t := 0.0         # pose mengerem sedang tampil
var ledak_t := 0.0        # sesaat sesudah gocekan: melesat
var gocek_jenis := ""
var gocek_maju := Vector3.ZERO
var gocek_sisi := Vector3.ZERO
var _gocek_v := 0.0
var siap := false         # sedang mengayun kaki, bola belum lepas
var arah_tendang := Vector3.ZERO
var tunggu := false       # sudah di posisi, jangan bergeser untuk selisih kecil
var arah_ai := Vector3.ZERO
var pikir_t := 0.0        # giliran berpikir komputer, beda tiap pemain
var base_speed := 5.3
var sprint_speed := 7.3
var model: Node3D
var anim: AnimationPlayer
var tree: AnimationTree
var lirik = null
var lembut = null
var gait_phase := 0.0
var lapis_lengan := ""     # "pesawat" atau "pegang" atau kosong
var tegang := 0.0          # 0 santai, 1 kuda-kuda
var _bt: AnimationNodeBlendTree
var _slot := 0
var _slot_t := [0.0, 0.0]
var _idle_t := 0.0
var _move_w := 0.0
var _ball_w := 0.0
var _lapis_w := 0.0
var _tegang_w := 0.0
var _blend := Vector2.ZERO
var _dust_t := 0.0
var _yaw_rate := 0.0
var _accel := Vector3.ZERO
var _lean := Vector2.ZERO
var _lean_v := Vector2.ZERO
var _nomor_l: Label3D
var _nama_l: Label3D

static var _mat_cache := {}

# ------------------------------------------------------------------ penampilan
static func _kain(warna: Color, aksen: Color, bagian: int, motif: int) -> ShaderMaterial:
	var ck := "kain%s%s%d%d" % [warna.to_html(), aksen.to_html(), bagian, motif]
	if not _mat_cache.has(ck):
		var m := ShaderMaterial.new()
		m.shader = KAIN
		m.set_shader_parameter("warna", warna)
		m.set_shader_parameter("aksen", aksen)
		m.set_shader_parameter("bagian", bagian)
		m.set_shader_parameter("motif", motif)
		m.set_shader_parameter("kain", LIPATAN)
		_mat_cache[ck] = m
	return _mat_cache[ck]

static func _polos(src: Material, warna: Color, jenis := 0.0) -> ShaderMaterial:
	var ck := "polos%d%s" % [src.get_instance_id(), warna.to_html()]
	if not _mat_cache.has(ck):
		var m := ShaderMaterial.new()
		m.shader = KULIT
		m.set_shader_parameter("warna", warna)
		m.set_shader_parameter("jenis", jenis)
		if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
			m.set_shader_parameter("gambar", (src as BaseMaterial3D).albedo_texture)
		_mat_cache[ck] = m
	return _mat_cache[ck]

const KULIT_NADA := [Color(1.0, 0.97, 0.94), Color(0.86, 0.8, 0.76), Color(0.94, 0.89, 0.86), Color(0.76, 0.69, 0.64), Color(0.9, 0.85, 0.8)]
const RAMBUT := [Color("1a1412"), Color("17120f"), Color("2b1a12"), Color("141414"), Color("8a4b1c")]
const SEPATU := [Color("f4f4f4"), Color("ff7a00"), Color("22c0d6"), Color("ffd21f"), Color("e83e8c")]

## Seragam, warna kulit, rambut, sepatu, kepalan tangan, dan proporsi badan.
static func dandani(root: Node, w: Dictionary, benih := 0) -> void:
	var jersey: Color = w.get("Jersey", Color("c8102e"))
	var aksen: Color = w.get("Aksen", Color("ffc21a"))
	var motif: int = w.get("Motif", 0)
	var gundul := benih % 5 == 3
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = mi
		for i in m3.mesh.get_surface_count():
			var src: Material = m3.mesh.surface_get_material(i)
			if src == null:
				continue
			var out: Material = null
			match src.resource_name:
				"Jersey":
					out = _kain(jersey, aksen, 0, motif)
				"Celana":
					out = _kain(w.get("Celana", Color("f4f4f4")), aksen, 1, 0)
				"Kaos kaki":
					out = _kain(w.get("Kaos kaki", jersey), aksen, 2, 0)
				"Kulit":
					out = _polos(src, KULIT_NADA[benih % KULIT_NADA.size()])
				"Sepatu":
					out = _polos(src, SEPATU[(benih * 3 + 1) % SEPATU.size()], 2.0)
				"Rambut":
					out = _polos(src, Color("5a4032") if gundul else RAMBUT[benih % RAMBUT.size()], 1.0)
				"MI_Hair_1":
					out = _polos(src, RAMBUT[benih % RAMBUT.size()].lightened(0.25) * 2.2, 1.0)
					m3.visible = not gundul
				"Mata":
					out = _polos(src, Color.WHITE, 2.0)
			if out != null:
				m3.set_surface_override_material(i, out)
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	# jari setengah menggenggam; tidak pernah disentuh klip gerakan
	var ap := find_anim(root)
	if ap != null and ap.has_animation("kepal"):
		var a := ap.get_animation("kepal")
		for t in a.get_track_count():
			var b := sk.find_bone(a.track_get_path(t).get_concatenated_subnames())
			if b >= 0:
				sk.set_bone_pose_rotation(b, a.track_get_key_value(t, 0))
	# kepala sedikit lebih besar supaya terbaca dari kamera jauh
	for it in [["Head", 1.06]]:
		sk.set_bone_pose_scale(sk.find_bone(it[0]), Vector3.ONE * float(it[1]))
	(root as Node3D).scale = Vector3.ONE * (0.97 + 0.015 * float((benih * 7) % 5))

## Pasang gerakan pada model untuk dipakai di menu: putar satu klip berulang.
static func pasang_gerakan(root: Node) -> AnimationPlayer:
	var ap := find_anim(root)
	if ap != null and not ap.has_animation_library("g"):
		ap.add_animation_library("g", GERAKAN)
	return ap

static func find_anim(root: Node) -> AnimationPlayer:
	var list := root.find_children("*", "AnimationPlayer", true, false)
	if list.size() > 0:
		return list[0] as AnimationPlayer
	return null

static func _tulisan(sk: Skeleton3D, y: float, ukuran: float) -> Label3D:
	var at: BoneAttachment3D = sk.get_node_or_null("Punggung")
	if at == null:
		at = BoneAttachment3D.new()
		at.name = "Punggung"
		sk.add_child(at)
		at.bone_name = "spine_03"
	var l := Label3D.new()
	l.font = FONT
	l.font_size = 64
	l.pixel_size = ukuran / 64.0
	l.outline_size = 10
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var target := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Vector3(0, y, -0.158))
	at.add_child(l)
	l.transform = sk.get_bone_global_rest(sk.find_bone("spine_03")).affine_inverse() * target
	return l

func setup(g, t: int, r: int, colors: Dictionary, benih := 0) -> void:
	game = g
	team = t
	role = r
	number = [1, 4, 7, 11, 10][r]
	model = MODEL.instantiate()
	add_child(model)
	dandani(model, colors, benih)
	model.rotation.y = PI
	anim = pasang_gerakan(model)
	gait_phase = fposmod(benih * 0.37, 1.0)
	_idle_t = benih * 0.83
	pikir_t = 0.03 * (benih % 8)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	_nomor_l = _tulisan(sk, 1.27, 0.2)
	_nama_l = _tulisan(sk, 1.43, 0.052)
	var gelap: bool = (colors.get("Jersey", Color.RED) as Color).get_luminance() < 0.55
	for l in [_nomor_l, _nama_l]:
		l.modulate = Color.WHITE if gelap else Color("1d1a2b")
		l.outline_modulate = Color("1d1a2b") if gelap else Color.WHITE
	lembut = Lembut.new()
	sk.add_child(lembut)
	lirik = Lirik.new()
	sk.add_child(lirik)
	_build_tree()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	collision_layer = 2
	collision_mask = 2
	if r == 0:
		base_speed = 5.0
		sprint_speed = 6.6

func set_nama(n: String, no: int) -> void:
	nama = n
	number = no
	_nomor_l.text = str(no)
	_nama_l.text = n.to_upper()

# ------------------------------------------------------------------ pohon gerakan
static func _klip(n: String) -> AnimationNodeAnimation:
	var an := AnimationNodeAnimation.new()
	an.animation = "g/" + n
	return an

func _build_tree() -> void:
	if anim == null:
		return
	tree = AnimationTree.new()
	tree.root_node = NodePath("..")
	model.add_child(tree)
	tree.add_animation_library("g", GERAKAN)
	_bt = AnimationNodeBlendTree.new()
	var ruang := AnimationNodeBlendSpace2D.new()
	ruang.min_space = Vector2(-8, -8)
	ruang.max_space = Vector2(8, 8)
	for l in LANGKAH:
		ruang.add_blend_point(_klip(l[0]), l[1])
	var garis := AnimationNodeBlendSpace1D.new()
	garis.min_space = 0.0
	garis.max_space = 8.0
	for l in GIRING:
		garis.add_blend_point(_klip(l[0]), l[1])
	_bt.add_node("ruang", ruang)
	_bt.add_node("garis", garis)
	_bt.add_node("diam", _klip("diam"))
	_bt.add_node("siaga", _klip("kiper_siaga" if role == 0 else "siaga"))
	for n in ["ruang", "garis", "diam", "siaga"]:
		_bt.add_node("t_" + n, AnimationNodeTimeSeek.new())
		_bt.connect_node("t_" + n, 0, n)
	_bt.add_node("tegang", AnimationNodeBlend2.new())
	_bt.connect_node("tegang", 0, "t_diam")
	_bt.connect_node("tegang", 1, "t_siaga")
	_bt.add_node("bola", AnimationNodeBlend2.new())
	_bt.connect_node("bola", 0, "t_ruang")
	_bt.connect_node("bola", 1, "t_garis")
	_bt.add_node("bergerak", AnimationNodeBlend2.new())
	_bt.connect_node("bergerak", 0, "tegang")
	_bt.connect_node("bergerak", 1, "bola")
	var lapis := AnimationNodeBlend2.new()
	lapis.filter_enabled = true
	for b in LENGAN:
		lapis.set_filter_path(NodePath("Rig/Skeleton3D:" + b), true)
	_bt.add_node("lapis_klip", _klip("pesawat"))
	_bt.add_node("lapis", lapis)
	_bt.connect_node("lapis", 0, "bergerak")
	_bt.connect_node("lapis", 1, "lapis_klip")
	var prev := "lapis"
	for i in 2:
		_bt.add_node("aksi_klip%d" % i, _klip("oper"))
		_bt.add_node("aksi_ts%d" % i, AnimationNodeTimeScale.new())
		_bt.add_node("aksi%d" % i, AnimationNodeOneShot.new())
		_bt.connect_node("aksi_ts%d" % i, 0, "aksi_klip%d" % i)
		_bt.connect_node("aksi%d" % i, 0, prev)
		_bt.connect_node("aksi%d" % i, 1, "aksi_ts%d" % i)
		prev = "aksi%d" % i
	_bt.connect_node("output", 0, prev)
	tree.tree_root = _bt
	tree.active = true

## Mainkan satu aksi. Mengembalikan lama badan terkunci.
func aksi(n: String, lama := -1.0, skala := 1.0) -> void:
	if tree == null or not AKSI.has(n):
		return
	_rem_t = 0.0
	var d: Array = AKSI[n]
	_slot = 1 - _slot
	var os: AnimationNodeOneShot = _bt.get_node("aksi%d" % _slot)
	os.fadein_time = 0.0      # peralihan masuk ditangani lembut.gd
	os.fadeout_time = d[3]
	(_bt.get_node("aksi_klip%d" % _slot) as AnimationNodeAnimation).animation = "g/" + String(d[0])
	tree.set("parameters/aksi_ts%d/scale" % _slot, float(d[1]) * skala)
	tree.set("parameters/aksi%d/request" % _slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	tree.set("parameters/aksi%d/request" % (1 - _slot), AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	lembut.picu(float(d[2]))
	var kunci: float = lama if lama > 0.0 else float(d[4]) / skala
	action_t = kunci
	# klip berulang (joget, sorak) harus dihentikan sendiri
	_slot_t[_slot] = kunci if GERAKAN.get_animation(d[0]).loop_mode != Animation.LOOP_NONE else 0.0
	_slot_t[1 - _slot] = 0.0

## Mengerem dari lari: badan condong ke belakang, kaki yang sedang di depan menahan.
func _rem(cur: float) -> void:
	if cur < 4.0 or _rem_t > 0.0 or stun > 0.0 or siap or action_t > 0.0 or rebut_t > 0.0 or velocity.normalized().dot(facing) < 0.6:
		return
	aksi("rem_ka" if absf(gait_phase - 0.5) < 0.25 else "rem_ki")
	_rem_t = 0.62

func hentikan_aksi() -> void:
	if tree == null:
		return
	for i in 2:
		tree.set("parameters/aksi%d/request" % i, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		_slot_t[i] = 0.0
	lembut.picu(12.0)
	action_t = 0.0

# ------------------------------------------------------------------ arah badan
func face_dir(d: Vector3) -> void:
	d.y = 0
	if d.length() > 0.01:
		facing = d.normalized()
		rotation.y = atan2(-facing.x, -facing.z)
		_yaw_rate = 0.0

## Pindah seketika (awal babak, latihan) tanpa jejak gerak di antara dua bingkai.
func taruh(p: Vector3, arah := Vector3.ZERO) -> void:
	global_position = p
	velocity = Vector3.ZERO
	move_dir = Vector3.ZERO
	_accel = Vector3.ZERO
	stun = 0.0
	slide_t = 0.0
	dive_t = 0.0
	siap = false
	rebut_t = 0.0
	gocek_t = 0.0
	ledak_t = 0.0
	hadap = null
	if arah.length() > 0.01:
		face_dir(arah)
	hentikan_aksi()
	if lembut != null:
		lembut.mulai_ulang()
	reset_physics_interpolation()

func face_toward(p: Vector3) -> void:
	hadap = p

func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func kiri() -> Vector3:
	return Vector3(facing.z, 0, -facing.x)

## Putar badan dengan kecepatan putar yang naik turun halus, bukan langsung penuh.
func _turn_toward(d: Vector3, dt: float, rate: float) -> float:
	var diff := wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI)
	var want := clampf(diff * 11.0, -rate, rate)
	_yaw_rate = lerpf(_yaw_rate, want, 1.0 - exp(-dt * 22.0))
	var step := _yaw_rate * dt
	if absf(step) > absf(diff) and step * diff > 0.0:
		step = diff
	rotation.y += step
	facing = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	return diff

func luncur() -> void:
	slide_t = 0.55
	aksi("sapu")

## Gocekan. geser: bola dipindah ke sisi itu; gunting: kaki melingkari bola, badan menipu ke sisi
## sebaliknya; tarik: bola diinjak lalu dibawa berbalik.
func gocek(jenis: String, maju: Vector3, sisi: Vector3) -> void:
	gocek_jenis = jenis
	gocek_maju = maju
	gocek_sisi = sisi
	gocek_t = LAMA_GOCEK[jenis]
	gocek_cool = 1.0
	_gocek_v = maxf(0.0, velocity.dot(maju))
	var ke_kiri: bool = sisi.dot(Vector3(maju.z, 0, -maju.x)) > 0.0
	match jenis:
		"geser":
			aksi("gocek_ki" if ke_kiri else "gocek_ka")
		"gunting":
			aksi("gunting_ki" if ke_kiri else "gunting_ka")
		_:
			aksi("tarik")

func _fase_gocek() -> float:
	return 1.0 - gocek_t / float(LAMA_GOCEK[gocek_jenis])

func _laju_gocek() -> Vector3:
	var u := _fase_gocek()
	match gocek_jenis:
		"geser":
			return gocek_maju * lerpf(maxf(_gocek_v * 0.7, 1.0), 4.2, u) + gocek_sisi * 5.4 * sin(PI * minf(u * 1.15, 1.0))
		"gunting":
			return gocek_maju * lerpf(maxf(_gocek_v * 0.45, 0.6), 3.4, u * u) + gocek_sisi * (-1.2 * sin(PI * u / 0.4) if u < 0.4 else 5.6 * sin(PI * 0.62 * (u - 0.4) / 0.6))
	return gocek_maju * (_gocek_v * maxf(0.0, 1.0 - u * 3.0) - 3.8 * smoothstep(0.3, 1.0, u))

## Tempat bola selama gocekan.
func bola_gocek() -> Vector3:
	var u := _fase_gocek()
	var p := global_position
	match gocek_jenis:
		"geser":
			return p + gocek_maju * 0.4 + gocek_sisi * lerpf(-0.2, 0.3, smoothstep(0.1, 0.6, u))
		"gunting":
			return p + gocek_maju * 0.46 + gocek_sisi * 0.22 * smoothstep(0.6, 1.0, u)
	return p + gocek_maju * lerpf(0.46, -0.46, smoothstep(0.15, 0.85, u)) + Vector3(-gocek_maju.z, 0, gocek_maju.x) * 0.2

func terbang(sisi: float, jarak := 2.0) -> void:
	dive_laju = jarak / 0.42
	dive_t = 0.42
	dive_side = sisi
	stun = 1.05
	aksi("terbang_ki" if kiri().z * sisi > 0.0 else "terbang_ka")

# ------------------------------------------------------------------ gerak
func _physics_process(dt: float) -> void:
	kick_cool = maxf(0.0, kick_cool - dt)
	tackle_cool = maxf(0.0, tackle_cool - dt)
	stun = maxf(0.0, stun - dt)
	action_t = maxf(0.0, action_t - dt)
	gocek_cool = maxf(0.0, gocek_cool - dt)
	ledak_t = maxf(0.0, ledak_t - dt)
	if gocek_t > 0.0 and (stun > 0.0 or siap or game.ball.holder != self):
		gocek_t = 0.0
	for i in 2:
		if _slot_t[i] > 0.0:
			_slot_t[i] -= dt
			if _slot_t[i] <= 0.0:
				tree.set("parameters/aksi%d/request" % i, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	var v := Vector3(velocity.x, 0, velocity.z)
	var v0 := v
	if slide_t > 0.0:
		slide_t -= dt
		v = facing * lerpf(1.2, 8.8, pow(clampf(slide_t / 0.55, 0.0, 1.0), 0.8))
		if slide_t <= 0.0:
			stun = 0.75
	elif dive_t > 0.0:
		dive_t -= dt
		v = Vector3(0, 0, dive_side * dive_laju * lerpf(0.6, 1.4, clampf(dive_t / 0.42, 0.0, 1.0)))
	elif gocek_t > 0.0:
		gocek_t -= dt
		v = v.lerp(_laju_gocek(), 1.0 - exp(-dt * 24.0))
		if gocek_jenis == "tarik" and _fase_gocek() > 0.25:
			_turn_toward((-gocek_maju + kiri() * 0.05).normalized(), dt, 13.0)
		if gocek_t <= 0.0:
			ledak_t = 0.5
		_accel = Vector3.ZERO
	else:
		var spd := base_speed
		var want := move_dir.limit_length(1.0)
		var sprint_now := sprinting and stamina > 0.05 and want.length() > 0.6
		if sprint_now:
			spd = sprint_speed
			stamina = maxf(0.0, stamina - dt * (0.12 if not game.jurus(team, "kilat") else 0.08))
		else:
			stamina = minf(1.0, stamina + dt * (0.1 if want.length() < 0.3 else 0.055))
		var bawa: bool = game != null and game.ball.holder == self
		if bawa:
			spd *= 0.88 if ledak_t <= 0.0 else 1.12
		if game.jurus(team, "bangkit") and game.score[team] < game.score[1 - team]:
			spd *= 1.05
		var kunci := 1.0
		if stun > 0.0:
			kunci = 0.12
		elif siap:
			kunci = 0.55
		elif action_t > 0.0:
			kunci = 0.35
		var target := want * spd * kunci
		var cur := v.length()
		if siap and arah_tendang.length() > 0.1:
			_turn_toward(arah_tendang, dt, 20.0)
		elif hadap != null and not sprint_now and stun <= 0.0:
			# tetap menghadap bola: mundur dan bergeser lebih lambat daripada maju
			var d: Vector3 = hadap - global_position
			d.y = 0
			if d.length() > 0.15:
				_turn_toward(d.normalized(), dt, 7.0)
			if target.length() > 0.1:
				target *= lerpf(0.66, 1.0, clampf(target.normalized().dot(facing) * 0.5 + 0.5, 0.0, 1.0))
		elif want.length() > 0.12 and stun <= 0.0 and not siap:
			var diff := _turn_toward(want.normalized(), dt, lerpf(13.0, 7.5, clampf(cur / sprint_speed, 0.0, 1.0)))
			# belok tajam saat kencang: tancap rem dulu, baru meledak ke arah baru
			if absf(diff) > 1.5 and cur > 3.0:
				target *= 0.25
			else:
				target = facing * target.length() * 0.7 + target * 0.3
		else:
			_yaw_rate = lerpf(_yaw_rate, 0.0, 1.0 - exp(-dt * 14.0))
			if want.length() < 0.12:
				_rem(cur)
		_rem_t = maxf(0.0, _rem_t - dt)
		# niat berlari lagi: lepaskan pose mengerem begitu badan sudah pelan
		if _rem_t > 0.05 and action_t <= 0.0 and target.length() > 1.0:
			_rem_t = 0.0
			hentikan_aksi()
		# percepatan mengikuti selisih kecepatan: awal meledak, akhir melandai
		var maju := target.length() > cur
		var gas := (15.0 if ledak_t <= 0.0 else 24.0) if maju else 16.0
		var a := ((target - v) * (6.5 if maju else 7.5)).limit_length(gas)
		_accel = _accel.lerp(a, 1.0 - exp(-dt * 26.0))
		v += _accel * dt
	velocity = Vector3(v.x, 0, v.z)
	move_and_slide()
	var p := global_position
	p.y = 0
	p.x = clampf(p.x, -21.5, 21.5)
	p.z = clampf(p.z, -11.2, 11.2)
	global_position = p
	hadap = null
	_condong(dt, (v - v0) / maxf(dt, 0.001))

## Pose dihitung tiap bingkai layar, bukan tiap langkah fisika, supaya mulus di fps berapa pun.
func _process(dt: float) -> void:
	_update_anim(dt)

## Badan condong ke arah percepatan lewat pegas, jadi berhenti mendadak terasa beratnya.
func _condong(dt: float, a: Vector3) -> void:
	var tx := 0.0
	var tz := 0.0
	if slide_t <= 0.0 and dive_t <= 0.0:
		a = a.limit_length(20.0)
		tx = clampf(a.dot(facing) * 0.011, -0.17, 0.14)
		tz = clampf(-a.dot(kiri()) * 0.0125, -0.2, 0.2)
	var tujuan := Vector2(tx, tz)
	_lean_v += ((tujuan - _lean) * 150.0 - _lean_v * 19.0) * dt
	_lean += _lean_v * dt
	model.rotation.x = -_lean.x
	model.rotation.z = -_lean.y

## Fase langkah kaki. Bola saat digiring ikut fase ini, jadi dipisah dari pose agar bisa diuji tanpa gambar.
func maju_fase(dt: float) -> float:
	var s := flat_speed()
	var vb := Vector2(velocity.dot(kiri()), velocity.dot(facing))
	# berputar di tempat memakai langkah geser kecil, bukan meluncur
	if s < 1.0:
		vb.x += clampf(_yaw_rate * 0.22, -1.2, 1.2) * (1.0 - s)
	_blend = _blend.lerp(vb, 1.0 - exp(-dt * 14.0))
	var laju := _blend.length()
	_move_w = move_toward(_move_w, clampf((laju - 0.15) / 0.75, 0.0, 1.0), dt * 6.0)
	if _move_w > 0.001:
		gait_phase = fposmod(gait_phase + dt * _irama(_blend, laju) / CYCLE, 1.0)
	return laju

func _update_anim(dt: float) -> void:
	if tree == null or game == null:
		return
	var s := flat_speed()
	var with_ball: bool = game.ball.holder == self and not game.ball.in_hands
	_ball_w = move_toward(_ball_w, 1.0 if with_ball else 0.0, dt * 6.0)
	var laju := maju_fase(dt)
	_idle_t += dt
	_tegang_w = move_toward(_tegang_w, tegang, dt * 3.0)
	_lapis_w = move_toward(_lapis_w, 1.0 if lapis_lengan != "" else 0.0, dt * 7.0)
	if lapis_lengan != "":
		(_bt.get_node("lapis_klip") as AnimationNodeAnimation).animation = "g/" + lapis_lengan
	tree.set("parameters/ruang/blend_position", _blend)
	tree.set("parameters/garis/blend_position", laju)
	tree.set("parameters/t_ruang/seek_request", gait_phase * CYCLE)
	tree.set("parameters/t_garis/seek_request", gait_phase * CYCLE)
	tree.set("parameters/t_diam/seek_request", fposmod(_idle_t, GERAKAN.get_animation("diam").length))
	tree.set("parameters/t_siaga/seek_request", fposmod(_idle_t, 1.6))
	tree.set("parameters/tegang/blend_amount", _tegang_w)
	tree.set("parameters/bola/blend_amount", _ball_w)
	tree.set("parameters/bergerak/blend_amount", _move_w)
	tree.set("parameters/lapis/blend_amount", _lapis_w)
	lirik.sasaran = game.ball.global_position
	lirik.kuat = 0.0 if (slide_t > 0.0 or dive_t > 0.0 or stun > 0.3 or lapis_lengan == "pegang" or game.celebrate_p == self) else 1.0
	lembut.tapak = Settings.quality > 0 and slide_t <= 0.0 and dive_t <= 0.0 and stun < 0.5
	if s > 6.0 and Settings.quality > 0:
		_dust_t -= dt
		if _dust_t <= 0.0:
			_dust_t = 0.3
			Efek.dust(game, global_position + facing * -0.2)

## Skala waktu siklus supaya telapak tidak meluncur pada kecepatan ini.
static func _irama(v: Vector2, laju: float) -> float:
	var a := absf(v.x) / maxf(0.001, absf(v.x) + absf(v.y))
	var maju: float = LANGKAH[4][2]
	if v.y >= 0.0:
		maju = LANGKAH[3][2]
		for i in 3:
			var p0: float = LANGKAH[i][1].y
			var p1: float = LANGKAH[i + 1][1].y
			if laju <= p1:
				maju = lerpf(LANGKAH[i][2], LANGKAH[i + 1][2], clampf((laju - p0) / (p1 - p0), 0.0, 1.0))
				break
	return clampf(laju / lerpf(maju, LANGKAH[5][2], a), 0.45, 2.3)
