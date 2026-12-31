extends Control
## Toko Olahraga Bintang di Jelajah: berdiri di depan toko, barangnya langsung terpasang di badan sebelum dibeli.
## Kiri: pemainmu, diputar dengan geseran jari. Tengah: jenis barang. Kanan: isi raknya, harga, dan tombolnya.
## Dunianya tidak dijeda, jadi pemainmu tetap bernapas dan orang di jalan tetap lewat. Daftar barang dan aturannya di toko.gd.

const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")
const Obrolan = preload("res://scripts/obrolan.gd")
const Toko = preload("res://scripts/toko.gd")
const Barang = preload("res://scripts/layar/barang.gd")
const Denah = preload("res://scripts/denah.gd")
const Bola = preload("res://scripts/ball.gd")
const KOLOM := 4
## jenis -> [jarak kamera, tinggi kamera, tinggi yang dilihat, badan berputar sekian derajat]
const PANDANG := {"topi": [1.55, 1.62, 1.56, 14.0], "baju": [2.35, 1.25, 1.08, 12.0], "celana": [2.0, 0.95, 0.80, 16.0], "kaus": [1.75, 0.60, 0.42, 26.0], "sepatu": [1.75, 0.72, 0.28, 40.0],
	"sarung": [2.3, 1.20, 1.03, 24.0], "alat": [2.35, 1.10, 0.92, 14.0], "tas": [2.2, 1.35, 1.15, 158.0], "bola": [1.5, 0.75, 0.22, 10.0]}
const KATA := ["Nah, pas itu di badanmu.", "Barang bagus. Awet dipakai di semen.", "Jangan lupa cuci pakai tangan, ya.", "Itu yang paling dicari anak-anak gang.", "Talinya kubonusi."]
const KURANG := ["Koinmu kurang, Nak. Main dulu, baru balik.", "Belum cukup. Barangnya kusimpan, tenang."]

var hud
var game
var jenis := "sepatu"
var pilih := 0
var _tempat := Vector3.ZERO
var _luar := Vector3.BACK
var _rak := []                # tombol isi rak; nomor barangnya di _isi
var _isi := []
var _bentuk := []             # sepatu: satu tombol tiap bentuk di atas raknya
var _bab := []                # tombol jenis barang
var _tombol := []             # [kapsul, perintah]
var _putar := 0.0             # geseran jari, radian
var _seret := false
var _kam := [2.6, 1.3, 1.0]
var _lama := 0.0
var _bola: MeshInstance3D = null
var _sembunyi := []
static var _gelap: GradientTexture2D = null

func skala() -> float:
	return clampf(size.y / 720.0, 0.75, 1.6)

func disorot(i: int) -> bool:
	return (Pad.aktif or Pad.papan) and i < _tombol.size() and _tombol[i][0].has_focus()

func siap(hud_) -> void:
	hud = hud_
	game = hud.game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("mundur", tutup)
	if _gelap == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.46, 0.60, 1.0])
		g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.22), Color(0.02, 0.03, 0.05, 0.0), Color(0.02, 0.03, 0.05, 0.80), Color(0.02, 0.03, 0.05, 0.93)])
		_gelap = GradientTexture2D.new()
		_gelap.gradient = g
		_gelap.width = 256
		_gelap.height = 4
	var t: Array = Denah.tempat("toko")
	_luar = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][t[6]]
	_tempat = Vector3(t[4].x, 0, t[4].y) + _luar * (float(t[5].y) * 0.5 + 0.55)
	game.me.taruh(_tempat, _luar)
	game.me.reset_physics_interpolation()
	var mata := _tempat + _luar * 1.8
	for n in game.semua_warga() + game.ramai.semua_benda():      # yang berdiri di antara kamera dan pemain
		if n.visible and Vector2(n.global_position.x - mata.x, n.global_position.z - mata.z).length() < 1.9:
			n.visible = false
			_sembunyi.append(n)
	_bola = Bola.bentuk()
	game.ramai.akar.add_child(_bola)
	_bola.visible = false
	resized.connect(_susun)
	_buka(jenis)

func _exit_tree() -> void:
	if _bola != null and is_instance_valid(_bola):
		_bola.queue_free()
	for n in _sembunyi:
		if is_instance_valid(n):
			n.visible = true

func tutup() -> void:
	game.karier.tutup_toko()

func id() -> String:
	return "%s/%d" % [jenis, pilih]

func _buka(j: String) -> void:
	jenis = j
	var kini := Toko.pakai(j) - int(j == "sepatu")
	pilih = 0 if j == "alat" else clampi(kini, 0, Toko.BARANG[j].size() - 1)
	_putar = 0.0
	_lama = 0.0
	_coba()
	_susun()

func _pilih(i: int) -> void:
	var sama := i == pilih
	pilih = i
	Suara.main("klik", 0.4, 1.15)
	_coba()
	_susun()
	if not sama and jenis in ["baju", "topi", "tas"] and game.me.action_t <= 0.0 and not Settings.kurangi_gerak:
		game.me.aksi("ganti_baju")

## Yang sedang dilihat langsung dipakai, belum dibeli.
func coba() -> Dictionary:
	if jenis == "bola":
		return {}
	if jenis == "alat":
		return {"alat%d" % pilih: 1}
	return {jenis: pilih + int(jenis == "sepatu")}

func _coba() -> void:
	game.coba_baju(coba())
	_bola.visible = jenis == "bola"
	if _bola.visible:
		_bola.material_override = Bola.bahan(pilih)

func _susun() -> void:
	var fokus := ""
	for b in _rak + _bentuk + _bab + _tombol.map(func(x: Array) -> Button: return x[0]):
		if b.has_focus():
			fokus = String(b.name)
		remove_child(b)
		b.queue_free()
	_rak = []
	_bentuk = []
	_bab = []
	_tombol = []
	var s := skala()
	var x := _x()
	var lb := size.x * 0.965 - x
	var tb := minf(58.0 * s, (size.y - 60.0 * s) / Toko.RAK.size())
	for i in Toko.RAK.size():
		var b := Laci.new()
		b.name = "bab%d" % i
		b.induk = self
		b.ikon = Toko.IKON[Toko.RAK[i]]
		b.kini = Toko.RAK[i] == jenis
		_pasang(b, Vector2(x - 74.0 * s, (size.y - tb * Toko.RAK.size()) * 0.5 + tb * i), Vector2(52.0 * s, tb - 6.0 * s), _buka.bind(Toko.RAK[i]))
		_bab.append(b)
	var ada := Toko.punya(id())
	if not ada:
		_kapsul("Beli", "belanja" if Data.koin >= Toko.harga(id()) else "kunci", UI.ribuan(Toko.harga(id())), "beli", true)
	elif Toko.terpasang(id()):
		_kapsul("Lepas" if jenis == "alat" else "Dipakai", "cek", "", "lepas" if jenis == "alat" else "", true)
	else:
		_kapsul("Pakai", Toko.IKON[jenis], "", "pakai", true)
	if ada and jenis in ["baju", "celana", "kaus"] and pilih > 0:
		_kapsul("Jadikan seragam tim", "teman", "", "tim")
	_kapsul("Selesai", "kembali", "", "tutup")
	var sisi := (lb - 8.0 * s * (KOLOM - 1)) / KOLOM
	var y0 := 112.0 * s
	_isi = Toko.sebentuk(pilih) if jenis == "sepatu" else range(Toko.BARANG[jenis].size())
	if jenis == "sepatu":      # pilih bentuknya dulu, lalu warnanya di rak
		var kecil := (lb - 7.0 * s * 4) / 5.0
		var tb2 := minf(kecil, (size.y - y0 - (84.0 + 60.0 * _tombol.size()) * s - sisi) * 0.5 - 14.0 * s)
		var w := Toko.wakil_bentuk()
		for i in w.size():
			var b := Bentuk.new()
			b.name = "bentuk%d" % i
			b.induk = self
			b.kini = w[i] in _isi
			b.gambar = Barang.new("sepatu/%d" % (pilih if b.kini else w[i]))
			_pasang(b, Vector2(x + (kecil + 7.0 * s) * (i % 5), y0 + (tb2 + 7.0 * s) * (i / 5)), Vector2(kecil, tb2), _pilih.bind(w[i]))
			_bentuk.append(b)
		y0 += (tb2 + 7.0 * s) * 2.0 + 10.0 * s
	var n := _isi.size()
	var tinggi := minf(sisi, (size.y - y0 - (84.0 + 60.0 * _tombol.size()) * s) / ceili(n / float(KOLOM)) - 8.0 * s)
	for i in n:
		var b := Petak.new()
		b.name = "rak%d" % i
		b.induk = self
		b.id = "%s/%d" % [jenis, _isi[i]]
		b.kini = _isi[i] == pilih
		_pasang(b, Vector2(x + (sisi + 8.0 * s) * (i % KOLOM), y0 + (tinggi + 8.0 * s) * (i / KOLOM)), Vector2(sisi, tinggi), _pilih.bind(_isi[i]))
		_rak.append(b)
	var y := size.y - 34.0 * s - 60.0 * s * _tombol.size()
	for i in _tombol.size():
		_tombol[i][0].size = Vector2(lb, 50.0 * s)
		_tombol[i][0].position = Vector2(x, y + 60.0 * s * i)
	if Pad.aktif or Pad.papan:
		var f := get_node_or_null(fokus) if fokus != "" else null
		(f if f != null else _rak[maxi(0, _isi.find(pilih))]).grab_focus()
	queue_redraw()

func _pasang(b: Button, p: Vector2, u: Vector2, perintah: Callable) -> void:
	Obrolan.polos(b)
	b.position = p
	b.size = u
	b.pressed.connect(perintah)
	b.add_to_group("pilihan")
	add_child(b)

func _kapsul(t: String, ikon: String, nilai: String, perintah: String, emas := false) -> void:
	var b := Obrolan.Kapsul.new()
	b.name = "kapsul%d" % _tombol.size()
	b.induk = self
	b.nomor = _tombol.size()
	b.emas = emas
	b.isi = t
	b.ikon = ikon
	b.nilai = nilai
	_pasang(b, Vector2.ZERO, Vector2(100, 50), jalankan.bind(perintah))
	_tombol.append([b, perintah])

func jalankan(p: String) -> void:
	match p:
		"tutup":
			tutup()
			return
		"beli":
			if not Toko.beli(id()):
				hud.sentil("Koinmu kurang %s" % UI.ribuan(Toko.harga(id()) - Data.koin))
				Suara.main("klik", 0.5, 0.6)
				_penjual(KURANG[randi() % KURANG.size()], "geleng")
				return
			Suara.main("koin", 0.9)
			Suara.main("naik", 0.6)
			_penjual(KATA[randi() % KATA.size()], "angguk")
			if game.me.action_t <= 0.0:
				game.me.aksi("bangga" if jenis != "bola" else "angguk")
		"pakai":
			Toko.pasang(id())
			Suara.main("klik", 0.5, 1.2)
		"lepas":
			Toko.copot(id())
			game.coba_baju({})
			_susun()
			return
		"tim":
			Toko.jadi_seragam({jenis: pilih})
			game.tim = Data.tim_laga(Data.tim)
			hud.sentil("Timmu memakai %s di laga berikutnya" % Toko.nama(id()))
			Suara.main("naik", 0.6)
	_coba()
	_susun()

func _penjual(kata: String, gerak: String) -> void:
	for p in game.semua_warga():
		if p.nama == "Ko Hendra" and p.visible:
			p.kata(kata, 3.2)
			p.aksi(gerak)

func geser_jenis(n: int) -> void:
	Suara.main("klik", 0.4, 1.0)
	_buka(Toko.RAK[posmod(Toko.RAK.find(jenis) + n, Toko.RAK.size())])

func _input(e: InputEvent) -> void:
	if not is_inside_tree() or not visible:
		return
	if e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		geser_jenis(-1 if e.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_Q, KEY_E]:
		geser_jenis(-1 if e.physical_keycode == KEY_Q else 1)
	else:
		return
	get_viewport().set_input_as_handled()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_seret = e.pressed
	elif e is InputEventMouseMotion and _seret:
		_putar += e.relative.x * 0.012

func _x() -> float:
	return size.x * 0.665

## Arah badan pemain; jelajah.gd yang memutarnya, dengan langkah kaki seperti biasa.
func hadap() -> Vector3:
	return _luar.rotated(Vector3.UP, deg_to_rad(PANDANG[jenis][3]) + _putar)

func _process(dt: float) -> void:
	_lama += dt
	var tk := Input.get_joy_axis(maxi(Pad.alat_terakhir, 0), JOY_AXIS_RIGHT_X)
	if absf(tk) > 0.25:
		_putar += tk * dt * 3.0
	var v: Array = PANDANG[jenis]
	for i in 3:
		_kam[i] = lerpf(_kam[i], v[i], 1.0 - exp(-dt * (5.0 if not Settings.kurangi_gerak else 60.0)))
	var p: Vector3 = game.me.get_global_transform_interpolated().origin
	var kanan := _luar.cross(Vector3.UP).normalized() * -1.0
	if _bola.visible:
		_bola.global_position = p + _luar * 0.42 + kanan * 0.26 + Vector3(0, Bola.R + 0.012, 0)
		_bola.rotate(Vector3(0.35, 1.0, 0.1).normalized(), dt * 0.9)
	# pemainnya di kiri layar: kamera dan titik pandangnya digeser ke kanan bersama-sama
	var cam: Camera3D = game.cam
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	cam.fov = 40.0
	var geser: Vector3 = kanan * float(_kam[0]) * 0.36398 * (size.x / maxf(size.y, 1.0)) * 0.40
	cam.global_position = p + _luar * float(_kam[0]) + Vector3(0, _kam[1], 0) + geser
	cam.look_at(p + Vector3(0, _kam[2], 0) + geser)

func _tulis(p: Vector2, t: String, sz: float, w: Color, tebal := 700, lebar := -1.0, ke := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(UI.badan(tebal), p, t, ke, lebar, int(sz), w)

func _draw() -> void:
	var s := skala()
	var krim: Color = Obrolan.KRIM
	draw_texture_rect(_gelap, Rect2(Vector2.ZERO, size), false)
	_tulis(Vector2(size.x * 0.045, 62.0 * s), Denah.tempat("toko")[1], 26 * s, krim, 800)
	var x := _x()
	var lb := size.x * 0.965 - x
	var y := 58.0 * s
	var kn := UI.ribuan(Data.koin)
	var lk := UI.badan(800).get_string_size(kn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(21 * s)).x
	_tulis(Vector2(x + lb - lk, y), kn, 21 * s, krim, 800)
	draw_circle(Vector2(x + lb - lk - 18.0 * s, y - 7.0 * s), 10.0 * s, Obrolan.EMAS, true, -1.0, true)
	draw_circle(Vector2(x + lb - lk - 18.0 * s, y - 7.0 * s), 6.5 * s, Color("a86d00"), false, 1.8 * s, true)
	_tulis(Vector2(x, y + 2.0 * s), Toko.NAMA[jenis], 28 * s, Color.WHITE, 800, lb * 0.66)
	var ny := size.y - 34.0 * s - 60.0 * s * _tombol.size() - 20.0 * s
	_tulis(Vector2(x, ny), Toko.nama(id()), 24 * s, Color.WHITE, 800, lb)
	if Toko.diskon() == id():
		_tulis(Vector2(x, ny), "Diskon 30% hari ini", 17 * s, Obrolan.EMAS, 700, lb, HORIZONTAL_ALIGNMENT_RIGHT)

## Satu jenis barang di rel tengah.
class Laci extends Button:
	var induk
	var ikon := ""
	var kini := false
	func _draw() -> void:
		var s: float = induk.skala()
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(Obrolan.KRIM, 0.96) if kini else Color(0.11, 0.13, 0.18, 0.82), true, -1.0, true)
		draw_circle(c, r, Color(1, 1, 1, 0.0 if kini else 0.22), false, 1.4 * s, true)
		if has_focus() and (Pad.aktif or Pad.papan):
			draw_circle(c, r + 4.0 * s, Obrolan.EMAS, false, 2.6 * s, true)
		Ikon.draw(self, ikon, c, r * 1.12, Obrolan.ARANG if kini else Obrolan.KRIM)

## Satu bentuk sepatu di atas rak.
class Bentuk extends Button:
	var induk
	var gambar: Control
	var kini := false
	func _ready() -> void:
		gambar.position = size * 0.06
		gambar.size = size * 0.88
		add_child(gambar)
	func _draw() -> void:
		var s: float = induk.skala()
		var sorot := has_focus() and (Pad.aktif or Pad.papan)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(10 * s))
		sb.anti_aliasing_size = 1.2
		sb.bg_color = Color(Obrolan.KRIM, 0.94) if kini else Color(0.13, 0.16, 0.21, 0.62)
		if sorot:
			sb.border_color = Obrolan.EMAS
			sb.set_border_width_all(maxi(2, int(2.4 * s)))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))

## Satu barang di rak: gambarnya, dan harganya atau tanda sudah punya.
class Petak extends Button:
	var induk
	var id := ""
	var kini := false
	func _ready() -> void:
		var g := Barang.new(id)
		g.position = Vector2(size.x * 0.14, size.y * 0.04)
		g.size = Vector2(size.x * 0.72, size.y * 0.72)
		add_child(g)
	func _draw() -> void:
		var s: float = induk.skala()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(12 * s))
		sb.anti_aliasing_size = 1.2
		sb.bg_color = Color(0.24, 0.29, 0.37, 0.95) if kini else Color(0.13, 0.16, 0.21, 0.86)
		if kini or has_focus() and (Pad.aktif or Pad.papan):
			sb.border_color = Obrolan.EMAS if kini else Obrolan.KRIM
			sb.set_border_width_all(maxi(2, int(2.4 * s)))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var y := size.y - 8.0 * s
		if Toko.terpasang(id):
			Ikon.draw(self, "cek", Vector2(size.x * 0.5, y - 6.0 * s), 18.0 * s, Obrolan.EMAS)
		elif not Toko.punya(id):
			var h := UI.ribuan(Toko.harga(id))
			draw_string(UI.badan(700), Vector2(0, y), h, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(15 * s), Color(Obrolan.KRIM, 1.0 if Data.koin >= Toko.harga(id) else 0.55))
