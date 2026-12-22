extends Node
## Menu utama ikon: Main, Latihan, Pengaturan. Latar belakang arena 3D dengan pemain siaga.

const Match = preload("res://scripts/match.gd")
const Pemain = preload("res://scripts/player.gd")
const Lapangan = preload("res://scripts/field.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const Ikon = preload("res://scripts/icons.gd")

var _menu: Node = null
var _match: Node = null
var _settings_panel: Control = null

func _ready() -> void:
	show_menu()

func _clear() -> void:
	get_tree().paused = false
	if _menu != null:
		_menu.queue_free()
		_menu = null
	if _match != null:
		_match.queue_free()
		_match = null

func show_menu() -> void:
	_clear()
	var root := Node3D.new()
	add_child(root)
	_menu = root
	Lapangan.build(root, Settings.quality)
	var cam := Camera3D.new()
	cam.fov = 38.0
	root.add_child(cam)
	cam.position = Vector3(-2.2, 1.6, 5.2)
	cam.look_at(Vector3(-0.6, 1.05, 0), Vector3.UP)
	cam.current = true
	var colors := {"Jersey": Color("c8102e"), "Kaos kaki": Color("c8102e"), "Celana": Color("f4f4f4")}
	var model: Node3D = Pemain.MODEL.instantiate()
	root.add_child(model)
	model.position = Vector3(0.2, 0, 0)
	model.rotation.y = deg_to_rad(-25)
	Pemain.paint(model, colors)
	var ap := Pemain.find_anim(model)
	Pemain.prepare_anims(ap)
	if ap != null and ap.has_animation("diam"):
		ap.play("diam")
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var title := Label.new()
	title.text = "FUTSAL KAMPUNG"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color("8e0b20"))
	title.add_theme_constant_override("outline_size", 14)
	title.position = Vector2(48, 36)
	ui.add_child(title)
	var col := VBoxContainer.new()
	col.position = Vector2(56, 150)
	col.add_theme_constant_override("separation", 22)
	ui.add_child(col)
	var play = IconButton.new()
	play.kind = "main"
	play.round_shape = false
	play.caption = "Main"
	play.caption_size = 28
	play.bg = Color("c8102e")
	play.custom_minimum_size = Vector2(340, 170) * Settings.button_scale
	play.pressed.connect(func() -> void: start_match(false))
	col.add_child(play)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	var items := [["latihan", "Latihan", Color("1f7ae0"), func() -> void: start_match(true)], ["atur", "Atur", Color("3a4a6b"), _open_settings]]
	for it in items:
		var b = IconButton.new()
		b.kind = it[0]
		b.caption = it[1]
		b.round_shape = false
		b.bg = it[2]
		b.custom_minimum_size = Vector2(160, 130) * Settings.button_scale
		b.pressed.connect(it[3])
		row.add_child(b)

func start_match(latihan: bool) -> void:
	_clear()
	var m = Match.new()
	m.practice = latihan
	m.keluar.connect(_on_keluar)
	add_child(m)
	_match = m

func _on_keluar(tujuan: String) -> void:
	match tujuan:
		"ulang":
			start_match(false)
		"ulang_latihan":
			start_match(true)
		_:
			show_menu()

func _open_settings() -> void:
	if _settings_panel != null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 5
	_menu.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	_settings_panel = dim
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.17, 0.96)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	dim.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	_seg_row(v, "Bantuan bidik", ["Penuh", "Sedang", "Manual"], Settings.assist, func(i: int) -> void: Settings.assist = i)
	_seg_row(v, "Grafis", ["Ringan", "Bagus"], Settings.quality, func(i: int) -> void: Settings.quality = i)
	_seg_row(v, "Tampilkan fps", ["Tidak", "Ya"], 1 if Settings.show_fps else 0, func(i: int) -> void: Settings.show_fps = i == 1)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var lab := _label("Ukuran tombol")
	lab.custom_minimum_size = Vector2(230, 0)
	h.add_child(lab)
	var sl := HSlider.new()
	sl.min_value = 0.8
	sl.max_value = 1.4
	sl.step = 0.05
	sl.value = Settings.button_scale
	sl.custom_minimum_size = Vector2(330, 48)
	sl.value_changed.connect(func(x: float) -> void: Settings.button_scale = x)
	h.add_child(sl)
	v.add_child(h)
	var close = IconButton.new()
	close.kind = "kembali"
	close.bg = Color("1fa34a")
	close.custom_minimum_size = Vector2(96, 96)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_settings.bind(layer))
	v.add_child(close)
	await get_tree().process_frame
	panel.position = (dim.size - panel.size) * 0.5

func _close_settings(layer: Node) -> void:
	Settings.save_settings()
	layer.queue_free()
	_settings_panel = null
	show_menu()

func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color.WHITE)
	return l

func _seg_row(parent: Node, title: String, options: Array, current: int, on_pick: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var lab := _label(title)
	lab.custom_minimum_size = Vector2(230, 0)
	h.add_child(lab)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := Button.new()
		b.text = String(options[i])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(130, 56)
		b.add_theme_font_size_override("font_size", 22)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: on_pick.call(i))
		h.add_child(b)
	parent.add_child(h)
