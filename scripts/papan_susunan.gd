extends Control
## Papan susunan: lima inti di lapangan miring dan lima cadangan di bawahnya. Ketuk satu pemain, lalu ketuk pemain lain untuk bertukar.
## Dipakai layar Susunan sebelum laga dan papan turun minum.

signal terpilih(i: int)
signal berubah

const UI = preload("res://scripts/ui.gd")
const Kaca = preload("res://scripts/kaca.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Taktik = preload("res://scripts/taktik.gd")
const Potret = preload("res://scripts/potret.gd")
const KW := 128.0
const KH := 68.0

var tim := {}                  # hasil Data.tim_laga: untuk seragam di foto
var pemain: Array = []         # daftar aslinya, urutannya diubah di sini
var segar: Array = []          # tenaga 0..1 tiap pemain, kosong berarti semua penuh
var formasi := "1-2-1"
var boleh_tukar := true
var pilih := 4
var saran := -1                # cadangan yang disarankan masuk
var kunci_tukar := []          # pemain yang tidak boleh ditukar
var _siap_tukar := false
var _tombol := []

class Lapang extends Control:
	var papan
	func _draw() -> void:
		var t: Callable = papan.titik
		var p := PackedVector2Array([t.call(0, 0), t.call(1, 0), t.call(1, 1), t.call(0, 1)])
		draw_polygon(p, PackedColorArray([Color(0.05, 0.20, 0.32, 0.88), Color(0.05, 0.20, 0.32, 0.88), Color(0.07, 0.30, 0.46, 0.88), Color(0.07, 0.30, 0.46, 0.88)]))
		for i in 6:      # lajur lantai
			if i % 2 == 0:
				draw_colored_polygon(PackedVector2Array([t.call(i / 6.0, 0), t.call((i + 1) / 6.0, 0), t.call((i + 1) / 6.0, 1), t.call(i / 6.0, 1)]), Color(1, 1, 1, 0.025))
		p.append(p[0])
		draw_polyline(p, Color(UI.KUNYIT, 0.55), 2.0, true)
		var g := Color(0.75, 0.92, 1.0, 0.42)
		var dalam := PackedVector2Array([t.call(0.03, 0.03), t.call(0.97, 0.03), t.call(0.97, 0.97), t.call(0.03, 0.97), t.call(0.03, 0.03)])
		draw_polyline(dalam, g, 1.5, true)
		draw_line(t.call(0.03, 0.5), t.call(0.97, 0.5), g, 1.5, true)
		for it in [[0.5, 0.5, 0.15, 0.0, TAU], [0.5, 0.03, 0.29, 0.0, PI], [0.5, 0.97, 0.29, PI, TAU]]:
			var a := PackedVector2Array()
			for k in 33:
				var s: float = lerpf(it[3], it[4], k / 32.0)
				a.append(t.call(it[0] + cos(s) * it[2], it[1] + sin(s) * it[2] * 0.62))
			draw_polyline(a, g, 1.5, true)
		# garis penghubung formasi
		var c: Array = range(5).map(func(i: int) -> Vector2: return papan.tempat(i))
		for a in range(1, 5):
			for b in range(a + 1, 5):
				if c[a].distance_to(c[b]) < size.x * 0.44:
					draw_line(c[a], c[b], Color(UI.KUNYIT, 0.55), 2.0, true)

## Warna tiap posisi, supaya kartu terbaca sekilas: kiper kuning, fixo biru, ala hijau, pivo merah.
const WARNA_POSISI := [Color("ffd21a"), Color("3fa9f5"), Color("4be36a"), Color("4be36a"), Color("ff5a3c")]

class Kartu extends Button:
	var papan
	var i := 0
	var foto: Control
	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		add_to_group("pilihan")
		size = Vector2(KW, KH)
		foto = Potret.new()
		foto.bulat = false
		foto.latar = Color(0, 0, 0, 0)
		foto.tepi = Color(0, 0, 0, 0)
		foto.position = Vector2(34, 0)
		foto.size = Vector2(44, 44)
		foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(foto)
		segarkan()
		pressed.connect(func() -> void: papan.ketuk(i))
	func segarkan() -> void:
		var p: Dictionary = papan.pemain[i]
		var ini: bool = papan.pilih == i
		var wp: Color = WARNA_POSISI[int(p["posisi"])]
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			var g = Kaca.buat({"sudut": [7.0, 7.0, 7.0, 7.0], "atas": Color(0.07, 0.15, 0.23, 0.95).lerp(wp, 0.28), "bawah": Color(0.04, 0.09, 0.15, 0.95).lerp(wp, 0.12), "tepi": Color(wp, 0.55), "tebal": 1.5})
			if ini:
				g.tepi = UI.EMAS if papan._siap_tukar else UI.KUNYIT
				g.tebal = 2.5
				g.pijar = 8.0
			elif papan.saran == i:
				g.tepi = UI.DAUN
				g.tebal = 2.0
			add_theme_stylebox_override(k, g)
		foto.pasang(papan.kit(i), int(p["wajah"]))
		queue_redraw()
	func _draw() -> void:
		var p: Dictionary = papan.pemain[i]
		var peran: int = i if i < 5 else int(p["posisi"])
		var wp: Color = WARNA_POSISI[int(p["posisi"])]
		draw_rect(Rect2(6, 8, 30, 18), Color(wp, 0.9))
		draw_string(UI.JUDUL, Vector2(6, 22), Skuad.SINGKAT[int(p["posisi"])], HORIZONTAL_ALIGNMENT_CENTER, 30, 14, UI.TINTA)
		var nilai: int = Skuad.nilai(p, peran)
		draw_string(UI.JUDUL, Vector2(80, 36), str(nilai), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UI.EMAS if nilai >= 80 else (UI.KAIN if nilai >= 65 else UI.SAMAR))
		var s: float = papan.segar[i] if i < papan.segar.size() else 1.0
		draw_rect(Rect2(8, 45, KW - 16, 3), Color(UI.GARIS, 0.5))
		draw_rect(Rect2(8, 45, (KW - 16) * s, 3), UI.DAUN if s > 0.6 else (UI.EMAS if s > 0.35 else UI.CABAI))
		draw_string(UI.badan(600), Vector2(4, 62), "%d  %s" % [int(p["nomor"]), p["nama"]], HORIZONTAL_ALIGNMENT_CENTER, KW - 8, 14, UI.KAIN)

func kit(i: int) -> Dictionary:
	var t := tim
	var gk: bool = i == 0 or (i >= 5 and int(pemain[i]["posisi"]) == 0)
	return preload("res://scripts/rupa.gd").seragam(t, i, gk)

## Titik lapangan (0..1, dari kiri dan dari gawang lawan) ke layar: bagian atas lebih sempit.
func titik(u: float, v: float) -> Vector2:
	var tinggi := size.y - KH - 44.0
	var q := pow(v, 1.12)
	var lebar := lerpf(size.x * 0.66, size.x, q)
	return Vector2(size.x * 0.5 + (u - 0.5) * lebar, 6 + q * (tinggi - 12))

func tempat(i: int) -> Vector2:
	var v: Vector2 = Taktik.FORMASI[formasi]["jaga"][i]
	return titik(0.5 + v.y / 16.5, remap(v.x, -19.0, -3.0, 0.89, 0.17))

func _ready() -> void:
	var l := Lapang.new()
	l.papan = self
	l.size = size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	for i in pemain.size():
		var k := Kartu.new()
		k.papan = self
		k.i = i
		add_child(k)
		_tombol.append(k)
	_letakkan()

func _letakkan() -> void:
	for i in _tombol.size():
		var k: Kartu = _tombol[i]
		if i < 5:
			k.position = tempat(i) - Vector2(KW, KH) * 0.5
			k.position = k.position.clamp(Vector2(0, 0), size - Vector2(KW, KH * 2 + 40))
		else:
			# lebih dari lima cadangan: kartunya mengecil supaya tetap satu baris
			var n := maxi(5, _tombol.size() - 5)
			var u := minf(1.0, size.x / (n * (KW + 6.0)))
			k.scale = Vector2(u, u)
			k.position = Vector2((size.x - KW * u) / (n - 1) * (i - 5), size.y - KH * (1.0 + u) * 0.5)

func ketuk(i: int) -> void:
	if _siap_tukar and i != pilih and boleh_tukar and not kunci_tukar.has(i) and not kunci_tukar.has(pilih):
		var a = pemain[i]
		pemain[i] = pemain[pilih]
		pemain[pilih] = a
		for l in [tim["tampil"], segar]:
			if maxi(i, pilih) < l.size():
				var b = l[i]
				l[i] = l[pilih]
				l[pilih] = b
		_siap_tukar = false
		saran = -1
		Suara.main("oper", 0.4)
		berubah.emit()
	else:
		_siap_tukar = boleh_tukar and not (_siap_tukar and i == pilih)
	pilih = i
	segarkan()
	terpilih.emit(i)

func segarkan() -> void:
	for k in _tombol:
		k.segarkan()
	get_child(0).queue_redraw()
