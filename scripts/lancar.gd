extends RefCounted
## Menjaga laga tetap lancar di HP apa pun.
##
## 1. Gambar 3D tidak pernah lebih rapat dari PETAK baris: di layar HP selebihnya tidak terlihat, tetapi bebannya
##    berlipat. Tulisan dan tombol tetap setajam layarnya.
## 2. Kalau fps turun, resolusi 3D dikecilkan setapak demi setapak. Satu langkah saja sering tidak terlihat hasilnya
##    karena layar menunggu ketukan 60 Hz, jadi baru dinilai setelah sampai langkah terkecil.
## 3. Kalau masih berat, hiasan dimatikan berurutan (HEMAT). Hasilnya disimpan untuk laga berikutnya.

const PETAK := 900.0
const TERKECIL := 0.6     # bagian dari resolusi teratas
const HEMAT := 3
var skala := 1.0          # yang dipakai sekarang, terhadap resolusi layar
var hemat := 0            # 0 penuh, 1 tanpa penghalus tepi, 2 bayangan sederhana, 3 tanpa rona dan kilau
var atas := 1.0
var _vp: Viewport
var _t := -2.0            # dua detik pertama tidak dihitung, masih memuat
var _n := 0
var _awal := 0.0          # lama bingkai sebelum resolusi mulai diturunkan
var _mentok := false      # mengecilkan gambar tidak menolong: yang berat prosesornya
var skrip := 0.0          # ms per bingkai, untuk layar fps
var fisika := 0.0
var gpu := 0.0

## Resolusi 3D teratas untuk layar ini; tinggi = sisi pendek layar dalam piksel.
static func batas(tinggi := 0.0) -> float:
	var layar := tinggi if tinggi > 0.0 else float(mini(DisplayServer.window_get_size().x, DisplayServer.window_get_size().y))
	var padat := PETAK if Settings.quality > 0 and RenderingServer.get_current_rendering_method() != "gl_compatibility" else 720.0      # HP yang memakai OpenGL biasanya yang lemah
	return clampf(padat / maxf(layar, 1.0), 0.4, 1.0)

func _init(vp: Viewport, tinggi := 0.0) -> void:
	_vp = vp
	atas = batas(tinggi)
	skala = atas * clampf(Settings.skala_3d, TERKECIL, 1.0)
	_vp.scaling_3d_scale = skala
	hemat = clampi(Settings.hemat, 0, HEMAT)
	# pemain di kejauhan memakai jaring yang lebih sederhana
	_vp.mesh_lod_threshold = 2.0 if Settings.quality > 0 else 4.0
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)

## Dipanggil sekali sesudah lapangan jadi, dan tiap kali tingkat hemat naik.
func pasang() -> void:
	_vp.msaa_3d = Viewport.MSAA_DISABLED if hemat >= 1 else Viewport.MSAA_2X
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if hemat >= 2 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	RenderingServer.directional_shadow_atlas_set_size(1024 if hemat >= 2 else 2048, true)
	if hemat >= 2:
		_vp.mesh_lod_threshold = 4.0
	var dunia := _vp.find_world_3d()
	if hemat >= 3 and dunia != null and dunia.environment != null:
		dunia.environment.adjustment_enabled = false
		dunia.environment.glow_enabled = false

func langkah(dt_nyata: float) -> void:
	_t += dt_nyata
	if _t < 0.0:
		return
	_n += 1
	if _t < 1.2:
		return
	var rata := _t / _n
	_t = 0.0
	_n = 0
	gpu = RenderingServer.viewport_get_measured_render_time_gpu(_vp.get_viewport_rid())
	if Settings.show_fps:
		skrip = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		fisika = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	nilai(rata, gpu)

## rata: detik per bingkai. ms_gpu: kerja kartu grafis, 0 kalau HP tidak bisa mengukurnya.
func nilai(rata: float, ms_gpu: float) -> void:
	if rata < 1.0 / 52.0:
		return
	if not _mentok and not (ms_gpu > 0.0 and ms_gpu < 9.0):
		if _awal <= 0.0:
			_awal = rata
		if skala > atas * TERKECIL + 0.005:
			_atur(maxf(atas * TERKECIL, skala - atas * 0.1))
			return
		# sudah paling kecil: tidak ada hasilnya berarti gambar bukan sebabnya, kembalikan ketajamannya
		_mentok = true
		if rata > _awal * 0.93 and Settings.skala_3d < 0.99:
			_atur(atas * 0.8)
			return
	if hemat < HEMAT:
		hemat += 1
		Settings.hemat = hemat
		pasang()
		_t = -0.6          # beri waktu menata ulang sebelum mengukur lagi

func _atur(s: float) -> void:
	skala = s
	_vp.scaling_3d_scale = s
	Settings.skala_3d = s / atas
