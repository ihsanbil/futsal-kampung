extends Node
## Aplikasi: beranda, karier, tanding cepat, latihan, tim saya, atur, lalu pertandingan.
## Konsep: "Dari Gang ke Arena Nasional", bawa tim kampung dari Piala antar-RT sampai Piala nasional.

const Poni = preload("res://scripts/poni.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Klub = preload("res://scripts/klub.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Hidup = preload("res://scripts/hidup.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
const Match = preload("res://scripts/match.gd")
const Masuk = preload("res://scripts/masuk.gd")
const Pemain = preload("res://scripts/player.gd")
const Bola = preload("res://scripts/ball.gd")
const Lapangan = preload("res://scripts/field.gd")
const Bayang = preload("res://scripts/bayang.gd")
const Potret = preload("res://scripts/potret.gd")
const Kamera = preload("res://scripts/kamera.gd")
const Lancar = preload("res://scripts/lancar.gd")
const Tangan = preload("res://scripts/tangan.gd")
const Selebrasi = preload("res://scripts/selebrasi.gd")
const PanelKamera = preload("res://scripts/panel_kamera.gd")
const TataTombol = preload("res://scripts/tata_tombol.gd")
const Gaya = preload("res://scripts/gaya.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const Logo = preload("res://scripts/logo.gd")
const UI = preload("res://scripts/ui.gd")
const Taktik = preload("res://scripts/taktik.gd")
const Melatih = preload("res://scripts/melatih.gd")
const Klubku = preload("res://scripts/klubku.gd")
const Latihan = preload("res://scripts/latihan.gd")
const PapanTaktik = preload("res://scripts/papan_taktik.gd")

const PERAN := ["Kiper", "Fixo", "Ala kiri", "Ala kanan", "Pivo"]
const LAPANGAN_NAMA := {"gang": "Gang sore", "gang_malam": "Gang malam", "gor": "GOR", "arena": "Arena nasional"}

## Layar yang sudah berdiri sendiri di scripts/layar.
const LATAR := preload("res://assets/menu/latar.jpg")
const Panggung = preload("res://scripts/panggung.gd")
const Skuad = preload("res://scripts/skuad.gd")
const LAYAR := {"awal": preload("res://scripts/layar/awal.gd"), "jalan": preload("res://scripts/layar/jalan.gd"), "beranda": preload("res://scripts/layar/beranda.gd"), "vs": preload("res://scripts/layar/vs.gd"), "susunan": preload("res://scripts/layar/susunan.gd"),
	"karier": preload("res://scripts/layar/turnamen.gd"), "klubku": preload("res://scripts/layar/klubku.gd"), "latihan": preload("res://scripts/layar/latihan.gd"), "transfer": preload("res://scripts/layar/transfer.gd"), "toko": preload("res://scripts/layar/toko.gd"), "mabar": preload("res://scripts/layar/mabar.gd"), "ranked": preload("res://scripts/layar/ranked.gd"), "akun": preload("res://scripts/layar/akun.gd"), "lemari": preload("res://scripts/layar/lemari.gd"), "legenda": preload("res://scripts/layar/legenda.gd"), "legenda_baru": preload("res://scripts/layar/legenda_baru.gd"), "melatih": preload("res://scripts/layar/melatih.gd"), "tim": preload("res://scripts/layar/tim.gd"), "orang": preload("res://scripts/layar/orang.gd"),
	"atur": preload("res://scripts/layar/atur.gd"), "kontrol": preload("res://scripts/layar/kontrol.gd"),
	"stik": preload("res://scripts/layar/stik.gd"), "kenal": preload("res://scripts/layar/kenal.gd"), "grafis": preload("res://scripts/layar/grafis.gd"), "bunyi": preload("res://scripts/layar/bunyi.gd"), "bantuan": preload("res://scripts/layar/bantuan.gd"), "pusat": preload("res://scripts/layar/pusat.gd"), "akses": preload("res://scripts/layar/akses.gd"), "mulai": preload("res://scripts/layar/mulai.gd")}
const TAB_ATUR := ["Permainan", "Tombol", "Stik", "Grafis", "Suara", "Bantuan", "Aksesibilitas"]
var stik_menunggu := ""      # fungsi stik yang sedang menunggu tombol barunya

func buka_atur(i: int) -> void:
	show_screen(["atur", "kontrol", "stik", "grafis", "bunyi", "bantuan", "akses"][i])

## Pusat online: tab 0 pengumuman, 1 riwayat, 2 hadiah, 3 misi,
## 4 turnamen, 5 profil pemain.
## Kartu beranda membuka tab yang dijanjikan tulisannya, bukan tab
## terakhir yang kebetulan ditinggalkan pemain.
func buka_tab(layar: String, tab_ke: int) -> void:
	if LAYAR.has(layar):
		LAYAR[layar]._kini = tab_ke
	show_screen(layar)

## Main bareng dua tab: 0 WiFi, 1 Online Seru-seruan. Kartu yang
## menjanjikan salah satunya wajib mendarat di tab itu, bukan tab
## sisa kunjungan sebelumnya.
func buka_mabar(tab_mabar: int) -> void:
	_mabar["tab"] = tab_mabar
	show_screen("mabar")

func buka_pusat(tab_pusat: int, nama := "", asal := "beranda") -> void:
	var Pusat = preload("res://scripts/layar/pusat.gd")
	Pusat._kini = clampi(tab_pusat, 0, 8)
	Pusat.profil_nama = nama
	_pusat["asal"] = asal
	show_screen("pusat")

## Main bebas sebentar untuk merasakan tombolnya, lalu kembali ke layar pengaturannya.
func coba_kontrol(kembali: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	start_match({"mode": "laga", "lapangan": "gang", "coba": true, "kembali": kembali, "babak_detik": 600.0, "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 2, rng))]})

var _bg: Node3D = null
var _bg_model: Node3D = null
var _bg_bola: Node3D = null
var _contoh := ""             # gocekan yang sedang dicontohkan pemain di latar
var _contoh_t := 0.0
var _layer: CanvasLayer = null
var _screen: Control = null
var _match: Node = null
var _toast_t := 0.0
var _toast: Label = null
## Laga yang sedang disiapkan di layar VS. jenis: bebas, karier, babak. cara: 0 lawan komputer, 1 lawan teman, 2 satu tim berdua.
var vs := {"jenis": "bebas", "cara": 0, "kiri": 0, "kanan": 1, "kit": [0, 0], "tab": 0, "lapangan": "gor", "gugur": false, "siap2": false, "babak": -1}
var _semua_tim := []
var susunan_pilih := 4
var _last_cfg := {}
var _mabar := {"langkah": "", "jenis": 0, "lapangan": 0, "alamat": "", "tab": 0, "kode": "", "pesan": "", "sibuk": false, "chat": [], "antre": "", "antre_gen": 0}
## Menu Ranked sendiri: papan per platform dan peringkatku dari server.
var _pusat := {"contoh": false, "data": {}}
var _ranked := {"platform": "", "papan": [], "saya": {}, "profil": {}, "pesan": "", "sibuk": false, "dimuat": false, "contoh": false, "antre": "", "antre_gen": 0}
## Layar akun online: langkah formulir dan isian yang bukan rahasia. PIN tidak pernah disimpan di sini.
var _dari_kampung := false      # ruang Main Bareng ini berawal dari pertemuan di Jelajah Kampung
var _akun := {"langkah": "masuk", "username": "", "email": "", "pesan": "", "galat": false, "sibuk": false, "kembali": "awal", "jaringan": ""}
## Pilihan cara main di awal: "" belum memilih, "offline" langsung
## beranda tanpa akun, "online" wajib masuk akun sebelum beranda online.
var mode := ""
var _mabar_cfg := {}
var _orang := 4              # pemain yang sedang didandani di layar Tim
var dandan := {}             # {"tim", "i", "ke"}: pemain karier yang sedang didandani; kosong berarti pemain timmu
var _cam: Camera3D = null
var _putar := 0.0
var _seret := 0.0
var _last_screen := "awal"
var _dari_jalan := false      # tantangan, latihan, atau piala dibuka dari Perjalanan, jadi pulangnya ke sana

func _ready() -> void:
	get_tree().quit_on_go_back = false
	get_viewport().size_changed.connect(_on_resize)
	Mabar.ruang_berubah.connect(_segar_mabar)
	Mabar.tersambung.connect(_segar_mabar)
	Mabar.putus.connect(_mabar_putus)
	Mabar.mulai.connect(_mabar_tamu)
	Mabar.tamu_siap.connect(_mabar_tuan)
	Mabar.regu_jalan.connect(_mulai_regu)
	Mabar.regu_berubah.connect(_regu_berubah)
	Mabar.dua_siap.connect(func() -> void:
		if _match == null and _mabar_cfg.is_empty() and String(_mabar.get("mode_online", "")) == "ranked" \
				and String(_mabar.get("langkah", "")) == "tuan":
			_mulai_mabar())
	Mabar.chat_masuk.connect(func(id: String, username: String, teks: String, platform: String) -> void:
		_mabar["chat"].append({"id": id,
			"username": Online.username if username == "" else username, "platform": platform, "teks": teks})
		while _mabar["chat"].size() > 30:
			_mabar["chat"].pop_front()
		if _last_screen in ["mabar", "ranked"]:
			_segarkan())
	Mabar.chat_pemberitahuan.connect(func(teks: String) -> void:
		_mabar["chat"].append({"id": "", "username": "", "teks": teks})
		if _last_screen in ["mabar", "ranked"]:
			_segarkan())
	Chat.minta_profil.connect(func(nama: String) -> void: buka_pusat(5, nama))
	Chat.minta_masuk.connect(func() -> void: buka_akun("beranda"))
	Chat.pemberitahuan.connect(func(teks: String) -> void:
		if _match == null:
			toast(teks))
	Chat.undangan_ruang_diterima.connect(gabung_ruang_kode)
	Online.sesi_berakhir.connect(func() -> void:
		if _match == null and mode == "online":
			buka_akun("awal")
			toast("Sesi akun berakhir. Masuk lagi untuk lanjut online.")
		elif _match == null:
			toast("Sesi akun berakhir. Masuk lagi dari Akun online."))
	Online.save_dimuat.connect(func() -> void:
		if _match == null and _last_screen in ["beranda", "akun", "mulai"]:
			if _last_screen == "mulai" and Data.awal_selesai:
				show_screen("beranda")
			elif _last_screen == "akun" and String(_akun.get("langkah", "")) != "profil":
				pass      # formulir sedang diisi: membangun ulang menghapus PIN yang diketik
			else:
				_segarkan())
	Pad.kembali.connect(func() -> void:
		# B di beranda polos tidak menutup game; lapis modal, panel chat,
		# dan panel kelompok tetap ditutup B seperti tombol kembali HP.
		if _match != null or _last_screen != "beranda" or _lapis_atas() != null \
				or String(LAYAR["beranda"].kelompok) != "":
			_mundur())
	Pad.asing.connect(func() -> void:
		if _match == null:
			toast("Stik baru. Kalau tombolnya terasa acak: Atur, Stik, Kenalkan stik"))
	show_screen("awal")
	_cek_update()
	if Jaga.pesan != "":
		toast(Jaga.pesan)
	if OS.has_environment("UJI_BUKA"):      # hanya dari tools/ios/tiruan.sh
		load("res://scripts/uji_buka.gd").jalan(self)

## Tombol kembali Android: jeda saat main, kembali ke beranda di layar lain, keluar dari beranda.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		Data.simpan()      # pindah aplikasi sesudah mengetik nama: jangan sampai hilang
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_mundur()

## Pemain yang sedang didandani di layar Ubah penampilan: dari timmu, atau pemain kariermu.
func tim_dandan() -> Dictionary:
	return dandan["tim"] if not dandan.is_empty() else Data.tim

func i_dandan() -> int:
	return int(dandan["i"]) if not dandan.is_empty() else _orang

func asal_dandan() -> String:
	return String(dandan.get("ke", "tim"))

func buka_dandan(tim: Dictionary, i: int, ke: String) -> void:
	dandan = {"tim": tim, "i": i, "ke": ke}
	show_screen("orang")

## Lapis modal paling atas yang sedang tampil, bila ada.
func _lapis_atas() -> Control:
	var lapis := get_tree().get_nodes_in_group("lapis").filter(func(c: Node) -> bool:
		return c is Control and c.is_visible_in_tree() and not c.is_queued_for_deletion())
	return lapis[lapis.size() - 1] if not lapis.is_empty() else null

func _mundur() -> void:
	if _match != null:
		if _match.state != "end":
			_match.toggle_pause()
	elif _lapis_atas() != null:
		# Kembali menutup lapisnya dulu (batal modal, tutup chat, nanti
		# update), bukan meninggalkan layar di belakangnya.
		var atas := _lapis_atas()
		var mundur: Callable = atas.get_meta("mundur", Callable())
		if mundur.is_valid():
			mundur.call()
		else:
			atas.queue_free()
	elif _last_screen == "beranda" and String(LAYAR["beranda"].kelompok) != "":
		LAYAR["beranda"].kelompok = ""
		show_screen("beranda")
	elif _last_screen == "awal":
		Data.simpan()
		get_tree().quit()
	elif _last_screen == "akun" and not Online.sudah_masuk():
		if String(_akun.get("langkah", "masuk")) != "masuk":
			_akun["langkah"] = "masuk"
			_akun["pesan"] = ""
			show_screen("akun")
		else:
			mode = ""
			show_screen("awal")
	elif _last_screen == "mulai":
		var Mulai = LAYAR["mulai"]
		if int(Mulai._langkah) > 0:
			Mulai._langkah = int(Mulai._langkah) - 1
			show_screen("mulai")
		else:
			mode = ""
			show_screen("awal")
	elif _last_screen == "beranda":
		mode = ""
		show_screen("awal")
	elif _last_screen != "beranda":
		show_screen({"kamera": "atur", "tombol": "kontrol", "kenal": "stik", "orang": asal_dandan()}.get(_last_screen, "beranda"))

func _process(dt: float) -> void:
	if _match == null and _layer != null:
		_naikkan_kolom()
		if _tunda_segar and not _mengetik():
			_segarkan()
	if _toast != null and _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
	if _panggung != null and _match == null and not _panggung.tokoh.is_empty():
		# Kurangi gerak: latar diam. Seretan pemain sendiri tetap jalan,
		# contoh gocekan dan selebrasi yang diminta pemain tetap jalan.
		_seret = _putar if Settings.kurangi_gerak else lerpf(_seret, _putar, 1.0 - exp(-dt * 10.0))
		_panggung.tokoh[0]["model"].rotation.y = deg_to_rad(_panggung.tokoh[0]["yaw"]) + _seret + _main_contoh(dt)
		_main_raya(dt)
		if not Settings.kurangi_gerak or _contoh != "" or _raya != "":
			for i in _panggung.tokoh.size():
				var s := "genggam" if _contoh != "" and i == 0 else "santai"
				_panggung.tokoh[i]["jari"].langkah(dt, s, s, Settings.grafis == 0 and not Settings.pc)

func _penuh() -> Vector2:
	return get_viewport().get_visible_rect().size

## Ruang menu: seluruh layar, dikurangi lubang kamera iPhone di kiri kanan.
func _vs() -> Vector2:
	var p := _penuh()
	var t := Poni.tepi(p)
	return Vector2(p.x - t.x - t.y, p.y)

## Keyboard HP mengubah ukuran layar. Menata ulang layar saat itu akan membuang kolom yang sedang diketik,
## jadi ditunda sampai selesai mengetik.
var _tunda_segar := false
func _mengetik() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit and (f as LineEdit).is_editing()

func _on_resize() -> void:
	_segarkan()

func _segarkan() -> void:
	if _screen == null or _match != null:
		return
	_tunda_segar = _mengetik()
	if not _tunda_segar:
		show_screen(_last_screen)

## Kolom yang tertutup keyboard dinaikkan supaya tulisannya terlihat.
func _naikkan_kolom() -> void:
	var naik := 0.0
	if _mengetik() and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var tinggi := DisplayServer.virtual_keyboard_get_height() * _vs().y / maxf(1.0, get_window().size.y)
		if tinggi > 0.0:
			naik = maxf(0.0, get_viewport().gui_get_focus_owner().get_global_rect().end.y + 14.0 - (_vs().y - tinggi))
	_layer.offset.y = -naik

# ------------------------------------------------------------------ latar dan pemain 3D
## Latar semua layar satu gambar arena; pemainnya hidup di panggung.gd. Hanya pratinjau kamera yang memakai lapangan sungguhan.
var _panggung: SubViewport = null
var _gambar3d: TextureRect = null
var _raya := ""            # selebrasi yang sedang diperagakan di menu
var _raya_t := 0.0

func _ensure_bg() -> void:
	if _panggung == null:
		_panggung = Panggung.new()
		add_child(_panggung)
		Lancar.menu(get_viewport())
	_panggung.ukur(_penuh(), Vector2(get_window().size))
	_panggung.kosongkan()

func _buka_lapangan(buka: bool) -> void:
	if not buka:
		if _bg != null:
			_bg.queue_free()
			_bg = null
			_cam = null
		return
	if _bg == null:
		_bg = Node3D.new()
		_bg.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_bg)
		Lapangan.warna_rumah = Data.warna(Data.tim.get("jersey", "c8102e"))
		Lapangan.build(_bg, Settings.quality, "gor")
		_cam = Camera3D.new()
		_cam.fov = 38.0
		_bg.add_child(_cam)
		_cam.current = true
	_atur_kamera()

## Pratinjau: persis kamera laga saat bola di tengah lapangan.
func _atur_kamera() -> void:
	var h := Kamera.hitung(Vector3.ZERO, Kamera.serong(1.0), 0.0, 20.0)
	_cam.transform = Transform3D(Basis(), h[0]).looking_at(h[1], Vector3.UP)

## Pemain r dari tim t (hasil Data.tim_laga) di titik layar `kaki`, setinggi `tinggi`.
func pajang(i: int, t: Dictionary, r: int, kaki: Vector2, tinggi: float, yaw := -14.0, klip := "g/injak", bola := true) -> void:
	var m: Node3D = _panggung.pajang(i, _kit(t, r), benih_orang(t, r), kaki + Vector2(Poni.tepi(_penuh()).x, 0), tinggi, yaw, klip, bola)
	if i == 0:
		_bg_model = m
		_bg_bola = _panggung.tokoh[0]["bola"]
		_bg_bola.position = Vector3(0.155, Bola.R, 0.33)
		_bg_bola.material_override = Bola.bahan(preload("res://scripts/toko.gd").pakai("bola"))

static func benih_orang(t: Dictionary, r: int) -> int:
	return int(t["wajah"][r]) if r < (t.get("wajah", []) as Array).size() else int(t.get("benih", 0)) + r

func _paint_bg() -> void:
	# di layar Tim bagian Pemain, yang berdiri adalah pemain yang sedang didandani
	var vs := _vs()
	pajang(0, Data.tim_laga(Data.tim), 4, Vector2(vs.x - 270, vs.y - 34), 590.0)

# ------------------------------------------------------------------ layar
func _clear_screen() -> void:
	if _layer != null:
		_layer.queue_free()
	_layer = CanvasLayer.new()
	_layer.offset.x = Poni.tepi(_penuh()).x
	add_child(_layer)
	_screen = Control.new()
	_screen.size = _vs()
	_layer.add_child(_screen)
	if _bg == null:
		var lt := TextureRect.new()
		lt.texture = LATAR
		lt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		lt.size = _vs()
		Poni.lebarkan(lt, _penuh())
		lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lt.set_meta("diam", true)
		_screen.add_child(lt)
		_gambar3d = TextureRect.new()
		_gambar3d.texture = _panggung.get_texture()
		_gambar3d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_gambar3d.size = _vs()
		Poni.lebarkan(_gambar3d, _penuh())
		_gambar3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gambar3d.set_meta("diam", true)
		_screen.add_child(_gambar3d)
	_toast = UI.label("", 26, UI.KAIN)
	_toast.position = Vector2(0, _vs().y - 84)
	_toast.size = Vector2(_vs().x, 40)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0

func toast(t: String) -> void:
	if _toast == null:
		return
	_toast.text = t
	_toast_t = 2.2
	_toast.move_to_front()

## Mode Offline: langsung beranda, main tanpa akun, save lokal.
func pilih_offline() -> void:
	mode = "offline"
	show_screen("beranda")

## Mode Online: wajib masuk akun sebelum beranda online. Sesi yang
## tersimpan dan masih berlaku langsung lanjut tanpa login ulang,
## termasuk saat internet sedang mati, sinkron menyusul.
## Data ranked akun yang sedang masuk; ganti akun mengosongkannya.
func ranked_milik() -> Dictionary:
	if String(_ranked.get("akun", "")) != Online.username:
		_ranked.merge({"akun": Online.username, "dimuat": false, "papan": [], "saya": {}, "profil": {}, "musim": {}, "segar_lagi": 0}, true)
	return _ranked

func pilih_online() -> void:
	if Online.wajib_update:
		tampil_update(true)
		return
	mode = "online"
	_cek_update()
	if Online.sudah_masuk():
		show_screen("beranda")
	else:
		buka_akun("awal")

## Antre lawan online dipegang app, bukan layar: layar dibangun ulang
## (putar HP, ubah ukuran jendela) tidak membunuh pencarian, dan pindah
## layar membatalkannya lewat batal_antre supaya tidak ada antrean
## hantu yang mempertemukan lawan dengan pemain yang sudah pergi.
func antre_online(mode_antre: String) -> void:
	var d: Dictionary = _ranked if mode_antre == "ranked" and _last_screen == "ranked" else _mabar
	if String(d.get("antre", "")) != "":
		return
	d["antre"] = mode_antre
	d["antre_gen"] = int(d.get("antre_gen", 0)) + 1
	var gen := int(d["antre_gen"])
	d["sibuk"] = true
	if d == _mabar:
		d["mode_online"] = mode_antre
	d["pesan"] = "Mencari lawan santai..." if mode_antre == "seru" \
		else "Mencari lawan ranked sesama %s..." % Online.nama_platform(Online.platform())
	toast(String(d["pesan"]))
	var layar_asal := _last_screen
	for coba in 40:
		var r: Dictionary
		if mode_antre == "seru":
			r = await Online.antre_seru() if coba == 0 else await Online.status_seru()
		else:
			r = await Online.antre_ranked() if coba == 0 else await Online.status_ranked()
		if gen != int(d.get("antre_gen", 0)):
			return      # sudah dibatalkan, antrean server ditinggalkan batal_antre
		if not r["ok"]:
			d["antre"] = ""
			d["sibuk"] = false
			d["pesan"] = Online.pesan_galat(String(r["error"]))
			if _last_screen == layar_asal:
				show_screen(layar_asal)
			return
		if String(r["data"].get("status", "")) == "berpasangan":
			d["antre"] = ""
			d["sibuk"] = false
			# Mode dari server wajib sama dengan antrean yang diminta.
			# Ranked tidak boleh mendarat di Main Bareng, dan sebaliknya.
			if String(r["data"].get("mode", mode_antre)) != mode_antre:
				d["pesan"] = "Pasangan dari server tidak cocok dengan mode yang dipilih. Coba lagi."
				if mode_antre == "seru":
					Online.keluar_antre_seru()
				else:
					Online.keluar_antre_ranked()
				if _last_screen == layar_asal:
					show_screen(layar_asal)
				return
			var peran := "tuan" if String(r["data"].get("role", "")) == "host" else "tamu"
			if Mabar.sambung_online(peran, String(r["data"].get("roomToken", "")),
					Online.server, Online.token_sesi()):
				_mabar["tab"] = 1
				_mabar["mode_online"] = mode_antre
				_mabar["kode"] = String(r["data"].get("code", ""))
				_mabar["lawan"] = r["data"].get("lawan", {})
				_mabar["chat"] = []
				_mabar["langkah"] = peran
				_mabar["pesan"] = ""
				Mabar.dari_antrean = true
				if mode_antre == "ranked":
					# Ranked selalu saling lawan di Arena nasional, tuan
					# rumah tidak bisa mengubahnya jadi satu tim santai.
					_mabar["jenis"] = 0
					_mabar["lapangan"] = 3
				d["pesan"] = ""
				show_screen("ranked" if mode_antre == "ranked" else "mabar")
				return
			d["pesan"] = "Tidak bisa menyambung ke ruang online. Coba lagi."
			if _last_screen == layar_asal:
				show_screen(layar_asal)
			return
		await get_tree().create_timer(2.0).timeout
		if gen != int(d.get("antre_gen", 0)):
			return
	d["antre"] = ""
	d["sibuk"] = false
	d["pesan"] = "Belum ada lawan santai. Coba lagi nanti atau buat ruang kode." if mode_antre == "seru" \
		else "Belum ada lawan ranked sesama %s. Coba lagi nanti atau main seru-seruan." % Online.nama_platform(Online.platform())
	if mode_antre == "seru":
		await Online.keluar_antre_seru()
	else:
		await Online.keluar_antre_ranked()
	if _last_screen == layar_asal:
		show_screen(layar_asal)

func batal_antre() -> void:
	for d in [_mabar, _ranked]:
		var mode_antre := String(d.get("antre", ""))
		if mode_antre == "":
			continue
		d["antre"] = ""
		d["antre_gen"] = int(d.get("antre_gen", 0)) + 1
		d["sibuk"] = false
		d["pesan"] = "Pencarian lawan dibatalkan."
		if Online.sudah_masuk():
			if mode_antre == "seru":
				Online.keluar_antre_seru()
			else:
				Online.keluar_antre_ranked()

func show_screen(n: String) -> void:
	if n == "jelajah":
		buka_jelajah()
		return
	if mode == "online" and not Online.sudah_masuk() and n not in ["akun", "awal"]:
		_akun["kembali"] = "awal"
		if String(_akun.get("langkah", "masuk")) == "profil":
			_akun["langkah"] = "masuk"
		n = "akun"
	if mode != "" and not Data.awal_selesai and n not in ["awal", "akun", "mulai"]:
		n = "mulai"      # pemain baru: buat tim dan pemain dulu, sesudah itu tidak ditanya lagi
	if n == "awal":
		LAYAR["beranda"].kelompok = ""
		Chat.tutup()
	Chat.bilah_tampil(n == "beranda" and mode == "online")
	if n not in ["mabar", "ranked"]:
		batal_antre()      # pindah layar membatalkan pencarian lawan, antrean server ikut ditinggalkan
	get_tree().paused = false
	# Lobi Ranked tinggal di layar Ranked sendiri, ruangnya jangan
	# ditutup hanya karena layarnya bukan Main Bareng.
	var lobi_ranked: bool = n == "ranked" \
		and String(_mabar.get("mode_online", "")) == "ranked" \
		and String(_mabar.get("langkah", "")) in ["tuan", "tamu"]
	if n != "mabar" and not lobi_ranked:
		_mabar_cfg = {}      # laga yang batal dimulai tidak menahan lobi berikutnya
		_mabar["langkah"] = ""
		_mabar["mode_online"] = ""
		_mabar["lawan"] = {}
		if Mabar.peran != "" or Mabar.ruang.size() > 0:
			Mabar.tutup()
	Data.simpan()
	Suara.musik("menu")
	if _match != null:
		_match.queue_free()
		_match = null
	var baru := n != _last_screen or _screen == null
	if n != "mabar":
		_dari_kampung = false
	if n == "beranda":
		_dari_jalan = false
		var j: Script = LAYAR["jalan"]
		j.set("_kini", -1)
	if n != "orang":
		dandan = {}
	_last_screen = n
	_ensure_bg()
	_buka_lapangan(n in ["kamera", "tombol"])
	_clear_screen()
	if baru:
		_putar = 0.0
	if LAYAR.has(n):
		var l = LAYAR[n].new()
		_screen.add_child(l)
		l.siapkan(self)
		if baru:
			UI.masuk(l.get_children().filter(func(c: Node) -> bool: return c is Control and not c.has_meta("diam")))
		_screen.add_child(_toast)
		return
	if _bg == null:
		_paint_bg()
	match n:
		"kamera":
			_scr_kamera()
		"tombol":
			_scr_tombol()
	if baru:
		UI.masuk(_screen.get_children().filter(func(c: Node) -> bool: return c is Control and not c is TextureRect and not c.has_meta("diam")))
	_screen.add_child(_toast)

func _koin() -> void:
	var p := UI.panel(UI.KAIN, 12, 8)
	p.add_child(UI.coin_row(Data.koin, 26))
	_screen.add_child(p)
	p.reset_size()
	p.position = Vector2(_vs().x - 24 - p.get_combined_minimum_size().x, 20)

func _tombol_ikon(kind: String, col: Color, ukuran: float, cb: Callable) -> Button:
	var b = IconButton.new()
	b.kind = kind
	b.bg = col
	b.custom_minimum_size = Vector2(ukuran, ukuran)
	b.pressed.connect(cb)
	return b

func _top_bar(title: String, ke := "beranda") -> void:
	var b := _tombol_ikon("kembali", UI.KAIN, 62, func() -> void: show_screen(ke))
	b.position = Vector2(24, 16)
	b.size = Vector2(62, 62)
	_screen.add_child(b)
	var t := UI.judul(title, 34, UI.KAIN)
	t.position = Vector2(102, 20)
	_screen.add_child(t)
	_koin()

func _taruh(c: Control, pos: Vector2) -> Control:
	c.position = pos
	_screen.add_child(c)
	return c

func _logo(d: Dictionary, s: float) -> Control:
	var l := Logo.new()
	l.data = d
	l.custom_minimum_size = Vector2(s, s)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _kolom(jarak := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", jarak)
	return v

func _baris(jarak := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", jarak)
	return h

## Dua logo berhadapan dengan nama, dipakai di beranda dan karier.
func _lawan_baris(opp: Dictionary, s: float, ukuran: int) -> HBoxContainer:
	var h := _baris(12)
	h.add_child(_logo(Data.tim_laga(Data.tim), s))
	h.add_child(UI.judul("vs", ukuran - 4, UI.CABAI))
	h.add_child(_logo(Data.tim_laga(opp), s))
	var v := _kolom(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var nm := UI.label(String(opp.get("nama", "")), ukuran)
	nm.add_theme_font_override("font", UI.badan(800))
	v.add_child(nm)
	var g: String = String(opp.get("gaya", ""))
	if Data.GAYA.has(g):
		v.add_child(UI.label(String(Data.GAYA[g]["nama"]), ukuran - 8, UI.CABAI))
	h.add_child(v)
	return h

func _lawan_karier() -> Dictionary:
	var idx := Data.laga_berikut()
	if idx < 0:
		return {}
	var l: Dictionary = Data.karier["laga"][idx]
	return Data.tim_karier(l["b"] if l["a"] == 0 else l["a"])

func _kit(t: Dictionary, r: int) -> Dictionary:
	return Pemain.Rupa.seragam(t, r, r >= 5 and int(t["pemain"][r].get("posisi", 4)) == 0)

func _wajah(t: Dictionary, r: int, s: float) -> Control:
	var w := Potret.new()
	w.custom_minimum_size = Vector2(s, s)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.pasang(_kit(t, r), benih_orang(t, r))
	return w

# ------------------------------------------------------------------ beranda
func _karier_status() -> String:
	var f: String = Data.karier.get("fase", "grup")
	match f:
		"juara":
			return "Juara! Turnamen berikutnya terbuka."
		"runner":
			return "Kalah di final. Coba lagi untuk juara."
		"gugur":
			return "Tersingkir. Coba lagi tingkat ini."
	var idx := Data.laga_berikut()
	if idx < 0:
		return ""
	var l: Dictionary = Data.karier["laga"][idx]
	var o: int = l["b"] if l["a"] == 0 else l["a"]
	var nama_fase := {"grup": "Grup laga %d" % int(l["ronde"]), "semi": "Semifinal", "final": "Final"}
	return "%s: lawan %s" % [nama_fase.get(l["fase"], ""), String(Data.tim_karier(o).get("nama", ""))]

# ------------------------------------------------------------------ karier
static func _beda_warna(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)

func _siapkan_lawan(me: Dictionary, opp: Dictionary) -> Dictionary:
	if _beda_warna(me["jersey"], opp["jersey"]) < 0.45:
		var alt := Color("f4f4f4") if _beda_warna(me["jersey"], Color("f4f4f4")) > 0.6 else Color("1b1b20")
		opp["jersey"] = alt
		opp["kaos"] = alt
	return opp

func _main_karier(extra := {}) -> void:
	Data.siapkan_ronde()
	var idx := Data.laga_berikut()
	if idx < 0:
		return
	var l: Dictionary = Data.karier["laga"][idx]
	var o: int = l["b"] if l["a"] == 0 else l["a"]
	var t: int = int(Data.karier["tingkat"])
	var me := Data.tim_laga(Data.tim)
	var opp := _siapkan_lawan(me, Data.tim_laga(Data.tim_karier(o)))
	var cfg := {"mode": "laga", "tim": [me, opp], "lapangan": Data.TINGKAT[t - 1]["lapangan"],
		"gugur": l["fase"] != "grup", "karier": true, "hasil_cb": _hasil_karier, "judul": "%s, %s" % [Data.TINGKAT[t - 1]["nama"], {"grup": "fase grup"}.get(l["fase"], l["fase"])]}
	cfg.merge(extra, true)
	start_match(cfg)

## Catat misi, menang beruntun, dan XP satu laga. Mengembalikan isi papan XP.
func _catat_laga(res: Dictionary) -> Dictionary:
	var st: Dictionary = res["stats"]
	for k in ["gol", "gol_jauh", "oper", "rebut", "juggling", "gaya", "salto"]:
		Data.catat(k, int(st.get(k, 0)))
	var s: Array = res["skor"]
	var menang: bool = s[0] > s[1] or (res["pen"] != null and res["pen"][0] > res["pen"][1])
	if menang:
		Data.catat("menang", 1)
		if s[1] == 0:
			Data.catat("nirbobol", 1)
	Data.runtun = Data.runtun + 1 if menang else 0
	var kuat := 0.3
	if _match != null and _match.teams.size() > 1:
		kuat = float(_match.teams[1].get("kekuatan", 0.3))
	var tim0: Dictionary = _match.teams[0] if _match != null else {}
	var bintang: Array = res.get("terbaik", [-1, -1])
	if String(tim0.get("id", "")) == "kamu":
		Data.catat_rapor(res.get("rapor", []), bintang[1] if bintang[0] == 0 else -1)
	if _match != null and _match.teams.size() > 1:
		Klub.catat(res, _match.teams[1], String(_last_cfg.get("judul", "Laga persahabatan")))
	var bonus := 25 if bintang[0] == 0 else 0      # pemain terbaik dari timmu
	return Data.tambah_xp(Jenjang.xp_laga(menang, s, st, kuat, Data.runtun - 1) + bonus)

func _judul(res: Dictionary) -> String:
	var s: Array = res["skor"]
	if s[0] > s[1] or (res["pen"] != null and res["pen"][0] > res["pen"][1]):
		return "Menang!"
	if s[0] < s[1] or res["pen"] != null:
		return "Kalah"
	return "Seri"

func _hasil_karier(res: Dictionary) -> Dictionary:
	var xp := _catat_laga(res)
	var s: Array = res["skor"]
	var koin := Data.hasil_karier(int(s[0]), int(s[1]), res["pen"], [res["rapor"], res["rapor2"]])
	var capai := Klub.cek_target(Data.karier, s)
	for c in capai:
		koin += int(c["koin"])
		xp = Data.gabung_xp(xp, Data.tambah_xp(int(c["xp"])))
	var baris := ["%s %d - %d %s" % [Data.tim.get("kode", ""), int(s[0]), int(s[1]), _lawan_kode()]]
	if res["pen"] != null:
		baris.append("Adu penalti %d - %d" % [int(res["pen"][0]), int(res["pen"][1])])
	match String(Data.karier.get("fase", "")):
		"semi":
			baris.append("Lolos ke semifinal")
		"final":
			baris.append("Lolos ke final")
		"juara":
			baris.append("Juara %s!" % String(Data.TINGKAT[int(Data.karier["tingkat"]) - 1]["nama"]))
		"runner":
			baris.append("Runner-up")
		"gugur":
			baris.append("Tersingkir dari turnamen")
	for c in capai:
		baris.append("Sasaran tercapai: %s" % String(c["teks"]).to_lower())
	Data.simpan()
	return {"judul": _judul(res), "baris": baris, "koin": koin, "xp": xp, "runtun": Data.runtun}

func _lawan_kode() -> String:
	if _match != null and _match.teams.size() > 1:
		return String(_match.teams[1].get("kode", ""))
	return ""

# ------------------------------------------------------------------ tantangan
var _babak := -1

func _lawan_babak(i: int) -> Dictionary:
	var b: Dictionary = Jenjang.BABAK[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = i
	var o := Data.lawan(b["lawan"][0], b["lawan"][1], rng)
	o["kekuatan"] = b["kuat"]
	o["gaya"] = b["gaya"]
	return o

func _main_babak(i: int, extra := {}) -> void:
	var b: Dictionary = Jenjang.BABAK[i]
	var me := Data.tim_laga(Data.tim)
	var opp := _siapkan_lawan(me, Data.tim_laga(_lawan_babak(i)))
	var cfg := {"mode": "laga", "tim": [me, opp], "lapangan": Jenjang.lapangan(i), "babak": i, "babak_detik": float(b["detik"]),
		"kembali": "jalan" if _dari_jalan else "latihan", "judul": "Tantangan: " + String(b["nama"]), "hasil_cb": _hasil_babak.bind(i)}
	cfg.merge(extra, true)
	start_match(cfg)

func _hasil_babak(res: Dictionary, i: int) -> Dictionary:
	var xp := _catat_laga(res)
	var s: Array = res["skor"]
	var b: Dictionary = Jenjang.BABAK[i]
	var dapat := Jenjang.nilai(i, s, res["stats"])
	# yang baru harus dicatat sebelum hasil_babak menumpuknya ke simpanan
	var baru := [false, false, false]
	for k in 3:
		baru[k] = bool(dapat[k]) and not Data.bintang_ke(i, k)
	var koin := Data.hasil_babak(i, dapat)
	if true in dapat:      # satu bintang mana pun cukup untuk lanjut
		_babak = mini(i + 1, Jenjang.BABAK.size() - 1)
	# panel hasil menyalakan bintang yang dimiliki babak ini sesudah laga,
	# sama persis dengan peta; yang baru didapat di laga ini ditandai sendiri
	var isi := []
	for k in 3:
		isi.append([Jenjang.teks(b["syarat"][k]), Data.bintang_ke(i, k), baru[k]])
	return {"judul": "Lulus!" if true in dapat else "Gagal", "baris": ["%s   %d - %d" % [b["nama"], int(s[0]), int(s[1])]], "koin": koin, "xp": xp, "bintang": isi, "runtun": Data.runtun}

# ------------------------------------------------------------------ karier pemain
func buka_legenda() -> void:
	show_screen("legenda" if Legenda.ada() else "legenda_baru")

## kembali: layar sesudah laganya, "legenda" atau "jelajah" kalau berangkatnya dari kampung.
func main_legenda(kembali := "legenda") -> void:
	var l := Legenda.berikut()
	if l.is_empty() or Legenda.diskors():
		return
	var tn := Legenda.di_timnas()
	var me := Data.tim_laga(Legenda.timnas() if tn else Legenda.timku())
	var asli := Legenda.lawan_berikut()
	var opp := Data.tim_laga(asli)
	if _beda_warna(me["jersey"], opp["jersey"]) < 0.55:
		opp = _siapkan_lawan(me, Data.tim_laga(Data.berseragam(asli, 1)))
	var awal := Legenda.sejak_awal()
	var satu := {"peran": int(Legenda.aku()["posisi"]), "mulai": 1 if awal else 2, "tugas": Data.legenda["tugas"], "percaya": float(Data.legenda["percaya"]), "penendang": Legenda.status() >= 3}
	if not awal:
		satu.merge(Legenda.babak_satu(me, opp))
	start_match({"mode": "laga", "tim": [me, opp], "lapangan": Legenda.lapangan(), "gugur": tn or l["fase"] != "liga", "karier": true, "langsung": not awal, "satu": satu,
		"judul": "%s, %s" % ["Timnas" if tn else Legenda.nama_liga(int(Data.legenda["tingkat"])), Legenda.nama_fase(l).to_lower()], "hasil_cb": _hasil_legenda, "kembali": kembali})

func _hasil_legenda(res: Dictionary) -> Dictionary:
	var st: Dictionary = res["stats"]
	for k in ["gol", "gol_jauh", "oper", "rebut", "juggling", "gaya", "salto"]:
		Data.catat(k, int(st.get(k, 0)))
	var s: Array = res["skor"]
	var menang := _judul(res) == "Menang!"
	if menang:
		Data.catat("menang", 1)
	var a: Dictionary = res["aku"]
	var tingkat := int(Data.legenda["tingkat"])
	var piala := (Data.legenda["piala"] as Array).size()
	var timnas := Legenda.di_timnas()
	var naik := Legenda.catat(res)
	naik.merge(Hidup.sesudah_liga(res, naik, 5 if timnas else tingkat, (Data.legenda["piala"] as Array).size() > piala))
	var xp := Data.tambah_xp(roundi(Jenjang.xp_laga(menang, s, st, float(_match.teams[1].get("kekuatan", 0.3)), 0) * 0.8) + 25 * int(a["terbaik"]))
	var koin := 15 + 10 * int(a["gol"]) + 10 * int(a["umpan"]) + maxi(0, roundi((float(a["nilai"]) - 6.0) * 12.0)) + (25 if menang else 0)
	koin += int(naik["gaji"])
	Data.koin += koin
	if String(_last_cfg.get("kembali", "")) == "jelajah":      # pelatihnya menyambut di kampung
		Perjalanan.kabar = {"liga": {"menang": menang, "juara": (Data.legenda["piala"] as Array).size() > piala, "nilai": a["nilai"], "gaji": naik["gaji"], "nama": naik["nama"]}}
	koin += int(naik.get("bonus", 0))      # bonus akhir musim sudah ditambahkan legenda.gd, ini hanya untuk papan hasil
	Data.simpan()
	return {"judul": _judul(res), "baris": [""], "koin": koin, "xp": xp, "legenda": naik}

# ------------------------------------------------------------------ pelatih dan asisten
func buka_melatih(ke := "beranda") -> void:
	LAYAR["melatih"].ke = ke
	show_screen("melatih")

## Laga dari pinggir lapangan. kembali: layar sesudahnya, "melatih" atau "jelajah" kalau berangkatnya dari kampung.
func main_melatih(kembali := "melatih") -> void:
	if not Melatih.ada() or Melatih.berikut().is_empty():
		return
	if Melatih.asisten() and not Melatih.sudah_latihan():      # pelatih kepala yang memilih latihannya
		Melatih.latih(["lari", "tembak", "rebut", "kiper", "santai"][Melatih.pekan() % 5])
	var me := Data.tim_laga(Melatih.timku())
	var asli := Melatih.lawan_berikut()
	var opp := Data.tim_laga(asli)
	if _beda_warna(me["jersey"], opp["jersey"]) < 0.55:
		opp = _siapkan_lawan(me, Data.tim_laga(Data.berseragam(asli, 1)))
	var aku := _aku_kampung()
	start_match({"mode": "laga", "tim": [me, opp], "lapangan": Melatih.lapangan(), "karier": true, "judul": "%s, pekan %d" % [Melatih.nama_liga(), Melatih.pekan()], "hasil_cb": _hasil_melatih, "kembali": "melatih" if kembali != "jelajah" else kembali,
		"pinggir": {"peran": Melatih.peran(), "percaya": float(Melatih.d()["percaya"]), "segar": float(Melatih.d()["segar"]), "tahu": Melatih.tahu_lawan(), "tampil": aku.get("tampil", {}), "wajah": int(aku.get("wajah", 27)),
			"baju": {"Jersey": Color("1c2430"), "Aksen": me["jersey"], "Motif": 5, "Celana": Color("15181d"), "Kaos kaki": Color("15181d")}}})

## Orang yang sama dengan yang berjalan di kampung.
func _aku_kampung() -> Dictionary:
	return Legenda.aku() if Legenda.ada() else (Data.tim["pemain"][4] as Dictionary)

func _hasil_melatih(res: Dictionary) -> Dictionary:
	var h: Dictionary = res["melatih"]
	var s: Array = res["skor"]
	var menang: bool = s[0] > s[1]
	var naik := Melatih.catat(res, h["main"], int(h["terbaik"]), int(h["jitu"]))
	var xp := Data.tambah_xp(roundi(Jenjang.xp_laga(menang, s, res["stats"], float(_match.teams[1].get("kekuatan", 0.3)), 0) * 0.5))
	var koin := int(naik["gaji"]) + int(naik.get("bonus", 0))
	Data.koin += koin
	if String(_last_cfg.get("kembali", "")) == "jelajah":
		Perjalanan.kabar = {"melatih": naik}
	Data.simpan()
	return {"judul": _judul(res), "baris": [""], "koin": koin, "xp": xp, "melatih": naik}

# ------------------------------------------------------------------ pemilik klub
func buka_klubku(ke := "beranda") -> void:
	LAYAR["klubku"].ke = ke
	show_screen("klubku")

## Laga liga klubmu. cara: "main" kamu ikut turun, "pinggir" dari pinggir lapangan (duduk di samping pelatihmu kalau ada).
func main_klubku(cara := "main", kembali := "klubku") -> void:
	if not Klubku.ada() or Klubku.berikut().is_empty():
		return
	var asli := Klubku.lawan_berikut()
	var me := Data.tim_laga(Data.tim)
	var opp := Data.tim_laga(asli)
	# yang tandang yang mengalah kalau warnanya mirip
	if _beda_warna(me["jersey"], opp["jersey"]) < 0.55:
		if Klubku.kandang():
			opp = _siapkan_lawan(me, Data.tim_laga(Data.berseragam(asli, 1)))
		else:
			me = Data.tim_laga(Data.berseragam(Data.tim, 1))
	var cfg := {"mode": "laga", "tim": [me, opp], "lapangan": Klubku.lapangan(), "karier": true, "judul": "%s, pekan %d" % [Klubku.nama_liga(), Klubku.pekan()], "hasil_cb": _hasil_klubku, "kembali": kembali}
	if Klubku.kandang():
		cfg["markas"] = Klubku.rupa()
	if cara == "pinggir":
		var aku := _aku_kampung()
		var punya: bool = Klubku.d()["pelatih"] != ""
		me["kekuatan"] = clampf(float(me["kekuatan"]) + Klubku.mutu_pelatih(), 0.0, 1.0)
		cfg["pinggir"] = {"peran": "asisten" if punya else "pelatih", "pemilik": true, "percaya": 100.0, "segar": 1.0, "tahu": punya, "tampil": aku.get("tampil", {}), "wajah": int(aku.get("wajah", 27)),
			"baju": {"Jersey": Color("1c2430"), "Aksen": me["jersey"], "Motif": 5, "Celana": Color("15181d"), "Kaos kaki": Color("15181d")}}
	start_match(cfg)

func _hasil_klubku(res: Dictionary) -> Dictionary:
	var s: Array = res["skor"]
	var xp := _catat_laga(res)
	var o := Klubku.catat([int(s[0]), int(s[1])])
	if String(_last_cfg.get("kembali", "")) == "jelajah":
		Perjalanan.kabar = {"klubku": o}
	Data.simpan()
	return {"judul": _judul(res), "baris": [""], "koin": 0, "xp": xp, "klubku": o}

## Kamu tidak datang: pelatihmu yang memimpin, hasilnya langsung ada.
func titip_klubku() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var o := Klubku.catat(Klubku.undi(rng))
	Data.simpan()
	return o

## Latihan pendek yang dipimpin asisten: ketiga pemainnya sendiri yang mengerjakannya.
func dril_melatih(jenis: String, siapa: Array) -> void:
	var t := Melatih.timku()
	var p: Array = t["pemain"]
	for i in siapa.size():
		var di := -1
		for k in p.size():
			if int(p[k]["i"]) == int(siapa[i]):
				di = k
		var x: Dictionary = p[4 - i]
		p[4 - i] = p[di]
		p[di] = x
	var gk := _siapkan_lawan(Data.tim_laga(t), Data.tim_laga(Melatih.lawan_berikut()))
	gk["kekuatan"] = 0.35
	start_match({"mode": jenis, "tim": [Data.tim_laga(t), gk], "lapangan": "gor", "kembali": "melatih", "hasil_cb": func(res: Dictionary) -> Dictionary:
		var h: String = Latihan.huruf(jenis, Latihan.poin(int(res["skor_latihan"]), 0))
		var b := clampi(Latihan.HURUF.find(h) + 1, 0, 3)
		Melatih.dril(siapa, jenis, b)
		Data.simpan()
		return {"judul": "Selesai", "koin": 0, "huruf": h, "poin": Latihan.poin(int(res["skor_latihan"]), 0), "baris": ["Ketiganya naik %d" % b if b > 0 else "Belum ada yang naik. Pekan depan coba lagi"]}})

## Mengintai lawan pekan ini: menonton mereka main sebentar, lalu menebak gayanya.
func intai_melatih() -> void:
	var lw := Data.tim_laga(Melatih.lawan_berikut())
	var lain := (int(Melatih.d()["klub"]) + 1) % 8
	while Melatih.tim(int(Melatih.d()["tingkat"]), lain)["id"] == Melatih.lawan_berikut()["id"]:
		lain = (lain + 1) % 8
	var b := _siapkan_lawan(lw, Data.tim_laga(Melatih.tim(int(Melatih.d()["tingkat"]), lain)))
	var cfg := {"mode": "laga", "auto": true, "langsung": true, "tonton": true, "babak_detik": 300.0, "tim": [lw, b], "lapangan": Melatih.lapangan(), "kembali": "melatih"}
	start_match(cfg)
	_match.hud.show_msg("PERHATIKAN %s" % String(lw["nama"]).to_upper(), Color("ffd23a"), 2.4)
	var ini = _match
	get_tree().create_timer(38.0, false).timeout.connect(func() -> void:
		if is_instance_valid(ini) and _match == ini and _last_cfg == cfg:
			LAYAR["melatih"].menebak = true
			_on_keluar("lanjut"))

# ------------------------------------------------------------------ tanding cepat
# ------------------------------------------------------------------ layar VS
## Semua tim yang bisa dipilih: timmu, lalu 40 tim dari kelima turnamen.
func semua_tim() -> Array:
	if _semua_tim.is_empty():
		var rng := RandomNumberGenerator.new()
		for t in range(1, 6):
			for i in 8:
				rng.seed = t * 100 + i
				_semua_tim.append(Skuad.lengkap(Data.lawan(t, i, rng)))
	return [Data.tim] + _semua_tim

func buka_vs(jenis := "bebas", babak := -1) -> void:
	for k in Settings.vs:
		vs[k] = Settings.vs[k]
	vs["jenis"] = jenis
	vs["babak"] = babak
	vs["tab"] = 0
	vs["siap2"] = false
	if jenis != "bebas":
		vs["kit"] = [0, 0]
		if vs["cara"] == 1:
			vs["cara"] = 0
	_atur_kit(1)
	show_screen("vs")

func vs_simpan() -> void:
	if vs["jenis"] == "bebas":
		for k in ["cara", "kiri", "kanan", "kit", "lapangan", "gugur"]:
			Settings.vs[k] = vs[k]
	Settings.save_settings()

func vs_asal() -> String:
	return {"bebas": "beranda", "karier": "karier", "babak": "jalan" if _dari_jalan else "latihan"}[vs["jenis"]]

func vs_judul() -> String:
	match vs["jenis"]:
		"karier":
			return _karier_status().get_slice(":", 0)
		"babak":
			return String(Jenjang.BABAK[vs["babak"]]["nama"])
	return ""

func vs_bisa_ganti(s: int) -> bool:
	return vs["jenis"] == "bebas"

func vs_asli(s: int) -> Dictionary:
	if s == 0:
		return semua_tim()[int(vs["kiri"])] if vs["jenis"] == "bebas" else Data.tim
	match vs["jenis"]:
		"karier":
			return Skuad.lengkap(_lawan_karier())
		"babak":
			return Skuad.lengkap(_lawan_babak(vs["babak"]))
	return semua_tim()[int(vs["kanan"])]

func vs_tim(s: int) -> Dictionary:
	return Data.tim_laga(Data.berseragam(vs_asli(s), int(vs["kit"][s])))

func vs_lapangan() -> String:
	match vs["jenis"]:
		"karier":
			return Data.TINGKAT[int(Data.karier["tingkat"]) - 1]["lapangan"]
		"babak":
			return Jenjang.lapangan(vs["babak"])
	return vs["lapangan"]

func vs_geser(s: int, d: int) -> void:
	var k: String = ["kiri", "kanan"][s]
	var lain: String = ["kanan", "kiri"][s]
	var n := semua_tim().size()
	vs[k] = wrapi(int(vs[k]) + d, 0, n)
	if vs[k] == vs[lain]:
		vs[k] = wrapi(int(vs[k]) + d, 0, n)
	_atur_kit(s)

## Warna yang mirip dibedakan sendiri: tim s memakai seragam satunya.
func _atur_kit(s: int) -> void:
	vs["kit"][s] = 0
	if _beda_warna(vs_tim(0)["jersey"], vs_tim(1)["jersey"]) < 0.55:
		vs["kit"][s] = 1

## Alat yang dipegang [pemain 1, pemain 2]: -1 layar sentuh atau tidak ada. Dengan satu stik, stiknya untuk pemain 2.
func alat_main(berdua: bool) -> Array:
	var st := Input.get_connected_joypads()
	if not berdua:
		return [st[0] if not st.is_empty() and Pad.aktif else -1, -1]
	return [st[0], st[1]] if st.size() > 1 else [-1, st[0] if st.size() == 1 else -1]

## Mulai laga yang sudah disiapkan di layar VS dan susunan.
func mulai_vs() -> void:
	var a := vs_tim(0)
	var b := vs_tim(1)
	if _beda_warna(a["jersey"], b["jersey"]) < 0.45:
		b = _siapkan_lawan(a, b)
	var cfg := {"tim": [a, b]}
	if vs["cara"] != 0:
		cfg["berdua"] = {"tim2": 1 if vs["cara"] == 1 else 0, "alat": alat_main(true)}
	match vs["jenis"]:
		"karier":
			_main_karier(cfg)
			return
		"babak":
			_main_babak(vs["babak"], cfg)
			return
	if vs["cara"] == 1:      # dua orang bertanding: timnya setara
		a["kekuatan"] = 0.7
		b["kekuatan"] = 0.7
		a["latih"] = {}
		a["jurus"] = []
	cfg.merge({"mode": "laga", "lapangan": vs["lapangan"], "gugur": vs["gugur"], "hasil_cb": _hasil_cepat, "kembali": "vs"})
	start_match(cfg)

func _daftar_lapangan() -> Array:
	return ["gang", "gang_malam", "gor", "arena"]

func _hasil_cepat(res: Dictionary) -> Dictionary:
	var xp := _catat_laga(res)
	var s: Array = res["skor"]
	var koin := 10 + int(s[0]) * 5
	if s[0] > s[1]:
		koin += 50
	elif s[0] == s[1]:
		koin += 20
	Data.koin += koin
	Data.simpan()
	return {"judul": _judul(res), "baris": ["%s %d - %d %s" % [Data.tim.get("kode", ""), int(s[0]), int(s[1]), _lawan_kode()]], "koin": koin, "xp": xp, "runtun": Data.runtun}

# ------------------------------------------------------------------ akun online
func buka_akun(kembali := "beranda") -> void:
	if kembali == "awal":
		mode = "online"
	_akun["kembali"] = kembali
	_akun["langkah"] = "profil" if Online.sudah_masuk() else "masuk"
	_akun["pesan"] = ""
	show_screen("akun")

## Undangan ruang dari teman diterima: gabung lewat jalur kode yang sama
## seperti memasukkan kode sendiri di layar Main bareng.
func gabung_ruang_kode(kode: String) -> void:
	if _match != null:
		toast("Selesaikan laga ini dulu, lalu minta temanmu mengundang lagi.")
		return
	if not Data.awal_selesai:
		show_screen("mulai")
		toast("Buat tim dan pemainmu dulu, sesudah itu minta temanmu mengundang lagi.")
		return
	_mabar["tab"] = 1
	_mabar["mode_online"] = "seru"      # ruang kode selalu Seru-seruan, bukan sisa Ranked
	_mabar["sibuk"] = true
	_mabar["pesan"] = ""
	var r := await Online.gabung_ruang(kode)
	_mabar["sibuk"] = false
	if r["ok"] and Mabar.sambung_online("tamu", String(r["data"].get("roomToken", "")),
			Online.server, Online.token_sesi()):
		_mabar["kode"] = kode
		_mabar["chat"] = []
		_mabar["langkah"] = "tamu"
		show_screen("mabar")
		return
	_mabar["langkah"] = ""
	_mabar["pesan"] = Online.pesan_galat(String(r["error"])) if not r["ok"] \
		else "Tidak bisa menyambung ke server ruang. Periksa internet lalu coba lagi."
	show_screen("mabar")

# ------------------------------------------------------------------ main bareng teman
func _segar_mabar() -> void:
	if _mabar["langkah"] == "kode_tuan" and Mabar.ada_teman():
		_mabar["langkah"] = "tuan"
	if _last_screen == "mabar" or (_last_screen == "ranked"
			and String(_mabar.get("mode_online", "")) == "ranked"
			and String(_mabar.get("langkah", "")) in ["tuan", "tamu"]):
		_segarkan()

func _mabar_putus(sebab: String) -> void:
	_mabar_cfg = {}
	if _match != null and _match.jar != "":
		if not _match._ended:
			if String(_mabar.get("mode_online", "")) == "ranked" and String(_mabar.get("kode", "")) != "" and Online.sudah_masuk():
				_lapor_lawan_putus(String(_mabar["kode"]))
			show_screen("beranda")
	elif _last_screen == "mabar" or (_last_screen == "ranked"
			and String(_mabar.get("mode_online", "")) == "ranked"):
		var ranked: bool = String(_mabar.get("mode_online", "")) == "ranked"
		if Mabar.peran == "":
			_mabar["langkah"] = ""
			_mabar["kode"] = ""
			_mabar["mode_online"] = ""
			_mabar["lawan"] = {}
			_mabar["chat"] = []
			if ranked:
				_ranked["pesan"] = sebab
			else:
				_mabar["pesan"] = sebab
		show_screen("ranked" if ranked else "mabar")
	else:
		return
	if _toast != null:
		toast(sebab)

func _lapor_lawan_putus(kode: String) -> void:
	_kabar_ranked(await Online.lapor_lawan_putus(kode))

func _gabung_mabar(a: String) -> void:
	if Mabar.gabung(a):
		_mabar["langkah"] = "tamu"
		show_screen("mabar")
	else:
		toast("Alamat itu tidak benar")

## Tuan rumah menekan MAIN: kirim isi laga, lalu mulai begitu tablet teman selesai memuat.
func _mulai_mabar() -> void:
	var ranked: bool = String(_mabar.get("mode_online", "")) == "ranked"
	if not Mabar.ada_teman():
		show_screen("ranked" if ranked else "mabar")
		toast("Lawanmu sudah keluar" if ranked else "Temanmu sudah keluar")
		return
	if ranked:
		_mabar["jenis"] = 0          # Ranked wajib saling lawan
		_mabar["lapangan"] = 3       # Arena nasional
	var mine: Dictionary = Data.tim_laga(Data.tim)
	var lain: Dictionary
	var lawan_teman: bool = _mabar["jenis"] == 0
	if lawan_teman:
		# adu dua orang: latihan dan jurus tidak dihitung, jadi kekuatan kedua tim sama
		mine = Mabar.rapikan(mine)
		lain = _siapkan_lawan(mine, Mabar.teman_tim.duplicate(true))
	else:
		var semua: Array = semua_tim().slice(1, 1 + 8 * Data.tingkat_terbuka)
		lain = _siapkan_lawan(mine, Data.tim_laga(semua[randi() % semua.size()]))
	_mabar_cfg = {"mode": "laga", "tim": [mine, lain], "lapangan": _daftar_lapangan()[_mabar["lapangan"]], "babak_detik": Settings.half_minutes * 60.0, "tim_tamu": 1 if lawan_teman else 0,
		"bola": preload("res://scripts/toko.gd").pakai("bola")}
	Mabar.mulai_laga(_mabar_cfg)
	toast("Menunggu lawanmu memuat lapangan..." if ranked
		else "Menunggu HP temanmu memuat lapangan...")

# ------------------------------------------------------------------ 2 lawan 2 online
## Isi kursi berubah: lobi digambar ulang; laga yang dihentikan tuan rumah kembali ke lobi.
func _regu_berubah() -> void:
	if String(_mabar["langkah"]) != "regu":
		return
	if Mabar.peran == "tuan" and Mabar.regu_mulai and _match == null and not Mabar.ada_teman():
		_mabar_cfg = {}
		Mabar.regu_usai()
		toast("Semua temanmu keluar")
	if _match == null:
		if _last_screen == "mabar":
			_segarkan()
	elif not Mabar.regu_mulai and not _match._ended:
		show_screen("mabar")
		toast("Tuan rumah menghentikan laga")

## Semua yang duduk sudah siap: tuan rumah menyusun laga dan mengirimnya. Kursi kosong dipegang komputer.
func _mulai_regu() -> void:
	if _match != null or String(_mabar["langkah"]) != "regu":
		return
	var k := [0, -1, -1, -1]
	for i in range(1, 4):
		if Mabar.kursi[i] != null:
			k[i] = 0 if i == 1 else 1
	var mine: Dictionary = Data.tim_laga(Data.tim)
	var lain: Dictionary = Mabar.tim_di(2 if k[2] == 1 else 3)
	if lain.is_empty():
		var semua: Array = semua_tim().slice(1, 1 + 8 * Data.tingkat_terbuka)
		lain = Data.tim_laga(semua[randi() % semua.size()])
	else:
		mine = Mabar.rapikan(mine)      # orang lawan orang: kekuatan kedua tim sama
	lain = _siapkan_lawan(mine, lain.duplicate(true))
	_mabar_cfg = {"mode": "laga", "tim": [mine, lain], "lapangan": _daftar_lapangan()[_mabar["lapangan"]], "babak_detik": Settings.half_minutes * 60.0,
		"tim_tamu": 1, "bola": preload("res://scripts/toko.gd").pakai("bola"), "kursi": k, "kursiku": 0}
	Mabar.mulai_laga(_mabar_cfg)
	toast("Menunggu semua memuat lapangan...")

## Tim yang dipakai laga 2 lawan 2 ini timku sendiri: tuan rumah, atau orang pertama di tim lawan.
func _tim_regu_ku() -> bool:
	var k: Array = _last_cfg.get("kursi", [])
	var aku := int(_last_cfg.get("kursiku", 0))
	return aku == 0 or aku == 2 or aku == 3 and k.size() == 4 and int(k[2]) < 0

func _mabar_tuan() -> void:
	if _mabar_cfg.is_empty():
		return
	var c := _mabar_cfg.duplicate()
	_mabar_cfg = {}
	c["jaringan"] = "tuan"
	c["hasil_cb"] = _hasil_mabar
	start_match(c)

func _mabar_tamu(cfg: Dictionary) -> void:
	var tim = cfg.get("tim")
	if not tim is Array or tim.size() != 2 or not tim[0] is Dictionary or not tim[1] is Dictionary:
		return
	var lap := str(cfg.get("lapangan"))
	var ranked: bool = String(_mabar.get("mode_online", "")) == "ranked"
	if Mabar.regu:
		var k: Array = cfg.get("kursi", [])
		if k.size() != 4 or Mabar.kursiku < 1 or int(k[Mabar.kursiku]) < 0:
			return
		start_match({"mode": "laga", "jaringan": "tamu", "tim": [Mabar.rapikan(tim[0]), Mabar.rapikan(tim[1])],
			"lapangan": lap if lap in _daftar_lapangan() else "gang", "babak_detik": clampf(float(cfg.get("babak_detik", 180.0)), 30.0, 600.0),
			"tim_tamu": int(k[Mabar.kursiku]), "kursi": k, "kursiku": Mabar.kursiku, "bola": Mabar.corak_bola(cfg.get("bola", -1)), "hasil_cb": _hasil_mabar})
		return
	start_match({"mode": "laga", "jaringan": "tamu", "tim": [Mabar.rapikan(tim[0]), Mabar.rapikan(tim[1])],
		"lapangan": "arena" if ranked else lap if lap in _daftar_lapangan() else "gang",
		"babak_detik": clampf(float(cfg.get("babak_detik", 180.0)), 30.0, 600.0),
		"tim_tamu": 1 if ranked else clampi(int(cfg.get("tim_tamu", 1)), 0, 1),
		"bola": Mabar.corak_bola(cfg.get("bola", -1)), "hasil_cb": _hasil_mabar})

func _hasil_mabar(res: Dictionary) -> Dictionary:
	var s: Array = res["skor"]
	var a: int = s[res["timku"]]
	var b: int = s[1 - int(res["timku"])]
	var koin := 20 + (30 if a > b else (15 if a == b else 0))
	Data.koin += koin
	if _last_cfg.has("kursi") and not _tim_regu_ku():
		pass      # rapor hanya untuk pemilik tim yang dipakai
	elif int(_last_cfg.get("tim_tamu", 1)) == 1 or int(res["timku"]) == 0 and _last_cfg.get("jaringan", "") == "tuan":
		var tk := int(res["timku"])
		Data.catat_rapor(res["rapor" if tk == 0 else "rapor2"], res["terbaik"][1] if res["terbaik"][0] == tk else -1)
	Data.simpan()
	_lapor_hasil_online(a, b)
	return {"judul": "Menang!" if a > b else ("Kalah" if a < b else "Seri"), "baris": ["%s %d - %d %s" % [_last_cfg["tim"][0]["kode"], s[0], s[1], _last_cfg["tim"][1]["kode"]]], "koin": koin}

## Hasil laga online dilaporkan dua pemain. Ranked mengubah poin hanya
## bila laporan pemenang sama, seru-seruan hanya masuk riwayat.
func _lapor_hasil_online(skor_saya: int, skor_lawan: int) -> void:
	var kode := String(_mabar.get("kode", ""))
	if kode == "" or not Online.sudah_masuk() or _last_cfg.has("kursi"):
		return
	if String(_mabar.get("mode_online", "seru")) == "ranked":
		var pemenang := "seri" if skor_saya == skor_lawan else Online.username if skor_saya > skor_lawan else Mabar.lawan_username
		_ranked["dimuat"] = false
		_kabar_ranked(await Online.lapor_hasil_ranked(kode, pemenang, skor_saya, skor_lawan))
	else:
		Online.lapor_hasil_online(kode, skor_saya, skor_lawan)

## Nasib poin ranked sesudah laporan dikirim, supaya pemain tidak menebak.
func _kabar_ranked(r: Dictionary) -> void:
	_ranked["dimuat"] = false
	if not r.get("ok", false):
		toast("Hasil kalian berbeda, poin tidak berubah." if String(r.get("error", "")) == "hasil_beda" else "Hasil ranked belum terkirim. Periksa internetmu.")
		return
	var d: Dictionary = r["data"]
	match String(d.get("status", "")):
		"dicatat", "sudah_dicatat":
			toast("Poin ranked kamu sekarang %d" % int(d.get("poin", 1000)))
		"menunggu_lawan":
			toast("Hasil terkirim, menunggu laporan lawan")
		"dibatalkan":
			toast("Laga dibatalkan, poin tidak berubah")

# ------------------------------------------------------------------ latihan
func _main_latihan(jenis: String, extra := {}) -> void:
	var me := Data.tim_laga(Data.tim)
	var sulit := int(extra.get("sulit", 0))
	var gk := Data.tim_laga(Data.lawan([1, 2, 4][sulit], 0, RandomNumberGenerator.new()))
	gk = _siapkan_lawan(me, gk)
	gk["kekuatan"] = [0.35, 0.6, 0.85][sulit]
	var cfg := {"mode": jenis, "tim": [me, gk], "lapangan": "gor", "kembali": "latihan"}
	cfg.merge(extra, true)
	cfg["hasil_cb"] = func(res: Dictionary) -> Dictionary: return Data.hasil_latihan(jenis, int(res["skor_latihan"]), sulit)
	start_match(cfg)

# ------------------------------------------------------------------ tim saya
func _isian(t: String, maks: int, lebar: float, ukuran := 22) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.max_length = maks
	e.custom_minimum_size = Vector2(lebar, 50)
	UI.isian(e, ukuran)
	return e

func _peragakan(id: String) -> void:
	if _bg_model == null or id == "":
		return
	_contoh = ""
	_raya = id
	_raya_t = 0.0
	_bg_bola.visible = id == "bola"
	_bg_model.get_node("Rupa").ekspresi = "senang"
	Pemain.find_anim(_bg_model).play("g/" + Selebrasi.DAFTAR[id]["klip"], 0.2)
	_panggung.tokoh[0]["jari"].mulai(id)

## Majukan peragaan selebrasi, lalu kembali berdiri menginjak bola.
func _main_raya(dt: float) -> void:
	if _raya == "":
		return
	_raya_t += dt
	if _raya == "bola":
		_bg_bola.position = Pemain.titik_lintas("juggling", fposmod(_raya_t, 2.7))
	if _raya_t > (2.7 if _raya == "bola" else Pemain.GERAKAN.get_animation(Selebrasi.DAFTAR[_raya]["klip"]).length + 0.4) or _last_screen != "orang":
		_raya = ""
		_panggung.tokoh[0]["jari"].selesai()
		_bg_bola.visible = true
		_bg_bola.position = Vector3(0.155, Bola.R, 0.33)
		_bg_bola.material_override = Bola.bahan(preload("res://scripts/toko.gd").pakai("bola"))
		_bg_model.get_node("Rupa").ekspresi = "ramah"
		Pemain.find_anim(_bg_model).play("g/injak", 0.35)

func _klip_contoh() -> String:
	return {"elastico": "elastico_ki", "putar": "putar_ki", "tarik": "tarik", "pelangi": "pelangi"}.get(_contoh, _contoh + "_ki")

func _mulai_contoh(id: String) -> void:
	if _bg_model == null:
		return
	_contoh = id
	_contoh_t = 0.0
	Pemain.find_anim(_bg_model).play("g/" + _klip_contoh(), 0.12)

## Majukan contoh gocekan; mengembalikan putaran badan tambahan.
func _main_contoh(dt: float) -> float:
	if _contoh == "":
		return 0.0
	_contoh_t += dt
	var a: Animation = Pemain.GERAKAN.get_animation(_klip_contoh())
	var lama := maxf(a.length, 1.3 if _contoh == "pelangi" else 0.0)
	if _contoh_t > lama + 0.5:
		_contoh = ""
		_bg_bola.position = Vector3(0.155, Bola.R, 0.33)
		_bg_bola.material_override = Bola.bahan(preload("res://scripts/toko.gd").pakai("bola"))
		Pemain.find_anim(_bg_model).play("g/injak", 0.35)
		return 0.0
	var q := Vector3.ZERO
	if _contoh == "pelangi":
		q = Pemain.titik_lintas("pelangi", _contoh_t)
	else:
		q = Gaya.titik(a.get_meta("bola") if a.has_meta("bola") else Gaya.DAFTAR[_contoh]["bola"], _contoh_t)
	var putar: float = (1.0 if _contoh == "putar" else float(Gaya.DAFTAR[_contoh].get("putar", 0.0))) * TAU * smoothstep(0.0, 1.0, _contoh_t / a.length)
	_bg_bola.position = q.rotated(Vector3.UP, -putar)
	return putar

# ------------------------------------------------------------------ atur
## Menata tombol dengan latar lapangan dilihat dari kamera laga.
func _scr_tombol() -> void:
	var t := TataTombol.new()
	t.set_meta("diam", true)
	t.selesai.connect(show_screen.bind("kontrol"))
	_screen.add_child(t)

func _scr_kamera() -> void:
	_top_bar("Kamera", "atur")
	var p := PanelKamera.new()
	p.berubah.connect(func() -> void: _atur_kamera())
	p.selesai.connect(show_screen.bind("atur"))
	_taruh(p, Vector2(24, 100))

## Ikon TikTok, Instagram, YouTube dan nama akunnya.
func _sosmed(tinggi: float, warna: Color, garis: bool) -> HBoxContainer:
	var h := _baris(8)
	var g := TextureRect.new()
	g.texture = preload("res://assets/ikon_sosmed.png")
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g.custom_minimum_size = Vector2(tinggi * 3.0, tinggi)
	h.add_child(g)
	var l := UI.label("@haqstudioid", 17, warna)
	if garis:
		l.add_theme_color_override("font_outline_color", UI.TINTA)
		l.add_theme_constant_override("outline_size", 6)
	h.add_child(l)
	return h

# ------------------------------------------------------------------ pertandingan
func start_match(cfg: Dictionary) -> void:
	if mode == "online" and not Online.sudah_masuk():
		buka_akun("awal")
		return
	# Pemain baru wajib buat tim dan pemain dulu. Layar menu sudah
	# menjaganya, tetapi undangan ruang dan tamu mabar bisa memulai
	# laga tanpa lewat menu itu.
	if mode != "" and not Data.awal_selesai:
		show_screen("mulai")
		toast("Buat tim dan pemainmu dulu, sesudah itu langsung main.")
		return
	_last_cfg = cfg
	# level komputer; babak tantangan punya takaran sendiri, dan lawan teman tidak diubah
	if cfg.get("mode", "laga") == "laga" and not cfg.has("babak") and int(cfg.get("berdua", {}).get("tim2", 0)) == 0 and (cfg.get("jaringan", "") == "" or (cfg["jaringan"] == "tuan" and cfg.get("tim_tamu", 1) == 0)) and (cfg.get("tim", []) as Array).size() > 1:
		if not cfg.has("kuat"):
			cfg["kuat"] = float(cfg["tim"][1].get("kekuatan", 0.5))
		cfg["tim"][1]["kekuatan"] = Settings.kuat_lawan(cfg["kuat"])
		cfg["tim"][1]["sulit"] = Settings.level == 2
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_screen = null
		_toast = null
	_buka_lapangan(false)
	if _panggung != null:
		_panggung.queue_free()
		_panggung = null
		_bg_model = null
		_bg_bola = null
	if _match != null:
		_match.queue_free()
	var masuk = null
	if cfg.get("mode", "laga") == "laga" and not cfg.has("coba") and not cfg.has("jaringan") and not cfg.has("ulang") and not cfg.get("auto", false) and not cfg.get("langsung", false):
		cfg["masuk"] = true
		Suara.musik("masuk")
		masuk = Masuk.new()
		masuk.tim = cfg["tim"]
		masuk.judul = String(cfg.get("judul", "Laga persahabatan"))
		masuk.tempat = LAPANGAN_NAMA.get(cfg.get("lapangan", ""), "")
		add_child(masuk)
		get_viewport().disable_3d = true
		# lorongnya tampil dulu, baru lapangan dibangun
		for i in 4:
			await get_tree().process_frame
		if not is_instance_valid(masuk) or _last_cfg != cfg:
			return
	else:
		cfg.erase("masuk")
		Suara.musik("")
	var m = Match.new(cfg)
	m.keluar.connect(_on_keluar)
	add_child(m)
	_match = m
	if masuk != null:
		m.process_mode = Node.PROCESS_MODE_DISABLED
		m._layer.process_mode = Node.PROCESS_MODE_DISABLED
		m._layer.visible = false
		masuk.siap = true
		masuk.selesai.connect(func() -> void:
			get_viewport().disable_3d = false
			m.process_mode = Node.PROCESS_MODE_INHERIT
			m._layer.process_mode = Node.PROCESS_MODE_ALWAYS
			m._layer.visible = true
			m.buka_suara())

## Jelajah Kampung menempati tempat laga: menu dibongkar, dan tombol kembali HP membuka jedanya.
func buka_jelajah() -> void:
	if not Data.awal_selesai:
		show_screen("mulai")
		toast("Buat tim dan pemainmu dulu, sesudah itu langsung main.")
		return
	_last_cfg = {}
	Chat.bilah_tampil(false)
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_screen = null
		_toast = null
	_buka_lapangan(false)
	if _panggung != null:
		_panggung.queue_free()
		_panggung = null
		_bg_model = null
		_bg_bola = null
	if _match != null:
		_match.queue_free()
	var j = preload("res://scripts/jelajah.gd").new()
	j.keluar.connect(_on_keluar)
	add_child(j)
	_match = j

func _tanding_kampung(t: Dictionary) -> void:
	show_screen("mabar")      # kampungnya dibongkar, dan sambungannya ditutup
	_dari_kampung = true
	if t["peran"] == "tamu":
		gabung_ruang_kode(String(t["kode"]))
		return
	_mabar["tab"] = 1
	_mabar["mode_online"] = "seru"
	if Mabar.sambung_online("tuan", String(t["token"]), Online.server, Online.token_sesi()):
		_mabar["kode"] = String(t["kode"])
		_mabar["chat"] = []
		_mabar["langkah"] = "kode_tuan"
	else:
		_mabar["pesan"] = "Tidak bisa menyambung ke server ruang. Periksa internet lalu coba lagi."
	show_screen("mabar")

func _on_keluar(tujuan: String) -> void:
	if _last_cfg.has("kursi") and _match != null and (_match._ended or tujuan == "ulang"):
		# sesudah 2 lawan 2 semua kembali ke ruang yang sama dan bisa main lagi
		if Mabar.peran == "":
			_mabar["langkah"] = ""
		Mabar.regu_usai()
		show_screen("mabar")
		return
	if tujuan == "laga_luar":      # dari Jelajah Kampung ke GOR atau arena
		start_match(_match.laga_luar)
		return
	if tujuan == "pindah_daerah":
		buka_jelajah()
		return
	if tujuan == "liga":      # diajak pelatih di kampung
		main_legenda("jelajah")
		return
	if tujuan == "melatih":      # dari Pak RT atau Pelatih Surya di kampung
		main_melatih("jelajah")
		return
	if tujuan == "klubku_layar":
		buka_klubku("jelajah")
		return
	if tujuan in ["klubku_main", "klubku_pinggir"]:
		main_klubku(tujuan.trim_prefix("klubku_"), "jelajah")
		return
	if tujuan == "melatih_layar":
		buka_melatih("jelajah")
		return
	if tujuan == "liga_layar":
		buka_legenda()
		return
	if tujuan == "tanding":      # diajak atau mengajak pemain online di kampung
		_tanding_kampung(_match.tanding)
		return
	if _dari_kampung and _last_cfg.has("jaringan") and tujuan != "ulang":
		_dari_kampung = false
		show_screen("beranda")      # menutup ruangnya dulu
		buka_jelajah()
		return
	if String(_last_cfg.get("kembali", "")) == "jelajah" and tujuan != "ulang":
		buka_jelajah()
		return
	match tujuan:
		"ulang":
			var c := _last_cfg
			if c.get("jaringan", "") == "tuan":
				# laga ulang bersama: tablet teman ikut memuat dari awal
				show_screen("ranked" if String(_mabar.get("mode_online", "")) == "ranked" else "mabar")
				_mulai_mabar()
				return
			if _match != null:
				_match.queue_free()
				_match = null
			c["ulang"] = true
			start_match(c)
		"lanjut":
			show_screen(String(_last_cfg.get("kembali", "karier")))
		_:
			show_screen("beranda")


## Periksa update dari panel web saat game dibuka dan masuk online.
func _cek_update() -> void:
	var r := await Online.muat_pengumuman()
	if not is_instance_valid(self) or not bool(r.get("ok", false)):
		return
	if Online.wajib_update:
		if mode == "online":
			mode = ""
			show_screen("awal")
		tampil_update(true)
	elif Online.ada_update and not bool(_pusat.get("update_tampil", false)):
		_pusat["update_tampil"] = true
		toast("Ada versi baru di %s." % Online.tempat_unduh())

## Layar update berikon. Wajib: online terkunci, offline tetap bisa.
## Ada versi baru: tampil sekali, tombol nanti menutup.
func tampil_update(wajib: bool) -> void:
	if _screen == null:
		return
	for lama in get_tree().get_nodes_in_group("lapis_update"):
		lama.queue_free()
	var u: Dictionary = Online.update_web
	var tutup := Control.new()
	tutup.add_to_group("lapis_update")
	tutup.add_to_group("lapis")
	tutup.size = _vs()
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.72)
	g.size = _vs()
	Poni.lebarkan(g, _penuh())
	tutup.add_child(g)
	var p := UI.panel(UI.EMAS if wajib else UI.KUNYIT, 16, 24)
	var v := _kolom(12)
	v.custom_minimum_size.x = 720
	var kepala := _baris(14)
	kepala.add_child(UI.icon("unduh", 64, UI.EMAS if wajib else UI.KUNYIT))
	kepala.add_child(UI.judul("Wajib update" if wajib else "Ada versi baru", 42, UI.KAIN))
	v.add_child(kepala)
	v.add_child(UI.label("Versimu %s, versi terbaru %s.%s" % [Online.versi_game(),
		String(u.get("terbaru", "") if not Online.dari_play() else u.get("play", {}).get("terbaru", "")), "\n" + String(u.get("catatan", "")) if String(u.get("catatan", "")) != "" else ""], 20, UI.KAIN))
	if wajib:
		v.add_child(UI.label("Mode Online dan Ranked terkunci sampai update. Mode Offline tetap bisa main.", 19, UI.SAMAR))
	var unduh := UI.button("Buka Google Play" if Online.dari_play() else "Unduh di haqstudio.my.id", UI.EMAS, Vector2(0, 68), 23)
	unduh.pressed.connect(func() -> void: OS.shell_open(Online.tautan_update()))
	v.add_child(unduh)
	var nanti := UI.button("Main Offline dulu" if wajib else "Nanti saja", Color.WHITE, Vector2(0, 52), 19)
	var tutup_update := func() -> void:
		tutup.queue_free()
		if wajib:
			pilih_offline_tanpa_update()
	nanti.pressed.connect(tutup_update)
	tutup.set_meta("mundur", tutup_update)
	v.add_child(nanti)
	p.add_child(v)
	tutup.add_child(p)
	_screen.add_child(tutup)
	p.reset_size()
	p.position = (_vs() - p.get_combined_minimum_size()) * 0.5

func pilih_offline_tanpa_update() -> void:
	mode = "offline"
	show_screen("beranda")
