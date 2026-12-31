extends Control
## Layar obrolan di Jelajah Kampung: nama dan ucapan di tengah bawah tanpa kotak, pilihannya kapsul berikon di kanan.
## Ucapan yang tidak minta dipilih cukup diketuk di mana saja. Dibuat hud_jelajah.gd dialog(), menjawab lewat game.pilih().

const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")
const EMAS := Color("ffcc5c")
const KRIM := Color("ece5d8")
const ARANG := Color("2b3240")
const IKON := {"lanjut": "chat", "ujian": "latihan", "es": "es", "dadah": "g_lambai", "tutup": "kembali", "tantang": "bola", "daerah_laga": "bola", "ribut": "kepal", "mundur": "kembali", "misi_ulang": "ulang", "misi_batal": "keluar", "angkot": "angkot",
	"ol_sapa": "g_lambai", "ol_tanding": "bola", "ol_teman": "teman", "ol_kembali": "kembali", "ol_terima": "bola", "ol_tolak": "silang", "ol_ucap0": "g_lambai", "ol_ucap1": "bola", "ol_ucap2": "lari", "ol_ucap5": "g_bangga",
	"kerja_antar": "kotak_antar", "kerja_balap": "sepeda", "kerja_ayam": "ayam", "kerja_ngamen": "g_juggling", "kerja_ronda": "perisai", "kerja_duel": "kepal",
	"ojek_mulai": "motor", "toko_bengkel": "sepeda", "toko_dealer": "motor", "liga_klub": "piala", "liga_main": "bola", "liga_layar": "karier", "liga_tawaran": "karier", "liga_tonton": "chat", "latih_tanya": "papan", "latih_main": "bola", "latih_ruang": "papan", "latih_stop": "keluar", "latih_janji": "cek", "latih_bukti": "latihan", "latih_tim": "teman",
	"klub_tanya": "tribun", "klub_beli": "koin", "klub_main": "bola", "klub_pinggir": "papan", "klub_kantor": "atur", "klub_sponsor": "spanduk", "klub_pasang": "cek"}
## Yang memulai sesuatu diberi ikon emas, sisanya obrolan biasa.
const PENTING := ["ujian", "tantang", "daerah_laga", "ribut", "misi_ulang", "ol_tanding", "ol_terima", "kerja_antar", "kerja_balap", "kerja_ayam", "kerja_ngamen", "kerja_ronda", "kerja_duel", "ojek_mulai", "toko_bengkel", "toko_dealer", "liga_klub", "liga_main", "liga_tawaran", "latih_main", "latih_janji", "klub_beli", "klub_main", "klub_pasang"]
const PERAN := {"Bang Ujang": "Kapten anak gang", "Bu Tini": "Ketua arisan Gang 27", "Bu Ratna": "Es teh terbaik sekampung", "Pak Haji Darmo": "Sesepuh kampung", "Kang Asep": "Keliling biar sehat", "Dodo": "Penggemar nomor satu",
	"Gepeng": "Preman gang", "Jabrik": "Preman gang", "Mak Yati": "Pemilik warung", "Mas Bejo": "Bengkel Sepeda Jaya", "Ko Hendra": "Toko Olahraga Bintang", "Bu Lastri": "Penjual ikan Pasar Melati", "Mang Karta": "Penjaga kebun",
	"Hansip Udin": "Pos ronda", "Pak RT Broto": "Ketua RT", "Pak Guru Wahyu": "Guru SDN 27", "Bang Togar": "Sopir Angkot 27", "Pak Slamet": "Petani", "Juragan Tohir": "Juragan tanah", "Pelatih Rahmat": "Pelatih tim kota", "Codet": "Jagoan Gang Melati",
	"Pelatih Surya": "Pencari bakat liga", "Mbak Rani": "Melati Motor"}

var game
var pil := []                 # [tulisan, perintah]
var orang := ""
var peran := ""
var lurus := false            # tidak ada yang dipilih: ketuk di mana saja untuk lanjut
var _teks: Label
var _tombol := []
var _lewat: Button = null
var _ketik: Tween = null
var _tampil := 0.0
var _umur := 0.0
var _sorot := 0
static var _gelap: GradientTexture2D = null

class Kapsul extends Button:
	var isi := ""
	var nilai := ""           # keterangan di ujung kanan, untuk pilihan yang bisa diganti
	var ikon := ""
	var emas := false
	var nomor := 0
	var induk
	func _draw() -> void:
		var s: float = induk.skala()
		var pilih: bool = is_pressed() or is_hovered() and Settings.pc or induk.disorot(nomor)
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(size.y * 0.5))
		sb.anti_aliasing_size = 1.2
		if pilih:      # garis luar tipis di sekeliling kapsul terang
			sb.draw_center = false
			sb.border_color = Color(KRIM, 0.55)
			sb.set_border_width_all(maxi(1, int(2 * s)))
			draw_style_box(sb, r.grow(5.0 * s))
			sb.draw_center = true
		sb.bg_color = Color(KRIM, 0.96) if pilih else Color(0.11, 0.13, 0.18, 0.78)
		sb.border_color = Color(1, 1, 1, 0.0 if pilih else 0.20)
		sb.set_border_width_all(maxi(1, int(1.5 * s)))
		draw_style_box(sb, r)
		var c := Vector2(size.y * 0.5, size.y * 0.5)
		draw_circle(c, size.y * 0.5 - 5.0 * s, ARANG if pilih else Color(0, 0, 0, 0.30), true, -1.0, true)
		Ikon.draw(self, ikon, c, 25.0 * s, EMAS if emas else KRIM)
		var sz := int(21 * s)
		draw_string(UI.badan(700), Vector2(size.y + 9.0 * s, size.y * 0.5 + sz * 0.36), isi, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ARANG if pilih else Color.WHITE)
		if nilai != "":
			draw_string(UI.badan(700), Vector2(size.y, size.y * 0.5 + sz * 0.36), nilai, HORIZONTAL_ALIGNMENT_RIGHT, size.x - size.y - 24.0 * s, sz, ARANG if pilih else EMAS)
		if pilih:
			var x := -15.0 * s
			draw_colored_polygon(PackedVector2Array([Vector2(x - 9.0 * s, c.y - 8.0 * s), Vector2(x, c.y), Vector2(x - 9.0 * s, c.y + 8.0 * s)]), EMAS)

func skala() -> float:
	return clampf(size.y / 720.0, 0.75, 1.6)

func disorot(i: int) -> bool:
	if Pad.aktif or Pad.papan:
		return _tombol[i].has_focus()
	return Settings.pc and i == _sorot and not _tombol.any(func(b: Button) -> bool: return b.is_hovered())

## Berganti ucapan di obrolan yang sama: latarnya diam, hanya tulisannya yang mulai lagi.
func siap(game_, nama: String, teks: String, pilihan: Array, lanjutan: bool) -> void:
	game = game_
	orang = nama
	pil = pilihan
	lurus = pil[0][1] == "naskah"
	peran = "Pemain online" if game.ngobrol != null and game.ngobrol.jenis == "online" and game.ngobrol.nama == nama else PERAN.get(nama, "")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tampil = 1.0 if lanjutan or Settings.kurangi_gerak else 0.0
	if _gelap == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.0), Color(0.02, 0.03, 0.05, 0.50), Color(0.02, 0.03, 0.05, 0.90)])
		_gelap = GradientTexture2D.new()
		_gelap.gradient = g
		_gelap.width = 4
		_gelap.height = 128
		_gelap.fill_to = Vector2(0, 1)
	_teks = Label.new()
	_teks.text = teks
	_teks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_teks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_teks.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_teks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_teks.add_theme_font_override("font", UI.badan(600))
	_teks.add_theme_color_override("font_color", Color("fbf7ee"))
	_teks.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_teks.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_teks)
	for i in pil.size():
		if lurus:
			break
		var b := Kapsul.new()
		b.induk = self
		b.nomor = i
		b.isi = pil[i][0]
		var p: String = pil[i][1]
		b.ikon = IKON.get(p, "chat")
		b.emas = p in PENTING
		_siapkan(b, game.pilih.bind(p))
		b.add_to_group("pilihan")
		b.visible = false
		_tombol.append(b)
	if lurus and pil.size() > 1:
		_lewat = Button.new()
		_siapkan(_lewat, game.pilih.bind(pil[1][1]))
		_lewat.draw.connect(_gambar_lewat)
	resized.connect(_tata)
	_tata()
	if Settings.kurangi_gerak:
		_selesai_mengetik()
	else:
		_teks.visible_ratio = 0.0
		_ketik = create_tween().set_ignore_time_scale(true)
		_ketik.tween_interval(0.0 if lanjutan else 0.12)
		_ketik.tween_property(_teks, "visible_ratio", 1.0, clampf(teks.length() * 0.02, 0.25, 1.5))
		_ketik.tween_callback(_selesai_mengetik)

## Tombol yang digambar sendiri: tanpa kotak bawaan, dan bingkai pilihan stik juga dari gambarnya sendiri.
static func polos(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("bingkai_sendiri", true)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())

func _siapkan(b: Button, cb: Callable) -> void:
	polos(b)
	b.pressed.connect(cb)
	add_child(b)

func _tata() -> void:
	var s := skala()
	_teks.add_theme_font_size_override("font_size", int(25 * s))
	var lb := minf(860.0 * s, size.x - 120.0 * s)
	_teks.size = Vector2(lb, 104.0 * s)
	_teks.position = Vector2((size.x - lb) * 0.5, size.y - 128.0 * s)
	var f := UI.badan(700)
	var w := 300.0 * s
	for b in _tombol:
		w = maxf(w, f.get_string_size(b.isi, HORIZONTAL_ALIGNMENT_LEFT, -1, int(21 * s)).x + 96.0 * s)
	var h := 50.0 * s
	var jarak := 62.0 * s
	var y := minf(size.y * 0.50 - jarak * _tombol.size() * 0.5, size.y - 214.0 * s - jarak * _tombol.size())
	for i in _tombol.size():
		_tombol[i].size = Vector2(w, h)
		_tombol[i].position = Vector2(size.x - w - size.x * 0.065, y + jarak * i)
		_tombol[i].pivot_offset = Vector2(w, h * 0.5)
	if _lewat != null:
		_lewat.size = Vector2(150, 50) * s
		_lewat.position = Vector2(26, 20) * s

func mengetik() -> bool:
	return _ketik != null and _ketik.is_running()

func _selesai_mengetik() -> void:
	if _ketik != null:
		_ketik.kill()
		_ketik = null
	_teks.visible_ratio = 1.0
	_umur = 0.0
	for i in _tombol.size():
		var b: Button = _tombol[i]
		b.visible = true
		if Settings.kurangi_gerak:
			continue
		var x := b.position.x
		b.modulate.a = 0.0
		var tw := b.create_tween().set_ignore_time_scale(true).set_parallel()
		tw.tween_property(b, "modulate:a", 1.0, 0.16).set_delay(0.045 * i)
		tw.tween_property(b, "position:x", x, 0.26).from(x + 46.0 * skala()).set_delay(0.045 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Ketukan di mana saja: teksnya penuh dulu, baru lanjut.
func _maju() -> void:
	if mengetik():
		_selesai_mengetik()
	elif lurus and _umur > 0.12:
		game.pilih(pil[0][1])

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		accept_event()
		_maju()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion() or get_tree().paused or not is_in_group("lapis"):
		return
	var pakai := true
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode in [KEY_F, KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			if mengetik() or lurus:
				_maju()
			else:
				_tekan_sorot()
		elif e.physical_keycode in [KEY_W, KEY_UP]:
			_geser(-1)
		elif e.physical_keycode in [KEY_S, KEY_DOWN]:
			_geser(1)
		elif e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9 and not mengetik() and e.physical_keycode - KEY_1 < _tombol.size():
			_tombol[e.physical_keycode - KEY_1].pressed.emit()
		elif e.physical_keycode == KEY_TAB and _lewat != null:
			_lewat.pressed.emit()
		else:
			pakai = false
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_geser(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_A and (mengetik() or lurus):
		_maju()
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_Y and _lewat != null:
		_lewat.pressed.emit()
	else:
		pakai = false
	if pakai and is_inside_tree():
		get_viewport().set_input_as_handled()

func _geser(n: int) -> void:
	if _tombol.is_empty() or mengetik():
		return
	if Pad.aktif or Pad.papan:
		for i in _tombol.size():
			if _tombol[i].has_focus():
				_sorot = i
	_sorot = posmod(_sorot + n, _tombol.size())
	if _tombol[_sorot].focus_mode != Control.FOCUS_NONE:
		_tombol[_sorot].grab_focus()
	Suara.main("klik", 0.25)

func _tekan_sorot() -> void:
	for b in _tombol:
		if b.has_focus() or b.is_hovered():
			b.pressed.emit()
			return
	if not _tombol.is_empty():
		_tombol[_sorot].pressed.emit()

func _process(dt: float) -> void:
	dt = minf(dt / maxf(0.02, Engine.time_scale), 0.1)
	_umur += dt
	_tampil = move_toward(_tampil, 1.0, dt * 5.0)
	queue_redraw()
	for b in _tombol:
		b.queue_redraw()
	if _lewat != null:
		_lewat.queue_redraw()

func _draw() -> void:
	var s := skala()
	var t := 350.0 * s
	draw_texture_rect(_gelap, Rect2(0, size.y - t, size.x, t), false, Color(1, 1, 1, _tampil))
	var c := Vector2(size.x * 0.5, size.y - 176.0 * s)
	var f := UI.badan(800)
	var sz := int(28 * s)
	var w := f.get_string_size(orang, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(f, c + Vector2(-w * 0.5, 2.0 * s), orang, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, 0.5 * _tampil))
	draw_string(f, c + Vector2(-w * 0.5, 0), orang, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(EMAS, _tampil))
	var bawah := c.y + 13.0 * s
	if peran != "":
		var f2 := UI.badan(600)
		var sz2 := int(17 * s)
		var w2 := f2.get_string_size(peran, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2).x
		draw_string(f2, Vector2(c.x - w2 * 0.5, c.y + 23.0 * s), peran, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2, Color(EMAS, 0.78 * _tampil))
		bawah += 6.0 * s
	# garis di kiri dan kanan nama, menipis ke luar, dengan belah ketupat di pangkalnya
	for k in [-1.0, 1.0]:
		var x0: float = c.x + k * (maxf(w * 0.5, 70.0 * s) + 26.0 * s)
		var y := c.y - 9.0 * s
		draw_polyline_colors(PackedVector2Array([Vector2(x0, y), Vector2(x0 + k * 170.0 * s * _tampil, y)]), PackedColorArray([Color(EMAS, 0.75 * _tampil), Color(EMAS, 0.0)]), 1.6 * s, true)
		_ketupat(Vector2(x0, y), 4.5 * s, Color(EMAS, 0.95 * _tampil))
	if lurus and not mengetik():      # boleh lanjut
		var y2 := size.y - 20.0 * s + sin(_umur * 4.5) * 3.0 * s
		_ketupat(Vector2(size.x * 0.5, y2), 7.5 * s, EMAS)
		if Pad.aktif:
			Pad.lambang(self, "A", Vector2(size.x * 0.5 + 34.0 * s, size.y - 21.0 * s), 12.0 * s)

func _ketupat(c: Vector2, r: float, w: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), w)

func _gambar_lewat() -> void:
	var s := skala()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(KRIM, 0.95) if _lewat.is_pressed() else Color(0.11, 0.13, 0.18, 0.62)
	sb.set_corner_radius_all(int(_lewat.size.y * 0.5))
	sb.anti_aliasing_size = 1.2
	_lewat.draw_style_box(sb, Rect2(Vector2.ZERO, _lewat.size))
	var w := ARANG if _lewat.is_pressed() else KRIM
	var y := _lewat.size.y * 0.5
	if Pad.aktif:
		Pad.lambang(_lewat, "Y", Vector2(y + 2.0 * s, y), 14.0 * s)
	else:
		Ikon.draw(_lewat, "lewati", Vector2(y + 2.0 * s, y), 22.0 * s, w)
	_lewat.draw_string(UI.badan(700), Vector2(_lewat.size.y + 2.0 * s, y + 7.0 * s), "Lewati", HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * s), w)
