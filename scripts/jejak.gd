extends MeshInstance3D
## Garis cahaya tipis di belakang bola yang melaju, dan gelombang saat bola menghantam papan pinggir.
## Hanya melihat posisi bola, jadi di tablet tamu pun tampil sama tanpa kiriman tambahan.
const Efek = preload("res://scripts/fx.gd")
const LAMA := 0.24
const Barang = preload("res://scripts/layar/barang.gd")
const Toko = preload("res://scripts/toko.gd")

var m
var _titik := []      # [waktu, posisi]
var _t := 0.0
var _kuat := 0.0
var _vz := 0.0

func _ready() -> void:
	mesh = ImmediateMesh.new()
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 30.0
	var b := StandardMaterial3D.new()
	b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	b.vertex_color_use_as_albedo = true
	b.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = b

func langkah(dt: float) -> void:
	_t += dt
	var p: Vector3 = m._pos(m.ball)
	var v: Vector3 = m.ball.kecepatan()
	if absf(p.z) > m.HZ + 1.3 and _vz * v.z < 0.0 and absf(_vz) > 2.5:
		Efek.gelombang(m, p, Color(0.5, 0.9, 1.0), 1.1)
	_vz = v.z
	if not _titik.is_empty() and p.distance_to(_titik[-1][1]) > 2.0:
		_titik.clear()       # bola dipindah, bukan melaju
	_titik.append([_t, p])
	while _t - float(_titik[0][0]) > LAMA:
		_titik.remove_at(0)
	_kuat = move_toward(_kuat, 1.0 if m.ball.holder == null and v.length() > 7.0 else 0.0, dt * 7.0)
	var im: ImmediateMesh = mesh
	im.clear_surfaces()
	if _kuat < 0.02 or _titik.size() < 3 or m.cam == null:
		return
	var corak := Toko.pakai("jejak")
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _titik.size():
		var q: Vector3 = _titik[i][1]
		var arah: Vector3 = (_titik[mini(i + 1, _titik.size() - 1)][1] - _titik[maxi(i - 1, 0)][1])
		var u := 1.0 - (_t - float(_titik[i][0])) / LAMA
		var lebar := arah.cross(m.cam.global_position - q).normalized() * (0.075 if corak == 0 else 0.10) * u
		var col := Color(Barang.warna_jejak(corak, 1.0 - u), (0.5 if corak == 0 else 0.75) * u * u * _kuat)
		im.surface_set_color(col)
		im.surface_add_vertex(q + lebar)
		im.surface_set_color(col)
		im.surface_add_vertex(q - lebar)
	im.surface_end()
