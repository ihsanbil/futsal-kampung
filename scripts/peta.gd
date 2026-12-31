extends Control
## Radar di pojok layar dan peta besar Jelajah Kampung. Dua-duanya memakai satu gambar yang dilukis sekali dari denah.gd,
## jadi radar tidak menggambar ulang jalan dan rumah tiap saat: hanya memutar gambarnya.
## Dengan peta daerah, yang dilukis sepotong di sekitar pemain, dan dilukis ulang waktu ia mendekati tepinya.

const Denah = preload("res://scripts/denah.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Ikon = preload("res://scripts/icons.gd")
const Rupa = preload("res://scripts/rupa.gd")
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
const IKON_TEMPAT := {"sekolah": "buku", "musholla": "kubah", "balai": "bendera", "puskesmas": "tambah", "pasar": "belanja", "lapangan": "bola", "stasiun": "kereta", "pom": "bensin"}

class Lukisan extends Control:
	const KELAS := [Color("f0c869"), Color("d8d2bd"), Color("a9afa8"), Color("a9afa8"), Color("8d7650"), Color("8d7650"), Color("8d7650")]
	static var _lahan: ImageTexture = null
	static var _lahan_dari = null
	var sk := 5.0
	var di := Denah.GAMBAR       # bagian dunia yang dilukis
	var dari = null              # daerah yang dilukis, kalau bukan yang sedang dimainkan
	func _ke(p: Vector2) -> Vector2:
		return (p - di.position) * sk

	## Daerah sungguhan: sawah, air, rel, jalan, lalu rumahnya. Yang terlalu kecil untuk skala ini tidak dilukis.
	func _daerah() -> void:
		var d = dari if dari != null else Daerah.aktif
		if _lahan_dari != d:
			_lahan_dari = d
			var im: Image = d.gambar_petak
			var b := PackedByteArray()
			for v in im.get_data():
				b.append_array([0x4c, 0x5b, 0x37] if v == 0 else [0x3b, 0x45, 0x3d])
			_lahan = ImageTexture.create_from_image(Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGB8, b))
		draw_rect(Rect2(Vector2.ZERO, di.size * sk), Color("2b332d"))
		var g: Array = d.kepala["petak"]
		var seluas := Rect2(g[1], g[2], float(g[0]) * float(g[3]), float(g[0]) * float(g[4]))
		draw_texture_rect(_lahan, Rect2(_ke(seluas.position), seluas.size * sk), false)
		for a in d.air:
			if di.intersects(a["kotak"]):
				_garis(a["titik"], maxf(float(a["lebar"]) * sk, 1.5), AIR)
		for a in d.rel:
			if di.intersects(a["kotak"]):
				_garis(a["titik"], maxf(3.0 * sk, 1.6), Color("6b6f78"))
		var tampil := []
		for j in d.jalan:
			var kl: int = j["kelas"]
			if di.intersects(j["kotak"]) and (sk > 0.5 or kl <= 3 and sk > 0.16 or kl <= 2):
				tampil.append(j)
		tampil.sort_custom(func(a, b): return a["kelas"] > b["kelas"])
		for lapis in 2:
			if lapis == 0 and sk < 0.5:
				continue
			for j in tampil:
				var l := maxf(maxf(float(j["lebar"]), 2.2) * sk, [2.6, 2.2, 1.7, 1.1, 0.9, 0.9, 0.9][j["kelas"]])
				_garis(j["titik"], l + (sk * 1.0 if lapis == 0 else 0.0), Color("272e29") if lapis == 0 else KELAS[j["kelas"]])
		if sk > 0.85:
			_rumah_daerah(d)
		draw_rect(Rect2(_ke(Daerah.GANG.position), Daerah.GANG.size * sk), TANAH)
		# di luar kecamatan: gelap, supaya kali dan jalannya tidak tampak terputus sembarangan
		var gelap := Color("202622")
		var bt: PackedVector2Array = d.batas
		var tgh := (bt[0] + bt[2]) * 0.5
		for i in bt.size():
			var p := bt[i]
			var q := bt[(i + 1) % bt.size()]
			var e := (q - p).normalized()
			var n := Vector2(-e.y, e.x)
			if n.dot(tgh - p) > 0.0:
				n = -n
			var L := 40000.0
			draw_colored_polygon(PackedVector2Array([_ke(p - e * L), _ke(q + e * L), _ke(q + e * L + n * L), _ke(p - e * L + n * L)]), gelap)

	func _garis(t: PackedVector2Array, l: float, w: Color) -> void:
		var q := PackedVector2Array()
		for p in t:
			q.append(_ke(p))
		draw_polyline(q, w, l)
		if l > 4.0:      # ujungnya bulat supaya persimpangan menyatu
			draw_circle(q[0], l * 0.5, w)
			draw_circle(q[-1], l * 0.5, w)

	func _rumah_daerah(d) -> void:
		var titik := PackedVector2Array()
		var warna := PackedColorArray()
		var isi := PackedInt32Array()
		var a: Vector2i = d.sel_di(di.position)
		var b: Vector2i = d.sel_di(di.end)
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				for q in d.rumah(Vector2i(x, y)):
					var u := Vector2(cos(q[3]), -sin(q[3])) * float(q[1]) * 0.5
					var v := Vector2(sin(q[3]), cos(q[3])) * float(q[2]) * 0.5
					var n := titik.size()
					for p in [q[0] - u - v, q[0] + u - v, q[0] + u + v, q[0] - u + v]:
						titik.append(_ke(p))
					var w := RUMAH.lightened(0.05 * (int(q[4]) % 3))
					warna.append_array([w, w, w, w])
					isi.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
		if not titik.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), isi, titik, warna)
	func _kt(r: Rect2, w: Color) -> void:
		draw_rect(Rect2(_ke(r.position), r.size * sk), w)
	func _draw() -> void:
		if dari != null or Daerah.aktif != null:
			_daerah()
			if not di.intersects(Daerah.GANG) or sk < 0.25:
				return
		else:
			draw_rect(Rect2(Vector2.ZERO, size), TANAH)
		_kt(Denah.kali(), AIR)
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
			for j in Denah.jalan():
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
var wilayah := Denah.GAMBAR      # bagian dunia di dalam gambar radar
var _vp: SubViewport
var _vp2: SubViewport
var _melukis := false
var _dasar: Lukisan = null      # peta besar daerah, dilukis langsung di layar
var _hitung_t := 0.0
var _nama := ""
var _nama_t := 0.0
var _nama_cek := 0.0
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
var _tombol := {}               # tombol di atas peta besar: perintah -> Rect2

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_vp = _kanvas()
	var l := _vp.get_child(0) as Lukisan
	l.size = _vp.size
	l.sk = _vp.size.x / Denah.GAMBAR.size.x
	gambar = _vp.get_texture()
	if DisplayServer.get_name() == "headless":
		return
	if Denah.luas():
		_vp2 = _kanvas()
		_dasar = Lukisan.new()
		_dasar.show_behind_parent = true
		_dasar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dasar.visible = false
		add_child(_dasar)
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := _vp.get_texture().get_image()
	if im != null and is_inside_tree():
		im.generate_mipmaps()      # peta besar yang dikecilkan tetap halus
		gambar = ImageTexture.create_from_image(im)
		_vp.queue_free()

func _kanvas() -> SubViewport:
	var px := 720 if Settings.quality == 0 else 1200
	var v := SubViewport.new()
	v.size = Vector2i(px, px)
	v.disable_3d = true
	v.msaa_2d = Viewport.MSAA_4X if Settings.quality > 0 else Viewport.MSAA_DISABLED
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	v.add_child(Lukisan.new())
	return v

const LEBAR_RADAR := 440.0
## Potongan peta di sekitar pemain dilukis di kanvas cadangan, lalu ditukar sesudah jadi.
func _ikuti(p: Vector2) -> void:
	if _vp2 == null or _melukis or (wilayah.size.x == LEBAR_RADAR and p.distance_to(wilayah.get_center()) < 80.0):
		return
	_melukis = true
	var r := Rect2(p - Vector2.ONE * LEBAR_RADAR * 0.5, Vector2.ONE * LEBAR_RADAR)
	var l := _vp2.get_child(0) as Lukisan
	l.di = r
	l.size = _vp2.size
	l.sk = _vp2.size.x / LEBAR_RADAR
	l.queue_redraw()
	_vp2.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var t := _vp
	_vp = _vp2
	_vp2 = t
	gambar = _vp.get_texture()
	wilayah = r
	_melukis = false

static func jarak_teks(m: float) -> String:
	return "%d m" % roundi(m) if m < 1000.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")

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
	if Denah.luas() and rute.size() > 2 and rute[-1].distance_to(tuju) < 1.0:
		# masih di jalurnya: cukup dipotong yang sudah dilewati, tidak dicari ulang
		var dekat := 13.0
		var di := -1
		var ttk := Vector2.ZERO
		for i in mini(24, rute.size() - 1):
			var q := Geometry2D.get_closest_point_to_segment(p, rute[i], rute[i + 1])
			if q.distance_to(p) < dekat:
				dekat = q.distance_to(p)
				di = i
				ttk = q
		if di >= 0:
			var sisa := PackedVector2Array([p, ttk])
			sisa.append_array(rute.slice(di + 1))
			rute = sisa
			jarak = Denah.panjang(rute)
			return
	rute = Denah.rute(p, tuju)
	jarak = Denah.panjang(rute)

var _gambar_t := 0.0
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
	_ikuti(p2(game.me.global_position))
	_nama_cek -= dt
	var n := _nama
	if _nama_cek <= 0.0:
		_nama_cek = 0.25
		n = Denah.nama_di(p2(game.me.global_position))
	if n != "" and n != _nama:
		_nama = n
		_nama_t = 4.2
	_nama_t = maxf(0.0, _nama_t - dt)
	_buka = move_toward(_buka, 1.0 if besar else 0.0, dt * (5.5 if besar else 8.0)) if not Settings.kurangi_gerak else (1.0 if besar else 0.0)
	if besar:
		_gerak_besar(dt)
	# HP yang berat di prosesor: peta kecil cukup 30 kali per detik
	_gambar_t += dt
	if not Rupa.hemat_cpu or _buka > 0.0 or _gambar_t > 0.03:
		_gambar_t = 0.0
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
			uv.append((_ke_dunia(q) - wilayah.position) / wilayah.size)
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
	for t in _tanda_radar():
		_blip(t, r, kk, a)
	if tuju != null:
		_blip({"di": tuju, "ikon": "", "warna": RUTE, "lekat": true, "besar": 1.0}, r, kk, a)
	var hd: Vector3 = game.badan_arah()
	var sd := Vector2(hd.x, hd.z).angle_to(_maju)
	draw_set_transform(_kaki, -sd, Vector2.ONE * kk)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7.5, 8), Vector2(0, 4), Vector2(-7.5, 8)]), Color(0, 0, 0, 0.5 * a))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -8.5), Vector2(6, 6.5), Vector2(0, 3), Vector2(-6, 6.5)]), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	var u_ := Vector2(0, -1).rotated(-_miring())
	var ut := _jepit(_kaki + Vector2(u_.dot(_kanan), -u_.dot(_maju)) * 900.0, r.grow(-9 * kk))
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

## Tanda di peta kecil disusun ulang delapan kali per detik saja: orang berjalan belum bergeser selebar satu titik.
var _tanda_ini := []
var _tanda_jam := -1.0
func _tanda_radar() -> Array:
	if absf(_clock - _tanda_jam) > 0.12:
		_tanda_ini = tanda()
		_tanda_jam = _clock
	return _tanda_ini

## Semua tanda di peta: tempat, orang yang punya urusan, dan misi.
func tanda() -> Array:
	var o := []
	if Denah.luas():
		var p := _tengah if besar else p2(game.me.global_position)
		var jauh := 1e9 if besar else 170.0
		for i in Daerah.aktif.tempat.size():
			var t: Array = Daerah.aktif.tempat[i]
			if p.distance_to(t[2]) < jauh:
				o.append({"di": t[2], "ikon": IKON_TEMPAT.get(t[0], "bendera"), "warna": Color("46708a"), "nama": t[1], "kunci": "d_%d" % i, "besar": 0.92})
	var rk: Array = game.rumahku()
	if not rk.is_empty():
		o.append({"di": rk[1], "ikon": "rumah", "warna": UTAMA, "tinta": Color("16202b"), "nama": "Rumahku", "kunci": "o_rumahku", "besar": 1.05, "lekat": besar})
	var tp = game.tumpangan
	if tp != null and tp.tahap in ["datang", "tunggu"]:
		o.append({"di": tp.di(), "ikon": tp.ikon(), "warna": UTAMA, "tinta": Color("16202b"), "nama": tp.teks(), "kunci": "o_tumpangan", "lekat": true, "denyut": true, "besar": 1.05})
	for t in Denah.TEMPAT:
		o.append({"di": t[3], "ikon": t[2], "warna": Color("5a6570"), "nama": "Rumah di Gang 27" if t[0] == "rumah" and not rk.is_empty() else t[1], "kunci": t[0], "besar": 0.92})
	for id in game.ramai.milik:
		var b = game.ramai.milik[id]
		if b.orang == null:
			var k: Dictionary = hud.Hidup.KENDARAAN[id]
			o.append({"di": p2(b.global_position), "ikon": k["ikon"], "warna": Color("2f74c0"), "nama": k["nama"] + " milikmu", "kunci": "m_" + id, "besar": 0.95})
	for p in game.orang:
		if p.jenis == "online" and p.hadir:
			o.append({"di": p2(p.global_position), "ikon": "", "huruf": p.nama.left(1).to_upper(), "warna": hud.ONLINE, "tinta": Color("16202b"), "nama": p.nama, "kunci": "ol_" + p.nama, "besar": 0.85})
		if not hud._penting(p):
			continue
		if game.misi != null or Perjalanan.misi().get("dari", "") == p.nama:
			o.append({"di": p2(p.global_position), "ikon": "", "huruf": "C", "warna": UTAMA, "tinta": Color("16202b"), "nama": game.misi.teks() if game.misi != null else "Cerita: " + String(Perjalanan.misi()["judul"]), "kunci": "o_" + p.nama, "lekat": true, "denyut": true, "besar": 1.12})
		elif game.tantangan.menunggu(p):
			var laga: bool = p.jenis == "kapten"
			o.append({"di": p2(p.global_position), "ikon": "", "huruf": "L" if laga else "M", "warna": game.tantangan.WARNA, "tinta": Color("0d1f1a"), "nama": game.tantangan.singkat(), "kunci": "o_" + p.nama, "lekat": game.tantangan.isi["warga"].size() > 0 or besar, "denyut": true, "besar": 1.08})
		elif p.jenis == "preman":
			o.append({"di": p2(p.global_position), "ikon": "kepal", "warna": MERAH, "nama": p.nama, "kunci": "o_" + p.nama, "lekat": game.me.global_position.distance_to(p.global_position) < 60.0})
		elif p.jenis == "penantang":
			o.append({"di": p2(p.global_position), "ikon": "main", "warna": UTAMA, "tinta": Color("16202b"), "nama": "Laga: " + String(Perjalanan.lawan()["nama"]), "kunci": "o_" + p.nama, "lekat": true, "denyut": true, "besar": 1.12})
		elif p.ujian == "":      # pelatih liga
			o.append({"di": p2(p.global_position), "ikon": "karier", "warna": Color("7a4fb5"), "nama": "Laga liga: " + p.nama, "kunci": "o_" + p.nama, "besar": 1.05})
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
	if not Denah.di_kampung(_tengah):
		_zum = 0.35
		_zum_ke = 0.5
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
	return bidang().get_center() + (p - _tengah).rotated(_miring()) * _px()

func _di_dunia(q: Vector2) -> Vector2:
	return _tengah + (q - bidang().get_center()).rotated(-_miring()) / _px()

## Peta besar diputar supaya utara yang sebenarnya di atas, sama dengan peta di HP; dunianya sendiri mengikuti Jalan Raya Gang 27.
func _miring() -> float:
	return Daerah.aktif.miring if Denah.luas() else 0.0

## Bagian dunia yang masuk layar peta besar.
func _terlihat() -> Rect2:
	var bd := bidang()
	var r := Rect2(_di_dunia(bd.position), Vector2.ZERO)
	for q in [bd.end, Vector2(bd.end.x, bd.position.y), Vector2(bd.position.x, bd.end.y)]:
		r = r.expand(_di_dunia(q))
	return r

## Sudut tulisan supaya tidak pernah terbalik.
static func _tegak(a: float) -> float:
	a = wrapf(a, -PI, PI)
	return a if absf(a) <= PI * 0.5 + 0.02 else a + PI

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
		_tengah += g.rotated(-_miring()) * dt * 90.0 / _zum
		_pilih = ""
	zum(1.0 + z * dt * 1.6)
	if _jari.is_empty():
		_tengah += _laju * dt
		_laju *= exp(-dt * 5.0)
	_zum = lerpf(_zum, _zum_ke, 1.0 - exp(-dt * 12.0))
	var b: Rect2 = Denah.batas() if Denah.luas() else Denah.GAMBAR.grow(-34.0)
	_tengah = _tengah.lerp(_tengah.clamp(b.position, b.end), 1.0 - exp(-dt * 14.0))
	if g != Vector2.ZERO:      # bidikan menempel pelan ke tanda yang dekat
		return
	if Pad.aktif:
		var t := _terdekat(_tengah, 5.0)
		if not t.is_empty():
			_tengah = _tengah.lerp(t["di"], 1.0 - exp(-dt * 6.0))

func zum(x: float) -> void:
	_zum_ke = clampf(_zum_ke * x, 150.0 / Daerah.aktif.kotak.size.y if Denah.luas() else 0.85, 5.0)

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
	var ke: Vector2 = t["di"] if not t.is_empty() else p.clamp(Denah.batas().position, Denah.batas().end)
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
			_zum_ke = maxf(_zum_ke, 2.4) if Denah.di_kampung(t["di"]) else clampf(_zum_ke, 0.3, 0.8)
			_pilih = k
			if not tuju_misi:
				pasang(t["di"], t["nama"])
				Suara.main("koin", 0.45, 1.3)

## Rumah di bawah penanda, kalau ada: [rumah, titik di depan pintunya, sudah jadi rumahku].
func _rumah_penanda() -> Array:
	if tuju == null or tuju_misi or not Denah.luas() or Denah.di_kampung(tuju, 2.0):
		return []
	var h: Array = Daerah.aktif.rumah_dekat(tuju)
	if h.is_empty():
		return []
	var rk: Array = game.rumahku()
	return [h, Daerah.aktif.depan(h)[0], not rk.is_empty() and (rk[0] as Vector2).distance_to(h[0]) < 0.6]

func _perintah(k: String) -> void:
	if k == "cari":
		game.buka_kecamatan()
		return
	if k in ["ojol", "taksi"]:
		_pesan(k)
		return
	var r := _rumah_penanda()
	if r.is_empty():
		if Pad.aktif or Settings.pc:
			hud.sentil("Pasang penanda di sebuah rumah dulu")
		return
	game.pilih_rumahku([] if r[2] else r[0])
	if not r[2]:
		pasang(game.rumahku()[1], "Rumahku")

## Ojol atau taksi ke penanda; kalau sudah dipesan, tombolnya membatalkan.
func _pesan(k: String) -> void:
	var tp = game.tumpangan
	if tp.jenis == k and tp.tahap in ["datang", "tunggu"]:
		tp.batal()
		hud.sentil("Dibatalkan")
		return
	if tuju == null:
		hud.sentil("Pasang penanda tujuan dulu")
		return
	var kenapa: String = tp.pesan(k, tuju, tuju_nama)
	if kenapa != "":
		hud.sentil(kenapa)
		return
	Suara.main("koin", 0.5, 1.2)
	game.tutup_peta()

## Benar kalau masukannya dipakai peta besar.
func masukan(e: InputEvent) -> bool:
	if not besar:
		return false
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A:
				tandai(_tengah)
			JOY_BUTTON_X:
				_perintah("rumahku")
			JOY_BUTTON_Y:
				_perintah("cari")
			JOY_BUTTON_LEFT_SHOULDER:
				_perintah("ojol")
			JOY_BUTTON_RIGHT_SHOULDER:
				_perintah("taksi")
			JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
				game.tutup_peta()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE, KEY_M:
				game.tutup_peta()
			KEY_ENTER, KEY_E, KEY_SPACE:
				tandai(_tengah)
			KEY_R:
				_perintah("rumahku")
			KEY_F:
				_perintah("cari")
			KEY_O:
				_perintah("ojol")
			KEY_T:
				_perintah("taksi")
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
			for k in _tombol:
				if (_tombol[k] as Rect2).grow(6.0 * hud.k()).has_point(e.position):
					_perintah(k)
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
			_tengah -= e.relative.rotated(-_miring()) * 0.5 / _px()
		else:
			_tengah -= e.relative.rotated(-_miring()) / _px()
			_laju = _laju.lerp(-e.velocity.rotated(-_miring()) / _px(), 0.5)
		_jari[e.index] = e.position
	return true

func _draw() -> void:
	if game == null or gambar == null:
		return
	if _buka < 1.0 and hud._papan == null:
		_radar()
	if _dasar != null:
		_dasar.visible = _buka > 0.01
	if _buka > 0.01:
		_gambar_besar()

func _gambar_besar() -> void:
	var kk: float = hud.k()
	var u := 1.0 - pow(1.0 - _buka, 3.0)
	var bd := bidang()
	var besarnya := lerpf(1.12, 1.0, u)
	draw_set_transform(bd.get_center() * (1.0 - besarnya), 0.0, Vector2.ONE * besarnya)
	if _dasar != null:
		_atur_dasar(bd, besarnya, u)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(TANAH.darkened(0.25), u))
		draw_texture_rect(gambar, Rect2(_di_layar(Denah.GAMBAR.position), Denah.GAMBAR.size * _px()), false, Color(1, 1, 1, u))
	if rute.size() > 1:
		var g := PackedVector2Array()
		for p in rute:
			g.append(_di_layar(p))
		draw_polyline(g, Color(0, 0, 0, 0.35 * u), 9.0 * kk, true)
		draw_polyline(g, Color(RUTE, u), 6.0 * kk, true)
	# nama jalan mengikuti arah jalannya
	if _zum > 1.5:
		var sudah := {}
		for j in Denah.jalan():
			if sudah.has(j[0]) or j[4] in ["kayu", "tanah"]:
				continue
			sudah[j[0]] = true
			var a: Vector2 = j[1]
			var b: Vector2 = j[2]
			var c := _di_layar(a.lerp(b, 0.5) if j[4] != "aspal" else Vector2(30, 52))
			draw_set_transform(c, _tegak((b - a).angle() + _miring()))
			hud.teks_tengah(self, j[0], Vector2.ZERO, int(clampf(float(j[3]) * _px() * 0.62, 10.0 * kk, 19.0 * kk)), Color(0.1, 0.13, 0.12, 0.85 * u), false)
		draw_set_transform(Vector2.ZERO)
	if Denah.luas():
		_nama_daerah(kk, u)
	var rapat := Denah.luas() and _px() < 1.6      # sedang melihat jauh: isi kampung cukup satu tanda
	var dekat := _terdekat(_tengah, 7.0) if Pad.aktif else {}
	var sudah_label := []
	for t in tanda():
		var p := _di_layar(t["di"])
		if not bd.grow(40.0 * kk).has_point(p) or rapat and not t.get("lekat", false) and t.get("kunci", "") != "rumah" and Denah.di_kampung(t["di"]):
			continue
		var j := 14.0 * kk * (0.72 if _px() < 0.35 else 1.0) * float(t.get("besar", 1.0)) * (1.18 if t.get("kunci", "") in [_pilih, dekat.get("kunci", "-")] else 1.0)
		_tanda(p, j, t, u)
		if _zum > 1.75 or t.get("lekat", false) or _px() > 0.55 and String(t.get("kunci", "")).begins_with("d_"):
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
	draw_set_transform(d, Vector2(0, -1).angle_to(Vector2(hd.x, hd.z)) + _miring(), Vector2.ONE * 1.5 * kk)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7.5, 8), Vector2(0, 4), Vector2(-7.5, 8)]), Color(0, 0, 0, 0.6 * u))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -8.5), Vector2(6, 6.5), Vector2(0, 3), Vector2(-6, 6.5)]), Color(1, 1, 1, u))
	draw_set_transform(Vector2.ZERO)
	if Pad.aktif or Settings.pc:      # bidikan di tengah
		var c := bd.get_center()
		for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + v * 7 * kk, c + v * 17 * kk, Color(1, 1, 1, 0.9 * u), 2.5 * kk, true)
	if Denah.luas() and String(Daerah.aktif.kepala.get("hak", "")) != "":      # syarat lisensi datanya: sumbernya terlihat di peta
		hud.teks_di(self, "Peta © kontributor OpenStreetMap, Microsoft, Google, lewat Overture Maps", Vector2(0, bd.end.y - 9 * kk), int(12 * kk), Color(1, 1, 1, 0.62 * u), bd.end.x - 12 * kk, HORIZONTAL_ALIGNMENT_RIGHT)
	_daftar(kk, u)

## Peta daerah digeser dan dibesarkan dari lukisan yang sudah jadi; dilukis ulang hanya kalau keluar dari tepinya atau skalanya jauh berubah.
func _atur_dasar(bd: Rect2, besarnya: float, u: float) -> void:
	var px := _px()
	var lihat := _terlihat()
	var perlu := _dasar.sk <= 0.0 or not _dasar.di.encloses(lihat.intersection(Daerah.aktif.kotak.grow(200.0))) or px / _dasar.sk > 1.5 or px / _dasar.sk < 0.66
	if perlu:
		_dasar.di = lihat.grow(maxf(lihat.size.x, lihat.size.y) * (0.3 if absf(sin(_miring() * 2.0)) < 0.3 else 0.12))
		_dasar.sk = px
		_dasar.size = _dasar.di.size * px
		_dasar.queue_redraw()
	var sk := px / _dasar.sk * besarnya
	_dasar.scale = Vector2.ONE * sk
	_dasar.rotation = _miring()
	_dasar.position = bd.get_center() * (1.0 - besarnya) + _di_layar(_dasar.di.position) * besarnya
	_dasar.modulate.a = u

func _nama_daerah(kk: float, u: float) -> void:
	var px := _px()
	var bd := bidang()
	if px < 1.3:
		for t in Daerah.aktif.desa:
			var p := _di_layar(t[1])
			if bd.has_point(p):
				hud.teks_tengah(self, String(t[0]).to_upper(), p, int((17.0 if px > 0.1 else 13.0) * kk), Color(1, 1, 1, 0.82 * u))
	if px < 0.45:
		return
	var lihat := _terlihat().grow(-40.0 / px)
	var sudah := {}
	for j in Daerah.aktif.jalan:
		var n: String = j["nama"]
		if n == "" or not lihat.intersects(j["kotak"]) or (j["kotak"] as Rect2).size.length() * px < 70.0 * kk:
			continue
		var t: PackedVector2Array = j["titik"]
		var k := t.size() / 2
		var c := t[k - 1].lerp(t[k], 0.5)
		if not lihat.has_point(c) or sudah.has(n) and (sudah[n] as Vector2).distance_to(c) * px < 420.0 * kk:
			continue
		sudah[n] = c
		var a := (t[k] - t[k - 1]).angle()
		draw_set_transform(_di_layar(c), _tegak(a + _miring()))
		hud.teks_tengah(self, n, Vector2.ZERO, int(13.0 * kk), Color(0.96, 0.95, 0.88, 0.95 * u))
	draw_set_transform(Vector2.ZERO)

## Daftar tempat di kanan; diketuk: petanya meluncur ke sana dan jalurnya dipasang.
func _daftar(kk: float, u: float) -> void:
	var bd := bidang()
	var x := bd.end.x + (1.0 - u) * 120 * kk
	draw_rect(Rect2(x, 0, size.x - x, size.y), Color(0.06, 0.08, 0.10, 0.94 * u))
	hud.teks_di(self, Daerah.aktif.nama if Denah.luas() else "Kampung Futsal 27", Vector2(x + 18 * kk, 40 * kk), int(21 * kk), Color(1, 1, 1, u))
	var isi := tanda()
	var aku := p2(game.me.global_position)
	var nilai := func(t: Dictionary) -> float:
		var d := 0.0 if t.get("lekat", false) else (1.0 if String(t.get("kunci", "")).begins_with("o_") else 2.0)
		return d + (aku.distance_to(t["di"]) * 1e-5 if Denah.luas() else 0.0)
	isi.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return nilai.call(a) < nilai.call(b))
	if Denah.luas():      # se-kecamatan terlalu banyak untuk satu daftar: yang terdekat saja, sisanya di peta
		isi = isi.slice(0, 18)
	_baris.clear()
	_tombol.clear()
	var tg := minf(37.0 * kk, (size.y - 118 * kk) / maxf(1.0, isi.size()))
	var y := 60.0 * kk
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
		hud.teks_di(self, jarak_teks(aku.distance_to(t["di"])), r.position + Vector2(0, tg * 0.5 + 5 * kk), int(13 * kk), Color(1, 1, 1, 0.6 * u), r.size.x - 8 * kk, HORIZONTAL_ALIGNMENT_RIGHT)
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
		hud.teks_di(self, jarak_teks(jarak), L.position + Vector2(0, 31 * kk), int(17 * kk), Color(1, 1, 1, 0.75 * u), L.size.x - 14 * kk, HORIZONTAL_ALIGNMENT_RIGHT)
		var atas := L.position.y - 60 * kk
		var tp = game.tumpangan
		if Denah.luas() and tp != null and not tuju_misi or tp != null and tp.tahap in ["datang", "tunggu"]:
			var sela := 48.0 * kk if Pad.aktif or Settings.pc else 10.0 * kk
			var x0 := 16.0 * kk
			for j in ["ojol", "taksi"]:
				var pesanan: bool = tp.jenis == j and tp.tahap in ["datang", "tunggu"]
				var tulis := "Batalkan %s" % j if pesanan else ("Antar ke sini" if tp.menumpang() and tp.jenis == j else "%s, %d koin" % [String(tp.JENIS[j][0]), tp.harga(j, tuju)])
				if tp.jenis != "" and tp.jenis != j and tp.jenis != "angkot":
					continue
				_kapsul(j, tp.JENIS[j][4], tulis, Rect2(x0, atas, 186 * kk, 50 * kk), kk, u, not pesanan, ["LB" if j == "ojol" else "RB", "O" if j == "ojol" else "T"])
				x0 += 186.0 * kk + sela
			atas -= 60.0 * kk
		var rp := _rumah_penanda()
		if not rp.is_empty():
			_kapsul("rumahku", "rumah", "Batalkan rumahku" if rp[2] else "Jadikan rumahku", Rect2(16 * kk, atas, 250 * kk, 50 * kk), kk, u, false, ["X", "R"])
	if Denah.luas():
		_kapsul("cari", "cari", "Kecamatan lain", Rect2(16 * kk, 16 * kk, 230 * kk, 48 * kk), kk, u, false, ["Y", "F"])

## Tombol kapsul di atas peta. h: tombol stik dan huruf papan ketiknya.
func _kapsul(k: String, ikon: String, t: String, r: Rect2, kk: float, u: float, emas: bool, h: Array) -> void:
	_tombol[k] = r
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UTAMA, 0.96 * u) if emas else Color(0.06, 0.08, 0.10, 0.9 * u)
	sb.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(sb, r)
	var w := Color("16202b") if emas else Color.WHITE
	Ikon.draw(self, ikon, r.position + Vector2(27 * kk, r.size.y * 0.5), 25 * kk, Color(w, u))
	hud.teks_di(self, t, r.position + Vector2(50 * kk, r.size.y * 0.5 + 6.5 * kk), int(18 * kk), Color(w, u), -1.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	var c := r.position + Vector2(r.size.x + 22 * kk, r.size.y * 0.5)
	if Pad.aktif:
		Pad.lambang(self, h[0], c, 14 * kk)
	elif Settings.pc:
		hud.teks_tengah(self, h[1], c + Vector2(0, 5) * kk, int(18 * kk), Color(1, 1, 1, u))
