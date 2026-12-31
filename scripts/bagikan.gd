extends Control
## Gol dan skor untuk dibagikan: video dari rekaman ulangan (cuplikan.gd), atau satu gambar berisi foto gol, skor, dan pencetaknya.
## Di Android dibuka lewat menu bagikan (WhatsApp, TikTok, dan lain lain), di komputer disimpan ke folder Video atau Gambar.

const UI = preload("res://scripts/ui.gd")
const Dasar = preload("res://scripts/layar/dasar.gd")
const Logo = preload("res://scripts/logo.gd")
const Cuplikan = preload("res://scripts/cuplikan.gd")
const LOGO_GAME := preload("res://assets/menu/logo.png")
const UKURAN := Vector2i(1080, 1920)
const FOTO := Vector2i(1080, 1440)
const WEB := "haqstudio.my.id"
const PAKET := "com.ihsanbil.futsalkampung"

signal tutup

var m                          # match.gd
var _pilihan := []             # nomor simpanan ulangan yang bisa dipakai, gol tim sendiri dulu
var _ke := 0
var _ruang: SubViewport        # kartu 1080 x 1920
var _kartu: Kartu
var _tampil: TextureRect
var _kabar: Label
var _tombol: VBoxContainer
var _maju: VBoxContainer       # batang kemajuan dan tombol batal, menggantikan tombol selama video dibuat
var _isi_maju: ProgressBar
var _teks_maju: Label
var _ganti_semua: Button
var _semua := false            # semua gol dalam satu video
var _video: Cuplikan
var _berkas := {}              # video yang sudah jadi: pilihan -> jalur
var _sibuk := false

class Kartu extends Control:
	var m
	var foto: Texture2D
	var judul := ""
	var daftar := [[], []]

	func _gradasi(y1: float, y2: float, a1: float, a2: float) -> void:
		var w := size.x
		draw_polygon(PackedVector2Array([Vector2(0, y1), Vector2(w, y1), Vector2(w, y2), Vector2(0, y2)]),
			PackedColorArray([Color(UI.TINTA, a1), Color(UI.TINTA, a1), Color(UI.TINTA, a2), Color(UI.TINTA, a2)]))

	func _tulis(f: Font, t: String, x: float, y: float, lebar: float, besar: int, w: Color, rata := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		while besar > 20 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, besar).x > lebar:
			besar -= 2
		draw_string(f, Vector2(x, y), t, rata, lebar, besar, w)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UI.TINTA)
		if foto != null:
			draw_texture_rect(foto, Rect2(Vector2.ZERO, Vector2(FOTO)), false)
		_gradasi(0, 260, 0.75, 0.0)
		_gradasi(860, 1300, 0.0, 0.94)
		_gradasi(1300, 1442, 0.94, 1.0)
		var ll := 400.0
		draw_texture_rect(LOGO_GAME, Rect2(40, 36, ll, ll * LOGO_GAME.get_height() / LOGO_GAME.get_width()), false)
		if judul != "":
			_tulis(UI.JUDUL, judul, 60, 1190, 960, 84, UI.KAIN)
		# skor: logo di tepi, angka di tengah, nama di bawah logonya
		var y := 1390.0
		for s in 2:
			var x := 230.0 if s == 0 else size.x - 230.0
			Logo.draw_logo(self, Vector2(x, y), 190.0, m.teams[s])
			_tulis(UI.JUDUL, String(m.teams[s]["nama"]), x - 185.0, y + 158.0, 370, 44, UI.KAIN)
			var baris := y + 212.0
			for t in daftar[s].slice(0, 3):
				_tulis(UI.badan(500), t, x - 185.0, baris, 370, 34, UI.SAMAR)
				baris += 46.0
		draw_string(UI.JUDUL, Vector2(300, y + 72), "%d - %d" % [m.score[0], m.score[1]], HORIZONTAL_ALIGNMENT_CENTER, 480, 200, UI.KAIN)
		if m.pen_kicks[0] > 0:
			_tulis(UI.badan(600), "Adu penalti %d - %d" % [m.pen[0], m.pen[1]], 380, y + 140, 320, 36, UI.EMAS)
		_tulis(UI.JUDUL, "Main gratis di " + WEB, 60, size.y - 92, 960, 50, UI.KUNYIT)
		_tulis(UI.badan(500), "Untuk Android dan komputer Windows", 60, size.y - 44, 960, 32, UI.SAMAR)

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	size = get_viewport_rect().size
	if m.ulangan != null:
		var lawan := []
		for i in range(m.ulangan.simpanan.size() - 1, -1, -1):
			(_pilihan if m.ulangan.simpanan[i]["tim"] == m.timku else lawan).append(i)
		_pilihan += lawan
	_ruang = SubViewport.new()
	_ruang.size = UKURAN
	_ruang.disable_3d = true
	_ruang.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_ruang)
	_kartu = Kartu.new()
	_kartu.m = m
	_kartu.size = UKURAN
	_kartu.daftar = pencetak(m.daftar_gol)
	_kartu.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ruang.add_child(_kartu)
	_susun()
	_buat()

## Nama pencetak gol tiap tim dengan menitnya.
static func pencetak(gol: Array) -> Array:
	var out := [[], []]
	for t in 2:
		var kapan := {}
		for g in gol:
			if g[0] == t:
				kapan[g[1]] = kapan.get(g[1], []) + ["%d'" % int(g[2])]
		for n in kapan:
			out[t].append("%s %s" % [n, " ".join(kapan[n])])
	return out

func _susun() -> void:
	var latar := ColorRect.new()
	latar.color = Color(0.01, 0.03, 0.06, 0.86)
	latar.size = size
	latar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(latar)
	var tg := size.y - 48.0
	var lb := tg * UKURAN.x / UKURAN.y
	var kiri := (size.x - lb - 48.0 - 400.0) * 0.5
	_tampil = TextureRect.new()
	_tampil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tampil.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tampil.position = Vector2(kiri, 24)
	_tampil.size = Vector2(lb, tg)
	add_child(_tampil)
	var v := Dasar.kolom(12)
	v.position = Vector2(kiri + lb + 48.0, 0)
	v.custom_minimum_size = Vector2(400, 0)
	v.size = Vector2(400, size.y)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(v)
	v.add_child(Dasar.tulisan("Bagikan golmu" if not _pilihan.is_empty() else "Bagikan skormu", 38, UI.KAIN, true))
	var hp := OS.has_feature("android")
	v.add_child(Dasar.paragraf("Kirim ke WhatsApp, TikTok, atau aplikasi lain." if hp else ("Hasilnya disimpan di aplikasi File, siap dibagikan." if OS.has_feature("ios") else "Hasilnya disimpan di komputermu, siap diunggah."), 18))
	v.add_child(Dasar.sela(0, 6))
	_tombol = Dasar.kolom(12)
	v.add_child(_tombol)
	if not _pilihan.is_empty() and Cuplikan.bisa():
		_tombol.add_child(Dasar.tombol_utama("Bagikan video" if hp else "Simpan video", "", _kirim_video, 66))
		_tombol_biasa("Bagikan gambar" if hp else "Simpan gambar", _kirim)
	else:
		_tombol.add_child(Dasar.tombol_utama("Bagikan gambar" if hp else "Simpan gambar", "", _kirim, 66))
	if _pilihan.size() > 1:
		_tombol_biasa("Pilih gol lain", func() -> void:
			_ke = (_ke + 1) % _pilihan.size()
			_buat())
		if Cuplikan.bisa():
			_ganti_semua = _tombol_biasa("", func() -> void:
				_semua = not _semua
				_tulis_semua())
			_tulis_semua()
	_tombol_biasa("Tutup", func() -> void: tutup.emit())
	_maju = Dasar.kolom(14)
	_maju.visible = false
	v.add_child(_maju)
	_teks_maju = Dasar.tulisan("", 22, UI.KAIN, true)
	_maju.add_child(_teks_maju)
	_isi_maju = Dasar.batang(0.0, UI.KUNYIT, 12)
	_maju.add_child(_isi_maju)
	var b := UI.button("Batal", Color.WHITE, Vector2(0, 52), 19)
	b.pressed.connect(func() -> void:
		if _video != null:
			_video.batal = true)
	_maju.add_child(b)
	_kabar = Dasar.paragraf("", 18, UI.EMAS)
	_kabar.custom_minimum_size.y = 52
	v.add_child(_kabar)

func _tombol_biasa(t: String, tekan: Callable) -> Button:
	var b := UI.button(t, Color.WHITE, Vector2(0, 52), 19)
	b.pressed.connect(func() -> void:
		if not _sibuk:
			tekan.call())
	_tombol.add_child(b)
	return b

func _tulis_semua() -> void:
	_ganti_semua.text = "Isi video: semua gol" if _semua else "Isi video: gol ini saja"

func _buat() -> void:
	_sibuk = true
	_kabar.text = ""
	var nomor: int = _pilihan[_ke] if not _pilihan.is_empty() else -1
	_kartu.foto = await _potret(nomor)
	if not is_inside_tree():
		return
	_kartu.judul = ""
	if nomor >= 0:
		var s: Dictionary = m.ulangan.simpanan[nomor]
		_kartu.judul = "Gol %s, menit %d" % [s["orang"], s["menit"]]
	_kartu.queue_redraw()
	_ruang.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 2:      # sesudah gambar berikutnya selesai digambar
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var g := _ruang.get_texture().get_image()
	if g != null and not g.is_empty():
		g.generate_mipmaps()
		_tampil.texture = ImageTexture.create_from_image(g)
	_sibuk = false

## Foto lapangan dari dekat pemain yang menembak, tepat saat bola lepas dari kakinya. Tanpa gol: pemain sendiri sekarang.
func _potret(nomor: int) -> Texture2D:
	var sv := SubViewport.new()
	sv.size = FOTO
	sv.world_3d = m.get_viewport().world_3d
	sv.msaa_3d = Viewport.MSAA_4X
	sv.positional_shadow_atlas_size = m.get_viewport().positional_shadow_atlas_size
	add_child(sv)
	var kam := Camera3D.new()
	sv.add_child(kam)
	var orang = m.human if m.human != null else m.semua[4]
	if nomor >= 0:
		m.ulangan.dipinjam = true
		orang = m.ulangan.berhenti_di(nomor)
	var ke: Vector3 = orang.facing
	if nomor >= 0:
		ke = Vector3(m.ulangan.arah_gawang() * m.HX, 0, 0) - orang.global_position
	ke.y = 0.0
	ke = ke.normalized() if ke.length() > 0.1 else Vector3.RIGHT
	# dari sisi kamera siaran, jadi latarnya selalu tribun penonton
	var sisi := Vector3(-ke.z, 0, ke.x) * (1.0 if ke.x >= 0.0 else -1.0)
	var pos: Vector3 = orang.global_position + ke * 3.7 + sisi * 2.2 + Vector3(0, 0.75, 0)
	pos.z = minf(pos.z, m.HZ + 0.8)
	kam.fov = 44.0
	kam.look_at_from_position(pos, orang.global_position + Vector3(0, 0.6, 0) + ke * 0.35, Vector3.UP)
	kam.current = true
	var tutupi := _penghalang(pos, orang)
	for p in tutupi:
		p.visible = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 3:
		await get_tree().process_frame
	var g := sv.get_texture().get_image()
	for p in tutupi:
		if is_instance_valid(p):
			p.visible = true
	if nomor >= 0:
		m.ulangan.kembalikan()
	sv.queue_free()
	return ImageTexture.create_from_image(g) if g != null and not g.is_empty() else null

## Pemain dan wasit yang berdiri di antara kamera dan orang yang difoto.
func _penghalang(pos: Vector3, orang) -> Array:
	var a := Vector2(pos.x, pos.z)
	var b := Vector2(orang.global_position.x, orang.global_position.z)
	return (m.semua + (m.wasit.orang if m.wasit != null else [])).filter(func(p) -> bool:
		if p == orang or not p.visible:
			return false
		var c := Vector2(p.global_position.x, p.global_position.z)
		return Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < 0.95 and c.distance_to(a) < a.distance_to(b) + 0.15)

# ------------------------------------------------------------------ keluar dari game
func _kirim() -> void:
	if _sibuk or _tampil.texture == null:
		return
	_sibuk = true
	var g := (_tampil.texture as ImageTexture).get_image()
	g.clear_mipmaps()
	g.convert(Image.FORMAT_RGB8)
	_kabar.text = kirim(g, _nama("jpg"), _kalimat())
	_sibuk = false

func _nama(akhiran: String) -> String:
	return "FUTSAL27_%s.%s" % [Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_"), akhiran]

func _kalimat() -> String:
	return "%s %d - %d %s. Main gratis di %s" % [m.teams[0]["nama"], m.score[0], m.score[1], m.teams[1]["nama"], WEB]

## Videonya dibuat dulu sambil diperlihatkan, lalu menu bagikan terbuka sendiri. Yang sudah jadi tidak dibuat dua kali.
func _kirim_video() -> void:
	if _sibuk or _tampil.texture == null:
		return
	var isi := [_pilihan[_ke]]
	if _semua:
		isi = _pilihan.duplicate()
		isi.sort()
	var kunci := str(isi)
	if not _berkas.has(kunci) or not FileAccess.file_exists(_berkas[kunci]):
		var jalur := map_hasil(OS.SYSTEM_DIR_MOVIES).path_join(_nama("mp4"))
		_sibuk = true
		_kabar.text = ""
		_tombol.visible = false
		_maju.visible = true
		var foto := _tampil.texture
		_video = Cuplikan.new()
		_video.m = m
		_video.kartu = foto
		_video.maju.connect(func(u: float) -> void:
			_isi_maju.value = u
			_teks_maju.text = "Membuat video %d%%" % int(u * 100.0)
			if _tampil.texture == foto:
				_tampil.texture = _video.gambar_kini())
		add_child(_video)
		var ok: bool = await _video.buat(isi, jalur)
		if not is_inside_tree():
			return
		var dibatalkan: bool = _video.batal
		_tampil.texture = foto
		_video.queue_free()
		_video = null
		_tombol.visible = true
		_maju.visible = false
		_sibuk = false
		if not ok:
			_kabar.text = "" if dibatalkan else "Videonya gagal dibuat. Coba kosongkan sedikit ruang penyimpanan, lalu ulangi."
			return
		_berkas[kunci] = jalur
	_kabar.text = _antar(_berkas[kunci], "video/mp4", _kalimat(), "Video")

## Hasilnya kalimat untuk pemain.
static func kirim(g: Image, nama: String, teks: String) -> String:
	var jalur := map_hasil(OS.SYSTEM_DIR_PICTURES).path_join(nama)
	if g.save_jpg(jalur, 0.92) != OK:
		return "Gambarnya gagal disimpan. Coba kosongkan sedikit ruang penyimpanan, lalu ulangi."
	return _antar(jalur, "image/jpeg", teks, "Gambar")

## Di HP: folder sementara milik game, yang lama dibuang supaya tidak menumpuk. Di komputer: folder Gambar atau Video.
static func map_hasil(jenis: OS.SystemDir) -> String:
	if OS.has_feature("android"):
		var dalam := OS.get_user_data_dir().path_join("bagikan")
		DirAccess.make_dir_recursive_absolute(dalam)
		for f in DirAccess.get_files_at(dalam):
			if f.begins_with("FUTSAL27_") and FileAccess.get_modified_time(dalam.path_join(f)) < Time.get_unix_time_from_system() - 1800.0:
				DirAccess.remove_absolute(dalam.path_join(f))
		return dalam
	if OS.has_feature("ios"):      # folder Dokumen game, terlihat di aplikasi File (accessible_from_files_app di preset)
		var berkas := OS.get_user_data_dir().path_join("Bagikan")
		DirAccess.make_dir_recursive_absolute(berkas)
		return berkas
	var map := OS.get_system_dir(jenis)
	if map == "":
		map = OS.get_user_data_dir()
	map = map.path_join("FUTSAL 27")
	DirAccess.make_dir_recursive_absolute(map)
	return map

static func _antar(jalur: String, jenis: String, teks: String, map: String) -> String:
	if OS.has_feature("android"):
		return "" if _menu_android(jalur, jenis, teks) else "Menu bagikan tidak terbuka di HP ini."
	if OS.has_feature("ios"):
		return "Tersimpan. Buka aplikasi File, pilih Di iPhone Saya, FUTSAL 27, Bagikan."
	if DisplayServer.get_name() != "headless":
		OS.shell_show_in_file_manager(jalur)
	return "Tersimpan di folder %s, FUTSAL 27." % map

## Menu bagikan bawaan Android. Berkasnya dipinjamkan lewat FileProvider yang sudah ada di manifes Godot.
static func _menu_android(jalur: String, jenis: String, teks: String) -> bool:
	if not Engine.has_singleton("AndroidRuntime"):
		return false
	var layar = Engine.get_singleton("AndroidRuntime").getActivity()
	var berkas = JavaClassWrapper.wrap("java.io.File").call("File", jalur)
	var alamat = JavaClassWrapper.wrap("androidx.core.content.FileProvider").call("getUriForFile", layar, PAKET + ".fileprovider", berkas)
	if alamat == null:
		return false
	var Niat = JavaClassWrapper.wrap("android.content.Intent")
	var niat = Niat.call("Intent", "android.intent.action.SEND")
	niat.setType(jenis)
	niat.putExtra("android.intent.extra.STREAM", alamat)
	niat.putExtra("android.intent.extra.TEXT", teks)
	niat.addFlags(1)      # penerimanya boleh membaca berkas ini
	# izin baca ikut lewat ClipData, dan pratinjau gambarnya muncul di menunya
	niat.setClipData(JavaClassWrapper.wrap("android.content.ClipData").call("newRawUri", "", alamat))
	var menu = Niat.call("createChooser", niat, "Bagikan")
	if menu == null:
		return false
	menu.addFlags(1)
	layar.startActivity(menu)
	return JavaClassWrapper.get_exception() == null
