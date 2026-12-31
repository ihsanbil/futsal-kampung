extends Control
## Layar jeda Jelajah Kampung: pilihannya kapsul berikon di kiri, jalan cerita enam bab di kanan, dunianya tetap terlihat.

const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Obrolan = preload("res://scripts/obrolan.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
const Hidup = preload("res://scripts/hidup.gd")
const PEKA := [["pelan", 0.6], ["sedang", 1.0], ["cepat", 1.6]]

var hud
var _tombol := []             # [kapsul, isi: Callable -> [tulisan, ikon, nilai]]
var _umur := 0.0
static var _gelap: GradientTexture2D = null

func skala() -> float:
	return clampf(size.y / 720.0, 0.75, 1.6)

func disorot(i: int) -> bool:
	return (Pad.aktif or Pad.papan) and _tombol[i][0].has_focus()

func siap(hud_) -> void:
	hud = hud_
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _gelap == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.90), Color(0.02, 0.03, 0.05, 0.62), Color(0.02, 0.03, 0.05, 0.84)])
		_gelap = GradientTexture2D.new()
		_gelap.gradient = g
		_gelap.width = 128
		_gelap.height = 4
	var game = hud.game
	_isi(func() -> Array: return ["Lanjut main", "main", ""], func() -> void: game.toggle_pause(), true)
	_isi(func() -> Array: return ["Peta", "peta", ""], func() -> void: game.buka_peta())
	if Daerah.aktif != null and game.misi == null:
		_isi(func() -> Array: return ["Kecamatan", "cari", Daerah.aktif.nama], func() -> void: game.buka_kecamatan())
	if game.misi != null:
		_isi(func() -> Array: return ["Tinggalkan misi", "bendera", ""], func() -> void:
			game.toggle_pause()
			game.misi.batal())
	if Online.sudah_masuk():
		_isi(func() -> Array: return ["Kampung online", "teman", ("%d pemain" % game.online.banyak() if game.online.tersambung else "menyambung") if Settings.kampung_online else "mati"], func() -> void:
			game.online.set_nyala(not Settings.kampung_online))
	_isi(func() -> Array: return ["Kecepatan kamera", "kamera", _peka()[0]], func() -> void:
		Settings.peka = PEKA[(PEKA.find(_peka()) + 1) % PEKA.size()][1]
		Settings.save_settings())
	_isi(func() -> Array: return ["Darah", "mata" if Settings.darah else "mata_tutup", "nyala" if Settings.darah else "mati"], func() -> void:
		Settings.darah = not Settings.darah
		Settings.save_settings()
		game.set_darah(game.darah_muka))
	if not hud.pakai_pad():
		_isi(func() -> Array: return ["Letak tombol", "atur", ""], hud.menata_tombol)
	_isi(func() -> Array: return ["Ke menu utama", "rumah", ""], func() -> void: game.pulang())
	resized.connect(_tata)
	_tata()
	if Settings.kurangi_gerak:
		return
	modulate.a = 0.0
	create_tween().set_ignore_time_scale(true).tween_property(self, "modulate:a", 1.0, 0.14)
	for i in _tombol.size():
		var b: Button = _tombol[i][0]
		var x := b.position.x
		var tw := b.create_tween().set_ignore_time_scale(true)
		tw.tween_property(b, "position:x", x, 0.26).from(x - 60.0 * skala()).set_delay(0.03 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _isi(isi: Callable, cb: Callable, emas := false) -> void:
	var b := Obrolan.Kapsul.new()
	b.induk = self
	b.nomor = _tombol.size()
	b.emas = emas
	Obrolan.polos(b)
	b.pressed.connect(func() -> void:
		cb.call()
		if is_inside_tree():
			_segar())
	b.add_to_group("pilihan")
	add_child(b)
	_tombol.append([b, isi])

func _segar() -> void:
	for t in _tombol:
		var v: Array = t[1].call()
		t[0].isi = v[0]
		t[0].ikon = v[1]
		t[0].nilai = v[2]
		t[0].queue_redraw()

func _tata() -> void:
	_segar()
	var s := skala()
	var jarak := minf(66.0 * s, (size.y - 150.0 * s) / _tombol.size())
	var y := size.y * 0.5 + 26.0 * s - jarak * _tombol.size() * 0.5
	for i in _tombol.size():
		_tombol[i][0].size = Vector2(minf(390.0 * s, size.x * 0.40), minf(52.0 * s, jarak - 8.0 * s))
		_tombol[i][0].position = Vector2(size.x * 0.055, y + jarak * i)

func _peka() -> Array:
	for p in PEKA:
		if absf(p[1] - Settings.peka) < 0.05:
			return p
	return PEKA[1]

func _process(dt: float) -> void:
	_umur += dt / maxf(0.02, Engine.time_scale)
	_segar()
	queue_redraw()

func _tulis(p: Vector2, t: String, sz: float, w: Color, tebal := 700, lebar := -1.0) -> void:
	draw_string(UI.badan(tebal), p, t, HORIZONTAL_ALIGNMENT_LEFT, lebar, int(sz), w)

func _draw() -> void:
	var s := skala()
	var emas: Color = Obrolan.EMAS
	var krim: Color = Obrolan.KRIM
	draw_texture_rect(_gelap, Rect2(Vector2.ZERO, size), false)
	_tulis(Vector2(size.x * 0.055, 72.0 * s), "Jeda", 38 * s, krim, 800)
	var xn := size.x * 0.055 + UI.badan(800).get_string_size("Jeda", HORIZONTAL_ALIGNMENT_LEFT, -1, int(38 * s)).x + 34.0 * s
	Ikon.draw(self, "bintang", Vector2(xn, 62.0 * s), 24.0 * s, emas)
	_tulis(Vector2(xn + 18.0 * s, 70.0 * s), "Nama %d, %s" % [Hidup.nama(), Hidup.sebutan().to_lower()], 19 * s, krim, 700)
	var x := size.x * 0.55
	var lb := size.x * 0.945 - x
	var kini := Perjalanan.bab()
	_tulis(Vector2(x, 72.0 * s), Perjalanan.tujuan(), 21 * s, emas, 700, lb)
	# enam bab sebagai jalan dari atas ke bawah: yang lewat menyala, yang sekarang berdenyut
	var n: int = Perjalanan.BAB.size()
	var y := 128.0 * s
	var jarak := (size.y - y - 40.0 * s) / n
	var xt := x + 16.0 * s
	for i in n:
		var c := Vector2(xt, y + jarak * i)
		var lewat: bool = i < kini
		var w := krim if i == kini else (Color(krim, 0.80) if lewat else Color(krim, 0.60))
		if i < n - 1:
			draw_line(c + Vector2(0, 20.0 * s), c + Vector2(0, jarak - 20.0 * s), Color(emas, 0.75) if lewat else Color(krim, 0.20), 2.0 * s, true)
		if i == kini:
			var u := 0.5 + 0.5 * sin(_umur * 3.2)
			_ketupat(c, (15.0 + 3.0 * u) * s, Color(emas, 0.30))
			_ketupat(c, 11.0 * s, emas)
		else:
			Ikon.draw(self, "cek" if lewat else "kunci", c, 24.0 * s, emas if lewat else Color(krim, 0.60))
		var x2 := x + 48.0 * s
		var baris := "Tamat" if lewat else ("Lawan %d dari 5, ujian %d dari 4" % [mini(Perjalanan.laga() + 1, 5), Perjalanan.ujian().size()] if i == kini else "Terkunci")
		_tulis(Vector2(x2, c.y + 3.0 * s), "Bab %d: %s" % [i + 1, Perjalanan.BAB[i]["nama"]], 23 * s, w, 800 if i == kini else 700, lb - 48.0 * s)
		_tulis(Vector2(x2, c.y + 27.0 * s), baris, 17 * s, Color(emas, 0.9) if i == kini else Color(w, w.a * 0.85), 600)
		var bj: String = Perjalanan.BAJU[i + 1]
		var lt := UI.badan(600).get_string_size(bj, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s)).x
		var xb := x + lb - lt
		Ikon.draw(self, "baju", Vector2(xb - 18.0 * s, c.y + 21.0 * s), 20.0 * s, w)
		_tulis(Vector2(xb, c.y + 27.0 * s), bj, 17 * s, w, 600)

func _ketupat(c: Vector2, r: float, w: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), w)
