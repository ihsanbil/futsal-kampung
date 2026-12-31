extends Node3D
## Jelajah Kampung: jalan-jalan dari rumahmu ke lapangan gang, menyapa warga, main bola dengan anak-anak, dan menerima tantangan.
## Laganya match.gd yang biasa, dimainkan di lapangan yang sama tanpa layar muat (cfg "dunia").
## Bagi player.gd dan ball.gd, simpul ini berperan sebagai laganya: state, ball, team_players, dan seterusnya.

signal keluar(tujuan: String)

const Klubku = preload("res://scripts/klubku.gd")
const Pemain = preload("res://scripts/player.gd")
const Tetangga = preload("res://scripts/tetangga.gd")
const Bola = preload("res://scripts/ball.gd")
const Lapangan = preload("res://scripts/field.gd")
const Kampung = preload("res://scripts/kampung.gd")
const Desa = preload("res://scripts/desa.gd")
const Denah = preload("res://scripts/denah.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Rumah = preload("res://scripts/rumah.gd")
const Hampar = preload("res://scripts/hampar.gd")
const Bayang = preload("res://scripts/bayang.gd")
const Lancar = preload("res://scripts/lancar.gd")
const Laporan = preload("res://scripts/laporan.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Hud = preload("res://scripts/hud_jelajah.gd")
const Laga = preload("res://scripts/match.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Perjalanan = preload("res://scripts/perjalanan.gd")
const Ujian = preload("res://scripts/ujian.gd")
const Ribut = preload("res://scripts/ribut.gd")
const Tas = preload("res://scripts/tas.gd")
const Toko = preload("res://scripts/toko.gd")
const Warga = preload("res://scripts/warga.gd")
const Ramai = preload("res://scripts/ramai.gd")
const LaluLintas = preload("res://scripts/lalu_lintas.gd")
const Motor = preload("res://scripts/motor.gd")
const Topi = preload("res://scripts/topi.gd")
const Misi = preload("res://scripts/misi.gd")
const Cerita = preload("res://scripts/cerita.gd")
const Tantangan = preload("res://scripts/tantangan.gd")
const Merantau = preload("res://scripts/merantau.gd")
const Hidup = preload("res://scripts/hidup.gd")
const KarierKampung = preload("res://scripts/karier_kampung.gd")
const Tumpangan = preload("res://scripts/tumpangan.gd")
const KartuEmas = preload("res://scripts/kartu_emas.gd")
const KampungOnline = preload("res://scripts/kampung_online.gd")

const JAUH_KAMERA := 3.7
const TINGGI_KAMERA := 1.55
const JAUH_WARGA := [40.0, 52.0, 66.0]      # warga yang lebih jauh dari ini tidak digambar dan tidak dihitung
const LAMBAT := 0.16            # laju waktu selagi memilih di roda tas
const HADANG_X := -37.4         # lewat dari sini preman menghadang

# ---- yang dibaca player.gd dan ball.gd
var ball
var ulangan = null
var celebrate_p = null
var state := "play"
var score := [0, 0]
var team_players := [[], []]
var semua := []
var jar := ""

var tim := {}                   # tim pemain, dan nomor badannya di tim itu
var nomor := 4
var me
var orang := []                 # tetangga.gd, dan orang_online.gd untuk pemain lain
var luar := []                  # orang-orang di luar gang, dari lalu_lintas.gd
var lalin = null                # lalu_lintas.gd: kendaraan dan orang di jalan sungguhan
var online                      # kampung_online.gd
var tanding := {}               # ajakan pemain online yang diterima, dibaca main.gd
var pengejar = null             # anak yang sedang mengejar bola
var hud
var cam: Camera3D
var waktu := 0.0
var laga = null
var ngobrol = null              # yang sedang diajak bicara
var pilihan := []               # [tulisan, perintah] di papan obrolan
var ujian = null                # ujian.gd yang sedang berjalan
var ribut = null                # ribut.gd yang sedang berjalan
var misi = null                 # misi.gd yang sedang berjalan
var kartu = null                # kartu_emas.gd
var tantangan := Tantangan.new()      # tim desa dan misi kecamatan ini
var laga_luar := {}             # laga di GOR atau arena, dijalankan main.gd
var _naskah := []               # kata-kata adegan yang belum diucapkan
var _naskah_cb := Callable()
var _cabang := {}
var _nama := {}
var _arah_t := 0.0
var hampar = null               # hampar.gd: daerah sungguhan di luar kampung
var _pergi = null               # merantau.gd: sedang berangkat ke kecamatan lain
var _deru: AudioStreamPlayer = null
var tumpangan = null            # tumpangan.gd: ojol, taksi, angkot
var karier = KarierKampung.new()      # pelatih liga, toko, dan kendaraan sendiri
var ramai = null                # ramai.gd: sepeda, angkot, ayam
var di_tas := true              # bolanya di dalam tas
var tenaga := 100.0             # untuk berantem; pulih sendiri pelan-pelan, atau minum es teh
var darah_muka := 0.0
var guncang := 0.0              # goyangan kamera saat pukulan masuk
var beku := 0.0                 # gambar tertahan sekejap saat pukulan masuk
var _telapak := Vector3.ZERO
var _ambil_t := -1.0
var lambat := 1.0               # laju waktu selagi roda tas terbuka
var _simpan_t := -1.0           # sedang memasukkan bola ke tas
var _simpan_dari := Vector3.ZERO
var _minum_t := 0.0
var _gelas: Node3D = null
var _baju_t := -1.0             # tangan sedang menarik kaus; bajunya berganti di tengah gerakan
var _gaya_t := 0.0              # sedang bergaya: berdiri di tempat sampai selesai atau stik digerakkan
var _sorot_asal := 0.0
var _sorot_t := 0.0             # kamera pindah ke depan supaya gayanya terlihat
var _juggling_t := 0.0          # menunggu bola sampai di kaki, lalu juggling
var _paksa = null               # disuruh mundur: berjalan sendiri ke titik ini
var _paksa_t := 0.0
var _teks := ""
var _kampung: Node3D
var _lapis: CanvasLayer
var _lancar
var _bayang = null
var _papan_rumah: Node3D = null      # papan nama di halaman rumah pilihan pemain
var _putar := 0.0               # arah kamera
var _angguk := 0.10
var _pandang := Vector3.ZERO    # arah tatapan saat tidak ada yang dilihat
var _bebas_t := 0.0             # detik sejak kamera digeser sendiri
var _titik := Vector3.ZERO
var _jauh := JAUH_KAMERA
var _ancang := -1.0             # tombol bola ditahan
var _tendang_t := -1.0
var _tendang := {}
var _jeda_ambil := 0.0
var _r := RandomNumberGenerator.new()
var _cebur := false             # bolanya sedang jatuh ke kali
var _topeng_bola := 1
var _sapa_global := 0.0
var _tepi_t := 0.0
var _kabar := {}                # catatan perjalanan dari laga terakhir

func _ready() -> void:
	Settings.pasang_fps(true)
	_r.randomize()
	Data.jelajah["kali"] = int(Data.jelajah.get("kali", 0)) + 1
	if Legenda.ada():
		tim = Data.tim_laga(Legenda.timku())
		nomor = int(Legenda.aku()["posisi"])
	else:
		tim = Data.tim_laga(Data.tim)
	Lapangan.warna_rumah = tim["jersey"]
	Pemain.Rupa.cermin = false
	Daerah.aktif = Daerah.buka(Rumah.daerah() if Rumah.daerah() != "" else Daerah.BAWAAN)
	if Daerah.aktif == null:      # paketnya terhapus atau rusak: pulang ke yang ikut di dalam game
		Rumah.atur_daerah("")
		Daerah.aktif = Daerah.buka(Daerah.BAWAAN)
	Lapangan.markas = Klubku.rupa()
	Lapangan.build(self, Settings.quality, "gang", true)
	Lapangan.Medan.pakai_lapis(true)
	_kampung = Kampung.bangun(self)
	Desa.bangun(_kampung, _kampung.get_node("Dinding"))
	if Daerah.aktif != null:
		hampar = Hampar.new()
		add_child(hampar)
		hampar.siap(Daerah.aktif)
		Lapangan.Medan.luar = hampar.alas
		if not Daerah.aktif.kode in Daerah.IKUT:
			_perbarui_peta.call_deferred()
		tantangan.siap(self, Daerah.aktif, hampar.tambahan)
		if Perjalanan.kabar.has("kapten"):
			hampar.siapkan(tantangan.isi["tim"][int(Perjalanan.kabar["kapten"])]["di"])
		elif Perjalanan.kabar.is_empty() and not rumahku().is_empty():
			hampar.siapkan(rumahku()[1])
		else:
			hampar.siapkan(Vector2(Kampung.RUMAH.x, Kampung.RUMAH.z))
		for w in find_children("*", "WorldEnvironment", true, false):
			(w as WorldEnvironment).environment.fog_depth_begin = Hampar.KABUT[0]
			(w as WorldEnvironment).environment.fog_depth_end = Hampar.KABUT[1]
		_batas_pandang()
	Lapangan.tampil_penonton(false)
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.12
	cam.far = 420.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.current = true
	ball = Bola.new()
	add_child(ball)
	ball.setup()
	_topeng_bola = ball.collision_mask
	me = Pemain.new()
	add_child(me)
	me.setup(self, 0, 4, _baju(), _benih())
	me.set_nama(namaku(), int(tim["pemain"][nomor].get("nomor", 10)))
	Tas.pasang(me.model, int(me.kit["Tampil"].get("tas", 0)))
	me.batas = Vector2(1e5, 1e5) if hampar != null else Vector2(200, 200)
	me.pakai_luwes()
	me.collision_mask = Kampung.LAPIS
	semua = [me]
	team_players = [[me], []]
	me.taruh(Kampung.RUMAH, Vector3.RIGHT)
	simpan_bola()
	_isi_warga()
	ramai = Ramai.new()
	ramai.siap(self)
	if hampar != null:
		lalin = LaluLintas.new()
		add_child(lalin)
		lalin.siap(self, Daerah.aktif)
		luar = lalin.orang
	tumpangan = Tumpangan.new()
	add_child(tumpangan)
	tumpangan.siap(self)
	karier.siap(self)
	kartu = KartuEmas.new()
	add_child(kartu)
	kartu.siap(self)
	pasang_bayang()
	_lancar = Lancar.new(get_viewport())
	_lancar.pasang.call_deferred()
	_lapis = CanvasLayer.new()
	_lapis.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_lapis)
	hud = Hud.new()
	_lapis.add_child(hud)
	hud.game = self
	hud.peta.game = self
	hud.aksi_tekan.connect(_tekan)
	hud.aksi_lepas.connect(_lepas)
	hud.jeda_ditekan.connect(toggle_pause)
	_putar = -PI * 0.5
	_titik = me.global_position + Vector3(0, TINGGI_KAMERA, 0)
	_kamera(100.0)
	Suara.musik("")
	hud.pesan(Perjalanan.nama_bab() if tantangan.isi["warga"].is_empty() else tantangan.nama, tujuan())
	if not Perjalanan.kabar.is_empty():      # baru pulang dari GOR atau arena
		_kabar = Perjalanan.kabar
		Perjalanan.kabar = {}
		var latih: bool = _kabar.has("melatih") or _kabar.has("klubku")
		var p = cari(KarierKampung.PEMILIK if _kabar.has("klubku") else KarierKampung.PELATIH if _kabar.has("liga") or latih and KarierKampung.Melatih.asisten() else KarierKampung.PAK_RT if latih else (tantangan.isi["tim"][int(_kabar["kapten"])]["kapten"] if _kabar.has("kapten") else "Bang Ujang"))
		var di: Vector3 = p.global_position + (p.arah_rumah * 2.0 if latih or _kabar.has("liga") or _kabar.has("kapten") else Vector3(-2.2, 0, -1.4))
		var ke: Vector3 = ((p.global_position - di) * Vector3(1, 0, 1)).normalized()
		me.taruh(di, ke)
		arahkan_kamera(ke.rotated(Vector3.UP, 0.12))
		_kamera(100.0)
		if latih:
			sesudah_pindah()
			if _kabar.has("klubku"):
				karier.sambut_klub(p, _kabar["klubku"])
			else:
				karier.sambut_melatih(p, _kabar["melatih"])
		elif _kabar.has("liga"):
			karier.sambut(p, _kabar["liga"])
		elif _kabar.has("kapten"):
			sesudah_pindah()
			tantangan.sambut(p, _kabar)
		else:
			_sambut(p)
	elif not rumahku().is_empty():
		var rk := rumahku()
		pindah(rk[1], rk[2])
		_kamera(100.0)
	_papan_rumahku()
	ramai.siapkan_milik()
	_deru = preload("res://scripts/deru.gd").new()
	add_child(_deru)
	var naik := String(Data.jelajah.get("tiba", ""))
	if naik != "":
		Data.jelajah.erase("tiba")
		if lalin != null:
			_tiba(naik)
	online = KampungOnline.new()
	add_child(online)
	online.siap(self)
	tree_exiting.connect(_bereskan)

## Bayangan ringan untuk semua badan; dipasang ulang saat pemain online datang atau pergi.
func pasang_bayang() -> void:
	if not Bayang.perlu():
		return
	if _bayang != null:
		_bayang.queue_free()
	_bayang = Bayang.new()
	add_child(_bayang)
	_bayang.siapkan([me.model] + (orang + luar).map(func(p) -> Node3D: return p.model), ball, "gang")
	_bayang.custom_aabb = AABB(Vector3(-2e4, -1, -2e4), Vector3(4e4, 4, 4e4))
	_bayang.visible = laga == null

## coba: barang yang sedang dicoba di toko olahraga, belum tentu milikmu.
func _baju(coba := {}) -> Dictionary:
	return Pemain.Rupa.seragam(Toko.busana(Perjalanan.berbaju(tim, Perjalanan.baju()), nomor, coba), nomor)

func coba_baju(coba: Dictionary) -> void:
	me.kit = _baju(coba)
	Pemain.dandani(me.model, me.kit, _benih())
	Tas.lepas(me.model)
	Tas.pasang(me.model, int(me.kit["Tampil"].get("tas", 0)))

## Ganti baju di tempat, dari tas atau sesudah satu bab tamat.
func ganti_baju() -> void:
	coba_baju({})
	me.set_nama(namaku(), int(tim["pemain"][nomor].get("nomor", 10)))
	set_darah(darah_muka)
	online.rupa_berubah()

func set_darah(n: float) -> void:
	darah_muka = n
	Warga.lumuri(me.model, clampf(n, 0.0, 1.0) if Settings.darah else 0.0)

# ------------------------------------------------------------------ tas
func simpan_bola() -> void:
	di_tas = true
	_simpan_t = -1.0
	ball.holder = null
	ball.visible = false
	ball.freeze = true
	ball.collision_layer = 0
	ball.place(me.global_position + Vector3(0, 0.12, 0))

## Titik bola waktu dipegang: menempel di telapak kanan, bukan menembusnya.
func _tangan() -> Vector3:
	var sk: Skeleton3D = me.model.find_children("*", "Skeleton3D", true, false)[0]
	if _telapak == Vector3.ZERO:
		var h := sk.get_bone_global_rest(sk.find_bone("hand_r")).affine_inverse()
		var t := func(n: String) -> Vector3: return h * sk.get_bone_global_rest(sk.find_bone(n)).origin
		var jari: Vector3 = t.call("middle_01_r")
		var luar := ((t.call("index_01_r") as Vector3) - (t.call("pinky_01_r") as Vector3)).cross(jari).normalized()
		if luar.dot((t.call("thumb_02_r") as Vector3) - jari) < 0.0:
			luar = -luar
		_telapak = jari * 0.85 + luar * 0.125
	return sk.global_transform * (sk.get_bone_global_pose(sk.find_bone("hand_r")) * _telapak)

func keluarkan_bola(langsung := false) -> void:
	if langsung:
		_ambil_t = -1.0
		if di_tas or _simpan_t >= 0.0:
			_simpan_t = -1.0
			di_tas = false
			ball.visible = true
			ball.freeze = false
			ball.collision_layer = 4
		ball.place(me.global_position + me.facing * 0.45)
		ball.holder = me
		ball.last_touch = me
	elif di_tas and _ambil_t < 0.0:
		_taruh_gelas()
		_ambil_t = 0.6
		me.aksi("ambil_tas")

## Memungut bola lalu memasukkannya lewat bahu. Yang jauh langsung dianggap sudah di tas.
func masukkan_bola() -> void:
	if di_tas or _simpan_t >= 0.0:
		return
	_taruh_gelas()
	if me.lintas != "":
		me.selesai_juggling()
	if flat_dist(me.global_position, ball.global_position) > 2.2:
		simpan_bola()
		return
	_simpan_t = 0.0
	_simpan_dari = ball.global_position
	ball.holder = null
	ball.freeze = true
	ball.collision_layer = 0
	me.aksi("simpan_tas")

func boleh_tas() -> bool:
	return laga == null and ngobrol == null and not (misi != null and misi.diam()) and sikap() == "jalan" and not get_tree().paused and hud._hitam_ke <= 0.0

## Pilihan dari roda tas.
func pakai(apa: String) -> void:
	var b := apa.split(":")
	match b[0]:
		"bola":
			if di_tas:
				keluarkan_bola()
			else:
				masukkan_bola()
		"es":
			minum()
		"jalan":
			toggle_pause()
		"juggling":
			if me.lintas != "":
				me.selesai_juggling()
				return
			_juggling_t = 4.0
			if di_tas:
				keluarkan_bola()
			elif ball.holder != me:
				keluarkan_bola(true)
		"gaya":
			bergaya(b[1])
		"ucap":
			online.ucap(int(b[1]))
		"kendaraan":
			karier.panggil(b[1])
		"baju":
			var i := int(b[1])
			var toko: bool = b[1] == "toko"
			if toko and Toko.pakai("ganti") != 1 or not toko and i <= Perjalanan.bab() and (i != Perjalanan.baju() or Toko.pakai("ganti") == 1):
				Toko.rapikan()["pakai"]["ganti"] = int(toko)
				if not toko:
					Data.jelajah["pakai"] = i
				Data.simpan()
				_taruh_gelas()
				_baju_t = 0.42
				me.aksi("ganti_baju")
				_sorot(2.2)

## Kamera sebentar pindah ke depan, lalu kembali ke tempatnya semula.
func _sorot(lama: float) -> void:
	if _sorot_t <= 0.0:
		_sorot_asal = _putar
	_sorot_t = lama + 0.6

## Joget, salto, dan lainnya; yang melihat ikut menanggapi.
func bergaya(klip: String) -> void:
	online.bergaya(klip)
	_taruh_gelas()
	if me.lintas != "":
		me.selesai_juggling()
	me.aksi(klip)
	_gaya_t = me.action_t
	_sorot(minf(_gaya_t, 3.0))
	for p in semua_warga():
		if p.visible and p.naik == null and flat_dist(p.global_position, me.global_position) < 8.0:
			p.tonton(klip)

func henti_gaya() -> void:
	_juggling_t = 0.0
	_sorot_t = 0.0
	if _gaya_t > 0.0:
		_gaya_t = 0.0
		me.hentikan_aksi()
	_taruh_gelas()
	if _simpan_t >= 0.0:
		simpan_bola()
	if _baju_t >= 0.0:
		_baju_t = -1.0
		ganti_baju()

func _taruh_gelas() -> void:
	_minum_t = 0.0
	if _gelas != null:
		_gelas.queue_free()
		_gelas = null
		me.lapis_lengan = ""

func _pegang_gelas() -> void:
	if _gelas != null:
		return
	var sk: Skeleton3D = me.model.find_children("*", "Skeleton3D", true, false)[0]
	_gelas = BoneAttachment3D.new()
	_gelas.bone_name = "hand_r"
	sk.add_child(_gelas)
	_gelas.add_child(Tas.gelas())

func _gerak_tas(dt: float) -> void:
	if _minum_t > 0.0:
		_minum_t -= dt
		me.lapis_lengan = "minum"
		if _minum_t <= 0.0:
			_taruh_gelas()
	if _baju_t >= 0.0:
		_baju_t -= dt
		if _baju_t < 0.0:
			ganti_baju()
	if _gaya_t > 0.0:
		_gaya_t -= dt
		if hud.joy.length() > 0.35 and me.action_salto <= 0.0:
			_gaya_t = 0.0
			me.hentikan_aksi()
	if _simpan_t >= 0.0:
		_simpan_t += dt
		var t := _simpan_dari.lerp(_tangan(), smoothstep(0.08, 0.27, _simpan_t))
		ball.global_position = t.lerp(me.global_position - me.facing * 0.27 + Vector3(0, 1.36, 0), smoothstep(0.6, 0.84, _simpan_t))      # lewat bahu, turun ke mulut tas
		if _simpan_t > 0.84:
			simpan_bola()
	if _juggling_t > 0.0:
		_juggling_t -= dt
		if ball.holder == me and me.lintas == "" and not me.siap and me.flat_speed() < 1.0:
			_juggling_t = 0.0
			me.mulai_juggling()

func minum() -> void:
	var n := int(Data.jelajah.get("es", 0))
	if n > 0 and tenaga < 100.0:
		_minum_t = 1.9
		_pegang_gelas()
		Data.jelajah["es"] = n - 1
		tenaga = minf(100.0, tenaga + 50.0)
		set_darah(minf(darah_muka, 1.0 - tenaga / 100.0))
		Suara.main("koin", 0.5, 0.8)
		Data.simpan()

func _bereskan() -> void:
	Daerah.aktif = null
	Engine.time_scale = 1.0
	preload("res://scripts/barang.gd").lupakan()
	preload("res://scripts/kampung3d.gd").lupakan()
	Laporan.simpan()
	Lancar.menu(get_viewport())
	Settings.pasang_fps(false)

func namaku() -> String:
	return String(tim["pemain"][nomor].get("nama", "Kamu"))

func _benih() -> int:
	var w: Array = tim.get("wajah", [])
	return int(w[nomor]) if nomor < w.size() else int(tim.get("benih", 0)) + nomor

# ------------------------------------------------------------------ warga
func _isi_warga() -> void:
	var nm := namaku().split(" ")[0]
	var daftar := [
		{"nama": "Bang Ujang", "jenis": "penantang", "di": Vector3(-26.6, 0, 8.4), "arah": Vector3(-1, 0, -0.35), "benih": 23,
			"baju": {"baju": Color("1f7a4d"), "aksen": Color("f4f4f4"), "motif": 4, "pendek": true, "celana": Color("16181d"), "badan": 1, "rambut": 5},
			"sapaan": ["Nah, ini dia orangnya!", "Eh, %s! Berani main?" % nm, "Lapangan kosong nih!"],
			"obrolan": ["Anak gang sini belum pernah kalah sore-sore begini. Berani lawan kami?"]},
		{"nama": "Bu Tini", "jenis": "tetangga", "ujian": "giring", "di": Vector3(-48.0, 0, 5.3), "arah": Vector3(0.4, 0, 1), "benih": 6, "teman": 2,
			"baju": {"tudung": true, "rok": true, "kerudung": Warga.SETELAN[1][0], "baju": Warga.SETELAN[1][1], "celana": Warga.SETELAN[1][2]},
			"sapaan": ["Eh, %s! Mau ke lapangan?" % nm, "Hati-hati bolanya, ya."],
			"obrolan": ["Jangan pulang magrib, ya. Nanti dicari ibumu.", "Si Ujang dari tadi di lapangan. Katanya cari lawan.", "Dulu bapakmu juga jago main bola di sini."]},
		{"nama": "Bu Ratna", "jenis": "tetangga", "di": Vector3(-46.9, 0, 5.5), "arah": Vector3(-0.4, 0, 1), "benih": 15, "teman": 1,
			"baju": {"tudung": true, "kerudung": Warga.SETELAN[4][0], "baju": Warga.SETELAN[4][1], "celana": Warga.SETELAN[4][2]},
			"sapaan": ["Sore, %s!" % nm, "Wah, rajin latihan ya."],
			"obrolan": ["Anakku yang pakai seragam SD itu minta diajari menendang, lho.", "Menang nanti, ibu traktir es teh.", "Suara bolanya sampai ke dapur, untung tidak kena kaca."]},
		{"nama": "Pak Haji Darmo", "jenis": "tetangga", "ujian": "juggling", "di": Vector3(-59.6, 0, 9.3), "arah": Vector3(0.2, 0, -1), "benih": 22,
			"baju": {"tua": true, "lengan": true, "baju": Color("e9e4d8"), "celana": Color("3f4a3c"), "motif": 0, "badan": 0, "rambut": 0},
			"sapaan": ["Mau latihan lagi, Nak?", "Sore yang bagus buat main bola."],
			"obrolan": ["Main bola itu pakai kepala, Nak. Kakinya tinggal ikut.", "Dulu lapangan itu tanah. Sekarang sudah disemen warga, patungan.", "Kalau capek, duduk dulu. Badan juga perlu istirahat."]},
		{"nama": "Kang Asep", "jenis": "jalan", "ujian": "tembok", "di": Vector3(-36.0, 0, 7.8), "arah": Vector3(-1, 0, 0), "benih": 31,
			"rute": [Vector3(-36.0, 0, 8.0), Vector3(-44.0, 0, 7.6), Vector3(-57.0, 0, 6.3), Vector3(-62.0, 0, 5.6), Vector3(-52.0, 0, 6.0), Vector3(-39.0, 0, 6.2)],
			"baju": {"baju": Color("c9793a"), "aksen": Color("7a3f1c"), "motif": 7, "celana": Color("33456a"), "badan": 0, "rambut": 9},
			"sapaan": ["Oi, %s!" % nm, "Mau ke mana?", "Bolanya bagus tuh!"],
			"obrolan": ["Saya mah keliling saja, biar sehat.", "Kemarin Ujang menang lagi. Kamu dong yang lawan.", "Tendang ke tembok gambar itu, pantulannya enak."]},
		{"nama": "Dodo", "jenis": "anak", "ujian": "oper", "di": Vector3(-42.0, 0, 7.2), "arah": Vector3(1, 0, 0), "benih": 4,
			"baju": {"anak": true, "pendek": true, "baju": Color("e0a02c"), "aksen": Color("1f3f6e"), "motif": 4, "celana": Color("2b3a5c"), "rambut": 1, "tinggi": 0.71}},
		{"nama": "Rian", "jenis": "anak", "di": Vector3(-43.4, 0, 6.6), "arah": Vector3(1, 0, 0), "benih": 9,
			"baju": {"anak": true, "pendek": true, "baju": Color("e9e7e1"), "celana": Color("a81f26"), "rambut": 3, "tinggi": 0.76}},
		{"nama": "Sari", "jenis": "anak", "di": Vector3(-41.2, 0, 6.2), "arah": Vector3(1, 0, 0), "benih": 12,
			"baju": {"anak": true, "wanita": true, "pendek": true, "baju": Color("d9748c"), "aksen": Color("f4e3d3"), "motif": 1, "celana": Color("3a2a55"), "rambut": 8, "tinggi": 0.73}},
		{"nama": "Gepeng", "jenis": "preman", "di": Vector3(-35.6, 0, 6.2), "arah": Vector3(-1, 0, 0), "benih": 38,
			"baju": {"baju": Color("1b1c20"), "aksen": Color("3a3b40"), "motif": 0, "celana": Color("33456a"), "badan": 1, "rambut": 4, "muka": 8},
			"sapaan": ["Heh, mau ke mana?"], "obrolan": ["Oke, oke. Aku kapok. Lewat saja.", "Kalau ada yang ganggu, bilang ke aku."]},
		{"nama": "Jabrik", "jenis": "preman", "di": Vector3(-35.2, 0, 8.0), "arah": Vector3(-1, 0, 0), "benih": 11,
			"baju": {"baju": Color("6d1f22"), "aksen": Color("1b1c20"), "motif": 4, "celana": Color("23262d"), "badan": 1, "rambut": 7, "muka": 13},
			"sapaan": ["Bayar dulu kalau mau lewat!"], "obrolan": ["Pukulanmu boleh juga.", "Santai, Bos. Kita teman sekarang."]},
	]
	daftar.append({"nama": KarierKampung.PELATIH, "jenis": "tetangga", "di": Vector3(-53.4, 0, 8.7), "arah": Vector3(-0.25, 0, -1), "benih": 27,
			"baju": {"baju": Color("17365f"), "aksen": Color("f2c230"), "motif": 4, "celana": Color("15171c"), "badan": 1, "rambut": 2, "tua": true},
			"sapaan": ["%s! Sini sebentar." % nm, "Sudah latihan hari ini?"], "obrolan": ["Disiplin dulu, baru bakat."]})
	var kecewa := KarierKampung.pemain_kecewa()
	if not kecewa.is_empty():
		daftar.append(kecewa)
	daftar.append_array(Ramai.orang(nm, daftar.size()))
	daftar.append_array(tantangan.orang(nm))
	for o in daftar:
		var p = Tetangga.new()
		add_child(p)
		p.siap_warga(self, o["baju"], int(o["benih"]))
		p.batas = me.batas
		p.nama = o["nama"]
		p.jenis = o["jenis"]
		p.rumah = o["di"]
		p.rumah_asal = o["di"]
		p.ujian = o.get("ujian", "")
		p.arah_rumah = (o["arah"] as Vector3).normalized()
		p.arah_asal = p.arah_rumah
		p.rute = o.get("rute", [])
		p.sapaan = o.get("sapaan", ["Bang %s!" % nm, "Ayo main, Bang!", "Oper sini, Bang!"])
		p.obrolan = o.get("obrolan", ["Bang, ajari aku menendang kencang!", "Kalau sudah besar aku mau jadi kiper.", "Ayo, Bang, oper-operan!"])
		p.set_meta("sejak", int(o.get("sejak", 0)))
		p.hadir = Perjalanan.bab() >= int(o.get("sejak", 0))
		_nama[p.nama] = p
		if o.has("kapten"):
			p.set_meta("kapten", o["kapten"])
		if o.has("kecewa"):
			p.set_meta("kecewa", o["kecewa"])
		if o.has("cat"):
			p.set_meta("cat", o["cat"])
		p.taruh(p.rumah, p.arah_rumah)
		orang.append(p)
	for i in daftar.size():
		if daftar[i].has("teman"):
			orang[i].teman = orang[int(daftar[i]["teman"])]


func cari(n: String):
	return _nama.get(n)

# ---- pertanyaan dari tetangga.gd
## Orang ini sedang dicari cerita: ia berhenti kalau didekati, dan tombol bicara mendahulukannya.
func menunggu(p) -> bool:
	return misi.menunggu(p) if misi != null else tantangan.menunggu(p) or Perjalanan.misi().get("dari", "") == p.nama

## Supaya tidak semua orang menyapa bersamaan.
func boleh_sapa(_p) -> bool:
	if _sapa_global > 0.0 or ngobrol != null:
		return false
	_sapa_global = 2.6
	return true

func dekat_kamera(p, jarak: float) -> bool:
	return p.global_position.distance_to(me.global_position) < jarak

## Sedikit menyamping supaya orang tidak saling tembus.
func hindar(p) -> Vector3:
	var v := Vector3.ZERO
	for q in semua_warga() + [me]:
		if q == p:
			continue
		var j: Vector3 = p.global_position - q.global_position
		j.y = 0
		var n := j.length()
		if n < 1.0 and n > 0.01:
			v += j / n * (1.0 - n) * 1.2
	return v

## Anak yang mendapat bola mengoper ke pemain kalau ia dekat, kalau tidak ke temannya.
func tujuan_oper(dari) -> Vector3:
	if ujian != null and ujian.jenis == "oper":
		return me.global_position + me.velocity * 0.3
	if me.global_position.distance_to(dari.global_position) < 13.0 and _r.randf() < 0.7:
		return me.global_position + me.velocity * 0.4
	var anak := orang.filter(func(q) -> bool: return q.jenis == "anak" and q != dari)
	return anak[_r.randi_range(0, anak.size() - 1)].global_position

# ---- pertanyaan dari player.gd
func lelah(_p) -> float:
	return 0.0

func jurus(_t: int, _n: String) -> bool:
	return false

func dikendali(p) -> bool:
	return p == me

func sentuh_juggling(_p) -> void:
	me.sentuhan += 1
	if ujian != null:
		ujian.sentuh()
	Suara.main("sentuh", 0.7, _r.randf_range(0.95, 1.08), ball.global_position)
	if me.sentuhan >= 5 and ujian == null:
		hud.set_angka(me.sentuhan)

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ------------------------------------------------------------------ tiap langkah
func _physics_process(dt: float) -> void:
	if laga != null:
		return
	waktu += dt
	_sapa_global = maxf(0.0, _sapa_global - dt)
	_jeda_ambil = maxf(0.0, _jeda_ambil - dt)
	_gerak_tas(dt)
	if misi != null:
		misi.langkah(dt)
		if misi.hasil != "":
			_akhir_misi()
	_arahkan(dt)
	_aku(dt)
	_atur_pengejar()
	for p in semua_warga():
		if p.jenis == "online":
			p.ikuti_kabar(dt)
		if p.visible:
			p.langkah_warga(dt)
	tumpangan.langkah(dt)
	karier.langkah(dt)
	if ribut != null:
		var h: String = ribut.langkah(dt)
		if h != "":
			_akhir_ribut(h)
	elif ujian != null:
		var h: String = ujian.langkah(dt)
		if h != "":
			_akhir_ujian(h)
	elif not tumpangan.menumpang():
		_hadang()
	if ribut == null:
		tenaga = minf(100.0, tenaga + 1.6 * dt)
		if darah_muka > 0.0 and 1.0 - tenaga / 100.0 < darah_muka - 0.06:
			set_darah(maxf(0.0, 1.0 - tenaga / 100.0))
	if not tumpangan.menumpang():
		_senggol()
	_bola_hilang()
	if hampar != null:
		_tepi_daerah()

## Petak daerah ikut pemain. Di ujung peta pemain ditahan: di seberangnya kecamatan lain.
func _tepi_daerah() -> void:
	var b := badan()
	var p := Vector2(b.global_position.x, b.global_position.z)
	var v: Vector3 = b.velocity if "velocity" in b else Vector3.ZERO
	hampar.pusat = p + Vector2(v.x, v.z).limit_length(9.0) * 1.2      # sedikit di depan arah jalannya
	var r: Rect2 = Denah.batas()
	if not r.has_point(p):
		p = p.clamp(r.position, r.end)
		b.global_position = Vector3(p.x, b.global_position.y, p.y)
		if _tepi_t <= 0.0:
			_tepi_t = 6.0
			hud.pesan("Ujung %s" % Daerah.aktif.nama, "Di seberang sana kecamatan lain")
	_tepi_t = maxf(0.0, _tepi_t - get_physics_process_delta_time())

func _aku(dt: float) -> void:
	var etalase = hud.toko_olahraga()
	if etalase != null:      # mencoba barang: berdiri di tempat, berputar pelan dengan langkah kaki
		me.move_dir = Vector3.ZERO
		me.sprinting = false
		me.siap = false
		me.hadap = me.global_position + etalase.hadap() * 3.0
		return
	var diam: bool = ngobrol != null or misi != null and misi.diam() or _simpan_t >= 0.0 and _simpan_t < 0.55 or _gaya_t > 0.0 or _baju_t >= 0.0 or _juggling_t > 0.0 or ujian != null and (ujian.jenis == "juggling" or ujian.membidik())
	var v: Vector2 = Vector2.ZERO if diam else hud.joy
	var maju := Vector3(-sin(_putar), 0, -cos(_putar))
	var kanan := Vector3(-maju.z, 0, maju.x)
	var arah := (kanan * v.x - maju * v.y).limit_length(1.0)
	if tumpangan.menumpang():
		me.move_dir = Vector3.ZERO
		me.hadap = null
		me.tatap = null
		ball.global_position = me.global_position + Vector3(0, 0.12, 0)
		return
	if me.naik != null:
		_bersepeda(arah, dt)
		return
	me.move_dir = arah
	me.sprinting = hud.is_down("lari")
	me.base_speed = lerpf(2.0, 4.3, clampf(arah.length() * 1.15, 0.0, 1.0))      # stik didorong sedikit: jalan santai
	me.sprint_speed = 6.6
	if arah.length() > 0.05:
		me.move_dir = arah.normalized() * clampf(arah.length() * 1.3, 0.6, 1.0)
	if ujian != null and ujian.jenis == "tembok" and me.global_position.z < Ujian.GARIS_Z + 0.15:
		me.move_dir.z = maxf(0.0, me.move_dir.z)
	me.stamina = 1.0
	if _paksa != null:
		var pj: Vector3 = _paksa - me.global_position
		pj.y = 0
		_paksa_t -= dt
		me.sprinting = false
		me.move_dir = pj.normalized()
		if pj.length() < 0.4 or _paksa_t <= 0.0:
			_paksa = null
	if _ambil_t >= 0.0:
		_ambil_t -= dt
		if _ambil_t < 0.16:      # sudah di tangan, lalu dijatuhkan ke kaki
			ball.visible = true
			ball.global_position = _tangan()
		if _ambil_t < 0.0:
			di_tas = false
			ball.freeze = false
			ball.collision_layer = 4
			var t := _tangan()
			ball.place(t)
			ball.global_position = t
			ball.reset_physics_interpolation()
			var jatuh := sqrt(maxf(t.y - 0.11, 0.05) / 4.9)
			ball.linear_velocity = (me.global_position + me.facing * 0.4 - t) * Vector3(1, 0, 1) / jatuh + me.velocity
			ball.last_touch = me
			_jeda_ambil = 0.12
	elif di_tas:
		ball.global_position = me.global_position + Vector3(0, 0.12, 0)
	if ribut != null:
		me.base_speed = 2.8
		me.sprinting = false
		me.hadap = null
		return
	if ngobrol != null:
		me.hadap = ngobrol.global_position
		me.tatap = ngobrol.kepala()
	elif ujian != null and ujian.membidik():
		me.hadap = ujian.titik_bidik()
		me.tatap = ujian.titik_bidik()
	elif _minum_t > 0.0:
		me.tatap = me.global_position + me.facing * 9.0 + Vector3(0, 1.5, 0)
	else:
		me.tatap = null
		if ujian != null:
			me.hadap = null
		if ball.holder != me and (di_tas or me.global_position.distance_to(ball.global_position) > 6.0):
			var t = terdekat(6.0)
			me.tatap = t.kepala() if t != null else _lihat_ke(dt)
	# mengambil bola yang lewat di kaki
	var j := flat_dist(me.global_position, ball.global_position)
	if di_tas or _simpan_t >= 0.0:
		return
	if ball.holder == null and _jeda_ambil <= 0.0 and me.kick_cool <= 0.0 and j < 0.8 and ball.global_position.y < 0.9 and ball.linear_velocity.length() < 13.0 and ngobrol == null:
		ball.holder = me
		ball.last_touch = me
		if ball.linear_velocity.length() > 4.0:
			me.kontrol(ball.global_position)
			Suara.main("kontrol", 0.6, 1.0, me.global_position)
	if _tendang_t >= 0.0:
		_tendang_t -= dt
		if _tendang_t < 0.0:
			me.siap = false
			if ball.holder == me:
				ball.kick(_tendang["v"] if not _tendang.has("ke") else _lengkung(_tendang["ke"]), me)
				_jeda_ambil = 0.45
				Suara.main("tendang" if _tendang["keras"] else "oper", 0.8, 1.0, me.global_position)
	if ujian == null and not (misi != null and misi.L.get("j") == "sasaran") and ball.holder == me and _ancang >= 0.0 and waktu - _ancang > 0.35 and hud.joy.length() < 0.15 and me.lintas == "" and not me.siap:
		me.mulai_juggling()

## Di atas sepeda: stik mengarahkan, LARI mengayuh kencang.
func _bersepeda(arah: Vector3, dt: float) -> void:
	me.move_dir = Vector3.ZERO
	me.hadap = null
	me.tatap = null
	ball.global_position = me.global_position + Vector3(0, 0.12, 0)
	if me.naik.kayuh(arah, hud.is_down("lari"), dt):
		guncang = 0.8
		karier.ojek.benturan()
		Suara.main("tekel", 0.8, 0.8, me.global_position)
		hud.sentil("Aduh!")

## Tangan dan badan dibereskan sebelum naik apa pun.
func siap_naik() -> void:
	henti_gaya()
	if me.lintas != "":
		me.selesai_juggling()
	if not di_tas or _simpan_t >= 0.0:
		simpan_bola()
	_ambil_t = -1.0
	_ancang = -1.0
	me.siap = false

func naiki(b) -> void:
	siap_naik()
	Suara.main("klik", 0.5, 0.8)
	b.naiki(me)
	if b is Motor:
		Topi.helm(me.model, "hitam")

func turun() -> void:
	if me.naik != null and not tumpangan.menumpang():
		if me.naik is Motor:
			Topi.lepas(me.model)
		me.naik.turuni()
		Suara.main("klik", 0.4, 0.7)

func _atur_pengejar() -> void:
	pengejar = null
	if ball.holder != null or di_tas or _simpan_t >= 0.0 or ujian != null and ujian.jenis != "oper":
		return
	var dekat := 12.0
	for p in semua_warga():
		if p.jenis != "anak" or not p.visible:
			continue
		var j := flat_dist(p.global_position, ball.global_position)
		if j < dekat:
			dekat = j
			pengejar = p
	# bola yang sedang kudatangi sendiri tidak direbut anak-anak
	if pengejar != null and flat_dist(me.global_position, ball.global_position) + 1.0 < dekat:
		pengejar = null

func semua_warga() -> Array:
	return orang + luar

func _senggol() -> void:
	for p in semua_warga():
		var j: Vector3 = me.global_position - p.global_position
		j.y = 0
		var n := j.length()
		if n < 0.62 and n > 0.01:
			me.sentak(j / n * (0.62 - n) * 0.6)
			p.sentak(-j / n * (0.62 - n) * 0.6)

## Warga terdekat yang bisa diajak bicara.
func terdekat(jarak := 2.4):
	var pilih = null
	for p in semua_warga():
		var j := flat_dist(p.global_position, me.global_position)
		if j < jarak and p.visible and (p.naik == null or p.jenis != "motor" or p.naik.laju < 1.0):
			jarak = j
			pilih = p
	return pilih

## Orang yang dicari cerita, kalau sudah sampai di dekatnya. Dari atas sepeda jangkauannya sedikit lebih jauh.
func ditunggu():
	if ribut != null or ujian != null:
		return null
	for q in orang:
		if q.visible and flat_dist(q.global_position, me.global_position) < (3.2 if me.naik != null else 2.4) and menunggu(q):
			return q
	return null

## Yang akan dikenai tombol NGOBROL: orang, atau sepeda kosong kalau lebih dekat.
func sasaran():
	var p = ditunggu()
	if p != null:
		return p
	if tumpangan.tahap == "tunggu" and tumpangan.jenis != "angkot" and tumpangan.terjangkau() != null:      # sudah ditunggu sopirnya
		return tumpangan.wahana
	p = terdekat()
	var b = ramai.dekat() if ribut == null and ujian == null else null
	if b == null and ribut == null and ujian == null:
		b = tumpangan.terjangkau()
	if b != null and (p == null or flat_dist(b.global_position, me.global_position) < flat_dist(p.global_position, me.global_position)):
		return b
	return p

## Bola yang masuk kali tercebur lalu dilempar balik; yang keluar kampung kembali ke kaki.
func _bola_hilang() -> void:
	var b: Vector3 = ball.global_position
	if not di_tas and _simpan_t < 0.0 and b.y < 0.2 and Denah.kali().grow(-0.9).has_point(Vector2(b.x, b.z)) and absf(b.x - 4.0) > 1.55:
		if not _cebur:
			_cebur = true
			ball.holder = null
			ball.collision_mask = 0      # permukaan airnya lebih rendah dari jalan
		elif b.y < -0.85:
			_cebur = false
			ball.collision_mask = _topeng_bola
			Suara.main("cebur", 1.0, 1.0, b)
			hud.sentil("Nyemplung!")
			simpan_bola()
		return
	if _cebur:
		_cebur = false
		ball.collision_mask = _topeng_bola
	if b.y < -2.0 or not Denah.batas().grow(6.0).has_point(Vector2(b.x, b.z)):
		_panggil_bola()

## Memindahkan pemain ke tempat lain sekaligus kameranya; petak di sana sudah jadi sebelum layar terbuka.
func pindah(ke: Vector2, hadap: Vector2) -> void:
	if hampar != null:
		hampar.siapkan(ke)
	me.taruh(Vector3(ke.x, 0, ke.y), Vector3(hadap.x, 0, hadap.y))
	me.reset_physics_interpolation()
	if not di_tas:
		_panggil_bola()
	arahkan_kamera(Vector3(hadap.x, 0, hadap.y))
	sesudah_pindah()

func sesudah_pindah() -> void:
	_titik = me.global_position + Vector3(0, TINGGI_KAMERA, 0)
	if lalin != null:
		lalin.segarkan()

var _rumahku := []
var _rumahku_dari := []
## Rumah pilihan pemain di daerah ini: [tengah, titik di depan pintu, arah keluar], atau kosong. Hanya tersimpan di perangkatnya.
func rumahku() -> Array:
	if Daerah.aktif == null:
		return []
	var s: Array = Rumah.di(Daerah.aktif.kode)
	if s.size() < 6:
		return []
	if _rumahku_dari != s:      # peta yang diperbarui bisa menggeser rumahnya sedikit: tetap rumah yang sama
		_rumahku_dari = s.duplicate()
		var t := Vector2(s[0], s[1])
		_rumahku = [t, Vector2(s[2], s[3]), Vector2(s[4], s[5])]
		var h: Array = Daerah.aktif.rumah_dekat(t, 8.0)
		if not h.is_empty() and (h[0] as Vector2).distance_to(t) > 0.3:
			var d: Array = Daerah.aktif.depan(h)
			_rumahku = [h[0], d[0], d[1]]
	return _rumahku

func pilih_rumahku(h: Array) -> void:
	if h.is_empty():
		Rumah.atur(Daerah.aktif.kode, [])
		hud.sentil("Rumahmu kembali di Gang 27")
	else:
		var d: Array = Daerah.aktif.depan(h)
		Rumah.atur(Daerah.aktif.kode, [h[0].x, h[0].y, d[0].x, d[0].y, d[1].x, d[1].y])
		hud.sentil("Ini rumahmu sekarang. Main berikutnya mulai dari sini.")
		Suara.main("koin", 0.7, 1.0)
	_papan_rumahku()

## Papan nama keluarga di halaman rumah pilihan pemain.
func _papan_rumahku() -> void:
	if _papan_rumah != null:
		_papan_rumah.queue_free()
		_papan_rumah = null
	var rk := rumahku()
	if rk.is_empty():
		return
	_papan_rumah = Desa.papan_rumah("Rumah " + namaku())
	var kiri := Vector2(rk[2].y, -rk[2].x)
	var p: Vector2 = rk[1] + rk[2] * 0.4 + kiri * 2.0
	_papan_rumah.position = Vector3(p.x, 0, p.y)
	_papan_rumah.rotation.y = atan2(rk[2].x, rk[2].y)
	add_child(_papan_rumah)
	ramai.parkir(rk[1] + rk[2] * 0.9 - kiri * 1.9, kiri)

func _panggil_bola() -> void:
	ball.place(me.global_position + me.facing * 1.0)
	Suara.main("sentuh", 0.8)

# ------------------------------------------------------------------ tombol
func _tekan(n: String) -> void:
	if karier.toko != "":
		return
	if laga != null or get_tree().paused:
		return
	if ngobrol != null or misi != null and misi.diam():
		return
	if ribut != null:
		ribut.tekan(n)
		return
	if _gaya_t > 0.0 and n != "tas" and me.action_salto <= 0.0:
		_gaya_t = 0.0
		me.hentikan_aksi()
	if ujian != null and ujian.jenis == "juggling":
		if n == "bola" and ujian.ketuk() == "gagal":
			_akhir_ujian("gagal")
		return
	if tumpangan.menumpang():
		if n == "bicara":
			tumpangan.turun()
		elif n == "lari":
			tumpangan.lewati()
		return
	if me.naik != null:
		if n == "tas" and ditunggu() != null:
			turun()
		elif n == "bicara":
			var t = ditunggu()
			if t != null:
				bicara_dengan(t)
			else:
				turun()
		elif n == "bola":
			Suara.main("bel" if not me.naik is Motor else "klakson", 0.9, 1.0 if not me.naik is Motor else 1.3, me.global_position)
			for p in semua_warga():
				if p.visible and flat_dist(p.global_position, me.global_position) < 9.0:
					p.minggir()
		return
	match n:
		"tas":
			if boleh_tas():
				hud.roda.game = self
				hud.roda.buka()
		"bola":
			if di_tas:
				keluarkan_bola()
			elif ball.holder == me:
				_ancang = waktu
			elif flat_dist(me.global_position, ball.global_position) > (3.0 if ujian != null else 9.0):
				_panggil_bola()
		"bicara":
			var p = sasaran()
			if p is Ramai.Sepeda:
				naiki(p)
			elif p != null and (p is Ramai.Kendaraan or p == tumpangan.wahana):
				tumpangan.ketuk(p)
			elif p != null:
				bicara_dengan(p)

func _lepas(n: String, _lama: float) -> void:
	if laga != null:
		return
	if ribut != null:
		ribut.lepas(n)
		return
	if n == "bola" and _ancang >= 0.0:
		var lama := waktu - _ancang
		_ancang = -1.0
		if me.lintas != "":
			me.selesai_juggling()
		elif ball.holder == me and not me.siap:
			if ujian != null and ujian.jenis == "tembok":
				var t: Vector3 = ujian.titik_bidik()
				me.face_dir((t - me.global_position) * Vector3(1, 0, 1))
				tendang_bola(0.7)
				_tendang["ke"] = t
			else:
				tendang_bola(clampf(lama / 0.7, 0.0, 1.0))

## Kecepatan yang membuat bola melengkung tepat ke satu titik.
func _lengkung(ke: Vector3) -> Vector3:
	var j: Vector3 = ke - ball.global_position
	var datar := Vector3(j.x, 0, j.z)
	var t := maxf(0.15, datar.length() / 13.5)
	return datar / t * (1.0 + 0.5 * ball.linear_damp * t) + Vector3(0, (j.y + 4.9 * ball.gravity_scale * t * t) / t, 0)

func tendang_bola(kuat: float) -> void:
	var arah: Vector3 = me.move_dir if me.move_dir.length() > 0.2 else me.facing
	arah = arah.normalized()
	var keras := kuat > 0.45
	var laju := lerpf(8.5, 19.0, kuat)
	var incar = misi.incaran(arah) if misi != null else null
	if incar != null:
		arah = ((incar - me.global_position) * Vector3(1, 0, 1)).normalized()
		keras = true
	elif not keras:      # umpan pelan dibantu ke anak yang ada di depan
		for p in semua_warga():
			var j: Vector3 = p.global_position - me.global_position
			j.y = 0
			if p.jenis == "anak" and p.visible and j.length() < 14.0 and j.length() > 1.5 and arah.angle_to(j.normalized()) < 0.5:
				arah = j.normalized()
				laju = clampf(4.0 + j.length() * 0.8, 5.0, 12.0)
				break
	var klip := "tembak" if keras else "oper"
	var t: float = Pemain.TUMPU[klip][1] + Pemain.SESUDAH_KENA + 0.1 * me.facing.angle_to(arah) / PI
	t += me.tunda_kena(klip, t)
	me.siap = true
	me.arah_tendang = arah
	me.aksi(klip, -1.0, clampf((Pemain.TUMPU[klip][1] + Pemain.SESUDAH_KENA) / t, 0.6, 1.4))
	me._ayun_t = t
	me.menumpu(klip, t)
	_tendang_t = t
	_tendang = {"v": arah * laju + Vector3(0, 0.6 + kuat * 3.2, 0), "keras": keras}
	if incar != null:
		_tendang["ke"] = incar

# ------------------------------------------------------------------ mengobrol dan tantangan
func bicara_dengan(p) -> void:
	if p.jenis == "online":
		turun()
		henti_gaya()
		ngobrol = p
		_ancang = -1.0
		me.siap = false
		me.face_dir((p.global_position - me.global_position) * Vector3(1, 0, 1))
		pilihan = online.pilihan()
		online.bicara(p)
		return
	if misi != null:
		if misi.bicara(p):
			return
	elif Perjalanan.misi().get("dari", "") == p.nama:
		mulai_misi(Perjalanan.misi())
		return
	elif tantangan.bicara(p):
		return
	turun()
	henti_gaya()
	ngobrol = p
	p.diajak = true
	_ancang = -1.0
	me.siap = false
	Suara.main("klik", 0.5)
	if p.jenis == "penantang":
		_tawar_laga()
	elif p.jenis == "kapten" and misi == null:
		tantangan.ucap_kapten(p)
	elif p.nama == KarierKampung.PELATIH:
		karier.bicara_pelatih()
	elif p.has_meta("kecewa") and misi == null:
		karier.bicara_kecewa(p)
	elif p.jenis == "preman" and Perjalanan.dihadang():
		_ucap(["Bayar dulu kalau mau lewat!", "Ini gang kami. Putar balik!", "Berani juga kau ke sini.", "Kali ini kami tidak main-main."][mini(Perjalanan.bab(), 3)],
			[["Lawan", "ribut"], ["Mundur", "mundur"]])
	elif p.ujian != "" and not Perjalanan.tamat() and not Perjalanan.ujian().has(p.ujian):
		_tawar_ujian(p)
	else:
		_ucap(p.jawab(), _pilihan_biasa(p))

func _pilihan_biasa(p) -> Array:
	var o := [["Ngobrol lagi", "lanjut"]]
	if p.ujian != "":
		o.append(["Ujian lagi", "ujian"])
	if p.nama == "Bu Ratna" and int(Data.jelajah.get("es", 0)) < 9:
		o.append(["Es teh, 10 koin", "es"])
	if misi == null:
		for k in Cerita.KERJA:
			if Cerita.KERJA[k][1] == p.nama:
				o.append(["Kerja: %s" % String(Cerita.KERJA[k][0]).to_lower(), "kerja_" + k])
	if KarierKampung.PENJUAL.has(p.nama) and misi == null:
		o.push_front(KarierKampung.PENJUAL[p.nama])
	if p.nama == KarierKampung.PAK_RT and misi == null:
		o.push_front(["Tim yang kulatih" if KarierKampung.rt_menunggu() else "Jadi pelatih", "latih_tanya"])
	if misi == null:
		o = karier.pilihan_klub(p.nama) + o
	if p.nama == "Bang Togar" and misi == null and not karier.ojek.jalan():
		o.append(["Kerja: ngojek", "ojek_mulai"])
	if p.nama == "Bang Togar" and int(Data.jelajah.get("angkot", 0)) > 0 and not (misi != null and misi.genting()):
		o.append(["Naik, 5 koin", "angkot"])
	return o + [["Dadah", "dadah"]]

func _tawar_ujian(p) -> void:
	if p.ujian in ["tembok", "giring"] and Perjalanan.dihadang():      # tempatnya di dekat preman
		_ucap("Jalan ke sana dijaga preman. Usir dulu, baru aku kasih ujian.", [["Ngobrol", "lanjut"], ["Dadah", "dadah"]])
		return
	var s: Dictionary = Perjalanan.soal(p.ujian)
	var t: String = {"juggling": "Coba juggling %d kali. Ketuk pas bolanya kena kaki.", "oper": "Bang, oper-operan %d kali tanpa kelamaan. Berani?",
		"tembok": "Lihat tembok gambar itu? Kenai sasarannya %d kali.", "giring": "Antar bolanya ke lapangan lewat %d lingkaran. Awas direbut anak-anak!"}[p.ujian] % int(s["n"])
	_ucap(t, [["Mulai", "ujian"]] + (karier.pilihan_klub(p.nama) if misi == null else []) + [["Ngobrol", "lanjut"], ["Dadah", "dadah"]])

func _tawar_laga() -> void:
	var l: Dictionary = Perjalanan.lawan()
	if misi != null:
		_ucap("Bereskan dulu urusanmu. Lapangannya tidak ke mana-mana.", [["Siap", "tutup"]])
	elif not Perjalanan.misi().is_empty():
		_ucap("Sebentar, %s dari tadi cari kamu. Temui dulu, baru kita main." % Perjalanan.misi()["dari"], [["Siap", "tutup"]])
	elif Perjalanan.dihadang():
		_ucap("Ada preman bikin rusuh di gang. Bereskan dulu, baru kita main.", [["Siap", "tutup"]])
	elif Perjalanan.terkunci():
		_ucap("Bosnya belum mau main sama kamu. Luluskan semua ujian warga dulu, masih %d lagi." % (4 - Perjalanan.ujian().size()), [["Siap", "tutup"]])
	elif Perjalanan.lapangan() != "gang":
		_ucap("%s%s menunggu di %s. %s. Berangkat sekarang?" % ["Ini bosnya! " if Perjalanan.bos() else "", l["nama"], {"gor": "GOR", "arena": "arena"}[Perjalanan.lapangan()], Perjalanan.teks_syarat(l)], [["Berangkat", "tantang"], ["Nanti dulu", "tutup"]])
	else:
		_ucap("%s%s sudah datang. %s." % ["Ini bosnya! " if Perjalanan.bos() else "", l["nama"], Perjalanan.teks_syarat(l)], [["Lawan", "tantang"], ["Nanti dulu", "tutup"]])

func _ucap(t: String, pil: Array) -> void:
	_teks = t
	pilihan = pil
	ngobrol.kata(t, 3.2)
	ngobrol.mulai_bicara()
	hud.dialog(ngobrol.nama, t, pil)

func pilih(perintah: String) -> void:
	if perintah.begins_with("misi_"):
		Suara.main("klik", 0.6)
		if misi != null:
			misi.pilih(perintah)
		return
	if _naskah_cb.is_valid():
		Suara.main("klik", 0.6)
		_pilih_naskah(perintah)
		return
	if misi != null and misi.gagal != "":
		misi.pilih("misi_batal")
		return
	if ngobrol == null:
		return
	Suara.main("klik", 0.6)
	if ngobrol.jenis == "online":
		if perintah == "tutup":
			perintah = "ol_tolak" if online.menawar() else ""
		if perintah == "":
			selesai_bicara()
		else:
			online.pilih(perintah, ngobrol)
		return
	if perintah in ["lanjut", "tantang", "daerah_laga", "ujian", "es", "tutup"] or perintah.begins_with("liga_"):
		me.aksi("angguk")
	elif perintah == "mundur":
		me.aksi("geleng")
	if karier.pilih(perintah) or tantangan.pilih(perintah):
		return
	match perintah:
		"lanjut":
			_ucap(ngobrol.jawab(), _pilihan_biasa(ngobrol))
		"tantang":
			var p = ngobrol
			selesai_bicara()
			p.kata("Sip, ayo ke lapangan!", 2.0)
			mulai_laga(p)
		"ujian":
			var p = ngobrol
			selesai_bicara()
			mulai_ujian(p.ujian)
		"es":
			if Data.koin >= 10:
				Data.koin -= 10
				Data.jelajah["es"] = int(Data.jelajah.get("es", 0)) + 1
				Data.simpan()
				_ucap("Ini es tehnya. Simpan di tas, ya.", _pilihan_biasa(ngobrol))
			else:
				_ucap("Koinmu belum cukup. Menang dulu sana!", _pilihan_biasa(ngobrol))
		"ribut":
			var p = ngobrol
			selesai_bicara()
			mulai_ribut(p)
		"angkot":
			_ucap("Mau ke mana?", [["Lapangan", "ke_lapangan"], ["Sekolah", "ke_sekolah"], ["Sawah", "ke_saung"], ["Rumah", "ke_rumah"]] + ([["Rumahku", "ke_rumahku"]] if not rumahku().is_empty() else []) + [["Batal", "tutup"]])
		"ke_lapangan", "ke_sekolah", "ke_saung", "ke_rumah", "ke_rumahku":
			selesai_bicara()
			if Data.koin < 5:
				hud.pesan("Koinmu kurang", "Ongkosnya 5 koin")
				return
			Data.koin -= 5
			Data.simpan()
			Suara.main("klakson", 0.7)
			var t: Array = Denah.tempat(perintah.substr(3)) if perintah != "ke_rumahku" else ["", "Rumahku", "", rumahku()[1]]
			hud.gelap(func() -> void:
				pindah(t[3], Vector2.RIGHT)
				hud.pesan(t[1])
				hud.terang())
		"mundur":
			var p = ngobrol
			selesai_bicara()
			p.kata("Nah, begitu. Pulang sana!", 2.0)
			_paksa = Vector3(HADANG_X - 3.0, 0, 7.0)
			_paksa_t = 2.4
		_:
			if perintah.begins_with("kerja_"):
				var k := perintah.substr(6)
				selesai_bicara()
				mulai_misi(Cerita.kerja(k, int((Data.jelajah.get("kerja", {}) as Dictionary).get(k, 0)), _r))
				return
			var p = ngobrol
			selesai_bicara()
			p._sapa_t = 20.0
			p.kata("Dadah!" if p.jenis == "anak" else ("Ditunggu, ya!" if p.jenis == "penantang" else "Hati-hati di jalan."), 1.8)
			p.aksi("lambai", 1.7, 1.15)
			me.aksi("lambai", 1.4, 1.2)

func selesai_bicara() -> void:
	if ngobrol == null:
		return
	ngobrol.diajak = false
	ngobrol = null
	pilihan = []
	hud.dialog("", "", [])

## Tanding dengan pemain online yang ditemui: pindah ke ruang Main Bareng, sesudahnya kembali ke kampung.
func ke_tanding(isi: Dictionary) -> void:
	tanding = isi
	keluar.emit("tanding")

# ------------------------------------------------------------------ misi
func mulai_misi(isi: Dictionary) -> void:
	if me.naik is Motor and not isi.has("daerah"):      # misi dirancang untuk kaki dan sepeda
		turun()
	if ngobrol != null:
		selesai_bicara()
	misi = Misi.new()
	hud.pesan(isi["judul"], "Tingkat %d" % (int(isi["tingkat"]) + 1) if isi.has("kerja") else ("%s, tahap %d dari %d" % ([tantangan.nama, tantangan.langkah_ke()[0] + 1, tantangan.langkah_ke()[1]]) if isi.has("daerah") else "Cerita %d dari 5" % (Perjalanan.cerita() + 1)))
	Suara.main("naik", 0.5, 1.2)
	misi.mulai(self, isi)

func _akhir_misi() -> void:
	var m = misi
	misi = null
	m.bersihkan()
	hud.peta.hapus()
	if m.hasil != "selesai":
		hud.pesan("Misi ditinggal", "Bisa dimulai lagi kapan saja")
		return
	var koin := 25 + 15 * Perjalanan.bab()
	if m.misi.has("kerja"):
		var kr: Dictionary = Data.jelajah.get("kerja", {})
		koin = 12 + 6 * mini(int(m.misi["tingkat"]), 9)
		kr[m.misi["kerja"]] = int(m.misi["tingkat"]) + 1
		Data.jelajah["kerja"] = kr
	elif m.misi.has("daerah"):
		koin = tantangan.misi_selesai()
	else:
		Perjalanan.catat_cerita()
		Hidup.tambah(1)
		if m.misi.has("buka"):
			Data.jelajah[m.misi["buka"]] = 1
	Data.koin += koin
	Data.simpan()
	Suara.main("naik", 0.9)
	if me.naik == null and ngobrol == null:
		me.aksi("tinju")
	hud.pesan("Misi selesai", "%d koin. %s" % [koin, tantangan.tujuan() if m.misi.has("daerah") else tujuan()])

## Radar mengikuti tujuan misi, juga yang bergerak.
func _arahkan(dt: float) -> void:
	_arah_t -= dt
	if _arah_t > 0.0:
		return
	_arah_t = 0.25
	var t: Array = misi.tujuan() if misi != null else karier.ojek.tujuan()
	if t.is_empty():
		if hud.peta.tuju_misi:
			hud.peta.hapus()
	elif not hud.peta.tuju_misi or (hud.peta.tuju as Vector2).distance_to(t[0]) > 5.0:
		hud.peta.pasang(t[0], t[1], true)
	else:
		hud.peta.tuju = t[0]
		hud.peta.tuju_nama = t[1]
	if misi == null:
		pulangkan_warga(false)

## Yang tadinya dipindah misi kembali ke tempat biasanya, hanya selagi tidak kelihatan.
func pulangkan_warga(semua_: bool) -> void:
	for p in orang:
		if p.rumah != p.rumah_asal and p.tugas.is_empty() and not p.diajak and (semua_ or not p.visible or not p.tampak and flat_dist(p.global_position, me.global_position) > 24.0):
			p.rumah = p.rumah_asal
			p.arah_rumah = p.arah_asal
			p.kalah = false
			p.taruh(p.rumah, p.arah_rumah)
			p.hadir = Perjalanan.bab() >= int(p.get_meta("sejak"))

func tanda_misi() -> Array:
	return misi.tanda() if misi != null else []

## Adegan: kata-kata bergantian antara pemain dan orang di dekatnya. k ditulis seperti di cerita.gd.
func obrolkan(k: Array, p, cb: Callable) -> void:
	if ngobrol != null:
		selesai_bicara()
	turun()
	henti_gaya()
	if me.lintas != "":
		me.selesai_juggling()
	_ancang = -1.0
	me.siap = false
	_naskah = k.duplicate()
	_naskah_cb = cb
	ngobrol = p
	p.diajak = true
	_lanjut_naskah()

func _lanjut_naskah() -> void:
	if _naskah.is_empty():
		var cb := _naskah_cb
		_naskah_cb = Callable()
		selesai_bicara()
		cb.call()
		return
	var b: Array = _naskah.pop_front()
	pilihan = [["Lanjut", "naskah"]] + ([["Lewati", "naskah_lewat"]] if _naskah.size() > 1 else [])
	_cabang = {}
	if not _naskah.is_empty() and _naskah[0][0] == "?":
		var q: Array = _naskah.pop_front()
		_cabang = q[2]
		pilihan = q[1].map(func(x: Array) -> Array: return [x[0], "naskah_" + x[1]])
	_teks = b[1]
	var siapa: String = b[0]
	if siapa == Cerita.AKU:
		me.aksi(["obrol_a", "obrol_b", "obrol_c"][_r.randi() % 3])
		hud.dialog(namaku(), _teks, pilihan)
		return
	var q2 = cari(siapa)
	if q2 != null and q2 != ngobrol and q2.visible and flat_dist(q2.global_position, me.global_position) < 8.0:
		ngobrol.diajak = false
		ngobrol = q2
		q2.diajak = true
	if q2 == ngobrol:
		ngobrol.kata(_teks, 3.2)
		ngobrol.mulai_bicara()
	hud.dialog(siapa, _teks, pilihan)

func _pilih_naskah(perintah: String) -> void:
	if perintah == "naskah_lewat":
		while not _naskah.is_empty() and _naskah[0][0] != "?" and not (_naskah.size() > 1 and _naskah[1][0] == "?"):      # berhenti di pilihan berikutnya
			_naskah.pop_front()
	elif not _cabang.is_empty():
		var k: String = perintah.trim_prefix("naskah_")
		_naskah = (_cabang.get(k, _cabang.values()[0]) as Array) + _naskah
	_lanjut_naskah()

# ------------------------------------------------------------------ ujian
func mulai_ujian(jenis: String) -> void:
	if ngobrol != null:
		selesai_bicara()
	hud.gelap(func() -> void:
		if ngobrol != null:      # dicegat selagi layar menggelap
			selesai_bicara()
		_paksa = null
		ujian = Ujian.new()
		ujian.mulai(self, jenis)
		hud.terang()
		hud.pesan(ujian.judul(), ujian.petunjuk()))

func _akhir_ujian(h: String) -> void:
	var u = ujian
	ujian = null
	u.bersihkan()
	_jeda_ambil = 0.5
	if misi != null:
		misi.usai(h == "lulus", u.alasan)
		return
	var guru = null
	for p in orang:
		if p.ujian == u.jenis:
			guru = p
	if h == "lulus":
		var koin := Perjalanan.catat_ujian(u.jenis)
		Data.koin += koin
		Data.jelajah["es"] = mini(9, int(Data.jelajah.get("es", 0)) + 1)
		Data.simpan()
		Suara.main("naik", 0.9)
		me.aksi("tinju")
		hud.pesan("Lulus!", "%d koin dan segelas es teh" % koin)
		if guru != null:
			guru.kata("Bagus, Bang!" if guru.jenis == "anak" else "Nah, begitu dong!", 2.5)
	else:
		Suara.main("ooh", 0.5)
		me.aksi("kecewa", 1.2, 1.4)
		hud.pesan("Gagal", "%s. Coba lagi, %d dari %d" % [u.alasan, u.maju, int(u.soal["n"])])

# ------------------------------------------------------------------ preman dan berantem
func _hadang() -> void:
	if misi != null or ngobrol != null or _paksa != null or state != "play" or not Perjalanan.dihadang() or me.global_position.x < HADANG_X or absf(me.global_position.z - 7.0) > 3.4:
		return
	var p = null
	for q in orang:
		if q.jenis == "preman" and not q.kalah and (p == null or flat_dist(q.global_position, me.global_position) < flat_dist(p.global_position, me.global_position)):
			p = q
	if p != null and me.global_position.x < p.global_position.x + 4.0:
		if not di_tas:
			simpan_bola()
		bicara_dengan(p)

func mulai_ribut(p) -> void:
	var daftar := [p]
	if Perjalanan.bab() >= 2 and Perjalanan.dihadang():
		daftar = orang.filter(func(q) -> bool: return q.jenis == "preman")
	if not di_tas:
		simpan_bola()
	ribut = Ribut.new()
	ribut.mulai(self, daftar, Perjalanan.bab())
	hud.pesan("Berantem!", "Kuning: tangkis. Merah: menghindar")
	Suara.main("peluit", 0.5)

func _akhir_ribut(h: String) -> void:
	var r = ribut
	ribut = null
	r.bubar()
	Engine.time_scale = 1.0
	beku = 0.0
	if misi != null:
		if h != "menang":
			tenaga = maxf(tenaga, 60.0)
			set_darah(0.4)
			for q in r.lawan:
				q.kalah = false
				q.set_darah(0.0)
				q.hentikan_aksi()
		misi.usai(h == "menang", "Kamu kalah" if h == "kalah" else "Kamu kabur")
		return
	match h:
		"menang":
			var baru := Perjalanan.dihadang()
			var koin := 30 + 25 * Perjalanan.bab() if baru else 5
			if baru:
				Data.jelajah["preman"] = Perjalanan.bab() + 1
			Data.koin += koin
			Data.simpan()
			me.aksi("tinju")
			Suara.main("naik", 0.9)
			hud.pesan("Menang!", "Jalan ke lapangan terbuka, %d koin" % koin)
		"kalah":
			state = "pindah"
			hud.gelap(func() -> void:
				for q in r.lawan:
					q.kalah = false
					q.set_darah(0.0)
					q.taruh(q.rumah_asal, q.arah_rumah)
				tenaga = 60.0
				set_darah(0.4)
				me.hentikan_aksi()
				me.taruh(Kampung.RUMAH, Vector3.RIGHT)
				arahkan_kamera(Vector3.RIGHT)
				state = "play"
				hud.terang()
				hud.pesan("Kamu kalah", "Pulih dulu di rumah. Es teh menambah tenaga"))
		_:
			hud.pesan("Kabur", "Premannya masih menunggu")

## Yang bisa dipegang tombolnya sekarang, untuk hud.
func sikap() -> String:
	if tumpangan != null and tumpangan.menumpang():
		return "tumpang"
	return "ribut" if ribut != null else ("ujian" if ujian != null else ("naik" if me.naik != null else "jalan"))

# ------------------------------------------------------------------ laga
func tim_gang() -> Dictionary:
	return tim_lawan(Perjalanan.lawan(), 1 + mini(Perjalanan.bab(), 4), Perjalanan.laga(), Perjalanan.bos() or Perjalanan.bab() >= 2)

## Tujuan yang ditulis di layar: urusan kecamatan ini kalau ada, kalau tidak cerita Gang 27.
func tujuan() -> String:
	return Perjalanan.tujuan() if tantangan.isi["warga"].is_empty() or tantangan.kini().is_empty() else tantangan.tujuan()

## Tim lawan dari satu baris perjalanan.gd atau tantangan.gd.
func tim_lawan(l: Dictionary, tingkat: int, nomor_: int, sulit: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = String(l["nama"]).hash()
	var t: Dictionary = Skuad.lengkap(Data.lawan(tingkat, nomor_, rng).duplicate(true))
	t["id"] = "gang_" + String(l["nama"]).to_snake_case()
	t["nama"] = l["nama"]
	t["kode"] = String(l["nama"]).replace("RT ", "RT").replace(" ", "").left(3).to_upper()
	var w := Color(l["jersey"])
	var aku: Color = Perjalanan.berbaju(tim, Perjalanan.baju())["jersey"]
	if absf(w.r - aku.r) + absf(w.g - aku.g) + absf(w.b - aku.b) < 0.55:      # jangan sampai dua tim sewarna
		w = Color("f0ede4") if aku.get_luminance() < 0.5 else Color("16181d")
	t["jersey"] = w.to_html(false)
	t["celana"] = "16181d" if w.get_luminance() > 0.25 else "e9e6dc"
	t["kaos"] = t["jersey"]
	t["kiper"] = "e8590c"
	t["kekuatan"] = l["kuat"]
	t["gaya"] = l["gaya"]
	var o: Dictionary = Data.tim_laga(t)
	o["sulit"] = sulit
	return o

func arahkan_kamera(a: Vector3) -> void:
	_putar = atan2(-a.x, -a.z)
	_titik = me.global_position + Vector3(0, TINGGI_KAMERA, 0)

func mulai_laga(p) -> void:
	state = "pindah"
	hud.gelap(func() -> void: _buka_laga(p))

func _buka_laga(p) -> void:
	if p.jenis == "kapten":
		laga_luar = tantangan.cfg_laga(int(p.get_meta("kapten")))
		keluar.emit("laga_luar")
		return
	var l: Dictionary = Perjalanan.lawan()
	if Perjalanan.lapangan() != "gang":      # GOR dan arena terlalu besar untuk dimuat bersama kampungnya
		laga_luar = {"mode": "laga", "lapangan": Perjalanan.lapangan(), "babak": -1, "babak_isi": l, "babak_detik": float(l["detik"]), "kembali": "jelajah",
			"judul": "%s, lawan %s" % [Perjalanan.nama_bab(), l["nama"]], "tim": [Perjalanan.berbaju(tim, Perjalanan.baju()), tim_gang()], "hasil_cb": hasil_laga.bind(l)}
		keluar.emit("laga_luar")
		return
	_tampilkan_dunia(false)
	var cfg := {"mode": "laga", "lapangan": "gang", "dunia": true, "langsung": true, "babak": -1, "babak_isi": l, "babak_detik": float(l["detik"]),
		"judul": "%s, lawan %s" % [Perjalanan.nama_bab(), l["nama"]], "tim": [Perjalanan.berbaju(tim, Perjalanan.baju()), tim_gang()], "hasil_cb": hasil_laga.bind(l)}
	laga = Laga.new(cfg)
	laga.keluar.connect(func(tujuan: String) -> void: _usai(tujuan, p))
	add_child(laga)
	state = "laga"

static func hasil_laga(res: Dictionary, l: Dictionary) -> Dictionary:
	var s: Array = res["skor"]
	var st: Dictionary = res["stats"]
	var lulus := Perjalanan.lolos(l, s, st)
	var isi: Array = l["syarat"].map(func(x: Array) -> Array:
		var m := Jenjang.maju(x, s, st, l["skor"])
		return [Jenjang.teks(x), m[0] >= m[1], m[0] >= m[1]])
	var kabar := Perjalanan.catat_laga(lulus)
	kabar["lulus"] = lulus
	Perjalanan.kabar = kabar
	if int(s[0]) > int(s[1]):
		Data.catat("menang", 1)
	for k in ["gol", "gol_jauh", "oper", "rebut", "juggling", "gaya", "salto"]:
		Data.catat(k, int(st.get(k, 0)))
	Data.koin += int(kabar["koin"])
	var xp := Data.tambah_xp(Jenjang.xp_laga(lulus, s, st, float(l["kuat"]), 0))
	Data.simpan()
	return {"judul": "Lolos!" if lulus else "Belum lolos", "baris": ["%s   %d - %d" % [l["nama"], int(s[0]), int(s[1])]], "koin": int(kabar["koin"]), "xp": xp, "bintang": isi}

func _usai(tujuan: String, p) -> void:
	var tuntas: bool = laga._ended
	get_tree().paused = false
	laga.queue_free()
	laga = null
	if tujuan == "ulang" and not Perjalanan.dihadang() and not Perjalanan.terkunci():
		_buka_laga.call_deferred(p)
		return
	_tampilkan_dunia(true)
	cam.current = true
	me.taruh(p.global_position + Vector3(-2.2, 0, -1.4), Vector3(1, 0, 0.5))
	simpan_bola()
	_putar = atan2(-(p.global_position.x - me.global_position.x), -(p.global_position.z - me.global_position.z))
	_titik = me.global_position + Vector3(0, TINGGI_KAMERA, 0)
	state = "play"
	_kamera(100.0)
	hud.terang()
	Suara.musik("")
	Settings.pasang_fps(true)
	_lancar.pasang()
	_kabar = Perjalanan.kabar
	Perjalanan.kabar = {}
	if tuntas:
		_sambut(p)
	_kabar = {}

## Kata Bang Ujang sesudah laga; bab yang tamat ditutup dengan adegan.
func _sambut(p) -> void:
		p._sapa_t = 30.0
		if _kabar.get("bab", false):
			ganti_baju()
			Suara.main("naik")
			for q in orang:
				q.hadir = q.hadir or Perjalanan.bab() >= int(q.get_meta("sejak"))
			p.aksi("sorak", 1.6)
			obrolkan(Cerita.TUTUP[Perjalanan.bab() - 1], p, func() -> void:
				hud.pesan(Perjalanan.nama_bab(), "Baju baru: %s" % Perjalanan.BAJU[Perjalanan.bab()].to_lower()))
		elif _kabar.get("lulus", false):
			hud.pesan("Lolos!", Perjalanan.tujuan())
			p.kata("Mantap! Lawan berikutnya lebih kuat, lho.", 3.5)
			p.aksi("sorak", 1.6)
		elif _kabar.get("mundur", false):
			hud.pesan("Turun satu lawan", "Kalah dua kali beruntun")
			p.kata("Ulang dari yang sebelumnya dulu, ya.", 3.5)
		else:
			p.kata("Belum lolos. Latihan lagi, terus balik ke sini!", 3.5)
			p.aksi("bangga", 1.8)
		if _kabar.get("lulus", false):
			for q in orang:
				if q.jenis == "anak":
					q.kata("Horeee!", 2.0)

## Selama laga, warga dan gang disembunyikan; yang tampil penonton di pinggir lapangan.
func _tampilkan_dunia(ya: bool) -> void:
	for p in semua_warga() + [me]:
		p.visible = ya
		p.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
	ball.visible = ya and not di_tas
	ball.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
	ball.collision_layer = 4 if ya and not di_tas else 0
	ball.freeze = not ya or di_tas
	if _bayang != null:
		_bayang.visible = ya
		_bayang.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
	hud.visible = ya
	hud.process_mode = Node.PROCESS_MODE_ALWAYS if ya else Node.PROCESS_MODE_DISABLED
	ramai.tampil(ya)
	kartu.visible = ya
	Kampung.tabrakan(_kampung, ya)
	Lapangan.tampil_penonton(not ya)

# ------------------------------------------------------------------ jeda
func toggle_pause() -> void:
	if laga != null:
		laga.toggle_pause()
		return
	if hud.menata:
		hud.selesai_menata()
		return
	if hud.peta.besar:
		tutup_peta()
		return
	if karier.toko != "":
		karier.tutup_toko()
		return
	if ngobrol != null:
		pilih("mundur" if ngobrol.jenis == "preman" and Perjalanan.dihadang() else "tutup")
		return
	if misi != null and misi.gagal != "":
		misi.pilih("misi_batal")
		return
	if state != "play":
		return
	var p := not get_tree().paused
	get_tree().paused = p
	hud.roda.tutup()
	lambat = 1.0
	Engine.time_scale = 1.0
	hud.papan_jeda(p)

# ------------------------------------------------------------------ peta
func badan() -> Node3D:
	return me

func badan_arah() -> Vector3:
	return me.facing

func laju_pemain() -> float:
	return me.flat_speed()

func buka_peta() -> void:
	if laga != null or ngobrol != null or state != "play" or sikap() not in ["jalan", "naik", "tumpang"] or hud._hitam_ke > 0.0:
		return
	hud._tutup_papan(true)
	hud._lepas_semua()
	get_tree().paused = true
	lambat = 1.0
	Engine.time_scale = 1.0
	hud.peta.buka()

func tutup_peta() -> void:
	hud.peta.tutup()
	get_tree().paused = false

## Layar mencari dan mengunduh kecamatan lain.
func buka_kecamatan() -> void:
	if misi != null:
		hud.sentil("Selesaikan misinya dulu")
		return
	hud.peta.tutup()
	get_tree().paused = true
	hud.papan_kecamatan()

## Dari luar kampung, lapangan dan perabot yang sudah tertutup kabut tidak perlu ikut digambar.
func _batas_pandang() -> void:
	for x: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if x.visibility_range_end > 0.0 or hampar.is_ancestor_of(x):
			continue
		var sisi := (x.global_transform * x.get_aabb()).get_longest_axis_size()
		x.visibility_range_end = 60.0 + 30.0 * sisi if sisi < 5.0 else 260.0 + minf(sisi, 80.0) * 0.5

## Peta yang diunduh diperbarui diam-diam kalau di situs sudah ada yang lebih baru; terpakai mulai masuk berikutnya.
func _perbarui_peta() -> void:
	const Unduh = preload("res://scripts/unduh_daerah.gd")
	var u := Unduh.new()
	add_child(u)
	await u.segarkan()
	if Daerah.aktif != null and Unduh.usang(Daerah.aktif.kode):
		await u.unduh(Daerah.aktif.kode)
	u.queue_free()

func ganti_daerah(kode: String) -> void:
	if _pergi != null:
		return
	get_tree().paused = false
	hud._tutup_papan(true)
	_pergi = Merantau.new()
	add_child(_pergi)
	_pergi.siap(self, kode)

## Baru turun dari angkot, bus, kereta, atau pesawat. Yang punya rumah di sini langsung pulang ke rumahnya.
func _tiba(naik: String) -> void:
	hud.terang()
	if not rumahku().is_empty():
		hud.pesan("Pulang kampung", "Rumahmu di %s" % Daerah.aktif.nama)
		return
	hud.pesan("Selamat datang di " + Daerah.aktif.nama, preload("res://scripts/unduh_daerah.gd").di_mana(Daerah.aktif.kode))
	var h: Vector2 = Ramai.Kendaraan.HALTE
	pindah(h + Vector2(0.4, -2.3), Vector2.RIGHT)
	var m = lalin.sewa({"bus": "bus", "angkot": "angkot"}.get(naik, "taksi"))
	if m == null:
		m = lalin.sewa("angkot")
	m.taruh(h, Vector2.RIGHT)
	m.laju = 0.0
	m.diam = true
	lalin.lepas(m, 3.5)

func pulang() -> void:
	get_tree().paused = false
	Data.simpan()
	keluar.emit("menu")

# ------------------------------------------------------------------ gambar
func _process(dt: float) -> void:
	if laga != null:
		return
	var nyata := dt / maxf(0.02, Engine.time_scale)
	if beku > 0.0:
		beku -= nyata
		Engine.time_scale = 0.06 if beku > 0.0 else 1.0
	elif hud.roda.terbuka or lambat < 1.0:
		lambat = lerpf(lambat, LAMBAT if hud.roda.terbuka else 1.0, 1.0 - exp(-nyata * 14.0))
		if not hud.roda.terbuka and lambat > 0.97:
			lambat = 1.0
		Engine.time_scale = lambat
	guncang = maxf(0.0, guncang - nyata * 4.5)
	_kamera(dt)
	_deru.langkah(("motor" if me.visible and (me.naik is Motor or tumpangan.jenis == "ojol") else ("" if me.visible else "mobil")) if me.naik != null else "", laju_pemain(), dt)
	_cek_tampak()
	_lancar.langkah(dt / maxf(0.05, Engine.time_scale))
	Laporan.bingkai("jelajah", dt / maxf(0.05, Engine.time_scale))

## Tidak ada apa-apa: menatap lurus ke depan, dan saat membelok kepala lebih dulu menoleh ke arah yang dituju.
func _lihat_ke(dt: float) -> Vector3:
	var d: Vector3 = me.facing
	if hud.joy.length() > 0.15 and me.move_dir.length() > 0.1:
		var beda: float = me.facing.signed_angle_to(me.move_dir.normalized(), Vector3.UP)
		d = me.facing.rotated(Vector3.UP, clampf(beda, -0.9, 0.9))
	elif me.flat_speed() < 0.3:      # berdiri diam: ikut melihat ke arah kamera, seperti menunggu diajak jalan
		var k := Vector3(-sin(_putar), 0, -cos(_putar))
		var beda2: float = me.facing.signed_angle_to(k, Vector3.UP)
		d = me.facing.rotated(Vector3.UP, clampf(beda2, -1.0, 1.0) * (1.0 - smoothstep(1.9, 2.5, absf(beda2))))
	d = d.normalized()
	var sudut := _pandang.angle_to(d) if _pandang != Vector3.ZERO else PI
	_pandang = _pandang.slerp(d, 1.0 - exp(-dt * 7.0)).normalized() if sudut > 0.001 and sudut < 3.0 else d
	return me.global_position + _pandang * 8.0 + Vector3(0, 1.72 * me.ukuran, 0)

func putar_kamera(d: Vector2) -> void:
	_putar = wrapf(_putar - d.x, -PI, PI)
	_angguk = clampf(_angguk + d.y, -0.25, 0.75)
	_bebas_t = 0.0

func _kamera(dt: float) -> void:
	if hud.toko_olahraga() != null:
		return      # kameranya dipegang toko_olahraga.gd
	_bebas_t += dt
	var p: Vector3 = me.get_global_transform_interpolated().origin if me.is_inside_tree() else me.position
	var laju: float = me.flat_speed()
	var jauh := JAUH_KAMERA + 0.5 * smoothstep(3.0, 6.5, laju)
	var ke := p + Vector3(0, TINGGI_KAMERA, 0)
	if me.naik != null:
		jauh = 4.6 + 1.1 * smoothstep(2.0, 8.0, laju)
		ke.y += 0.15
		if not me.visible and tumpangan.menumpang():      # di dalam mobil: seluruh mobilnya kelihatan
			jauh += 0.6 * tumpangan.wahana.panjang
			ke.y += 0.35
	var putar := _putar
	if ngobrol != null:
		# dari balik bahu: pemain di kiri, lawan bicaranya di tengah, sebelah kanan kosong untuk pilihannya
		var g: Vector3 = ngobrol.global_position - p
		putar = atan2(-g.x, -g.z) + 0.55
		ke = p + Vector3(g.x, 0, g.z) * 0.62 + Vector3(cos(putar), 0, -sin(putar)) * 0.28 + Vector3(0, 1.38 if ngobrol.ukuran > 0.9 else 1.12, 0)
		jauh = 2.9
		_putar = lerp_angle(_putar, putar, 1.0 - exp(-dt * 4.0))
		_angguk = lerpf(_angguk, 0.06, 1.0 - exp(-dt * 4.0))
	elif ujian != null and ujian.jenis == "juggling":
		# dari depan agak ke samping: bola dan kakinya harus kelihatan
		putar = atan2(me.facing.x, me.facing.z) + 0.55
		ke = p + Vector3(0, 1.02, 0)
		jauh = 3.1
		_putar = lerp_angle(_putar, putar, 1.0 - exp(-dt * 5.0))
		_angguk = lerpf(_angguk, 0.05, 1.0 - exp(-dt * 4.0))
	elif ujian != null and ujian.jenis == "tembok" and p.z < 9.0:
		# dari samping bahu: badan tidak menutupi sasaran
		var x := clampf(p.x + (1.15 if p.x < -33.0 else -1.15), -34.6, -31.4)
		ke = Vector3(x, 1.72, p.z)
		putar = 0.12 * signf(x + 33.0)
		jauh = 3.0
		_putar = lerp_angle(_putar, putar, 1.0 - exp(-dt * 5.0))
		_angguk = lerpf(_angguk, 0.08, 1.0 - exp(-dt * 4.0))
	elif ribut != null and ribut.terdekat() != null:
		# sedikit ke samping supaya pukulan kedua orang terlihat
		var g: Vector3 = ribut.terdekat().global_position - p
		putar = atan2(-g.x, -g.z) + ribut.sisi_kamera
		ke = p + Vector3(g.x, 0, g.z) * 0.45 + Vector3(0, 1.25, 0)
		jauh = 3.2 + 0.35 * g.length()
		_putar = lerp_angle(_putar, putar, 1.0 - exp(-dt * 3.2))
		_angguk = lerpf(_angguk, 0.12, 1.0 - exp(-dt * 3.0))
	elif _sorot_t > 0.0:
		_sorot_t -= dt
		if hud.joy.length() > 0.35 or _bebas_t < 0.2:
			_sorot_t = minf(_sorot_t, 0.6)
		if _sorot_t > 0.6:
			putar = atan2(me.facing.x, me.facing.z) + 0.42
			ke = p + Vector3(0, 1.08, 0)
			jauh = 3.1 if me.action_salto <= 0.0 else 3.9
		else:
			putar = _sorot_asal
		_putar = lerp_angle(_putar, putar, 1.0 - exp(-dt * 5.5))
		_angguk = lerpf(_angguk, 0.07, 1.0 - exp(-dt * 4.0))
	elif _bebas_t > 1.1 and laju > 0.8:
		# kamera menyusul ke belakang badan; kalau berjalan ke arah kamera ia tidak memaksa berputar
		var belakang := atan2(-me.facing.x, -me.facing.z)
		var beda := wrapf(belakang - _putar, -PI, PI)
		var mau := smoothstep(0.8, 4.0, laju) * (1.0 - smoothstep(2.1, 2.9, absf(beda)))
		_putar = wrapf(_putar + beda * (1.0 - exp(-dt * 1.9 * mau)), -PI, PI)
		_angguk = lerpf(_angguk, 0.10, 1.0 - exp(-dt * 0.9 * mau))
	var dekat := (1.0 - lambat) / (1.0 - LAMBAT)      # roda tas terbuka: kamera merapat sedikit
	jauh -= 0.55 * dekat
	_titik = _titik.lerp(ke, 1.0 - exp(-dt * 11.0))
	var arah := Vector3(sin(_putar) * cos(_angguk), sin(_angguk), cos(_putar) * cos(_angguk))
	# tembok di antara kamera dan badan: kamera maju, lalu pelan-pelan mundur lagi
	var bisa := jauh
	if is_inside_tree() and dt < 50.0:
		var q := PhysicsRayQueryParameters3D.create(_titik, _titik + arah * (jauh + 0.3), Kampung.LAPIS)
		if tumpangan.menumpang() and not me.visible:
			q.exclude = [tumpangan.wahana.tubuh.get_rid()]
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			bisa = maxf(_titik.distance_to(h["position"]) - 0.3, 0.7)
	_jauh = bisa if bisa < _jauh or dt > 50.0 else lerpf(_jauh, bisa, 1.0 - exp(-dt * 3.0))
	cam.fov = lerpf(cam.fov, 58.0 + 5.0 * smoothstep(4.0, 6.6, laju) - 7.0 * dekat, 1.0 - exp(-dt / maxf(0.05, lambat) * (3.0 + 5.0 * dekat)))
	cam.global_position = _titik + arah * _jauh
	cam.look_at(_titik + Vector3(0, 0.05, 0))
	if guncang > 0.0 and not Settings.kurangi_gerak:
		cam.h_offset = 0.05 * guncang * sin(waktu * 91.0)
		cam.v_offset = 0.04 * guncang * sin(waktu * 117.0)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

func _cek_tampak() -> void:
	var inv := cam.global_transform.affine_inverse()
	var vs := get_viewport().get_visible_rect().size
	var ty := tan(deg_to_rad(cam.fov * 0.5))
	var tx := ty * vs.x / maxf(vs.y, 1.0)
	for p in semua_warga() + [me]:
		var q: Vector3 = inv * (p.global_position + Vector3(0, 0.9, 0))
		p.jauh = -q.z * cam.fov / 40.0
		p.tampak = q.z < 1.5 and absf(q.x) < -q.z * tx + 2.4 and absf(q.y) < -q.z * ty + 2.4
		if p != me and p.model != null:      # yang di belakang kamera dibuang utuh, kecuali bayangannya masih bisa jatuh ke layar
			p.model.visible = p.tampak or q.length_squared() < 196.0 and (Settings.quality > 0 or q.z < 1.5 and absf(q.x) < -q.z * tx + 5.0)
		if p != me:      # di ujung gang yang lain: tidak digambar dan tidak dihitung sampai didatangi
			var sampai: float = p.jauh_tampak if p.jauh_tampak > 0.0 else JAUH_WARGA[Settings.quality]
			var ada: bool = p.hadir and p.global_position.distance_squared_to(me.global_position) < sampai * sampai
			if ada != p.visible:
				p.visible = ada
				p.process_mode = Node.PROCESS_MODE_INHERIT if ada else Node.PROCESS_MODE_DISABLED
