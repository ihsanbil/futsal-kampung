extends Control
## Foto kepala pemain: modelnya sendiri dipotret sekali di ruang kecil terpisah, lalu disimpan sebagai gambar.

const Pemain = preload("res://scripts/player.gd")
const Lancar = preload("res://scripts/lancar.gd")
const L := 192
const MAKS_FOTO := 72      # tiap foto 192x192 berjenjang; tanpa batas cache tumbuh terus di HP standar

static var _foto := {}         # kunci dandanan -> ImageTexture
static var _antre := {}        # kunci yang sedang dipotret
static var _jalan := 0

## HP lemah memotret wajah satu per satu. Tiga model penuh sekaligus
## di tab Wajah membuat pemain utama hilang dan menu tersendat.
static func batas_jalan() -> int:
	if Settings.pc or Settings.grafis >= 2:
		return 3
	return 1 if Settings.grafis == 0 else 2

static func ukuran() -> int:
	return 128 if not Settings.pc and Settings.grafis == 0 else L

var gambar: Texture2D
var latar := Color("3f8fc4")
var bulat := true
var tepi := Color("dfe8f4")
var dekat := false              # kepala memenuhi foto
var _kunci := ""

## w: seragam seperti untuk Pemain.dandani, termasuk "Tampil".
func pasang(w: Dictionary, benih: int) -> void:
	_kunci = "%d%s%s" % [benih, dekat, var_to_str(w)]
	gambar = _foto.get(_kunci)
	set_process(gambar == null and DisplayServer.get_name() != "headless")
	if gambar == null and DisplayServer.get_name() != "headless":
		if not _antre.has(_kunci):
			_antre[_kunci] = true
			_potret(_kunci, w, benih, dekat)
	queue_redraw()

func _process(_dt: float) -> void:
	if gambar == null and _foto.has(_kunci):
		gambar = _foto[_kunci]
		set_process(false)
		queue_redraw()

## Statis: layar yang memintanya boleh ditutup selagi fotonya dibuat.
static func _potret(kunci: String, w: Dictionary, benih: int, rapat := false) -> void:
	var pohon := Engine.get_main_loop() as SceneTree
	var akar := pohon.root
	while _jalan >= batas_jalan():      # bergantian, supaya layar berisi banyak wajah tidak tersendat
		await pohon.process_frame
	_jalan += 1
	var vp := SubViewport.new()
	vp.size = Vector2i(ukuran(), ukuran())
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Lancar.msaa_menu()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4d2e4")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-32, -38, 0)
	s.light_color = Color("ffe6c8")
	s.light_energy = 1.15
	vp.add_child(s)
	var m := Pemain.MODEL.instantiate() as Node3D
	vp.add_child(m)
	Pemain.dandani(m, w, benih)
	m.scale = Vector3.ONE
	m.rotation_degrees.y = -14
	m.get_node("Rupa")._kedip_t = 9.0
	Pemain.pasang_gerakan(m).play("g/diam")
	var c := Camera3D.new()
	c.fov = 14 if rapat else 20
	c.position = Vector3(0, 1.685 if rapat else 1.64, 1.42)
	vp.add_child(c)
	akar.add_child.call_deferred(vp)
	await vp.ready
	c.make_current()
	for i in 3:
		await pohon.process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.generate_mipmaps()
	_foto[kunci] = ImageTexture.create_from_image(img)
	while _foto.size() > MAKS_FOTO:
		_foto.erase(_foto.keys()[0])      # yang paling lama; yang sedang tampil tetap dipegang kontrolnya
	_antre.erase(kunci)
	_jalan -= 1
	vp.queue_free()

func _draw() -> void:
	lukis(self, Rect2(Vector2.ZERO, size), gambar, latar, bulat, tepi)

static func lukis(ci: CanvasItem, r: Rect2, g: Texture2D, dasar: Color, lingkar: bool, garis: Color) -> void:
	if not lingkar:
		if dasar.a > 0.0:
			ci.draw_rect(r, dasar.darkened(0.25))
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), Color(dasar, 0.6))
		if g != null:
			ci.draw_texture_rect(g, r, false)
		if garis.a > 0.0:
			ci.draw_rect(r, garis, false, 2.0)
		return
	var c := r.get_center()
	var j := minf(r.size.x, r.size.y) * 0.5
	ci.draw_circle(c, j, garis, true, -1.0, true)
	ci.draw_circle(c, j - 3.0, dasar, true, -1.0, true)
	if g == null:
		return
	var p := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 48:
		var a := Vector2.from_angle(TAU * i / 48.0)
		p.append(c + a * (j - 3.0))
		uv.append(a * 0.5 + Vector2(0.5, 0.5))
	ci.draw_colored_polygon(p, Color.WHITE, uv, g)
