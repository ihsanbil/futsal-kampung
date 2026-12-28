extends TextureRect
## Piala 3D yang berputar pelan, untuk layar menu. Geser jari untuk memutar.

const Piala = preload("res://scripts/piala.gd")
const Lancar = preload("res://scripts/lancar.gd")
var jenis := 4
var gelap := false
var laju := 0.5
var _vp: SubViewport
var _n: Node3D
var _seret := 0.0

func _init(j := 4, g := false) -> void:
	jenis = j
	gelap = g
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func _ready() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Lancar.msaa_menu()
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9fb6d2")
	env.ambient_light_energy = 0.4
	Piala.langit(env)
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for it in [[Vector3(-35, -30, 0), Color("fff0dd"), 1.0], [Vector3(-20, 125, 0), Color("38c8ff"), 1.2], [Vector3(-20, -125, 0), Color("ff8a4a"), 1.0]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = it[0]
		l.light_color = it[1]
		l.light_energy = it[2]
		_vp.add_child(l)
	var c := Camera3D.new()
	c.fov = 22.0
	c.position = Vector3(0, 0.66, 2.9)
	c.rotation_degrees.x = -3.5
	_vp.add_child(c)
	_n = Piala.buat(jenis, gelap)
	_vp.add_child(_n)
	resized.connect(_ukur)
	_ukur()

func _ukur() -> void:
	var s := get_viewport_rect().size
	var k := minf(1.0 if Settings.grafis <= 1 else 1.5, float(get_window().size.y) / maxf(1.0, s.y))      # Rendah tidak digambar lebih besar dari layarnya
	_vp.size = Vector2i(size * k).max(Vector2i(16, 16))
	texture = _vp.get_texture()

func _process(dt: float) -> void:
	# Seretan dihitung per detik, bukan per bingkai: di layar 120 Hz
	# putarannya dulu dua kali lebih cepat dan redamnya dua kali lebih singkat.
	_n.rotation.y += (0.0 if Settings.kurangi_gerak else laju) * dt + _seret * dt * 60.0
	_seret *= pow(0.86, dt * 60.0)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask != 0):
		_seret = e.relative.x * 0.01
