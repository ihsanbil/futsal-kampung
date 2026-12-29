extends TextureRect
## Panggung 3D kecil untuk kartu dan bungkusnya: kamera sungguhan, jadi kartu yang berputar punya perspektif dan kena cahaya.
## Semua benda digerakkan pegas. Tujuannya boleh berubah kapan saja (dilewati, diketuk, digeser) tanpa gerakan patah.
## Letaknya memakai titik rancangan yang sama dengan layar 2D di sekitarnya.

const Kartu = preload("res://scripts/kartu_pemain.gd")
const Foto = preload("res://scripts/foto_kartu.gd")
const BUNGKUS := preload("res://assets/kartu/bungkus.webp")
const SH_KARTU := preload("res://shaders/kartu3d.gdshader")
const SH_BUNGKUS := preload("res://shaders/bungkus3d.gdshader")
const F := 100.0              # titik rancangan dalam satu satuan 3D
const FOV := 26.0
const SOBEK := 0.082          # letak robekan, bagian dari tinggi bungkus

var luas := Vector2(1280, 720)
var benda: Array[Benda] = []
var kamera: Camera3D
var _vp: SubViewport
var hidup := false            # digerakkan sendiri tiap bingkai (pajangan toko, kartu dari dekat)
var _hentak := 0.0            # kamera terdorong mundur saat kartu istimewa terbuka
var _v_hentak := 0.0

func siapkan(p_luas: Vector2) -> void:
	luas = p_luas
	size = luas
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = m
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X if Settings.grafis > 0 else Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	kamera = Camera3D.new()
	kamera.fov = FOV
	kamera.near = 0.5
	kamera.far = 80.0
	_vp.add_child(kamera)
	kamera.position.z = jauh()
	texture = _vp.get_texture()

## Pajangan berhenti digambar saat tergulir keluar layar atau tertutup.
func _process(dt: float) -> void:
	if not hidup:
		return
	var tampak := is_visible_in_tree() and get_global_rect().intersects(get_viewport_rect())
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if tampak else SubViewport.UPDATE_DISABLED
	if tampak:
		maju(minf(dt, 0.05))

func jauh() -> float:
	return luas.y * 0.5 / F / tan(deg_to_rad(FOV * 0.5))

func _skala() -> float:
	var s := absf(get_viewport().get_final_transform().get_scale().y) if is_inside_tree() else 1.0
	return clampf(s, 0.5, 2.0 if Settings.grafis > 0 else 1.0)

## Titik di layar rancangan menjadi letak 3D pada bidang kartu.
func titik(p: Vector2, z := 0.0) -> Vector3:
	return Vector3((p.x - luas.x * 0.5) / F, (luas.y * 0.5 - p.y) / F, z)

## Letak 3D menjadi titik di layar rancangan.
func di_layar(p: Vector3) -> Vector2:
	var d := kamera.position.z
	var k := d / maxf(0.1, d - p.z)
	return Vector2(p.x * k * F + luas.x * 0.5, luas.y * 0.5 - p.y * k * F)

func hentak(kuat: float) -> void:
	if not Settings.kurangi_gerak:
		_v_hentak += kuat

func maju(dt: float) -> void:
	var uk := Vector2i((luas * _skala()).round())
	if _vp.size != uk:
		_vp.size = uk
	for b in benda:
		b.maju(dt)
	var n := maxi(1, ceili(dt * 240.0))
	for i in n:
		_v_hentak += (-_hentak * 190.0 - _v_hentak * 17.0) * dt / n
		_hentak += _v_hentak * dt / n
	kamera.position.z = jauh() + _hentak

func _taruh(b: Benda) -> void:
	_vp.add_child(b)
	benda.append(b)

func buat_bungkus(tinggi: float) -> Bungkus:
	var b := Bungkus.new()
	b.siapkan(tinggi / F)
	_taruh(b)
	return b

func buat_kartu(item: Dictionary, tinggi: float, ringkas: bool, dimiliki := true, perbesar := 1.0) -> Kartu3D:
	var k := Kartu3D.new()
	k.siapkan(item, tinggi / F, ringkas, dimiliki, clampf(tinggi * _skala() * 1.3 * perbesar, 240.0, 1200.0))
	_taruh(k)
	return k

## Benda berpegas: letak, putaran, dan besarnya mengejar tujuan dengan kecepatan yang selalu bersambung.
class Benda extends Node3D:
	var tuju := Vector3.ZERO
	var putar := Vector3.ZERO
	var besar := 1.0
	var kenyal := 1.7         # getaran per detik; makin besar makin sigap
	var redam := 0.82         # di bawah 1 sedikit melewati tujuan lalu kembali
	var kenyal_putar := 1.5
	var redam_putar := 0.72
	var ayun := 0.0           # seberapa hidup saat diam
	var fase := 0.0
	var jatuh := Vector3.ZERO # bukan nol: lepas dari pegas dan jatuh
	var letak := Vector3.ZERO
	var laju := Vector3.ZERO
	var sudut := Vector3.ZERO
	var laju_sudut := Vector3.ZERO
	var _besar := 1.0
	var _laju_besar := 0.0
	var _ayun := 0.0
	var _jam := 0.0

	func lompat() -> void:
		letak = tuju
		sudut = putar
		_besar = besar
		laju = Vector3.ZERO
		laju_sudut = Vector3.ZERO
		_laju_besar = 0.0

	func maju(dt: float) -> void:
		var diam := Settings.kurangi_gerak
		if diam and jatuh == Vector3.ZERO:
			lompat()
		var n := maxi(1, ceili(dt * 240.0))
		var h := dt / n
		var w := TAU * kenyal
		var u := TAU * kenyal_putar
		for i in n:
			if jatuh != Vector3.ZERO:
				laju += jatuh * h
			else:
				laju += ((tuju - letak) * w * w - laju * 2.0 * redam * w) * h
				laju_sudut += ((putar - sudut) * u * u - laju_sudut * 2.0 * redam_putar * u) * h
			letak += laju * h
			sudut += laju_sudut * h
			_laju_besar += ((besar - _besar) * w * w - _laju_besar * 2.0 * redam * w) * h
			_besar += _laju_besar * h
		_jam += dt
		_ayun = lerpf(_ayun, 0.0 if diam else ayun, 1.0 - exp(-dt * 2.6))
		var j := _jam
		position = letak + Vector3(sin(j * 0.83 + fase) * 0.025, sin(j * 1.21 + fase * 1.7) * 0.045, sin(j * 0.61 + fase) * 0.05) * _ayun
		rotation = sudut + Vector3(sin(j * 0.97 + fase * 1.3) * 0.055, sin(j * 0.74 + fase) * 0.13, sin(j * 0.57 + fase * 0.7) * 0.014) * _ayun
		scale = Vector3.ONE * maxf(0.001, _besar)
		_tampil(dt)

	func _tampil(_dt: float) -> void:
		pass

class Kartu3D extends Benda:
	var item := {}
	var tinggi := 5.0
	var terbuka := false      # mukanya sudah menghadap pemain
	signal terlihat           # tepat saat kartunya melewati tegak dan mukanya mulai tampak
	var _isi: SubViewport
	var _kartu: Kartu
	var _muka: ShaderMaterial
	var _sisi: Array[MeshInstance3D] = []
	var _nyala := 0.0

	func siapkan(p_item: Dictionary, t: float, ringkas: bool, dimiliki: bool, piksel: float) -> void:
		item = p_item
		tinggi = t
		var uk := Vector2(t / Kartu.RASIO, t)
		var tk := String(item.get("tingkat", "biasa"))
		var warna: Color = Kartu.RUPA.get(tk, Kartu.RUPA["biasa"])[4]
		for i in 2:
			var vp := SubViewport.new()
			vp.disable_3d = true
			vp.size = Vector2i((Vector2(piksel / Kartu.RASIO, piksel) * (1.0 if i == 0 else 0.7)).round())
			if RenderingServer.get_current_rendering_method() != "gl_compatibility":
				vp.msaa_2d = Viewport.MSAA_4X
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			add_child(vp)
			var dasar := ColorRect.new()       # sudut kartu diisi warna tepinya; bentuk bulatnya urusan shader
			dasar.color = warna if i == 0 else Color("4fb8dd")
			dasar.size = Vector2(vp.size)
			vp.add_child(dasar)
			var k := Kartu.new()
			k.tetap = true
			k.atur(item, dimiliki, ringkas)
			k.size = Vector2(vp.size)
			if i == 0:
				_isi = vp
				_kartu = k
				k.pasang_foto(Foto.siap(item))
			else:
				k.terbalik = true
			vp.add_child(k)
			var q := QuadMesh.new()
			q.size = uk
			var m := ShaderMaterial.new()
			m.shader = SH_KARTU
			m.set_shader_parameter("gambar", vp.get_texture())
			m.set_shader_parameter("warna", warna if i == 0 else Color("9fe4ff"))
			m.set_shader_parameter("foil", {"legenda": 0.9, "epik": 0.75, "langka": 0.5}.get(tk, 0.32) if i == 0 else 0.28)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = m
			mi.position.z = 0.004 if i == 0 else -0.004
			mi.rotation.y = 0.0 if i == 0 else PI
			add_child(mi)
			_sisi.append(mi)
			if i == 0:
				_muka = m

	## Mulai dari punggungnya.
	func tutup() -> void:
		putar.y = PI
		sudut.y = PI

	func buka() -> void:
		putar.y = 0.0

	func kilat(kuat: float) -> void:
		_nyala = maxf(_nyala, kuat)

	func _tampil(dt: float) -> void:
		for mi in _sisi:
			mi.sorting_offset = position.z * 8.0      # yang lebih dekat ke kamera selalu di atas, walau di tepi layar
		if _kartu != null and not _kartu.punya_foto():
			var f := Foto.siap(item)
			if f != null:
				_kartu.pasang_foto(f)
				_isi.render_target_update_mode = SubViewport.UPDATE_ONCE
		if _nyala > 0.0:
			_nyala = maxf(0.0, _nyala - dt * (0.6 + _nyala * 3.2))
			_muka.set_shader_parameter("nyala", _nyala)
		if not terbuka and cos(sudut.y) > 0.0:
			terbuka = true
			terlihat.emit()

class Bungkus extends Benda:
	var ukuran := Vector2(3.4, 4.75)
	var robek := 0.0          # yang tampak
	var tarik := 0.0          # yang diminta jari
	var arah := 1.0
	var mulut := 0.0
	var isyarat := 0.0
	var bocor := 0.0
	var warna := Color.WHITE
	var lepas := false
	var _strip: MeshInstance3D
	var _strip_laju := Vector3.ZERO
	var _strip_putar := Vector3.ZERO
	var _bahan: Array[ShaderMaterial] = []
	var _m := 0.0
	var _i := 0.0
	var _b := 0.0

	func siapkan(t: float) -> void:
		ukuran = Vector2(t * BUNGKUS.get_width() / BUNGKUS.get_height(), t)
		for i in 3:
			var p := PlaneMesh.new()
			p.orientation = PlaneMesh.FACE_Z
			p.size = ukuran
			p.subdivide_width = 26 if i < 2 else 90
			p.subdivide_depth = 34 if i < 2 else 2
			p.custom_aabb = AABB(Vector3(-ukuran.x, -ukuran.y, -2.0), Vector3(ukuran.x * 2.0, ukuran.y * 2.0, 4.0))
			var m := ShaderMaterial.new()
			m.shader = SH_BUNGKUS
			m.set_shader_parameter("gambar", BUNGKUS)
			m.set_shader_parameter("bagian", i)
			m.set_shader_parameter("ukuran", ukuran)
			m.set_shader_parameter("sobek", SOBEK)
			_bahan.append(m)
			var mi := MeshInstance3D.new()
			mi.mesh = p
			mi.material_override = m
			add_child(mi)
			if i == 2:
				_strip = mi

	## Strip atasnya putus dan terlempar.
	func putus() -> void:
		if lepas:
			return
		lepas = true
		tarik = 1.0
		_strip_laju = Vector3(arah * 2.6, 4.6, 1.5)
		_strip_putar = Vector3(-2.4, arah * 1.6, -arah * 3.4)

	func _tampil(dt: float) -> void:
		robek = lerpf(robek, tarik, 1.0 - exp(-dt * 20.0))
		_m = lerpf(_m, mulut, 1.0 - exp(-dt * 9.0))
		_i = lerpf(_i, isyarat, 1.0 - exp(-dt * 7.0))
		_b = lerpf(_b, bocor, 1.0 - exp(-dt * 9.0))
		if lepas and _strip.visible:
			_strip_laju += Vector3(-_strip_laju.x * 1.2, -11.0, 0.0) * dt
			_strip.position += _strip_laju * dt
			_strip.rotation += _strip_putar * dt
			if _strip.position.y < -12.0:
				_strip.visible = false
		for m in _bahan:
			m.set_shader_parameter("robek", robek)
			m.set_shader_parameter("arah", arah)
			m.set_shader_parameter("mulut", _m)
			m.set_shader_parameter("isyarat", _i)
			m.set_shader_parameter("bocor", _b)
			m.set_shader_parameter("warna", warna)
