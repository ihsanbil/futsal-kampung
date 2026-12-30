extends RefCounted
## Menjaga laga tetap lancar di HP apa pun, dan tetap tajam di HP yang sanggup.
##
## Setelan pemain (layar Grafis) menentukan titik teratas. Kalau fps turun, permainan menuruni TANGGA selangkah demi
## selangkah: bayangan disederhanakan, lalu ketajaman. Penghalus tepi paling akhir, karena tanpanya gambar
## tampak pecah. Kalau sudah lancar lagi, tangga dinaiki kembali; tiap gagal
## naik, percobaan berikutnya menunggu dua kali lebih lama supaya gambarnya tidak naik turun. Gambar 3D tidak pernah lebih kasar dari TERKECIL baris.

# [bagian dari resolusi teratas, hemat]. hemat: 1 penghalus tepi 2x, 2 bayangan sederhana, 3 tanpa penghalus tepi, rona, dan kilau,
# dan kerja prosesor per pemain (kain, wajah, tapak kaki) ikut diringankan: menurunkan gambar saja tidak menolong HP yang berat di prosesor
const TANGGA := [[1.0, 0], [1.0, 1], [0.9, 2], [0.82, 2], [0.75, 2], [0.7, 2], [0.66, 2], [0.62, 3]]
# Komputer: ketajaman paling akhir, dan tidak pernah di bawah 900 baris
const TANGGA_PC := [[1.0, 0], [1.0, 1], [1.0, 2], [0.92, 2], [0.84, 2]]
const TERKECIL_PC := 900.0
const TERKECIL := 660.0
const TERKECIL_TAJAM := 960.0
const RAPAT := 1440.0
const Rupa = preload("res://scripts/rupa.gd")
const Lapangan = preload("res://scripts/field.gd")
var tangga: Array = TANGGA_PC if Settings.pc else TANGGA
var skala := 1.0          # yang dipakai sekarang, terhadap resolusi layar
var hemat := 0
var atas := 1.0
var langkah_ke := 0       # anak tangga sekarang
var skrip := 0.0          # ms per bingkai, untuk layar fps
var fisika := 0.0
var gpu := 0.0
var _tinggi := 1080.0
var _vp: Viewport
var _t := -2.0            # dua detik pertama tidak dihitung, masih memuat
var _n := 0
var _buruk := 0       # bingkai jauh lebih lama dari target dalam jendela ukur
var _awal := 0.0          # lama bingkai sebelum ketajaman mulai diturunkan
var _mentok := false      # mengecilkan gambar tidak menolong: yang berat prosesornya, jadi ketajamannya dikembalikan
var _mentok_calun := 0    # jendela buruk CPU berturut turut sebelum resolusi dikunci penuh
var _lega := 0            # sudah berapa kali berturut-turut lancar
var _baru_naik := 0
var _batas_naik := 0
var _sabar := 20          # lama lancar (kali ukur) sebelum batas itu dicoba lagi
var _cpu := false         # hemat prosesor sedang dipasang

static func _sisi(tinggi := 0.0) -> float:
	return tinggi if tinggi > 0.0 else float(mini(DisplayServer.window_get_size().x, DisplayServer.window_get_size().y))

## Resolusi 3D teratas untuk layar ini menurut setelan; tinggi = sisi pendek layar dalam piksel.
static func batas(tinggi := 0.0) -> float:
	if Settings.baris <= 0:
		# Ultra: digambar lebih besar dari layar lalu dirapatkan, paling banyak setinggi RAPAT baris
		return clampf(RAPAT / maxf(_sisi(tinggi), 1.0), 1.0, 1.3) if Settings.grafis == 3 else 1.0
	return clampf(Settings.baris / maxf(_sisi(tinggi), 1.0), 0.4, 1.0)

## Setelan yang sama untuk lapangan di belakang menu.
static func menu(vp: Viewport) -> void:
	# Rendah: wajah dan kain menu cukup belasan kali per detik.
	# Animasi badan tetap per bingkai, jadi pemain tidak patah patah.
	Rupa.hemat_cpu = Settings.grafis == 0 and not Settings.pc
	Lapangan.set_hemat_penonton(false)
	vp.scaling_3d_scale = batas()
	vp.msaa_3d = msaa_menu()

## Menu dan foto wajah: Rendah dan Sedang tanpa penghalus tepi.
## Menu tidak punya tangga adaptif seperti laga, jadi beban tetapnya
## harus ringan sejak awal, bukan menunggu lag terasa.
static func msaa_menu() -> Viewport.MSAA:
	if not Settings.pc and Settings.grafis <= 1:
		return Viewport.MSAA_DISABLED
	return msaa()

static func msaa(hemat_ := 0) -> Viewport.MSAA:
	if not Settings.halus_tepi or hemat_ >= 3:
		return Viewport.MSAA_DISABLED
	# HP kelas Rendah dan Sedang: penghalus tepi adalah beban isi piksel
	# terbesar di GPU lemah. Anak tangga pertama sudah mematikannya,
	# supaya lag teratasi tanpa mengecilkan gambar lebih dulu.
	if not Settings.pc and hemat_ >= 1 and Settings.grafis <= 1:
		return Viewport.MSAA_DISABLED
	if Settings.pc:
		return Viewport.MSAA_4X if Settings.grafis >= 1 and hemat_ < 2 else Viewport.MSAA_2X
	return Viewport.MSAA_4X if Settings.grafis >= 2 and hemat_ == 0 else Viewport.MSAA_2X

## Seberapa cepat bentuk yang jauh disederhanakan, dalam piksel yang boleh meleset.
static func _sederhana(hemat_: int) -> float:
	if hemat_ >= 2 or Settings.quality == 0:
		return 4.0
	return 0.5 if Settings.grafis >= 2 else (1.0 if Settings.pc else 2.0)

## Anak tangga awal. HP RAM 4 GB ke bawah mulai dua langkah lebih hemat
## (gambar 90 persen, bayangan sederhana, hemat prosesor di Rendah),
## lalu naik sendiri bila ternyata lancar. Mulai dari gambar penuh lalu
## menunggu tangga turun membuat menit pertama terasa lag.
static func tangga_awal(ram_gb: float, tersimpan: int, pc: bool) -> int:
	if pc or ram_gb <= 0.0 or ram_gb > 4.6:
		return tersimpan
	return maxi(tersimpan, 2)

func _init(vp: Viewport, tinggi := 0.0) -> void:
	_vp = vp
	_tinggi = _sisi(tinggi)
	atas = batas(tinggi)
	# pemain di kejauhan memakai jaring yang lebih sederhana
	_vp.mesh_lod_threshold = _sederhana(0)
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	Rupa.hemat_cpu = false      # laga sebelumnya bisa meninggalkan hemat prosesor menyala
	var ram := float(OS.get_memory_info().get("physical", 0)) / 1e9 if OS.has_feature("android") or OS.has_feature("ios") else 0.0
	_pijak(tangga_awal(ram, Settings.tangga, Settings.pc) if Settings.otomatis else 0)

func _pijak(i: int) -> void:
	langkah_ke = clampi(i, 0, tangga.size() - 1)
	Settings.tangga = langkah_ke
	var bagian: float = 1.0 if _mentok else tangga[langkah_ke][0]
	# Tinggi dan Ultra dijaga tajam dulu, tetapi tangga akhir tetap boleh
	# turun penuh: semua perangkat wajib bisa main, FPS di atas ketajaman.
	var tajam := (Settings.grafis in [2, 3] or (Settings.pc and Settings.grafis != 0)) and langkah_ke < 6
	skala = maxf(atas * bagian, minf(atas, (TERKECIL_PC if Settings.pc and Settings.grafis != 0 else (TERKECIL_TAJAM if tajam else TERKECIL)) / maxf(_tinggi, 1.0)))
	_vp.scaling_3d_scale = skala
	var h: int = mini(tangga[langkah_ke][1], 1 if _mentok else (2 if tajam else 3))      # prosesor yang berat tidak tertolong gambar bergerigi
	if h != hemat or _cpu != (h >= 3 or _mentok):
		hemat = h
		pasang()
		_t = minf(_t, -0.35)         # beri waktu menata ulang sebelum mengukur lagi

## Dipanggil sekali sesudah lapangan jadi, dan tiap kali tingkat hemat berganti.
func pasang() -> void:
	_vp.msaa_3d = msaa(hemat)
	# ketajaman tekstur yang dilihat menyerong (jalan, tembok gang): mahal di chip grafis bawaan dan HP
	_vp.anisotropic_filtering_level = Viewport.ANISOTROPY_2X if hemat >= 2 or Settings.grafis == 0 else (Viewport.ANISOTROPY_16X if Settings.pc and hemat == 0 and Settings.grafis >= 2 else Viewport.ANISOTROPY_4X)
	Rupa.hemat = hemat >= 2
	# Di mutu Rendah hemat prosesor mulai di hemat 2, bukan menunggu
	# tangga terakhir: kain, wajah, tapak, dan penonton diringankan
	# selagi gambar masih 90 persen, jadi tidak buram dan tidak glitch.
	_cpu = hemat >= 3 or _mentok or (hemat >= 2 and Settings.grafis == 0 and not Settings.pc)
	Rupa.hemat_cpu = _cpu
	Lapangan.set_hemat_penonton(_cpu)      # tribun ikut ditipiskan dan geraknya dimatikan
	if Settings.pc and _vp.is_inside_tree():      # langkah terakhir sebelum ketajaman: bayangan rumah, pohon, dan tribun
		for n: GeometryInstance3D in _vp.get_tree().get_nodes_in_group("pembayang"):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if hemat >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if Settings.pc:
		# komputer: peta bayangan lebih rapat dan contohnya lebih banyak, supaya tepinya halus tanpa bintik
		RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW if hemat >= 1 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][Settings.grafis])
		RenderingServer.directional_shadow_atlas_set_size(2048 if hemat >= 1 or Settings.grafis < 1 else (8192 if Settings.grafis == 3 else 4096), true)
	else:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if hemat >= 2 else (RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if Settings.grafis == 3 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW))
		RenderingServer.directional_shadow_atlas_set_size(1024 if hemat >= 1 else 2048, true)
	_vp.mesh_lod_threshold = _sederhana(hemat)
	var dunia := _vp.find_world_3d()
	if Settings.quality > 0 and dunia != null and dunia.environment != null:
		dunia.environment.adjustment_enabled = hemat < 3
		if dunia.environment.has_meta("pijar"):
			dunia.environment.glow_enabled = hemat < 3

func langkah(dt_nyata: float) -> void:
	_t += dt_nyata
	if _t < 0.0:
		return
	_n += 1
	if dt_nyata > 1.5 / float(Settings.fps_batas):
		_buruk += 1
	if _t < 0.6:
		return
	var rata := _t / _n
	var bagian_buruk := float(_buruk) / maxf(float(_n), 1.0)
	_t = 0.0
	_n = 0
	_buruk = 0
	gpu = RenderingServer.viewport_get_measured_render_time_gpu(_vp.get_viewport_rid())
	if gpu > 400.0:      # sebagian pengandar melaporkan angka ngawur: dianggap tidak terukur
		gpu = 0.0
	if Settings.show_fps:
		skrip = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		fisika = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	if Settings.otomatis:
		nilai(rata, gpu, bagian_buruk)

## rata: detik per bingkai. ms_gpu: kerja kartu grafis, 0 kalau HP tidak bisa mengukurnya.
func nilai(rata: float, ms_gpu: float, bagian_buruk := 0.0) -> void:
	# Targetnya batas fps pilihan pemain sendiri, termasuk 90 dan 120 di
	# layar yang sanggup: dulu dikunci 60, jadi memilih 120 tidak pernah
	# dikejar tangga dan animasi tetap terasa 60. Pemain yang lebih suka
	# tajam daripada cepat tinggal memilih batas 60 atau mematikan otomatis.
	var tuju := float(Settings.fps_batas)
	# Rata-rata bisa terlihat lancar padahal seperlima bingkai tersendat.
	# Frame pacing buruk diperlakukan sama seperti fps rendah.
	if bagian_buruk > 0.18:
		rata = maxf(rata, 1.0 / (tuju * 0.8))
	if rata < 1.0 / (tuju * 0.87):
		_lancar(ms_gpu, tuju)
		return
	_lega = 0
	if _baru_naik > 0:      # ternyata belum sanggup: turun lagi
		_baru_naik = 0
		_batas_naik = langkah_ke + 1
		_sabar = mini(_sabar * 2, 320)
		_pijak(langkah_ke + 1)
		return
	# Lag berat (di bawah kira kira 41 fps pada target 60) turun dua
	# anak tangga sekaligus. Satu langkah per jendela ukur membuat
	# pemain menunggu belasan detik sebelum terasa ringan.
	var lompat := 2 if rata > 1.45 / tuju else 1
	if _awal <= 0.0 and langkah_ke + 1 < tangga.size() and tangga[langkah_ke + 1][0] < tangga[langkah_ke][0]:
		_awal = rata
	# layar menunggu ketukannya, jadi fps baru naik sesudah gambarnya cukup ringan: tanpa ukuran, dinilai di anak tangga akhir
	# Satu sampel GPU ringan tidak mengunci resolusi penuh selaga.
	# Wajib tiga jendela buruk berturut turut dengan GPU santai, dan
	# kunci lepas lagi bila GPU terbukti berat.
	if ms_gpu > 800.0 / tuju:
		_mentok = false
		_mentok_calun = 0
	elif ms_gpu > 0.0 and ms_gpu < 550.0 / tuju:
		_mentok_calun += 1
		if _mentok_calun >= 3:
			_mentok = true
	elif langkah_ke >= tangga.size() - 2 and rata > _awal * 0.93:
		_mentok_calun += 1
		if _mentok_calun >= 3:
			_mentok = true
	else:
		_mentok_calun = 0
	_pijak(mini(langkah_ke + lompat, tangga.size() - 1))

func _lancar(ms_gpu: float, tuju: float) -> void:
	_mentok_calun = 0
	_lega += 1
	if _baru_naik > 0:
		_baru_naik = maxi(0, _baru_naik - 1)
		return
	# kartu grafisnya terukur santai: cukup sebentar. Tidak terukur: tunggu lebih lama
	var santai := ms_gpu > 0.0 and ms_gpu < 550.0 / tuju
	if _lega >= _sabar:
		_batas_naik = 0
	if langkah_ke > _batas_naik and _lega >= (3 if santai else 7) and not (ms_gpu > 800.0 / tuju):
		_lega = 0
		_baru_naik = 2
		_pijak(langkah_ke - 1)
