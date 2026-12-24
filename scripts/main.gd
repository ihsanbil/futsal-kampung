extends Node
## Aplikasi: beranda, karier, tanding cepat, latihan, tim saya, atur, lalu pertandingan.
## Konsep: "Dari Gang ke Arena Nasional", bawa tim kampung dari Piala antar-RT sampai Piala nasional.

const Jenjang = preload("res://scripts/jenjang.gd")
const Match = preload("res://scripts/match.gd")
const Pemain = preload("res://scripts/player.gd")
const Bola = preload("res://scripts/ball.gd")
const Lapangan = preload("res://scripts/field.gd")
const Bayang = preload("res://scripts/bayang.gd")
const Spanduk = preload("res://scripts/spanduk.gd")
const Potret = preload("res://scripts/potret.gd")
const Kamera = preload("res://scripts/kamera.gd")
const Lancar = preload("res://scripts/lancar.gd")
const Tangan = preload("res://scripts/tangan.gd")
const Selebrasi = preload("res://scripts/selebrasi.gd")
const PanelKamera = preload("res://scripts/panel_kamera.gd")
const TataTombol = preload("res://scripts/tata_tombol.gd")
const Gaya = preload("res://scripts/gaya.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const Logo = preload("res://scripts/logo.gd")
const UI = preload("res://scripts/ui.gd")
const Taktik = preload("res://scripts/taktik.gd")
const PapanTaktik = preload("res://scripts/papan_taktik.gd")

const PERAN := ["Kiper", "Fixo", "Ala kiri", "Ala kanan", "Pivo"]
const LAPANGAN_NAMA := {"gang": "Gang sore", "gang_malam": "Gang malam", "gor": "GOR", "arena": "Arena nasional"}

## Layar yang sudah berdiri sendiri di scripts/layar.
const LATAR := preload("res://assets/menu/latar.jpg")
const Panggung = preload("res://scripts/panggung.gd")
const Skuad = preload("res://scripts/skuad.gd")
const LAYAR := {"beranda": preload("res://scripts/layar/beranda.gd"), "vs": preload("res://scripts/layar/vs.gd"), "susunan": preload("res://scripts/layar/susunan.gd"),
	"atur": preload("res://scripts/layar/atur.gd"), "kontrol": preload("res://scripts/layar/kontrol.gd"),
	"stik": preload("res://scripts/layar/stik.gd"), "grafis": preload("res://scripts/layar/grafis.gd")}
const TAB_ATUR := ["Permainan", "Tombol", "Stik", "Grafis"]
var stik_menunggu := ""      # fungsi stik yang sedang menunggu tombol barunya

func buka_atur(i: int) -> void:
	show_screen(["atur", "kontrol", "stik", "grafis"][i])

## Main bebas sebentar untuk merasakan tombolnya, lalu kembali ke layar pengaturannya.
func coba_kontrol(kembali: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	start_match({"mode": "laga", "lapangan": "gang", "coba": true, "kembali": kembali, "babak_detik": 600.0, "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, rng))]})

var _bg: Node3D = null
var _bg_model: Node3D = null
var _bg_bola: Node3D = null
var _contoh := ""             # gocekan yang sedang dicontohkan pemain di latar
var _contoh_t := 0.0
var _tempat_gocek := "depan"
var _layer: CanvasLayer = null
var _screen: Control = null
var _match: Node = null
var _toast_t := 0.0
var _toast: Label = null
## Laga yang sedang disiapkan di layar VS. jenis: bebas, karier, babak. cara: 0 lawan komputer, 1 lawan teman, 2 satu tim berdua.
var vs := {"jenis": "bebas", "cara": 0, "kiri": 0, "kanan": 1, "kit": [0, 0], "tab": 0, "lapangan": "gor", "gugur": false, "siap2": false, "babak": -1}
var _semua_tim := []
var susunan_pilih := 4
var _last_cfg := {}
var _mabar := {"langkah": "", "jenis": 0, "lapangan": 0, "alamat": ""}
var _mabar_cfg := {}
var _tab_tim := 0
var _orang := 4              # pemain yang sedang didandani di layar Tim
var _bagian := "jersey"
var _cam: Camera3D = null
var _putar := 0.0
var _seret := 0.0
var _last_screen := "beranda"

func _ready() -> void:
	get_tree().quit_on_go_back = false
	get_viewport().size_changed.connect(_on_resize)
	Mabar.ruang_berubah.connect(_segar_mabar)
	Mabar.tersambung.connect(_segar_mabar)
	Mabar.putus.connect(_mabar_putus)
	Mabar.mulai.connect(_mabar_tamu)
	Mabar.tamu_siap.connect(_mabar_tuan)
	Pad.kembali.connect(func() -> void:
		if _match != null or _last_screen != "beranda":      # B di beranda tidak menutup game
			_mundur())
	show_screen("beranda")
	if Jaga.pesan != "":
		toast(Jaga.pesan)

## Tombol kembali Android: jeda saat main, kembali ke beranda di layar lain, keluar dari beranda.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		Data.simpan()      # pindah aplikasi sesudah mengetik nama: jangan sampai hilang
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_mundur()

func _mundur() -> void:
	if _match != null:
		if _match.state != "end":
			_match.toggle_pause()
	elif _last_screen != "beranda":
		show_screen({"kamera": "atur", "tombol": "kontrol"}.get(_last_screen, "beranda"))
	else:
		Data.simpan()
		get_tree().quit()

func _process(dt: float) -> void:
	if _match == null and _layer != null:
		_naikkan_kolom()
		if _tunda_segar and not _mengetik():
			_segarkan()
	if _toast != null and _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
	if _panggung != null and _match == null and not _panggung.tokoh.is_empty():
		_seret = lerpf(_seret, _putar, 1.0 - exp(-dt * 10.0))
		_panggung.tokoh[0]["model"].rotation.y = deg_to_rad(_panggung.tokoh[0]["yaw"]) + _seret + _main_contoh(dt)
		_main_raya(dt)
		for i in _panggung.tokoh.size():
			var s := "genggam" if _contoh != "" and i == 0 else "santai"
			_panggung.tokoh[i]["jari"].langkah(dt, s, s)

func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size

## Keyboard HP mengubah ukuran layar. Menata ulang layar saat itu akan membuang kolom yang sedang diketik,
## jadi ditunda sampai selesai mengetik.
var _tunda_segar := false
func _mengetik() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit and (f as LineEdit).is_editing()

func _on_resize() -> void:
	_segarkan()

func _segarkan() -> void:
	if _screen == null or _match != null:
		return
	_tunda_segar = _mengetik()
	if not _tunda_segar:
		show_screen(_last_screen)

## Kolom yang tertutup keyboard dinaikkan supaya tulisannya terlihat.
func _naikkan_kolom() -> void:
	var naik := 0.0
	if _mengetik() and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var tinggi := DisplayServer.virtual_keyboard_get_height() * _vs().y / maxf(1.0, get_window().size.y)
		if tinggi > 0.0:
			naik = maxf(0.0, get_viewport().gui_get_focus_owner().get_global_rect().end.y + 14.0 - (_vs().y - tinggi))
	_layer.offset.y = -naik

# ------------------------------------------------------------------ latar dan pemain 3D
## Latar semua layar satu gambar arena; pemainnya hidup di panggung.gd. Hanya pratinjau kamera yang memakai lapangan sungguhan.
var _panggung: SubViewport = null
var _gambar3d: TextureRect = null
var _raya := ""            # selebrasi yang sedang diperagakan di menu
var _raya_t := 0.0

func _ensure_bg() -> void:
	if _panggung == null:
		_panggung = Panggung.new()
		add_child(_panggung)
		Lancar.menu(get_viewport())
	_panggung.ukur(_vs(), Vector2(get_window().size))
	_panggung.kosongkan()

func _buka_lapangan(buka: bool) -> void:
	if not buka:
		if _bg != null:
			_bg.queue_free()
			_bg = null
			_cam = null
		return
	if _bg == null:
		_bg = Node3D.new()
		_bg.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_bg)
		Lapangan.warna_rumah = Data.warna(Data.tim.get("jersey", "c8102e"))
		Lapangan.build(_bg, Settings.quality, "gor")
		_cam = Camera3D.new()
		_cam.fov = 38.0
		_bg.add_child(_cam)
		_cam.current = true
	_atur_kamera()

## Pratinjau: persis kamera laga saat bola di tengah lapangan.
func _atur_kamera() -> void:
	var h := Kamera.hitung(Vector3.ZERO, Kamera.serong(1.0), 0.0, 20.0)
	_cam.transform = Transform3D(Basis(), h[0]).looking_at(h[1], Vector3.UP)

## Pemain r dari tim t (hasil Data.tim_laga) di titik layar `kaki`, setinggi `tinggi`.
func pajang(i: int, t: Dictionary, r: int, kaki: Vector2, tinggi: float, yaw := -14.0, klip := "g/injak", bola := true) -> void:
	var m: Node3D = _panggung.pajang(i, _kit(t, r), benih_orang(t, r), kaki, tinggi, yaw, klip, bola)
	if i == 0:
		_bg_model = m
		_bg_bola = _panggung.tokoh[0]["bola"]
		_bg_bola.position = Vector3(0.155, Bola.R, 0.33)

static func benih_orang(t: Dictionary, r: int) -> int:
	return int(t["wajah"][r]) if r < (t.get("wajah", []) as Array).size() else int(t.get("benih", 0)) + r

func _paint_bg() -> void:
	# di layar Tim bagian Pemain, yang berdiri adalah pemain yang sedang didandani
	var r := _orang if _last_screen == "tim" and _tab_tim in [1, 5] else 4
	var vs := _vs()
	pajang(0, Data.tim_laga(Data.tim), r, Vector2(vs.x - 270, vs.y - 34), 590.0)

# ------------------------------------------------------------------ layar
func _clear_screen() -> void:
	if _layer != null:
		_layer.queue_free()
	_layer = CanvasLayer.new()
	add_child(_layer)
	_screen = Control.new()
	_screen.size = _vs()
	_layer.add_child(_screen)
	if _bg == null:
		var lt := TextureRect.new()
		lt.texture = LATAR
		lt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		lt.size = _vs()
		lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lt.set_meta("diam", true)
		_screen.add_child(lt)
		_gambar3d = TextureRect.new()
		_gambar3d.texture = _panggung.get_texture()
		_gambar3d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_gambar3d.size = _vs()
		_gambar3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gambar3d.set_meta("diam", true)
		_screen.add_child(_gambar3d)
	_toast = UI.label("", 26, UI.KAIN)
	_toast.position = Vector2(0, _vs().y - 84)
	_toast.size = Vector2(_vs().x, 40)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0

func toast(t: String) -> void:
	if _toast == null:
		return
	_toast.text = t
	_toast_t = 2.2
	_toast.move_to_front()

func show_screen(n: String) -> void:
	get_tree().paused = false
	if n != "mabar":
		_mabar["langkah"] = ""
		if Mabar.peran != "" or Mabar.ruang.size() > 0:
			Mabar.tutup()
	Data.simpan()
	if _match != null:
		_match.queue_free()
		_match = null
	var baru := n != _last_screen or _screen == null
	_last_screen = n
	_ensure_bg()
	_buka_lapangan(n in ["kamera", "tombol"])
	_clear_screen()
	if baru:
		_putar = 0.0
	if LAYAR.has(n):
		var l = LAYAR[n].new()
		_screen.add_child(l)
		l.siapkan(self)
		if baru:
			UI.masuk(l.get_children().filter(func(c: Node) -> bool: return c is Control and not c.has_meta("diam")))
		_screen.add_child(_toast)
		return
	if _bg == null and n != "tim":
		_paint_bg()
	match n:
		"karier":
			_scr_karier()
		"tantangan":
			_scr_tantangan()
		"mabar":
			_scr_mabar()
		"kamera":
			_scr_kamera()
		"tombol":
			_scr_tombol()
		"latihan":
			_scr_latihan()
		"tim":
			_scr_tim()
	if baru:
		UI.masuk(_screen.get_children().filter(func(c: Node) -> bool: return c is Control and not c is TextureRect and not c.has_meta("diam")))
	_screen.add_child(_toast)

## Gelapkan latar dari kiri supaya tulisan terbaca; pemain di kanan tetap terang.
func _redupkan(kiri := 0.62, kanan := 0.0) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(UI.TINTA, kiri), Color(UI.TINTA, kanan)])
	g.offsets = PackedFloat32Array([0.25, 0.8])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 4
	var r := TextureRect.new()
	r.texture = gt
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = _vs()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(r)

func _koin() -> void:
	var p := UI.panel(UI.KAIN, 12, 8)
	p.add_child(UI.coin_row(Data.koin, 26))
	_screen.add_child(p)
	p.reset_size()
	p.position = Vector2(_vs().x - 24 - p.get_combined_minimum_size().x, 20)

func _tombol_ikon(kind: String, col: Color, ukuran: float, cb: Callable) -> Button:
	var b = IconButton.new()
	b.kind = kind
	b.bg = col
	b.custom_minimum_size = Vector2(ukuran, ukuran)
	b.pressed.connect(cb)
	return b

func _top_bar(title: String) -> void:
	var b := _tombol_ikon("kembali", UI.KAIN, 62, func() -> void: show_screen("beranda"))
	b.position = Vector2(24, 16)
	b.size = Vector2(62, 62)
	_screen.add_child(b)
	var t := UI.judul(title, 34, UI.KAIN)
	t.position = Vector2(102, 20)
	_screen.add_child(t)
	_koin()

func _taruh(c: Control, pos: Vector2) -> Control:
	c.position = pos
	_screen.add_child(c)
	return c

func _logo(d: Dictionary, s: float) -> Control:
	var l := Logo.new()
	l.data = d
	l.custom_minimum_size = Vector2(s, s)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _kolom(jarak := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", jarak)
	return v

func _baris(jarak := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", jarak)
	return h

func _paragraf(t: String, ukuran: int, col: Color, lebar := 0.0) -> Label:
	var l := UI.label(t, ukuran, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(lebar, 0)
	return l

func _card(parent: Node, kind: String, caption: String, col: Color, size: Vector2, cb: Callable) -> Button:
	var b = IconButton.new()
	b.kind = kind
	b.caption = caption
	b.round_shape = false
	b.bg = col
	b.custom_minimum_size = size
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## Dua logo berhadapan dengan nama, dipakai di beranda dan karier.
func _lawan_baris(opp: Dictionary, s: float, ukuran: int) -> HBoxContainer:
	var h := _baris(12)
	h.add_child(_logo(Data.tim_laga(Data.tim), s))
	h.add_child(UI.judul("vs", ukuran - 4, UI.CABAI))
	h.add_child(_logo(Data.tim_laga(opp), s))
	var v := _kolom(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var nm := UI.label(String(opp.get("nama", "")), ukuran)
	nm.add_theme_font_override("font", UI.badan(800))
	v.add_child(nm)
	var g: String = String(opp.get("gaya", ""))
	if Data.GAYA.has(g):
		v.add_child(UI.label(String(Data.GAYA[g]["nama"]), ukuran - 8, UI.CABAI))
	h.add_child(v)
	return h

func _lawan_karier() -> Dictionary:
	var idx := Data.laga_berikut()
	if idx < 0:
		return {}
	var l: Dictionary = Data.karier["laga"][idx]
	return Data.tim_karier(l["b"] if l["a"] == 0 else l["a"])

func _kit(t: Dictionary, r: int) -> Dictionary:
	return {"Jersey": t["jersey"] if r > 0 else t["gk"], "Kaos kaki": t["kaos"] if r > 0 else t["gk"], "Celana": t["celana"] if r > 0 else t["gk"].darkened(0.35),
		"Aksen": t["logo_warna"], "Motif": t["motif"] if r > 0 else 0, "Tampil": t["tampil"][r]}

func _wajah(t: Dictionary, r: int, s: float) -> Control:
	var w := Potret.new()
	w.custom_minimum_size = Vector2(s, s)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.pasang(_kit(t, r), benih_orang(t, r))
	return w

# ------------------------------------------------------------------ beranda
func _karier_status() -> String:
	var f: String = Data.karier.get("fase", "grup")
	match f:
		"juara":
			return "Juara! Turnamen berikutnya terbuka."
		"runner":
			return "Kalah di final. Coba lagi untuk juara."
		"gugur":
			return "Tersingkir. Coba lagi tingkat ini."
	var idx := Data.laga_berikut()
	if idx < 0:
		return ""
	var l: Dictionary = Data.karier["laga"][idx]
	var o: int = l["b"] if l["a"] == 0 else l["a"]
	var nama_fase := {"grup": "Grup laga %d" % int(l["ronde"]), "semi": "Semifinal", "final": "Final"}
	return "%s: lawan %s" % [nama_fase.get(l["fase"], ""), String(Data.tim_karier(o).get("nama", ""))]

func _misi_panel(lebar: float) -> PanelContainer:
	Data.segarkan_misi()
	var p := UI.panel(UI.KAIN, 12, 14)
	var v := _kolom(10)
	p.add_child(v)
	v.add_child(UI.label("Misi hari ini", 21))
	var daftar: Array = Data.misi.get("daftar", [])
	for i in daftar.size():
		var m: Dictionary = daftar[i]
		var row := _kolom(4)
		var top := _baris(8)
		var lab := _paragraf(String(m["teks"]), 16, UI.TINTA, lebar - 96)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(lab)
		var done: bool = int(m["progres"]) >= int(m["target"])
		if m["diambil"]:
			lab.modulate.a = 0.5
			top.add_child(UI.label("Selesai", 16, UI.DAUN))
		elif done:
			var b := UI.button("Ambil %d" % int(m["hadiah"]), UI.KUNYIT, Vector2(96, 44), 16)
			b.pressed.connect(func() -> void:
				var got := Data.ambil_misi(i)
				show_screen(_last_screen)
				toast("Dapat %d koin" % got))
			top.add_child(b)
		else:
			top.add_child(UI.coin_row(int(m["hadiah"]), 17))
		row.add_child(top)
		if not m["diambil"]:
			row.add_child(_batang(float(m["progres"]) / maxf(1.0, float(m["target"])), UI.DAUN))
		v.add_child(row)
	return p

func _batang(isi: float, col: Color, tinggi := 10) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = isi
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, tinggi)
	bar.add_theme_stylebox_override("background", UI.style(UI.REDUP, tinggi / 2, 0))
	bar.add_theme_stylebox_override("fill", UI.style(col, tinggi / 2, 0))
	return bar

# ------------------------------------------------------------------ karier
## Jalur lima piala dari gang sampai arena nasional.
class Jalur extends Control:
	var tingkat := 1
	func _draw() -> void:
		var n: int = Data.TINGKAT.size()
		var w := size.x / n
		var y := 24.0
		draw_line(Vector2(w * 0.5, y), Vector2(size.x - w * 0.5, y), UI.TINTA, 12.0)
		draw_line(Vector2(w * 0.5, y), Vector2(size.x - w * 0.5, y), UI.REDUP, 6.0)
		draw_line(Vector2(w * 0.5, y), Vector2(w * (tingkat - 0.5), y), UI.KUNYIT, 6.0)
		for i in n:
			var c := Vector2(w * (i + 0.5), y)
			var ini := i + 1 == tingkat
			var juara: bool = Data.juara.has(i + 1)
			var r := 24.0 if ini else 19.0
			draw_circle(c, r, UI.TINTA)
			draw_circle(c, r - 3.0, UI.CABAI if ini else (UI.KUNYIT if juara else UI.REDUP))
			UI.Ikon.draw(self, "piala", c, r * 1.15, UI.KAIN if ini else (UI.TINTA if juara else Color(UI.TINTA, 0.45)))
			var f := UI.badan(800 if ini else 700)
			var nama := String(Data.TINGKAT[i]["nama"])
			draw_string_outline(f, Vector2(w * i, y + 46), nama, HORIZONTAL_ALIGNMENT_CENTER, w, 16, 5, UI.TINTA)
			draw_string(f, Vector2(w * i, y + 46), nama, HORIZONTAL_ALIGNMENT_CENTER, w, 16, UI.KUNYIT if ini else Color(UI.KAIN, 1.0 if juara else 0.8))

func _scr_karier() -> void:
	var vs := _vs()
	var t: int = int(Data.karier.get("tingkat", 1))
	_redupkan(0.5, 0.35)
	_top_bar(String(Data.TINGKAT[t - 1]["nama"]))
	var jl := Jalur.new()
	jl.tingkat = t
	jl.size = Vector2(vs.x - 48, 80)
	_taruh(jl, Vector2(24, 96))
	var groups := _kolom(12)
	for g in 2:
		groups.add_child(_tabel_grup(g))
	_taruh(groups, Vector2(24, 186))
	var right := _kolom(12)
	var lebar := vs.x - 24 - 560 - 16 - 24
	right.custom_minimum_size = Vector2(lebar, 0)
	_taruh(right, Vector2(600, 186))
	var act := UI.panel(UI.KAIN, 12, 20)
	var av := _kolom(10)
	act.add_child(av)
	right.add_child(act)
	var fase: String = Data.karier.get("fase", "grup")
	if Data.karier_selesai():
		var msg := {"juara": "Juara! Hadiah %d koin sudah masuk." % int(Data.TINGKAT[t - 1]["hadiah"]),
			"runner": "Kalah di final. Main lagi untuk merebut piala.", "gugur": "Tersingkir. Main lagi tingkat ini."}
		av.add_child(_paragraf(String(msg.get(fase, "")), 26, UI.TINTA, lebar - 50))
		if fase == "juara" and t < 5:
			var nb := UI.button("Lanjut ke %s" % String(Data.TINGKAT[t]["nama"]), UI.CABAI, Vector2(0, 72), 26)
			nb.pressed.connect(func() -> void:
				Data.mulai_karier(t + 1)
				Data.simpan()
				show_screen("karier"))
			av.add_child(nb)
		var rb := UI.button("Main lagi tingkat ini", UI.KUNYIT, Vector2(0, 64), 24)
		rb.pressed.connect(func() -> void:
			Data.mulai_karier(t)
			Data.simpan()
			show_screen("karier"))
		av.add_child(rb)
	else:
		var opp := _lawan_karier()
		av.add_child(UI.label(_karier_status(), 19, Color(UI.TINTA, 0.7)))
		av.add_child(_lawan_baris(opp, 78, 28))
		var g: String = String(opp.get("gaya", ""))
		if Data.GAYA.has(g):
			av.add_child(_paragraf(String(Data.GAYA[g]["saran"]), 19, UI.TINTA, lebar - 50))
		var pb := UI.button("MAIN", UI.CABAI, Vector2(0, 76), 32)
		pb.add_theme_font_override("font", UI.JUDUL)
		pb.pressed.connect(func() -> void: buka_vs("karier"))
		av.add_child(pb)
	right.add_child(_bagan())

func _tabel_grup(g: int) -> PanelContainer:
	var p := UI.panel(UI.KAIN, 12, 14)
	p.custom_minimum_size = Vector2(560, 0)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 5)
	p.add_child(grid)
	var judul := UI.label("Grup %s" % ["A", "B"][g], 21, UI.CABAI)
	grid.add_child(judul)
	for h in ["M", "S", "K", "SG", "Poin"]:
		var hl := UI.label(h, 16, Color(UI.TINTA, 0.65))
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl.size_flags_vertical = Control.SIZE_SHRINK_END
		grid.add_child(hl)
	var rows := Data.klasemen(g)
	for k in rows.size():
		var r: Dictionary = rows[k]
		var tm := Data.tim_karier(int(r["i"]))
		var me: bool = int(r["i"]) == 0
		var nm := _baris(8)
		# dua teratas lolos ke semifinal
		var tanda := ColorRect.new()
		tanda.color = UI.DAUN if k < 2 else Color(0, 0, 0, 0)
		tanda.custom_minimum_size = Vector2(5, 26)
		nm.add_child(tanda)
		nm.add_child(_logo(Data.tim_laga(tm), 32))
		var name_l := UI.label(String(tm.get("nama", "")), 18)
		name_l.add_theme_font_override("font", UI.badan(800 if me else 600))
		if me:
			name_l.add_theme_color_override("font_color", UI.CABAI)
		name_l.custom_minimum_size = Vector2(224, 0)
		name_l.clip_text = true
		nm.add_child(name_l)
		grid.add_child(nm)
		var nilai := [int(r["menang"]), int(r["seri"]), int(r["kalah"]), int(r["gm"]) - int(r["gk"]), int(r["poin"])]
		for x in nilai.size():
			var c := UI.label(str(nilai[x]), 18, UI.CABAI if me else UI.TINTA)
			c.add_theme_font_override("font", UI.badan(800 if x == 4 or me else 600))
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.custom_minimum_size = Vector2(28 if x < 3 else 38, 0)
			grid.add_child(c)
	return p

func _bagan() -> PanelContainer:
	var p := UI.panel(UI.KAIN, 12, 14)
	var v := _kolom(6)
	p.add_child(v)
	v.add_child(UI.label("Babak gugur", 21, UI.CABAI))
	for l in Data.karier["laga"]:
		if l["fase"] == "grup":
			continue
		var h := _baris(8)
		var f := UI.label("Semifinal" if l["fase"] == "semi" else "Final", 17, Color(UI.TINTA, 0.65))
		f.custom_minimum_size = Vector2(96, 0)
		h.add_child(f)
		for x in ["a", "b"]:
			var mine: bool = l[x] == 0
			var n := UI.label(_nama_pendek(l[x]), 19, UI.CABAI if mine else UI.TINTA)
			if x == "a":
				h.add_child(_logo(Data.tim_laga(Data.tim_karier(int(l[x]))), 30))
				h.add_child(n)
				h.add_child(UI.label(_skor_teks(l), 19))
			else:
				h.add_child(n)
				h.add_child(_logo(Data.tim_laga(Data.tim_karier(int(l[x]))), 30))
		v.add_child(h)
	return p

func _nama_pendek(i) -> String:
	return String(Data.tim_karier(int(i)).get("kode", "?"))

func _skor_teks(l: Dictionary) -> String:
	if l["skor"] == null:
		return "vs"
	var s := "%d - %d" % [int(l["skor"][0]), int(l["skor"][1])]
	if l["pen"] != null:
		s += " (pen %d-%d)" % [int(l["pen"][0]), int(l["pen"][1])]
	return s

static func _beda_warna(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)

func _siapkan_lawan(me: Dictionary, opp: Dictionary) -> Dictionary:
	if _beda_warna(me["jersey"], opp["jersey"]) < 0.45:
		var alt := Color("f4f4f4") if _beda_warna(me["jersey"], Color("f4f4f4")) > 0.6 else Color("1b1b20")
		opp["jersey"] = alt
		opp["kaos"] = alt
	return opp

func _main_karier(extra := {}) -> void:
	Data.siapkan_ronde()
	var idx := Data.laga_berikut()
	if idx < 0:
		return
	var l: Dictionary = Data.karier["laga"][idx]
	var o: int = l["b"] if l["a"] == 0 else l["a"]
	var t: int = int(Data.karier["tingkat"])
	var me := Data.tim_laga(Data.tim)
	var opp := _siapkan_lawan(me, Data.tim_laga(Data.tim_karier(o)))
	var cfg := {"mode": "laga", "tim": [me, opp], "lapangan": Data.TINGKAT[t - 1]["lapangan"],
		"gugur": l["fase"] != "grup", "karier": true, "hasil_cb": _hasil_karier}
	cfg.merge(extra, true)
	start_match(cfg)

## Catat misi, menang beruntun, dan XP satu laga. Mengembalikan isi papan XP.
func _catat_laga(res: Dictionary) -> Dictionary:
	var st: Dictionary = res["stats"]
	for k in ["gol", "gol_jauh", "oper", "rebut", "juggling", "gaya", "salto"]:
		Data.catat(k, int(st.get(k, 0)))
	var s: Array = res["skor"]
	var menang: bool = s[0] > s[1] or (res["pen"] != null and res["pen"][0] > res["pen"][1])
	if menang:
		Data.catat("menang", 1)
		if s[1] == 0:
			Data.catat("nirbobol", 1)
	Data.runtun = Data.runtun + 1 if menang else 0
	var kuat := 0.3
	if _match != null and _match.teams.size() > 1:
		kuat = float(_match.teams[1].get("kekuatan", 0.3))
	var nilai: Array = res.get("nilai", [])
	Data.catat_rapor(nilai)
	var bonus := 25 if not nilai.is_empty() and nilai[1] < 5 else 0      # pemain terbaik dari timmu
	return Data.tambah_xp(Jenjang.xp_laga(menang, s, st, kuat, Data.runtun - 1) + bonus)

func _judul(res: Dictionary) -> String:
	var s: Array = res["skor"]
	if s[0] > s[1] or (res["pen"] != null and res["pen"][0] > res["pen"][1]):
		return "Menang!"
	if s[0] < s[1] or res["pen"] != null:
		return "Kalah"
	return "Seri"

func _hasil_karier(res: Dictionary) -> Dictionary:
	var xp := _catat_laga(res)
	var s: Array = res["skor"]
	var koin := Data.hasil_karier(int(s[0]), int(s[1]), res["pen"])
	var baris := ["%s %d - %d %s" % [Data.tim.get("kode", ""), int(s[0]), int(s[1]), _lawan_kode()]]
	if res["pen"] != null:
		baris.append("Adu penalti %d - %d" % [int(res["pen"][0]), int(res["pen"][1])])
	match String(Data.karier.get("fase", "")):
		"semi":
			baris.append("Lolos ke semifinal")
		"final":
			baris.append("Lolos ke final")
		"juara":
			baris.append("Juara %s!" % String(Data.TINGKAT[int(Data.karier["tingkat"]) - 1]["nama"]))
		"runner":
			baris.append("Runner-up")
		"gugur":
			baris.append("Tersingkir dari turnamen")
	Data.simpan()
	return {"judul": _judul(res), "baris": baris, "koin": koin, "xp": xp}

func _lawan_kode() -> String:
	if _match != null and _match.teams.size() > 1:
		return String(_match.teams[1].get("kode", ""))
	return ""

# ------------------------------------------------------------------ tantangan
var _babak := -1

func _lawan_babak(i: int) -> Dictionary:
	var b: Dictionary = Jenjang.BABAK[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = i
	var o := Data.lawan(b["lawan"][0], b["lawan"][1], rng)
	o["kekuatan"] = b["kuat"]
	o["gaya"] = b["gaya"]
	return o

func _scr_tantangan() -> void:
	var vs := _vs()
	if _babak < 0:
		_babak = Data.babak_berikut()
	_redupkan(0.55, 0.45)
	_top_bar("Tantangan")
	var n: int = Jenjang.BABAK.size()
	var hal := _babak / 10
	# sepuluh babak per lapangan
	var pil := _baris(8)
	for g in 3:
		var b := UI.button(["Gang", "GOR", "Arena"][g], UI.KUNYIT if g == hal else UI.KAIN, Vector2(130, 54), 20)
		b.pressed.connect(func() -> void:
			_babak = clampi(Data.babak_berikut() if Data.babak_berikut() / 10 == g else g * 10, 0, n - 1)
			show_screen("tantangan"))
		pil.add_child(b)
	var tb := _baris(6)
	tb.add_child(UI.icon("bintang", 34, UI.KUNYIT))
	var tl := UI.judul("%d/%d" % [Data.total_bintang(), n * 3], 24, UI.KAIN)
	tb.add_child(tl)
	pil.add_child(tb)
	_taruh(pil, Vector2(24, 96))
	var kisi := GridContainer.new()
	kisi.columns = 5
	kisi.add_theme_constant_override("h_separation", 12)
	kisi.add_theme_constant_override("v_separation", 14)
	for i in range(hal * 10, hal * 10 + 10):
		kisi.add_child(_petak_babak(i))
	_taruh(kisi, Vector2(24, 172))
	# rincian babak terpilih
	var d: Dictionary = Jenjang.BABAK[_babak]
	var opp := _lawan_babak(_babak)
	var lebar := vs.x - 24 - 648 - 24
	var p := UI.panel(UI.KAIN, 12, 20)
	p.custom_minimum_size = Vector2(lebar, 0)
	var v := _kolom(10)
	p.add_child(v)
	v.add_child(UI.judul(String(d["nama"]), 28, UI.CABAI if d.get("jago", false) else UI.TINTA))
	v.add_child(_lawan_baris(opp, 60, 22))
	var kr := _baris(10)
	kr.add_child(UI.label("Kekuatan", 17, Color(UI.TINTA, 0.7)))
	var kb := _batang(float(d["kuat"]), UI.CABAI, 12)
	kb.custom_minimum_size.x = 150
	kb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kr.add_child(kb)
	kr.add_child(UI.label("%d:%02d" % [int(d["detik"]) / 60, int(d["detik"]) % 60], 17))
	if d["skor"] != [0, 0]:
		kr.add_child(UI.label("Mulai %d-%d" % d["skor"], 17, UI.CABAI))
	v.add_child(kr)
	for k in 3:
		var h := _baris(10)
		h.add_child(UI.icon("bintang", 30, UI.KUNYIT if Data.bintang_babak(_babak) > k else UI.REDUP))
		h.add_child(UI.label(Jenjang.teks(d["syarat"][k]), 20))
		v.add_child(h)
	var hd := _baris(8)
	hd.add_child(UI.label("Tiap bintang baru", 17, Color(UI.TINTA, 0.7)))
	hd.add_child(UI.coin_row(Jenjang.hadiah_bintang(_babak), 20))
	v.add_child(hd)
	var buka := Data.babak_terbuka(_babak)
	var go := UI.button("MAIN" if buka else "Terkunci", UI.CABAI if buka else UI.REDUP, Vector2(0, 72), 30)
	go.add_theme_font_override("font", UI.JUDUL)
	go.disabled = not buka
	go.pressed.connect(func() -> void: buka_vs("babak", _babak))
	v.add_child(go)
	_taruh(p, Vector2(648, 96))

func _petak_babak(i: int) -> Button:
	var d: Dictionary = Jenjang.BABAK[i]
	var buka := Data.babak_terbuka(i)
	var jago: bool = d.get("jago", false)
	var col: Color = UI.REDUP if not buka else (UI.CABAI if jago else UI.LANGIT)
	if i == _babak:
		col = UI.KUNYIT
	var b := UI.button("", col, Vector2(108, 118), 30)
	var v := _kolom(4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.offset_bottom = -6
	var tengah: Control
	if buka:
		tengah = UI.judul(str(i + 1), 32, UI.TINTA if i == _babak else UI.KAIN)
		(tengah as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		tengah = UI.icon("kunci", 40, Color(UI.TINTA, 0.4))
		tengah.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(tengah)
	var h := _baris(2)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in 3:
		h.add_child(UI.icon("bintang", 26, UI.TINTA if Data.bintang_babak(i) > k and i == _babak else (UI.KUNYIT if Data.bintang_babak(i) > k else Color(UI.TINTA, 0.28))))
	v.add_child(h)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in v.find_children("*", "Control", true, false):
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	b.pressed.connect(func() -> void:
		_babak = i
		show_screen("tantangan"))
	return b

func _main_babak(i: int, extra := {}) -> void:
	var b: Dictionary = Jenjang.BABAK[i]
	var me := Data.tim_laga(Data.tim)
	var opp := _siapkan_lawan(me, Data.tim_laga(_lawan_babak(i)))
	var cfg := {"mode": "laga", "tim": [me, opp], "lapangan": Jenjang.lapangan(i), "babak": i, "babak_detik": float(b["detik"]),
		"kembali": "tantangan", "hasil_cb": _hasil_babak.bind(i)}
	cfg.merge(extra, true)
	start_match(cfg)

func _hasil_babak(res: Dictionary, i: int) -> Dictionary:
	var xp := _catat_laga(res)
	var s: Array = res["skor"]
	var b: Dictionary = Jenjang.BABAK[i]
	var dapat := Jenjang.nilai(i, s, res["stats"])
	var koin := Data.hasil_babak(i, dapat)
	if dapat[0]:
		_babak = mini(i + 1, Jenjang.BABAK.size() - 1)
	var isi := []
	for k in 3:
		isi.append([Jenjang.teks(b["syarat"][k]), dapat[k]])
	return {"judul": "Lulus!" if dapat[0] else "Gagal", "baris": ["%s   %d - %d" % [b["nama"], int(s[0]), int(s[1])]], "koin": koin, "xp": xp, "bintang": isi}

# ------------------------------------------------------------------ tanding cepat
# ------------------------------------------------------------------ layar VS
## Semua tim yang bisa dipilih: timmu, lalu 40 tim dari kelima turnamen.
func semua_tim() -> Array:
	if _semua_tim.is_empty():
		var rng := RandomNumberGenerator.new()
		for t in range(1, 6):
			for i in 8:
				rng.seed = t * 100 + i
				_semua_tim.append(Skuad.lengkap(Data.lawan(t, i, rng)))
	return [Data.tim] + _semua_tim

func buka_vs(jenis := "bebas", babak := -1) -> void:
	for k in Settings.vs:
		vs[k] = Settings.vs[k]
	vs["jenis"] = jenis
	vs["babak"] = babak
	vs["tab"] = 0
	vs["siap2"] = false
	if jenis != "bebas":
		vs["kit"] = [0, 0]
		if vs["cara"] == 1:
			vs["cara"] = 0
	_atur_kit(1)
	show_screen("vs")

func vs_simpan() -> void:
	if vs["jenis"] == "bebas":
		for k in ["cara", "kiri", "kanan", "kit", "lapangan", "gugur"]:
			Settings.vs[k] = vs[k]
	Settings.save_settings()

func vs_asal() -> String:
	return {"bebas": "beranda", "karier": "karier", "babak": "tantangan"}[vs["jenis"]]

func vs_judul() -> String:
	match vs["jenis"]:
		"karier":
			return _karier_status().get_slice(":", 0)
		"babak":
			return String(Jenjang.BABAK[vs["babak"]]["nama"])
	return ""

func vs_bisa_ganti(s: int) -> bool:
	return vs["jenis"] == "bebas"

func vs_asli(s: int) -> Dictionary:
	if s == 0:
		return semua_tim()[int(vs["kiri"])] if vs["jenis"] == "bebas" else Data.tim
	match vs["jenis"]:
		"karier":
			return Skuad.lengkap(_lawan_karier())
		"babak":
			return Skuad.lengkap(_lawan_babak(vs["babak"]))
	return semua_tim()[int(vs["kanan"])]

func vs_tim(s: int) -> Dictionary:
	return Data.tim_laga(Data.berseragam(vs_asli(s), int(vs["kit"][s])))

func vs_lapangan() -> String:
	match vs["jenis"]:
		"karier":
			return Data.TINGKAT[int(Data.karier["tingkat"]) - 1]["lapangan"]
		"babak":
			return Jenjang.lapangan(vs["babak"])
	return vs["lapangan"]

func vs_geser(s: int, d: int) -> void:
	var k: String = ["kiri", "kanan"][s]
	var lain: String = ["kanan", "kiri"][s]
	var n := semua_tim().size()
	vs[k] = wrapi(int(vs[k]) + d, 0, n)
	if vs[k] == vs[lain]:
		vs[k] = wrapi(int(vs[k]) + d, 0, n)
	_atur_kit(s)

## Warna yang mirip dibedakan sendiri: tim s memakai seragam satunya.
func _atur_kit(s: int) -> void:
	vs["kit"][s] = 0
	if _beda_warna(vs_tim(0)["jersey"], vs_tim(1)["jersey"]) < 0.55:
		vs["kit"][s] = 1

## Alat yang dipegang [pemain 1, pemain 2]: -1 layar sentuh atau tidak ada. Dengan satu stik, stiknya untuk pemain 2.
func alat_main(berdua: bool) -> Array:
	var st := Input.get_connected_joypads()
	if not berdua:
		return [st[0] if not st.is_empty() and Pad.aktif else -1, -1]
	return [st[0], st[1]] if st.size() > 1 else [-1, st[0] if st.size() == 1 else -1]

## Mulai laga yang sudah disiapkan di layar VS dan susunan.
func mulai_vs() -> void:
	var a := vs_tim(0)
	var b := vs_tim(1)
	if _beda_warna(a["jersey"], b["jersey"]) < 0.45:
		b = _siapkan_lawan(a, b)
	var cfg := {"tim": [a, b]}
	if vs["cara"] != 0:
		cfg["berdua"] = {"tim2": 1 if vs["cara"] == 1 else 0, "alat": alat_main(true)}
	match vs["jenis"]:
		"karier":
			_main_karier(cfg)
			return
		"babak":
			_main_babak(vs["babak"], cfg)
			return
	if vs["cara"] == 1:
		a["kekuatan"] = 0.7
		b["kekuatan"] = 0.7
	cfg.merge({"mode": "laga", "lapangan": vs["lapangan"], "gugur": vs["gugur"], "hasil_cb": _hasil_cepat, "kembali": "vs"})
	start_match(cfg)

func _daftar_lapangan() -> Array:
	return ["gang", "gang_malam", "gor", "arena"]

func _hasil_cepat(res: Dictionary) -> Dictionary:
	var xp := _catat_laga(res)
	var s: Array = res["skor"]
	var koin := 10 + int(s[0]) * 5
	if s[0] > s[1]:
		koin += 50
	elif s[0] == s[1]:
		koin += 20
	Data.koin += koin
	Data.simpan()
	return {"judul": _judul(res), "baris": ["%s %d - %d %s" % [Data.tim.get("kode", ""), int(s[0]), int(s[1]), _lawan_kode()]], "koin": koin, "xp": xp}

# ------------------------------------------------------------------ main bareng teman
func _segar_mabar() -> void:
	if _last_screen == "mabar":
		_segarkan()

func _mabar_putus(sebab: String) -> void:
	if _match != null and _match.jar != "":
		if not _match._ended:
			show_screen("beranda")
	elif _last_screen == "mabar":
		if Mabar.peran == "":
			_mabar["langkah"] = ""
		show_screen("mabar")
	else:
		return
	if _toast != null:
		toast(sebab)

func _scr_mabar() -> void:
	_redupkan(0.5, 0.0)
	_top_bar("Main bareng")
	var p := UI.panel(UI.KAIN, 12, 22)
	p.custom_minimum_size = Vector2(660, 0)
	var v := _kolom(14)
	p.add_child(v)
	var langkah: String = _mabar["langkah"]
	if langkah == "":
		v.add_child(_paragraf("Satu WiFi atau hotspot.", 19, UI.TINTA, 610))
		var r := _baris(14)
		_card(r, "rumah", "Buat ruang", UI.CABAI, Vector2(298, 150), func() -> void:
			if Mabar.buat():
				_mabar["langkah"] = "tuan"
				show_screen("mabar")
			else:
				toast("Ruang tidak bisa dibuat. Tutup permainan lain lalu coba lagi.")).caption_size = 26
		_card(r, "mabar", "Gabung teman", UI.LANGIT, Vector2(298, 150), func() -> void:
			Mabar.cari()
			_mabar["langkah"] = "cari"
			show_screen("mabar")).caption_size = 26
		v.add_child(r)
	elif langkah == "tuan":
		var teman: bool = Mabar.ada_teman()
		_seg_row(v, "Cara main", ["Saling lawan", "Satu tim"], _mabar["jenis"], func(i: int) -> void: _mabar["jenis"] = i)
		var lap := _daftar_lapangan()
		_seg_row(v, "Lapangan", lap.map(func(k: String) -> String: return LAPANGAN_NAMA[k]), _mabar["lapangan"], func(i: int) -> void: _mabar["lapangan"] = i)
		if teman:
			v.add_child(UI.label("%s sudah masuk" % Mabar.teman_tim["nama"], 26, UI.DAUN))
		else:
			v.add_child(UI.label("Menunggu temanmu bergabung...", 24, UI.CABAI))
			var al := Mabar.alamat()
			v.add_child(UI.label("Alamat tablet ini: %s" % (al[0] if al.size() > 0 else "belum tersambung WiFi"), 19, Color(UI.TINTA, 0.75)))
		var go := UI.button("MAIN", UI.CABAI, Vector2(0, 76), 32)
		go.add_theme_font_override("font", UI.JUDUL)
		go.disabled = not teman
		go.pressed.connect(_mulai_mabar)
		v.add_child(go)
	elif langkah == "cari":
		if Mabar.ruang.is_empty():
			v.add_child(UI.label("Mencari ruang di sekitar...", 24, UI.CABAI))
			v.add_child(_paragraf("Teman tekan Buat ruang dulu.", 19, UI.TINTA, 610))
		for a: String in Mabar.ruang:
			var r: Dictionary = Mabar.ruang[a]
			var b := UI.button("%s   %s" % [r["nama"], a], UI.KUNYIT, Vector2(0, 66), 22)
			b.disabled = not r["cocok"]
			b.pressed.connect(_gabung_mabar.bind(a))
			v.add_child(b)
		var h := _baris(10)
		var al2 := Mabar.alamat()
		var isi := _isian(_mabar["alamat"] if _mabar["alamat"] != "" else (al2[0].substr(0, al2[0].rfind(".") + 1) if al2.size() > 0 else "192.168."), 15, 300)
		isi.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		isi.text_changed.connect(func(t: String) -> void: _mabar["alamat"] = t)
		h.add_child(isi)
		var m := UI.button("Masuk", UI.LANGIT, Vector2(150, 50), 20)
		m.pressed.connect(func() -> void: _gabung_mabar(isi.text.strip_edges()))
		h.add_child(m)
		v.add_child(h)
	else:
		if Mabar.ada_teman():
			v.add_child(UI.label("Sudah masuk", 28, UI.DAUN))
			v.add_child(UI.label("Menunggu tuan rumah menekan MAIN...", 22))
		else:
			v.add_child(UI.label("Menyambung...", 28, UI.CABAI))
	_taruh(p, Vector2(44, 116))

func _gabung_mabar(a: String) -> void:
	if Mabar.gabung(a):
		_mabar["langkah"] = "tamu"
		show_screen("mabar")
	else:
		toast("Alamat itu tidak benar")

## Tuan rumah menekan MAIN: kirim isi laga, lalu mulai begitu tablet teman selesai memuat.
func _mulai_mabar() -> void:
	if not Mabar.ada_teman():
		show_screen("mabar")
		toast("Temanmu sudah keluar")
		return
	var mine: Dictionary = Data.tim_laga(Data.tim)
	var lain: Dictionary
	var lawan_teman: bool = _mabar["jenis"] == 0
	if lawan_teman:
		# adu dua orang: latihan dan jurus tidak dihitung, jadi kekuatan kedua tim sama
		mine = Mabar.rapikan(mine)
		lain = _siapkan_lawan(mine, Mabar.teman_tim.duplicate(true))
	else:
		var semua: Array = semua_tim().slice(1, 1 + 8 * Data.tingkat_terbuka)
		lain = _siapkan_lawan(mine, Data.tim_laga(semua[randi() % semua.size()]))
	_mabar_cfg = {"mode": "laga", "tim": [mine, lain], "lapangan": _daftar_lapangan()[_mabar["lapangan"]], "babak_detik": Settings.half_minutes * 60.0, "tim_tamu": 1 if lawan_teman else 0}
	Mabar.mulai_laga(_mabar_cfg)
	toast("Menunggu tablet temanmu memuat lapangan...")

func _mabar_tuan() -> void:
	if _mabar_cfg.is_empty():
		return
	var c := _mabar_cfg.duplicate()
	_mabar_cfg = {}
	c["jaringan"] = "tuan"
	c["hasil_cb"] = _hasil_mabar
	start_match(c)

func _mabar_tamu(cfg: Dictionary) -> void:
	var tim = cfg.get("tim")
	if not tim is Array or tim.size() != 2 or not tim[0] is Dictionary or not tim[1] is Dictionary:
		return
	var lap := str(cfg.get("lapangan"))
	start_match({"mode": "laga", "jaringan": "tamu", "tim": [Mabar.rapikan(tim[0]), Mabar.rapikan(tim[1])], "lapangan": lap if lap in _daftar_lapangan() else "gang",
		"babak_detik": clampf(float(cfg.get("babak_detik", 180.0)), 30.0, 600.0), "tim_tamu": clampi(int(cfg.get("tim_tamu", 1)), 0, 1), "hasil_cb": _hasil_mabar})

func _hasil_mabar(res: Dictionary) -> Dictionary:
	var s: Array = res["skor"]
	var a: int = s[res["timku"]]
	var b: int = s[1 - int(res["timku"])]
	var koin := 20 + (30 if a > b else (15 if a == b else 0))
	Data.koin += koin
	if int(_last_cfg.get("tim_tamu", 1)) == 1 or int(res["timku"]) == 0 and _last_cfg.get("jaringan", "") == "tuan":
		Data.catat_rapor(res.get("nilai", []), int(res["timku"]) * 5)
	Data.simpan()
	return {"judul": "Menang!" if a > b else ("Kalah" if a < b else "Seri"), "baris": ["%s %d - %d %s" % [_last_cfg["tim"][0]["kode"], s[0], s[1], _last_cfg["tim"][1]["kode"]]], "koin": koin}

# ------------------------------------------------------------------ latihan
func _scr_latihan() -> void:
	var vs := _vs()
	_redupkan(0.5, 0.2)
	_top_bar("Latihan")
	var row := _baris(18)
	var items := [["tembak", "latihan", "Menembak", "10 tembakan. Pojok gawang bernilai 2.", UI.CABAI],
		["oper", "oper", "Mengoper", "60 detik. Oper ke rekan yang bercahaya.", UI.LANGIT],
		["penalti", "bola", "Adu penalti", "5 penalti lawan kiper.", UI.DAUN]]
	for it in items:
		var p := UI.panel(UI.KAIN, 12, 16)
		var v := _kolom(10)
		p.add_child(v)
		var jenis: String = it[0]
		var c = _card(v, it[1], it[2], it[4], Vector2(226, 156), func() -> void: _main_latihan(jenis))
		c.caption_size = 24
		var sela := Control.new()
		sela.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sela)
		v.add_child(UI.label("Rekor %d" % int(Data.rekor.get(jenis, 0)), 22, UI.CABAI))
		row.add_child(p)
	_taruh(row, Vector2(44, 116))
	var mp := _misi_panel(300)
	_taruh(mp, Vector2.ZERO)
	mp.reset_size()
	var u := mp.get_combined_minimum_size()
	mp.position = Vector2(vs.x - 24 - u.x, 116) if vs.x > 1230 else Vector2(44, 460)

func _main_latihan(jenis: String, extra := {}) -> void:
	var me := Data.tim_laga(Data.tim)
	var gk := Data.tim_laga(Data.lawan(1, 0, RandomNumberGenerator.new()))
	gk = _siapkan_lawan(me, gk)
	var cfg := {"mode": jenis, "tim": [me, gk], "lapangan": "gor"}
	cfg.merge(extra, true)
	cfg["hasil_cb"] = func(res: Dictionary) -> Dictionary:
		var skor: int = int(res["skor_latihan"])
		var lama: int = int(Data.rekor.get(jenis, 0))
		Data.catat("latihan_" + jenis, skor)
		var bonus := Data.rekor_latihan(jenis, skor)
		var baris := ["Skor %d" % skor]
		baris.append("Rekor baru!" if skor > lama else "Rekor %d" % lama)
		return {"judul": "Selesai", "baris": baris, "koin": bonus, "xp": Data.tambah_xp(10 + skor * 3)}
	start_match(cfg)

# ------------------------------------------------------------------ tim saya
func _scr_tim() -> void:
	var vs := _vs()
	_paint_bg()
	_redupkan(0.5, 0.0)
	# geser jari di sisi kanan untuk memutar pemain
	var putar := Control.new()
	putar.set_meta("diam", true)
	putar.position = Vector2(700, 90)
	putar.size = Vector2(vs.x - 700, vs.y - 90)
	putar.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventScreenDrag:
			_putar += e.relative.x * 0.012)
	_screen.add_child(putar)
	_top_bar("Tim saya")
	var tabs := _baris(7)
	for i in [0, 1, 6, 2, 3, 4, 5]:
		var b := UI.button(["Seragam", "Pemain", "Latih tim", "Jurus", "Gocekan", "Selebrasi", "Taktik"][i], UI.KUNYIT if i == _tab_tim else UI.KAIN, Vector2(90, 54), 16)
		b.pressed.connect(func() -> void:
			Data.simpan()
			_tab_tim = i
			show_screen("tim"))
		tabs.add_child(b)
	_taruh(tabs, Vector2(24, 94))
	if _tab_tim == 6:
		var pt := PapanTaktik.new()
		pt.isi = Taktik.sah(Data.tim.get("taktik"))
		pt.nama = (Data.tim["pemain"] as Array).map(func(x: Dictionary) -> String: return String(x["nama"]))
		pt.berubah.connect(func(isi: Dictionary) -> void:
			Data.tim["taktik"] = isi.duplicate()
			Data.simpan())
		_taruh(pt, Vector2(24, 160))
		return
	var p := UI.panel(UI.KAIN, 12, 18)
	p.custom_minimum_size = Vector2(660, 0)
	match _tab_tim:
		0:
			p.add_child(_tab_seragam())
		1:
			p.add_child(_tab_pemain())
		3:
			p.add_child(_tab_jurus())
		4:
			p.add_child(_tab_gocekan())
		5:
			p.add_child(_tab_selebrasi())
		_:
			p.add_child(_tab_latih())
	_taruh(p, Vector2(24, 160))

func _isian(t: String, maks: int, lebar: float, ukuran := 22) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.max_length = maks
	e.custom_minimum_size = Vector2(lebar, 50)
	UI.isian(e, ukuran)
	return e

func _tab_seragam() -> Control:
	var v := _kolom(12)
	var logo := _logo(Data.tim_laga(Data.tim), 92)
	var top := _baris(14)
	top.add_child(logo)
	var nama := _isian(String(Data.tim.get("nama", "")), 20, 330, 24)
	var kode := _isian(String(Data.tim.get("kode", "")), 3, 96, 24)
	for it in [["Nama tim", nama], ["Kode", kode]]:
		var k := _kolom(4)
		k.alignment = BoxContainer.ALIGNMENT_CENTER
		k.add_child(UI.label(it[0], 16, Color(UI.TINTA, 0.7)))
		k.add_child(it[1])
		top.add_child(k)
	v.add_child(top)
	var refresh := func() -> void:
		logo.data = Data.tim_laga(Data.tim)
		logo.queue_redraw()
	var semula: Array = [Data.tim.get("nama", ""), Data.tim.get("kode", "")]      # dipakai lagi kalau kolomnya dikosongkan
	nama.text_changed.connect(func(t: String) -> void:
		var kosong := t.strip_edges() == ""
		Data.tim["nama"] = semula[0] if kosong else t.strip_edges()
		Data.tim["kode"] = semula[1] if kosong else Data.kode_dari(t)
		kode.text = Data.tim["kode"]
		refresh.call())
	kode.text_changed.connect(func(t: String) -> void:
		Data.tim["kode"] = semula[1] if t.strip_edges() == "" else t.strip_edges().to_upper()
		refresh.call())
	var bentuk := _baris(8)
	bentuk.add_child(_judul_baris("Bentuk logo"))
	for i in 3:
		var d := Data.tim_laga(Data.tim)
		d["logo_bentuk"] = i
		d["kode"] = ""
		var lb := UI.button("", UI.KUNYIT if int(Data.tim.get("logo_bentuk", 0)) == i else Color.WHITE, Vector2(62, 56))
		var lg := _logo(d, 40)
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lg.position = Vector2(11, 6)
		lg.size = Vector2(40, 40)
		lb.add_child(lg)
		lb.pressed.connect(func() -> void:
			Data.tim["logo_bentuk"] = i
			show_screen("tim"))
		bentuk.add_child(lb)
	v.add_child(bentuk)
	var mot := _baris(8)
	mot.add_child(_judul_baris("Motif"))
	for i in Data.MOTIF_NAMA.size():
		var b := UI.button(Data.MOTIF_NAMA[i], UI.KUNYIT if int(Data.tim.get("motif", 0)) == i else Color.WHITE, Vector2(88, 48), 14)
		b.pressed.connect(func() -> void:
			Data.tim["motif"] = i
			show_screen("tim"))
		mot.add_child(b)
	v.add_child(mot)
	var bg := _baris(8)
	bg.add_child(_judul_baris("Warnai"))
	for it in [["jersey", "Jersey"], ["logo_warna", "Motif, logo"], ["celana", "Celana"], ["kaos", "Kaos kaki"]]:
		var b := UI.button(it[1], UI.KUNYIT if it[0] == _bagian else Color.WHITE, Vector2(112, 48), 15)
		b.pressed.connect(func() -> void:
			_bagian = it[0]
			show_screen("tim"))
		bg.add_child(b)
	v.add_child(bg)
	v.add_child(_swatches(_bagian))
	return v

func _judul_baris(t: String) -> Label:
	var l := UI.label(t, 17)
	l.custom_minimum_size = Vector2(112, 0)
	return l

## Pilih pemain dari fotonya, lalu atur nama, nomor, dan dandanannya. Pemain di latar ikut berubah.
## Deretan foto pemain untuk memilih siapa yang diatur, mulai dari peran awal.
func _deret_wajah(t: Dictionary, awal: int) -> Control:
	var foto := _baris(8)
	for r in range(awal, 5):
		var b := UI.button("", UI.KUNYIT if r == _orang else Color.WHITE, Vector2(117, 112), 14)
		var k := _kolom(2)
		k.set_anchors_preset(Control.PRESET_FULL_RECT)
		k.alignment = BoxContainer.ALIGNMENT_CENTER
		var w := _wajah(t, r, 74)
		w.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		k.add_child(w)
		var l := UI.label(PERAN[r], 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(l)
		for n in k.find_children("*", "Control", true, false):
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(k)
		b.pressed.connect(func() -> void:
			_orang = r
			Data.simpan()
			show_screen("tim"))
		foto.add_child(b)
	return foto

func _rapor_pemain(orang: Dictionary) -> Label:
	var r: Dictionary = orang.get("rapor", {})
	var n := int(r.get("laga", 0))
	if n == 0:
		return UI.label("Belum main", 17, Color(UI.TINTA, 0.7))
	return UI.label("%d laga   %d gol   %d umpan gol   nilai %.1f   terbaik %d kali" % [n, int(r["gol"]), int(r["umpan"]), float(r["nilai"]) / n, int(r["terbaik"])], 17, Color(UI.TINTA, 0.8))

## Selebrasi tiap pemain; contohnya langsung diperagakan pemain di kanan.
func _tab_selebrasi() -> Control:
	_orang = maxi(1, _orang)      # kiper merayakan di gawangnya sendiri
	var v := _kolom(14)
	v.add_child(_deret_wajah(Data.tim_laga(Data.tim), 1))
	var orang: Dictionary = Data.tim["pemain"][_orang]
	var kini := String(orang.get("selebrasi", ""))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for id in [""] + Selebrasi.DAFTAR.keys():
		var b := UI.button("Acak" if id == "" else Selebrasi.DAFTAR[id]["nama"], UI.KUNYIT if id == kini else Color.WHITE, Vector2(202, 72), 19)
		b.pressed.connect(func() -> void:
			orang["selebrasi"] = id
			Data.simpan()
			show_screen("tim")
			_peragakan(id))
		g.add_child(b)
	v.add_child(g)
	return v

func _tab_pemain() -> Control:
	var v := _kolom(8)
	var t: Dictionary = Data.tim_laga(Data.tim)
	var orang: Dictionary = Data.tim["pemain"][_orang]
	v.add_child(_deret_wajah(t, 0))
	v.add_child(_rapor_pemain(orang))
	var h := _baris(10)
	h.add_child(_judul_baris("Nama"))
	var ne := _isian(String(orang.get("nama", "")), 14, 230)
	var semula := String(orang.get("nama", ""))
	ne.text_changed.connect(func(x: String) -> void: orang["nama"] = semula if x.strip_edges() == "" else x.strip_edges())
	h.add_child(ne)
	var no := UI.judul(str(int(orang.get("nomor", _orang + 1))), 28)
	no.custom_minimum_size = Vector2(64, 0)
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ubah := func(d: int) -> void:
		orang["nomor"] = wrapi(int(orang["nomor"]) + d, 1, 100)
		no.text = str(int(orang["nomor"]))
	for d in [-1, 1]:
		var b := UI.button("-" if d < 0 else "+", Color.WHITE, Vector2(54, 50), 26)
		b.pressed.connect(ubah.bind(d))
		h.add_child(b)
		if d < 0:
			h.add_child(no)
	v.add_child(h)
	var pakai: Dictionary = t["tampil"][_orang]
	var kaki := ["Sepatu", "Kaus pendek", "Nyeker", "Sandal jepit"]
	_pilihan(v, "Kaki", kaki.slice(0, 2) if _orang == 0 else kaki, int(pakai.get("kaki", 0)), "kaki")
	_pilihan(v, "Badan", ["Biasa", "Gempal", "Ramping"], int(pakai.get("badan", 0)), "badan")
	_pilihan(v, "Rambut", ["Cepak", "Pendek", "Poni", "Rapi", "Sisir", "Ikal"], int(pakai.get("rambut", 0)), "rambut")
	var hl := _baris(6)
	hl.add_child(_judul_baris("Pelengkap"))
	for it in [["Bandana", "bandana"], ["Lutut", "lutut"], ["Gelang", "gelang"], ["Handuk", "handuk"]]:
		if _orang == 0 and it[1] == "gelang":
			continue
		var ada: bool = int(pakai.get(it[1], 0)) > 0
		var b := UI.button(it[0], UI.KUNYIT if ada else Color.WHITE, Vector2(112, 50), 15)
		b.pressed.connect(_dandan.bind(it[1], 0 if ada else 1))
		hl.add_child(b)
	v.add_child(hl)
	return v

func _pilihan(v: Node, judul: String, isi: Array, kini: int, kunci: String) -> void:
	var h := _baris(6)
	h.add_child(_judul_baris(judul))
	var lebar := (606.0 - 118.0) / isi.size() - 6.0
	for i in isi.size():
		var b := UI.button(isi[i], UI.KUNYIT if i == kini else Color.WHITE, Vector2(minf(lebar, 126.0), 50), 15 if isi.size() < 5 else 13)
		b.pressed.connect(_dandan.bind(kunci, i))
		h.add_child(b)
	v.add_child(h)

func _dandan(kunci: String, nilai: int) -> void:
	var orang: Dictionary = Data.tim["pemain"][_orang]
	if not orang.has("tampil"):
		orang["tampil"] = {}
	orang["tampil"][kunci] = nilai
	if kunci == "rambut":
		orang["tampil"]["bandana"] = 0       # bandana dipasang di kepala cepak
	Data.simpan()
	show_screen("tim")

## Gambar isyarat: stik (lingkaran dengan titik), geseran (panah), atau ketukan beruntun (titik).
class Isyarat extends Control:
	var jenis := "depan"
	func _draw() -> void:
		var c := size * 0.5
		var w := UI.KAIN
		match jenis:
			"depan", "samping", "belakang":
				draw_arc(c, 19.0, 0.0, TAU, 40, w, 3.0, true)
				draw_circle(c + {"depan": Vector2(12, 0), "samping": Vector2(0, -12), "belakang": Vector2(-12, 0)}[jenis], 9.0, w, true, -1.0, true)
			"dua", "tiga":
				var n := 2 if jenis == "dua" else 3
				for i in n:
					draw_circle(c + Vector2((i - (n - 1) * 0.5) * 17.0, 0), 6.5, w, true, -1.0, true)
			_:
				for a in ({"atas": [Vector2.UP], "bawah": [Vector2.DOWN], "geser": [Vector2.LEFT, Vector2.RIGHT]}[jenis] as Array):
					var s := Vector2(-a.y, a.x)
					var u: Vector2 = c + a * 20.0
					draw_line(c - (a * 16.0 if jenis != "geser" else Vector2.ZERO), u - a * 8.0, w, 6.0, true)
					draw_colored_polygon(PackedVector2Array([u, u - a * 14.0 + s * 11.0, u - a * 14.0 - s * 11.0]), w)

## Pilih gocekan: delapan isyarat, lalu ganti dengan panah. Pemain di latar yang menunjukkan geraknya.
func _tab_gocekan() -> Control:
	var v := _kolom(16)
	var pilih: Dictionary = Gaya.sah(Data.tim.get("gocekan"))
	var g := _baris(6)
	for t in Gaya.TEMPAT:
		var b := UI.button("", UI.KUNYIT if t == _tempat_gocek else Color.WHITE, Vector2(72, 72))
		var i := Isyarat.new()
		i.jenis = t
		i.set_anchors_preset(Control.PRESET_FULL_RECT)
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(i)
		b.pressed.connect(func() -> void:
			_tempat_gocek = t
			show_screen("tim")
			_mulai_contoh(pilih[t]))
		g.add_child(b)
	v.add_child(g)
	var h := _baris(10)
	var kini: String = pilih[_tempat_gocek]
	for arah in [-1, 0, 1]:
		if arah == 0:
			var n := UI.judul(String(Gaya.DAFTAR[kini]["nama"]).get_slice(" (", 0), 30, UI.KAIN)
			n.custom_minimum_size = Vector2(444, 72)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(n)
			continue
		var b := UI.button("<" if arah < 0 else ">", Color.WHITE, Vector2(80, 72), 34)
		b.pressed.connect(func() -> void:
			var semua: Array = Gaya.DAFTAR.keys()
			pilih[_tempat_gocek] = semua[posmod(semua.find(kini) + arah, semua.size())]
			Data.tim["gocekan"] = pilih
			Data.simpan()
			show_screen("tim")
			_mulai_contoh(pilih[_tempat_gocek]))
		h.add_child(b)
	v.add_child(h)
	return v

func _peragakan(id: String) -> void:
	if _bg_model == null or id == "":
		return
	_contoh = ""
	_raya = id
	_raya_t = 0.0
	_bg_bola.visible = id == "bola"
	_bg_model.get_node("Rupa").ekspresi = "senang"
	Pemain.find_anim(_bg_model).play("g/" + Selebrasi.DAFTAR[id]["klip"], 0.2)
	_panggung.tokoh[0]["jari"].mulai(id)

## Majukan peragaan selebrasi, lalu kembali berdiri menginjak bola.
func _main_raya(dt: float) -> void:
	if _raya == "":
		return
	_raya_t += dt
	if _raya == "bola":
		_bg_bola.position = Pemain.titik_lintas("juggling", fposmod(_raya_t, 2.7))
	if _raya_t > (2.7 if _raya == "bola" else Pemain.GERAKAN.get_animation(Selebrasi.DAFTAR[_raya]["klip"]).length + 0.4) or _last_screen != "tim" or _tab_tim != 5:
		_raya = ""
		_panggung.tokoh[0]["jari"].selesai()
		_bg_bola.visible = true
		_bg_bola.position = Vector3(0.155, Bola.R, 0.33)
		_bg_model.get_node("Rupa").ekspresi = "ramah"
		Pemain.find_anim(_bg_model).play("g/injak", 0.35)

func _klip_contoh() -> String:
	return {"elastico": "elastico_ki", "putar": "putar_ki", "tarik": "tarik", "pelangi": "pelangi"}.get(_contoh, _contoh + "_ki")

func _mulai_contoh(id: String) -> void:
	if _bg_model == null:
		return
	_contoh = id
	_contoh_t = 0.0
	Pemain.find_anim(_bg_model).play("g/" + _klip_contoh(), 0.12)

## Majukan contoh gocekan; mengembalikan putaran badan tambahan.
func _main_contoh(dt: float) -> float:
	if _contoh == "":
		return 0.0
	_contoh_t += dt
	var a: Animation = Pemain.GERAKAN.get_animation(_klip_contoh())
	var lama := maxf(a.length, 1.3 if _contoh == "pelangi" else 0.0)
	if _contoh_t > lama + 0.5:
		_contoh = ""
		_bg_bola.position = Vector3(0.155, Bola.R, 0.33)
		Pemain.find_anim(_bg_model).play("g/injak", 0.35)
		return 0.0
	var q := Vector3.ZERO
	if _contoh == "pelangi":
		q = Pemain.titik_lintas("pelangi", _contoh_t)
	else:
		q = Gaya.titik(a.get_meta("bola") if a.has_meta("bola") else Gaya.DAFTAR[_contoh]["bola"], _contoh_t)
	var putar: float = (1.0 if _contoh == "putar" else float(Gaya.DAFTAR[_contoh].get("putar", 0.0))) * TAU * smoothstep(0.0, 1.0, _contoh_t / a.length)
	_bg_bola.position = q.rotated(Vector3.UP, -putar)
	return putar

## Koin dari laga dan misi dipakai di sini: tim yang rajin berlatih terasa beda di lapangan.
func _tab_latih() -> Control:
	var v := _kolom(14)
	var ikon := {"lari": "lari", "tembak": "bola", "rebut": "sepatu", "kiper": "latihan"}
	for jenis in Data.LATIH:
		var d: Dictionary = Data.LATIH[jenis]
		var n: int = Data.tingkat_latih(jenis)
		var h := _baris(14)
		h.add_child(UI.icon(ikon[jenis], 50, UI.CABAI))
		var k := _kolom(3)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.add_child(UI.label(d["nama"], 23))
		var petak := _baris(5)
		for i in Data.LATIH_MAKS:
			var c := ColorRect.new()
			c.color = UI.DAUN if i < n else UI.REDUP
			c.custom_minimum_size = Vector2(50, 10)
			petak.add_child(c)
		k.add_child(petak)
		h.add_child(k)
		if n >= Data.LATIH_MAKS:
			var pn := UI.label("Penuh", 20, UI.DAUN)
			pn.custom_minimum_size = Vector2(170, 64)
			pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(pn)
		else:
			var harga: int = Data.harga_latih(jenis)
			var b := UI.button("Latih  %d" % harga, UI.KUNYIT if Data.koin >= harga else UI.REDUP, Vector2(170, 64), 21)
			b.pressed.connect(func() -> void:
				if Data.beli_latih(jenis):
					show_screen("tim")
					toast("%s naik ke tingkat %d" % [d["nama"], n + 1])
				else:
					toast("Koin kurang %d" % (harga - Data.koin)))
			h.add_child(b)
		v.add_child(h)
	return v

## Jurus terbuka lewat level. Petaknya sedikit, jadi harus memilih yang cocok dengan cara mainmu.
func _tab_jurus() -> Control:
	var v := _kolom(8)
	var petak := Jenjang.petak(Data.level)
	var ket := "%d / %d" % [Data.jurus.size(), petak] if petak > 0 else "Level %d" % Jenjang.PETAK[0]
	v.add_child(UI.label(ket, 17, Color(UI.TINTA, 0.7)))
	var kisi := GridContainer.new()
	kisi.columns = 2
	kisi.add_theme_constant_override("h_separation", 10)
	kisi.add_theme_constant_override("v_separation", 8)
	v.add_child(kisi)
	for j in Jenjang.JURUS:
		var d: Dictionary = Jenjang.JURUS[j]
		var buka := Data.jurus_terbuka(j)
		var pakai: bool = Data.jurus.has(j)
		var b := UI.button("", UI.KUNYIT if pakai else (Color.WHITE if buka else UI.REDUP), Vector2(306, 80), 18)
		var h := _baris(10)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 12
		h.offset_right = -8
		h.offset_bottom = -6
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := UI.icon(d["ikon"] if buka else "kunci", 38, UI.TINTA if buka else Color(UI.TINTA, 0.45))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var k := _kolom(0)
		k.alignment = BoxContainer.ALIGNMENT_CENTER
		k.add_child(UI.label(d["nama"], 19))
		k.add_child(_paragraf(d["arti"] if buka else "Terbuka di level %d" % int(d["level"]), 14, Color(UI.TINTA, 0.75), 226))
		h.add_child(k)
		for n in h.find_children("*", "Control", true, false):
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		b.pressed.connect(func() -> void:
			if Data.pasang_jurus(j):
				show_screen("tim")
			else:
				toast("Lepas satu jurus dulu" if buka and petak > 0 else "Terbuka di level %d" % maxi(int(d["level"]), Jenjang.PETAK[0])))
		kisi.add_child(b)
	return v

func _swatches(key: String) -> HBoxContainer:
	var h := _baris(8)
	h.add_child(_judul_baris(""))
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	h.add_child(grid)
	for i in Data.PALETTE.size():
		var hex: String = Data.PALETTE[i]
		var locked: bool = i >= Data.PALETTE_FREE and not Data.warna_terbuka.has(i)
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 50)
		b.focus_mode = Control.FOCUS_NONE
		b.add_to_group("pilihan")
		var pilih: bool = String(Data.tim.get(key, "")) == hex
		var sb := UI.style(Color(hex), 8, 0, 5 if pilih else 2)
		if locked:
			sb.bg_color = Color(hex).lerp(UI.KAIN, 0.35)
		for st in ["normal", "pressed", "hover", "hover_pressed"]:
			b.add_theme_stylebox_override(st, sb)
		if locked:
			b.text = str(Data.COLOR_PRICE)
			b.add_theme_font_override("font", UI.badan(800))
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_color_override("font_color", UI.KAIN)
			b.add_theme_color_override("font_outline_color", UI.TINTA)
			b.add_theme_constant_override("outline_size", 5)
		b.pressed.connect(func() -> void:
			Suara.main("klik", 0.5)
			if locked:
				if Data.koin < Data.COLOR_PRICE:
					toast("Warna ini %d koin, kurang %d" % [Data.COLOR_PRICE, Data.COLOR_PRICE - Data.koin])
					return
				Data.koin -= Data.COLOR_PRICE
				Data.warna_terbuka.append(i)
			Data.tim[key] = hex
			if key == "jersey":
				Data.tim["kaos"] = hex
			show_screen("tim")
			if locked:
				toast("Warna baru terbuka"))
		grid.add_child(b)
	return h

# ------------------------------------------------------------------ atur
## Menata tombol dengan latar lapangan dilihat dari kamera laga.
func _scr_tombol() -> void:
	var t := TataTombol.new()
	t.set_meta("diam", true)
	t.selesai.connect(show_screen.bind("kontrol"))
	_screen.add_child(t)

func _scr_kamera() -> void:
	_top_bar("Kamera")
	var p := PanelKamera.new()
	p.berubah.connect(func() -> void: _atur_kamera())
	p.selesai.connect(show_screen.bind("atur"))
	_taruh(p, Vector2(24, 100))

## Ikon TikTok, Instagram, YouTube dan nama akunnya.
func _sosmed(tinggi: float, warna: Color, garis: bool) -> HBoxContainer:
	var h := _baris(8)
	var g := TextureRect.new()
	g.texture = preload("res://assets/ikon_sosmed.png")
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g.custom_minimum_size = Vector2(tinggi * 3.0, tinggi)
	h.add_child(g)
	var l := UI.label("Bilhaqtv", 17, warna)
	if garis:
		l.add_theme_color_override("font_outline_color", UI.TINTA)
		l.add_theme_constant_override("outline_size", 6)
	h.add_child(l)
	return h

func _seg_row(parent: Node, title: String, options: Array, current: int, on_pick: Callable) -> void:
	var h := _baris(8)
	var lab := UI.label(title, 21)
	lab.custom_minimum_size = Vector2(170, 0)
	h.add_child(lab)
	for i in options.size():
		var b := UI.button(String(options[i]), UI.KUNYIT if i == current else Color.WHITE, Vector2(116, 48), 18)
		b.pressed.connect(func() -> void:
			on_pick.call(i)
			Settings.save_settings()
			show_screen(_last_screen))
		h.add_child(b)
	parent.add_child(h)

# ------------------------------------------------------------------ pertandingan
func start_match(cfg: Dictionary) -> void:
	_last_cfg = cfg
	# level komputer; babak tantangan punya takaran sendiri, dan lawan teman tidak diubah
	if cfg.get("mode", "laga") == "laga" and not cfg.has("babak") and (cfg.get("jaringan", "") == "" or (cfg["jaringan"] == "tuan" and cfg.get("tim_tamu", 1) == 0)) and (cfg.get("tim", []) as Array).size() > 1:
		if not cfg.has("kuat"):
			cfg["kuat"] = float(cfg["tim"][1].get("kekuatan", 0.5))
		cfg["tim"][1]["kekuatan"] = Settings.kuat_lawan(cfg["kuat"])
		cfg["tim"][1]["sulit"] = Settings.level == 2
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_screen = null
		_toast = null
	_buka_lapangan(false)
	if _panggung != null:
		_panggung.queue_free()
		_panggung = null
		_bg_model = null
		_bg_bola = null
	if _match != null:
		_match.queue_free()
	var m = Match.new(cfg)
	m.keluar.connect(_on_keluar)
	add_child(m)
	_match = m

func _on_keluar(tujuan: String) -> void:
	match tujuan:
		"ulang":
			var c := _last_cfg
			if c.get("jaringan", "") == "tuan":
				# laga ulang bersama: tablet teman ikut memuat dari awal
				show_screen("mabar")
				_mulai_mabar()
				return
			if _match != null:
				_match.queue_free()
				_match = null
			start_match(c)
		"lanjut":
			show_screen(String(_last_cfg.get("kembali", "karier")))
		_:
			show_screen("beranda")
