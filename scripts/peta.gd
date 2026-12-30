extends Control
## Radar di pojok layar dan peta besar Jelajah Kampung. Dua-duanya memakai satu gambar yang dilukis sekali dari denah.gd,
## jadi radar tidak menggambar ulang jalan dan rumah tiap saat: hanya memutar gambarnya.

const Denah = preload("res://scripts/denah.gd")
const Ikon = preload("res://scripts/icons.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
const TANAH := Color("3b453d")
const RUMAH := Color("566159")
const JALAN := Color("a9afa8")
const RAYA := Color("d8d2bd")
const AIR := Color("33586f")
const RUTE := Color("c65cff")
const UTAMA := Color("ffc21a")
const HIJAU := Color("2fbf62")
const MERAH := Color("e3262e")

class Lukisan extends Control:
	var sk := 5.0
	func _ke(p: Vector2) -> Vector2:
		return (p - Denah.GAMBAR.position) * sk
	func _kt(r: Rect2, w: Color) -> void:
		draw_rect(Rect2(_ke(r.position), r.size * sk), w)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), TANAH)
		_kt(Denah.KALI, AIR)
		for x in 4:
			for y in 2:
				var s: Rect2 = Denah.SAWAH
				var p := Rect2(s.position + Vector2(x * s.size.x / 4.0 + 0.7, y * s.size.y / 2.0 + 0.7), s.size / Vector2(4, 2) - Vector2(1.4, 1.4))
				_kt(p, Color("56663a"))
				var i := 1.2
				while i < p.size.y:
					draw_line(_ke(p.position + Vector2(0.6, i)), _ke(p.position + Vector2(p.size.x - 0.6, i)), Color("66774a"), 2.0)
					i += 1.6
		_kt(Rect2(-51.6, -18.6, 15.4, 15.2), Color("4f6040"))
		# jalan: tepi gelap dulu, lalu badannya, supaya persimpangan menyatu
		for lapis in 2:
			for j in Denah.JALAN:
				var raya: bool = j[4] == "aspal"
				var l: float = maxf(float(j[3]), 2.2) * sk
				var w := RAYA if raya else (Color("8d7650") if j[4] == "tanah" else (Color("b98d5c") if j[4] == "kayu" else JALAN))
				draw_line(_ke(j[1]), _ke(j[2]), Color("272e29") if lapis == 0 else w, l + (5.0 if lapis == 0 else 0.0))
				if not raya and j[4] != "kayu":
					for t in [j[1], j[2]]:
						draw_circle(_ke(t), l * 0.5 + (2.5 if lapis == 0 else 0.0), Color("272e29") if lapis == 0 else w)
		for x in [-80.0, -4.0, 66.0]:
			draw_line(_ke(Vector2(x, 45)), _ke(Vector2(x, 50)), JALAN, (3.6 if x == -4.0 else 5.0) * sk)
		draw_line(_ke(Vector2(-54.9, 3)), _ke(Vector2(-54.9, 7)), JALAN, 3.0 * sk)
		draw_line(_ke(Vector2(-46.2, 7)), _ke(Vector2(-46.2, 11)), JALAN, 2.2 * sk)
		for h in Denah.rumah():
			var r := Denah.kotak(h[0], 6.8, 5.6, h[1])
			_kt(r, Color("262d28"))
			_kt(r.grow(-0.35), RUMAH.lightened(0.05 * (int(h[2]) % 3)))
		for it in [[-40.4, 6.8, 0.3], [-48.6, 7.4, 0.3], [-61.2, 7.0, 0.3], [-41.4, 7.6, 13.7], [-50.6, 7.0, 13.7], [-59.4, 7.6, 13.7], [-27.0, 7.6, -21.5], [-17.5, 7.2, -22.2], [-6.5, 6.2, -21.5], [18.2, 7.4, -22.2], [27.5, 7.6, -21.5], [27.0, 7.6, 21.5], [17.5, 7.2, 22.2], [6.5, 6.2, 21.5], [-18.2, 7.4, 22.2], [-27.5, 7.6, 21.5]]:
			var r := Rect2(it[0] - it[1] * 0.5, it[2] - 2.7, it[1], 5.4)
			_kt(r, Color("262d28"))
			_kt(r.grow(-0.35), RUMAH)
		for s in [-1.0, 1.0]:
			for z in [-10.0, -0.5, 13.2]:
				var r := Rect2(s * 33.0 - 2.7, z - 3.5, 5.4, 7.0)
				_kt(r, Color("262d28"))
				_kt(r.grow(-0.35), RUMAH)
		for t in Denah.TEMPAT:
			if (t[5] as Vector2).x > 0.0:
				var r := Denah.kotak(t[4], t[5].x, t[5].y, t[6])
				_kt(r.grow(0.3), Color("262d28"))
				_kt(r, Color("8a7f63"))
		# halaman sekolah dan lapangan gang
		for it in [[Rect2(37, -13.8, 26, 16), Color("7d8078"), Rect2(40, -11.8, 20, 12)], [Rect2(-24, -12.4, 48, 24.8), Color("6b7a66"), Rect2(-20, -10, 40, 20)]]:
			_kt(it[0], it[1])
			var g: Rect2 = it[2]
			draw_rect(Rect2(_ke(g.position), g.size * sk), Color("e9e2cf"), false, 2.5)
			draw_line(_ke(Vector2(g.get_center().x, g.position.y)), _ke(Vector2(g.get_center().x, g.end.y)), Color("e9e2cf"), 2.5)
			draw_arc(_ke(g.get_center()), g.size.y * 0.15 * sk, 0, TAU, 32, Color("e9e2cf"), 2.5)

var game
var hud
var gambar: Texture2D
var besar := false              # peta besar sedang terbuka
var tuju = null                 # Vector2: penanda pasangan pemain, atau tujuan misi
var tuju_nama := ""
var tuju_misi := false          # dipasang misi: tidak bisa dihapus dari peta
var rute := PackedVector2Array()
var jarak := 0.0
var luas := 1.0                 # radar melebar kalau bergerak cepat
var _vp: SubViewport
var _hitung_t := 0.0
var _nama := ""
var _nama_t := 0.0
var _clock := 0.0
var _buka := 0.0                # 0 tertutup, 1 terbuka
var _tengah := Vector2.ZERO     # titik dunia di tengah peta besar
var _zum := 1.0
var _zum_ke := 1.0
var _laju := Vector2.ZERO       # sisa geseran jari, supaya petanya meluncur
var _jari := {}
var _tahan := Vector2.ZERO
var _geser_px := 0.0
var _pilih := ""                # tempat yang disorot di daftar
var _baris := {}                # kunci -> Rect2 di daftar

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var px := 720 if Settings.quality == 0 else 1200
	_vp = SubViewport.new()
	_vp.size = Vector2i(px, px)
	_vp.disable_3d = true
	_vp.msaa_2d = Viewport.MSAA_4X if Settings.quality > 0 else Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	var l := Lukisan.new()
	l.sk = px / Denah.GAMBAR.size.x
	l.size = Vector2(px, px)
	_vp.add_child(l)
	gambar = _vp.get_texture()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var im := _vp.get_texture().get_image()
		if im != null and is_inside_tree():
			im.generate_mipmaps()      # peta besar yang dikecilkan tetap halus
			gambar = ImageTexture.create_from_image(im)
			_vp.queue_free()

static func p2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

# ------------------------------------------------------------------ penanda dan rute
func pasang(ke: Vector2, nama: String, misi := false) -> void:
	tuju = ke
	tuju_nama = nama
	tuju_misi = misi
	_hitung_t = 0.0
	_hitung()

func hapus() -> void:
	tuju = null
	tuju_nama = ""
	tuju_misi = false
	rute = PackedVector2Array()

func _hitung() -> void:
	var p := p2(game.me.global_position)
	rute = Denah.rute(p, tuju)
	jarak = Denah.panjang(rute)

func _process(dt: float) -> void:
	dt = minf(dt / maxf(0.02, Engine.time_scale), 0.1)
	_clock += dt
	if game == null or game.me == null:
		return
	var laju: float = game.laju_pemain()
	luas = lerpf(luas, 1.0 + 0.55 * smoothstep(3.0, 9.0, laju), 1.0 - exp(-dt * 1.6))
	_hitung_t -= dt
	if tuju != null and _hitung_t <= 0.0 and not get_tree().paused:
		_hitung_t = 0.4
		_hitung()
		if not tuju_misi and p2(game.me.global_position).distance_to(tuju) < 4.0:
			hud.sentil("Sampai")
			Suara.main("koin", 0.5, 1.2)
			hapus()
	var n := Denah.nama_di(p2(game.me.global_position))
	if n != "" and n != _nama:
		_nama = n
		_nama_t = 4.2
	_nama_t = maxf(0.0, _nama_t - dt)
	_buka = move_toward(_buka, 1.0 if besar else 0.0, dt * (5.5 if besar else 8.0)) if not Settings.kurangi_gerak else (1.0 if besar else 0.0)
	if besar:
		_gerak_besar(dt)
	queue_redraw()

# ------------------------------------------------------------------ radar
func kotak_radar() -> Rect2:
	var kk: float = hud.k()
	var uk := Vector2(236, 150) * kk
	if hud.radar_bawah():
		return Rect2(Vector2(18, size.y - uk.y - 34 * kk), uk)
	return Rect2(Vector2(18, 18), uk)

const MIRING := 0.0055
var _m := 1.0                   # piksel tiap meter
var _kaki := Vector2.ZERO       # tempat pemain di layar
var _kanan := Vector2.RIGHT
var _maju := Vector2.UP
var _diri := Vector2.ZERO

func _ke_radar(p: Vector2) -> Vector2:
	var d := p - _diri
	var v := maxf(d.dot(_maju), -110.0)
	var s := 1.0 / (1.0 + v * MIRING)
	return _kaki + Vector2(d.dot(_kanan) * s, -v * s * 0.92) * _m

func _ke_dunia(q: Vector2) -> Vector2:
	var y := (_kaki.y - q.y) / (_m * 0.92)
	var v := y / (1.0 - MIRING * y)
	return _diri + _kanan * ((q.x - _kaki.x) * (1.0 + MIRING * v) / _m) + _maju * v

func _radar() -> void:
	var kk: float = hud.k()
	var r := kotak_radar()
	var a: float = clampf(hud._nilai("kartu"), 0.0, 1.0) * (1.0 - _buka) * (1.0 - hud._hitam)
	if a < 0.02:
		return
	r.position.x -= (1.0 - a) * 60.0 * kk
	var p3: Vector3 = game.badan().get_global_transform_interpolated().origin
	_diri = p2(p3)
	_maju = Vector2(-sin(game._putar), -cos(game._putar))
	_kanan = Vector2(-_maju.y, _maju.x)
	_m = r.size.x / (74.0 * luas)
	_kaki = r.position + Vector2(r.size.x * 0.5, r.size.y * 0.66)
	# bidang bersudut bulat, dipotong mendatar supaya gambarnya bisa dimiringkan seperti peta di atas meja
	var sudut := 13.0 * kk
	var ys := []
	for u in [0.0, 0.08, 0.3, 0.62, 1.0]:
		ys.append(u * sudut)
	for i in range(1, 6):
		ys.append(lerpf(sudut, r.size.y - sudut, i / 6.0))
	for u in [1.0, 0.62, 0.3, 0.08, 0.0]:
		ys.append(r.size.y - u * sudut)
	var titik := PackedVector2Array()
	var uv := PackedVector2Array()
	var warna := PackedColorArray()
	var isi := PackedInt32Array()
	const KOLOM := 7
	for y in ys:
		var dy: float = minf(y, r.size.y - y)
		var masuk := sudut - sqrt(maxf(0.0, sudut * sudut - pow(sudut - dy, 2.0))) if dy < sudut else 0.0
		for i in KOLOM:
			var q: Vector2 = r.position + Vector2(lerpf(masuk, r.size.x - masuk, i / float(KOLOM - 1)), y)
			titik.append(q)
			uv.append((_ke_dunia(q) - Denah.GAMBAR.position) / Denah.GAMBAR.size)
			warna.append(Color(1, 1, 1, 0.93 * a))
	for y in ys.size() - 1:
		for i in KOLOM - 1:
			var n: int = y * KOLOM + i
			isi.append_array([n, n + 1, n + KOLOM + 1, n, n + KOLOM + 1, n + KOLOM])
	draw_rect(r.grow(-sudut * 0.4), Color(TANAH, 0.9 * a))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), isi, titik, warna, uv, PackedInt32Array(), PackedFloat32Array(), gambar.get_rid())
	var tepi := PackedVector2Array()
	for i in ys.size():
		tepi.append(titik[i * KOLOM + KOLOM - 1])
	for i in range(ys.size() - 1, -1, -1):
		tepi.append(titik[i * KOLOM])
	# jalur ke tujuan
	if rute.size() > 1:
		var g := PackedVector2Array([_kaki])
		var L := 0.0
		for i in range(1, rute.size()):
			L += rute[i - 1].distance_to(rute[i])
			g.append(_ke_radar(rute[i]))
			if L > 190.0:
				break
		for s in Geometry2D.intersect_polyline_with_polygon(g, tepi):
			if s.size() > 1:
				draw_polyline(s, Color(RUTE, a), 5.0 * kk, true)
	# tanda-tanda; yang penting menempel di tepi kalau di luar radar
	for t in tanda():
		_blip(t, r, kk, a)
	if tuju != null:
		_blip({"di": tuju, "ikon": "", "warna": RUTE, "lekat": true, "besar": 1.0}, r, kk, a)
	var hd: Vector3 = game.badan_arah()
	var sd := Vector2(hd.x, hd.z).angle_to(_maju)
	draw_set_transform(_kaki, -sd, Vector2.ONE * kk)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7.5, 8), Vector2(0, 4), Vector2(-7.5, 8)]), Color(0, 0, 0, 0.5 * a))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -8.5), Vector2(6, 6.5), Vector2(0, 3), Vector2(-6, 6.5)]), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	var ut := _jepit(_kaki + Vector2(0, -900).rotated(-Vector2(0, -1).angle_to(_maju)), r.grow(-9 * kk))
	draw_circle(ut, 8.5 * kk, Color(0.05, 0.07, 0.09, 0.85 * a), true, -1, true)
	hud.teks_tengah(self, "U", ut, int(12 * kk), Color(1, 1, 1, a))
	tepi.append(tepi[0])
	draw_polyline(tepi, Color(0.04, 0.05, 0.07, 0.85 * a), 4.0 * kk, true)
	# tenaga di bawah radar
	var b := Rect2(r.position + Vector2(0, r.size.y + 6 * kk), Vector2(r.size.x, 8 * kk))
	draw_rect(b.grow(2 * kk), Color(0.04, 0.05, 0.07, 0.8 * a))
	draw_rect(b, Color(1, 1, 1, 0.16 * a))
	var tn: float = clampf(game.tenaga / 100.0, 0.0, 1.0)
	draw_rect(Rect2(b.position, Vector2(b.size.x * tn, b.size.y)), Color(MERAH.lightened(0.2) if tn < 0.3 else Color("4fbf72"), a))
	# nama jalan muncul sebentar waktu berpindah tempat
	var nb := smoothstep(0.0, 0.35, _nama_t) * smoothstep(4.2, 3.9, _nama_t) * a
	if nb > 0.01:
		var y2 := r.position.y - 12 * kk if hud.radar_bawah() else b.end.y + 26 * kk
		hud.teks_di(self, _nama, Vector2(r.position.x + 3 * kk + (1.0 - nb) * 24 * kk, y2), int(20 * kk), Color(1, 1, 1, nb))

static func _jepit(p: Vector2, r: Rect2) -> Vector2:
	var c := r.get_center()
	var d := p - c
	var s := 1.0
	if absf(d.x) > r.size.x * 0.5:
		s = minf(s, r.size.x * 0.5 / absf(d.x))
	if absf(d.y) > r.size.y * 0.5:
		s = minf(s, r.size.y * 0.5 / absf(d.y))
	return c + d * s

func _blip(t: Dictionary, r: Rect2, kk: float, a: float) -> void:
	var p := _ke_radar(t["di"])
	var dalam := r.grow(-11 * kk)
	if not dalam.has_point(p):
		if not t.get("lekat", false):
			return
		p = _jepit(p, dalam)
	var j := 10.0 * kk * float(t.get("besar", 1.0))
	if t.get("denyut", false):
		j *= 1.0 + 0.1 * sin(_clock * 5.0)
	_tanda(p, j, t, a)

func _tanda(p: Vector2, j: float, t: Dictionary, a: float) -> void:
	var w: Color = t["warna"]
	if t.get("titik", false):
		draw_circle(p, j * 0.55 + 1.5, Color(0, 0, 0, 0.6 * a), true, -1, true)
		draw_circle(p, j * 0.55, Color(w, a), true, -1, true)
		return
	draw_circle(p, j + 1.8, Color(0, 0, 0, 0.55 * a), true, -1, true)
	draw_circle(p, j, Color(w, a), true, -1, true)
	if t.has("huruf"):
		hud.teks_tengah(self, t["huruf"], p, int(j * 1.5), Color(t["tinta"], a), false)
	elif t["ikon"] == "":
		draw_circle(p, j * 0.42, Color(1, 1, 1, a), true, -1, true)
	else:
		Ikon.draw(self, t["ikon"], p, j * 1.42, Color(t.get("tinta", Color.WHITE), a))

## Semua tanda di peta: tempat, orang yang punya urusan, dan misi.
func tanda() -> Array:
	var o := []
	for t in Denah.TEMPAT:
		o.append({"di": t[3], "ikon": t[2], "warna": Color("5a6570"), "nama": t[1], "kunci": t[0], "besar": 0.92})
	for p in game.orang:
		if p.jenis == "online" and p.hadir:
			o.append({"di": p2(p.global_position), "ikon": "", "huruf": p.nama.left(1).to_upper(), "warna": hud.ONLINE, "tinta": Color("16202b"), "nama": p.nama, "kunci": "ol_" + p.nama, "besar": 0.85})
		if not hud._penting(p):
			continue
		if game.misi != null or Perjalanan.misi().get("dari", "") == p.nama:
			o.append({"di": p2(p.global_position), "ikon": "", "huruf": "C", "warna": UTAMA, "tinta": Color("16202b"), "nama": game.misi.teks() if game.misi != null else "Cerita: " + String(Perjalanan.misi()["judul"]), "kunci": "o_" + p.nama, "lekat": true, "denyut": true, "besar": 1.12})
		elif p.jenis == "preman":
			o.append({"di": p2(p.global_position), "ikon": "kepal", "warna": MERAH, "nama": p.nama, "kunci": "o_" + p.nama, "lekat": game.me.global_position.distance_to(p.global_position) < 60.0})
		elif p.jenis == "penantang":
			o.append({"di": p2(p.global_position), "ikon": "main", "warna": UTAMA, "tinta": Color("16202b"), "nama": "Laga: " + String(Perjalanan.lawan()["nama"]), "kunci": "o_" + p.nama, "lekat": true, "denyut": true, "besar": 1.12})
		else:
			o.append({"di": p2(p.global_position), "ikon": hud.IKON_UJIAN[p.ujian], "warna": HIJAU, "nama": "Ujian " + Perjalanan.NAMA_UJIAN[p.ujian].to_lower(), "kunci": "o_" + p.nama, "besar": 1.05})
	if game.has_method("tanda_misi"):
		o.append_array(game.tanda_misi())
	return o

# ------------------------------------------------------------------ peta besar
func buka() -> void:
	besar = true
	_tengah = p2(game.me.global_position)
	_zum = 1.5
	_zum_ke = 2.1
	_laju = Vector2.ZERO
	_jari.clear()
	_pilih = ""
	Suara.main("klik", 0.6, 1.2)

func tutup() -> void:
	besar = false
	_jari.clear()
	Suara.main("klik", 0.5, 0.9)

## Bidang peta di layar; sisanya daftar tempat.
func bidang() -> Rect2:
	var l: float = 300.0 * hud.k()
	return Rect2(0, 0, size.x - l, size.y)

func _px() -> float:
	return size.y / 150.0 * _zum

func _di_layar(p: Vector2) -> Vector2:
	return bidang().get_center() + (p - _tengah) * _px()

func _di_dunia(q: Vector2) -> Vector2:
	return _tengah + (q - bidang().get_center()) / _px()

func _gerak_besar(dt: float) -> void:
	var g := Vector2.ZERO
	var z := 0.0
	if Pad.aktif:
		g = Vector2(Input.get_joy_axis(Pad.alat(), JOY_AXIS_LEFT_X), Input.get_joy_axis(Pad.alat(), JOY_AXIS_LEFT_Y))
		g = g if g.length() > 0.2 else Vector2.ZERO
		z = Input.get_joy_axis(Pad.alat(), JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(Pad.alat(), JOY_AXIS_TRIGGER_LEFT)
	else:
		g = Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if g != Vector2.ZERO:
		_tengah += g * dt * 90.0 / _zum
		_pilih = ""
	zum(1.0 + z * dt * 1.6)
	if _jari.is_empty():
		_tengah += _laju * dt
		_laju *= exp(-dt * 5.0)
	_zum = lerpf(_zum, _zum_ke, 1.0 - exp(-dt * 12.0))
	var b: Rect2 = Denah.GAMBAR.grow(-34.0)
	_tengah = _tengah.lerp(_tengah.clamp(b.position, b.end), 1.0 - exp(-dt * 14.0))
	if g != Vector2.ZERO:      # bidikan menempel pelan ke tanda yang dekat
		return
	if Pad.aktif:
		var t := _terdekat(_tengah, 5.0)
		if not t.is_empty():
			_tengah = _tengah.lerp(t["di"], 1.0 - exp(-dt * 6.0))

func zum(x: float) -> void:
	_zum_ke = clampf(_zum_ke * x, 0.85, 5.0)

func _terdekat(p: Vector2, batas: float) -> Dictionary:
	var o := {}
	for t in tanda():
		var d := p.distance_to(t["di"])
		if d < batas:
			batas = d
			o = t
	return o

## Tanda di titik itu dipasangi rute; titik kosong dipasangi penanda; penanda yang sama dihapus.
func tandai(p: Vector2) -> void:
	if tuju_misi:
		hud.sentil("Selesaikan misinya dulu")
		return
	var t := _terdekat(p, 26.0 * hud.k() / _px())
	var ke: Vector2 = t["di"] if not t.is_empty() else p.clamp(Denah.BATAS.position, Denah.BATAS.end)
	if tuju != null and (tuju as Vector2).distance_to(ke) < 22.0 * hud.k() / _px():
		hapus()
		Suara.main("klik", 0.5, 0.8)
		return
	pasang(ke, t.get("nama", "Penanda"))
	Suara.main("koin", 0.45, 1.3)

func _pilih_daftar(k: String) -> void:
	for t in tanda():
		if t.get("kunci", "") == k:
			_laju = (t["di"] - _tengah) * 5.0
			_zum_ke = maxf(_zum_ke, 2.4)
			_pilih = k
			if not tuju_misi:
				pasang(t["di"], t["nama"])
				Suara.main("koin", 0.45, 1.3)

## Benar kalau masukannya dipakai peta besar.
func masukan(e: InputEvent) -> bool:
	if not besar:
		return false
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A:
				tandai(_tengah)
			JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
				game.tutup_peta()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE, KEY_M:
				game.tutup_peta()
			KEY_ENTER, KEY_E, KEY_SPACE:
				tandai(_tengah)
			KEY_EQUAL, KEY_KP_ADD:
				zum(1.3)
			KEY_MINUS, KEY_KP_SUBTRACT:
				zum(1.0 / 1.3)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zum(1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18)
	elif e is InputEventScreenTouch:
		if e.pressed:
			if hud.pause_rect().grow(10).has_point(e.position):
				game.tutup_peta()
				return true
			for k in _baris:
				if (_baris[k] as Rect2).has_point(e.position):
					_pilih_daftar(k)
					return true
			if bidang().has_point(e.position):
				_jari[e.index] = e.position
				_tahan = e.position
				_geser_px = 0.0
				_laju = Vector2.ZERO
		elif _jari.has(e.index):
			_jari.erase(e.index)
			if _jari.is_empty() and _geser_px < 12.0 * hud.k():
				_laju = Vector2.ZERO
				tandai(_di_dunia(e.position))
	elif e is InputEventScreenDrag and _jari.has(e.index):
		_geser_px += e.relative.length()
		if _jari.size() >= 2:
			var lain := Vector2.ZERO
			for i in _jari:
				if i != e.index:
					lain = _jari[i]
			var d0: float = maxf(20.0, (_jari[e.index] as Vector2).distance_to(lain))
			zum(maxf(20.0, e.position.distance_to(lain)) / d0)
			_zum = _zum_ke
			_tengah -= e.relative * 0.5 / _px()
		else:
			_tengah -= e.relative / _px()
			_laju = _laju.lerp(-e.velocity / _px(), 0.5)
		_jari[e.index] = e.position
	return true

func _draw() -> void:
	if game == null or gambar == null:
		return
	if _buka < 1.0 and hud._papan == null:
		_radar()
	if _buka > 0.01:
		_gambar_besar()

func _gambar_besar() -> void:
	var kk: float = hud.k()
	var u := 1.0 - pow(1.0 - _buka, 3.0)
	var bd := bidang()
	draw_rect(Rect2(Vector2.ZERO, size), Color(TANAH.darkened(0.25), u))
	var kt := Rect2(_di_layar(Denah.GAMBAR.position), Denah.GAMBAR.size * _px())
	draw_set_transform(bd.get_center() * (1.0 - lerpf(1.12, 1.0, u)), 0.0, Vector2.ONE * lerpf(1.12, 1.0, u))
	draw_texture_rect(gambar, kt, false, Color(1, 1, 1, u))
	if rute.size() > 1:
		var g := PackedVector2Array()
		for p in rute:
			g.append(_di_layar(p))
		draw_polyline(g, Color(0, 0, 0, 0.35 * u), 9.0 * kk, true)
		draw_polyline(g, Color(RUTE, u), 6.0 * kk, true)
	# nama jalan mengikuti arah jalannya
	if _zum > 1.5:
		var sudah := {}
		for j in Denah.JALAN:
			if sudah.has(j[0]) or j[4] in ["kayu", "tanah"]:
				continue
			sudah[j[0]] = true
			var a: Vector2 = j[1]
			var b: Vector2 = j[2]
			var c := _di_layar(a.lerp(b, 0.5) if j[4] != "aspal" else Vector2(30, 52))
			draw_set_transform(c, -PI * 0.5 if absf(b.y - a.y) > absf(b.x - a.x) else 0.0)
			hud.teks_tengah(self, j[0], Vector2.ZERO, int(clampf(float(j[3]) * _px() * 0.62, 10.0 * kk, 19.0 * kk)), Color(0.1, 0.13, 0.12, 0.85 * u), false)
		draw_set_transform(Vector2.ZERO)
	var dekat := _terdekat(_tengah, 7.0) if Pad.aktif else {}
	var sudah_label := []
	for t in tanda():
		var p := _di_layar(t["di"])
		var j := 14.0 * kk * float(t.get("besar", 1.0)) * (1.18 if t.get("kunci", "") in [_pilih, dekat.get("kunci", "-")] else 1.0)
		_tanda(p, j, t, u)
		if _zum > 1.75 or t.get("lekat", false):
			var q := p + Vector2(0, j + 13 * kk)
			var bebas := true
			for s in sudah_label:
				if absf(s.x - q.x) < 110 * kk and absf(s.y - q.y) < 17 * kk:
					bebas = false
			if bebas:
				sudah_label.append(q)
				hud.teks_tengah(self, t["nama"], q, int(15 * kk), Color(1, 1, 1, u))
	if tuju != null:
		var p := _di_layar(tuju)
		var lompat := 5.0 * absf(sin(_clock * 3.2)) * kk
		draw_circle(p, 5 * kk, Color(0, 0, 0, 0.4 * u), true, -1, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -2 * kk - lompat), p + Vector2(-9, -21) * kk - Vector2(0, lompat), p + Vector2(9, -21) * kk - Vector2(0, lompat)]), Color(RUTE, u))
		draw_circle(p + Vector2(0, -27 * kk - lompat), 13 * kk, Color(RUTE, u), true, -1, true)
		draw_circle(p + Vector2(0, -27 * kk - lompat), 5 * kk, Color(1, 1, 1, u), true, -1, true)
	var hd: Vector3 = game.badan_arah()
	var d := _di_layar(p2(game.me.global_position))
	draw_circle(d, (15 + 5 * fposmod(_clock * 0.8, 1.0)) * kk, Color(1, 1, 1, 0.35 * u * (1.0 - fposmod(_clock * 0.8, 1.0))), true, -1, true)
	draw_set_transform(d, Vector2(0, -1).angle_to(Vector2(hd.x, hd.z)), Vector2.ONE * 1.5 * kk)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7.5, 8), Vector2(0, 4), Vector2(-7.5, 8)]), Color(0, 0, 0, 0.6 * u))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -8.5), Vector2(6, 6.5), Vector2(0, 3), Vector2(-6, 6.5)]), Color(1, 1, 1, u))
	draw_set_transform(Vector2.ZERO)
	if Pad.aktif or Settings.pc:      # bidikan di tengah
		var c := bd.get_center()
		for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + v * 7 * kk, c + v * 17 * kk, Color(1, 1, 1, 0.9 * u), 2.5 * kk, true)
	_daftar(kk, u)

## Daftar tempat di kanan; diketuk: petanya meluncur ke sana dan jalurnya dipasang.
func _daftar(kk: float, u: float) -> void:
	var bd := bidang()
	var x := bd.end.x + (1.0 - u) * 120 * kk
	draw_rect(Rect2(x, 0, size.x - x, size.y), Color(0.06, 0.08, 0.10, 0.94 * u))
	hud.teks_di(self, "Kampung Futsal 27", Vector2(x + 18 * kk, 40 * kk), int(21 * kk), Color(1, 1, 1, u))
	var isi := tanda()
	isi.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("lekat", false)) * 2 + int(String(a.get("kunci", "")).begins_with("o_")) > int(b.get("lekat", false)) * 2 + int(String(b.get("kunci", "")).begins_with("o_")))
	_baris.clear()
	var tg := minf(37.0 * kk, (size.y - 118 * kk) / maxf(1.0, isi.size()))
	var y := 60.0 * kk
	var aku := p2(game.me.global_position)
	for t in isi:
		var r := Rect2(x + 8 * kk, y, size.x - x - 16 * kk, tg)
		_baris[t.get("kunci", t["nama"])] = r
		var kini: bool = tuju != null and (tuju as Vector2).distance_to(t["di"]) < 1.5
		if kini:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(RUTE, 0.30 * u)
			sb.set_corner_radius_all(int(8 * kk))
			draw_style_box(sb, r.grow(-1.5))
		_tanda(r.position + Vector2(20 * kk, tg * 0.5), minf(11.0 * kk, tg * 0.36), t.merged({"besar": 1.0}, true), u)
		hud.teks_di(self, t["nama"], r.position + Vector2(40 * kk, tg * 0.5 + 5.5 * kk), int(16 * kk), Color(1, 1, 1, u), r.size.x - 92 * kk)
		hud.teks_di(self, "%d m" % roundi(aku.distance_to(t["di"])), r.position + Vector2(0, tg * 0.5 + 5 * kk), int(13 * kk), Color(1, 1, 1, 0.6 * u), r.size.x - 8 * kk, HORIZONTAL_ALIGNMENT_RIGHT)
		y += tg
	var pr: Rect2 = hud.pause_rect()
	draw_circle(pr.get_center(), pr.size.x * 0.42, Color(1, 1, 1, 0.14 * u), true, -1, true)
	Ikon.draw(self, "silang", pr.get_center(), pr.size.x * 0.46, Color(1, 1, 1, u))
	if tuju != null:
		var L := Rect2(16 * kk, size.y - 66 * kk, 330 * kk, 50 * kk)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.08, 0.10, 0.9 * u)
		sb.set_corner_radius_all(int(10 * kk))
		draw_style_box(sb, L)
		_tanda(L.position + Vector2(27 * kk, 25 * kk), 11 * kk, {"warna": RUTE, "ikon": ""}, u)
		hud.teks_di(self, tuju_nama, L.position + Vector2(48 * kk, 31 * kk), int(18 * kk), Color(1, 1, 1, u), L.size.x - 130 * kk)
		hud.teks_di(self, "%d m" % roundi(jarak), L.position + Vector2(0, 31 * kk), int(17 * kk), Color(1, 1, 1, 0.75 * u), L.size.x - 14 * kk, HORIZONTAL_ALIGNMENT_RIGHT)
