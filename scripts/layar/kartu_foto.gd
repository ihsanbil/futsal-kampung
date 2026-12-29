extends Button
## Kartu menu berfoto: potret dari dalam game memenuhi kartu, digelapkan di sisi tulisan.
## Tanpa foto, kartunya kaca biasa dengan benda (piala, kaos, bungkus kartu) di kanan.

const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")
static var _gelap: GradientTexture2D

var judul := ""
var sub := ""
var foto: Texture2D
var fokus := Vector2(0.5, 0.5)       # bagian foto yang tetap terlihat saat dipotong
var benda: Texture2D
var tinggi_benda := 0.8              # bagian dari tinggi kartu
var ikon := ""                       # ikon kode bila tidak ada foto dan benda
var warna_ikon := UI.KAIN
var utama := false                   # satu kartu paling penting: tepi jingga
var ukuran_judul := 30
var isian: Control                   # tempat pemanggil menaruh isi tambahan

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	pressed.connect(func() -> void: Suara.main("klik", 0.6))

func _ready() -> void:
	add_to_group("pilihan")
	tooltip_text = judul
	isian = Control.new()
	isian.set_anchors_preset(Control.PRESET_FULL_RECT)
	isian.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(isian)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 24
	v.offset_right = -20
	v.offset_bottom = -16
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if utama:
		v.alignment = BoxContainer.ALIGNMENT_BEGIN
		v.offset_top = 18
	add_child(v)
	for it in [[judul, ukuran_judul, UI.KAIN, true], [sub, 18, Color(UI.KAIN, 0.78), false]]:
		if it[0] == "":
			continue
		var l := Label.new()
		l.text = it[0]
		l.add_theme_font_override("font", UI.JUDUL if it[3] else UI.badan(500))
		l.add_theme_font_size_override("font_size", it[1])
		l.add_theme_color_override("font_color", it[2])
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)

static func _bayang() -> GradientTexture2D:
	if _gelap == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0.012, 0.035, 0.07, 0.95), Color(0.012, 0.035, 0.07, 0.70), Color(0.012, 0.035, 0.07, 0.0)])
		_gelap = GradientTexture2D.new()
		_gelap.gradient = g
		_gelap.width = 128
		_gelap.height = 128
	return _gelap

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var k = Kaca.buat({"sudut": [16.0, 16.0, 16.0, 16.0]})
	var p: PackedVector2Array = k._titik(r)
	var terang := 1.0 if get_draw_mode() == DRAW_NORMAL else 1.22
	if foto != null:
		# Foto menutup seluruh kartu tanpa gepeng.
		var uk := foto.get_size()
		var s := maxf(size.x / uk.x, size.y / uk.y)
		var tampak := size / s / uk
		var awal := (Vector2.ONE - tampak) * fokus
		var uv := PackedVector2Array()
		for t in p:
			uv.append(awal + t / size * tampak)
		draw_colored_polygon(p, Color(terang, terang, terang), uv, foto)
		# Gelap dari sisi tulisan: dari kiri untuk kartu utama, dari bawah untuk yang lain.
		var uv2 := PackedVector2Array()
		for t in p:
			uv2.append(Vector2(clampf(t.x / size.x * 1.15, 0.01, 0.99) if utama else clampf((1.0 - t.y / size.y) * 1.25, 0.01, 0.99), 0.5))
		draw_colored_polygon(p, Color.WHITE, uv2, _bayang())
	else:
		var isi := PackedColorArray()
		for t in p:
			isi.append(Color(0.075, 0.150, 0.225, 0.92).lerp(Color(0.025, 0.055, 0.095, 0.94), t.y / size.y) * Color(terang, terang, terang))
		draw_polygon(p, isi)
	if benda != null:
		var t := size.y * tinggi_benda
		var b := benda.get_size() * (t / benda.get_size().y)
		draw_texture_rect(benda, Rect2(Vector2(size.x - b.x - 18.0, (size.y - t) * 0.5), b), false)
	elif foto == null and ikon != "":
		var u := minf(size.y * 0.46, 118.0)
		UI.Ikon.draw(self, ikon, Vector2(size.x - u * 0.5 - 24.0, u * 0.5 + 26.0), u, warna_ikon)
	p.append(p[0])
	draw_polyline(p, UI.CABAI if utama else Color(0.55, 0.75, 0.9, 0.42), 3.0 if utama else 1.5, true)
