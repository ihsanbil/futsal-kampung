extends Control
## Layar "Pilih kecamatan": ketik nama kecamatan, unduh petanya, lalu main di sana.

const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")
const Obrolan = preload("res://scripts/obrolan.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Unduh = preload("res://scripts/unduh_daerah.gd")
const Tantangan = preload("res://scripts/tantangan.gd")
const Merantau = preload("res://scripts/merantau.gd")
const Peta = preload("res://scripts/peta.gd")
const EMAS := Obrolan.EMAS
const KRIM := Obrolan.KRIM

## Satu kecamatan di daftar.
class Baris extends Button:
	var kode := ""
	var induk
	func _draw() -> void:
		var s: float = induk.skala()
		var pilih: bool = induk.kode == kode
		var sorot: bool = (Pad.aktif or Pad.papan) and has_focus() or is_hovered() and Settings.pc
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(12 * s))
		sb.bg_color = Color(KRIM, 0.96) if pilih else Color(0.11, 0.13, 0.18, 0.92 if sorot else 0.66)
		if sorot:
			sb.border_color = EMAS
			sb.set_border_width_all(maxi(1, int(2 * s)))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var w := Obrolan.ARANG if pilih else Color.WHITE
		var c := Vector2(32 * s, size.y * 0.5)
		var milik: bool = induk.punya.has(kode)
		var main_di: bool = Daerah.aktif != null and Daerah.aktif.kode == kode
		Ikon.draw(self, "rumah" if main_di else ("cek" if milik else "unduh"), c, 26 * s, Color("c07a00") if pilih and (main_di or milik) else (EMAS if main_di or milik else Color(w, 0.75)))
		draw_string(UI.badan(700), Vector2(62 * s, size.y * 0.5 - 2 * s), Unduh.nama(kode), HORIZONTAL_ALIGNMENT_LEFT, size.x - 190 * s, int(21 * s), w)
		draw_string(UI.badan(500), Vector2(62 * s, size.y * 0.5 + 19 * s), Unduh.di_mana(kode), HORIZONTAL_ALIGNMENT_LEFT, size.x - 78 * s, int(15 * s), Color(w, 0.72))
		var k: String = "Kamu di sini" if main_di else ("" if milik else induk.ukuran(kode))
		if k != "":
			draw_string(UI.badan(600), Vector2(0, size.y * 0.5 - 2 * s), k, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16 * s, int(15 * s), Color(w, 0.8))

var hud
var kode := ""                  # yang sedang dilihat
var punya := []
var unduh: Node
var _cari: LineEdit
var _gulir: ScrollContainer
var _daftar: VBoxContainer
var _tombol: Button             # tombol besar di kanan
var _tutup: Button
var _lihat: Control             # peta kecil
var _lukis: Peta.Lukisan
var _peta = null                # Daerah yang sedang dilihat
var _dicek := ""                # sudah dicoba diperbarui
var _segar_dari := ""
var _tunggu := -1.0             # jeda sesudah mengetik
var _teks := ""
var _kosong := false
static var _gelap: GradientTexture2D = null

func skala() -> float:
	return clampf(size.y / 720.0, 0.75, 1.6)

func disorot(_i: int) -> bool:
	return (Pad.aktif or Pad.papan) and _tombol.has_focus()

func ukuran(k: String) -> String:
	var p := Unduh.paket(k)
	if p.is_empty():
		return "Belum ada" if Unduh.daftar_siap() else ""
	var kb := int(p[0]) / 1024.0
	return ("%d KB" % roundi(kb)) if kb < 1000.0 else ("%.1f MB" % (kb / 1024.0)).replace(".", ",")

func siap(hud_) -> void:
	hud = hud_
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _gelap == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.93), Color(0.02, 0.03, 0.05, 0.86)])
		_gelap = GradientTexture2D.new()
		_gelap.gradient = g
		_gelap.width = 64
		_gelap.height = 4
	unduh = Unduh.new()
	add_child(unduh)
	unduh.berubah.connect(_segar)
	_cari = LineEdit.new()
	_cari.placeholder_text = "Ketik nama kecamatan"
	_cari.max_length = 40
	UI.isian(_cari, 24)
	_cari.text_changed.connect(func(_t: String) -> void: _tunggu = 0.12)
	_cari.text_submitted.connect(func(_t: String) -> void:
		_cari.unedit()
		_isi_daftar())
	add_child(_cari)
	_gulir = ScrollContainer.new()
	_gulir.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_gulir.follow_focus = true
	add_child(_gulir)
	_daftar = VBoxContainer.new()
	_daftar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gulir.add_child(_daftar)
	_lihat = Control.new()
	_lihat.clip_contents = true
	_lihat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lihat)
	_lukis = Peta.Lukisan.new()
	_lukis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lihat.add_child(_lukis)
	var b := Obrolan.Kapsul.new()
	b.induk = self
	b.emas = true
	Obrolan.polos(b)
	b.add_to_group("pilihan")
	b.pressed.connect(_jalankan)
	add_child(b)
	_tombol = b
	var kaca := Control.new()
	kaca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kaca.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kaca.draw.connect(func() -> void: Ikon.draw(kaca, "cari", Vector2(kaca.size.x - kaca.size.y * 0.5, kaca.size.y * 0.5), kaca.size.y * 0.46, Color(KRIM, 0.7)))
	_cari.add_child(kaca)
	_tutup = Button.new()
	Obrolan.polos(_tutup)
	_tutup.draw.connect(func() -> void:
		var c := _tutup.size * 0.5
		_tutup.draw_circle(c, c.x * 0.84, Color(1, 1, 1, 0.26 if _tutup.is_pressed() or _tutup.is_hovered() and Settings.pc else 0.14), true, -1.0, true)
		Ikon.draw(_tutup, "silang", c, c.x * 0.92, Color.WHITE))
	_tutup.pressed.connect(func() -> void: hud.game.toggle_pause())
	add_child(_tutup)
	resized.connect(_tata)
	kode = Daerah.aktif.kode if Daerah.aktif != null else Daerah.BAWAAN
	_isi_daftar()
	_tata()
	pilih(kode)
	unduh.segarkan()

func _tata() -> void:
	var s := skala()
	var x := size.x * 0.055
	var l := size.x * 0.46
	_cari.position = Vector2(x, 96 * s)
	_cari.size = Vector2(l, 56 * s)
	_gulir.position = Vector2(x, 166 * s)
	var kb := DisplayServer.virtual_keyboard_get_height() * size.y / maxf(1.0, get_window().size.y) if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0.0
	_gulir.size = Vector2(l, size.y - 166 * s - maxf(24 * s, kb))
	_daftar.add_theme_constant_override("separation", int(8 * s))
	for b in _daftar.get_children():
		b.custom_minimum_size = Vector2(0, 62 * s)
	var xk := x + l + 40 * s
	var lk := minf(size.x * 0.945, hud.pause_rect().position.x - 14 * s) - xk
	_lihat.position = Vector2(xk, 96 * s)
	_lihat.size = Vector2(lk, size.y - 96 * s - 218 * s)
	_tombol.size = Vector2(lk, 56 * s)
	_tombol.position = Vector2(xk, size.y - 82 * s)
	var pr: Rect2 = hud.pause_rect()
	_tutup.position = pr.position
	_tutup.size = pr.size
	_atur_lukisan()

func _atur_lukisan() -> void:
	_lukis.visible = _peta != null
	if _peta == null:
		return
	_lukis.dari = _peta
	# seluas mungkin: kecamatannya memenuhi bingkai, utara di atas seperti peta di HP
	var s: PackedVector2Array = _peta.batas
	var r := Rect2(s[0].rotated(_peta.miring), Vector2.ZERO)
	for p in s:
		r = r.expand(p.rotated(_peta.miring))
	var sk := maxf(_lihat.size.x / r.size.x, _lihat.size.y / r.size.y)
	var L := _lihat.size.length() / sk
	_lukis.sk = sk
	_lukis.di = Rect2((_peta.kotak as Rect2).get_center() - Vector2(L, L) * 0.5, Vector2(L, L))
	_lukis.size = Vector2(L, L) * sk
	_lukis.pivot_offset = _lukis.size * 0.5
	_lukis.rotation = _peta.miring
	_lukis.position = (_lihat.size - _lukis.size) * 0.5
	_lukis.queue_redraw()

func _isi_daftar() -> void:
	_tunggu = -1.0
	_teks = _cari.text.strip_edges()
	punya = Unduh.punya()
	for b in _daftar.get_children():
		_daftar.remove_child(b)
		b.queue_free()
	var isi := punya if _teks.length() < 2 else Unduh.cari(_teks)
	_kosong = isi.is_empty()
	for k in isi:
		var b := Baris.new()
		b.induk = self
		b.kode = k
		b.custom_minimum_size = Vector2(0, 62 * skala())
		Obrolan.polos(b)
		b.add_to_group("pilihan")
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(pilih.bind(k))
		_daftar.add_child(b)
	_gulir.scroll_vertical = 0
	if not isi.is_empty() and not kode in isi:
		pilih(isi[0])
	queue_redraw()

func pilih(k: String) -> void:
	if k != kode and unduh.sedang == "":
		unduh.galat = ""
	kode = k
	if unduh.sedang == "" and _dicek != k and Unduh.usang(k):      # peta yang sudah diperbaiki di situs diambil sendiri
		_dicek = k
		unduh.unduh(k)
	_peta = (Daerah.aktif if Daerah.aktif != null and Daerah.aktif.kode == k else Daerah.buka(k)) if Daerah.ada(k) else null
	_atur_lukisan()
	_segar()

func _segar() -> void:
	if not is_inside_tree() or _tombol == null:
		return
	punya = Unduh.punya()
	if (_peta == null or _dicek == kode and _peta != Daerah.aktif) and Daerah.ada(kode) and unduh.sedang == "" and _segar_dari != Unduh.sidik(kode):      # baru selesai diunduh
		_segar_dari = Unduh.sidik(kode)
		pilih(kode)
		return
	var main_di: bool = Daerah.aktif != null and Daerah.aktif.kode == kode
	_tombol.nilai = ""
	_tombol.disabled = false
	if unduh.sedang != "":
		_tombol.isi = "Batal mengunduh"
		_tombol.ikon = "silang"
	elif main_di:
		_tombol.isi = "Lanjut main di sini"
		_tombol.ikon = "main"
	elif _peta != null:
		var m := Merantau.moda(Daerah.aktif.kode, kode) if Daerah.aktif != null else "bus"
		_tombol.isi = Merantau.TEKS[m] + " ke sini"
		_tombol.ikon = m
	elif not Unduh.daftar_siap():
		_tombol.isi = "Cek lagi"
		_tombol.ikon = "ulang"
	elif Unduh.paket(kode).is_empty():
		_tombol.isi = "Petanya belum ada"
		_tombol.ikon = "kunci"
		_tombol.disabled = true
	else:
		_tombol.isi = "Unduh peta"
		_tombol.ikon = "unduh"
		_tombol.nilai = ukuran(kode)
	_tombol.queue_redraw()
	for b in _daftar.get_children():
		b.queue_redraw()
	queue_redraw()

func _jalankan() -> void:
	if unduh.sedang != "":
		unduh.batal()
	elif Daerah.aktif != null and Daerah.aktif.kode == kode:
		hud.game.toggle_pause()
	elif _peta != null:
		hud.game.ganti_daerah(kode)
	elif not Unduh.daftar_siap():
		unduh.segarkan()
	else:
		unduh.unduh(kode)

func _process(dt: float) -> void:
	if _tunggu >= 0.0:
		_tunggu -= dt / maxf(0.02, Engine.time_scale)
		if _tunggu < 0.0:
			_isi_daftar()
	if unduh.sedang != "":
		queue_redraw()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and _cari.is_editing():
		_tata()

func _tulis(p: Vector2, t: String, sz: float, w: Color, tebal := 700, lebar := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(UI.badan(tebal), p, t, al, lebar, int(sz), w)

func _draw() -> void:
	var s := skala()
	draw_texture_rect(_gelap, Rect2(Vector2.ZERO, size), false)
	_tulis(Vector2(size.x * 0.055, 70 * s), "Pilih kecamatan", 38 * s, KRIM, 800)
	if _kosong:
		_tulis(_gulir.position + Vector2(4, 40) * s, "Tidak ada kecamatan bernama itu.", 20 * s, KRIM, 600)
		_tulis(_gulir.position + Vector2(4, 68) * s, "Coba ejaan lain, atau tambah nama kabupatennya.", 17 * s, Color(KRIM, 0.75), 500)
	var x := _lihat.position.x
	var l := _lihat.size.x
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.13, 0.18, 0.8)
	sb.set_corner_radius_all(int(14 * s))
	draw_style_box(sb, Rect2(_lihat.position, _lihat.size).grow(6 * s))
	var y := _lihat.position.y + _lihat.size.y
	if _peta == null:
		var c := _lihat.position + _lihat.size * 0.5
		Ikon.draw(self, "peta", c - Vector2(0, 16 * s), 84 * s, Color(KRIM, 0.28))
		var t := "Unduh dulu untuk melihat petanya" if not Unduh.paket(kode).is_empty() else ("Peta kecamatan ini belum dibuat" if Unduh.daftar_siap() else "Perlu internet untuk mengunduh")
		_tulis(Vector2(x, c.y + 60 * s), t, 17 * s, Color(KRIM, 0.7), 600, l, HORIZONTAL_ALIGNMENT_CENTER)
	_tulis(Vector2(x, y + 44 * s), Unduh.nama(kode), 30 * s, KRIM, 800, l)
	_tulis(Vector2(x, y + 70 * s), Unduh.di_mana(kode), 17 * s, Color(KRIM, 0.78), 500, l)
	if unduh.galat != "" and unduh.sedang == "":
		_tulis(Vector2(x, y + 104 * s), unduh.galat, 17 * s, Color("ff9a7a"), 600, l)
		return
	if unduh.sedang != "":
		var r := Rect2(x, y + 94 * s, l, 10 * s)
		var a := StyleBoxFlat.new()
		a.bg_color = Color(KRIM, 0.22)
		a.set_corner_radius_all(int(5 * s))
		draw_style_box(a, r)
		a = a.duplicate()
		a.bg_color = EMAS
		draw_style_box(a, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * unduh.maju), r.size.y)))
		return
	var rumah := int(_peta.jumlah_rumah()) if _peta != null else int((Unduh.paket(kode) + [0, 0, 0])[2])
	if rumah == 0:
		return
	var isi := [["rumah", UI.ribuan(rumah) + " rumah"]]
	if _peta != null:
		isi.append(["bendera", "%d desa" % _peta.desa.size()])
		isi.append(["buku", "%d sekolah" % _peta.tempat.filter(func(t: Array) -> bool: return t[0] == "sekolah").size()])
	if Tantangan.juara(kode):
		isi.append(["piala", "Juara"])
	elif Tantangan.maju(kode) > 0:
		isi.append(["piala", "Tahap %d" % (Tantangan.maju(kode) + 1)])
	var xi := x
	for it in isi:
		Ikon.draw(self, it[0], Vector2(xi + 11 * s, y + 100 * s), 21 * s, EMAS)
		_tulis(Vector2(xi + 28 * s, y + 106 * s), it[1], 17 * s, KRIM, 600)
		xi += 28 * s + UI.badan(600).get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s)).x + 22 * s
