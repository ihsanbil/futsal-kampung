extends Node
## Video gol untuk dibagikan. Rekaman ulangan digambar lagi satu per satu dalam layar tegak 9:16, diberi logo, skor, dan nama
## pencetak gol, lalu dirakit jadi MP4 oleh native/video.cpp. Bingkainya tidak ikut kecepatan HP, jadi videonya selalu mulus.

const UI = preload("res://scripts/ui.gd")
const Logo = preload("res://scripts/logo.gd")
const Pengamat = preload("res://scripts/pengamat.gd")
const LOGO_GAME := preload("res://assets/menu/logo.png")
const UKURAN := Vector2(1080, 1920)      # semua tulisan disusun di ukuran ini, videonya boleh lebih kecil
const FPS := 30
const HZ := 44100.0
const PENUTUP := 2.0           # detik kartu skor di akhir video

static var ukuran_uji := Vector2i.ZERO      # tes memakai gambar kecil supaya cepat

signal maju(bagian: float)

var m                          # match.gd
var kartu: Texture2D           # gambar penutup: skor akhir dan alamat web
var batal := false
var _rekam                     # PerekamVideo
var _ruang: SubViewport
var _kam: Camera3D
var _atas: Lapis
var _n := 0                    # bingkai yang sudah digambar
var _tugas := -1
var _ok := true
var _layar: Viewport
var _tanpa_3d := false
var _bunyi := []               # [detik, "tendang" atau "gol", simpanan golnya]

## Mesin ini punya pembuat videonya, dan ada yang menggambar.
static func bisa() -> bool:
	return ClassDB.class_exists("PerekamVideo") and DisplayServer.get_name() != "headless"

## Gambar layar tinggi untuk HP dan komputer yang kuat, lebih kecil untuk yang ringan.
static func ukuran() -> Vector2i:
	if ukuran_uji != Vector2i.ZERO:
		return ukuran_uji
	return Vector2i(1080, 1920) if Settings.pc or Settings.grafis >= 2 else Vector2i(720, 1280)

class Lapis extends Control:
	var m
	var skor := [0, 0]
	var judul := ""
	var sejak := -1.0          # detik sejak bola masuk
	var akhir: Texture2D
	var tutup := 0.0           # detik kartu penutup sudah tampil

	func _gradasi(y1: float, y2: float, a1: float, a2: float) -> void:
		draw_polygon(PackedVector2Array([Vector2(0, y1), Vector2(UKURAN.x, y1), Vector2(UKURAN.x, y2), Vector2(0, y2)]),
			PackedColorArray([Color(UI.TINTA, a1), Color(UI.TINTA, a1), Color(UI.TINTA, a2), Color(UI.TINTA, a2)]))

	func _tulis(f: Font, t: String, di: Vector2, lebar: float, besar: int, w: Color, rata := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		while besar > 20 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, besar).x > lebar:
			besar -= 2
		draw_string(f, di, t, rata, lebar, besar, w)

	func _draw() -> void:
		_gradasi(0, 330, 0.62, 0.0)
		_gradasi(1080, 1420, 0.0, 0.78)
		_gradasi(1420, 1920, 0.78, 0.94)
		var ll := 330.0
		draw_texture_rect(LOGO_GAME, Rect2(48, 84, ll, ll * LOGO_GAME.get_height() / LOGO_GAME.get_width()), false)
		_tulis(UI.badan(600), "haqstudio.my.id", Vector2(560, 160), 472, 38, UI.KAIN, HORIZONTAL_ALIGNMENT_RIGHT)
		# papan skor: di atas tempat tulisan TikTok dan Reels
		var y := 1440.0
		for s in 2:
			var x := 170.0 if s == 0 else 910.0
			Logo.draw_logo(self, Vector2(x, y), 150.0, m.teams[s])
			_tulis(UI.JUDUL, String(m.teams[s]["nama"]), Vector2(x - 150.0, y + 128.0), 300, 38, UI.KAIN)
		var naik := 1.0 + 0.35 * maxf(0.0, 1.0 - sejak / 0.35) if sejak >= 0.0 else 1.0
		draw_set_transform(Vector2(540, y), 0.0, Vector2.ONE * naik)
		draw_string(UI.JUDUL, Vector2(-240, 58), "%d - %d" % skor, HORIZONTAL_ALIGNMENT_CENTER, 480, 160, UI.KUNYIT if sejak >= 0.0 and sejak < 0.5 else UI.KAIN)
		draw_set_transform(Vector2.ZERO)
		if sejak >= 0.0:
			var u := 1.0 - pow(1.0 - minf(sejak / 0.35, 1.0), 3.0)
			_tulis(UI.JUDUL, judul, Vector2(60.0 - 160.0 * (1.0 - u), 1310), 960, 84, Color(UI.KAIN, u))
		if akhir != null:
			var u := smoothstep(0.0, 0.35, tutup)
			var k := 1.0 + 0.03 * tutup / PENUTUP      # sedikit mendekat, tidak diam membeku
			draw_texture_rect(akhir, Rect2(UKURAN * (1.0 - k) * 0.5, UKURAN * k), false, Color(1, 1, 1, u))

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## nomor: gol mana saja (nomor simpanan ulangan), urut tampilnya. Benar bila videonya tersimpan di jalur.
func buat(nomor: Array, jalur: String) -> bool:
	var u = m.ulangan
	var uk := ukuran()
	_rekam = ClassDB.instantiate("PerekamVideo")
	if _rekam == null or not _rekam.mulai(uk.x, uk.y, FPS, 9000 if uk.x > 720 else 5000):
		return false
	_pasang(uk)
	var semua := 0.0
	for i in nomor:
		semua += _kira(u.simpanan[i])
	var lalu := 0.0
	for k in nomor.size():
		var s: Dictionary = u.simpanan[nomor[k]]
		var mulai_ := _n
		var babak := 0
		u.pinjam(nomor[k], k % 2)
		_atas.judul = "Gol %s, menit %d" % [s["orang"], s["menit"]]
		_atas.skor = [s["skor"][0] - int(s["tim"] == 0), s["skor"][1] - int(s["tim"] == 1)]
		_atas.sejak = -1.0
		while not u.habis:
			if u.babak() != babak:
				babak = u.babak()
				_bunyi.append([float(_n) / FPS, "tendang" if babak == 1 else "gol", s])
				if babak == 2:
					_atas.skor = s["skor"]
			if babak == 2:
				_atas.sejak = maxf(0.0, _atas.sejak) + 1.0 / FPS
			if not await _gambar():
				return false
			maju.emit(minf(0.96, (lalu + float(_n - mulai_) / FPS) / (semua + 1.0)))
			u.langkah(1.0 / FPS)
		lalu += _kira(s)
	if kartu != null:
		_atas.akhir = kartu
		while _atas.tutup < PENUTUP:
			_atas.tutup += 1.0 / FPS
			if _atas.tutup > 0.4:
				_ruang.disable_3d = true
			if not await _gambar():
				return false
	_selesai_kirim()
	var b := [PackedByteArray()]
	_suara()
	_tugas = WorkerThreadPool.add_task(func() -> void: b[0] = _rekam.selesai())
	while not WorkerThreadPool.is_task_completed(_tugas):
		await get_tree().process_frame
	_selesai_kirim()
	_lepas()
	if not _ok or batal or (b[0] as PackedByteArray).is_empty():
		return false
	var f := FileAccess.open(jalur, FileAccess.WRITE)
	if f == null or not f.store_buffer(b[0]):
		return false
	f.close()
	maju.emit(1.0)
	return true

## Gambar yang sedang dibuat, untuk ditampilkan selama menunggu.
func gambar_kini() -> Texture2D:
	return _ruang.get_texture() if _ruang != null else null

func _pasang(uk: Vector2i) -> void:
	_layar = m.get_viewport()
	_ruang = SubViewport.new()
	_ruang.size = uk
	_ruang.size_2d_override = Vector2i(UKURAN)
	_ruang.size_2d_override_stretch = true
	_ruang.world_3d = _layar.world_3d
	_ruang.msaa_3d = Viewport.MSAA_4X if uk.x >= 720 else Viewport.MSAA_DISABLED
	_ruang.positional_shadow_atlas_size = _layar.positional_shadow_atlas_size
	_ruang.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_ruang)
	_kam = Camera3D.new()
	_kam.near = m.cam.near
	_kam.far = m.cam.far
	_kam.attributes = m.cam.attributes
	_ruang.add_child(_kam)
	_kam.current = true
	_atas = Lapis.new()
	_atas.m = m
	_atas.size = UKURAN
	_atas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ruang.add_child(_atas)
	_tanpa_3d = _layar.disable_3d
	_layar.disable_3d = true      # lapangan di belakang layar ini tidak perlu ikut digambar

func _lepas() -> void:
	if _ruang == null:
		return
	Engine.time_scale = 1.0
	if is_instance_valid(_layar):
		_layar.disable_3d = _tanpa_3d
	if is_instance_valid(m) and m.ulangan != null and m.ulangan.dipinjam:
		m.ulangan.kembalikan()
		m._update_camera(100.0)
	_ruang.queue_free()
	_ruang = null

## Laganya ditutup di tengah jalan (teman online keluar): yang dikembalikan hanya yang dipakai bersama layar lain.
func _exit_tree() -> void:
	batal = true
	_selesai_kirim()
	if _ruang == null:
		return
	_ruang = null
	Engine.time_scale = 1.0
	if is_instance_valid(_layar):
		_layar.disable_3d = _tanpa_3d
	if is_instance_valid(m) and m.ulangan != null:
		m.ulangan.dipinjam = false

func _selesai_kirim() -> void:
	if _tugas >= 0:
		WorkerThreadPool.wait_for_task_completion(_tugas)
		_tugas = -1

## Satu bingkai: digambar, diambil, lalu dirakit di utas lain sementara bingkai berikutnya digambar.
func _gambar() -> bool:
	if _kam != null and m.ulangan.aktif:
		_kam.global_transform = m.cam.global_transform
		_kam.fov = m.cam.fov
		# yang lewat tepat di depan kamera tidak menutupi golnya; langkah() memunculkannya lagi
		var dk := Vector2(_kam.position.x, _kam.position.z)
		for p in m.semua + (m.wasit.orang if m.wasit != null else []):
			if p.visible and dk.distance_to(Vector2(p.global_position.x, p.global_position.z)) < 2.6:
				p.visible = false
	_atas.queue_redraw()
	# penonton dan kain bergerak menurut jam mesin: disamakan dengan satu bingkai video
	Engine.time_scale = clampf(Engine.time_scale / (FPS * maxf(get_process_delta_time(), 0.001)), 0.1, 4.0)
	await get_tree().process_frame
	if batal or not is_inside_tree() or not is_instance_valid(m):
		_selesai_kirim()
		_lepas()
		return false
	var g := _ruang.get_texture().get_image()
	if g == null or g.is_empty():
		_lepas()
		return false
	if g.get_format() != Image.FORMAT_RGBA8:
		g.convert(Image.FORMAT_RGBA8)
	_selesai_kirim()
	if not _ok:
		_lepas()
		return false
	var isi := g.get_data()
	_tugas = WorkerThreadPool.add_task(func() -> void: _ok = _rekam.bingkai(isi) and _ok)
	_n += 1
	return true

## Perkiraan lama satu gol di video, untuk batang kemajuan.
func _kira(s: Dictionary) -> float:
	var awal: float = maxf(s["foto"][0]["t"], s["tembak"] - 2.3)
	return s["tembak"] - 0.3 - awal + (s["gol"] + 0.18 - s["tembak"]) / 0.42 + 0.87 / 0.3

# ------------------------------------------------------------------ suara
func _suara() -> void:
	var lama := float(_n) / FPS
	_campur("res://assets/suara/latar_1.ogg", 0.0, lama, 0.55, 3.0)
	_campur("res://assets/musik/tabuh.ogg", 0.0, lama, 0.22, 2.0)
	for i in _bunyi.size():
		var t: float = _bunyi[i][0]
		if _bunyi[i][1] == "tendang":
			_campur("res://assets/suara/tendang_%d.wav" % (1 + i % 8), t, 0.6, 0.95, 0.0, 0.85)
			continue
		_campur("res://assets/suara/jaring_%d.wav" % (1 + i % 4), t, 1.0, 0.6)
		var s: Dictionary = _bunyi[i][2]
		_campur("res://assets/suara/sorak_%d.ogg" % (1 + i % 5), t, minf(9.0, lama - t), 0.95 if s["tim"] == m.timku else 0.45)
		if s["tim"] == m.timku and Settings.komentar:
			_komentar(s, t + 0.2)

## Nama pencetaknya diteriakkan, lalu arti golnya. Hanya komentator kedua: rekaman Gilang tidak untuk video yang bisa
## menghasilkan uang (lihat CREDITS.md).
func _komentar(s: Dictionary, t: float) -> void:
	var a: int = s["skor"][m.timku] - 1
	var b: int = s["skor"][1 - m.timku]
	var arti := "gol_pertama" if a + b == 0 else "gol_samakan" if a + 1 == b else "gol_unggul" if a == b else "gol_perkecil" if a < b else "gol_jauh"
	for n in Pengamat.kunci_nama(s["orang"]).split("_", false):
		var lama := _campur("res://assets/komentar/rekan/nama_%s_2.ogg" % n, t, 2.0, 1.15)
		if lama > 0.0:
			t += lama + 0.25
			break
	_campur("res://assets/komentar/rekan/%s_%d.ogg" % [arti, 1 + (a + b) % 2], t, 6.0, 1.1)

## Hasilnya panjang rekamannya, 0 kalau tidak ada.
func _campur(jalan: String, di: float, lama: float, keras: float, dari := 0.0, nada := 1.0) -> float:
	if lama <= 0.0 or not ResourceLoader.exists(jalan):
		return 0.0
	var s: AudioStream = load(jalan)
	var p := s.instantiate_playback()
	p.start(dari)
	_rekam.suara(p.mix_audio(AudioServer.get_mix_rate() / HZ * nada, int(lama * HZ)), di, keras)
	return s.get_length()
