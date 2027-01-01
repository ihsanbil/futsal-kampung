extends Node3D
## Satu pertandingan atau satu sesi latihan.
## mode "laga": 5 lawan 5 (karier atau tanding cepat), adu penalti bila laga gugur berakhir seri.
## mode "tembak": 10 tembakan ke gawang, pojok bernilai 2. mode "penalti": 5 penalti.
## mode "oper": 60 detik mengoper ke rekan yang bercahaya.
## Tim 0 (kamu) menyerang ke kanan (+x), tim 1 ke kiri.

signal keluar(tujuan: String)

const Jejak = preload("res://scripts/jejak.gd")
const CapPanda = preload("res://scripts/cap_panda.gd")
const Gaya = preload("res://scripts/gaya.gd")
const Pemain = preload("res://scripts/player.gd")
const Bola = preload("res://scripts/ball.gd")
const Lapangan = preload("res://scripts/field.gd")
const Efek = preload("res://scripts/fx.gd")
const Hud = preload("res://scripts/hud.gd")
const PapanLaga = preload("res://scripts/papan_laga.gd")
const Skuad = preload("res://scripts/skuad.gd")
const UI = preload("res://scripts/ui.gd")
const Otak = preload("res://scripts/otak.gd")
const SatuOrang = preload("res://scripts/satu_orang.gd")
const Pinggir = preload("res://scripts/pinggir.gd")
const Kiper = preload("res://scripts/kiper.gd")
const Jenjang = preload("res://scripts/jenjang.gd")
const Bayang = preload("res://scripts/bayang.gd")
const Lancar = preload("res://scripts/lancar.gd")
const Laporan = preload("res://scripts/laporan.gd")
const Kamera = preload("res://scripts/kamera.gd")
const PanelKamera = preload("res://scripts/panel_kamera.gd")
const TataTombol = preload("res://scripts/tata_tombol.gd")
const Tamu = preload("res://scripts/tamu.gd")
const Ulangan = preload("res://scripts/ulangan.gd")
const Komentar = preload("res://scripts/komentar.gd")
const Pengamat = preload("res://scripts/pengamat.gd")
const Rapor = preload("res://scripts/rapor.gd")
const Taktik = preload("res://scripts/taktik.gd")
const PapanTaktik = preload("res://scripts/papan_taktik.gd")
const Selebrasi = preload("res://scripts/selebrasi.gd")
const Latihan = preload("res://scripts/latihan.gd")
const Toko = preload("res://scripts/toko.gd")
const Kartu = preload("res://scripts/kartu.gd")
const Wasit = preload("res://scripts/wasit.gd")

const HX := 20.0
const HZ := 10.0
const GOAL_HW := 1.5
const GOAL_H := 2.0
const SPOT := 6.0
const SPOT2 := 10.0           # titik penalti kedua
const NAPAS_GOCEK := 0.13
const NAPAS_SODOK := 0.16      # Sodok Lewat lebih menguras daripada gocek biasa
const NAPAS_CONGKEL := 0.17    # Congkel Putar paling menguras
const JEDA_JURUS := 2.2        # jeda bersama dua jurus tombol JURUS, anti spam
const BATAS_LANGGAR := 5      # pelanggaran ke-6 dan seterusnya di satu babak: tendangan 10 meter

# lama ayunan sebelum kaki menyentuh bola, detik
const AYUN := {"tumit_oper": 0.14, "rabona_ki": 0.2, "rabona_ka": 0.2, "buta_ki": 0.09, "buta_ka": 0.09, "salto": 0.66, "tembak": 0.12, "oper": 0.09, "lambung": 0.11, "lempar": 0.22, "lempar_atas": 0.26}
const OPER_POS := [Vector2(-19.0, 0.0), Vector2(-9.0, 0.0), Vector2(-2.0, -6.0), Vector2(-2.0, 6.0), Vector2(5.0, 0.0)]

var cfg := {}
var mode := "laga"
var auto := false
var practice := false
var latihan = null             # latihan.gd, hanya di luar laga
var _last_kick_jenis := ""
var teams := []
var semua := []               # sepuluh badan, urutannya tetap: untuk jaringan, tayangan ulang, dan nilai
var players := []             # yang sedang ikut main; yang kena kartu merah tidak ada di sini
var team_players := [[], []]
var wasit = null
var kartu = null
var ball
var hud
var cam: Camera3D
var cam_focus := Vector3.ZERO
var human = null
var timku := 0                # tim yang dipegang pemain di tablet ini
# main bareng: "" main sendiri, "tuan" menghitung laga, "tamu" menampilkan kiriman tuan rumah
var jar := ""
var orang2 = null             # tuan rumah: pemain yang sedang dikendalikan teman
var tim2 := -1                # tim yang dipegang teman; sama dengan timku bila satu tim
var charge2 := -1.0
# 2 lawan 2 online: tuan rumah menjalankan sampai tiga teman. Keadaan tiap teman disimpan di Rekan; yang sedang diproses
# dipindah ke tempat "teman" yang sama dengan mabar berdua (orang2, tim2, charge2, tahan[1], dan seterusnya).
class Rekan:
	var kursi := 0
	var tim := 0
	var orang = null
	var charge := -1.0
	var tahan := {}
	var isi := -1.0
	var isi_jenis := ""
	var paduan := ""
	var siap := {}
	var titip = null
	var ganti_t := 0.0
	var bidik := Vector2(0.0, 0.6)
	var bidik_nyala := false
var kursi: Array = []         # tim tiap kursi (-1 kosong); kosong berarti bukan 2 lawan 2
var kursiku := 0
var rekan: Array = []
var orang_kursi := [null, null, null, null]      # tamu: pemain yang dipegang tiap kursi
var _duduk: Rekan = null      # rekan yang sedang menempati orang2
var berdua := false           # dua orang di HP ini: orang kedua memakai stik
var pinggir = null            # kamu pelatih atau asisten di pinggir lapangan, lihat pinggir.gd
var satu = null               # karier pemain: hanya satu orang yang dikendalikan, lihat satu_orang.gd
var skuad := [[], []]         # sepuluh pemain tiap tim, urutan sebelum ada pergantian
var segar := [[], []]         # tenaga tiap pemain 0..1, urut seperti teams[t]["pemain"]
var kuasa := [0.0, 0.0]       # detik menguasai bola
var _acuan := [{}, {}]        # rata-rata kemampuan lima inti saat laga mulai
var _kend := 0                # 1 selama perintah teman sedang diproses, lihat _sebagai_teman()
var _tamu = null
var score := [0, 0]
var pen := [0, 0]
var pen_kicks := [0, 0]
var shots := 0
var drill_score := 0
var clock := 180.0
var _jam_habis := false    # jam sudah nol: babak berakhir tick berikutnya, sesudah gol diperiksa
var _tempo := 1.0          # pengali tempo pilihan pemain, lihat Settings.TEMPO
static var _generasi_tempo := 0   # laga bukan auto terakhir yang memasang Engine.time_scale
var _generasi := 0         # generasi laga ini; 0 berarti tidak memasang tempo (auto)
var bidik := [Vector2(0.0, 0.6), Vector2(0.0, 0.6)]   # bidikan bola mati ala PES tiap pengendali (0 aku, 1 teman: pemain 2 atau tamu mabar): x = kiri kanan gawang, y = tinggi
var _bidik_nyala := [false, false]                    # bidikan pengendali itu sedang aktif; baru aktif berarti mulai lagi dari tengah
var half_time := 180.0
var half := 1
var state := "kickoff"
var state_t := 0.0
var setpiece_taker = null
var setpiece_kicker = null
var pass_target = null
var oper_target = null
var celebrate_p = null
var last_scorer := 0
var charge := -1.0
var marker_tri: MeshInstance3D
var marker_ring: MeshInstance3D
var target_ring: MeshInstance3D
var rng := RandomNumberGenerator.new()
var shot_eval := {}
var stats := {"gol": 0, "gol_jauh": 0, "oper": 0, "rebut": 0, "kecele": 0, "geledek": 0, "juggling": 0, "gaya": 0, "salto": 0}
var log_goals := []
var daftar_gol := []       # [tim, nama, menit] untuk papan akhir
var _last_kick := ""
var _last_kicker = null
var _last_kind := ""
var _shot_far := false
var _kick_team := 0
var _t := 0.0
var nilai_akhir := []          # lihat Rapor.hasil()
var papan = null               # papan_laga.gd: jeda, turun minum, atau hasil
var _layer: CanvasLayer
var _ended := false
var _antre := []            # tendangan yang sedang diayun: {p, t, cb}
var _tujuan_mati := Vector3.ZERO
var _jenis_mati := ""
var semangat := [0.0, 0.0]  # sorakan warga: penuh = tendangan geledek siap
var _geledek_t := 0.0
var guncang := 0.0
var _cam_pos := Vector3.ZERO
var _cam_liat := Vector3.ZERO
var _cam_fov := 36.0
var _serong := 0.0
var lancar = null
var _riuh := 0.0
var _hafal := [[], []]        # gocekan sejenis yang baru dipakai tiap tim
var _salto_t := -9.0
var _salto_coba := -1
var _gocek_hasil := []         # [pemain, waktu] terakhir kali lawan kecele
var _intip := 0.0
var _tirai := false
var otak
var bantu_tekan := [false, false]      # diminta orang yang memegang tim ini: satu teman lagi ikut menekan
var kiper
var langgar := [0, 0]          # pelanggaran babak ini
var geledek_pakai := [false, false]   # sekali saja per laga
var muntah_t := 0.0            # bola baru ditepis kiper dan masih liar
var muntah_tim := -1
var penalti_t := 0.0
var _jejak := []               # operan sejak bola direbut: {p, ke, jenis, t, pos}
var _jejak_tim := -1
var _menang_t := 0.0           # kapan dan di mana bola direbut
var _menang_x := 0.0
var _mati_t := -99.0           # kapan bola mati terakhir ditendang
var _mati_jenis := ""
var _tembak_t := 0.0
var _jarak_tembak := 0.0
var _oper_akhir := {}
var ulangan = null             # tayangan ulang gol
var komentar = null
var pengamat = null            # memilih apa yang dibahas komentator
var _lapis_atur: CanvasLayer = null      # papan kamera atau tombol di atas laga yang dijeda
var rapor := Rapor.new()       # nilai tiap pemain
var catatan := {}              # angka per tim untuk tests/ukur_laga.gd dan papan akhir

func catat_laga(n: String, t: int) -> void:
	if not catatan.has(n):
		catatan[n] = [0, 0]
	catatan[n][t] += 1

func _init(c := {}) -> void:
	cfg = c
	otak = Otak.new(self)
	kiper = Kiper.new(self)

func _ready() -> void:
	rng.randomize()
	mode = String(cfg.get("mode", "laga"))
	auto = bool(cfg.get("auto", auto))
	jar = String(cfg.get("jaringan", ""))
	_tempo = _tempo_dasar()
	if not auto:
		_generasi_tempo += 1
		_generasi = _generasi_tempo
		Engine.time_scale = _tempo
	practice = mode != "laga"
	Settings.pasang_fps(true)
	lancar = Lancar.new(get_viewport())
	teams = cfg.get("tim", [])
	if teams.size() < 2:
		teams = [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(1, 0, rng))]
	half_time = float(cfg.get("babak_detik", Settings.half_minutes * 60.0))
	clock = half_time
	if cfg.has("babak"):
		score = (Jenjang.isi_babak(cfg)["skor"] as Array).duplicate()
	if mode == "oper":
		clock = 60.0
	Efek.enabled = true
	if not cfg.has("dunia"):      # tantangan di Jelajah Kampung: lapangannya sudah berdiri
		if teams.size() > 0:
			Lapangan.warna_rumah = teams[0]["jersey"]
		Lapangan.markas = cfg.get("markas", {})
		Lapangan.build(self, Settings.quality, String(cfg.get("lapangan", "arena")))
	Suara.gema(String(cfg.get("lapangan", "arena")) in ["gor", "arena"])
	Pemain.Rupa.cermin = Settings.pantulan and (Settings.pc or Settings.grafis >= 2) and not Lapangan.Medan.aktif
	tree_exiting.connect(func() -> void: Pemain.Rupa.cermin = false)      # menu memakai lantainya sendiri
	lancar.pasang.call_deferred()
	cam = Camera3D.new()
	cam.fov = 37.0
	cam.far = 420.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.current = true
	ball = Bola.new()
	if cfg.has("bola"):      # mabar: kedua tablet memakai bola pilihan tuan rumah
		ball.corak = Mabar.corak_bola(cfg["bola"])
	add_child(ball)
	ball.setup()
	_spawn_teams()
	if mode == "laga":
		kartu = Kartu.new(self)
		wasit = Wasit.new(self)
	if cfg.has("pinggir"):
		pinggir = Pinggir.new(self)
		pinggir.siap()
	if Bayang.perlu() or (Settings.bayangan > 0 and cfg.get("lapangan") != "gang"):      # selain sore: empat lampu, jadi bayangannya selalu ada
		var by := Bayang.new()
		add_child(by)
		by.siapkan((semua + (wasit.orang if wasit != null else []) + (pinggir.badan() if pinggir != null else [])).map(func(p) -> Node3D: return p.model), ball, String(cfg.get("lapangan", "arena")), Lapangan.lampu_malam())
	_siapkan_mabar()
	_siapkan_berdua()
	if cfg.has("satu"):
		satu = SatuOrang.new(self)
		satu.mulai()
	if mode == "laga" and (not auto or cfg.has("ulangan")):
		ulangan = Ulangan.new(self)
		komentar = Komentar.new()
		add_child(komentar)
		pengamat = Pengamat.new(self, komentar)
		if cfg.has("masuk"):
			pengamat.sambut(1.2)
		if jar != "tamu":
			ball.body_entered.connect(_cek_tiang)
	_markers()
	_layer = CanvasLayer.new()
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	hud = Hud.new()
	_layer.add_child(hud)
	hud.game = self
	if pinggir != null:
		pinggir.pasang_papan()
	hud.aksi_tekan.connect(_on_press)
	hud.aksi_lepas.connect(_on_release)
	hud.jeda_ditekan.connect(toggle_pause)
	hud.kamera_ditekan.connect(ganti_kamera)
	if berdua:
		hud.berdua(cfg["berdua"]["alat"])
		hud.pad2.tekan.connect(func(n: String) -> void: _tombol_teman(n, true, 0.0))
		hud.pad2.lepas.connect(func(n: String, lama: float) -> void: _tombol_teman(n, false, lama))
		hud.stik_lepas.connect(_stik_lepas)
	elif PC.aktif:
		Pad.putus.connect(_jeda_sendiri)
	if PC.aktif:
		get_window().focus_exited.connect(_jeda_sendiri)
	if practice:
		latihan = Latihan.new()
		latihan.m = self
		add_child(latihan)
	match mode:
		"giring", "rondo", "gocek", "santai", "tutorial":
			latihan.mulai()
		"bebas":
			_drill_reset()
		"tembak":
			_drill_reset()
		"penalti":
			_drill_reset()
		"oper":
			_oper_reset()
			state = "play"
		_:
			if jar != "tamu":
				start_kickoff(half - 1)
	_update_camera(100.0)
	if not cfg.has("masuk"):
		buka_suara()

## Peluit pertama; ditunda selama tim masih berjalan di lorong (masuk.gd).
func buka_suara() -> void:
	# Lewati adegan masuk mendarat rapi di kickoff: posisi awal, bola diam di tengah.
	# Ketukan lewati yang sama tidak boleh diteruskan jadi umpan, jadi masukan ditahan
	# sebentar lewat penjaga state_t di _on_press.
	if cfg.has("masuk") and state == "kickoff":
		start_kickoff(half - 1)
	Suara.musik("")
	Suara.sorak_latar(0.35 if mode == "laga" else 0.12)
	Suara.main("peluit", 0.6)
	if mode == "laga":
		_seru("tepuk", 0.8)
	if komentar != null:
		komentar.bungkam()
		komentar.kata("mulai", 0.9)
		if not cfg.has("masuk"):
			pengamat.sambut(1.2)

# ------------------------------------------------------------------ penyiapan
func _roles_for(t: int) -> Array:
	return Latihan.peran(mode, t, int(cfg.get("sulit", 0)))

func _spawn_teams() -> void:
	teams = teams.duplicate()
	for t in 2:
		# urutan pemain boleh berubah selama laga tanpa mengubah susunan yang tersimpan
		teams[t] = (teams[t] as Dictionary).duplicate()
		for n in ["pemain", "tampil"]:
			if teams[t].has(n):
				teams[t][n] = (teams[t][n] as Array).duplicate()
		var c: Dictionary = teams[t]
		skuad[t] = (c.get("pemain", []) as Array).duplicate()
		segar[t].resize(maxi(5, skuad[t].size()))
		segar[t].fill(1.0)
		for m in Skuad.MAMPU:
			var n := 0.0
			for r in range(1, 5):
				n += float((skuad[t][r] as Dictionary).get("mampu", {}).get(m, 60)) / 4.0 if r < skuad[t].size() else 15.0
			_acuan[t][m] = n
		for r in _roles_for(t):
			var p = Pemain.new()
			add_child(p)
			p.setup(self, t, r, Pemain.Rupa.seragam(c, r), _benih(t, r))
			_isi_pemain(p)
			semua.append(p)
			players.append(p)
			team_players[t].append(p)
			var kp: Vector2 = tempat_mulai(t, r)
			p.global_position = Vector3(kp.x * attack_sign(t), 0, kp.y)
	if not auto or practice:
		human = role_of(0, 4)

## Daftar yang ikut main disusun lagi sesudah ada yang keluar atau masuk.
func susun_tim() -> void:
	players = semua.filter(func(p) -> bool: return not p.keluar)
	for t in 2:
		team_players[t] = players.filter(func(p) -> bool: return p.team == t)

## Pemain yang keluar tidak bisa dikendalikan lagi: kendali pindah ke kawan terdekat dengan bola.
func lepas_kendali(p) -> void:
	if satu != null or pinggir != null:
		return
	if p == human:
		human = null
		switch_player()
	elif p == orang2:
		orang2 = null
		_sebagai_teman(switch_player)
	else:
		for r: Rekan in rekan:
			if r != _duduk and r.orang == p:
				r.orang = null
				_pakai_rekan(r)
				_sebagai_teman(switch_player)
				return

func _benih(t: int, r: int) -> int:
	var d: Array = teams[t].get("pemain", [])
	return int(d[r]["wajah"]) if r < d.size() and (d[r] as Dictionary).has("wajah") else r + t * 5 + int(teams[t].get("benih", 0))

## Nama, nomor, dan kemampuan dari daftar pemain ke badan yang di lapangan.
func _isi_pemain(p) -> void:
	var d: Array = teams[p.team].get("pemain", [])
	p.data = d[p.role] if p.role < d.size() else {}
	p.no_skuad = maxi(p.role, skuad[p.team].find(p.data))
	p.selebrasi = String(p.data.get("selebrasi", ""))
	p.set_nama(String(p.data.get("nama", "")), int(p.data.get("nomor", p.number)))
	var laju := 1.0
	if not (berdua or cfg.has("berdua")) or int(cfg["berdua"]["tim2"]) == 0:      # dua orang beradu: kaki kedua tim sama cepat
		laju = 1.0 + 0.018 * latih("lari") if p.team == 0 else 0.89 + 0.14 * strength(1)
		if cfg.has("pinggir") and p.team == 0:      # kedua tim dijalankan komputer: ukurannya sama
			laju = 0.89 + 0.14 * strength(0) + 0.012 * latih("lari")
	if p.role != 0:
		laju *= 1.0 + 0.055 * beda(p, "lari")
	p.base_speed = (5.0 if p.role == 0 else Pemain.LAJU) * laju
	p.sprint_speed = (6.6 if p.role == 0 else Pemain.LAJU_LARI) * laju

## Kelebihan (+1) atau kekurangan (-1) pemain ini dibanding rata-rata timnya. Mutu tim sendiri ada di strength().
func beda(p, k: String) -> float:
	var m: Dictionary = p.data.get("mampu", {})
	if m.is_empty():
		return 0.0
	var a: float = _acuan[p.team][k]
	if p.role == 0:
		a += 16.0 if k == "tahan" else -10.0
	return clampf((float(m[k]) - a) / 18.0, -1.0, 1.0)

## Mutu seorang pemain untuk satu kemampuan, 0 sampai 1: mutu timnya digeser kelebihannya, lalu dikurangi lelah.
func mutu(p, k: String) -> float:
	return clampf(strength(p.team) + 0.16 * beda(p, k) - 0.16 * lelah(p) + (pinggir.dorong(k) if pinggir != null and p.team == 0 else 0.0), 0.0, 1.0)

## 0 selama masih bugar, 1 kalau habis tenaga.
func lelah(p) -> float:
	if p.wasit:
		return 0.0
	return clampf((0.62 - float(segar[p.team][p.role])) / 0.5, 0.0, 1.0)

func _kuras(dt: float) -> void:
	if state != "play" or mode != "laga":
		return
	var tim: int = ball.holder.team if ball.holder != null else ball.last_team
	if tim >= 0:
		kuasa[tim] += dt
	for p in players:
		if p.role != 0:
			segar[p.team][p.role] = maxf(0.08, segar[p.team][p.role] - dt * (0.16 + 0.11 * p.flat_speed()) / (half_time * 2.0))

## Badan di lapangan disamakan dengan urutan daftar pemain sesudah ada pergantian.
func pasang_susunan(t: int) -> void:
	if Mabar.siaran:
		Mabar.kabar("susunan", [t, (teams[t]["pemain"] as Array).map(func(d) -> int: return skuad[t].find(d))])
	for p in team_players[t]:
		var d: Array = teams[t]["pemain"]
		if p.role >= d.size() or p.data == d[p.role]:
			continue
		p.ganti_orang(teams[t]["tampil"][p.role] if teams[t].has("tampil") else {}, _benih(t, p.role))
		_isi_pemain(p)
		hud.lupakan(p)

## Pelatih komputer: yang paling lelah diganti cadangan seposisi.
func _ganti_lelah(t: int) -> void:
	for r in range(1, 5):
		if segar[t][r] > 0.66 or role_of(t, r) == null or satu != null and role_of(t, r) == satu.aku:
			continue
		var j := saran_ganti(t, r)
		if j >= 0:
			tukar_urutan(t, r, j)
	pasang_susunan(t)

## Cadangan terbaik untuk peran r, atau -1.
func saran_ganti(t: int, r: int) -> int:
	var d: Array = teams[t]["pemain"]
	var baik := -1
	for j in range(5, d.size()):
		if kartu != null and kartu.kena_merah(t, j):
			continue
		if (int(d[j]["posisi"]) == 0) == (r == 0) and (baik < 0 or Skuad.nilai(d[j], r) * lerpf(0.75, 1.0, segar[t][j]) > Skuad.nilai(d[baik], r) * lerpf(0.75, 1.0, segar[t][baik])):
			baik = j
	return baik

func tukar_urutan(t: int, i: int, j: int) -> void:
	for l in [teams[t]["pemain"], teams[t].get("tampil", []), segar[t]]:
		if maxi(i, j) < l.size():
			var a = l[i]
			l[i] = l[j]
			l[j] = a

## Tingkat latihan tim kamu (0 sampai 5) untuk "lari", "tembak", "rebut", "kiper".
func latih(jenis: String) -> int:
	return int((teams[0].get("latih", {}) as Dictionary).get(jenis, 0))

## Jurus yang dipasang tim kamu. Lihat Jenjang.JURUS.
func jurus(t: int, j: String) -> bool:
	return t == 0 and (teams[0].get("jurus", []) as Array).has(j)

## Gaya main lawan mengubah kebiasaan komputer. Lihat Data.GAYA.
func gaya(t: int) -> String:
	return String(teams[t].get("gaya", "")) if t == 1 else ""

## Mutu kaki: ketelitian, kecepatan, keberanian merebut.
func strength(t: int) -> float:
	return float(teams[t].get("kekuatan", 0.5))

## Mutu kepala: kecepatan membaca permainan. Tim lemah kalah karena kakinya, bukan karena melamun.
func nalar(t: int) -> float:
	return lerpf(0.55, 1.0, strength(t))

var _taktik := [{}, {}]
func taktik(t: int, k: String):
	if _taktik[t].is_empty():
		_taktik[t] = Taktik.untuk(teams[t])
	if t == 0 and pinggir != null:      # teriakan dari pinggir lapangan mengalahkan papan sementara waktu
		var u = pinggir.ubah(k)
		if u != null:
			return u
	return _taktik[t][k]

func ganti_taktik(t: int, isi: Dictionary) -> void:
	teams[t]["taktik"] = Taktik.sah(isi)
	_taktik[t] = {}

## Tim yang kurang orang: pivot mengisi tempat kawan yang keluar.
func _isi_tempat(t: int, peran: int) -> int:
	if peran == 4 and kartu != null and not kartu.keluar.is_empty():
		for r in [1, 2, 3]:
			if role_of(t, r) == null:
				return r
	return peran

func tempat_mulai(t: int, peran: int) -> Vector2:
	peran = _isi_tempat(t, peran)
	return Taktik.FORMASI[taktik(t, "formasi")]["mulai"][peran]

func tempat_jaga(t: int, peran: int) -> Vector2:
	peran = _isi_tempat(t, peran)
	return Taktik.FORMASI[taktik(t, "formasi")]["jaga"][peran]

func _ring(col: Color, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r
	tm.outer_radius = r + 0.12
	tm.rings = 32
	tm.ring_segments = 4
	mi.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = col
	mi.material_override = rm
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.scale = Vector3(1, 0.05, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

var _tanda2 := []
func _markers() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("4be36a")
	marker_tri = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.0
	cm.height = 0.32
	cm.radial_segments = 3
	cm.rings = 1
	marker_tri.mesh = cm
	marker_tri.material_override = m
	marker_tri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker_tri.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(marker_tri)
	marker_ring = _ring(Color(0.29, 0.89, 0.42, 0.8), 0.5)
	if berdua:
		var m2: StandardMaterial3D = m.duplicate()
		m.albedo_color = Color("2fd6ff")
		m2.albedo_color = Color("ff7a2e")
		marker_ring.queue_free()
		marker_ring = _ring(Color(0.18, 0.84, 1.0, 0.85), 0.5)
		_tanda2 = [marker_tri.duplicate(), _ring(Color(1.0, 0.48, 0.18, 0.85), 0.5)]
		_tanda2[0].material_override = m2
		add_child(_tanda2[0])
	target_ring = _ring(Color(0.2, 0.95, 1.0, 0.9), 0.75)
	target_ring.visible = false

# ------------------------------------------------------------------ bantuan
## Tempo dasar laga ini. Mabar dipaksa normal supaya dua HP tetap serempak, dan laga
## otomatis (tes) mengikuti time_scale yang dipasang tesnya sendiri.
func _tempo_dasar() -> float:
	return 1.0 if auto or jar != "" else Settings.tempo()

## Ganti kecepatan dari menu jeda: langsung berlaku begitu laga dilanjutkan,
## tanpa memulai ulang laga. Setelan yang sama dengan layar Atur.
func atur_kecepatan(i: int) -> void:
	Settings.kecepatan = clampi(i, -2, 2)
	Settings.save_settings()
	_tempo = _tempo_dasar()
	if not auto:
		Engine.time_scale = _tempo

## Gerak lambat sesaat: tempo dipulihkan timer, tetapi pemain bisa keluar
## atau mulai ulang sebelum timernya bunyi. Lambda tidak boleh menyentuh
## laga yang sudah dibebaskan, dan tidak boleh menimpa tempo menu atau
## laga pengganti, jadi yang ditahan hanya weakref dan generasinya dicek.
func _lambat_sesaat(laju: float, lama: float) -> void:
	Engine.time_scale = _tempo * laju
	var lemah: WeakRef = weakref(self)
	var gen := _generasi_tempo
	get_tree().create_timer(lama, true, false, true).timeout.connect(func() -> void:
		var laga = lemah.get_ref()
		# generasi berubah berarti laga ini keluar atau diganti laga lain;
		# laga otomatis yang beralih manual generasinya 0 tetapi tetap
		# berhak memulihkan temponya selama belum ada yang mengambil alih
		if laga != null and _generasi_tempo == gen:
			Engine.time_scale = laga._tempo)

## Jam laga berjalan normal di semua tempo: dt fisika sudah dikali tempo, jadi dibagi lagi.
## Mengembalikan true kalau waktunya habis.
func _kurangi_jam(dt: float) -> bool:
	clock -= dt / _tempo
	if clock <= 0.0:
		clock = 0.0
		return true
	return false

## Penalti dan titik 10 meter yang sudah diberikan wajib ditendang sebelum babak
## berakhir: jam berhenti selama penendang mengambil bola, membidik, dan selama
## bola hasil tendangannya meluncur (penalti_t). Bola mati lain jamnya tetap jalan.
func _jam_ditahan() -> bool:
	return mode == "laga" and ((state in ["ambil", "setpiece", "kartu"] and _jenis_mati in ["penalti", "sepuluh"]) or (state == "play" and penalti_t > 0.0))

## Menit laga, dihitung seolah dua kali 20 menit.
func menit() -> int:
	return clampi(ceili(((half - 1) * half_time + half_time - clock) / maxf(1.0, half_time * 2.0) * 40.0), 1, 40)

func attack_sign(t: int) -> float:
	return 1.0 if t == 0 else -1.0

func role_of(t: int, r: int):
	for p in team_players[t]:
		if p.role == r:
			return p
	return null

## Pemain dengan peran itu, atau kawan yang lain bila ia sedang di luar.
func role_atau(t: int, r: int):
	for i in [r, 4, 3, 2, 1, 0]:
		var p = role_of(t, i)
		if p != null:
			return p
	return null

func gk_of(t: int):
	return role_of(t, 0)

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func screen_pos(p: Vector3) -> Vector2:
	return cam.unproject_position(p)

func in_area(p: Vector3, t: int) -> bool:
	var gx := -HX * attack_sign(t)
	return absf(p.x - gx) < 6.2 and absf(p.z) < 7.6

func is_locked(p) -> bool:
	return (state == "setpiece" or state == "kickoff" or state == "adu_siap" or state == "siap_penalti") and p == setpiece_taker

# ------------------------------------------------------------------ main bareng
func _siapkan_mabar() -> void:
	if jar == "":
		return
	_tamu = Tamu.new(self)
	kursi = cfg.get("kursi", [])
	kursiku = int(cfg.get("kursiku", 0))
	if jar == "tamu":
		timku = int(cfg.get("tim_tamu", 1))
		human = null
		for p in semua:
			p.boneka = true
		ball.boneka = true
		ball.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		ball.freeze = true
		Mabar.potret.connect(_tamu.terima)
		Mabar.kabar_masuk.connect(_tamu.terima_kabar)
		Mabar.lapor_siap()
	elif not kursi.is_empty():
		var awal := [0, 0]
		awal[timku] = 1      # tuan rumah sudah memegang penyerang timnya
		for i in range(1, 4):
			if kursi[i] < 0:
				continue
			var r := Rekan.new()
			r.kursi = i
			r.tim = kursi[i]
			r.orang = role_of(r.tim, 4 - awal[r.tim])
			awal[r.tim] += 1
			rekan.append(r)
		if not rekan.is_empty():
			_pakai_rekan(rekan[0])
		Mabar.siaran = true
		Mabar.tombol_kursi.connect(_tombol_kursi)
		Mabar.kursi_pergi.connect(_kursi_pergi)
	else:
		tim2 = int(cfg.get("tim_tamu", 1))
		orang2 = role_of(tim2, 4 if tim2 != timku else 3)
		Mabar.siaran = true
		Mabar.tombol.connect(_tombol_teman)

func _siapkan_berdua() -> void:
	if not cfg.has("berdua") or jar != "":
		return
	berdua = true
	tim2 = int(cfg["berdua"]["tim2"])
	orang2 = role_of(tim2, 4 if tim2 != timku else 3)

## Stik salah satu pemain lepas: laga dihentikan dulu.
func _stik_lepas(siapa: int) -> void:
	if state != "end" and papan == null:
		toggle_pause()
	if papan != null:
		papan.kabari("Stik pemain %d lepas. Sambungkan lagi%s." % [siapa + 1, ", atau lanjut dan timnya dipegang komputer" if siapa == 1 else ""])

## Laga lanjut tanpa stik pemain 2: badannya dipegang komputer sampai stiknya kembali.
func _cek_orang2() -> void:
	if not berdua:
		return
	if hud.ada_stik2() and orang2 == null:
		orang2 = role_atau(tim2, 4 if human == null or human.role != 4 or tim2 != timku else 3)
		if orang2 == human:
			orang2 = null
			_sebagai_teman(switch_player)
	elif not hud.ada_stik2() and orang2 != null and not auto:
		orang2.move_dir = Vector3.ZERO
		orang2.sprinting = false
		orang2 = null

## Getar di stik orang yang memegang pemain ini; tanpa pemain berarti semua stik.
func _getar(p, halus: float, berat: float, lama: float) -> void:
	if auto or hud == null:
		return
	if Settings.getar_hp and (p == null or p == human):
		Input.vibrate_handheld(int(lama * 1000.0))
	if p == null or p == human:
		if hud.pakai_pad():
			Pad.getar(hud.pad1.alat, halus, berat, lama)
	if berdua and (p == null or p == orang2) and hud.ada_stik2():
		Pad.getar(hud.pad2.alat, halus, berat, lama)

func dikendali(p) -> bool:
	if p == null or p == human or p == orang2:
		return p != null
	for r: Rekan in rekan:
		if r != _duduk and r.orang == p:
			return true
	return false

## Rekan r menempati tempat "teman", yang sebelumnya di sana disimpan. Hanya boleh saat _kend 0.
func _pakai_rekan(r: Rekan) -> void:
	if r == null:
		return
	if r != _duduk:
		_simpan_rekan()
		_duduk = r
		orang2 = r.orang
		tim2 = r.tim
		charge2 = r.charge
		tahan[1] = r.tahan
		isi[1] = r.isi
		isi_jenis[1] = r.isi_jenis
		_paduan[1] = r.paduan
		_siap[1] = r.siap
		titip[1] = r.titip
		_ganti_t[1] = r.ganti_t
		bidik[1] = r.bidik
		_bidik_nyala[1] = r.bidik_nyala
	Mabar.pakai_masukan(r.kursi)

func _simpan_rekan() -> void:
	if _duduk == null:
		return
	var r := _duduk
	r.orang = orang2
	r.charge = charge2
	r.tahan = tahan[1]
	r.isi = isi[1]
	r.isi_jenis = isi_jenis[1]
	r.paduan = _paduan[1]
	r.siap = _siap[1]
	r.titip = titip[1]
	r.ganti_t = _ganti_t[1]
	r.bidik = bidik[1]
	r.bidik_nyala = _bidik_nyala[1]

func _tombol_kursi(k: int, n: String, turun: bool, lama: float) -> void:
	for r: Rekan in rekan:
		if r.kursi == k:
			_pakai_rekan(r)
			_tombol_teman(n, turun, lama)
			return

## Teman keluar di tengah laga: badannya dipegang komputer, laga jalan terus.
func _kursi_pergi(k: int, nama: String) -> void:
	for r: Rekan in rekan:
		if r.kursi != k:
			continue
		_pakai_rekan(r)
		if orang2 != null:
			orang2.move_dir = Vector3.ZERO
			orang2.sprinting = false
		orang2 = null
		tim2 = -1
		charge2 = -1.0
		tahan[1] = {}
		isi[1] = -1.0
		_siap[1] = {}
		_duduk = null
		rekan.erase(r)
		kursi[k] = -1
		if not rekan.is_empty():
			_pakai_rekan(rekan[0])
		hud.show_msg("%s keluar, digantikan komputer" % nama, Color("ffc21a"), 2.4)
		return

## Pemain yang sedang dipegang tiap kursi.
func pengendali() -> Array:
	if jar == "tamu":
		return orang_kursi
	var out := [human if _kend == 0 else orang2, null, null, null]
	for r: Rekan in rekan:
		out[r.kursi] = r.orang if r != _duduk else (orang2 if _kend == 0 else human)
	return out

func tenaga_kursi(k: int) -> float:
	if k == 0:
		return charge if _kend == 0 else charge2
	for r: Rekan in rekan:
		if r.kursi == k:
			return r.charge if r != _duduk else (charge2 if _kend == 0 else charge)
	return -1.0

## Ada orang (bukan komputer) yang memegang tim t.
func _tim_dipegang(t: int) -> bool:
	return t == timku or orang2 != null and t == tim2 or rekan.any(func(r: Rekan) -> bool: return r.tim == t)

func _tenaga_habis() -> void:
	charge2 = -1.0
	for r: Rekan in rekan:
		r.charge = -1.0

## Ada orang di tim t yang sedang menahan tombol bertahan n.
func _ada_tahan(t: int, n: String) -> bool:
	if tahan[0].has(n) and t == (timku if _kend == 0 else tim2):
		return true
	return rekan.any(func(r: Rekan) -> bool: return r.tim == t and (tahan[1] if r == _duduk else r.tahan).has(n))

## Jalankan perintah atas nama teman: untuk sesaat 'human', 'charge', dan 'timku' adalah miliknya.
func _sebagai_teman(f: Callable) -> void:
	_tukar()
	f.call()
	_tukar()

func _tukar() -> void:
	var h = human
	human = orang2
	orang2 = h
	var c := charge
	charge = charge2
	charge2 = c
	var t := timku
	timku = tim2
	tim2 = t
	_kend = 1 - _kend

func _tombol_teman(n: String, turun: bool, lama: float) -> void:
	if n == "lewati_ulangan":      # permintaan tamu; yang memutuskan tetap tuan rumah, jadi kedua HP serempak
		if turun:
			lewati_ulangan()
		return
	_sebagai_teman(_on_press.bind(n) if turun else _on_release.bind(n, lama))

func _kendali(dt: float) -> void:
	_human_control(dt)
	if not rekan.is_empty():
		for r: Rekan in rekan:
			_pakai_rekan(r)
			if orang2 != null:
				_sebagai_teman(_human_control.bind(dt))
		return
	if orang2 != null:
		_sebagai_teman(_human_control.bind(dt))

## Bola sampai ke p: siapa pun yang memegang timnya langsung mengendalikan p. Kalau dua orang satu tim, yang terdekat.
func _pegang_kendali(p) -> void:
	if auto or satu != null or pinggir != null or p == null or dikendali(p) or (p.role == 0 and (mode != "laga" or ball.holder != p)):
		return
	if not rekan.is_empty():
		_pegang_regu(p)
		return
	var aku: bool = human != null and p.team == timku
	var dia: bool = orang2 != null and p.team == tim2
	if aku and dia:
		aku = flat_dist(human.global_position, p.global_position) <= flat_dist(orang2.global_position, p.global_position)
		dia = not aku
	var lama = human if aku else (orang2 if dia else null)
	if lama != null:
		lama.move_dir = Vector3.ZERO
		lama.sprinting = false
	if aku or (human == null and orang2 == null and p.team == timku):
		human = p
	elif dia:
		orang2 = p

## 2 lawan 2: bola ke p dipegang orang terdekat di timnya.
func _pegang_regu(p) -> void:
	var dibalik := _kend == 1
	if dibalik:
		_tukar()
	var tadi := _duduk
	var siapa := pengendali()
	var pilih := -1
	for i in 4:
		if (i == 0 or rekan.any(func(r: Rekan) -> bool: return r.kursi == i)) and int(kursi[i]) == p.team and (pilih < 0 or siapa[i] != null and (siapa[pilih] == null
				or flat_dist(siapa[i].global_position, p.global_position) < flat_dist(siapa[pilih].global_position, p.global_position))):
			pilih = i
	if pilih >= 0:
		if siapa[pilih] != null:
			siapa[pilih].move_dir = Vector3.ZERO
			siapa[pilih].sprinting = false
		if pilih == 0:
			human = p
		for r: Rekan in rekan:
			if r.kursi == pilih:
				_pakai_rekan(r)
				orang2 = p
	_pakai_rekan(tadi)
	if dibalik:
		_tukar()

## Arah stik orang yang memegang tim t, atau null bila tim itu milik komputer.
func stik_kiper(t: int):
	if auto or satu != null or pinggir != null or hud == null:
		return null
	if not rekan.is_empty():
		if t == int(kursi[0]):
			return _arah_pengendali(0)
		for r: Rekan in rekan:
			if r.tim == t:
				return Mabar.stik_kursi(r.kursi)
		return null
	if t == timku:
		return arah_stik()
	return (_arah2() if berdua else Mabar.stik_tamu) if t == tim2 and orang2 != null else null

func _arah2() -> Vector3:
	return ke_dunia(hud.joy2)

## Pesan yang hanya berarti untuk pemegang tim t.
func _pesan_tim(t: int, teks: String, col: Color, lama: float) -> void:
	if not rekan.is_empty():
		var siar := Mabar.siaran
		Mabar.siaran = false
		if t == int(kursi[0]):
			hud.show_msg(teks, col, lama)
			Suara.main("kentongan", 0.8)
		Mabar.siaran = siar
		Mabar.kabar("pesan_tim", [t, teks, col, lama])
		return
	if t == timku or berdua and t == tim2:
		var s := Mabar.siaran
		Mabar.siaran = false
		hud.show_msg(teks, col, lama)
		Suara.main("kentongan", 0.8)
		Mabar.siaran = s
	if t == tim2 and not berdua:
		Mabar.kabar("pesan", [teks, col, lama])
		Mabar.kabar("suara", ["kentongan", 0.8, 1.0])

## Kabar dari tuan rumah, diputar tepat pada waktunya oleh tamu.gd.
func kabar_tamu(jenis: String, isi: Array) -> void:
	match jenis:
		"pesan_tim":
			if isi.size() == 4 and isi[0] is int and isi[0] == timku and isi[2] is Color:
				hud.show_msg(String(isi[1]).left(60), isi[2], clampf(float(isi[3]), 0.2, 5.0))
				Suara.main("kentongan", 0.8)
		"suara":
			Suara.main(String(isi[0]), float(isi[1]), float(isi[2]), isi[3] if isi.size() > 3 and isi[3] is Vector3 else null)
		"pesan":
			hud.show_msg(String(isi[0]), isi[1], float(isi[2]))
		"sorot", "aksi", "henti":
			var i := int(isi[1] if jenis == "sorot" else isi[0])
			if i < 0 or i >= semua.size():
				return
			if jenis == "sorot":
				hud.sorot(String(isi[0]), semua[i], isi[2])
			elif jenis == "aksi":
				semua[i].aksi(String(isi[1]), float(isi[2]), float(isi[3]))
			else:
				semua[i].hentikan_aksi()
		"wasit":
			if wasit != null and isi.size() == 1 and isi[0] is float:
				wasit.tunjuk(isi[0])
		"kartu", "sudut":
			if kartu != null:
				kartu.kabar_tamu(jenis, isi)
		"susunan":
			_susunan_tamu(isi)
		"tirai":
			hud.tirai(_update_camera.bind(100.0))
		"gol":
			_kick_team = int(isi[0])
			_efek_gol(int(isi[0]), isi[1], isi[2])
			ulangan.tandai_gol(semua[clampi(int(isi[7]), 0, semua.size() - 1)], float(isi[8]), isi[2])
			daftar_gol.append([int(isi[0]), String(isi[3]), menit()])
			hud.gol(teams[int(isi[0])], String(isi[3]), int(isi[4]), bool(isi[5]), String(isi[6]), String(isi[9]) if isi.size() > 9 else "")
		"komentar":
			_ucap(String(isi[0]), int(isi[1]), String(isi[2]))
		"amati":
			if pengamat != null and isi.size() == 4 and isi[0] is String and (isi[1] == 0 or isi[1] == 1) and isi[2] is int and isi[2] < semua.size() and isi[3] is String:
				pengamat.terima(isi[0], isi[1], semua[isi[2]] if isi[2] >= 0 else null, isi[3])
		"kilat":
			Efek.kick_flash(self, isi[0])
		"efek":
			_efek(String(isi[0]), isi[1])
		"statistik":
			if isi.size() == STATISTIK.size() * 2 + 2 and isi.all(func(x) -> bool: return x is int and x >= 0 and x < 10000):
				kuasa = [float(isi[0]), float(isi[1])]
				for i in STATISTIK.size():
					catatan[STATISTIK[i]] = [isi[2 + i * 2], isi[3 + i * 2]]
		"selesai":
			if _ended:
				return
			_ended = true
			state = "end"
			nilai_akhir = _sah_nilai(isi)
			_ucap("akhir", -1, "")
			if juara() == timku:
				_riuh = 1.0
			_show_end_panel((cfg["hasil_cb"] as Callable).call({"skor": score.duplicate(), "timku": timku, "pen": null, "nilai": nilai_akhir, "rapor": nilai_tim(0), "rapor2": nilai_tim(1),
				"terbaik": [semua[nilai_akhir[1]].team, semua[nilai_akhir[1]].no_skuad] if not nilai_akhir.is_empty() else [-1, -1]}))

## Urutan pemain satu tim dari tuan rumah, sesudah ada pergantian. Isinya harus urutan yang sah dari skuad yang sudah dikenal.
func _susunan_tamu(isi: Array) -> void:
	if isi.size() != 2 or not isi[0] is int or not (isi[0] == 0 or isi[0] == 1) or not isi[1] is Array:
		return
	var t: int = isi[0]
	var urut: Array = isi[1]
	if urut.size() != skuad[t].size() or range(urut.size()).any(func(i) -> bool: return not urut.has(i)):
		return
	for i in urut.size():
		for j in range(i + 1, urut.size()):
			if teams[t]["pemain"][i] != skuad[t][urut[i]] and teams[t]["pemain"][j] == skuad[t][urut[i]]:
				tukar_urutan(t, i, j)
	pasang_susunan(t)

const STATISTIK := ["tembak", "ke_gawang", "oper", "oper_sampai", "kecele", "rebut_bersih", "tepis", "sambar", "sudut", "langgar", "kuning", "merah"]
func papan_statistik() -> Array:
	var a := [int(kuasa[0]), int(kuasa[1])]
	for n in STATISTIK:
		a.append_array(catatan.get(n, [0, 0]))
	return a

## Kiriman tuan rumah diperiksa dulu bentuknya.
func _sah_nilai(isi: Array) -> Array:
	if isi.size() != 2 or not isi[0] is Array or isi[0].size() != semua.size() or not isi[1] is int or isi[1] < 0 or isi[1] >= semua.size():
		return []
	for x in isi[0]:
		if not x is Array or x.size() != 3 or not (x[0] is float and x[1] is int and x[2] is int):
			return []
	return isi

func juara() -> int:
	return -1 if score[0] == score[1] else (0 if score[0] > score[1] else 1)

var _tersendat_tampil := false

func _tamu_langkah(dt: float) -> void:
	if Mabar.tersendat and not _tersendat_tampil:
		_tersendat_tampil = true
		hud.show_msg("Koneksi tersendat, menunggu tuan rumah", Color("ffc21a"), 2.6)
	elif not Mabar.tersendat:
		_tersendat_tampil = false
	if isi[0] >= 0.0:
		isi[0] = minf(1.0, isi[0] + dt * 1.25)
	Mabar.kirim_stik(arah_stik(), hud.is_down("lari") or Input.is_physical_key_pressed(KEY_SHIFT), bidik[0])
	var akhir := state == "end"
	_tamu.langkah(dt)
	if akhir:
		state = "end"
	if kartu != null:
		kartu.langkah_tamu()
		if state != "ulang":
			wasit.langkah(dt)
	if _geledek_t > 0.0 and ball.holder == null and int(_t * 60.0) % 2 == 0:
		Efek.geledek(self, ball.global_position)

func wants_action_hint() -> bool:
	return human != null and is_locked(human) and state_t > 0.6

func has_possession(t: int) -> bool:
	if state in ["ambil", "setpiece", "kartu"] and setpiece_taker != null:
		return setpiece_taker.team == t
	if ball.holder != null:
		return ball.holder.team == t
	return ball.last_team == t and ball.linear_velocity.length() > 2.5

func openness(pos: Vector3, t: int) -> float:
	var best := 99.0
	for o in team_players[1 - t]:
		best = minf(best, flat_dist(o.global_position, pos))
	return best

func lane_free(a: Vector3, b: Vector3, t: int) -> float:
	var best := 99.0
	var ab := b - a
	ab.y = 0
	var l2 := ab.length_squared()
	if l2 < 0.01:
		return best
	for o in team_players[1 - t]:
		var ap: Vector3 = o.global_position - a
		ap.y = 0
		var u := clampf(ap.dot(ab) / l2, 0.0, 1.0)
		var closest := a + ab * u
		best = minf(best, flat_dist(closest, o.global_position))
	return best

## Titik tiap pemain saat bola mati: memberi jarak, membentuk pagar, atau keluar daerah penalti.
func tempat_mati(o) -> Vector3:
	if setpiece_taker == null:
		return otak.tempat(o)
	var t: int = setpiece_taker.team
	var s := attack_sign(t)
	if _jenis_mati in ["penalti", "sepuluh"]:
		var i: int = clampi(o.role - 1, 0, 3)
		return Vector3(_tujuan_mati.x - s * (3.2 + 0.8 * (i % 2)), 0, [-5.6, -2.6, 2.6, 5.6][i] + (0.9 if o.team == t else -0.9))
	var gol := Vector3(HX * s, 0, 0)
	if o.team == t and _susunan_mati():
		var v: Vector2 = Taktik.TEMPAT[_jenis_mati][taktik(t, _jenis_mati)][o.role - 1]
		return Vector3(s * (HX - v.x), 0, v.y * HZ * (signf(_tujuan_mati.z) if absf(_tujuan_mati.z) > 0.5 else 1.0))
	if _jenis_mati == "bebas" and o.team != t and o.role in [1, 4] and flat_dist(_tujuan_mati, gol) < 14.0:
		var ke := gol - _tujuan_mati
		ke.y = 0
		ke = ke.normalized()
		return _tujuan_mati + ke * 3.6 + Vector3(-ke.z, 0, ke.x) * (0.36 if o.role == 1 else -0.36)
	var tuju: Vector3 = otak.tempat(o)
	if o.team != t:
		var off := tuju - _tujuan_mati
		off.y = 0
		if _jenis_mati == "bebas" and flat_dist(_tujuan_mati, gol) < 14.0 and off.x * s < 3.0:
			# bertahan di antara bola dan gawang, tidak di belakang penendang
			tuju = Vector3(_tujuan_mati.x + s * 3.4, 0, clampf(_tujuan_mati.z + (4.2 if o.role == 2 else -4.2), -9.0, 9.0))
			off = tuju - _tujuan_mati
		if off.length() < 4.2:
			tuju = _tujuan_mati + (off.normalized() if off.length() > 0.2 else -_arah_mati()) * 4.6
			tuju.x = clampf(tuju.x, -19.0, 19.0)
			tuju.z = clampf(tuju.z, -9.3, 9.3)
	return tuju

## Sudut dan tendangan bebas dekat gawang memakai susunan dari papan taktik.
func _susunan_mati() -> bool:
	return setpiece_taker != null and (_jenis_mati == "sudut" or _jenis_mati == "bebas" and flat_dist(_tujuan_mati, Vector3(HX * attack_sign(setpiece_taker.team), 0, 0)) < 14.0)

## Kawan yang dituju susunan bola mati, atau null.
func tujuan_susunan():
	if not _susunan_mati():
		return null
	var t: int = setpiece_taker.team
	var r: int = Taktik.UTAMA[_jenis_mati][taktik(t, _jenis_mati)]
	return role_of(t, r) if r > 0 and role_of(t, r) != setpiece_taker else null

func no_punggung(p) -> int:
	var d: Array = teams[p.team].get("pemain", [])
	return int(d[p.role].get("nomor", 0)) if p.role < d.size() else 0

## Penendang bebas dan penalti: nomor pilihan pelatih, atau yang tembakannya terbaik.
func _penendang(t: int):
	if satu != null and t == 0 and cfg["satu"].get("penendang", false) and not satu.aku.keluar:
		return satu.aku
	var no: int = taktik(t, "penendang")
	var baik = null
	for p in team_players[t]:
		if p.role == 0:
			continue
		if no > 0 and no_punggung(p) == no:
			return p
		if baik == null or beda(p, "tembak") > beda(baik, "tembak") + 0.02:
			baik = p
	return baik

func sedang_penalti() -> bool:
	return state.begins_with("adu") or mode == "penalti" or penalti_t > 0.0 or \
		((state == "ambil" or state == "setpiece") and _jenis_mati in ["penalti", "sepuluh"])

## Lawan menendang dari titik penalti atau 10 meter: pemain memegang kipernya.
func kiperku_dijajal() -> bool:
	if auto or satu != null or pinggir != null or mode == "penalti" or not sedang_penalti():
		return false
	if setpiece_taker != null:
		return setpiece_taker.team != timku
	return ball.last_team >= 0 and ball.last_team != timku

## -1 kiri layar, 0 diam di tengah, 1 kanan layar.
func pilihan_kiper() -> float:
	var z := arah_stik().z
	return 0.0 if absf(z) <= 0.25 else signf(z * cam.global_transform.basis.x.z)

func geledek_siap(t: int) -> bool:
	return semangat[t] >= 1.0 and not geledek_pakai[t] and mode == "laga"

func go_to(p, target: Vector3, urgency := 1.0, sprint := false) -> void:
	p.tuju = target
	var to: Vector3 = target - p.global_position
	to.y = 0
	var d := to.length()
	# sudah di posisi: diam sampai selisihnya cukup jauh, supaya tidak gemetar maju mundur
	if d < (0.9 if p.tunggu else 0.35):
		p.tunggu = true
		p.move_dir = Vector3.ZERO
		p.sprinting = false
		p.face_toward(ball.global_position)
		return
	p.tunggu = false
	p.sprinting = sprint and d > 2.5
	var cepat := urgency if d < 4.0 else minf(1.0, urgency + (d - 4.0) * 0.12)
	p.move_dir = p.move_dir.lerp(to / d * clampf(d / 1.8, 0.25, 1.0) * cepat, 0.2)
	# jarak dekat: bergeser sambil terus melihat bola. Tujuan jauh di belakang badan: balik badan lalu lari
	var ke_bola: Vector3 = ball.global_position - p.global_position
	ke_bola.y = 0
	var mundur := to.dot(ke_bola) < -0.35 * d * ke_bola.length()
	p.mengintai = d < (1.8 if mundur else 3.4) + (1.2 if p.mengintai else 0.0)
	# masih melaju menjauhi bola: selesaikan larinya dulu, baru berbalik menghadap bola
	if mundur and p.flat_speed() > 2.6 and p.velocity.dot(ke_bola) < 0.0:
		p.mengintai = false
	if not p.sprinting and p.mengintai:
		p.face_toward(ball.global_position)

## Teks untuk papan skor saat latihan.
func drill_text() -> String:
	match mode:
		"tembak":
			return "Tembakan %d/10   Skor %d" % [mini(shots, 10), drill_score]
		"penalti":
			return "Penalti %d/5   Gol %d" % [mini(shots, 5), drill_score]
		"oper":
			return "%d detik   Operan %d" % [int(ceil(maxf(0.0, clock))), drill_score]
	return latihan.teks() if latihan != null else ""

# ------------------------------------------------------------------ alur laga
## Tempat berdiri saat kick off. Tim yang tidak menendang mundur di wilayahnya, minimal 5 meter dari bola.
func tempat_kickoff(p) -> Vector3:
	var kp: Vector2 = tempat_mulai(p.team, p.role)
	if _kick_tim != p.team:
		kp.x = minf(kp.x, -6.0)
		if p.role == 4:
			kp.y = 2.4
	return Vector3(kp.x * attack_sign(p.team), 0, kp.y)

func start_kickoff(team: int) -> void:
	_kick_tim = team
	_lepas_kiper = [false, false]
	state = "kickoff"
	state_t = 0.0
	celebrate_p = null
	charge = -1.0
	_tenaga_habis()
	pass_target = null
	_antre.clear()
	if kartu != null:
		kartu.kick_off()
		wasit.mulai()
	for p in players:
		p.lapis_lengan = ""
		p.taruh(tempat_kickoff(p), Vector3(attack_sign(p.team), 0, 0))
	ball.place(Vector3.ZERO)
	var taker = role_atau(team, 4)
	taker.taruh(Vector3(-attack_sign(team) * 0.5, 0, 0), Vector3(attack_sign(team), 0, 0))
	_give(taker)
	setpiece_taker = taker

func _end_half() -> void:
	_jam_habis = false
	_antre.clear()
	Suara.main("peluit_panjang", 0.7)
	if half == 1 and not cfg.has("babak"):
		state = "half"
		state_t = 0.0
		hud.show_msg("Babak 2", Color.WHITE, 2.6)
		return
	if bool(cfg.get("gugur", false)) and score[0] == score[1]:
		hud.show_msg("Adu penalti", Color("ffe14a"), 2.4)
		state = "adu_jeda"
		state_t = 0.0
		_komentari("adu")
		return
	_finish()

func _goal(team: int) -> void:
	score[team] += 1
	last_scorer = team
	_getar(null, 0.6, 0.9, 0.7)
	state = "goal"
	state_t = 0.0
	charge = -1.0
	_tenaga_habis()
	var sentuh = ball.last_touch
	var bunuh: bool = sentuh != null and sentuh.team != team and not sentuh.keluar
	var scorer = sentuh
	if scorer == null or scorer.keluar:
		scorer = role_atau(team, 4)
	if scorer == null:
		scorer = team_players[team][0]
	# gol bunuh diri dicatat atas nama penyentuh terakhirnya, bukan pivot tim penerima;
	# yang merayakan tetap tim penerima, diwakili pivotnya
	var rayak = role_atau(team, 4) if bunuh else scorer
	if rayak == null:
		rayak = team_players[team][0]
	if team == 0:
		stats["gol"] += 1
		if _shot_far and _last_kind in ["tembak", "geledek"] and _last_kicker != null and _last_kicker.team == 0:
			stats["gol_jauh"] += 1
		if _last_kind == "geledek" and _last_kicker != null and _last_kicker.team == 0:
			stats["geledek"] += 1
	var cara := "gol bunuh diri" if bunuh else _cara_gol(team)
	if team == 0 and cara == "tendangan salto":
		stats["salto"] += 1
	log_goals.append("gol tim%d: %s, cara %s, kiper %s" % [team, _last_kick, cara, str(shot_eval.get(ball.shot_id, "tidak sempat"))])
	celebrate_p = rayak
	var pemberi := _nilai_gol(team, scorer, bunuh)
	if kartu != null:
		kartu.kebobolan(1 - team)
	if ulangan != null:
		ulangan.tandai_gol(rayak, _t - _tembak_t, ball.linear_velocity)
	_antre.clear()
	semangat[team] = minf(1.0, semangat[team] + 0.14)
	semangat[1 - team] = minf(1.0, semangat[1 - team] + 0.12)
	_efek_gol(team, ball.global_position, ball.linear_velocity)
	var jenis := ["salto_gol", "lutut", "lutut", "samba", "bola", "ejek", "bangga", "lambai"]
	if rayak.global_position.z < 1.0:
		jenis.append_array(["pukul", "pukul"])
	_gaya_rayakan = jenis[rng.randi_range(0, jenis.size() - 1)]
	if Selebrasi.DAFTAR.has(rayak.selebrasi):
		_gaya_rayakan = rayak.selebrasi
	_rayakan_t = -1.0
	for p in players:
		p.move_dir = Vector3.ZERO
		p.sprinting = false
		p.siap = false
		if p.team != team:
			var lama := rng.randf_range(1.3, 3.0)
			var laju := rng.randf_range(0.85, 1.15)
			if p.stun > 0.2:
				p.aksi_nanti = ["kecewa", lama, laju]      # masih rebah: bangun dulu, baru menunduk
			else:
				p.aksi("kecewa", lama, laju)
	if not auto:
		_lambat_sesaat(0.35, 0.45)
	daftar_gol.append([team, scorer.nama, menit()])
	_komentari("gol", team, cara)
	Mabar.kabar("gol", [team, ball.global_position, ball.linear_velocity, scorer.nama, scorer.number, _last_kind == "geledek", cara, semua.find(scorer), _t - _tembak_t, pemberi])
	hud.gol(teams[team], scorer.nama if scorer.nama != "" else hud.ROLE_NAMES[scorer.role], scorer.number, _last_kind == "geledek", cara, pemberi)

## Komentar di HP ini dan di HP teman. Tiap HP memilih kalimatnya sendiri, dari pihaknya sendiri.
func _komentari(jenis: String, tim := -1, cara := "") -> void:
	_ucap(jenis, tim, cara)
	Mabar.kabar("komentar", [jenis, tim, cara])

## Kejadian yang diikuti meja komentar di HP ini dan di HP teman. tim: yang melakukannya.
func _amati(jenis: String, tim: int, p = null, x := "") -> void:
	if pengamat == null:
		return
	pengamat.terima(jenis, tim, p, x)
	Mabar.kabar("amati", [jenis, tim, semua.find(p), x])

## Suara penonton, dibunyikan sendiri oleh tiap HP. Penonton memihak tim pemegang HP ini.
func _seru(n: String, keras := 1.0) -> void:
	if auto:
		return
	var s := Mabar.siaran
	Mabar.siaran = false
	Suara.main(n, keras * (0.6 if komentar != null and Settings.komentar else 1.0), rng.randf_range(0.97, 1.03))
	Mabar.siaran = s

func _ucap(jenis: String, tim: int, cara: String) -> void:
	match jenis:
		"tiang", "tipis":
			_seru("ooh")
		"tinggi", "melebar":
			_seru("ooh", 0.5)
		"tepis", "blok":
			_seru("ooh", 0.8)
			_seru("tepuk", 0.6)
		"adu_gagal":
			_seru("ooh" if tim == timku or berdua else "tepuk", 0.9)
		"kecele":
			_seru("ooh", 0.45)
		"penalti", "langgar":
			_seru("cemooh" if tim == timku else "ooh", 0.6)
		"babak2":
			_seru("tepuk", 0.7)
		"akhir":
			if mode == "laga" and not auto:
				var siapa := juara() if pen[0] == pen[1] else (0 if pen[0] > pen[1] else 1)
				Suara.musik("menu" if siapa < 0 else ("menang" if siapa == timku or berdua else "kalah"))
	if komentar == null:
		return
	pengamat.ikut(jenis, tim, cara)
	match jenis:
		"gol":
			komentar.gol(tim == timku or pengamat.netral, cara)
		"penalti":
			komentar.kata("penalti", 0.4, 0 if tim == timku else 2)
		"akhir":
			var j := juara() if pen[0] == pen[1] else (0 if pen[0] > pen[1] else 1)
			komentar.kata("seri" if j < 0 else ("menang" if j == timku else "kalah"), 0.9)
		_:
			komentar.kata(jenis, 0.4 if jenis in ["langgar", "adu"] else 0.0)

func _cek_tiang(_b: Node) -> void:
	var b: Vector3 = ball.global_position
	if state != "play" or _t - _tembak_t > 2.5 or absf(b.x) > HX + 0.1 or absf(b.x) < HX - 0.35:
		return
	if absf(absf(b.z) - GOAL_HW) < 0.3 and b.y < GOAL_H + 0.25 or absf(b.y - GOAL_H) < 0.3 and absf(b.z) < GOAL_HW + 0.2:
		_komentari("tiang")
		_getar(null, 0.7, 0.3, 0.18)

## Mengembalikan nama pemberi assist, kosong bila tidak ada.
func _nilai_gol(team: int, scorer, bunuh := false) -> String:
	# gol bunuh diri bukan kredit gol untuk siapa pun; pencetaknya kena bobol bersama timnya di bawah
	if not bunuh:
		rapor.catat(scorer, "gol")
	var o: Dictionary = _oper_akhir
	var pemberi := ""
	if not bunuh and not o.is_empty() and o["ke"] == scorer and o["p"] != scorer and _last_kicker == scorer and _tembak_t - o["t"] < 4.0:
		rapor.catat(o["p"], "umpan_gol")
		pemberi = o["p"].nama
	for p in team_players[1 - team]:
		rapor.catat(p, "bobol_kiper" if p.role == 0 else "bobol")
	return pemberi

func _efek_gol(team: int, pos: Vector3, laju: Vector3) -> void:
	guncang = 1.0
	_riuh = 1.0
	var s := Mabar.siaran
	Mabar.siaran = false
	Suara.main("jaring", 1.0, 1.0, pos)
	Suara.main("peluit", 0.5)
	Mabar.siaran = s
	if auto:
		Suara.main("sorak", 0.5)
	elif team == timku or berdua:
		_seru("sorak", 1.4)
	else:
		_seru("sorak", 0.45)
		_seru("ooh", 0.9)
	Efek.kick_flash(self, pos)
	Lapangan.kena_jaring(pos, laju)
	var corak: int = Toko.pakai("gol") if team == timku and not auto else 0
	Efek.confetti(self, Vector3(HX * attack_sign(team) * 0.8, 0, 0), corak)
	Lapangan.kedip(self)
	for i in 5:
		get_tree().create_timer(0.7 + i * 0.55, false).timeout.connect(func() -> void:
			var x: float = (_pos(celebrate_p).x if celebrate_p != null else HX * attack_sign(team) * 0.7) + [-4.0, 3.5, 0.0, -2.5, 5.0][i]
			Efek.kembang_api(self, Vector3(x, 4.6 + 0.7 * (i % 3), -15.0), [Color("ffd23f"), Color("ff5a5f"), Color("5ad1ff"), Color("8bff7a"), Color("ff9df0")][i])
			if i % 2 == 0:
				Efek.confetti(self, Vector3(x, 0, -4.0), corak))

## Bagaimana gol ini tercipta, untuk spanduk dan pengukuran.
func _cara_gol(team: int) -> String:
	if _last_kicker == null or _last_kicker.team != team or not (_last_kind in ["tembak", "geledek"]):
		if _last_kicker != null and _last_kicker.team == team:
			return "umpan masuk"
		return "bola liar"
	if _last_kind == "geledek":
		return "tendangan geledek"
	if _salto_t == _tembak_t:
		return "tendangan salto"
	if _t - _mati_t < 1.6 and _tembak_t <= _mati_t + 0.05:
		return {"penalti": "penalti", "sepuluh": "titik 10 meter", "bebas": "tendangan bebas"}.get(_mati_jenis, "bola mati")
	if muntah_tim == team and muntah_t > 0.0:
		return "bola muntah"
	if not _gocek_hasil.is_empty() and _gocek_hasil[0] == _last_kicker and _tembak_t - _gocek_hasil[1] < 2.5:
		return "gocekan"
	if _jarak_tembak > 10.0:
		return "tembakan jauh"
	var o: Dictionary = _oper_akhir
	if not o.is_empty() and o["ke"] == _last_kicker and _tembak_t - o["t"] < 3.2:
		if _t - _mati_t < 4.0 and _mati_jenis in ["sudut", "samping", "bebas"]:
			return {"sudut": "tendangan sudut", "samping": "tendangan ke dalam", "bebas": "umpan bebas"}[_mati_jenis]
		if o["satu_dua"]:
			return "satu-dua"
		if o["jenis"] == "terobos":
			return "umpan terobosan"
		if o["jenis"] == "lambung":
			return "umpan lambung"
		if absf(o["pos"].x) > 11.0 and absf(o["pos"].z) > 3.0:
			return "umpan silang"
		if _tembak_t - _menang_t < 5.5 and _menang_x * attack_sign(team) < 3.0:
			return "serangan balik"
		return "umpan matang"
	if _tembak_t - _menang_t < 5.5 and _menang_x * attack_sign(team) < 3.0:
		return "serangan balik"
	return "aksi sendiri"

## Pencetak gol lari ke warga dengan tangan terentang lalu merayakan; teman menyusul.
var _gaya_rayakan := "joget"
func _rayakan() -> void:
	var c = celebrate_p
	if c == null:
		return
	var tuju := Vector3(c.global_position.x * 0.6 + attack_sign(c.team) * 5.0, 0, -7.6)
	var kip = gk_of(1 - c.team)
	if _gaya_rayakan == "pukul":
		tuju.z = -(HZ + 1.45)
	elif _gaya_rayakan == "ejek" and kip != null:
		tuju = kip.global_position + Vector3(-attack_sign(c.team) * 2.2, 0, 0.8)
	for p in team_players[c.team]:
		if p.role == 0:
			if p.action_t <= 0.0:
				p.aksi("sorak", 2.6)
			continue
		var t: Vector3 = tuju if p == c else c.global_position + Vector3([0.0, -2.1, -1.15, 1.15, 2.1][p.role], 0, 0.35 if p.role in [1, 4] else -0.35)
		var d: Vector3 = t - p.global_position
		d.y = 0
		var sampai: bool = d.length() < (0.7 if p == c else 0.9) or state_t > ((3.4 if _gaya_rayakan == "pukul" else 1.7) if p == c else 2.3) or (p == c and _rayakan_t >= 0.0)
		if not sampai:
			p.move_dir = d.normalized()
			p.sprinting = p != c or _gaya_rayakan == "pukul"
			p.lapis_lengan = "pesawat" if p == c else ""
		else:
			p.lapis_lengan = ""
			p.move_dir = Vector3.ZERO
			p.sprinting = false
			var hadap: Vector3 = p.global_position + Vector3(0, 0, 5)
			if p == c and _gaya_rayakan == "pukul" and p.global_position.z < -HZ:
				hadap.z -= 10.0
			elif p == c and _gaya_rayakan == "ejek" and kip != null:
				hadap = kip.global_position
			p.face_toward(hadap if p == c else c.global_position)
			if p == c:
				_langkah_rayakan(p, hadap)
			elif p.action_t <= 0.0:
				p.aksi("sorak", 3.0)
	_murung(1 - c.team)

## Tim yang kebobolan: sesudah menunduk mereka berjalan pelan ke setengah lapangannya sendiri, dan seorang di antaranya menyemangati kawan.
func _murung(t: int) -> void:
	for p in team_players[t]:
		if p.action_t > 0.0 or p.stun > 0.0 or p.slide_t > 0.0 or not p.aksi_nanti.is_empty():
			p.move_dir = Vector3.ZERO
			continue
		if p.role == 0:
			p.move_dir = Vector3.ZERO
			p.aksi("tepuk_sarung" if rng.randf() < 0.5 else "atur_kawan")
			continue
		var tuju: Vector2 = tempat_mulai(t, p.role)
		var d: Vector3 = Vector3(tuju.x * attack_sign(t), 0, tuju.y) - p.global_position
		d.y = 0
		if p.role == 1 and state_t > 2.6 and state_t < 2.7:
			p.aksi("atur_kawan")
		elif d.length() > 0.6:
			p.sprinting = false
			p.move_dir = p.move_dir.lerp(d.normalized() * [0.0, 0.30, 0.25, 0.33, 0.27][p.role], 0.12)
		else:
			p.move_dir = Vector3.ZERO
			p.face_toward(ball.global_position)

var _rayakan_t := -1.0       # kapan gerakan utama dimulai; negatif: belum
var _rayakan_akhir := 0.0
func _langkah_rayakan(p, hadap: Vector3) -> void:
	if _rayakan_t < 0.0:
		# menghadap dulu, baru bergerak
		if p.facing.dot((hadap - p.global_position).normalized()) < 0.85 and state_t < (3.8 if _gaya_rayakan == "pukul" else 2.9):
			return
		_rayakan_t = state_t
		var gaya := _gaya_rayakan
		if gaya == "pukul" and p.global_position.z > -(HZ + 1.0):
			gaya = "salto_gol"
		match gaya:
			"lutut":
				p.luncur_lutut()
			"bola":
				ball.freeze = false
				ball.place(p.global_position + p.facing * 0.42)
				ball.holder = p
				p.mulai_juggling()
			_:
				p.aksi(gaya)
		_rayakan_akhir = {"lutut": 1.5, "bola": 2.4, "salto_gol": 1.1, "ejek": 2.0, "pukul": 1.0, "samba": 2.0, "bangga": 1.4, "lambai": 1.9}.get(gaya, 1.5)
		if gaya == "pukul":
			for t in [0.32, 0.62]:
				get_tree().create_timer(t, false).timeout.connect(func() -> void: _efek("papan", p.global_position + p.facing * 0.7 + Vector3(0, 0.95, 0)))
	elif _rayakan_akhir > 0.0 and state_t - _rayakan_t > _rayakan_akhir:
		_rayakan_akhir = 0.0
		_lambat(0.35, 0.6)       # gerakan penutup melambat
	elif p.action_t <= 0.0 and p.lintas == "":
		p.aksi("samba")

## Bola mati: pengambil lari ke bola, lawan menjauh. Tidak ada yang dipindah seketika.
func _setpiece(team: int, kind: String, pos: Vector3) -> void:
	state = "ambil"
	state_t = 0.0
	charge = -1.0
	_tenaga_habis()
	pass_target = null
	_antre.clear()
	_tujuan_mati = pos
	_jenis_mati = kind
	Suara.main("peluit", 0.35)
	var taker = null
	if kind == "gawang":
		taker = gk_of(team)
	else:
		var bd := 999.0
		for p in team_players[team]:
			if p.role == 0:
				continue
			var d := flat_dist(p.global_position, pos)
			if d < bd:
				bd = d
				taker = p
		if kind in ["bebas", "penalti", "sepuluh"] and flat_dist(pos, Vector3(HX * attack_sign(team), 0, 0)) < 14.0:
			taker = _penendang(team)
	setpiece_taker = taker
	_amati("mati", team, taker, kind)
	_pegang_kendali(taker)
	if wasit != null:
		wasit.tunjuk(attack_sign(team))

func _arah_mati() -> Vector3:
	var t: int = setpiece_taker.team
	match _jenis_mati:
		"sudut":
			return Vector3(-signf(_tujuan_mati.x), 0, -signf(_tujuan_mati.z)).normalized()
		"samping":
			return Vector3(attack_sign(t) * 0.35, 0, -signf(_tujuan_mati.z)).normalized()
		"bebas", "penalti", "sepuluh":
			return (Vector3(HX * attack_sign(t), 0, 0) - _tujuan_mati).normalized()
	return Vector3(attack_sign(t), 0, 0)

func _ambil_bola_mati() -> void:
	var p = setpiece_taker
	var arah := _arah_mati()
	var berdiri := _tujuan_mati - arah * 0.5
	for o in players:
		if o == p or o.role == 0:
			continue
		otak.menunggu(o, tempat_mati(o), 0.9, _jenis_mati in ["bebas", "penalti", "sepuluh"])
	# bola yang keluar digantikan bola dari pinggir setelah sesaat. Tendangan gawang juga: dulu kiper
	# diberi bola yang masih tergeletak di belakang jaring, dan begitu main lagi itu terhitung gol.
	if state_t > 0.55 and flat_dist(ball.global_position, _tujuan_mati) > 0.1:
		ball.place(_tujuan_mati)
	var d := flat_dist(p.global_position, berdiri)
	if d > 0.45 and state_t < 3.4:
		p.hadap = null
		var to: Vector3 = berdiri - p.global_position
		to.y = 0
		p.move_dir = to.normalized() * clampf(d / 1.5, 0.35, 1.0)
		p.sprinting = d > 3.0
		return
	var jeda: float = {"penalti": 2.6, "sepuluh": 2.6, "bebas": 1.7}.get(_jenis_mati, 0.8)
	if state_t < jeda:
		p.move_dir = Vector3.ZERO
		p.face_toward(berdiri + arah * 3.0)
		return
	# badan harus sudah menghadap arah tendangan; tanpa ini pemain berputar seketika
	if p.facing.dot(arah) < 0.985 and state_t < maxf(jeda, 3.4) + 1.0:
		p.move_dir = Vector3.ZERO
		p.face_toward(p.global_position + arah * 3.0)
		return
	if d > 0.6:
		p.taruh(berdiri, arah)
	p.move_dir = Vector3.ZERO
	p.sprinting = false
	state = "setpiece"
	state_t = 0.0
	ball.place(_tujuan_mati)
	if _jenis_mati == "gawang":
		_keeper_hold(p)
	else:
		p.face_dir(arah)
		_give(p)

## Mulai ayunan kaki; bola baru lepas saat kaki menyentuhnya.
func _ayunkan(p, klip: String, arah: Vector3, cb: Callable) -> void:
	arah.y = 0
	arah = arah.normalized()
	var t: float = AYUN[klip]
	if klip == "salto":
		p.mulai_salto(arah)
		arah = -arah
	elif klip == "tumit_oper":
		arah = -arah
		t += 0.1 * p.facing.angle_to(arah) / PI
	elif not klip.begins_with("lempar"):
		t += 0.1 * p.facing.angle_to(arah) / PI
	t += p.tunda_kena(klip, t)
	p.siap = true
	p.arah_tendang = arah
	p.aksi(klip, -1.0, clampf((p.TUMPU[klip][1] + p.SESUDAH_KENA) / t, 0.6, 1.4) if p.TUMPU.has(klip) else 1.0)      # laju ayunannya disesuaikan supaya kaki tepat kena bola
	p._ayun_t = t
	if p.TUMPU.has(klip):
		p.menumpu(klip, t)
	_antre.append({"p": p, "t": t, "cb": cb})

func _proses_ayunan(dt: float) -> void:
	for i in range(_antre.size() - 1, -1, -1):
		var a: Dictionary = _antre[i]
		if ball.holder != a["p"]:
			a["p"].siap = false
			_antre.remove_at(i)
			continue
		a["t"] -= dt
		if a["t"] <= 0.0:
			_antre.remove_at(i)
			a["p"].siap = false
			(a["cb"] as Callable).call()
	# ayunan yang dibatalkan peluit tidak boleh meninggalkan pemain terkunci: ia tak akan bisa menendang lagi
	for p in players:
		if p.siap and not _antre.any(func(x) -> bool: return x["p"] == p):
			p.siap = false
	# pengaman terakhir: bola mati tidak pernah boleh berhenti selamanya
	if state in ["setpiece", "kickoff"] and state_t > 9.0 and setpiece_taker != null:
		if state == "setpiece" and _jenis_mati in ["penalti", "sepuluh"] and ball.holder == setpiece_taker:
			# penalti yang ditahan terus (mis. tombol tenaga tidak dilepas) tetap
			# ditendang, bukan dibatalkan jadi permainan terbuka. Ayunan yang
			# sedang berjalan dibiarkan selesai sendiri.
			if not setpiece_taker.siap:
				push_warning("bola mati terlalu lama: %s tim %d" % [_jenis_mati, setpiece_taker.team])
				charge = -1.0
				_tenaga_habis()
				setpiece_taker.stun = 0.0
				otak.bola_mati(setpiece_taker)
		else:
			push_warning("bola mati terlalu lama: %s tim %d" % [_jenis_mati, setpiece_taker.team])
			_antre.clear()
			setpiece_taker.siap = false
			setpiece_taker.stun = 0.0
			_start_play()

func _tambah_semangat(t: int, n: float) -> void:
	if mode != "laga":
		return
	if n > 0.0 and jurus(t, "warga"):
		n *= 1.4
	var lama: float = semangat[t]
	semangat[t] = clampf(lama + n, 0.0, 1.0)
	_riuh = maxf(_riuh, clampf(n * 3.0, 0.0, 0.6))
	if lama < 1.0 and geledek_siap(t) and not auto:
		_pesan_tim(t, "GELEDEK SIAP!", Color("ffc21a"), 1.4)
		_amati("geledek_siap", t)

func _start_play() -> void:
	if state == "setpiece" or state == "kickoff":
		if state == "kickoff":
			_mulai_t = _t
		if state == "setpiece":
			_mati_t = _t
			_mati_jenis = _jenis_mati
			if _jenis_mati in ["penalti", "sepuluh"]:
				penalti_t = 1.0
		state = "play"
		state_t = 0.0
		setpiece_taker = null

var _pegang_t := 0.0
var _bola_kini := Vector3.ZERO      # letak bola tick ini dan tick sebelumnya, untuk melihat garis gawang dilewati
var _bola_lalu := Vector3.ZERO
var _kick_tim := -1               # yang menendang kick off
var _mulai_t := -9.0              # saat kick off ditendang; lawannya baru menekan sesudah JEDA_KICKOFF
const JEDA_KICKOFF := 1.8
const BATAS_KIPER := 4.5          # aturan 4 detik: kiper tidak boleh menahan bola lebih lama di wilayahnya
var _lepas_kiper := [false, false]      # kiper sudah melepas bola dan lawan belum menyentuhnya

## Bola sengaja dioper kawan ke kipernya: kiper hanya boleh memakai kaki.
func umpan_balik(gk) -> bool:
	return mode == "laga" and _last_kicker != null and _last_kicker != gk and _last_kicker.team == gk.team and ball.last_touch == _last_kicker and _last_kind == "oper"

## Kiper melanggar: tendangan bebas untuk lawan, dari garis kotak kalau kejadiannya di dalam kotak.
func langgar_kiper(gk, teks: String) -> void:
	var s := attack_sign(gk.team)
	var pos: Vector3 = gk.global_position
	if in_area(pos, gk.team):
		pos.x = -HX * s + 6.4 * s
	pos.x = clampf(pos.x, -HX + 1.0, HX - 1.0)
	pos.z = clampf(pos.z, -HZ + 0.6, HZ - 0.6)
	ball.holder = null
	ball.in_hands = false
	gk.lapis_lengan = ""
	_antre.clear()
	_lepas_kiper[gk.team] = false
	Suara.main("peluit", 0.7)
	_setpiece(1 - gk.team, "bebas", pos)
	hud.show_msg(teks, Color("ffc21a"), 1.6)

## Hitungan 4 detik untuk kiper yang dipegang orang; tiga angka terakhir terlihat di layar.
func hitung_kiper(gk, dt: float) -> void:
	# hitungan jalan juga saat bola mati bila bola di tangan, supaya tahan total tidak belasan detik
	if not (state == "play" or state in ["setpiece", "ambil"] and ball.in_hands) or gk.stun > 0.0 or gk.siap or gk.global_position.x * attack_sign(gk.team) > 0.0:
		return
	var a := int(BATAS_KIPER - gk.hold_t)
	gk.hold_t += dt
	var b := int(BATAS_KIPER - gk.hold_t)
	if gk.hold_t > BATAS_KIPER:
		langgar_kiper(gk, "LEWAT 4 DETIK")
	elif b < a and b < 3:
		_pesan_tim(gk.team, "LEPAS BOLA  %d" % (b + 1), Color("ffc21a"), 0.8)

## Kiper meletakkan bola di kaki: bisa menggiring dan menendang seperti pemain lain.
func turunkan_bola(gk) -> void:
	if state == "play" and ball.holder == gk and ball.in_hands and gk.stun <= 0.0 and not gk.siap:
		ball.in_hands = false
		gk.lapis_lengan = ""

## Setelah mengoper, kendali langsung pindah ke penerimanya.
func _serahkan(dari, ke) -> void:
	if mode != "laga" or auto or satu != null or ke == null or ke.role == 0 or dikendali(ke) or not dikendali(dari):
		return
	dari.move_dir = Vector3.ZERO
	dari.sprinting = false
	var i := 0
	if dari == human:
		human = ke
		i = _kend if not rekan.is_empty() else 0
	else:
		for r: Rekan in rekan:
			if r != _duduk and r.orang == dari:
				r.orang = ke
				r.ganti_t = 0.0
				r.titip = null
				return
		orang2 = ke
		i = 1 - _kend if not rekan.is_empty() else 1
	_ganti_t[i] = 0.0
	titip[i] = null

## Penerima operan berlari menjemput bola sendiri, kecuali stiknya sengaja diarahkan ke tempat lain.
func _jemput_umpan(dir: Vector3) -> bool:
	if state != "play" or ball.holder != null or pass_target != human or mode != "laga" or human.stun > 0.0:
		return false
	var titik := _intercept(human)
	var ke: Vector3 = titik - human.global_position
	ke.y = 0
	if dir.length() > 0.2 and _t - _oper_t > 0.45 and ke.length() > 0.6 and dir.normalized().dot(ke.normalized()) < 0.2:
		return false
	go_to(human, titik, 1.0, true)
	return true
func _give(p) -> void:
	if p.role == 0 and state == "play":
		p.hold_t = 0.0
		if _lepas_kiper[p.team] and umpan_balik(p) and p.global_position.x * attack_sign(p.team) < 0.0:
			langgar_kiper(p, "BACKPASS KE KIPER")
			return
	_pegang_t = _t
	if _jejak_tim != p.team:
		_jejak_tim = p.team
		_jejak.clear()
		_menang_t = _t
		_menang_x = p.global_position.x
	if _last_kicker != null and _last_kind == "oper" and state == "play" and _last_kicker.team != p.team and p.role != 0:
		_amati("potong", p.team, p)
	_amati("pegang", p.team, p)
	if _last_kicker != null and _last_kind == "oper" and _last_kicker != p and _last_kicker.team == p.team:
		_amati("sampai", p.team, p)
		catat_laga("oper_sampai", p.team)
		rapor.catat(_last_kicker, "oper")
	if _last_kicker != null and _last_kind == "oper" and _last_kicker != p and _last_kicker.team == p.team and p.team == 0:
		stats["oper"] += 1
		_tambah_semangat(0, 0.014)
		if latihan != null:
			latihan.operan()
		if mode == "oper" and p == oper_target:
			drill_score += 1
			Efek.kick_flash(self, p.global_position + Vector3(0, 1.0, 0))
			_pick_oper_target(p)
	elif _last_kicker != null and _last_kind == "oper" and _last_kicker != p and _last_kicker.team == p.team:
		_tambah_semangat(p.team, 0.012)
	if state == "play" and ball.linear_velocity.length() > 3.0:
		Suara.main("tangkap" if ball.in_hands or p.role == 0 and not umpan_balik(p) else "kontrol", clampf(ball.linear_velocity.length() / 12.0, 0.3, 1.0), 1.0, ball.global_position)
	if (ball.linear_velocity.length() > 5.0 or p.role != 0 and ball.global_position.y > 0.45) and p.flat_speed() < 3.5 and state == "play":
		p.kontrol(ball.global_position)
	_last_kicker = null
	ball.holder = p
	ball.in_hands = false
	ball.last_touch = p
	ball.last_team = p.team
	pass_target = null
	if not mode in ["tembak", "penalti", "bebas"]:
		_pegang_kendali(p)
	if latihan != null:
		latihan.dapat(p)

func _keeper_hold(gk) -> void:
	# Tangan kiper hanya sah di kotak sendiri. Kiper powerplay di luar
	# kotak mengontrol bola dengan kaki seperti pemain biasa.
	if not in_area(ball.global_position, gk.team):
		_give(gk)
		return
	_jejak_tim = gk.team
	_jejak.clear()
	_menang_t = _t
	_menang_x = gk.global_position.x
	penalti_t = 0.0
	ball.holder = gk
	ball.in_hands = true
	ball.last_touch = gk
	ball.last_team = gk.team
	gk.hold_t = 0.0
	if gk.dive_t <= 0.0 and gk.stun <= 0.0:
		gk.tangkap(ball.global_position.y)
	gk.move_dir = Vector3.ZERO
	pass_target = null
	_last_kicker = null
	_pegang_kendali(gk)
	_amati("kiper", gk.team, gk)

# ------------------------------------------------------------------ latihan
func _drill_reset() -> void:
	celebrate_p = null
	charge = -1.0
	var gk = gk_of(1)
	gk.taruh(Vector3(HX - 0.7, 0, 0), Vector3(-1, 0, 0))
	_antre.clear()
	var pos: Vector3
	if mode == "bebas":
		latihan.bebas()
		state = "siap_penalti"
		setpiece_taker = human
		state_t = 0.0
		return
	if mode == "tembak":
		latihan.pasang_sasaran()
	if mode == "penalti":
		pos = Vector3(HX - SPOT, 0, 0)
	else:
		pos = Vector3(rng.randf_range(8.0, 12.0), 0, rng.randf_range(-6.0, 6.0))
	ball.place(pos)
	human.taruh(pos - Vector3(0.5, 0, 0), Vector3(1, 0, 0))
	_give(human)
	if mode == "penalti":
		state = "siap_penalti"
		setpiece_taker = human
	else:
		state = "play"
		setpiece_taker = null
	state_t = 0.0

func _oper_reset() -> void:
	for p in players:
		var kp: Vector2 = OPER_POS[p.role]
		p.taruh(Vector3(kp.x, 0, kp.y), Vector3(1, 0, 0))
	_antre.clear()
	var h = role_of(0, 4)
	ball.place(h.global_position + Vector3(0.62, 0, 0))
	h.face_dir(Vector3(1, 0, 0))
	_give(h)
	if oper_target == null or oper_target == h:
		_pick_oper_target(h)

func _pick_oper_target(holder) -> void:
	var opts := []
	for p in team_players[0]:
		if p != holder and p != oper_target:
			opts.append(p)
	if opts.size() > 0:
		oper_target = opts[rng.randi_range(0, opts.size() - 1)]

## Hasil satu tendangan di latihan atau adu penalti.
func _kick_result(gol: bool, nilai := 1) -> void:
	if mode in ["tembak", "penalti", "bebas"]:
		if gol:
			drill_score += nilai
			hud.show_msg("GOL!" if nilai == 1 else "SASARAN  +%d" % nilai, Color("ffe14a"), 1.2)
			Efek.confetti(self, Vector3(HX - 2.0, 0, 0))
			Suara.main("jaring", 0.9, 1.0, ball.global_position)
			_seru("sorak", 0.6)
			_riuh = 0.8
		else:
			hud.show_msg("Meleset", Color(1, 1, 1, 0.9), 1.0)
		state = "reset"
		state_t = 0.0
		return
	# adu penalti di laga
	_amati("adu_hasil", _kick_team, setpiece_kicker, "gol" if gol else "")
	if gol:
		pen[_kick_team] += 1
		_riuh = 1.0
		Suara.main("jaring", 0.9, 1.0, ball.global_position)
		Suara.main("sorak", 0.8 if _kick_team == 0 else 0.4)
		setpiece_kicker.aksi("tinju")
	elif setpiece_kicker != null:
		setpiece_kicker.aksi("kecewa")
		_riuh = 0.8
		_komentari("adu_gagal", _kick_team)
	hud.show_msg(("GOL!" if gol else "Gagal") + "   %d - %d" % [pen[0], pen[1]], teams[_kick_team]["jersey"] if gol else Color.WHITE, 1.6)
	state = "adu_hasil"
	state_t = 0.0

func _adu_selesai() -> bool:
	var k0: int = pen_kicks[0]
	var k1: int = pen_kicks[1]
	if k0 <= 5 and k1 <= 5:
		var left0 := 5 - k0
		var left1 := 5 - k1
		if pen[0] > pen[1] + left1 or pen[1] > pen[0] + left0:
			return true
		if k0 == 5 and k1 == 5:
			return pen[0] != pen[1]
		return false
	return k0 == k1 and pen[0] != pen[1]

func _adu_berikut() -> void:
	if _adu_selesai():
		_finish()
		return
	if kartu != null and pen_kicks[0] + pen_kicks[1] == 0:
		kartu.semua_masuk()
	var t := 0 if pen_kicks[0] <= pen_kicks[1] else 1
	_kick_team = t
	pen_kicks[t] += 1
	var s := attack_sign(t)
	var spot := Vector3(s * (HX - SPOT), 0, 0)
	_antre.clear()
	for p in players:
		if p.role == 0:
			p.taruh(Vector3(s * (HX - 7.0), 0, -8.6 + p.team * 0.6), Vector3(s, 0, 0))
			continue
		p.taruh(Vector3(rng.randf_range(-0.4, 0.4), 0, -6.6 + (p.role - 1) * 0.95 + p.team * 5.5), Vector3(s, 0, 0))
	var urut: Array = team_players[t].filter(func(p) -> bool: return p.role != 0)
	urut.reverse()
	var kicker = urut[(pen_kicks[t] - 1) % urut.size()]
	ball.place(spot)
	kicker.taruh(spot - Vector3(s * 0.5, 0, 0), Vector3(s, 0, 0))
	_give(kicker)
	setpiece_taker = kicker
	setpiece_kicker = kicker
	_amati("adu", t, kicker)
	var gk = gk_of(1 - t)
	gk.taruh(Vector3(s * (HX - 0.7), 0, 0), Vector3(-s, 0, 0))
	_pegang_kendali(kicker)
	state = "adu_siap"
	state_t = 0.0

func _finish() -> void:
	if _ended:
		return
	_ended = true
	state = "end"
	state_t = 0.0
	charge = -1.0
	_tenaga_habis()
	nilai_akhir = rapor.hasil(semua, juara() if pen[0] == pen[1] else (0 if pen[0] > pen[1] else 1)) if mode == "laga" else []
	Mabar.kabar("statistik", papan_statistik())
	Mabar.kabar("selesai", nilai_akhir)
	_ucap("akhir", -1, "")
	var res := {"timku": timku, "mode": mode, "skor": score.duplicate(), "pen": pen.duplicate() if pen_kicks[0] > 0 else null,
		"stats": stats.duplicate(), "skor_latihan": drill_score, "nilai": nilai_akhir, "rapor": nilai_tim(0) if mode == "laga" else [], "rapor2": nilai_tim(1) if mode == "laga" else [],
		"terbaik": [semua[nilai_akhir[1]].team, semua[nilai_akhir[1]].no_skuad] if mode == "laga" else [-1, -1], "catatan": catatan.duplicate(true), "gol": daftar_gol.duplicate(), "kuasa": kuasa.duplicate()}
	if satu != null:
		res["aku"] = satu.hasil()
	if pinggir != null:
		pinggir.normalkan()
		res["melatih"] = pinggir.hasil()
	var info := {}
	var cb = cfg.get("hasil_cb")
	if cb is Callable and (cb as Callable).is_valid():
		info = (cb as Callable).call(res)
	if mode == "laga":
		var menang: bool = score[0] > score[1] or (res["pen"] != null and pen[0] > pen[1])
		var j := juara() if jar != "" else (0 if menang else -1)
		if j >= 0 and (human != null or pinggir != null):
			var w = role_atau(j, 4)
			if w != null:
				celebrate_p = w
				for p in team_players[j]:
					p.aksi("joget" if p.role % 2 == 0 else "sorak", 60.0)
				for p in team_players[1 - j]:
					p.aksi("kecewa")
				Efek.confetti(self, w.global_position)
				_riuh = 1.0
				_seru("sorak" if j == timku or berdua else "tepuk", 1.2)
	_show_end_panel(info)
	Mabar.siaran = false

# ------------------------------------------------------------------ input kamu
func _on_press(n: String) -> void:
	if pinggir != null:
		if not get_tree().paused:
			pinggir.tekan(n)
		return
	if cfg.has("masuk") and state == "kickoff" and state_t < 0.8:
		return      # ketukan lewati adegan masuk bukan perintah umpan
	if jar == "tamu":
		if n in ["p_umpan", "p_terobos", "p_lambung"] and ball.holder == human:
			isi = [0.0, -1.0]      # hanya untuk bilah tenaga di layar ini
			isi_jenis[0] = n
		Mabar.kirim_tombol(n, true)
		return
	if human == null or get_tree().paused or satu != null and satu.usai:
		return
	if n in ["oper", "p_oper", "p_umpan", "p_terobos", "p_lambung"] and state == "setpiece" and is_locked(human) and _jenis_mati in ["penalti", "sepuluh"]:
		return
	if not (state in ["play", "setpiece", "kickoff", "adu_siap", "siap_penalti"]):
		return
	var has: bool = ball.holder == human and not ball.in_hands
	if ball.holder == human and ball.in_hands and _tombol_kiper(n):
		return
	if n.begins_with("p_"):
		_pad_tekan(n, has)
		return
	match n:
		"power":
			var sebelum: bool = kiper.power[timku]
			var nyala: bool = kiper.alih_power(timku)
			if nyala or sebelum:
				_pesan_tim(timku, "POWERPLAY! KIPER MAJU" if nyala else "KIPER PULANG", Color("ffc21a") if nyala else Color.WHITE, 1.4)
		"tendang":
			if has:
				charge = 0.0
			elif _umpan_untukku():
				charge = 0.0
			elif satu != null and satu.bisa_minta():
				satu.minta(false)
			elif not is_locked(human) and not salto_langsung(human, 0.62):
				try_tackle(human, false)
		"oper":
			if state == "adu_siap" or state == "siap_penalti":
				return
			if has:
				do_pass(human, aim_dir(human), "biasa")
			elif _umpan_untukku():
				_siap[_kend] = {"n": "p_oper", "isi": 0.0, "t": _t}
			elif satu != null:
				if not satu.minta(false):
					tahan[0]["bantu"] = true      # lawan yang membawa bola: panggil kawan ikut menekan
			elif mode in ["laga", "oper", "rondo", "tutorial", "santai"]:
				switch_player()
		"gocek":
			if has and state == "play":
				_gocek_tombol(human, "ketuk")
		"gocek_tahan":
			if has and state == "play":
				human.mau_juggling = true
		"gocek_atas", "gocek_bawah", "gocek_kiri", "gocek_kanan":
			if has and state == "play":
				_gocek_tombol(human, n.trim_prefix("gocek_"))
		"jurus":
			if has and state == "play":
				jurus_sodok(human, arah_stik())
		"jurus_tahan":
			if has and state == "play":
				jurus_congkel(human, arah_stik())
		"terobos":
			if not has and satu != null and satu.minta(true):
				return
			if not has and not is_locked(human) and state == "play" and mode in ["laga", "santai"] and not _umpan_untukku():
				slide(human)

## Bola di tangan kiper yang kamu pegang: OPER melempar, TEROBOS melempar jauh, TENDANG menurunkan bola ke kaki.
func _tombol_kiper(n: String) -> bool:
	match n:
		"tendang", "p_tembak":
			if state == "setpiece":
				do_pass(human, aim_dir(human), "lambung")
			else:
				turunkan_bola(human)
		"oper", "p_oper":
			do_pass(human, aim_dir(human), "biasa")
		"terobos", "p_umpan", "p_terobos", "p_lambung":
			do_pass(human, aim_dir(human), "lambung")
		_:
			return false
	return true

func _on_release(n: String, lama: float) -> void:
	if cfg.has("masuk") and state == "kickoff" and state_t < 0.8:
		return
	if jar == "tamu":
		if n == "p_arah":      # arah layar tablet ini dijadikan arah lapangan
			var d := ke_dunia(Vector2.from_angle(lama * TAU))
			lama = fposmod(atan2(d.z, d.x), TAU) / TAU
		if n in ["p_umpan", "p_terobos", "p_lambung"]:
			isi[0] = -1.0
		Mabar.kirim_tombol(n, false, lama)
		return
	if human == null or get_tree().paused:
		return
	if n.begins_with("p_"):
		_pad_lepas(n, lama)
		return
	match n:
		"oper":
			if satu != null:
				tahan[0].erase("bantu")
		"tendang":
			if charge >= 0.0 and ball.holder == human:
				shoot(human, charge)
			elif charge >= 0.0 and _umpan_untukku():
				_siap[_kend] = {"n": "p_tembak", "isi": maxf(charge, 0.35), "t": _t}
			charge = -1.0
		"gocek_tahan":
			for p in team_players[timku]:
				p.mau_juggling = false
		"terobos":
			if ball.holder == human and not ball.in_hands and state != "adu_siap" and state != "siap_penalti":
				do_pass(human, aim_dir(human), "lambung" if lama > 0.35 else "terobos")
			elif _umpan_untukku():
				_siap[_kend] = {"n": "p_lambung" if lama > 0.35 else "p_terobos", "isi": 0.0, "t": _t}

# Perintah stik sungguhan (stik.gd), susunan seperti PES. Tiap orang (0: aku, 1: teman) punya keadaannya sendiri.
var tahan := [{}, {}]          # yang sedang ditahan saat bertahan: tekan, bantu, kiper, kuda
var isi := [-1.0, -1.0]        # tenaga umpan jauh atau terobosan yang sedang ditahan
var isi_jenis := ["", ""]
var _paduan := ["", ""]        # kombinasi untuk tombol berikutnya: cungkil, terarah, satu_dua
var _siap := [{}, {}]          # ditekan sebelum bolanya sampai: dijalankan begitu diterima

## Bola sedang menuju tim kita, jadi tombolnya berarti "langsung lakukan begitu sampai".
func _menunggu_bola() -> bool:
	if state != "play" or ball.holder != null or ball.in_hands:
		return false
	return pass_target != null and (pass_target == human if satu != null else pass_target.team == timku) or flat_dist(human.global_position, ball.global_position) < 2.2

## Operan kawan sedang menuju pemain yang dipegang: tombolnya disimpan dan dijalankan sekali sentuh.
func _umpan_untukku() -> bool:
	return state == "play" and ball.holder == null and pass_target == human and human.stun <= 0.0

func _pad_tekan(n: String, has: bool) -> void:
	var tunggu := _menunggu_bola()
	var titik: bool = state in ["adu_siap", "siap_penalti"]
	_siap[_kend] = {}
	if n in ["p_cungkil", "p_terarah", "p_satu_dua"]:
		if charge >= 0.0 and n != "p_satu_dua":
			human.cara_tembak = n.trim_prefix("p_")
		else:
			_paduan[_kend] = n.trim_prefix("p_")
		return
	if n == "p_tipu":
		if charge >= 0.0 and has and not human.siap:
			charge = -1.0
			human.cara_tembak = ""
			gocek(human, arah_stik(), "palsu_tembak")
		return
	human.cara_tembak = _paduan[_kend] if n == "p_tembak" else ""
	human.satu_dua = n == "p_oper" and _paduan[_kend] == "satu_dua"
	_paduan[_kend] = ""
	match n:
		"p_tembak":
			if has:
				charge = 0.0
			elif not is_locked(human) and salto_langsung(human, 0.62):
				pass
			elif tunggu:
				charge = 0.0
			elif satu != null and satu.minta(false):
				pass
			else:
				tahan[_kend]["bantu"] = true
		"p_oper":
			if titik:
				return
			if has:
				do_pass(human, aim_dir(human), "biasa")
			elif tunggu:
				_siap[_kend] = {"n": n, "isi": 0.0, "t": _t}
			elif satu != null and satu.minta(false):
				pass
			else:
				tahan[_kend]["tekan"] = true
		"p_umpan", "p_terobos", "p_lambung":
			if titik:
				return
			if has or tunggu:
				isi[_kend] = 0.0
				isi_jenis[_kend] = n
			elif satu != null and satu.minta(true):
				pass
			elif n == "p_umpan":
				if not is_locked(human) and state == "play" and mode == "laga" and not has_possession(timku):
					slide(human)
			else:
				tahan[_kend]["kiper"] = true
		"p_ganti":
			if not has and mode in ["laga", "oper", "rondo", "tutorial", "santai"]:
				switch_player()
		"p_kuda":
			tahan[_kend]["kuda"] = true

func _pad_lepas(n: String, lama: float) -> void:
	match n:
		"p_tembak":
			tahan[_kend].erase("bantu")
			if charge >= 0.0 and ball.holder == human:
				shoot(human, charge)
			elif charge >= 0.0 and _menunggu_bola():
				_siap[_kend] = {"n": n, "isi": maxf(charge, 0.35), "t": _t}
			charge = -1.0
		"p_oper":
			tahan[_kend].erase("tekan")
		"p_umpan", "p_terobos", "p_lambung":
			tahan[_kend].erase("kiper")
			if isi[_kend] >= 0.0 and isi_jenis[_kend] == n:
				if ball.holder == human and not ball.in_hands:
					_umpan(human, n, isi[_kend])
				elif _menunggu_bola():
					_siap[_kend] = {"n": n, "isi": isi[_kend], "t": _t}
			isi[_kend] = -1.0
		"p_kuda":
			tahan[_kend].erase("kuda")
		"p_arah":
			if mode == "laga" and satu == null and ball.holder != human:
				var v := Vector2.from_angle(lama * TAU)
				switch_player(ke_dunia(v) if jar != "tuan" or _kend == 0 else Vector3(v.x, 0, v.y))

## Umpan jauh, terobosan, dan terobosan lambung: makin lama tombolnya ditahan makin jauh. Ketukan pendek dibantu penuh.
func _umpan(p, n: String, tenaga: float) -> void:
	var dir := aim_dir(p)
	dir.y = 0
	dir = dir.normalized()
	var jenis := "terobos" if n == "p_terobos" else "lambung"
	if tenaga < 0.16 or not mode in ["laga", "santai", "tutorial"]:
		do_pass(p, dir, jenis)
		return
	var pos: Vector3 = p.global_position
	var jarak := lerpf(5.0, 24.0, tenaga)
	var mate = null
	var bs := -99.0
	for k in team_players[p.team]:
		if k == p:
			continue
		var ke: Vector3 = k.global_position - pos
		ke.y = 0
		var d := ke.length()
		var sc: float = ke.normalized().dot(dir) * 3.0 - (absf(d - jarak) * 0.12 if n == "p_umpan" else d * 0.03) - (1.6 if k.role == 0 else 0.0)
		if sc > bs:
			bs = sc
			mate = k
	if mate == null:
		return
	var titik := pos + dir * jarak
	var kp: Vector3 = mate.global_position + Vector3(mate.velocity.x, 0, mate.velocity.z) * 0.5
	if n == "p_umpan":
		if flat_dist(titik, kp) < 7.0:      # bantuan bidik: ditarik ke kawan yang dituju
			titik = titik.lerp(kp, [0.85, 0.5, 0.0][Settings.assist])
	else:
		titik = kp + (dir * 0.6 + Vector3(attack_sign(p.team), 0, 0) * 0.4).normalized() * lerpf(2.5, 9.0, tenaga)
	titik = Vector3(clampf(titik.x, -HX + 1.0, HX - 1.0), 0, clampf(titik.z, -HZ + 0.7, HZ - 0.7))
	do_pass(p, titik - pos, jenis, mate, titik)

## Yang ditahan stik saat timnya bertahan. true: gerak pemain sudah diatur di sini.
func _pad_bertahan(dir: Vector3) -> bool:
	var th: Dictionary = tahan[_kend]
	if th.is_empty() or state != "play" or has_possession(timku) or human.stun > 0.0 or human.slide_t > 0.0:
		return false
	var b: Vector3 = ball.global_position
	if th.has("tekan"):
		var c = ball.holder
		var tuju: Vector3 = _intercept(human) if c == null else b + (otak.gawang(timku) - b).normalized() * 0.55 + Vector3(c.velocity.x, 0, c.velocity.z) * 0.15
		var ke: Vector3 = tuju - human.global_position
		ke.y = 0
		human.move_dir = (ke.limit_length(1.0) + dir * 0.45).limit_length(1.0)
		if ke.length() < 2.4:
			human.face_toward(b)
		if c != null and nilai_rebut(human) in ["bersih", "colek"] and not dari_belakang(human, c):
			try_tackle(human, false)
		return true
	if th.has("kuda"):
		human.sprinting = false
		human.move_dir = dir * 0.66
		human.face_toward(b)
		return true
	return false

func _pad_jalan(dt: float) -> void:
	if not rekan.is_empty():
		bantu_tekan[timku] = _ada_tahan(timku, "bantu")
		kiper.maju[timku] = _ada_tahan(timku, "kiper")
	else:
		bantu_tekan[timku] = tahan[_kend].has("bantu") or (tim2 == timku and tahan[1 - _kend].has("bantu"))
		kiper.maju[timku] = tahan[_kend].has("kiper") or (tim2 == timku and tahan[1 - _kend].has("kiper"))
	if isi[_kend] >= 0.0:
		isi[_kend] = minf(1.0, isi[_kend] + dt * 1.25)
		if ball.holder != null and ball.holder.team != timku:
			isi[_kend] = -1.0
	var s: Dictionary = _siap[_kend]
	if s.is_empty():
		return
	if _t - s["t"] > 1.1:
		_siap[_kend] = {}
	elif ball.holder == human and not human.siap and not ball.in_hands:
		_siap[_kend] = {}
		match s["n"]:
			"p_tembak":
				shoot(human, s["isi"])
			"p_oper":
				do_pass(human, aim_dir(human), "biasa")
			_:
				_umpan(human, s["n"], s["isi"])

## Stik mengikuti layar: dorong ke kanan berarti ke kanan layar, dari sudut kamera mana pun.
func arah_stik() -> Vector3:
	if _kend == 1:
		if berdua:
			return _arah2()
		return Mabar.stik_tamu      # sudah diubah ke arah dunia di tablet teman
	var j: Vector2 = hud.joy if hud != null else Vector2.ZERO
	if j.length() < 0.05:
		var kb := _keyboard_dir()
		j = Vector2(kb.x, kb.z)
	return ke_dunia(j)

## Kebalikan ke_dunia: stik ke mana supaya pemain menuju arah v.
func _ke_layar(v: Vector3) -> Vector2:
	var maju := -cam.global_transform.basis.z
	maju.y = 0
	maju = maju.normalized()
	return Vector2(v.dot(Vector3(-maju.z, 0, maju.x)), -v.dot(maju))

func ke_dunia(j: Vector2) -> Vector3:
	var maju := -cam.global_transform.basis.z
	maju.y = 0
	maju = maju.normalized()
	return Vector3(-maju.z, 0, maju.x) * j.x - maju * j.y

func aim_dir(p) -> Vector3:
	if p == human:
		var a := arah_stik()
		if a.length() > 0.2:
			return a.normalized()
	return p.facing

func _keyboard_dir() -> Vector3:
	var x := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var z := float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	var v := Vector3(x, 0, z)
	return v.normalized() if v.length() > 0.1 else Vector3.ZERO

## ke: arah dunia yang ditunjuk stik kanan; kosong berarti yang paling berguna mengejar bola.
func switch_player(ke := Vector3.ZERO) -> void:
	if pinggir != null:
		return
	if satu != null:
		satu.minta(false)
		return
	var best = null
	var bd := 999.0
	var s := attack_sign(timku)
	for p in team_players[timku]:
		if dikendali(p) or p.role == 0:
			continue
		var d := flat_dist(p.global_position, ball.global_position)
		if ke != Vector3.ZERO and human != null:
			var ke_p: Vector3 = p.global_position - human.global_position
			ke_p.y = 0
			if ke_p.normalized().dot(ke) < 0.35:
				continue
			d = ke_p.length() * (2.0 - ke_p.normalized().dot(ke))
		elif (p.global_position.x - ball.global_position.x) * s > 1.0:
			d += 2.0      # sudah terlewati bola
		if d < bd:
			bd = d
			best = p
	_ganti_t[_kend] = 0.0
	if best != null:
		if human != null:
			human.move_dir = Vector3.ZERO
			human.sprinting = false
		human = best
		if latihan != null:
			latihan.diganti()

## Bertahan: kalau pemain yang dipegang sudah jauh dari kejadian, kendali pindah sendiri ke yang terdekat.
var titip := [null, null]         # baru dipindah otomatis dan stiknya belum disentuh: badannya tetap menekan bola
var _ganti_t := [0.0, 0.0]        # sejak pergantian terakhir: aku, teman
func _ganti_sendiri(dt: float, dir: Vector3) -> void:
	_ganti_t[_kend] += dt
	var cara: int = Settings.ganti_otomatis if _kend == 0 or berdua else 1
	if cara == 0 or satu != null or mode != "laga" or state != "play" or human.stun > 0.0 or human.slide_t > 0.0 or has_possession(timku):
		return
	if _ganti_t[_kend] < (1.3 if cara == 1 else 0.7) or otak.mengejar(human):
		return
	var dia = otak.penekan_bola(timku)
	if dia == null or dikendali(dia):
		return
	var b: Vector3 = ball.global_position
	var beda := flat_dist(human.global_position, b) - flat_dist(dia.global_position, b)
	# stik yang sedang didorong keras tidak direbut begitu saja
	if beda > (4.5 if cara == 1 else 2.8) + (1.5 if dir.length() > 0.5 else 0.0):
		switch_player()
		titip[_kend] = human

func _human_control(dt: float) -> void:
	if human == null or satu != null and satu.usai:
		return
	if satu != null and state.begins_with("adu") and human != setpiece_taker:
		human.move_dir = Vector3.ZERO
		return
	if human.role == 0 and mode == "laga" and ball.holder != human and not is_locked(human):
		# kiper sudah melepas bola: kendali kembali ke pemain lapangan
		if pass_target != null and pass_target.team == timku and pass_target.role != 0 and not dikendali(pass_target):
			human.move_dir = Vector3.ZERO
			human.sprinting = false
			human = pass_target
		else:
			switch_player()
	var dir := arah_stik()
	_ganti_sendiri(dt, dir)
	_pad_jalan(dt)
	human.sprinting = (hud.pad2.ditekan("lari") if berdua else Mabar.lari_tamu) if _kend == 1 else (hud.is_down("lari") or Input.is_physical_key_pressed(KEY_SHIFT))
	if is_locked(human) or human == celebrate_p:
		if dir.length() > 0.2 and human == setpiece_taker and state != "adu_siap" and state != "siap_penalti":
			human._turn_toward(dir.normalized(), dt, 7.0)
		human.move_dir = Vector3.ZERO
	elif kiperku_dijajal():
		# stik sedang dipakai memilih arah terbang kiper; pemain lapangan menunggu di belakang bola
		human.sprinting = false
		if state in ["ambil", "setpiece"]:
			go_to(human, tempat_mati(human), 0.9, state == "ambil")
	elif _pad_bertahan(dir):
		pass
	elif _jemput_umpan(dir):
		pass
	elif satu != null and satu.jalan_sendiri(dir, dt):
		pass
	elif titip[_kend] == human and dir.length() < 0.2 and state == "play" and not has_possession(timku) and ball.holder != null:
		otak.tempel(human)
	else:
		titip[_kend] = null
		# bola mati lawan: jaga jarak, tidak boleh berdiri di depan penendang
		if state in ["ambil", "setpiece"] and setpiece_taker != null and setpiece_taker.team != timku:
			var ke: Vector3 = _tujuan_mati - human.global_position
			ke.y = 0
			if ke.length() < 3.5 and dir.dot(ke.normalized()) > 0.0:
				dir -= ke.normalized() * dir.dot(ke.normalized())
		elif state == "kickoff":      # sebelum kick off semua di wilayah sendiri, lawan di luar lingkaran tengah
			var s := attack_sign(timku)
			var batas := -1.0 if setpiece_taker != null and setpiece_taker.team == timku else -5.0
			if human.global_position.x * s > batas and dir.x * s > 0.0:
				dir.x = 0.0
		elif human.role == 0 and ball.holder == human and ball.in_hands:
			# bola di tangan tidak boleh dibawa keluar kotak
			dir *= 0.8
			var gx := -HX * attack_sign(timku)
			if absf(human.global_position.x - gx) > 5.0 and dir.x * attack_sign(timku) > 0.0:
				dir.x = 0.0
			if absf(human.global_position.z) > 6.3 and dir.z * human.global_position.z > 0.0:
				dir.z = 0.0
		human.move_dir = dir
		if dir.length() < 0.1:
			human.face_toward(ball.global_position)
		elif ball.holder != null and ball.holder.team != timku and not human.sprinting and flat_dist(human.global_position, ball.global_position) < 4.0:
			# dekat penggiring lawan: kuda-kuda bertahan, badan selalu menghadap bola
			human.face_toward(ball.global_position)
	# bola mati tidak boleh ditahan terus
	if state in ["setpiece", "kickoff"] and human == setpiece_taker and state_t > 7.0 and charge < 0.0 and not human.siap:
		otak.bola_mati(human)
	if charge >= 0.0:
		charge = minf(1.0, charge + dt * 1.15)

# ------------------------------------------------------------------ aksi
## Badan yang dipegang pengendali i (0 aku, 1 teman). Selama perintah teman diproses (_sebagai_teman),
## 'human' adalah badan teman, jadi pemiliknya mengikuti _kend, bukan tetap human/orang2.
func _pemain_pengendali(i: int):
	return human if i == _kend else orang2

## Stik layar tablet ini, atau papan ketik bila stiknya diam.
func _joy_lokal() -> Vector2:
	var j: Vector2 = hud.joy if hud != null else Vector2.ZERO
	if j.length() < 0.05:
		var kb := _keyboard_dir()
		j = Vector2(kb.x, kb.z)
	return j

## Arah dunia stik pengendali i, siapa pun yang sedang diproses.
func _arah_pengendali(i: int) -> Vector3:
	if i == _kend:
		return arah_stik()
	if i == 1:
		return _arah2() if berdua else Mabar.stik_tamu
	return ke_dunia(_joy_lokal())

## Penalti, titik 10 meter, dan tendangan bebas yang diambil pemain: bidikan digeser sendiri.
## siapa -1 berarti pengendali yang sedang diproses (_kend).
func bidik_aktif(siapa := -1) -> bool:
	var p = _pemain_pengendali(_kend if siapa < 0 else siapa)
	return p != null and setpiece_taker == p and (state in ["adu_siap", "siap_penalti"] or state == "setpiece" and _jenis_mati in ["penalti", "sepuluh", "bebas"])

## Tiap pengendali menggeser bidikannya sendiri: aku dengan stik tablet ini, pemain 2 dengan stik keduanya,
## tamu mabar di tabletnya sendiri lalu bidikannya dikirim bersama stiknya (lihat mabar.gd).
func _langkah_bidik(dt: float) -> void:
	_bidik_satu(0, dt)
	if rekan.is_empty():
		_bidik_satu(1, dt)
	for r: Rekan in rekan:
		_pakai_rekan(r)
		_bidik_satu(1, dt)

func _bidik_satu(i: int, dt: float) -> void:
	var aktif := bidik_aktif(i)
	if aktif and not _bidik_nyala[i]:
		bidik[i] = Vector2(0.0, 0.6)
	_bidik_nyala[i] = aktif
	if not aktif or get_tree().paused:
		return
	if i == 1 and jar == "tuan":
		bidik[1] = Mabar.bidik_tamu
		return
	var j: Vector2 = (hud.joy2 if hud != null else Vector2.ZERO) if i == 1 else _joy_lokal()
	if j.length() < 0.05:
		return
	# kanan layar ke kiri kanan gawang, atas layar menaikkan bidikan
	var kanan: Vector3 = cam.global_transform.basis.x
	var b: Vector2 = bidik[i]
	b.x = clampf(b.x + j.x * dt * 2.4 * signf(kanan.z if absf(kanan.z) > 0.1 else 1.0), -1.7, 1.7)
	b.y = clampf(b.y - j.y * dt * 1.6, 0.1, 2.4)
	bidik[i] = b

func shoot(p, power: float, aim_z := 0.0, ai := false) -> void:
	if p.siap or ball.holder != p:
		return
	var s := attack_sign(p.team)
	# bidikan milik pengendali yang sedang diproses: perintah teman masuk lewat _sebagai_teman, jadi _kend-nya 1
	var pakai_bidik: bool = not ai and p == human and bidik_aktif()
	var bidik_tinggi: float = bidik[_kend].y if pakai_bidik else -1.0
	var tz: float = aim_z if ai else (bidik[_kend].x if pakai_bidik else clampf(aim_dir(p).z * 1.6, -1.15, 1.15))
	var ke: Vector3 = Vector3(HX * s + s * 0.3, 0, tz) - ball.global_position
	var geledek: bool = geledek_siap(p.team) and power > 0.5 and state == "play" and p.cara_tembak == ""
	if geledek:
		semangat[p.team] = 0.0
		geledek_pakai[p.team] = true
		catat_laga("geledek", p.team)
		hud.show_msg("TENDANGAN GELEDEK!", Color("ffc21a"), 1.3)
		Suara.main("kentongan", 0.9)
	_ayunkan(p, "salto" if p.lintas in ["angkat", "juggling"] or ball.global_position.y > 0.75 else "tembak", ke, _lepas_tembak.bind(p, power, tz, ai, geledek, bidik_tinggi))

## Makin penuh tenaga makin tinggi bola di garis gawang; terlalu penuh melambung di atas mistar.
func tinggi_bidik(power: float) -> float:
	return 0.15 + 1.45 * pow(power, 1.8) + (1.1 * (power - 0.93) / 0.07 if power > 0.93 else 0.0)

## Titik yang sedang dibidik pengendali siapa, untuk penanda di layar.
func titik_bidik(siapa := -1) -> Vector3:
	var i := _kend if siapa < 0 else siapa
	var p = _pemain_pengendali(i)
	var tim: int = p.team if p != null else timku
	if bidik_aktif(i):
		return Vector3(HX * attack_sign(tim), bidik[i].y, bidik[i].x)
	var arah := _arah_pengendali(i)
	if arah.length() <= 0.2 and p != null:
		arah = p.facing
	var tenaga: float = charge if i == _kend else charge2
	return Vector3(HX * attack_sign(tim), minf(tinggi_bidik(maxf(tenaga, 0.0)), 2.7), clampf(arah.z * 1.6, -1.15, 1.15))

## bidik_tinggi: tinggi bidikan bola mati penendang ini, -1 bila tembakan biasa.
func _lepas_tembak(p, power: float, tz: float, ai: bool, geledek: bool, bidik_tinggi := -1.0) -> void:
	var s := attack_sign(p.team)
	var from: Vector3 = ball.global_position
	var to := Vector3(HX * s + s * 0.3, 0, tz) - from
	to.y = 0
	var dist := to.length()
	var dir := to.normalized()
	var salto: bool = p.lintas == "salto"
	var cara: String = "" if salto or geledek or ai or dist < 3.0 else p.cara_tembak
	p.cara_tembak = ""
	p.lintas = ""
	if salto:
		_salto_t = _t
		p.stun = maxf(p.stun, 0.95)
		if dikendali(p):
			_pesan_tim(p.team, "SALTO!", Color("ffc21a"), 1.0)
		_riuh = 1.0
	# bidikan bola mati adalah pilihan penendang sendiri: bantuan bidik tidak boleh menggesernya
	if not ai and not salto and bidik_tinggi < 0.0:
		var face: Vector3 = p.facing
		match Settings.assist:
			1:
				dir = (dir + face).normalized() if dir.dot(face) > -0.5 else dir
			2:
				dir = face
	var jago := beda(p, "tembak") - lelah(p)
	var ai_err := 0.045 - 0.036 * mutu(p, "tembak") if ai else -0.003 * latih("tembak") - 0.006 * jago
	if ai and sedang_penalti():
		ai_err *= 0.35      # bola diam, tidak ada yang mengganggu
	# menembak sambil lari kencang atau diganggu dari dekat: bidikan goyah
	var goyah: float = 0.012 * clampf(p.flat_speed() / 6.0, 0.0, 1.0) + (0.02 if openness(p.global_position, p.team) < 1.0 else 0.0)
	var err := rng.randfn(0.0, maxf(0.006, 0.008 + 0.018 * power + goyah + ai_err) * (0.6 if geledek else (0.5 if cara == "terarah" else 1.0)))
	dir = dir.rotated(Vector3.UP, err)
	var spd := lerpf(13.0, 25.0, power) * (1.0 + 0.045 * jago)
	if p.team == 0:
		spd *= 1.0 + 0.015 * latih("tembak")
		if jurus(0, "palu"):
			spd *= 1.07
	if geledek:
		spd = maxf(spd, 23.0) * 1.2
		_geledek_t = 1.1
	var tinggi := tinggi_bidik(power) + rng.randfn(0.0, 0.05 + 0.16 * power)
	if bidik_tinggi >= 0.0 and not ai:
		# bidikan bola mati: tenaga di atas 75 persen mengangkat bola, pojok atas makin berisiko melambung
		tinggi = bidik_tinggi + maxf(0.0, power - 0.75) * 1.2 + rng.randfn(0.0, 0.04 + 0.14 * power + 0.10 * clampf(absf(tz) / GOAL_HW, 0.0, 1.2))
	if geledek:
		tinggi = minf(tinggi, 1.2)
	if ai and (state in ["adu_siap", "siap_penalti"] or _jenis_mati == "penalti" and state == "setpiece"):
		tinggi = minf(tinggi, 1.6)
	tinggi = maxf(tinggi, 0.12)
	# kecepatan naik yang membuat bola sampai di garis gawang pada tinggi itu
	var redam: float = ball.linear_damp
	var melengkung := Vector3.ZERO
	if cara == "cungkil":      # naik melewati kiper lalu turun di bawah mistar; tenaga menentukan tingginya
		tinggi = 0.9 + 0.5 * power + rng.randfn(0.0, 0.08)
		var puncak := lerpf(2.5, 3.6, power)
		var t := sqrt(2.0 * (puncak - from.y) / 9.8) + sqrt(2.0 * (puncak - tinggi) / 9.8)
		spd = minf(dist * redam / (1.0 - exp(-t * redam)), 17.0)
	elif cara == "terarah":    # lebih pelan, dibuka ke luar tiang lalu berbelok masuk
		spd *= 0.86
		tinggi = minf(tinggi, 1.7)
	var lama := -log(maxf(0.1, 1.0 - dist * redam / spd)) / redam
	if cara == "terarah" and dist > 5.0 and absf(tz) > 0.2:
		var luar := clampf(dist * 0.055, 0.3, 0.9) * signf(tz)
		melengkung = Vector3(0, 0, -luar * redam / maxf(0.01, lama - (1.0 - exp(-lama * redam)) / redam))
		dir = (dir * dist + Vector3(0, 0, luar)).normalized()
	# cungkilan melayang lama: hambatan udara ikut menahan jatuhnya, dan tanpa dihitung bolanya datang semeter terlalu tinggi
	var jatuh := 9.8 * (lama - (1.0 - exp(-lama * redam)) / redam) / redam if cara == "cungkil" else 4.9 * lama * lama
	var vy := (tinggi - from.y + jatuh) / maxf(0.05, (1.0 - exp(-lama * redam)) / redam)
	vy = clampf(vy, -4.0 if salto else 0.2, 12.0)
	muntah_t = muntah_t if muntah_tim == p.team else 0.0
	_tembak_t = _t
	_jarak_tembak = dist
	_oper_akhir = _jejak[-1].duplicate() if _jejak.size() > 0 else {}
	catat_laga("tembak", p.team)
	_amati("tembak", p.team, p, "salto" if salto else ("geledek" if geledek else ""))
	_start_play()
	ball.kick(dir * spd + Vector3(0, vy, 0), p)
	ball.lengkung = melengkung
	ball.lengkung_t = lama if melengkung != Vector3.ZERO else 0.0
	_last_kick = "%s tim%d peran%d jarak%.1f kecepatan%.1f" % ["geledek" if geledek else "tembak", p.team, p.role, dist, spd]
	_last_kicker = p
	_last_kind = "geledek" if geledek else "tembak"
	_shot_far = not in_area(from, 1 - p.team)
	guncang = maxf(guncang, 0.9 if geledek else 0.25 * power)
	_getar(p, 0.3 + 0.4 * power, 0.9 if geledek else 0.5 * power, 0.28 if geledek else 0.12)
	Suara.main("geledek" if geledek else "tendang", 0.5 + 0.5 * power, rng.randf_range(0.95, 1.06), from)
	Efek.kick_flash(self, from)
	Mabar.kabar("kilat", [from])
	shot_eval.clear()
	pass_target = null
	if mode in ["tembak", "penalti", "bebas"]:
		shots += 1
		state = "tendangan"
		state_t = 0.0
		setpiece_taker = null
	elif state == "adu_siap":
		state = "adu_tendang"
		state_t = 0.0
		setpiece_taker = null

func best_mate(p, dir: Vector3):
	var best = null
	var bs := -999.0
	var pos: Vector3 = p.global_position
	for m in team_players[p.team]:
		if m == p:
			continue
		var to: Vector3 = m.global_position - pos
		to.y = 0
		var d := to.length()
		if d < 1.5:
			continue
		var dot := to.normalized().dot(dir) if dir.length() > 0.1 else 0.5
		var adv: float = (m.global_position.x - pos.x) * attack_sign(p.team)
		var sc := dot * 2.4 - absf(d - 8.0) * 0.07 + minf(lane_free(pos, m.global_position, p.team), 4.0) * 0.35 + adv * 0.04
		if m.role == 0:
			# Kiper powerplay yang sudah melewati garis tengah adalah pemain
			# kelima yang sah menerima operan. Di daerah sendiri sesudah
			# melepas bola tetap dilarang aturan oper balik.
			if kiper.power[m.team] and m.global_position.x * attack_sign(m.team) > 0.0:
				sc += 0.4
			else:
				sc -= 99.0 if _lepas_kiper[m.team] and mode == "laga" else 1.6
		if sc > bs:
			bs = sc
			best = m
	return best

func do_pass(p, dir: Vector3, kind: String, mate = null, titik := Vector3.INF) -> void:
	if p.siap or ball.holder != p:
		return
	if mate == null:
		mate = best_mate(p, dir)
		if kind == "oper" and _oper_pantul(p, dir, mate):
			return
	var ke: Vector3 = dir if mate == null or titik != Vector3.INF else mate.global_position - p.global_position
	var klip := "lambung" if kind == "lambung" else "oper"
	if ball.in_hands:      # kawan dekat diberi gelindingan, yang jauh dilempar lewat atas bahu
		klip = "lempar_atas" if kind == "lambung" or Vector2(ke.x, ke.z).length() > 11.0 and mate != null else "lempar"
	_last_kick_jenis = kind
	if klip == "oper" and state == "play" and mate != null and mode == "laga":
		var g := _gaya_oper(p, ke)
		klip = g[0]
		ke = g[1]
	_ayunkan(p, klip, ke, _lepas_oper.bind(p, dir, kind, mate, titik))

## Tumit, rabona, atau umpan tanpa melihat, dipilih dari arah umpan terhadap badan.
func _gaya_oper(p, ke: Vector3) -> Array:
	ke.y = 0
	var s: float = p.facing.signed_angle_to(ke, Vector3.UP)
	var a := absf(s)
	var sering: float = 0.3 if dikendali(p) else 0.16 * strength(p.team)
	var hasil := ["oper", ke]
	if a > 2.2 and p.flat_speed() < 6.5:
		hasil = ["tumit_oper", ke]
	elif a > 0.45 and a < 1.4 and rng.randf() < sering:
		hasil = ["rabona_ki" if s > 0.0 else "rabona_ka", ke.rotated(Vector3.UP, -0.6 * signf(s))]
	elif a > 0.35 and a < 1.8 and rng.randf() < sering * 1.4:
		hasil = ["buta_ka" if s > 0.0 else "buta_ki", ke]
	if hasil[0] != "oper":
		catat_laga("oper_gaya", p.team)
		_amati("oper", p.team, p, "gaya")
		_tambah_semangat(p.team, 0.015)
	return hasil

## Umpan pantul: di dekat garis samping, stik ke arah papan, tidak ada teman di arah itu. Bola memantul
## di papan pinggir lalu ke teman terdekat di depan, atau kembali ke pengumpan yang terus berlari.
var _pantul := {}
func _oper_pantul(p, dir: Vector3, mate) -> bool:
	var sz := 1.0 if p.global_position.z > 0.0 else -1.0
	dir.y = 0
	if mode != "laga" or state != "play" or ball.in_hands or not dikendali(p) or absf(p.global_position.z) < HZ - 5.0 or dir.length() < 0.2 or dir.normalized().z * sz < 0.75:
		return false
	if mate != null and dir.angle_to(mate.global_position - p.global_position) < 0.6:
		return false
	var ke = p
	var bn := 15.0
	for q in team_players[p.team]:
		var maju: float = (q.global_position.x - p.global_position.x) * attack_sign(p.team)
		var d := flat_dist(q.global_position, p.global_position)
		if q != p and q.role != 0 and maju > 2.0 and d < bn:
			bn = d
			ke = q
	var tx: float = ke.global_position.x if ke != p else p.global_position.x + attack_sign(p.team) * 5.0
	var papan := Vector3(clampf(lerpf(p.global_position.x, tx, 0.4), -HX + 1.0, HX - 1.0), 0, sz * (HZ + 2.0))
	_ayunkan(p, "oper", papan - p.global_position, func() -> void:
		catat_laga("oper_pantul", p.team)
		Suara.main("oper", 0.7, 1.0, ball.global_position)
		var v: Vector3 = papan - ball.global_position
		v.y = 0
		ball.kick(v.normalized() * 14.0 + Vector3(0, 0.6, 0), p)
		_last_kicker = p
		_last_kind = "oper"
		_last_kick = "oper pantul tim%d" % p.team
		pass_target = ke
		_serahkan(p, ke)
		_pantul = {"ke": ke, "p": p, "t": _t, "kena": false})
	return true

## Bola umpan pantul boleh lewat garis samping sampai kembali dari papan. true: aturan bola keluar ditunda.
func _jaga_pantul() -> bool:
	if _pantul.is_empty():
		return false
	var b: Vector3 = ball.global_position
	if ball.holder != null or _t - float(_pantul["t"]) > 2.0 or absf(b.x) > HX or (_pantul["kena"] and absf(b.z) < HZ):
		_pantul = {}
		return false
	if not _pantul["kena"] and absf(b.z) > HZ + 1.85:
		_pantul["kena"] = true
		var ke = _pantul["ke"]
		var tuju: Vector3 = ke.global_position + ke.velocity * 0.35
		if ke == _pantul["p"]:
			tuju += Vector3(attack_sign(ke.team) * 2.2, 0, 0)
		tuju.z = clampf(tuju.z, -HZ + 0.8, HZ - 0.8)
		var v := tuju - b
		v.y = 0
		ball.linear_velocity = v.normalized() * clampf(8.0 + v.length() * 0.5, 9.0, 14.0) + Vector3(0, 0.5, 0)
		Suara.main("papan", 0.9, 1.0, ball.global_position)
	return true

## Efek yang juga harus terlihat di tablet teman.
func _efek(jenis: String, di: Vector3) -> void:
	if Mabar.siaran:
		Mabar.kabar("efek", [jenis, di])
	match jenis:
		"kilat":
			Efek.kilat(self, di)
		"blok":
			Efek.gelombang(self, di, Color(1.0, 0.86, 0.4), 2.2)
			Efek.kilat(self, di)
			guncang = maxf(guncang, 0.55)
		"bentur":
			Suara.main("jatuh", 0.8, 1.0, di)
			Efek.dust(self, Vector3(di.x, 0, di.z))
			guncang = maxf(guncang, 0.38)
		"papan":
			Efek.gelombang(self, di, Color(0.5, 0.9, 1.0), 1.1)
			guncang = maxf(guncang, 0.25)

func _lambat(laju: float, lama: float) -> void:
	if auto or mode != "laga":
		return
	_lambat_sesaat(laju, lama)

## Rebutan di dekat gawang: waktu melambat sekejap.
func _genting(di: Vector3) -> void:
	if absf(di.x) > HX - 7.5:
		_lambat(0.4, 0.25)

## Adu bahu: berlari berdampingan sampai badan bersentuhan. Yang kalah kuat dan kalah napas goyah.
var _bahu_t := 0.0
func _adu_bahu() -> void:
	var c = ball.holder
	if c == null or ball.in_hands or _t < _bahu_t or c.role == 0 or c.kebal_t > 0.0 or c.gocek_t > 0.0 or c.siap or c.lintas != "" or c.flat_speed() < 2.5:
		return
	for p in team_players[1 - c.team]:
		var d: Vector3 = p.global_position - c.global_position
		d.y = 0
		if p.role == 0 or p.stun > 0.0 or p.slide_t > 0.0 or p.rebut_t > 0.0 or p.siap or d.length() > 0.95 or p.flat_speed() < 2.5:
			continue
		d = d.normalized()
		if absf(d.dot(c.facing)) > 0.7 or p.velocity.normalized().dot(c.velocity.normalized()) < 0.5:
			continue
		_bahu_t = _t + 1.6
		p.aksi("bahu_ki" if d.dot(p.kiri()) < 0.0 else "bahu_ka")
		c.sentak(-d * 1.3)
		p.sentak(d * 0.7)
		catat_laga("bahu", p.team)
		_efek("bentur", (p.global_position + c.global_position) * 0.5)
		Suara.main("jatuh", 0.5, 1.15, c.global_position)
		var peluang := clampf(0.2 + 0.3 * (mutu(p, "tahan") - mutu(c, "lari")) + 0.2 * (p.stamina - c.stamina) + (0.08 if p.sprinting else 0.0), 0.06, 0.45)
		if rng.randf() < peluang:
			c.stun = 0.4
			c.aksi("sandung")
			catat_laga("bahu_menang", p.team)
			rapor.catat(p, "rebut")
			rapor.catat(c, "direbut")
			ball.kick(c.velocity * 0.55 - d * 1.2 + Vector3(0, 0.3, 0), p)
			p.kick_cool = 0.12
			if p.team == 0:
				stats["rebut"] += 1
		else:
			c.aksi("bahu_ki" if d.dot(c.kiri()) > 0.0 else "bahu_ka")
		return

## Badan yang bersentuhan saling mendorong pelan dan mengalir melewati, bukan berhenti seketika seperti menabrak tembok.
const LEBAR_BADAN := 0.8
func _senggol(dt: float) -> void:
	for i in players.size():
		var a = players[i]
		for j in range(i + 1, players.size()):
			var b = players[j]
			var d: Vector3 = b.global_position - a.global_position
			d.y = 0
			var l := d.length()
			if l > LEBAR_BADAN or a.keluar or b.keluar:
				continue
			d = d / l if l > 0.02 else Vector3(0, 0, 1)
			var masuk := LEBAR_BADAN - l
			# yang membawa bola dan kiper lebih kukuh; yang sedang meluncur atau terbang tidak tergeser
			var ka := 0.0 if a.slide_t > 0.0 or a.dive_t > 0.0 else (0.35 if ball.holder == a or a.role == 0 else 0.65)
			var kb := 0.0 if b.slide_t > 0.0 or b.dive_t > 0.0 else (0.35 if ball.holder == b or b.role == 0 else 0.65)
			var geser := minf(masuk * 26.0, 7.0) * dt
			a.global_position -= d * geser * ka
			b.global_position += d * geser * kb
			# laju yang saling mendekat diredam bertahap
			var dekat: float = (a.velocity - b.velocity).dot(d)
			if dekat > 0.0:
				var redam := minf(dekat * 16.0, 50.0) * dt * clampf(masuk * 8.0, 0.0, 1.0)
				a.velocity -= d * redam * ka
				b.velocity += d * redam * kb

## Titik operan lawan yang hanya terjangkau dengan melompat: [titik, detik], atau kosong.
func _bisa_terkam(p) -> Array:
	if ball.holder != null or _last_kind != "oper" or _last_kicker == null or _last_kicker.team == p.team or p.stun > 0.0 or p.tackle_cool > 0.0 or p.siap:
		return []
	var v: Vector3 = ball.linear_velocity
	v.y = 0
	if v.length() < 8.0 or ball.global_position.y > 1.0:
		return []
	var t: float = (p.global_position - ball.global_position).dot(v) / v.length_squared()
	var titik: Vector3 = ball.global_position + v * t
	var j := flat_dist(titik, p.global_position)
	return [titik, t] if t > 0.14 and t < 0.42 and j > 0.85 and j < 1.75 else []

var _oper_t := 0.0
var _pikir_terkam := {}
func _intersep() -> void:
	var b: Vector3 = ball.global_position
	for p in players:
		if p.terkam_t > 0.0 and ball.holder == null and ball.last_touch != p and b.y < 1.1 and flat_dist(p.global_position + p.facing * 0.7, b) < 0.75:
			ball.kick(Vector3(attack_sign(p.team) * 4.5, 1.4, -signf(b.z) * 1.5), p)
			catat_laga("intersep", p.team)
			_amati("potong", p.team, p)
			rapor.catat(p, "rebut")
			_efek("kilat", b)
			_genting(b)
			_tambah_semangat(p.team, 0.04)
			if p.team == 0:
				stats["rebut"] += 1
			return
		if p.role == 0 or dikendali(p) or _pikir_terkam.get(p, -1.0) == _oper_t:
			continue
		var a := _bisa_terkam(p)
		if not a.is_empty():
			_pikir_terkam[p] = _oper_t      # sekali menimbang untuk tiap operan
			if rng.randf() < 0.08 + 0.22 * mutu(p, "tahan"):
				p.terkam(a[0], a[1])

func _lepas_oper(p, dir: Vector3, kind: String, mate, titik := Vector3.INF) -> void:
	if p.role == 0:
		_lepas_kiper[p.team] = true
	var from: Vector3 = ball.global_position
	_oper_t = _t
	var cara: String = kind if kind in ["terobos", "lambung"] else ""
	if state == "play" and not ball.in_hands and _last_kind == "oper" and _last_kicker != p and _t - _pegang_t < 0.6:
		_efek("kilat", from)      # umpan satu sentuhan
		cara = "satu_sentuhan"
	if ball.in_hands:
		ball.in_hands = false
		p.lapis_lengan = ""
		from.y = clampf(from.y, 0.12, 2.0 if p.aksi_nama == "lempar_atas" else 0.7)      # gelindingan dilepas dari telapak yang mengayun rendah
		ball.global_position = from
	_start_play()
	catat_laga("oper", p.team)
	if mate != null:
		var balas: bool = _jejak.size() > 0 and _jejak[-1]["p"] == mate and _jejak[-1]["ke"] == p and _t - _jejak[-1]["t"] < 3.0
		_jejak.append({"p": p, "ke": mate, "jenis": kind, "t": _t, "pos": p.global_position, "satu_dua": balas})
		otak.habis_oper(p, mate)
		if balas:
			cara = "satu_dua"
	_amati("oper", p.team, p, cara)
	Suara.main("oper", 0.7, rng.randf_range(0.94, 1.07), from)
	if mate == null:
		ball.kick(dir.normalized() * 12.0 + Vector3(0, 0.4, 0), p)
		_last_kicker = p
		_last_kind = "oper"
		return
	var target: Vector3 = mate.global_position
	var mv := Vector3(mate.velocity.x, 0, mate.velocity.z)
	if titik != Vector3.INF:
		target = titik
		mv = Vector3.ZERO
	elif kind == "terobos":
		target += Vector3(attack_sign(p.team), 0, 0) * 3.5 + mv * 0.5
		target.x = clampf(target.x, -HX + 1.0, HX - 1.0)
	var vel: Vector3
	if kind == "lambung":
		var dd := flat_dist(target, from)
		var t := clampf(dd / 12.0, 0.6 if titik == Vector3.INF else 0.9, 1.7)
		# udara menahan bola, jadi dilepas lebih kencang supaya jatuhnya tepat di sasaran
		var f: float = (1.0 - exp(-t * ball.linear_damp)) / ball.linear_damp
		vel = (target - from) / f
		vel.y = (0.12 - from.y + 4.9 * t * t) / f
	else:
		var d0 := flat_dist(target, from)
		var spd := clampf(7.5 + d0 * 0.75, 9.0, 19.0)
		target += mv * (d0 / spd) * (0.7 if jurus(p.team, "laser") else 0.8)
		vel = target - from
		vel.y = 0
		vel = vel.normalized() * spd * (1.15 if jurus(p.team, "laser") else 1.0)
		vel.y = 0.35 if from.y < 0.9 else -1.2      # lemparan atas menukik, memantul pendek, lalu menggelinding ke kaki kawan
	if not dikendali(p):
		vel = vel.rotated(Vector3.UP, rng.randfn(0.0, 0.012 + 0.05 * (1.0 - mutu(p, "oper"))))
	else:
		vel = vel.rotated(Vector3.UP, rng.randfn(0.0, clampf(0.012 - 0.02 * beda(p, "oper") + 0.02 * lelah(p), 0.0, 0.045)))
	ball.kick(vel, p)
	_last_kicker = p
	_last_kind = "oper"
	_last_kick = "oper %s tim%d" % [kind, p.team]
	pass_target = mate
	_serahkan(p, mate)

## Kenapa rebutan berhasil atau gagal hanya bergantung pada posisi bola saat kaki datang:
##  "bersih"   bola sedang lepas dari kaki lawan: langsung jadi milikmu
##  "colek"    bola menempel di kaki tapi terbuka dari sisimu: bola tercongkel dan liar
##  "tertutup" badan lawan menghalangi
##  "jauh"     bola di luar jangkauan
func nilai_rebut(p) -> String:
	var c = ball.holder
	if p == null or c == null or c.team == p.team or ball.in_hands or c.kebal_t > 0.0 or state != "play":
		return "jauh"
	var a: Vector3 = p.global_position
	var b: Vector3 = ball.global_position
	var d := flat_dist(a, b)
	var jangkau: float = 1.1 + 0.04 * latih("rebut") if p.team == 0 else 0.9 + 0.35 * strength(1)
	jangkau += 0.07 * beda(p, "tahan") - 0.06 * lelah(p)
	if jurus(p.team, "baja"):
		jangkau *= 1.12
	if jurus(c.team, "lem"):
		jangkau *= 0.88
	if d > jangkau or p.facing.dot((b - a).normalized()) < 0.15:
		return "jauh"
	var cp: Vector3 = c.global_position
	var dekat := Geometry2D.get_closest_point_to_segment(Vector2(cp.x, cp.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	if dekat.distance_to(Vector2(cp.x, cp.z)) < 0.27 and flat_dist(a, cp) < d + 0.1:
		return "tertutup"
	return "bersih" if flat_dist(cp, b) > 0.56 else "colek"

func dari_belakang(p, c) -> bool:
	var ke: Vector3 = c.global_position - p.global_position
	ke.y = 0
	return ke.normalized().dot(c.facing) > 0.35

## Gocek. Yang kecele hanya lawan yang terlanjur bergerak: sedang menjulurkan kaki, menyapu, atau
## menyerbu. Yang sabar menunggu tidak tertipu, dan gocekan yang sama berulang-ulang akan terbaca.
func gocek(p, ke: Vector3, paksa := "") -> bool:
	if (p.gocek_cool > 0.0 and p.rantai_t <= 0.0) or p.gocek_t > 0.0 or p.siap or p.stun > 0.0 or ball.holder != p or ball.in_hands or p.role == 0:
		return false
	if paksa == "congkel_putar" and p.jurus_cool > 0.0:
		return false
	var biaya := NAPAS_CONGKEL if paksa == "congkel_putar" else NAPAS_GOCEK
	if p.stamina < biaya:
		if dikendali(p):
			hud.sorot("NAPAS HABIS", p, Color.WHITE)
		return false
	var maju: Vector3 = p.velocity
	maju.y = 0
	maju = maju.normalized() if maju.length() > 1.5 else p.facing
	var kiri := Vector3(maju.z, 0, -maju.x)
	var jenis := "gunting"
	var sisi: Vector3 = kiri if _lega(p, kiri) > _lega(p, -kiri) else -kiri
	if ke.length() > 0.2:
		var sudut := absf(maju.angle_to(ke.normalized()))
		if sudut > 2.2:
			jenis = "tarik"
		elif sudut > 0.6:
			jenis = "geser"
			sisi = kiri if ke.dot(kiri) > 0.0 else -kiri
			if p.velocity.length() > 4.2 or (p.rantai_t > 0.0 and p.gocek_jenis == "geser"):
				jenis = "elastico"
	if paksa != "":
		jenis = paksa
	if jenis == "tembok":
		# hanya di dekat papan pinggir; di tempat lain bola akan memantul dari udara kosong
		var sz := 1.0 if p.global_position.z > 0.0 else -1.0
		var x: float = p.global_position.x + maju.x * 2.4
		if absf(p.global_position.z) < HZ - 3.2 or absf(maju.x) < 0.45 or absf(x) > HX - 1.0:
			jenis = "feint"
		else:
			p.tembok = Vector3(x, 0.2, sz * (HZ + 2.05))
			sisi = kiri if kiri.z * sz > 0.0 else -kiri
			get_tree().create_timer(0.5, false).timeout.connect(func() -> void:
				if is_instance_valid(p) and p.gocek_t > 0.0 and p.gocek_jenis == "tembok":
					_pantul_papan(p.tembok))
	var pamer: bool = Gaya.DAFTAR.has(jenis) and Gaya.DAFTAR[jenis].get("pamer", false)
	p.gocek(jenis, maju, sisi)
	if dikendali(p) and (Gaya.DAFTAR.has(jenis) or jenis == "cungkil"):
		_tambah_semangat(p.team, 0.05 if pamer else 0.015)
		if p.team == 0:
			stats["gaya"] += 1
	p.stamina -= biaya * (1.0 - 0.25 * beda(p, "gocek"))
	# Congkel Putar: bola melayang dan mendarat terbuka di belakang, jadi perlindungan rebutnya
	# lebih pendek daripada gocekan biasa; lawan sabar di sisi tujuan bisa merebut saat bola turun
	p.kebal_t = 0.45 if pamer else p.gocek_t * (0.55 if jenis == "congkel_putar" else 0.85)
	if jenis == "congkel_putar":
		p.jurus_cool = JEDA_JURUS
		if dikendali(p):
			hud.sorot("CONGKEL PUTAR!", p, Color("ffc21a"))
			if latihan != null:
				latihan.beres("jurus")
	if p == human:
		charge = -1.0
	catat_laga("gocek", p.team)
	_amati("gocek", p.team, p, jenis)
	Suara.main("sentuh", 1.0, 1.0, ball.global_position)
	if Suara.dalam_gedung:
		Suara.main("decit", 0.9, rng.randf_range(0.92, 1.1), p.global_position)
	var h: Array = _hafal[p.team]
	h = h.filter(func(x) -> bool: return _t - x[1] < 9.0 and x[0] == jenis)
	h.append([jenis, _t])
	_hafal[p.team] = h
	for o in team_players[1 - p.team]:
		if o.role == 0 or o.stun > 0.0:
			continue
		var d: Vector3 = p.global_position - o.global_position
		d.y = 0
		if d.length() > 2.3:
			continue
		var menjulur: bool = o.rebut_t > 0.0 or o.slide_t > 0.0
		var serbu: bool = (o.velocity - p.velocity * 0.4).dot(d.normalized()) > 1.6
		if not menjulur and not serbu:
			continue
		if not menjulur and h.size() > 2 and not dikendali(o):
			continue
		o.rebut_t = 0.0
		if menjulur:
			o.stun = 0.75
			if o.slide_t <= 0.0:
				o.aksi("sandung")
		else:
			# pemain manusia yang cuma mengejar hanya tersendat sebentar
			o.stun = 0.18 if dikendali(o) else lerpf(0.55, 0.28, mutu(o, "tahan"))
		o.tackle_cool = maxf(o.tackle_cool, 0.5)
		# badan yang tertipu terbawa ke arah tipuan
		if not dikendali(o):
			o.sentak(-sisi * (4.0 if jenis == "gunting" else 2.5) - o.velocity * 0.8)
		hud.sorot("KECELE!", o, Color("ffc21a"))
		catat_laga("kecele", p.team)
		_komentari("kecele", p.team)
		_amati("kecele", p.team, p)
		rapor.catat(p, "kecele")
		if p.team == 0:
			stats["kecele"] += 1
		if jurus(p.team, "maut"):
			o.stun *= 1.45
		_tambah_semangat(p.team, 0.03)
		_riuh = maxf(_riuh, 0.45)
		_gocek_hasil = [p, _t]
	return true

## Gocekan pilihan pemain untuk ketukan atau geseran ini (diatur di Tim saya, bagian Gocekan).
func _gocek_tombol(p, cara: String) -> void:
	var pilih: Dictionary = teams[p.team].get("gocekan", Gaya.BAWAAN)
	var ke := arah_stik()
	var tempat := cara
	if cara == "ketuk":
		var maju: Vector3 = p.velocity if p.flat_speed() > 1.5 else p.facing
		maju.y = 0
		var sudut := absf(maju.angle_to(ke)) if ke.length() > 0.2 else 0.0
		tempat = "belakang" if sudut > 2.2 else ("samping" if sudut > 0.6 else "depan")
		if p.rantai_t > 0.0 and p.rantai in [1, 2] and tempat != "belakang" and mode != "gocek":
			tempat = "dua" if p.rantai == 1 else "tiga"
	elif cara in ["kiri", "kanan"]:
		tempat = "geser"
		if ke.length() < 0.2 or absf(ke.normalized().dot(p.facing)) > 0.8:
			ke = ke_dunia(Vector2(-1.0 if cara == "kiri" else 1.0, 0)) if _kend == 0 or berdua else (p.kiri() if cara == "kiri" else -p.kiri())
	if p.lintas != "":
		p.selesai_juggling()
	if gocek(p, ke, pilih[tempat]) and latihan != null:
		latihan.digocek(pilih[tempat])

## Jurus tombol JURUS, ketuk: Sodok Lewat. Berbeda dari gocekan yang bolanya terlindung di kaki,
## bola disodok bebas melewati lawan ke ruang kosong lalu dikejar dengan ledakan lari. Taruhannya
## nyata: bola bebas bisa diambil lawan yang membaca arahnya, dan penyodok tidak bisa langsung
## mengambilnya lagi (kick_cool), jadi sodokan ke arah lawan yang sabar hampir pasti hilang.
func jurus_sodok(p, ke: Vector3) -> bool:
	if state != "play" or p.jurus_cool > 0.0 or p.gocek_t > 0.0 or p.siap or p.stun > 0.0 or ball.holder != p or ball.in_hands or p.role == 0:
		return false
	if p.stamina < NAPAS_SODOK:
		if dikendali(p):
			hud.sorot("NAPAS HABIS", p, Color.WHITE)
		return false
	var arah: Vector3 = p.facing
	if ke.length() > 0.2:
		var mau := Vector3(ke.x, 0, ke.z).normalized()
		# sodokan paling jauh menyimpang sekitar 70 derajat dari arah badan; ke belakang bukan sodokan
		arah = p.facing.rotated(Vector3.UP, clampf(p.facing.signed_angle_to(mau, Vector3.UP), -1.2, 1.2))
	p.face_dir(arah)
	p.aksi("oper")
	p.jurus_cool = JEDA_JURUS
	p.stamina -= NAPAS_SODOK * (1.0 - 0.25 * beda(p, "gocek"))
	p.ledak_t = 0.65
	if p == human:
		charge = -1.0
	var laju := minf(8.6 + p.flat_speed() * 0.45, 11.2)
	ball.kick(arah * laju + Vector3(0, 0.35, 0), p)
	p.kick_cool = 0.55      # bola benar-benar lepas dulu sebelum boleh diambil lagi
	pass_target = p
	_last_kicker = p
	_last_kind = "sodok"
	_last_kick = "sodok tim%d" % p.team
	catat_laga("sodok", p.team)
	_amati("sodok", p.team, p)
	Suara.main("oper", 0.9, 1.05, ball.global_position)
	if Suara.dalam_gedung:
		Suara.main("decit", 0.9, rng.randf_range(0.92, 1.1), p.global_position)
	if dikendali(p):
		hud.sorot("SODOK LEWAT!", p, Color("ffc21a"))
		if latihan != null:
			latihan.beres("jurus")
		_tambah_semangat(p.team, 0.015)
		if p.team == 0:
			stats["gaya"] += 1
	# lawan yang terlanjur menjulurkan kaki ke arah sodokan kecele; yang sabar tetap bisa mengambil bolanya
	for o in team_players[1 - p.team]:
		if o.role == 0 or o.stun > 0.0 or o.rebut_t <= 0.0:
			continue
		var d: Vector3 = o.global_position - p.global_position
		d.y = 0
		if d.length() < 2.0 and d.normalized().dot(arah) > 0.3:
			o.rebut_t = 0.0
			o.stun = maxf(o.stun, 0.4)
			o.tackle_cool = maxf(o.tackle_cool, 0.5)
			if o.slide_t <= 0.0:
				o.aksi("sandung")
			hud.sorot("KECELE!", o, Color("ffc21a"))
			catat_laga("kecele", p.team)
			rapor.catat(p, "kecele")
			if p.team == 0:
				stats["kecele"] += 1
	return true

## Jurus tombol JURUS, tahan: Congkel Putar. Bola dicongkel melayang ke sisi stik (atau sisi yang
## lebih lega) melewati kaki lawan yang menjulur, badan berputar setengah, dan keluar menghadap
## berlawanan dengan bola di kaki. Napas paling terkuras dan jedanya bersama Sodok Lewat.
func jurus_congkel(p, ke: Vector3) -> bool:
	if state != "play":
		return false
	return gocek(p, ke, "congkel_putar")

func _pantul_papan(di: Vector3) -> void:
	Efek.kick_flash(self, di)
	Suara.main("papan", 0.8, 1.0, di)

## Tombol gocek ditahan: bola diangkat dan dijuggling. Dilepas sambil mendorong stik: bola dicungkil melewati lawan.
func _juggling() -> void:
	for p in players:
		if p.lintas in ["angkat", "juggling"]:
			if state != "play":
				p.selesai_juggling()
			elif not p.mau_juggling and p.lintas == "juggling" and not (p == human and charge >= 0.0):
				var ke: Vector3 = arah_stik() if p == human else Vector3.ZERO
				p.selesai_juggling()
				if ke.length() > 0.4 and p.stamina >= NAPAS_GOCEK:
					p.face_dir(ke)
					gocek(p, ke, "cungkil")
				else:
					p.kontrol(ball.global_position)
		elif p.mau_juggling and ball.holder == p and state == "play" and p.lintas == "" and p.gocek_t <= 0.0 and not p.siap and p.stun <= 0.0 \
				and p.flat_speed() < 5.0 and ball.global_position.y < 0.3 and charge < 0.0 and not ball.in_hands and p.role != 0:
			p.mulai_juggling()

func sentuh_juggling(p) -> void:
	if state != "play":
		return
	p.sentuhan += 1
	Suara.main("kontrol", 0.8, 0.98 + 0.03 * minf(p.sentuhan, 8), ball.global_position)
	catat_laga("juggling", p.team)
	if p.team == 0:
		stats["juggling"] += 1
	if p.sentuhan == 3:
		_amati("juggling", p.team, p)
	if dikendali(p) and p.sentuhan >= 2:
		hud.sorot("%d" % p.sentuhan, p, Color("ffc21a"))
	if p.sentuhan <= 10:
		_tambah_semangat(p.team, 0.012)
	if p.sentuhan % 5 == 0:
		_riuh = maxf(_riuh, 0.6)

## Bola melayang di dekat pemain: langsung disambar dengan salto.
func salto_langsung(p, tenaga: float, ai := false) -> bool:
	if state != "play" or ball.holder != null or ball.in_hands or p.role == 0 or p.stun > 0.0 or p.siap or p.kick_cool > 0.0:
		return false
	var b: Vector3 = ball.global_position
	var nanti: Vector3 = b + ball.linear_velocity * 0.3 + Vector3(0, -0.44, 0)
	if maxf(b.y, nanti.y) < 0.8 or b.y > 3.2 or minf(flat_dist(p.global_position, b), flat_dist(p.global_position, nanti)) > 1.5:
		return false
	_give(p)
	shoot(p, tenaga, rng.randf_range(-1.2, 1.2) if ai else 0.0, ai)
	return p.siap

## Penyerang komputer menyambar umpan lambung di depan gawang.
func _salto_ai() -> void:
	if ball.holder != null or pass_target == null or dikendali(pass_target) or _salto_coba == ball.shot_id or ball.global_position.y < 1.0 or ball.linear_velocity.y > 0.0:
		return
	var p = pass_target
	if flat_dist(p.global_position, ball.global_position) > 1.2 or flat_dist(p.global_position, Vector3(HX * attack_sign(p.team), 0, 0)) > 9.0:
		return
	_salto_coba = ball.shot_id
	if rng.randf() < 0.45:
		salto_langsung(p, 0.6, true)

## Seberapa lega ruang di sisi itu.
func _lega(p, sisi: Vector3) -> float:
	var t: Vector3 = p.global_position + sisi * 1.6 + p.facing * 1.0
	return openness(t, p.team) - (4.0 if absf(t.z) > HZ - 0.4 or absf(t.x) > HX - 0.4 else 0.0)

## Kaki menjulur sebentar; bola direbut bila dalam waktu itu memang terjangkau dan terbuka.
func try_tackle(p, ai: bool) -> void:
	if p.tackle_cool > 0.0 or p.stun > 0.0:
		return
	p.tackle_cool = lerpf(2.6, 0.7, mutu(p, "tahan")) if ai else 0.7
	p.julur("rebut", ball.global_position)
	Suara.main("sapu", 0.3, 1.3, p.global_position)
	if ball.holder == null:
		if flat_dist(p.global_position + p.facing * 0.4, ball.global_position) < 1.2 and ball.global_position.y < 0.8:
			ball.kick(p.facing * 9.0 + Vector3(0, 0.6, 0), p)
		return
	if ball.holder.team == p.team or ball.in_hands:
		return
	catat_laga("rebut_coba", p.team)
	p.rebut_t = 0.26

func _proses_rebut(dt: float) -> void:
	for p in players:
		p.kebal_t = maxf(0.0, p.kebal_t - dt)
		if p.rebut_t <= 0.0:
			continue
		p.rebut_t -= dt
		if ball.holder == null or ball.holder.team == p.team:
			p.rebut_t = 0.0
			continue
		var n := nilai_rebut(p)
		if (n == "bersih" and p.rebut_t < 0.2) or (n == "colek" and p.rebut_t < 0.1):
			p.rebut_t = 0.0
			_rebut_berhasil(p, ball.holder, n)
		elif p.rebut_t <= 0.0:
			# gagal: berat badan sudah terlanjur maju
			p.stun = maxf(p.stun, 0.32)

func _rebut_berhasil(p, c, cara: String) -> void:
	catat_laga("rebut_" + cara, p.team)
	_getar(p, 0.4, 0.2, 0.12)
	_getar(c, 0.5, 0.5, 0.2)
	_amati("rebut", p.team, p)
	rapor.catat(p, "rebut")
	rapor.catat(c, "direbut")
	_efek("kilat", ball.global_position)
	_genting(ball.global_position)
	c.aksi("sandung")
	c.kick_cool = 0.4
	ball.holder = null
	if cara == "bersih":
		c.stun = 0.45
		_give(p)
		p.kebal_t = 0.5
	else:
		c.stun = 0.22
		# bola tercongkel ke samping, sedikit menguntungkan yang merebut
		var ke: Vector3 = (ball.global_position - c.global_position).normalized()
		var sisi := Vector3(-ke.z, 0, ke.x)
		if sisi.dot(p.facing) < 0.0:
			sisi = -sisi
		ball.kick((sisi * 0.8 + ke * 0.5).normalized() * 4.2 + Vector3(0, 0.5, 0), p)
		p.kick_cool = 0.12
	_tambah_semangat(p.team, 0.035)
	if p.team == 0:
		stats["rebut"] += 1

func slide(p) -> void:
	if p.tackle_cool > 0.0 or p.stun > 0.0:
		return
	var a := _bisa_terkam(p)
	if not a.is_empty():
		p.terkam(a[0], a[1])
		Suara.main("jatuh", 0.7, 1.0, p.global_position)
		return
	p.tackle_cool = 1.8
	p.luncur()
	catat_laga("sapu", p.team)
	Suara.main("sapu", 0.8, 1.0, p.global_position)

## Sapuan bersih kalau kaki lebih dulu kena bola dari depan atau samping. Kena badan, atau dari belakang:
## pelanggaran.
func _slides() -> void:
	if ball.holder == null or ball.in_hands or state != "play":
		return
	var b: Vector3 = ball.global_position
	for p in players:
		if p.slide_t <= 0.0 or p.team == ball.holder.team:
			continue
		var c = ball.holder
		var ujung: Vector3 = p.global_position + p.facing * 0.75
		var belakang := dari_belakang(p, c)
		if c.gocek_t > 0.0 and flat_dist(ujung, c.global_position) > 0.4:
			continue
		if flat_dist(ujung, b) < 0.6 and not belakang:
			ball.kick(p.facing * 6.0 + Vector3(0, 0.5, 0), p)
			c.stun = 1.2
			c.aksi("jatuh")
			_efek("bentur", b)
			_genting(b)
			catat_laga("sapu_bersih", p.team)
			_amati("sapu", p.team, p)
			rapor.catat(p, "rebut")
			rapor.catat(c, "direbut")
			_tambah_semangat(p.team, 0.06)
			guncang = maxf(guncang, 0.3)
			if p.team == 0:
				stats["rebut"] += 1
			return
		if flat_dist(ujung, c.global_position) < 0.55:
			_pelanggaran(p, c)
			return

func _pelanggaran(p, c) -> void:
	langgar[p.team] += 1
	catat_laga("langgar", p.team)
	_getar(p, 0.4, 0.4, 0.2)
	_getar(c, 0.6, 1.0, 0.4)
	rapor.catat(p, "langgar")
	c.stun = 1.2
	c.aksi("jatuh")
	_efek("bentur", c.global_position)
	_tambah_semangat(p.team, -0.1)
	Suara.main("peluit", 0.7)
	var s := attack_sign(c.team)
	var pos: Vector3 = c.global_position
	var jenis := "bebas"
	if in_area(pos, p.team):
		jenis = "penalti"
		pos = Vector3(s * (HX - SPOT), 0, 0)
	elif langgar[p.team] > BATAS_LANGGAR:
		jenis = "sepuluh"
		pos = Vector3(s * (HX - SPOT2), 0, 0)
	pos.x = clampf(pos.x, -HX + 1.0, HX - 1.0)
	pos.z = clampf(pos.z, -HZ + 0.6, HZ - 0.6)
	catat_laga(jenis, c.team)
	_komentari("penalti" if jenis == "penalti" else "langgar", c.team)
	_amati("langgar", p.team, p)
	var hukum: Array = kartu.putuskan(p, c, jenis == "penalti") if kartu != null else ["", ""]
	_setpiece(c.team, jenis, pos)
	if hukum[0] != "":
		kartu.beri(p, hukum[0], hukum[1])
		state = "kartu"
	hud.show_msg({"bebas": "PELANGGARAN", "penalti": "PENALTI!", "sepuluh": "TITIK 10 METER"}[jenis], Color("ffc21a") if jenis != "bebas" else Color.WHITE, 1.6)

# ------------------------------------------------------------------ otak komputer
func _ai(dt: float) -> void:
	otak.langkah(dt)
	var chasers := [otak.pengejar(0), otak.pengejar(1)]
	for p in players:
		# kuda-kuda bertahan saat lawan membawa bola di dekatnya
		var jauh := flat_dist(p.global_position, ball.global_position)
		p.tegang = 1.0 if (not has_possession(p.team) and jauh < 9.0) or p.role == 0 else (0.35 if jauh < 11.0 else 0.0)
		if dikendali(p) or p.role == 0:
			continue
		if pinggir != null and pinggir.urus(p):
			continue
		# tiap pemain berpikir di waktunya sendiri, jadi mereka tidak bergerak serempak
		p.pikir_t -= dt
		var think: bool = p.pikir_t <= 0.0
		if think:
			p.pikir_t = rng.randf_range(0.17, 0.27) * lerpf(2.0, 0.75, nalar(p.team))
		if p == celebrate_p:
			p.move_dir = Vector3.ZERO
			continue
		if latihan != null and latihan.gerak(p):
			continue
		if mode == "oper":
			p.move_dir = Vector3.ZERO
			if pass_target == p and ball.holder == null:
				go_to(p, _intercept(p), 0.8)
			else:
				p.face_toward(ball.global_position)
			continue
		otak.pemain(p, think, chasers[p.team].find(p))

func _intercept(p) -> Vector3:
	var b: Vector3 = ball.global_position
	var v: Vector3 = ball.linear_velocity
	v.y = 0
	if v.length() < 1.0:
		return b
	var best := b
	for i in range(1, 12):
		var t := i * 0.12
		var bp := b + v * t
		if flat_dist(p.global_position, bp) / p.base_speed <= t:
			return bp
		best = bp
	return best

## Bola pantulan mistar jatuh di belakang kiper yang baru mendarat: ia berbalik dulu, bukan memungutnya lewat punggung.
## Yang bergulir ke gawangnya sendiri tetap boleh langsung disambar.
func _di_punggung(gk, b: Vector3) -> bool:
	var ke: Vector3 = b - gk.global_position
	ke.y = 0
	return ke.length() > 0.3 and gk.facing.dot(ke.normalized()) < 0.35 and ball.linear_velocity.x * attack_sign(gk.team) > -0.8

func _pickup() -> void:
	var b: Vector3 = ball.global_position
	if ball.holder != null or ball.in_hands:
		return
	var best = null
	var bd := 9.0
	for p in players:
		if p.kick_cool > 0.0 or p.stun > 0.0 or p == celebrate_p:
			continue
		var d := flat_dist(p.global_position + p.facing * 0.25, b)
		var is_gk: bool = p.role == 0 and in_area(b, p.team) and not umpan_balik(p)
		var reach := 1.05 if is_gk else 0.8
		var hmax := 2.1 if is_gk else (1.35 if p == pass_target and ball.linear_velocity.y < 0.5 else 0.75)      # yang dituju umpan lambung boleh menahan dengan dada
		if p.slide_t > 0.0:
			reach = 1.2
		if d < reach and b.y < hmax and d < bd:
			if is_gk and not dikendali(p) and _di_punggung(p, b):
				p.face_toward(b)
				continue
			var rel: float = (ball.linear_velocity - p.velocity).length()
			# bola Sodok Lewat rendah dan terkendali, bukan tembakan: lawan yang membaca arahnya bisa menguasainya
			if rel < (11.0 if is_gk else (16.0 if _last_kind == "sodok" and p.team != ball.last_team else 12.5)):
				best = p
				bd = d
			elif d < 0.5 and not is_gk and p.team != ball.last_team:
				catat_laga("blok", p.team)
				_komentari("blok", p.team)
				_amati("blok", p.team, p)
				rapor.catat(p, "blok")
				if p.action_t <= 0.0 and p.slide_t <= 0.0:
					p.aksi("blok")
				_efek("blok", b)
				_genting(b)
				ball.last_touch = p
				ball.last_team = p.team
				ball.linear_velocity = ball.linear_velocity * 0.4 + Vector3(rng.randf_range(-2.0, 2.0), 1.5, rng.randf_range(-2.0, 2.0))
				p.kick_cool = 0.3
	if best != null:
		if best.role == 0 and in_area(b, best.team) and not umpan_balik(best):
			_keeper_hold(best)
		elif best.slide_t > 0.0:
			ball.kick(best.facing * 7.0 + Vector3(0, 0.5, 0), best)
			if best.team == 0:
				stats["rebut"] += 1
		else:
			_give(best)

## Bola sudah melewati garis gawang di antara tiang dan di bawah mistar: gol
## dicatat sekarang juga. Dipanggil juga sebelum jam dikurangi, supaya gol
## pada tick jam habis tetap terhitung sebelum babak berakhir.
## Yang dihitung hanya saat bola MELEWATI garis dari dalam lapangan, di titik lewatnya. Bola yang sudah
## di luar lalu menggelinding ke jaring bukan gol, dari arah mana pun datangnya.
func _cek_gol() -> bool:
	if state != "play":
		return false
	if ball.holder != null and ball.holder.gocek_t > 0.0 and ball.holder.gocek_jenis == "tembok":
		return false      # bola sedang memantul di papan pinggir
	var b: Vector3 = ball.global_position
	const GARIS := HX + 0.12
	if absf(b.x) <= GARIS or absf(_bola_lalu.x) > GARIS:
		return false
	var lewat := _bola_lalu.lerp(b, (GARIS - absf(_bola_lalu.x)) / maxf(absf(b.x) - absf(_bola_lalu.x), 0.0001))
	if absf(lewat.z) >= GOAL_HW - 0.06 or lewat.y >= GOAL_H - 0.06:
		return false
	if Latihan.ada(mode):
		latihan.gol()
	else:
		_goal(0 if b.x > 0 else 1)
	return true

func _ball_rules() -> void:
	if ball.last_team >= 0:
		_lepas_kiper[1 - ball.last_team] = false      # lawan sudah menyentuh bola
	_salto_ai()
	_pickup()
	_juggling()
	_slides()
	_intersep()
	_adu_bahu()
	if state != "play":
		return
	if _jaga_pantul():
		return
	var b: Vector3 = ball.global_position
	if mode == "tembak" and (absf(b.x) > HX + 0.12 or absf(b.z) > HZ + 0.12 or (ball.holder != null and ball.holder.role == 0)):
		_drill_reset()
		return
	if ball.holder != null and ball.holder.gocek_t > 0.0 and ball.holder.gocek_jenis == "tembok":
		return      # bola sedang memantul di papan pinggir
	if absf(b.x) > HX + 0.12:
		var side := signf(b.x)
		if _cek_gol():
			return
		if Latihan.ada(mode):
			latihan.keluar()
			return
		if mode == "oper":
			_oper_reset()
			return
		var def_team := 0 if side < 0 else 1
		if ball.last_team == def_team:
			catat_laga("sudut", 1 - def_team)
			_setpiece(1 - def_team, "sudut", Vector3(side * (HX - 0.25), 0, signf(b.z) * (HZ - 0.25)))
		else:
			if _last_kind in ["tembak", "geledek"] and _t - _tembak_t < 2.5:
				_komentari("tinggi" if absf(b.z) < GOAL_HW + 0.8 and b.y > GOAL_H else ("tipis" if absf(b.z) < GOAL_HW + 1.2 else "melebar"))
			_setpiece(def_team, "gawang", Vector3(side * (HX - 1.2), 0, 0))
	elif absf(b.z) > HZ + 0.12:
		if Latihan.ada(mode):
			latihan.keluar()
			return
		if mode == "oper":
			_oper_reset()
			return
		var t: int = 1 - ball.last_team if ball.last_team >= 0 else 0
		_setpiece(t, "samping", Vector3(clampf(b.x, -HX + 0.6, HX - 0.6), 0, signf(b.z) * (HZ - 0.1)))

## Menunggu hasil satu tendangan (latihan menembak, penalti, adu penalti).
func _watch_kick() -> void:
	var b: Vector3 = ball.global_position
	var s := attack_sign(_kick_team) if state == "adu_tendang" else 1.0
	if b.x * s > HX + 0.12:
		if absf(b.z) < GOAL_HW - 0.06 and b.y < GOAL_H - 0.06:
			_kick_result(true, latihan.nilai_tembak(b) if mode == "tembak" else 1)
		else:
			_kick_result(false)
		return
	var gk = gk_of(1 - _kick_team) if state == "adu_tendang" else gk_of(1)
	if ball.holder == gk or absf(b.z) > HZ + 0.2 or b.x * s < -2.0 or state_t > 3.2:
		_kick_result(false)
		return
	if state_t > 0.8 and (ball.linear_velocity.length() < 1.0 or muntah_t > 0.0):
		_kick_result(false)

# ------------------------------------------------------------------ putaran utama
func _physics_process(dt: float) -> void:
	_t += dt
	var jalan_: bool = state in ["play", "ambil", "setpiece", "kickoff"] and mode == "laga"
	for p in players:
		p.waspada = jalan_ and p.role != 0 and p != celebrate_p
	if jar == "tamu":
		_tamu_langkah(dt)
		return
	_bola_lalu = _bola_kini
	_bola_kini = ball.global_position
	if latihan != null and state != "end":
		latihan.langkah(dt)
	if jar == "tuan":
		Mabar.jam = _t
		Mabar.kirim_potret(_tamu.bungkus())
	state_t += dt
	_senggol(dt)
	_proses_ayunan(dt)
	_proses_rebut(dt)
	_kuras(dt)
	muntah_t = maxf(0.0, muntah_t - dt)
	penalti_t = maxf(0.0, penalti_t - dt)
	# sorakan warga menambah napas pemain
	for p in players:
		p.stamina = minf(1.0, p.stamina + dt * 0.025 * semangat[p.team] * (1.0 - 0.5 * lelah(p)))
	for t in 2:
		if semangat[t] < 1.0:
			semangat[t] = maxf(0.0, semangat[t] - dt * 0.004)
	if _geledek_t > 0.0:
		_geledek_t -= dt
		if ball.holder == null and int(_t * 60.0) % 2 == 0:
			Efek.geledek(self, ball.global_position)
	if satu != null:
		satu.langkah(dt)
	if pinggir != null:
		pinggir.langkah(dt)
	if kartu != null:
		kartu.jalan_keluar()
		if state != "ulang":
			wasit.langkah(dt)
	match state:
		"kartu":
			if _jam_habis and not _jam_ditahan():
				_end_half()
				return
			kartu.adegan()
			kiper.langkah(dt)
		"timeout":
			pinggir.adegan(dt)
		"ambil":
			if _jam_habis and not _jam_ditahan():
				_end_half()
				return
			_kendali(dt)
			otak.langkah(dt)
			_ambil_bola_mati()
			kiper.langkah(dt)
		"play", "setpiece", "kickoff":
			if mode == "laga" and state != "kickoff":
				# gol diperiksa sebelum jam: gol pada tick jam habis tetap dihitung.
				# Jam yang baru habis juga tidak langsung mengakhiri babak: bola
				# yang sedang melewati garis pada tick itu diperiksa tick berikutnya.
				if _cek_gol():
					return
				if _jam_habis and not _jam_ditahan():
					_end_half()
					return
				if not _jam_ditahan() and _kurangi_jam(dt):
					_jam_habis = true
				if kartu != null:
					kartu.langkah(dt)
			if mode == "oper":
				if _kurangi_jam(dt):
					_finish()
					return
			_kendali(dt)
			_ai(dt)
			kiper.langkah(dt)
			_ball_rules()
		"goal":
			_rayakan()
			if state_t > (5.8 if _gaya_rayakan == "pukul" else 4.4) and not _tirai:
				if mode == "laga" and ulangan != null and Settings.ulangan and ulangan.siap():
					_buka_tirai(func() -> void:
						state = "ulang"
						state_t = 0.0
						ulangan.mulai())
				elif mode == "laga":
					_buka_tirai(start_kickoff.bind(1 - last_scorer))
				else:
					_oper_reset()
					state = "play"
		"ulang":
			if ulangan.habis and _putar_dari != "" and ulangan.lanjut_simpanan():
				pass
			elif ulangan.habis and not _tirai:
				_buka_tirai(func() -> void:
					if _putar_dari != "":
						_habis_putar()
						return
					ulangan.selesai()
					start_kickoff(1 - last_scorer))
		"half":
			for p in players:
				p.move_dir = Vector3.ZERO
			if auto or jar != "":
				if state_t > 3.0 and not _tirai:
					_babak2()
			elif state_t > 1.6 and papan == null and not _tirai:
				_buka_papan("turun")
		"siap_penalti", "adu_siap":
			_kendali(dt)
			kiper.langkah(dt)
			for p in players:
				if not dikendali(p) and p.role != 0:
					p.move_dir = Vector3.ZERO
			if state == "adu_siap" and (not dikendali(setpiece_taker) or auto) and state_t > 1.3:
				shoot(setpiece_taker, rng.randf_range(0.55, 0.9), rng.randf_range(-1.25, 1.25), true)
			elif state == "siap_penalti" and auto and state_t > 1.0:
				shoot(human, 0.7, rng.randf_range(-1.2, 1.2), true)
		"tendangan", "adu_tendang":
			_kendali(dt)
			kiper.langkah(dt)
			_watch_kick()
		"reset":
			kiper.langkah(dt)
			if state_t > 1.3 and mode == "santai":
				latihan.habis_jeda()
			elif state_t > 1.3:
				var max_shots := 10 if mode == "tembak" else 5
				if shots >= max_shots:
					_finish()
				else:
					_drill_reset()
		"adu_jeda":
			if state_t > 2.4 and not _tirai:
				_buka_tirai(_adu_berikut)
		"adu_hasil":
			if state_t > 2.0 and not _tirai:
				_buka_tirai(_adu_berikut)
		"end":
			for p in players:
				if p != celebrate_p:
					p.move_dir = Vector3.ZERO
	if auto and state == "play" and mode == "tembak" and ball.holder == human and state_t > 0.8:
		shoot(human, 0.7, 0.0, true)

## Tutup layar dengan kain sebentar; pemain ditata ulang di baliknya.
func _buka_tirai(cb: Callable) -> void:
	if auto:
		cb.call()
		return
	_tirai = true
	hud.tirai(func() -> void:
		cb.call()
		_update_camera(100.0)
		_tirai = false)

var _garis = null
var _cap = null
func _process(dt: float) -> void:
	_langkah_bidik(dt)
	if not Lapangan.markas.is_empty() and mode == "laga":
		Lapangan.Markas.skor([teams[0].get("kode", ""), teams[1].get("kode", "")], score, "%02d:%02d" % [int(clock) / 60, int(clock) % 60])
	_riuh = move_toward(_riuh, clampf(maxf(semangat[0], semangat[1]) * 0.35, 0.0, 0.35), dt * 0.35)
	Lapangan.set_riuh(_riuh)
	Lapangan.langkah_jaring(dt)
	Suara.sorak_latar((0.3 + 0.7 * _riuh) if mode == "laga" else 0.12)
	if ulangan != null:
		_langkah_ulangan(dt)
	_update_camera(dt)
	if state != "ulang":
		_cek_tampak()
	elif Settings.quality == 0:      # kameranya lain: jangan ada yang masih tersembunyi
		for p in semua + (wasit.orang if wasit != null else []):
			if p.model != null:
				p.model.visible = true
	_update_markers()
	if pengamat != null:
		pengamat.langkah(dt)
	if _garis == null:
		_garis = Jejak.new()
		_garis.m = self
		add_child(_garis)
	_garis.langkah(dt)
	if _cap == null:
		_cap = CapPanda.new()
		_cap.m = self
		add_child(_cap)
	_cap.langkah(dt)
	lancar.langkah(dt / maxf(0.05, Engine.time_scale))
	Laporan.bingkai("laga", dt / maxf(0.05, Engine.time_scale))

## Merekam laga, atau memutar rekamannya selama keadaan "ulang". Tamu mabar mengikuti keadaan kiriman tuan rumah.
func _langkah_ulangan(dt: float) -> void:
	if ulangan.dipinjam:
		return
	if state == "ulang":
		if not ulangan.aktif and ulangan.siap():
			ulangan.mulai()
		if ulangan.aktif:
			ulangan.langkah(dt)
		return
	if ulangan.aktif:
		ulangan.selesai()
	if state == "kickoff" and state_t < 0.1:
		ulangan.kosongkan()
	if Settings.ulangan or jar == "tamu":
		ulangan.rekam(dt)
		if state == "goal":
			ulangan.simpan()

## Mabar: tamu meminta, tuan rumah yang melewati, supaya kedua HP tetap serempak.
func lewati_ulangan() -> void:
	if state != "ulang" or _tirai:
		return
	if jar == "tamu":
		Mabar.kirim_tombol("lewati_ulangan", true)
	else:
		ulangan.habis = true

func lewati_kartu() -> void:
	if state == "kartu" and jar != "tamu" and state_t > kartu.SOROT + 1.2:
		state_t = kartu.lama() + 0.01

## Pemain di luar layar tidak perlu dihaluskan tiap bingkai.
func _cek_tampak() -> void:
	var ke := cam.global_transform.affine_inverse()
	var vs := get_viewport().get_visible_rect().size
	var ty := tan(deg_to_rad(cam.fov * 0.5))
	var tx := ty * vs.x / maxf(vs.y, 1.0)
	for p in semua + (wasit.orang if wasit != null else []):
		var q: Vector3 = ke * (p.global_position + Vector3(0, 0.9, 0))
		p.jauh = -q.z * cam.fov / 40.0
		p.tampak = q.z < 1.5 and absf(q.x) < -q.z * tx + 2.4 and absf(q.y) < -q.z * ty + 2.4
		if p.model != null and (Settings.quality == 0 or not p.model.visible):
			p.model.visible = Settings.quality > 0 or q.z < 1.5 and absf(q.x) < -q.z * tx + 5.0      # Ringan: yang jauh di luar layar tidak digambar

## Titik itu masuk layar, dengan sedikit ruang di tepinya.
func terlihat(q: Vector3) -> bool:
	var v := cam.global_transform.affine_inverse() * q
	var vs := get_viewport().get_visible_rect().size
	var ty := tan(deg_to_rad(cam.fov * 0.5))
	return v.z < 0.5 and absf(v.x) < -v.z * ty * vs.x / maxf(vs.y, 1.0) + 1.2 and absf(v.y) < -v.z * ty + 1.2

func _pos(n: Node3D) -> Vector3:
	return n.get_global_transform_interpolated().origin if n.is_inside_tree() else n.position

var _sisi_dekat: Array = []
var _sisi_dicari := false
var _sisi_tampak := true
func _sembunyikan_sisi() -> void:
	# Daftarnya tetap selama laga: jangan minta ke pohon dan jangan
	# alokasikan daftar baru tiap bingkai di HP lemah.
	if not _sisi_dicari:
		_sisi_dicari = true
		_sisi_dekat = get_tree().get_nodes_in_group("sisi_dekat")
	var tampak := cam.global_position.z < HZ - 1.0
	if tampak == _sisi_tampak:
		return
	_sisi_tampak = tampak
	for n in _sisi_dekat:
		if is_instance_valid(n):
			n.visible = tampak

## Tendangan bebas milikmu di dekat gawang dilihat dari belakang penendang, sampai bola lepas.
func _kamera_bebas() -> bool:
	if _jenis_mati != "bebas" or setpiece_taker == null or setpiece_taker.team != timku or auto or berdua and tim2 != timku:
		return false
	return flat_dist(_tujuan_mati, Vector3(HX * attack_sign(timku), 0, 0)) < 13.0 and (state == "setpiece" or state == "ambil" and state_t > 0.9)

func _update_camera(dt: float) -> void:
	if ulangan != null and ulangan.aktif:
		_sembunyikan_sisi()
		return
	var b: Vector3 = _pos(ball)
	var pos: Vector3
	var liat: Vector3
	var fov := 36.0
	var laju := 3.4
	var laju_liat := 0.0
	if state == "kartu" and kartu.kini.has("arah"):
		var hk: Array = kartu.letak_kamera(_pos(kartu.kini["p"]), kartu.kini["arah"], kartu.kini["sisi"], _t - kartu.kini["mulai"])
		pos = hk[0]
		liat = hk[1]
		fov = hk[2]
	elif state == "goal" and state_t > 0.75 and celebrate_p != null:
		# turun ke lapangan, mengitari pencetak gol
		var c := _pos(celebrate_p)
		var a := 0.25 + state_t * 0.1 * (1.0 if c.x < 0 else -1.0)
		# spanduk gol menutup sepertiga atas layar, jadi pencetak gol ditaruh di bawahnya
		liat = c + Vector3(0, 1.55, 0)
		pos = c + Vector3(sin(a) * 5.0, 1.55, cos(a) * 5.0)
		fov = 40.0
		laju = 2.6
		laju_liat = lerpf(2.6, 7.0, smoothstep(0.75, 1.8, state_t))      # ia masih berlari: pandangan tidak boleh tertinggal
	elif state == "timeout":
		var kt: Array = pinggir.kamera_kumpul(pinggir._adegan_t)
		pos = kt[0]
		liat = kt[1]
		fov = kt[2]
		laju = 3.0
	elif state == "end" and celebrate_p != null:
		var c2 := _pos(celebrate_p)
		liat = c2 + Vector3(0, 1.2, 0)
		pos = c2 + Vector3(sin(_t * 0.2) * 6.5, 2.0, cos(_t * 0.2) * 6.5)
		laju = 1.6
	elif mode == "laga" and _kamera_bebas():
		var kb2: Array = Latihan.arah_kamera(_tujuan_mati, signf(_tujuan_mati.x) * HX)
		pos = kb2[0]
		liat = kb2[1]
		fov = 40.0
	elif mode == "bebas" and human != null:
		var kb: Array = latihan.kamera_bebas()
		pos = kb[0]
		liat = kb[1]
		fov = 40.0
	elif mode == "penalti" or state.begins_with("adu") or state == "siap_penalti" or state == "tendangan" and mode != "tembak" \
			or sedang_penalti() and (state != "ambil" or state_t > 0.9):
		# di belakang penendang, menghadap gawang
		var s := 1.0
		var titik := HX - SPOT
		if state.begins_with("adu"):
			s = attack_sign(_kick_team)
		elif mode == "laga":
			s = signf(_tujuan_mati.x)
			titik = absf(_tujuan_mati.x)
		pos = Vector3(s * (titik - 6.4), 3.0 if titik > 12.0 else 3.6, 1.5)
		liat = Vector3(s * (HX - 1.0), 0.75, 0.0)
		fov = 38.0
	elif mode == "tembak":
		pos = Vector3(3.0, 5.4, 8.6 + cam_focus.z)
		cam_focus = cam_focus.lerp(Vector3(0, 0, clampf(human.global_position.z * 0.7, -4.0, 4.0)), 1.0 - exp(-dt * 3.0))
		liat = Vector3(15.5, 0.4, cam_focus.z * 0.25)
		fov = 40.0
	else:
		if satu != null:
			b = satu.fokus(b)
		var v: Vector3 = ball.kecepatan()
		v.y = 0
		var depan := v.limit_length(12.0) * 0.16
		var f := Vector3(clampf(b.x + depan.x, -13.6 if timku == 0 else -15.8, 15.8 if timku == 0 else 13.6), 0, clampf((b.z + depan.z) * 0.62, -5.6, 4.6))
		if mode == "oper":
			f = Vector3(clampf(b.x, -7.0, 3.0) , 0, clampf(b.z * 0.5, -3.0, 3.0))
		# dekat gawang kamera merapat
		var rapat := clampf((absf(b.x) - 8.0) / 9.0, 0.0, 1.0)
		# menyerang ke kanan: geser pandangan supaya gawang tidak tertutup tombol
		var hd := attack_sign(timku)
		var intip := 4.6 * smoothstep(3.0, 11.0, b.x * hd) if mode == "laga" and ball.last_team == timku else 0.0
		_intip = lerpf(_intip, intip, 1.0 - exp(-dt * 1.8))
		f.x = clampf(f.x + _intip * hd, -17.0, 17.0)
		cam_focus = cam_focus.lerp(f, 1.0 - exp(-dt * 3.2))
		# jenis, tinggi, jarak, dan sudutnya pilihan pemain
		_serong = lerpf(_serong, 0.0 if mode == "oper" else Kamera.serong(hd), 1.0 - exp(-dt * 2.2))
		var h := Kamera.hitung(cam_focus, _serong, rapat, HX)
		pos = h[0]
		liat = h[1]
		fov = h[2]
		laju = 9.0
		if satu != null:
			pos = liat + (pos - liat) * satu.lebar()
		if mode == "oper":
			pos += Vector3(0, 1.6, 2.2)
	var k := 1.0 - exp(-dt * laju)
	_cam_pos = _cam_pos.lerp(pos, k)
	_cam_liat = _cam_liat.lerp(liat, 1.0 - exp(-dt * maxf(laju, laju_liat)))
	_cam_fov = lerpf(_cam_fov, fov, k)
	guncang = maxf(0.0, guncang - dt * 2.2)
	var g := 0.0 if Settings.kurangi_gerak else guncang * guncang * 0.16
	cam.global_position = _cam_pos + Vector3(sin(_t * 71.0), sin(_t * 83.0 + 1.0), 0.0) * g
	cam.fov = _cam_fov
	_sembunyikan_sisi()
	if cam.global_position.distance_to(_cam_liat) > 0.1:
		cam.look_at(_cam_liat, Vector3.UP)

func _update_markers() -> void:
	var show: bool = human != null and not state in ["end", "goal", "ulang", "half", "kartu"]
	marker_tri.visible = show
	marker_ring.visible = show
	if show:
		var hp := _pos(human)
		marker_tri.global_position = hp + Vector3(0, 2.25 + (0.0 if Settings.kurangi_gerak else 0.07 * sin(_t * 5.0)), 0)
		marker_ring.global_position = hp + Vector3(0, 0.05, 0)
	if satu != null:
		satu.gambar()
	if not _tanda2.is_empty():
		var ada: bool = orang2 != null and not state in ["end", "goal", "ulang", "half", "kartu"]
		_tanda2[0].visible = ada
		_tanda2[1].visible = ada
		if ada:
			var q := _pos(orang2)
			_tanda2[0].global_position = q + Vector3(0, 2.25 + (0.0 if Settings.kurangi_gerak else 0.07 * sin(_t * 5.0 + 1.5)), 0)
			_tanda2[1].global_position = q + Vector3(0, 0.05, 0)
	target_ring.visible = mode == "oper" and oper_target != null and state != "end"
	if target_ring.visible:
		var pulse := 1.0 + 0.12 * sin(_t * 6.0)
		target_ring.global_position = _pos(oper_target) + Vector3(0, 0.04, 0)
		target_ring.scale = Vector3(pulse, 0.05, pulse)

# ------------------------------------------------------------------ jeda dan selesai
## Di komputer: stik terlepas atau pindah ke jendela lain (Alt+Tab). Laga bersama lewat Wi-Fi tidak bisa dijeda sepihak.
func _jeda_sendiri() -> void:
	if not auto and jar == "" and papan == null and _lapis_atur == null and not get_tree().paused:
		toggle_pause()

func toggle_pause() -> void:
	if state == "end" or state == "half" and papan != null and _lapis_atur == null or _tirai:
		return
	if _lapis_atur != null:      # tombol kembali HP menutup papan pengaturan dulu
		_tutup_atur()
		return
	if jar != "":      # laga bersama tidak bisa dihentikan sepihak
		if papan == null:
			_buka_papan("jeda")
		else:
			_tutup_papan()
		return
	var p := not get_tree().paused
	get_tree().paused = p
	if p:
		_buka_papan("jeda")
	else:
		_cek_orang2()
		_tutup_papan()

func _show_end_panel(info: Dictionary) -> void:
	_buka_papan("hasil", info)

func _buka_papan(jenis: String, info := {}) -> void:
	_tutup_papan()
	if pinggir != null:
		pinggir.normalkan()
	papan = PapanLaga.new()
	papan.m = self
	papan.jenis = jenis
	papan.info = info
	_layer.add_child(papan)
	hud.visible = false

func _tutup_papan() -> void:
	if papan != null:
		papan.queue_free()
		hud.visible = true
	papan = null

## Tombol Lanjut di papan jeda atau turun minum.
func lanjutkan() -> void:
	for t in 2:
		pasang_susunan(t)
	if state == "half":
		_babak2()
		return
	toggle_pause()

func _babak2() -> void:
	if _tirai:
		return
	_buka_tirai(func() -> void:
		_tutup_papan()
		half = 2
		langgar = [0, 0]
		clock = half_time
		for t in 2:
			for i in segar[t].size():
				segar[t][i] = minf(1.0, segar[t][i] + 0.10)
			if auto or satu != null or not _tim_dipegang(t) or pinggir != null and pinggir.asisten:
				_ganti_lelah(t)
		start_kickoff(1)
		_komentari("babak2"))

## Semua gol diputar berurutan, lalu kembali ke papan yang tadi.
var _putar_dari := ""
func putar_semua() -> void:
	if papan == null or ulangan == null or ulangan.simpanan.is_empty() or _tirai:
		return
	_buka_tirai(func() -> void:
		papan.visible = false
		hud.visible = true
		_putar_dari = state
		state = "ulang"
		state_t = 0.0
		ulangan.mulai_simpanan(0))

func _habis_putar() -> void:
	ulangan.selesai()
	state = _putar_dari
	_putar_dari = ""
	state_t = 0.0
	papan.visible = true
	hud.visible = false

## Nilai semua yang sempat main di tim t, yang tertinggi dulu.
func nilai_tim(t: int) -> Array:
	var out := []
	var j := juara() if pen[0] == pen[1] else (0 if pen[0] > pen[1] else 1)
	if jar == "tamu":
		for i in semua.size() if not nilai_akhir.is_empty() else 0:
			if semua[i].team == t:
				var x: Array = nilai_akhir[0][i]
				out.append({"i": semua[i].no_skuad, "nama": semua[i].nama, "nomor": semua[i].number, "nilai": x[0], "gol": x[1], "umpan": x[2]})
	else:
		for i in skuad[t].size():
			var main: bool = team_players[t].any(func(p) -> bool: return p.no_skuad == i)
			if main or rapor.ada(t, i):
				var x: Array = rapor.isi(t, i)
				out.append({"i": i, "nama": skuad[t][i].get("nama", ""), "nomor": int(skuad[t][i].get("nomor", 0)), "nilai": x[0], "gol": x[1], "umpan": x[2]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["nilai"] > b["nilai"])
	return out

## Tombol kamera di HUD: sudut berikutnya, langsung terasa dan tersimpan.
func ganti_kamera() -> void:
	Settings.kamera = (Settings.kamera + 1) % Kamera.NAMA.size()
	Settings.save_settings()
	Suara.main("klik", 0.5)
	hud.tandai_kamera(Kamera.NAMA[Settings.kamera])

## Papan kamera di atas laga yang dijeda: perubahan langsung terlihat di lapangan.
func _atur_kamera() -> void:
	if papan == null:
		return
	_buka_atur()
	var p := PanelKamera.new()
	_lapis_atur.add_child(p)
	p.position = Vector2(24, 100)
	p.berubah.connect(func() -> void:
		if get_tree().paused:
			_serong = Kamera.serong(attack_sign(timku))
			_update_camera(3.0))
	p.selesai.connect(_tutup_atur)

func _atur_taktik() -> void:
	if papan == null:
		return
	_buka_atur()
	var p := PapanTaktik.new()
	p.isi = Taktik.untuk(teams[0])
	var lima: Array = semua.filter(func(x) -> bool: return x.team == 0)
	p.nama = lima.map(func(x) -> String: return x.nama)
	p.nomor = lima.map(no_punggung)
	p.warna = teams[0]["jersey"]
	p.tombol_selesai = true
	_lapis_atur.add_child(p)
	p.reset_size()
	p.position = Vector2((get_viewport().get_visible_rect().size.x - p.get_combined_minimum_size().x) * 0.5, 110)
	p.berubah.connect(func(isi: Dictionary) -> void:
		ganti_taktik(0, isi)
		Data.tim["taktik"] = isi.duplicate()
		Data.simpan())
	p.selesai.connect(_tutup_atur)

## Menggeser dan mengubah ukuran tombol langsung di atas laga ini.
func _atur_tombol() -> void:
	if papan == null:
		return
	_buka_atur()
	hud.menata = true
	var t := TataTombol.new()
	_lapis_atur.add_child(t)
	t.selesai.connect(_tutup_atur)

func _buka_atur() -> void:
	hud.visible = true
	papan.visible = false
	_lapis_atur = CanvasLayer.new()
	_lapis_atur.layer = 20
	_lapis_atur.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_lapis_atur)

func _tutup_atur() -> void:
	if _lapis_atur != null:
		_lapis_atur.queue_free()
	_lapis_atur = null
	hud.menata = false
	if papan != null:
		papan.visible = true
		hud.visible = false

func _exit_tree() -> void:
	Settings.save_settings()
	# Mulai ulang membuat laga baru di frame yang sama, sedangkan laga lama baru
	# dibebaskan di akhir frame. Bila laga baru sudah mengambil alih, keluarnya
	# laga lama tidak boleh menimpa tempo dan keadaan laganya. Tanpa laga
	# pengganti (keluar ke menu) pengembalian ke normal di bawah tetap jalan.
	if _generasi != 0 and _generasi != _generasi_tempo:
		return
	if _generasi != 0:
		_generasi_tempo += 1      # timer gerak lambat yang masih menunggu tidak berlaku lagi
	Mabar.siaran = false
	Laporan.simpan()
	Lancar.menu(get_viewport())
	Settings.pasang_fps(false)
	if not auto:
		Engine.time_scale = 1.0
	Suara.sorak_latar(0.0)

func _restart() -> void:
	get_tree().paused = false
	keluar.emit("ulang")

func _lanjut() -> void:
	get_tree().paused = false
	keluar.emit("lanjut")

func _quit() -> void:
	get_tree().paused = false
	keluar.emit("lanjut" if cfg.has("coba") else "menu")
