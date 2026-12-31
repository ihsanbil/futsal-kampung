extends "res://scripts/layar/dasar.gd"
## Atur, bagian Grafis. Lapangan di belakang layar ini langsung memakai setelannya, jadi hasilnya terlihat saat dipilih.

const Lancar = preload("res://scripts/lancar.gd")
var _ukur: Label
var _t := 0.0
var _n := 0
var _menguji := false
var _sebelum_uji := {}      # setelan sebelum uji mutu, dipulihkan bila uji ditinggalkan

func isi() -> void:
	kepala("Atur", "Grafis dan kelancaran")
	tab(app.TAB_ATUR, 3, app.buka_atur)
	var gl := not Jaga.vulkan
	var v := panel(Rect2(TEPI, 152, 690, h - 172), "", {}, 7)
	pilihan(v, "Mutu", Settings.GRAFIS + (["Sendiri"] if Settings.grafis == 4 else []), Settings.grafis, func(i: int) -> void:
		if _menguji:
			return
		if i < 4:
			Settings.pilih_grafis(i)
			_pakai(), 88)
	v.add_child(garis())
	var fps := [30, 60]
	for x in [90, 120]:
		if Settings.layar_hz() >= x - 2:
			fps.append(x)
	_baris(v, "Batas fps", fps, fps.map(func(x: int) -> String: return str(x)), "fps_batas")
	_baris(v, "Ketajaman", [720, 900, 1080, 0], ["720", "900", "1080", "Penuh"], "baris")
	_baris(v, "Bayangan", [0, 1] if gl else [0, 1, 2], ["Mati", "Sederhana", "Halus"], "bayangan")
	_baris(v, "Pantulan lantai gedung", [false, true], ["Mati", "Nyala"], "pantulan")
	_baris(v, "Penonton", [0, 1, 2], ["Sedikit", "Sedang", "Ramai"], "penonton")
	_baris(v, "Detail dan cahaya", [0, 1], ["Sederhana", "Penuh"], "quality")
	_baris(v, "Penghalus tepi", [false, true], ["Mati", "Nyala"], "halus_tepi")
	_baris(v, "Ikuti kemampuan %s" % PC.alat(), [false, true], ["Mati", "Nyala"], "otomatis")
	if PC.aktif:
		pilihan(v, "Layar penuh (F11)", ["Tidak", "Ya"], int(Settings.layar_penuh), func(i: int) -> void:
			if _menguji:
				return
			Settings.layar_penuh = i == 1
			Settings.save_settings()
			PC.pasang_layar())
	else:
		_baris(v, "Hemat baterai di menu", [false, true], ["Mati", "Nyala"], "hemat_baterai")
	var lebar := minf(w - TEPI * 2.0 - 706, 420.0)
	var k := panel(Rect2(w - TEPI - lebar, 152, lebar, 0), "%s ini" % (PC.alat().capitalize() if PC.aktif else "HP"), {}, 8)
	_ukur = paragraf("", 18, UI.KAIN)
	k.add_child(_ukur)
	var b := UI.button("Pilihkan yang pas buat %s ini" % PC.alat(), UI.CABAI, Vector2(0, 56), 19)
	b.pressed.connect(_uji)
	k.add_child(b)
	k.add_child(paragraf("Kalau laga berat, gambar otomatis diringankan sebentar lalu dinaikkan lagi.", 16))
	var l := UI.button("Masih berat? Kirim laporan", Color.WHITE, Vector2(0, 52), 18)
	l.pressed.connect(func() -> void: preload("res://scripts/layar/bantuan.gd").buka_laporan(app))
	k.add_child(l)
	petunjuk([["A", "Pilih"], ["B", "Kembali"]])
	_tulis(0.0)

func _baris(v: Node, nama: String, nilai: Array, teks: Array, kunci: String) -> void:
	var kini := nilai.find(Settings.get(kunci))
	if kunci == "bayangan" and kini < 0:
		kini = nilai.size() - 1
	pilihan(v, nama, teks.slice(0, nilai.size()), kini, func(i: int) -> void:
		if _menguji:
			return
		Settings.set(kunci, nilai[i])
		if not kunci in ["fps_batas", "otomatis", "hemat_baterai"]:
			Settings.grafis = 4
		Settings.tangga = 0
		_pakai())

func _pakai() -> void:
	Settings.save_settings()
	Settings.pasang_fps(false)
	Lancar.menu(get_viewport())      # latar menu langsung memakai ketajaman dan penghalus tepi baru
	ulang()

## Uji mutu ditinggalkan di tengah (kembali, tab lain, laga): setelan
## percobaan yang belum disimpan tidak boleh ikut terbawa, dan batas
## fps menu kembali ke pilihan pemain, bukan tertahan 60.
func _exit_tree() -> void:
	if not _menguji or _sebelum_uji.is_empty():
		return
	_menguji = false
	for k in _sebelum_uji:
		Settings.set(k, _sebelum_uji[k])
	Settings.pasang_fps(false)
	var vp := get_viewport()
	if vp != null:
		Lancar.menu(vp)

func _process(dt: float) -> void:
	super(dt)
	_t += dt
	_n += 1
	if _t > 0.5 and not _menguji:
		_tulis(_n / _t)
		_t = 0.0
		_n = 0

func _tulis(fps: float) -> void:
	var kartu := RenderingServer.get_video_adapter_name()
	var ram := float(OS.get_memory_info().get("physical", 0)) / 1e9
	var layar := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	var px: float = DisplayServer.window_get_size().y * get_viewport().scaling_3d_scale if is_inside_tree() and layar != Vector2.ZERO else 0.0
	_ukur.text = "%s\n%s%s\nGambar %d baris, layar %d Hz\n%s" % [kartu if kartu != "" else "Kartu grafis tidak dikenal", Jaga.jalur(), "   RAM %d GB" % ceili(ram) if ram > 0.0 else "", roundi(px), roundi(Settings.layar_hz()), "%d fps" % roundi(fps) if fps > 0.0 else " "]

## Coba dari yang paling bagus; yang pertama lancar dipakai. Layar menahan di fps-nya, jadi kerja kartu grafis ikut dilihat.
func _uji() -> void:
	if _menguji:
		return
	_menguji = true
	_sebelum_uji = {}
	for k in Settings.KUNCI_GRAFIS:
		_sebelum_uji[k] = Settings.get(k)
	var duga: int = PC.anjuran(RenderingServer.get_video_adapter_name()) if PC.aktif else Jaga.anjuran(RenderingServer.get_video_adapter_name(), float(OS.get_memory_info().get("physical", 0)) / 1e9)
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	Engine.max_fps = 60
	var hasil := 0
	for i in range(mini(3, duga + 1), -1, -1):
		_ukur.text = "Mencoba %s..." % Settings.GRAFIS[i]
		Settings.pilih_grafis(i)
		Lancar.menu(vp)
		await get_tree().create_timer(0.5).timeout
		var n := 0
		var awal := Time.get_ticks_usec()
		var gpu := 0.0
		while Time.get_ticks_usec() - awal < 1200000:
			await get_tree().process_frame
			n += 1
			gpu = maxf(gpu, RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
		if not is_inside_tree():
			return
		var fps := n * 1e6 / (Time.get_ticks_usec() - awal)
		hasil = i
		# laga lebih berat dari menu: sisakan ruang, dan jangan menebak lebih tinggi kalau kartu grafisnya tidak terukur
		if fps > 56.0 and (gpu < 8.5 if gpu > 0.0 else i <= duga):
			break
	Settings.pilih_grafis(hasil)
	_menguji = false
	_pakai()
	app.toast("Dipakai: %s" % Settings.GRAFIS[hasil])
