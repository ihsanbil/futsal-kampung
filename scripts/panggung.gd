extends SubViewport
## Panggung pemain 3D untuk semua layar menu: latarnya tembus pandang, jadi pemain bisa berdiri di depan panel.
## Letak pemain ditulis dalam ukuran layar (tempat kaki dan tinggi badan), bukan meter.

const Tas = preload("res://scripts/tas.gd")
const Pemain = preload("res://scripts/player.gd")
const Bola = preload("res://scripts/ball.gd")
const Tangan = preload("res://scripts/tangan.gd")
const Lancar = preload("res://scripts/lancar.gd")
const FOV := 24.0
const TINGGI_ORANG := 1.80

var cam: Camera3D
var _sisa := 0             # bingkai kosong yang masih ditunggu sebelum panggung dimatikan
var lingkungan: Environment
var tokoh := []                # [{model, ap, jari, bola, bayang, klip}]
var _layar := Vector2(1280, 720)
var _biru: OmniLight3D
var _jingga: OmniLight3D

func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Lancar.msaa_menu()      # ikut mutu pemain, bukan selalu 4x di HP lemah
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	physics_object_picking = false

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9c0dc")
	env.ambient_light_energy = 0.55
	var tegas := Settings.pc and Settings.grafis > 0      # komputer: badan berbayang sendiri, terang-gelapnya seperti foto studio
	if tegas:
		env.ambient_light_energy = 0.34
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_white = 4.0
		env.tonemap_exposure = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	lingkungan = env
	add_child(we)
	var utama := DirectionalLight3D.new()
	utama.rotation_degrees = Vector3(-34, -30, 0)
	utama.light_color = Color("fff0dd")
	utama.light_energy = 1.75 if tegas else 1.05
	if tegas:
		utama.rotation_degrees = Vector3(-38, -42, 0)
		utama.shadow_enabled = true
		utama.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		utama.directional_shadow_max_distance = 12.0
		utama.shadow_bias = 0.03
		utama.shadow_normal_bias = 0.6
		utama.shadow_blur = 1.6
	add_child(utama)
	# dua cahaya tepi, biru dari kiri belakang dan jingga dari kanan belakang
	for it in [[Vector3(-28, 128, 0), Color("38c8ff"), 0.95], [Vector3(-28, -128, 0), Color("ff8a4a"), 0.85]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = it[0]
		l.light_color = it[1]
		l.light_energy = it[2] * (1.7 if tegas else 1.0)
		l.light_specular = 0.12      # tanpa bayangan, kilap belakang menembus sampai pangkal hidung
		add_child(l)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.position = Vector3.ZERO
	add_child(cam)
	cam.current = true

## Ukuran layar rancangan dan titik gambarnya; dipanggil tiap layar dibuka.
func ukur(layar: Vector2, piksel: Vector2) -> void:
	_layar = layar
	msaa_3d = Lancar.msaa_menu()      # mutu baru langsung terpasang tanpa mulai ulang
	var cap := float(Settings.baris) if Settings.baris > 0 else 1440.0
	if not Settings.pc and Settings.grafis <= 1:
		cap = minf(cap, 720.0)      # menu Sedang tidak perlu 900 baris transparan layar penuh
	var s := minf(1.0, cap / maxf(1.0, piksel.y))
	size = Vector2i(piksel * s).max(Vector2i(16, 16))

func kosongkan() -> void:
	for t in tokoh:
		t["model"].visible = false
	# Layar tanpa pemain tidak perlu menggambar viewport transparan
	# layar penuh tiap bingkai. Itu beban tetap menu di HP lemah.
	# Sekali lagi digambar kosong dulu: kalau langsung dimatikan, pemain
	# layar sebelumnya tertinggal seperti bayangan di belakang panel.
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_sisa = 2
	if is_inside_tree() and not get_tree().process_frame.is_connected(_padam):
		get_tree().process_frame.connect(_padam)

## Bingkai kosong sudah tergambar: matikan, kecuali layar baru sudah memajang pemain lagi.
## Ditunggu dua bingkai: ketukan jari diproses sebelum gambar, jadi satu bingkai saja bisa mendahului gambarnya.
func _padam() -> void:
	_sisa -= 1
	if _sisa > 0:
		return
	get_tree().process_frame.disconnect(_padam)
	if render_target_update_mode == SubViewport.UPDATE_ONCE:
		render_target_update_mode = SubViewport.UPDATE_DISABLED

## Pemain ke-i berdiri dengan kaki di titik layar `kaki`, setinggi `tinggi`. kit seperti untuk Pemain.dandani.
func pajang(i: int, kit: Dictionary, benih: int, kaki: Vector2, tinggi: float, yaw := 0.0, klip := "g/injak", bola := true) -> Node3D:
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	while tokoh.size() <= i:
		tokoh.append(_buat())
	var t: Dictionary = tokoh[i]
	var m: Node3D = t["model"]
	m.visible = true
	var kunci := var_to_str(kit) + str(benih)
	if t["kunci"] != kunci:
		t["kunci"] = kunci
		Pemain.dandani(m, kit, benih)
		Tas.lepas(m)
		var tampil: Dictionary = kit.get("Tampil", {})
		if tampil.has("tas"):
			Tas.pasang(m, int(tampil["tas"]))
	m.get_node("Rupa").ekspresi = "ramah"
	var tan_ := tan(deg_to_rad(FOV * 0.5))
	var d := TINGGI_ORANG * _layar.y / (tinggi * 2.0 * tan_)
	m.position = Vector3((kaki.x - _layar.x * 0.5) / (_layar.y * 0.5) * tan_ * d, -(kaki.y - _layar.y * 0.5) / (_layar.y * 0.5) * tan_ * d, -d)
	t["yaw"] = yaw + rad_to_deg(atan2(-m.position.x, d)) * 0.6
	m.rotation.y = deg_to_rad(t["yaw"])
	t["bola"].visible = bola
	if klip != t["klip"]:
		t["klip"] = klip
		t["ap"].play(klip)
		t["ap"].seek(i * 0.9, true)
	return m

func _buat() -> Dictionary:
	var m := Pemain.MODEL.instantiate() as Node3D
	add_child(m)
	var bola := Bola.bentuk()
	bola.position = Vector3(0.155, Bola.R, 0.33)
	bola.rotation = Vector3(0.6, 0.4, 0.2)
	m.add_child(bola)
	var s := MeshInstance3D.new()      # bayangan lembut di kaki
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 0.95)
	s.mesh = q
	s.rotation_degrees.x = -90
	s.position = Vector3(0, 0.004, 0.06)
	var b := StandardMaterial3D.new()
	b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 0.72), Color(0, 0, 0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	b.albedo_texture = gt
	s.material_override = b
	m.add_child(s)
	return {"model": m, "ap": Pemain.pasang_gerakan(m), "jari": Tangan.new(m.find_children("*", "Skeleton3D", true, false)[0], 1 + tokoh.size()), "bola": bola, "kunci": "", "klip": "", "yaw": 0.0}
