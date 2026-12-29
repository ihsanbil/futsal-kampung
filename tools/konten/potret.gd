extends Node
## Mengambil bahan video pendek dari laga sungguhan yang dimainkan joki lewat tombol.
## Tiap momen: waktu dihentikan, kamera mengitari pemain lewat beberapa titik (warna dan kedalaman), lalu waktu jalan lagi.
## olah.py merangkai titik-titik itu jadi gerak kamera yang mulus dan menyapunya dengan cincin.
## Lingkungan: KE folder, DAFTAR berkas JSON {lapangan, benih, lawan, detik, kuota: {momen: jumlah}, gerak}.
const Match = preload("res://scripts/match.gd")
const Joki = preload("res://tools/film/joki.gd")
const DALAM := "shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
uniform bool tera = false;
uniform sampler2D d : hint_depth_texture, filter_nearest;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(d, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	float j = clamp(-v.z / v.w / 80.0, 0.0, 0.9999);
	ALBEDO = 0.25 + 0.7 * (tera ? vec3(SCREEN_UV.x) : vec3(j, fract(j * 16.0), fract(j * 256.0)));
}"
const TIK := 5                    # titik kamera saat waktu berhenti
var ke := OS.get_environment("KE")
var m
var cam: Camera3D
var kuad: MeshInstance3D
var polos: Environment
var kuota := {}
var gerak := {}                   # momen: berapa gambar sesudah waktu jalan lagi
var no := 0
var tikus := 0                    # tik terakhir mengambil momen
var rng := RandomNumberGenerator.new()

static func tim(n: String) -> Dictionary:
	var o := {"id": n, "motif": 0, "latih": {}, "kekuatan": 0.5, "celana": "f4f4f4", "logo_bentuk": 0, "logo_warna": "f2b705"}
	match n:
		"kita":
			o.merge({"nama": "Tim Gang", "kode": "RT", "jersey": "c8102e", "kaos": "c8102e", "kiper": "7fcdf2",
				"pemain": [{"nama": "Dodi", "nomor": 1, "tampil": {"badan": 1}}, {"nama": "Bek", "nomor": 4}, {"nama": "Yuda", "nomor": 10}, {"nama": "Sayap", "nomor": 11}, {"nama": "Ardi", "nomor": 7, "tampil": {"sepatu": 2, "sepatu2": 0}}]})
		"galih":
			o.merge({"nama": "Tim Hitam", "kode": "HTM", "jersey": "17181d", "kaos": "17181d", "kiper": "f0a020", "motif": 0,
				"pemain": [{"nama": "Kiper", "nomor": 1}, {"nama": "Belakang", "nomor": 3}, {"nama": "Kiri", "nomor": 8}, {"nama": "Kanan", "nomor": 9}, {"nama": "Galih", "nomor": 5, "tampil": {"sepatu": 5}}]})
		_:
			var w: Array = {"biru": ["1f5fd1", "ffd21f"], "hijau": ["1fa34a", "ff7a00"], "ungu": ["7b2fd0", "2fb457"], "putih": ["f4f4f4", "c8102e"], "oranye": ["ff7a00", "1b1b20"]}.get(n, ["1f5fd1", "ffd21f"])
			o.merge({"nama": n, "kode": n.left(3).to_upper(), "jersey": w[0], "kaos": w[0], "kiper": w[1], "celana": "1b1b20" if n in ["putih", "oranye"] else "f4f4f4",
				"pemain": [1, 3, 6, 8, 9].map(func(x: int) -> Dictionary: return {"nama": n + str(x), "nomor": x})})
	return o

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ke)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("DAFTAR")))
	seed(int(d["benih"]))
	rng.seed = int(d["benih"]) * 7 + 1
	kuota = d["kuota"]
	gerak = d.get("gerak", {})
	Settings.pilih_grafis(2)
	Settings.otomatis = false
	Settings.show_fps = false
	Settings.komentar = false
	Settings.level = 0
	var vp := get_viewport()
	vp.disable_3d = true
	RenderingServer.render_loop_enabled = false
	# penyaring tekstur miring sangat lambat tanpa kartu grafis; di dinding dan daun tidak kelihatan bedanya
	for x in ["bangunan", "daun"]:
		var sh: Shader = load("res://shaders/%s.gdshader" % x)
		sh.code = sh.code.replace("_mipmap_anisotropic", "_mipmap")
	m = Match.new({"mode": "laga", "lapangan": d["lapangan"], "tim": [Data.tim_laga(tim("kita")), Data.tim_laga(tim(d["lawan"]))]})
	m.process_mode = PROCESS_MODE_PAUSABLE
	add_child(m)
	m.rng.seed = int(d["benih"])
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.far = 300.0
	add_child(cam)
	kuad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	kuad.mesh = q
	kuad.extra_cull_margin = 16384.0
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = DALAM
	kuad.material_override = sm
	kuad.position.z = -1.0
	kuad.visible = false
	cam.add_child(kuad)
	polos = Environment.new()
	polos.background_mode = Environment.BG_COLOR
	polos.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	print("SIAP ", Time.get_ticks_msec())
	var joki = Joki.new(m)
	joki.gocekan = d.get("gocek", ["stepover", "elastico", "putar", "panna"])
	var skor := [0, 0]
	var lama := {}
	for i in int(d["detik"]) * 60:
		tikus += 1
		await get_tree().process_frame
		joki.langkah()
		m.hud.visible = false
		bersih()
		var p = m.ball.holder
		if kuota.values().max() <= 0:
			break
		if m.score != skor:
			skor = m.score.duplicate()
			for k in 14:
				await get_tree().process_frame
			await momen("gol", m.ball.global_position, null, 150.0)
			lama["rayakan"] = i + 75
			continue
		if int(lama.get("rayakan", 0)) == i and i > 0:
			var c = m.celebrate_p if m.celebrate_p != null else null
			if c != null and is_instance_valid(c):
				await momen("rayakan", c.global_position, c, 165.0)
			continue
		if m.state == "kickoff" and i > 40:
			await momen("awal", Vector3.ZERO, null, 20.0)
			continue
		if m.state != "play" or tikus < 110:
			continue
		for k in m.team_players[0] + m.team_players[1]:
			if k.role == 0 and k.slide_t <= 0.0 and k.global_position.y > 0.22:
				await momen("tepis", k.global_position, k, 200.0)
				break
			if k.slide_t > 0.12:
				await momen("rebut", k.global_position, k, 120.0)
				break
		if p == null or p.role == 0:
			continue
		if p.gocek_t > 0.0 and p._fase_gocek() > 0.4:
			await momen("gocek", p.global_position, p, 150.0)
		elif p.siap and p.team == 0:
			for k in 5:
				await get_tree().process_frame
			await momen("tembak", p.global_position, p, 35.0)
		elif p.velocity.length() > 5.0:
			await momen("lari" if p.team == 0 else "lawan", p.global_position, p, 140.0 if rng.randf() < 0.6 else 25.0)
	get_tree().quit()

## Penanda pemain dan bidikan tidak ikut terekam.
func bersih() -> void:
	for n in [m.marker_ring, m.target_ring, m.marker_tri]:
		if n != null:
			n.transparency = 1.0
			n.layers = 0
			for a in n.find_children("*", "GeometryInstance3D", true, false):
				a.layers = 0

func arah(sudut: float, s: float) -> Vector3:
	return Vector3(s, 0, 0).rotated(Vector3.UP, deg_to_rad(sudut))

func letak(pusat: Vector3, sudut: float, s: float, jauh: float, tinggi: float) -> Vector3:
	var v := pusat - arah(sudut, s) * jauh
	v.y = tinggi
	return v

## Seberapa lega pandangan dari a ke b: jarak pemain lain terdekat dari garis pandang.
func lega(a: Vector3, b: Vector3, kecuali) -> float:
	if absf(a.x) > 21.0 or absf(a.z) > 11.2:
		return -1.0
	var r := 9.0
	for p in m.semua:
		if p == kecuali:
			continue
		var q: Vector3 = p.global_position
		r = minf(r, Geometry3D.get_closest_point_to_segment(q, Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z)).distance_to(q))
	return r

func simpan(nama: String, ada_dalam: bool) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(nama + ".jpg", 0.95)
	if ada_dalam:
		kuad.visible = true
		_polosi(true)
		cam.environment = polos
		var dunia: Environment = get_viewport().find_world_3d().environment
		var olah := dunia != null and dunia.adjustment_enabled
		if olah:
			dunia.adjustment_enabled = false
		get_viewport().debug_draw = Viewport.DEBUG_DRAW_UNSHADED
		await RenderingServer.frame_post_draw
		var g := get_viewport().get_texture().get_image()
		g.convert(Image.FORMAT_RGB8)
		var f := FileAccess.open(nama + ".dep", FileAccess.WRITE)
		f.store_buffer(g.get_data())
		f = null
		kuad.visible = false
		cam.environment = null
		_polosi(false)
		if olah:
			dunia.adjustment_enabled = true
		get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED

## Kedalaman tidak butuh warna: bahan yang padat diganti polos supaya cepat.
var _bahan := {}
var _rata := StandardMaterial3D.new()
func _polosi(ya: bool) -> void:
	if not ya:
		for n in _bahan:
			if is_instance_valid(n):
				n.material_override = _bahan[n]
		_bahan.clear()
		return
	_rata.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rata.cull_mode = BaseMaterial3D.CULL_DISABLED
	for n in m.find_children("*", "MeshInstance3D", true, false):
		if not n.is_visible_in_tree() or n.mesh == null or n.mesh.get_surface_count() == 0:
			continue
		var b: Material = n.get_active_material(0)
		if b is ShaderMaterial and b.shader != null and not b.shader.code.contains("discard") and not b.shader.code.contains("ALPHA") and not b.shader.code.contains("POSITION"):
			_bahan[n] = n.material_override
			n.material_override = _rata

func catat(fokus) -> Dictionary:
	var t := cam.global_transform
	var o := {"b": [t.basis.x, t.basis.y, t.basis.z, t.origin].map(func(v: Vector3) -> Array: return [v.x, v.y, v.z]), "fov": cam.fov,
		"bola": [m.ball.global_position.x, m.ball.global_position.y, m.ball.global_position.z], "orang": []}
	for p in m.semua:
		o["orang"].append([p.global_position.x, p.global_position.y, p.global_position.z, p.nama, p.team, p.velocity.length(), p == fokus])
	return o

func momen(jenis: String, pusat: Vector3, p, sudut: float) -> void:
	if int(kuota.get(jenis, 0)) <= 0:
		return
	kuota[jenis] -= 1
	tikus = 0
	var s: float = m.attack_sign(p.team) if p != null else (1.0 if pusat.x > 0.0 else -1.0)
	var jauh: float = {"gol": 7.5, "awal": 10.5, "tembak": 4.6, "tepis": 5.6, "rayakan": 4.2}.get(jenis, 4.4)
	var tinggi := rng.randf_range(0.7, 1.5) if jenis != "awal" else 3.4
	var sapuan := rng.randf_range(22.0, 32.0)
	# pilih sisi yang paling lega dan tidak tertutup pemain lain
	var pilih := [-9.0, 0.0, 1.0]
	for tanda in [1.0, -1.0]:
		for geser in [0.0, 25.0, -25.0, 50.0]:
			var a: float = sudut * tanda + geser
			for putar in [1.0, -1.0]:
				var l := minf(lega(letak(pusat, a, s, jauh, 1.0), pusat, p), lega(letak(pusat, a + sapuan * putar, s, jauh, 1.0), pusat, p)) - absf(geser) * 0.012
				if l > pilih[0]:
					pilih = [l, a, putar]
	if pilih[0] < 0.25:
		kuota[jenis] += 1
		return
	var bidik := pusat + Vector3(0, 0.85 if p != null else 0.7, 0)
	get_tree().paused = true
	m.cam.current = false
	cam.make_current()
	cam.fov = 50.0
	get_viewport().disable_3d = false
	RenderingServer.render_loop_enabled = true
	var nama := "%s/%s-%02d-%s" % [ke, OS.get_environment("NAMA"), no, jenis]
	no += 1
	var data := {"jenis": jenis, "diam": [], "gerak": [], "ukuran": [get_window().size.x, get_window().size.y], "siapa": p.nama if p != null else "", "tim": p.team if p != null else -1}
	for i in TIK:
		var u := float(i) / (TIK - 1)
		cam.global_position = letak(pusat, pilih[1] + sapuan * pilih[2] * (u - 0.5), s, jauh * lerpf(1.12, 0.94, u), tinggi + 0.5 * (1.0 - u))
		cam.look_at(bidik)
		if i == 0:
			await RenderingServer.frame_post_draw
		data["diam"].append(catat(p))
		if no == 1 and i == 0:      # lembar tera: perubahan nada warna saat digambar dibalik lagi di olah.py
			(kuad.material_override as ShaderMaterial).set_shader_parameter("tera", true)
			await simpan(ke + "/tera-" + OS.get_environment("NAMA"), true)
			(kuad.material_override as ShaderMaterial).set_shader_parameter("tera", false)
		await simpan("%s-d%d" % [nama, i], true)
	get_tree().paused = false
	var beda := cam.global_position - bidik
	var lihat := bidik
	var n_gerak := int(gerak.get(jenis, 0))
	if n_gerak > 0:
		get_viewport().scaling_3d_scale = 0.75
		for i in n_gerak:
			RenderingServer.render_loop_enabled = false
			for k in 2:
				await get_tree().process_frame
				m.hud.visible = false
				bersih()
				Engine.time_scale = 1.0
			var sasar: Vector3 = (p.global_position + Vector3(0, 0.85, 0)) if p != null else Vector3(m.ball.global_position.x, 0.8, m.ball.global_position.z)
			if p != null:
				var bola: Vector3 = m.ball.global_position
				sasar += (Vector3(bola.x, sasar.y, bola.z) - sasar).limit_length(6.0) * clampf(i / 40.0, 0.0, 0.45)
			lihat = lihat.lerp(sasar, 0.13)
			beda = beda.rotated(Vector3.UP, deg_to_rad(0.12 * pilih[2])) * (1.0 + 0.0022)
			cam.global_position = lihat + beda
			cam.look_at(lihat)
			cam.make_current()
			RenderingServer.render_loop_enabled = true
			data["gerak"].append(catat(p))
			await simpan("%s-g%03d" % [nama, i], false)
	get_viewport().scaling_3d_scale = 1.0
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true
	var f := FileAccess.open(nama + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	print("JADI ", nama.get_file(), " ", Time.get_ticks_msec())
