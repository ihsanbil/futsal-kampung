extends CanvasLayer
## Masuk lapangan: dua tim dan wasit berjalan keluar dari lorong selagi lapangannya disiapkan di belakang layar.
## Bisa dilewati dengan ketukan atau tombol apa pun begitu lapangannya siap.

signal selesai

const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")
const Dasar = preload("res://scripts/layar/dasar.gd")
const PapanLaga = preload("res://scripts/papan_laga.gd")
const Pemain = preload("res://scripts/player.gd")
const Bola = preload("res://scripts/ball.gd")
const Tangan = preload("res://scripts/tangan.gd")
const Wasit = preload("res://scripts/wasit.gd")
const Jinjing = preload("res://scripts/jinjing.gd")
const Lancar = preload("res://scripts/lancar.gd")
const LAMA := 7.5
const RUAS := 3.2              # panjang satu ruas lorong yang berulang
const LAJU := 1.25

## [judul, isi untuk layar sentuh, isi untuk stik, jalur bola di papan kecil]
const TIPS := [
	["Terobosan", "Oper ke ruang kosong di depan temanmu dengan tombol TEROBOS.", "Tahan {Y} untuk mengoper ke ruang kosong di depan temanmu.", [Vector2(0.35, 0.65), Vector2(0.78, 0.35)]],
	["Lindungi bola", "Lawan sulit merebut kalau badanmu di antara dia dan bola. Belokkan stik menjauh darinya.", "Lawan sulit merebut kalau badanmu di antara dia dan bola. Belokkan stik menjauh darinya.", [Vector2(0.55, 0.4), Vector2(0.45, 0.68)]],
	["Tembakan jauh", "Tahan TEMBAK sampai hampir penuh. Lewat garis putih, bolanya melambung.", "Tahan {X} sampai hampir penuh. Lewat garis putih, bolanya melambung.", [Vector2(0.5, 0.55), Vector2(0.96, 0.46)]],
	["Satu dua", "Oper, lalu langsung lari ke depan. Temanmu akan mengembalikan bolanya.", "Oper dengan {A}, lalu langsung lari ke depan. Temanmu akan mengembalikan bolanya.", [Vector2(0.3, 0.7), Vector2(0.52, 0.25), Vector2(0.75, 0.62)]],
	["Sapu bola", "SAPU dari samping atau depan. Dari belakang hampir pasti pelanggaran.", "Tekan {B} dari samping atau depan. Dari belakang hampir pasti pelanggaran.", [Vector2(0.62, 0.3), Vector2(0.4, 0.62)]],
	["Ganti pemain", "Yang lelah larinya berat dan operannya meleset. Ganti lewat tombol jeda.", "Yang lelah larinya berat dan operannya meleset. Ganti lewat jeda.", [Vector2(0.5, 0.95), Vector2(0.5, 0.55)]],
	["Tekan bersama", "Dekati pembawa bola dan tutup sudut opernya. Rebut saat bola lepas dari kakinya.", "Tahan {A} untuk menekan, tahan {X} supaya satu teman ikut.", [Vector2(0.6, 0.35), Vector2(0.45, 0.5)]],
	["Lambung", "Tahan TEROBOS sebentar untuk mengirim bola lewat atas kepala lawan.", "Tahan {B} untuk umpan jauh lewat atas kepala lawan.", [Vector2(0.15, 0.6), Vector2(0.8, 0.4)]],
	["Sorakan penonton", "Gocekan dan gol mengisi sorakan. Kalau penuh, tembakan kuat jadi tendangan geledek.", "Gocekan dan gol mengisi sorakan. Kalau penuh, tembakan kuat jadi tendangan geledek.", [Vector2(0.55, 0.6), Vector2(0.96, 0.5)]],
	["Hemat napas", "Gocekan dan lari memakai napas. Jalan sebentar supaya terisi lagi.", "Gocekan dan lari memakai napas. Jalan sebentar supaya terisi lagi.", [Vector2(0.3, 0.4), Vector2(0.45, 0.6)]]]
static var _tip := -1

var tim := []                  # dua hasil Data.tim_laga
var judul := "Laga persahabatan"
var tempat := ""
var siap := false              # lapangannya sudah jadi
var _t := 0.0
var _pergi := -1.0
var _vp: SubViewport
var _cam: Camera3D
var _ruas := []
var _bar: ProgressBar
var _ket: Label
var _akar: Control

class Petak extends Control:
	var jalur := []
	var t := 0.0
	func _ready() -> void:
		if Settings.kurangi_gerak:      # jalur tips langsung utuh, tidak digambar ulang tiap bingkai
			t = 2.0
			set_process(false)
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _pt(v: Vector2) -> Vector2:      # lapangan kecil tampak miring
		return Vector2(size.x * (0.5 + (v.x - 0.5) * lerpf(0.78, 1.0, v.y)), size.y * (0.08 + v.y * 0.84))
	func _draw() -> void:
		var p := PackedVector2Array([_pt(Vector2(0, 0)), _pt(Vector2(1, 0)), _pt(Vector2(1, 1)), _pt(Vector2(0, 1))])
		draw_colored_polygon(p, Color(0.07, 0.28, 0.44, 0.85))
		p.append(p[0])
		draw_polyline(p, Color(UI.KUNYIT, 0.7), 1.5, true)
		var g := Color(0.8, 0.94, 1.0, 0.45)
		draw_line(_pt(Vector2(0.5, 0)), _pt(Vector2(0.5, 1)), g, 1.0, true)
		for it in [[Vector2(0.5, 0.5), 0.10, 0.0, TAU], [Vector2(0, 0.5), 0.17, -PI / 2, PI / 2], [Vector2(1, 0.5), 0.17, PI / 2, PI * 1.5]]:
			var a := PackedVector2Array()
			for i in 25:
				var s: float = lerpf(it[2], it[3], i / 24.0)
				a.append(_pt(it[0] + Vector2(cos(s) * it[1], sin(s) * it[1] * 1.9)))
			draw_polyline(a, g, 1.0, true)
		if jalur.size() < 2:
			return
		var u := fposmod(t * 0.55, 1.35)
		var n := jalur.size() - 1
		var jejak := PackedVector2Array()
		for i in 31:
			var x := minf(i / 30.0, u) * n
			var k := mini(int(x), n - 1)
			jejak.append(_pt((jalur[k] as Vector2).lerp(jalur[k + 1], x - k)))
		draw_polyline(jejak, Color.WHITE, 3.0, true)
		for v in jalur:
			draw_circle(_pt(v), 6.0, UI.KUNYIT, true, -1.0, true)
		draw_circle(jejak[-1], 4.5, Color.WHITE, true, -1.0, true)

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	var vs := get_viewport().get_visible_rect().size
	_akar = Control.new()
	_akar.size = vs
	add_child(_akar)
	var hitam := ColorRect.new()
	hitam.color = Color("060a11")
	hitam.size = vs
	_akar.add_child(hitam)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	# Lorong ikut mutu pilihan pemain: Rendah tanpa penghalus tepi dan
	# 720 baris, Tinggi/Ultra tajam. Dulu memakai quality < 2 padahal
	# quality hanya 0/1, jadi semua HP selalu 720 baris MSAA 2x.
	_vp.msaa_3d = Lancar.msaa_menu()
	var px := Vector2(get_window().size)
	var cap := minf(float(Settings.baris) if Settings.baris > 0 else 1440.0, 720.0) if Settings.grafis <= 1 else (float(Settings.baris) if Settings.baris > 0 else 1440.0)
	_vp.size = Vector2i(px * minf(1.0, cap / maxf(1.0, px.y))).max(Vector2i(16, 16))
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_lorong()
	_orang()
	var g := TextureRect.new()
	g.texture = _vp.get_texture()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.size = vs
	_akar.add_child(g)
	_tulisan(vs)
	if not Settings.kurangi_gerak:
		_akar.modulate.a = 0.0
		create_tween().tween_property(_akar, "modulate:a", 1.0, 0.3)

# ------------------------------------------------------------------ lorong
func _bahan(col: Color, kasar := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = kasar
	return m

func _neon(induk: Node3D, a: Vector3, b: Vector3, col: Color) -> void:
	for it in [[0.075, 1.0], [0.42, 0.16]]:      # batang terang dan cahaya lembut di sekitarnya
		var mi := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = Vector3(it[0], it[0] if it[1] == 1.0 else 0.02, a.distance_to(b))
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(col.lightened(0.35) if it[1] == 1.0 else col, it[1])
		if it[1] < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		induk.add_child(mi)
		var arah := (b - a).normalized()
		var x := Vector3(-signf(a.x), 0.0, 0.0)      # muka lebar menghadap ke dalam lorong
		var y := x
		x = y.cross(arah).normalized()
		mi.transform = Transform3D(Basis(x, y, arah), (a + b) * 0.5)

func _lorong() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("070c14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8fa9c8")
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color("0c1a2a")
	env.fog_density = 0.018
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for it in [[Vector3(-28, 14, 0), Color("fff2e2"), 0.85], [Vector3(-18, 118, 0), Color("38c8ff"), 0.9], [Vector3(-18, -118, 0), Color("ff7a34"), 0.85]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = it[0]
		l.light_color = it[1]
		l.light_energy = it[2]
		_vp.add_child(l)
	_cam = Camera3D.new()
	_cam.fov = 36.0
	_vp.add_child(_cam)
	_cam.current = true
	var lantai := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(9, 60)
	lantai.mesh = pl
	lantai.material_override = _bahan(Color("16263c"), 0.35)
	lantai.position = Vector3(0, 0, -24)
	_vp.add_child(lantai)
	var beton := _bahan(Color("39424f"))
	var gelap := _bahan(Color("1c232d"))
	for i in 8:
		var n := Node3D.new()
		_vp.add_child(n)
		_ruas.append(n)
		for s in [-1.0, 1.0]:
			# dinding condong ke dalam dengan tiang miring
			var d := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.3, 4.6, RUAS)
			d.mesh = b
			d.material_override = beton if i % 2 == 0 else gelap
			d.position = Vector3(s * 3.7, 2.0, 0)
			d.rotation_degrees.z = s * 9.0
			n.add_child(d)
			var t := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = Vector3(0.55, 5.0, 0.6)
			t.mesh = tb
			t.material_override = gelap
			t.position = Vector3(s * 3.55, 2.0, RUAS * 0.5)
			t.rotation_degrees = Vector3(18.0, 0, s * 9.0)
			n.add_child(t)
			var biru: bool = (s < 0.0) == (i % 3 != 2)
			var col := Color("28c4ff") if biru else Color("ff6a1e")
			var x: float = s * 3.42
			_neon(n, Vector3(x, 0.55, -RUAS * 0.42), Vector3(x - s * 0.18, 1.75, RUAS * 0.1), col)
			_neon(n, Vector3(x - s * 0.18, 1.75, RUAS * 0.1), Vector3(x - s * 0.34, 3.1, -RUAS * 0.42), col)
		var a := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(8, 0.3, RUAS)
		a.mesh = ab
		a.material_override = gelap if i % 2 == 0 else beton
		a.position = Vector3(0, 4.15, 0)
		n.add_child(a)
	# lapangan di ujung lorong
	var u := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(20, 9.6)
	u.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = preload("res://assets/menu/latar.jpg")
	m.albedo_color = Color(1.5, 1.5, 1.5)
	m.disable_fog = true
	u.material_override = m
	u.position = Vector3(0, 2.6, -22.4)
	_vp.add_child(u)
	_gerak(0.0)

func _kit(t: Dictionary, r: int) -> Dictionary:
	return Pemain.Rupa.seragam(t, r)

func _badan(kit: Dictionary, benih: int, pos: Vector3, geser: float, bawa := false) -> Node3D:
	var m := Pemain.MODEL.instantiate() as Node3D
	_vp.add_child(m)
	Pemain.dandani(m, kit, benih)
	m.position = pos
	var ap := Pemain.pasang_gerakan(m)
	ap.play("g/jalan")
	ap.speed_scale = 0.86
	ap.seek(geser, true)
	var tg := Tangan.new(m.find_children("*", "Skeleton3D", true, false)[0], benih)
	for i in 8:
		tg.langkah(0.1, "siap" if bawa else "santai", "santai")
	return m

func _orang() -> void:
	var banyak := 4 if Settings.grafis >= 2 else 3      # Tinggi/Ultra: empat pemain tiap tim di lorong
	for s in tim.size():
		for i in banyak:
			var r: int = [4, 2, 1, 0][i] if banyak == 4 else [4, 2, 0][i]
			var t: Dictionary = tim[s]
			_badan(_kit(t, r), int(t["wajah"][r]) if r < (t["wajah"] as Array).size() else r, Vector3([-0.95, 0.75][s] + (0.16 if i % 2 == 1 else 0.0) * [-1.0, 1.0][s], 0, -4.9 - i * 1.25 - s * 0.3), i * 0.31 + s * 0.5)
	var w := _badan(Wasit.kit(tim), 17, Vector3(1.62, 0, -4.5), 0.2, true)
	var sk: Skeleton3D = w.find_children("*", "Skeleton3D", true, false)[0]
	Jinjing.new().pasang(sk, Bola.bentuk())

func _gerak(dt: float) -> void:
	_t += dt
	var n := _ruas.size()
	for i in n:
		_ruas[i].position.z = -fposmod(i * RUAS + _t * LAJU, n * RUAS) + RUAS * 1.2
	var ayun := 0.0 if Settings.kurangi_gerak else 1.0      # Kurangi gerak: kamera lorong tidak berayun dan tidak mengangguk
	_cam.position = Vector3(sin(_t * 0.4) * 0.12 * ayun, 1.42 + 0.02 * sin(_t * 5.2) * ayun, 0.9 - minf(_t, 9.0) * 0.12)
	_cam.look_at(Vector3(0.1, 1.42, -8.0), Vector3.UP)

# ------------------------------------------------------------------ tulisan
func _tulisan(vs: Vector2) -> void:
	var s := PapanLaga.Skor.new()
	s.tim = tim
	s.tengah = "VS"
	s.atas = judul.to_upper()
	s.bawah = tempat
	var lb := minf(860.0, vs.x - 160.0)
	s.position = Vector2((vs.x - lb) * 0.5, 34)
	s.size = Vector2(lb, 134)
	_akar.add_child(s)
	_tip = (_tip + 1 + (randi() % 3 if _tip < 0 else 0)) % TIPS.size()
	var tip: Array = TIPS[_tip]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"sudut": [16.0, 16.0, 16.0, 16.0]}).isian(18, 14))
	var v := Dasar.kolom(6)
	p.add_child(v)
	var k := Petak.new()
	k.jalur = tip[3]
	k.custom_minimum_size = Vector2(300, 112)
	v.add_child(k)
	v.add_child(Dasar.tulisan(String(tip[0]).to_upper(), 22, UI.KUNYIT, true))
	var teks: String = tip[2] if Pad.aktif else tip[1]
	for n in {"A": "oper", "B": "umpan", "X": "tembak", "Y": "terobos"}.values():
		var asal: String = {"oper": "{A}", "umpan": "{B}", "tembak": "{X}", "terobos": "{Y}"}[n]
		teks = teks.replace(asal, Pad.nama_tombol(Settings.pad_tombol[n]))
	var l := Dasar.paragraf(teks, 17, UI.KAIN)
	l.custom_minimum_size = Vector2(300, 66)
	v.add_child(l)
	_akar.add_child(p)
	p.reset_size()
	p.position = Vector2(40, vs.y - p.get_combined_minimum_size().y - 34)
	var q := PanelContainer.new()
	q.add_theme_stylebox_override("panel", Kaca.buat({"sudut": [16.0, 16.0, 16.0, 16.0]}).isian(18, 14))
	var w := Dasar.kolom(8)
	w.custom_minimum_size.x = 300
	q.add_child(w)
	_ket = Dasar.tulisan("Menyiapkan lapangan", 19, UI.KAIN)
	w.add_child(_ket)
	_bar = Dasar.batang(0.12, UI.KUNYIT, 10)
	w.add_child(_bar)
	_akar.add_child(q)
	q.reset_size()
	q.position = Vector2(vs.x - 40 - q.get_combined_minimum_size().x, vs.y - q.get_combined_minimum_size().y - 34)

func _process(dt: float) -> void:
	_gerak(minf(dt, 0.05))
	if _pergi >= 0.0:
		return
	_bar.value = lerpf(_bar.value, 1.0 if siap else 0.35, 1.0 - exp(-dt * 3.0))
	if siap and _ket.text != "Ketuk untuk mulai" and _ket.text != "Tekan tombol apa saja":
		_ket.text = "Ketuk untuk mulai" if not (Pad.aktif or PC.ketik) else "Tekan tombol apa saja"
		_ket.add_theme_color_override("font_color", UI.DAUN)
		if _t > LAMA:
			_akhiri()

func _input(e: InputEvent) -> void:
	var tekan: bool = (e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventJoypadButton or e is InputEventKey) and e.is_pressed()
	if tekan:
		get_viewport().set_input_as_handled()
		if siap and _pergi < 0.0 and _t > 0.4:
			_akhiri()

func _akhiri() -> void:
	_pergi = 0.0
	selesai.emit()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if Settings.kurangi_gerak:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(_akar, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
