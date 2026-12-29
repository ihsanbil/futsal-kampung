extends Button
## Kartu koleksi satu pemain: foto 3D pemainnya di atas logam menurut tingkatnya.
## Kecil (ringkas) hanya nilai, posisi, foto, dan nama; besar ditambah enam kemampuan.
## Fotonya dibuka saat kartunya masuk layar dan dilepas lagi saat keluar, jadi puluhan kartu tidak menumpuk di memori.

const UI = preload("res://scripts/ui.gd")
const Logo = preload("res://scripts/logo.gd")
const Foto = preload("res://scripts/foto_kartu.gd")
const LOGO := preload("res://assets/menu/logo.png")
const RASIO := 1.4
const NAMA := {"legenda": "Legenda", "epik": "Epik", "langka": "Langka", "biasa": "Biasa"}
## Logam tiap tingkat: atas, tengah, bawah, papan nama, garis tepi, tulisan nilai.
const RUPA := {
	"legenda": [Color("ffe9a6"), Color("d79a2c"), Color("5c3808"), Color("1d1203"), Color("ffdf8e"), Color("2b1a02")],
	"epik": [Color("d9b8ff"), Color("7b3fe0"), Color("2a0f5c"), Color("140630"), Color("c79bff"), Color("ffffff")],
	"langka": [Color("a8f1ff"), Color("1899bd"), Color("05384c"), Color("03202e"), Color("7fe6ff"), Color("ffffff")],
	"biasa": [Color("dfe7ee"), Color("7f8fa0"), Color("333f4c"), Color("151d27"), Color("c3cfda"), Color("16202b")]}
const KEMAMPUAN := [["lari", "LARI"], ["tembak", "TEMBAK"], ["oper", "OPER"], ["gocek", "GOCEK"], ["jaga", "JAGA"], ["fisik", "FISIK"]]

static var _titik := {}      # tepi kartu bersudut bulat, dalam satuan kartu 300 x 420

var item := {}
var dimiliki := true
var ringkas := false
var terbalik := false: set = balik      # punggung kartu
var tetap := false                      # digambar sekali untuk kartu 3D: fotonya dipasang dari luar
var _foto: Texture2D
var _terlihat := false

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS
	for n in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(n, StyleBoxEmpty.new())

func _ready() -> void:
	set_process(false)
	if tetap:
		return
	var v := VisibleOnScreenNotifier2D.new()
	add_child(v)
	v.screen_entered.connect(_tampak.bind(true))
	v.screen_exited.connect(_tampak.bind(false))
	resized.connect(func() -> void: v.rect = Rect2(Vector2.ZERO, size).grow(60.0))
	v.rect = Rect2(Vector2.ZERO, size).grow(60.0)

func atur(p_item: Dictionary, p_dimiliki := true, p_ringkas := false) -> void:
	item = p_item
	dimiliki = p_dimiliki
	ringkas = p_ringkas
	tooltip_text = ""
	queue_redraw()

## Bisa diketuk dan dipilih stik.
func bisa_dipilih(tekan: Callable) -> void:
	add_to_group("pilihan")
	pressed.connect(tekan)
	button_down.connect(_tekan.bind(0.95, 0.09))
	button_up.connect(_tekan.bind(1.0, 0.32))

func _tekan(ke: float, lama: float) -> void:
	if Settings.kurangi_gerak:
		return
	pivot_offset = size * 0.5
	create_tween().tween_property(self, "scale", Vector2.ONE * ke, lama).set_trans(Tween.TRANS_QUAD if ke < 1.0 else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func balik(b: bool) -> void:
	terbalik = b
	queue_redraw()

func pasang_foto(t: Texture2D) -> void:
	_foto = t
	queue_redraw()

func punya_foto() -> bool:
	return _foto != null

func _tampak(ya: bool) -> void:
	_terlihat = ya
	if not ya:
		_foto = null
	set_process(ya and _foto == null)

func _process(_dt: float) -> void:
	if item.is_empty():
		return
	_foto = Foto.ambil(item)
	if _foto != null:
		set_process(false)
		queue_redraw()

func tingkat() -> String:
	var t := String(item.get("tingkat", "biasa"))
	return t if RUPA.has(t) else "biasa"

static func bulat(jarak: float, sudut: float) -> PackedVector2Array:
	var kunci := "%.1f/%.1f" % [jarak, sudut]
	if not _titik.has(kunci):
		var p := PackedVector2Array()
		var a := Vector2(jarak, jarak)
		var b := Vector2(300.0 - jarak, 420.0 - jarak)
		for it in [[Vector2(a.x + sudut, a.y + sudut), PI], [Vector2(b.x - sudut, a.y + sudut), PI * 1.5], [Vector2(b.x - sudut, b.y - sudut), 0.0], [Vector2(a.x + sudut, b.y - sudut), PI * 0.5]]:
			for i in 7:
				p.append(it[0] + Vector2.from_angle(it[1] + PI * 0.5 * i / 6.0) * sudut)
		_titik[kunci] = p
	return _titik[kunci]

func _poli(titik: PackedVector2Array, warna: Callable) -> void:
	var w := PackedColorArray()
	for p in titik:
		w.append(warna.call(p))
	draw_polygon(titik, w)

func _garis(titik: PackedVector2Array, warna: Color, tebal: float) -> void:
	var p := titik.duplicate()
	p.append(p[0])
	draw_polyline(p, warna, tebal, true)

func _tulis(font: Font, x: float, y: float, t: String, u: float, warna: Color, rata := HORIZONTAL_ALIGNMENT_LEFT, lebar := -1.0) -> void:
	draw_string(font, Vector2(x, y), t, rata, lebar, int(round(u)), warna)

func _draw() -> void:
	if size.x < 30.0:
		return
	var s := minf(size.x / 300.0, size.y / 420.0)
	# Semua digambar dalam satuan kartu 300 x 420, lalu dibesarkan; hurufnya tetap tajam karena digambar pada ukuran aslinya.
	var o := (size - Vector2(300, 420) * s) * 0.5
	draw_set_transform(o, 0.0, Vector2.ONE * s)
	if terbalik:
		_punggung()
		return
	var r: Array = RUPA[tingkat()]
	var redup := func(c: Color) -> Color: return c if dimiliki else c.lerp(Color("101a26"), 0.72)
	var logam := func(p: Vector2) -> Color:
		var v := clampf((p.y + (p.x - 150.0) * 0.18) / 330.0, 0.0, 1.0)
		return redup.call((r[0] as Color).lerp(r[1], v * 2.0) if v < 0.5 else (r[1] as Color).lerp(r[2], v * 2.0 - 1.0))
	# Badan logam dibelah jadi pita mendatar supaya gradasinya tiga warna, bukan dua.
	var tepi := bulat(0.0, 17.0)
	_poli(tepi, logam)
	for i in 6:
		var y0 := 17.0 + i * 46.0
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(300, y0), Vector2(300, y0 + 46.0), Vector2(0, y0 + 46.0)]),
			PackedColorArray([logam.call(Vector2(0, y0)), logam.call(Vector2(300, y0)), logam.call(Vector2(300, y0 + 46.0)), logam.call(Vector2(0, y0 + 46.0))]))
	# Garis lapangan futsal di belakang pemain.
	var kapur: Color = redup.call(Color(1, 1, 1, 0.26))
	draw_arc(Vector2(168, 150), 104.0, 0.0, TAU, 64, kapur, 3.0, true)
	draw_line(Vector2(168, 6), Vector2(168, 300), kapur, 3.0, true)
	for i in 3:
		var x := 214.0 + i * 34.0
		draw_polygon(PackedVector2Array([Vector2(x, 4), Vector2(x + 15, 4), Vector2(x - 105, 300), Vector2(x - 120, 300)]) if i < 2 else PackedVector2Array([Vector2(x, 4), Vector2(x + 14, 4), Vector2(x - 106, 300), Vector2(x - 120, 300)]),
			PackedColorArray([Color(1, 1, 1, 0.16 if dimiliki else 0.04)]))
	if _foto != null:
		# Geser sedikit ke kanan: kolom kiri milik nilai dan logo klub.
		var g := Vector2(_foto.get_size())
		var lebar := 306.0
		var tinggi := lebar * g.y / g.x
		var kiri := 14.0
		var tampak := 298.0 - kiri
		var atas := 26.0
		var bawah := minf(tinggi, 296.0)
		var sumber := Rect2(0, 0, g.x * tampak / lebar, g.y * bawah / tinggi)
		draw_texture_rect_region(_foto, Rect2(kiri, atas, tampak, bawah), sumber, Color.WHITE if dimiliki else Color(0.02, 0.04, 0.07, 0.92))
	# Papan nama condong, menutup pinggang pemain.
	var dasar: Color = r[3]
	var papan := PackedVector2Array([Vector2(0, 306), Vector2(300, 284)])
	for p in tepi.slice(14):
		papan.append(p)
	_poli(papan, func(p: Vector2) -> Color: return redup.call(dasar.lightened(0.10 if p.y < 320.0 else 0.0)))
	draw_line(Vector2(0, 306), Vector2(300, 284), redup.call(r[4]), 3.5, true)
	# Nilai, posisi, logo klub.
	var tinta: Color = r[5] if dimiliki else Color("8fa3b5")
	_tulis(UI.JUDUL, 18, 76, str(int(item.get("rating", 0))), 72, tinta)
	_tulis(UI.JUDUL, 20, 106, String(item.get("posisi", "ALA")), 29, tinta)
	if dimiliki:
		Logo.draw_logo(self, Vector2(45, 147), 54.0, Foto.logo(item))
	var nama := String(item.get("nama", ""))
	var u := 38.0
	while u > 18.0 and UI.JUDUL.get_string_size(nama, HORIZONTAL_ALIGNMENT_LEFT, -1, int(u)).x > 268.0:
		u -= 1.0
	var terang := Color.WHITE if dimiliki else Color("9fb1c2")
	if ringkas:
		_tulis(UI.JUDUL, 14, 362, nama, u, terang, HORIZONTAL_ALIGNMENT_CENTER, 272)
		_tulis(UI.badan(600), 14, 392, String(item.get("julukanKlub", item.get("klub", ""))), 19, redup.call(r[4]), HORIZONTAL_ALIGNMENT_CENTER, 272)
	else:
		_tulis(UI.JUDUL, 14, 340, nama, u - 2.0, terang, HORIZONTAL_ALIGNMENT_CENTER, 272)
		var st: Dictionary = item.get("statistik", {})
		for i in KEMAMPUAN.size():
			var x: float = [21.0, 107.0, 213.0][i % 3]
			var y := 371.0 + int(i / 3) * 28.0
			var angka := str(int(st.get(KEMAMPUAN[i][0], 60)))
			_tulis(UI.JUDUL, x, y, angka, 25, redup.call(r[4]))
			_tulis(UI.badan(600), x + 30.0, y - 1.0, KEMAMPUAN[i][1], 14, terang)
	_garis(bulat(1.5, 16.0), redup.call(r[4]), 3.0)
	_garis(bulat(7.0, 12.0), Color(redup.call(r[4]), 0.35), 1.2)
	if is_hovered() and not disabled and is_in_group("pilihan"):
		_garis(bulat(-3.0, 18.0), UI.KUNYIT, 3.0)

func _punggung() -> void:
	_poli(bulat(0.0, 17.0), func(p: Vector2) -> Color: return Color("16304a").lerp(Color("071320"), p.y / 420.0))
	var g := Color(0.35, 0.78, 0.95, 0.20)
	draw_arc(Vector2(150, 210), 92.0, 0.0, TAU, 64, g, 3.0, true)
	draw_line(Vector2(10, 210), Vector2(290, 210), g, 3.0, true)
	for y in [8.0, 412.0]:
		draw_arc(Vector2(150, y), 74.0, 0.0 if y < 100.0 else PI, PI if y < 100.0 else TAU, 40, g, 3.0, true)
	var l := 236.0
	var t := l * LOGO.get_height() / LOGO.get_width()
	draw_rect(Rect2(20, 210 - t * 0.5 - 8, 260, t + 16), Color("0c2033"))
	draw_texture_rect(LOGO, Rect2(150 - l * 0.5, 210 - t * 0.5, l, t), false)
	_garis(bulat(1.5, 16.0), Color("4fb8dd"), 3.0)
	_garis(bulat(8.0, 12.0), Color(0.31, 0.72, 0.87, 0.35), 1.2)
