extends MeshInstance3D
## Cap kaki panda yang ditinggalkan bola panda saat menggelinding di lantai.
## Hanya melihat posisi bola, jadi di tablet tamu mabar pun tampil sama tanpa kiriman tambahan.
## Jumlahnya dibatasi dan cap memudar sendiri; hemat CPU membuat cap lebih jarang dan lebih sedikit.
const Rupa = preload("res://scripts/rupa.gd")
const LAMA := 6.0            # detik sampai cap hilang
const MAKS := 90
const MAKS_HEMAT := 30
const JARAK := 0.45          # meter gelindingan antar cap
const JARAK_HEMAT := 0.9
const UKURAN := 0.26         # lebar cap dalam meter

var m = null                 # laga, untuk bola dan keadaannya
var _cap := []               # [waktu lahir, posisi, arah Vector2, sisi -1/1]
var _t := 0.0
var _terakhir := Vector3.INF
var _sisi := 1
static var _tekstur: ImageTexture = null

func _ready() -> void:
	mesh = ImmediateMesh.new()
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 30.0
	var b := StandardMaterial3D.new()
	b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	b.vertex_color_use_as_albedo = true
	b.albedo_texture = _gambar_cap()
	b.cull_mode = BaseMaterial3D.CULL_DISABLED
	b.render_priority = 1
	material_override = b

## Gambar cap kaki digambar sendiri: bantalan utama dan empat jari, tepi lunak.
static func _gambar_cap() -> ImageTexture:
	if _tekstur != null:
		return _tekstur
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var bagian := [[64.0, 86.0, 31.0, 25.0], [26.0, 46.0, 11.0, 16.0], [49.0, 31.0, 12.0, 17.0], [79.0, 31.0, 12.0, 17.0], [102.0, 46.0, 11.0, 16.0]]
	for y in 128:
		for x in 128:
			var a := 0.0
			for b in bagian:
				var d := sqrt(pow((x - b[0]) / b[2], 2.0) + pow((y - b[1]) / b[3], 2.0))
				a = maxf(a, clampf((1.08 - d) / 0.18, 0.0, 1.0))
			im.set_pixel(x, y, Color(0.07, 0.06, 0.08, a))
	im.generate_mipmaps()
	_tekstur = ImageTexture.create_from_image(im)
	return _tekstur

func jumlah() -> int:
	return _cap.size()

func bersihkan() -> void:
	_cap.clear()
	_terakhir = Vector3.INF
	_gambar()

func langkah(dt: float) -> void:
	_t += dt
	while not _cap.is_empty() and _t - float(_cap[0][0]) > LAMA:
		_cap.remove_at(0)
	if m != null and m.ball != null and Settings.cap_panda and m.ball.panda() and String(m.state) != "ulang":
		_stempel(m.ball.global_position)
	var maks := MAKS_HEMAT if Rupa.hemat_cpu else MAKS
	while _cap.size() > maks:
		_cap.remove_at(0)
	_gambar()

func _stempel(p: Vector3) -> void:
	if p.y > 0.16:
		_terakhir = Vector3.INF      # bola melayang: cap berikutnya mulai dari tempat mendarat
		return
	if _terakhir == Vector3.INF:
		_terakhir = p
		return
	var geser := Vector2(p.x - _terakhir.x, p.z - _terakhir.z)
	if geser.length() > 2.0:
		_terakhir = p      # bola dipindah, bukan menggelinding
		return
	var jarak := JARAK_HEMAT if Rupa.hemat_cpu else JARAK
	while geser.length() >= jarak:
		var arah := geser.normalized()
		_terakhir += Vector3(arah.x, 0, arah.y) * jarak
		_sisi = -_sisi
		_cap.append([_t, _terakhir, arah, _sisi])
		geser = Vector2(p.x - _terakhir.x, p.z - _terakhir.z)

func _gambar() -> void:
	var im: ImmediateMesh = mesh
	im.clear_surfaces()
	if _cap.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in _cap:
		var umur := clampf((_t - float(c[0])) / LAMA, 0.0, 1.0)
		var col := Color(1, 1, 1, 0.55 * (1.0 - umur) * (1.0 - umur))
		var arah: Vector2 = c[2]
		var kanan := Vector2(-arah.y, arah.x)
		var tengah: Vector3 = c[1] + Vector3(kanan.x, 0, kanan.y) * (0.09 * int(c[3]))
		var f := Vector3(arah.x, 0, arah.y) * UKURAN * 0.5
		var r := Vector3(kanan.x, 0, kanan.y) * UKURAN * 0.5
		var sudut := [[tengah - r - f, Vector2(0, 1)], [tengah + r - f, Vector2(1, 1)], [tengah + r + f, Vector2(1, 0)],
			[tengah - r - f, Vector2(0, 1)], [tengah + r + f, Vector2(1, 0)], [tengah - r + f, Vector2(0, 0)]]
		for s in sudut:
			im.surface_set_color(col)
			im.surface_set_uv(s[1])
			var v: Vector3 = s[0]
			im.surface_add_vertex(Vector3(v.x, 0.012, v.z))
	im.surface_end()
