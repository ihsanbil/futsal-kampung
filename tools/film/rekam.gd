extends Node
## Merekam laga sungguhan untuk trailer: gambar, kedalaman tiap piksel, dan letak kamera, supaya susun.py bisa
## mengubah dunianya jadi garis, menyapunya dengan cincin, dan menempelkan kotak pelacak.
## Lingkungan: KE folder, NASKAH berkas .gd berisi siap(m, cam) dan langkah(m, i, cam), LAPANGAN, BENIH, GOCEK,
## MULAI bingkai laga (60 per detik) untuk gambar ke-0, DARI..SAMPAI gambar yang dibuat, MURAH=1 pratinjau cepat.
const Match = preload("res://scripts/match.gd")
const Joki = preload("res://tools/film/joki.gd")
const DALAM := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D dari;
layout(r32f, set = 0, binding = 1) uniform restrict writeonly image2D ke;
void main() { ivec2 p = ivec2(gl_GlobalInvocationID.xy); if (all(lessThan(p, imageSize(ke)))) imageStore(ke, p, vec4(texelFetch(dari, p, 0).r)); }
"""
var ke := OS.get_environment("KE")
var dalam: Dalam

func angka(n: String, asal: int) -> int:
	return int(OS.get_environment(n)) if OS.has_environment(n) else asal

## Menyalin kedalaman sesudah gambar jadi: 0 jauh, 1 dekat.
class Dalam extends CompositorEffect:
	var isi := PackedByteArray()
	var ukuran := Vector2i.ZERO
	var _rd: RenderingDevice
	var _sh: RID
	var _pipa: RID
	var _sampel: RID
	var _tujuan: RID
	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
		RenderingServer.call_on_render_thread(_siap)
	func _siap() -> void:
		_rd = RenderingServer.get_rendering_device()
		var s := RDShaderSource.new()
		s.source_compute = DALAM
		_sh = _rd.shader_create_from_spirv(_rd.shader_compile_spirv_from_source(s))
		_pipa = _rd.compute_pipeline_create(_sh)
		_sampel = _rd.sampler_create(RDSamplerState.new())
	func _render_callback(_jenis: int, data: RenderData) -> void:
		var b := data.get_render_scene_buffers() as RenderSceneBuffersRD
		if b == null or isi.size() > 0:
			return
		if ukuran != b.get_internal_size():
			ukuran = b.get_internal_size()
			var f := RDTextureFormat.new()
			f.width = ukuran.x
			f.height = ukuran.y
			f.format = RenderingDevice.DATA_FORMAT_R32_SFLOAT
			f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
			_tujuan = _rd.texture_create(f, RDTextureView.new())
		var a := RDUniform.new()
		a.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		a.binding = 0
		a.add_id(_sampel)
		a.add_id(b.get_depth_layer(0))
		var c := RDUniform.new()
		c.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		c.binding = 1
		c.add_id(_tujuan)
		var l := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(l, _pipa)
		_rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(_sh, 0, [a, c]), 0)
		_rd.compute_list_dispatch(l, (ukuran.x + 7) / 8, (ukuran.y + 7) / 8, 1)
		_rd.compute_list_end()
		isi = _rd.texture_get_data(_tujuan, 0)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ke)
	seed(angka("BENIH", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var murah := angka("MURAH", 0) == 1
	Settings.pilih_grafis(3)
	Settings.otomatis = false
	Settings.show_fps = false
	Settings.komentar = false
	Settings.level = 0
	var vp := get_viewport()
	vp.disable_3d = true
	RenderingServer.render_loop_enabled = false
	var naskah = load(OS.get_environment("NASKAH")).new()
	var m = Match.new({"mode": "laga", "lapangan": OS.get_environment("LAPANGAN"), "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	m.rng.seed = angka("BENIH", 1)
	var joki = Joki.new(m)
	if OS.has_environment("GOCEK"):
		joki.gocekan = Array(OS.get_environment("GOCEK").split("+"))
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED if murah else Viewport.ANISOTROPY_4X
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.far = 420.0
	add_child(cam)
	# kedalaman diambil dari jendela kedua tanpa perata tepi, karena yang diratakan tidak bisa dibaca
	var sv := SubViewport.new()
	sv.size = vp.get_visible_rect().size if false else DisplayServer.window_get_size()
	sv.world_3d = vp.find_world_3d()
	sv.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	sv.positional_shadow_atlas_size = 0
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var cd := Camera3D.new()
	cd.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cd.far = cam.far
	sv.add_child(cd)
	dalam = Dalam.new()
	var k := Compositor.new()
	k.compositor_effects = [dalam]
	cd.compositor = k
	naskah.siap(m, cam)
	var mulai := angka("MULAI", 0)
	var dari := angka("DARI", 0)
	var sampai := angka("SAMPAI", 1)
	var tiap := angka("TIAP", 2)
	var catatan := {}
	print("SIAP ", Time.get_ticks_msec())
	for i in mulai + sampai * tiap:
		await get_tree().process_frame
		joki.langkah()
		var hidup: bool = naskah.langkah(m, i - mulai, cam)
		m.hud.visible = hidup
		cam.make_current()
		if i < mulai - 1 or (i - mulai) % tiap != 0 or i < mulai:
			continue
		var no := (i - mulai) / tiap
		var t := cam.global_transform
		catatan[no] = {"b": [t.basis.x, t.basis.y, t.basis.z, t.origin].map(func(v: Vector3) -> Array: return [v.x, v.y, v.z]), "fov": cam.fov, "near": cam.near, "far": cam.far,
			"bola": [m.ball.global_position.x, m.ball.global_position.y, m.ball.global_position.z], "laju": m.ball.linear_velocity.length() if m.ball.holder == null else m.ball.holder.velocity.length(),
			"orang": m.semua.map(func(p) -> Array: return [p.global_position.x, p.global_position.y, p.global_position.z]), "pegang": m.semua.find(m.ball.holder), "skor": m.score.duplicate(), "tahap": m.state}
		if no < dari:
			continue
		cd.global_transform = t
		cd.fov = cam.fov
		cd.near = cam.near
		if no == dari:
			print("MULAI ", Time.get_ticks_msec())
		vp.disable_3d = false
		RenderingServer.render_loop_enabled = true
		if no == dari:      # bayangan dan pantulan butuh beberapa gambar sebelum mantap
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
		dalam.isi = PackedByteArray()
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		vp.disable_3d = true
		var g := vp.get_texture().get_image()
		g.convert(Image.FORMAT_RGB8)
		var f := FileAccess.open("%s/%04d.rgb" % [ke, no], FileAccess.WRITE)
		f.store_buffer(g.get_data())
		f = FileAccess.open("%s/%04d.dep" % [ke, no], FileAccess.WRITE)
		f.store_buffer(dalam.isi)
		catatan["ukuran"] = [g.get_width(), g.get_height(), dalam.ukuran.x, dalam.ukuran.y]
		if (no - dari) % 10 == 0:
			print("GBR ", no, " ", Time.get_ticks_msec(), " ", dalam.isi.size())
	catatan["nama"] = m.semua.map(func(p) -> String: return p.nama)
	catatan["tombol"] = joki.catatan
	var c := FileAccess.open("%s/jalan-%04d.json" % [ke, dari], FileAccess.WRITE)
	c.store_string(JSON.stringify(catatan))
	c = null
	get_tree().quit()
