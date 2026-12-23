extends RefCounted
## Menjaga laga tetap lancar: kalau fps turun, resolusi gambar 3D dikecilkan setapak demi setapak.
## Tulisan dan tombol tetap tajam. Kalau mengecilkan gambar tidak menolong, berarti yang berat bukan
## gambarnya, jadi resolusi dikembalikan dan tidak dicoba lagi.

const TERKECIL := 0.6
var skala := 1.0
var _vp: Viewport
var _t := -2.0            # dua detik pertama tidak dihitung, masih memuat
var _n := 0
var _lalu := 0.0          # lama bingkai sebelum skala terakhir diturunkan
var _berhenti := false
var skrip := 0.0          # ms per bingkai, untuk layar fps
var fisika := 0.0
var gpu := 0.0

func _init(vp: Viewport) -> void:
	_vp = vp
	skala = clampf(Settings.skala_3d, TERKECIL, 1.0)
	_vp.scaling_3d_scale = skala
	# pemain di kejauhan memakai jaring yang lebih sederhana
	_vp.mesh_lod_threshold = 2.0 if Settings.quality > 0 else 4.0
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), Settings.show_fps)

func langkah(dt_nyata: float) -> void:
	_t += dt_nyata
	if _t < 0.0:
		return
	_n += 1
	if _t < 1.5:
		return
	var rata := _t / _n
	_t = 0.0
	_n = 0
	if Settings.show_fps:
		skrip = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		fisika = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		gpu = RenderingServer.viewport_get_measured_render_time_gpu(_vp.get_viewport_rid())
	if _berhenti:
		return
	if _lalu > 0.0 and rata > _lalu * 0.95:
		# langkah terakhir tidak berguna
		_atur(minf(1.0, skala + 0.1))
		_berhenti = true
		return
	_lalu = 0.0
	if rata > 1.0 / 52.0 and skala > TERKECIL + 0.01:
		_lalu = rata
		_atur(maxf(TERKECIL, skala - 0.1))

func _atur(s: float) -> void:
	skala = s
	_vp.scaling_3d_scale = s
	Settings.skala_3d = s
