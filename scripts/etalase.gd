extends Control
## Etalase kendaraan di Bengkel Jaya dan dealer Jalan Raya: kendaraannya berdiri di depan tokonya dan berputar pelan,
## digeser jari untuk melihat sisi lain. Di kanan: harga, kemampuan, warna, dan pilihannya. Dunianya dijeda selama terbuka.

const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")
const Obrolan = preload("res://scripts/obrolan.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Denah = preload("res://scripts/denah.gd")
const UKURAN := [["power", "Cepat", "ngebut", 6.0, 18.5], ["terobos", "Tarikan", "tarikan", 2.0, 6.5], ["ganti", "Lincah", "belok", 7.0, 10.5]]
const MERAH := Color("ff8a7a")

var _yakin := false             # "Jual" sudah ditekan sekali
var hud
var game
var toko := ""
var pilih := 0
var cat := 0
var _isi := []                # id kendaraan di toko ini
var _tempat := Vector3.ZERO
var _luar := Vector3.BACK     # arah dari toko ke jalan
var _b = null                 # kendaraan yang dipajang
var _putar := 0.7
var _seret := false
var _laju := 0.0              # sisa putaran dari geseran jari
var _tombol := []             # [kapsul, perintah]
var _sembunyi := []           # yang sementara tidak digambar supaya kendaraannya terlihat
var _batang := [0.0, 0.0, 0.0]
var _muncul := 0.0
var _kotak_cat := []
var _panah := [Rect2(), Rect2()]
static var _gelap: GradientTexture2D = null

func skala() -> float:
	return clampf(size.y / 720.0, 0.75, 1.6)

func disorot(i: int) -> bool:
	return (Pad.aktif or Pad.papan) and i < _tombol.size() and _tombol[i][0].has_focus()

static func tempat(toko_: String) -> Array:
	var t: Array = Denah.tempat(toko_)
	var luar: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][t[6]]
	return [Vector3(t[3].x, 0, t[3].y) + luar * 1.2, luar]

func siap(hud_, toko_: String) -> void:
	hud = hud_
	game = hud.game
	toko = toko_
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("mundur", tutup)
	if _gelap == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.44, 0.665, 1.0])
		g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.30), Color(0.02, 0.03, 0.05, 0.0), Color(0.02, 0.03, 0.05, 0.78), Color(0.02, 0.03, 0.05, 0.92)])
		_gelap = GradientTexture2D.new()
		_gelap.gradient = g
		_gelap.width = 256
		_gelap.height = 4
	_isi = Hidup.KENDARAAN.keys().filter(func(id: String) -> bool: return Hidup.KENDARAAN[id]["toko"] == toko)
	for i in _isi.size():      # dibuka di yang pertama belum dipunyai dan sudah boleh dibeli
		if Hidup.punya(_isi[i]) < 0 and Hidup.halangan(_isi[i]) == "":
			pilih = i
	var t := tempat(toko)
	_tempat = t[0]
	_luar = t[1]
	var mata := _tempat + _luar * 2.4
	for n in [game.me] + game.semua_warga() + game.ramai.semua_benda():
		if n.visible and n.global_position.distance_to(mata) < 7.5:
			n.visible = false
			_sembunyi.append(n)
	resized.connect(_susun)
	_ganti(pilih)

func _exit_tree() -> void:
	if _b != null and is_instance_valid(_b) and not _b.has_meta("milik"):
		_b.queue_free()
	for n in _sembunyi:
		if is_instance_valid(n):
			n.visible = true

func tutup() -> void:
	game.karier.tutup_toko()

func id() -> String:
	return _isi[pilih]

func _ganti(i: int, cat_ := -1) -> void:
	pilih = posmod(i, _isi.size())
	var milik := Hidup.punya(id())
	cat = cat_ if cat_ >= 0 else (int(Hidup.garasi()[milik][1]) if milik >= 0 else 0)
	if _b != null:
		_b.queue_free()
	_b = Hidup.buat(id(), cat)
	_b.process_mode = Node.PROCESS_MODE_ALWAYS
	_b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.ramai.akar.add_child(_b)
	_yakin = false
	_muncul = 0.0 if not Settings.kurangi_gerak else 1.0
	_letakkan()
	_susun()

func _letakkan() -> void:
	_b.transform = Transform3D(Basis(Vector3.UP, atan2(-_luar.z, _luar.x) + _putar), _tempat)

## Tombol di kanan mengikuti keadaan: belum punya, sudah punya, atau warnanya lain.
func _susun() -> void:
	var fokus := -1
	for i in _tombol.size():
		if _tombol[i][0].has_focus():
			fokus = i
		_tombol[i][0].queue_free()
	_tombol = []
	var k: Dictionary = Hidup.KENDARAAN[id()]
	var milik := Hidup.punya(id())
	if milik >= 0:
		if int(Hidup.garasi()[milik][1]) != cat:
			_kapsul("Cat ulang", "ganti", UI.ribuan(Hidup.ONGKOS_CAT), "cat", true)
		else:
			_kapsul("Pakai", k["ikon"], "", "pakai", true)
		_kapsul("Tekan lagi untuk menjual" if _yakin else "Jual", "belanja", UI.ribuan(Hidup.jual(id())), "jual")
	else:
		var h := Hidup.halangan(id())
		_kapsul("Beli", "belanja" if h == "" else "kunci", UI.ribuan(int(k["harga"])), "beli", true)
		_kapsul("Coba dulu", k["ikon"], "1 menit", "coba")
	_kapsul("Kembali", "kembali", "", "tutup")
	var s := skala()
	var x := _x()
	var lb := size.x * 0.955 - x
	var y := size.y - 40.0 * s - 62.0 * s * _tombol.size()
	for i in _tombol.size():
		_tombol[i][0].size = Vector2(lb, 52.0 * s)
		_tombol[i][0].position = Vector2(x, y + 62.0 * s * i)
	if fokus >= 0:
		_tombol[mini(fokus, _tombol.size() - 1)][0].grab_focus()

func _kapsul(t: String, ikon: String, nilai: String, perintah: String, emas := false) -> void:
	var b := Obrolan.Kapsul.new()
	b.induk = self
	b.nomor = _tombol.size()
	b.emas = emas
	b.isi = t
	b.ikon = ikon
	b.nilai = nilai
	Obrolan.polos(b)
	b.pressed.connect(jalankan.bind(perintah))
	b.add_to_group("pilihan")
	add_child(b)
	_tombol.append([b, perintah])

func jalankan(p: String) -> void:
	var nm: String = Hidup.KENDARAAN[id()]["nama"]
	match p:
		"tutup":
			tutup()
		"coba":
			game.karier.mulai_coba(id(), cat, toko)
		"beli":
			var h := Hidup.halangan(id())
			if h != "":
				hud.sentil(h)
				Suara.main("klik", 0.5, 0.6)
				return
			Hidup.beli(id(), cat)
			Suara.main("koin", 0.9)
			Suara.main("naik", 0.7)
			game.karier.terima(id(), _tempat, _luar)
		"pakai":
			Hidup.pilih(id())
			Data.simpan()
			game.karier.terima(id(), _tempat, _luar)
		"cat":
			if Data.koin < Hidup.ONGKOS_CAT:
				hud.sentil("Koinmu kurang")
				return
			Hidup.ganti_cat(id(), cat)
			game.ramai.segarkan_milik(id())
			Suara.main("koin", 0.7, 1.2)
			hud.sentil("%s dicat ulang" % nm)
			_susun()
		"jual":
			if not _yakin:      # tertekan sekali saja belum menjual
				_yakin = true
				Suara.main("klik", 0.5, 0.8)
				_susun()
				return
			_yakin = false
			var n := Hidup.jual_lagi(id())
			game.ramai.lepas_milik(id())
			Suara.main("koin", 0.9)
			hud.sentil("%s laku %s koin" % [nm, UI.ribuan(n)])
			_susun()

func pajang(id_: String, cat_: int) -> void:
	_ganti(maxi(0, _isi.find(id_)), cat_)
	_muncul = 1.0

func geser(n: int) -> void:
	Suara.main("klik", 0.4, 1.1)
	_ganti(pilih + n)

func _warna_ke(n: int) -> void:
	var b: int = (Hidup.KENDARAAN[id()]["cat"] as Array).size()
	if b > 1:
		Suara.main("klik", 0.35, 1.3)
		_ganti(pilih, posmod(cat + n, b))
		_muncul = 1.0

func _input(e: InputEvent) -> void:
	if not is_inside_tree() or not visible:
		return
	if e.is_action_pressed("ui_left"):
		geser(-1)
	elif e.is_action_pressed("ui_right"):
		geser(1)
	elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER] or e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_C:
		_warna_ke(-1 if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
	else:
		return
	get_viewport().set_input_as_handled()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_seret = e.pressed
		if not e.pressed:
			return
		for i in _kotak_cat.size():
			if (_kotak_cat[i] as Rect2).has_point(e.position):
				_seret = false
				if i != cat:
					_warna_ke(i - cat)
				return
		for i in 2:
			if (_panah[i] as Rect2).has_point(e.position):
				_seret = false
				geser(-1 if i == 0 else 1)
				return
	elif e is InputEventMouseMotion and _seret:
		_putar += e.relative.x * 0.011
		_laju = clampf(e.velocity.x * 0.011, -7.0, 7.0)

func _x() -> float:
	return size.x * 0.665

func _process(dt: float) -> void:
	if _b == null:
		return
	_muncul = minf(1.0, _muncul + dt * 3.2)
	_laju = lerpf(_laju, 0.0 if Settings.kurangi_gerak else 0.28, 1.0 - exp(-dt * 2.4)) if not _seret else _laju
	if not _seret:
		_putar += _laju * dt
	_letakkan()
	# dari seberang, agak rendah; kendaraannya di kiri supaya kanan layar kosong untuk keterangannya
	var kanan := _luar.cross(Vector3.UP).normalized() * -1.0
	var besar := 1.0 if Hidup.roda_dua(id()) else 1.12
	var u := 1.0 - pow(1.0 - _muncul, 3.0)
	var cam: Camera3D = game.cam
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	cam.fov = lerpf(38.0, 35.0, u)
	cam.global_position = _tempat + _luar * 4.6 * besar + Vector3(0, 1.45, 0) + kanan * 0.75
	cam.look_at(_tempat + Vector3(0, 0.62, 0) + kanan * 0.75)
	var sf: Dictionary = _b.sifat()
	for i in 3:
		_batang[i] = lerpf(_batang[i], clampf((float(sf[UKURAN[i][2]]) - UKURAN[i][3]) / (UKURAN[i][4] - UKURAN[i][3]), 0.06, 1.0), 1.0 - exp(-dt * 9.0))
	queue_redraw()

func _tulis(p: Vector2, t: String, sz: float, w: Color, tebal := 700, lebar := -1.0, ke := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(UI.badan(tebal), p, t, ke, lebar, int(sz), w)

func _draw() -> void:
	var s := skala()
	var emas: Color = Obrolan.EMAS
	var krim: Color = Obrolan.KRIM
	draw_texture_rect(_gelap, Rect2(Vector2.ZERO, size), false)
	var k: Dictionary = Hidup.KENDARAAN[id()]
	var milik := Hidup.punya(id()) >= 0
	_tulis(Vector2(size.x * 0.045, 62.0 * s), Denah.tempat(toko)[1], 26 * s, krim, 800)
	var x := _x()
	var lb := size.x * 0.955 - x
	# koin dan Nama milikmu
	var y := 58.0 * s
	Ikon.draw(self, "bintang", Vector2(x + 12.0 * s, y - 7.0 * s), 24.0 * s, emas)
	_tulis(Vector2(x + 32.0 * s, y), "Nama %d" % Hidup.nama(), 19 * s, krim, 700)
	var kn := UI.ribuan(Data.koin)
	var lk := UI.badan(800).get_string_size(kn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(21 * s)).x
	_tulis(Vector2(x + lb - lk, y), kn, 21 * s, krim, 800)
	draw_circle(Vector2(x + lb - lk - 18.0 * s, y - 7.0 * s), 10.0 * s, emas, true, -1.0, true)
	draw_circle(Vector2(x + lb - lk - 18.0 * s, y - 7.0 * s), 6.5 * s, Color("a86d00"), false, 1.8 * s, true)
	y += 70.0 * s
	_tulis(Vector2(x, y), k["nama"], 34 * s, Color.WHITE, 800, lb)
	y += 30.0 * s
	var h := "Milikmu" if milik else Hidup.halangan(id())
	if h != "":
		_tulis(Vector2(x, y), h, 18 * s, emas if milik else MERAH, 700, lb)
	y += 34.0 * s
	for i in 3:
		Ikon.draw(self, UKURAN[i][0], Vector2(x + 13.0 * s, y), 24.0 * s, Color(krim, 0.9))
		_tulis(Vector2(x + 36.0 * s, y + 6.0 * s), UKURAN[i][1], 17 * s, Color(krim, 0.9), 600)
		var r := Rect2(x + 118.0 * s, y - 4.5 * s, lb - 118.0 * s, 9.0 * s)
		draw_rect(r, Color(1, 1, 1, 0.16))
		draw_rect(Rect2(r.position, Vector2(r.size.x * _batang[i], r.size.y)), emas)
		y += 32.0 * s
	_kotak_cat = []
	var banyak: int = (k["cat"] as Array).size()
	if banyak > 1:
		y += 18.0 * s
		for i in banyak:
			var c := Vector2(x + 20.0 * s + 46.0 * s * i, y)
			draw_circle(c, 15.0 * s, Hidup.warna(id(), i), true, -1.0, true)
			draw_circle(c, 15.0 * s, Color(1, 1, 1, 0.35), false, 1.4 * s, true)
			if i == cat:
				draw_circle(c, 20.0 * s, krim, false, 2.6 * s, true)
			_kotak_cat.append(Rect2(c - Vector2(23, 26) * s, Vector2(46, 52) * s))
	# pindah kendaraan: panah di kiri dan kanan, titik di bawahnya
	var tengah := size.x * 0.335
	for i in 2:
		var c := Vector2(size.x * 0.06 if i == 0 else size.x * 0.61, size.y * 0.52)
		_panah[i] = Rect2(c - Vector2(34, 44) * s, Vector2(68, 88) * s)
		if _isi.size() > 1:
			draw_circle(c, 25.0 * s, Color(0.05, 0.07, 0.10, 0.62), true, -1.0, true)
			var d := -1.0 if i == 0 else 1.0
			draw_polyline(PackedVector2Array([c + Vector2(-5.0 * d, -10) * s, c + Vector2(6.0 * d, 0) * s, c + Vector2(-5.0 * d, 10) * s]), krim, 3.4 * s, true)
	for i in _isi.size():
		var c := Vector2(tengah + (i - (_isi.size() - 1) * 0.5) * 26.0 * s, size.y - 46.0 * s)
		draw_circle(c, (7.0 if i == pilih else 4.5) * s, emas if i == pilih else Color(krim, 0.55), true, -1.0, true)
