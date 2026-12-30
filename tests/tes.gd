extends Node
## Tes tanpa layar di GitHub Actions: semua layar menu, laga karier otomatis, adu penalti,
## tanding cepat, dan ketiga latihan. Kesalahan skrip membuat langkah CI gagal.

const App = preload("res://scripts/main.gd")
const Match = preload("res://scripts/match.gd")

var _app = null
var _frames := 0
var _stage := 0
var _forced := false

func _m():
	return _app._match

func _ready() -> void:
	# besar langkah fisika ikut dikalikan time_scale; tick dinaikkan supaya tetap 1/60 detik
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	Settings.half_minutes = 2
	_app = App.new()
	add_child(_app)
	await get_tree().create_timer(0.3).timeout
	if not await _tes_mode_awal():
		return
	# semua layar dengan semua tabnya
	for l in [["karier", 4], ["mabar", 1], ["latihan", 5], ["tim", 7], ["orang", 5], ["transfer", 4], ["toko", 3], ["lemari", 4], ["atur", 1], ["grafis", 1], ["kontrol", 1], ["beranda", 1]]:
		for i in l[1]:
			if l[1] > 1:
				App.LAYAR[l[0]].set("_bab" if l[0] == "orang" else "_kini", i)
			_app.show_screen(l[0])
			await get_tree().process_frame
			await get_tree().process_frame
			if _app._last_screen != l[0] or _app._screen.get_child_count() == 0:
				_gagal("layar %s tab %d kosong" % [l[0], i])
				return
		print("TES: layar ", l[0], " ", l[1], " tab")
	_app.buka_vs("bebas")
	await get_tree().process_frame
	print("TES: koin awal ", Data.koin, " tingkat ", Data.karier["tingkat"], " fase ", Data.karier["fase"])
	if not await _tes_tempo():
		return
	if not _tes_data() or not _tes_jenjang():
		return
	# simpanan putaran lalu bisa berisi karier yang sudah tamat; selalu mulai dari piala baru
	Data.mulai_karier(1)
	_app._main_karier({"auto": true})
	if _m() == null:
		_gagal("laga karier tidak dimulai")
		return
	print("TES: laga karier otomatis dimulai di ", _m().cfg.get("lapangan"))

## Pilihan awal: Offline langsung beranda tanpa akun, Online wajib
## masuk akun, sesi tersimpan memilih Online langsung beranda.
func _tes_mode_awal() -> bool:
	var username_lama := Online.username
	var token_lama := Online._token
	Data.awal_selesai = true      # pemain lama: tidak diarahkan onboarding lagi
	Online.username = ""
	Online._token = ""
	_app.mode = ""
	_app.show_screen("awal")
	if _app._last_screen != "awal":
		_gagal("layar pertama bukan pilihan Offline atau Online")
		return false
	_app.pilih_offline()
	if _app.mode != "offline" or _app._last_screen != "beranda":
		_gagal("Mode Offline tidak langsung beranda")
		return false
	_app.mode = ""
	_app.show_screen("awal")
	_app.pilih_online()
	if _app.mode != "online" or _app._last_screen != "akun":
		_gagal("Mode Online belum masuk tidak diarahkan ke login")
		return false
	_app.show_screen("beranda")
	if _app._last_screen != "akun":
		_gagal("Mode Online belum masuk bisa lolos ke beranda")
		return false
	Online.username = "pemain_uji"
	Online._token = "sesi-uji"
	_app.mode = ""
	_app.show_screen("awal")
	_app.pilih_online()
	if _app._last_screen != "beranda":
		_gagal("sesi tersimpan memilih Online tidak langsung beranda")
		return false
	Online.username = username_lama
	Online._token = token_lama
	_app.pilih_offline()
	# Pemain baru: sesudah memilih mode diarahkan buat tim dan pemain dulu.
	Data.awal_selesai = false
	_app.mode = ""
	_app.show_screen("awal")
	_app.pilih_offline()
	if _app._last_screen != "mulai":
		_gagal("pemain baru tidak diarahkan onboarding buat tim dan pemain")
		return false
	_app.start_match({"mode": "laga", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.tim)]})
	if _app._match != null or _app._last_screen != "mulai":
		_gagal("laga bisa dimulai sebelum buat tim dan pemain")
		return false
	var Mulai = App.LAYAR["mulai"]
	Mulai._langkah = 0
	Mulai._tim = Data.tim.duplicate(true)
	Mulai._tim["nama"] = "Anjing FC"
	Mulai._pemain = {"nama": "Rangga", "nomor": 10, "posisi": 4, "tampil": {"muka": 4, "kulit": 4, "rambut": 1}}
	if Mulai.selesaikan() or not Data.nama_ditolak("4nj1ng") or Data.nama_ditolak("Garuda Muda"):
		_gagal("saringan nama onboarding tidak menolak kata kasar")
		return false
	Mulai._tim["nama"] = "Garuda Gang"
	if not Mulai.selesaikan() or not Data.awal_selesai or String(Data.tim["nama"]) != "Garuda Gang" \
			or not preload("res://scripts/legenda.gd").ada() \
			or String(Data.tim["pemain"][4]["nama"]) != "Rangga":
		_gagal("onboarding tidak menyimpan tim dan pemain")
		return false
	# "Belajar main dulu" di akhir onboarding: tutorial, lalu pulang ke beranda
	_app._main_latihan("tutorial", {"kembali": "beranda"})
	if _app._match == null or _app._match.mode != "tutorial":
		_gagal("belajar main dari onboarding tidak mulai")
		return false
	_app._on_keluar("lanjut")
	if _app._last_screen != "beranda":
		_gagal("selesai belajar main tidak ke beranda")
		return false
	_app.show_screen("beranda")
	if _app._last_screen != "beranda":
		_gagal("sesudah onboarding tidak langsung beranda")
		return false
	# Kembali menutup lapis dulu: panel kelompok, panel chat, dan modal
	# tanya tertutup di beranda, bukan meninggalkan layar di belakangnya.
	App.LAYAR["beranda"].kelompok = "main"
	_app.show_screen("beranda")
	_app._mundur()
	if _app._last_screen != "beranda" or String(App.LAYAR["beranda"].kelompok) != "":
		_gagal("kembali tidak menutup panel kelompok beranda")
		return false
	Chat._foto = true
	Chat.buka()
	_app._mundur()
	Chat._foto = false
	if _app._last_screen != "beranda" or Chat.terbuka:
		_gagal("kembali tidak menutup panel chat di beranda")
		return false
	_app._screen.get_children().filter(func(c: Node) -> bool: return c.has_method("tanya"))[0].tanya("Beli?", "Koin berkurang.", "Beli", Callable())
	_app._mundur()
	await _app.get_tree().process_frame
	if _app._last_screen != "beranda" or _app._lapis_atas() != null:
		_gagal("kembali tidak membatalkan modal tanya di beranda")
		return false
	# Pindah layar membatalkan antre lawan: tidak ada antrean hantu di
	# server yang mempertemukan lawan dengan pemain yang sudah pergi.
	_app._mabar["antre"] = "seru"
	_app._mabar["sibuk"] = true
	var gen_antre := int(_app._mabar["antre_gen"])
	_app.show_screen("beranda")
	if String(_app._mabar["antre"]) != "" or bool(_app._mabar["sibuk"]) \
			or int(_app._mabar["antre_gen"]) != gen_antre + 1:
		_gagal("pindah layar tidak membatalkan antre lawan")
		return false
	# Draf onboarding dan karier milik akun lama tidak terbawa akun baru.
	Mulai._tim = {"nama": "Tim Akun Lama"}
	Mulai._pemain = {"nama": "Pemain Lama"}
	Mulai._langkah = 2
	Mulai._pemilik_draf = "akun_lama"
	Online.username = "akun_baru"
	Mulai._siapkan_draf()
	var LegendaBaru = preload("res://scripts/layar/legenda_baru.gd")
	LegendaBaru._draf = {"nama": "Pemain Lama"}
	LegendaBaru._pemilik_draf = "akun_lama"
	LegendaBaru._cek_pemilik()
	Online.username = username_lama
	Mulai._pemilik_draf = username_lama
	LegendaBaru._pemilik_draf = username_lama
	if String(Mulai._tim.get("nama", "")) == "Tim Akun Lama" or int(Mulai._langkah) != 0 \
			or not LegendaBaru._draf.is_empty():
		_gagal("draf akun lama terbawa ke akun baru")
		return false
	# Kartu beranda membuka tab yang dijanjikan, bukan tab terakhir.
	_app.buka_tab("toko", 1)
	if _app._last_screen != "toko" or int(App.LAYAR["toko"]._kini) != 1:
		_gagal("kartu Perlengkapan tidak membuka tab Perlengkapan")
		return false
	_app.show_screen("beranda")
	Data.awal_selesai = true      # onboarding barusan selesai, layar berikutnya tidak diarahkan ulang
	print("TES: pilihan awal Offline langsung beranda, Online wajib masuk, sesi tersimpan langsung lanjut, pemain baru onboarding dulu")
	return true

## Kecepatan permainan ala PES: pengali tiap tingkat, jam laga tetap normal, mabar dipaksa normal.
func _tes_tempo() -> bool:
	var harap := [0.7, 0.85, 1.0, 1.15, 1.3]
	for i in 5:
		Settings.kecepatan = i - 2
		if not is_equal_approx(Settings.tempo(), harap[i]):
			_gagal("tempo tingkat %d salah: %f" % [i - 2, Settings.tempo()])
			return false
	Settings.kecepatan = 2
	var m = Match.new()
	if not is_equal_approx(m._tempo_dasar(), 1.3):
		_gagal("tempo dasar laga biasa bukan pilihan pemain")
		return false
	m.jar = "tuan"
	if m._tempo_dasar() != 1.0:
		_gagal("tempo mabar tidak dipaksa normal")
		return false
	m.jar = ""
	m._tempo = 1.3
	m.clock = 180.0
	# dt fisika 1,3 detik pada tempo +2 adalah satu detik jam laga
	if m._kurangi_jam(1.3) or not is_equal_approx(m.clock, 179.0):
		_gagal("jam laga ikut berubah tempo: %f" % m.clock)
		return false
	m.free()
	# Mulai ulang: laga lama dibebaskan di akhir frame, sesudah laga baru memasang
	# temponya. Keluarnya laga lama tidak boleh mengembalikan tempo ke normal, dan
	# jam laga baru tetap berjalan normal. Keluar ke menu tetap kembali normal.
	for tingkat in [-2, 2]:
		Settings.kecepatan = tingkat
		var tempo := Settings.tempo()
		_app.start_match({"mode": "laga", "langsung": true, "lapangan": "gang"})
		var lama = _m()
		if lama == null or not is_equal_approx(Engine.time_scale, tempo):
			_gagal("tempo laga tingkat %d tidak terpasang: %f" % [tingkat, Engine.time_scale])
			return false
		lama._restart()
		var baru = _m()
		if baru == null or baru == lama:
			_gagal("mulai ulang tingkat %d tidak membuat laga baru" % tingkat)
			return false
		await get_tree().process_frame
		await get_tree().process_frame
		baru.clock = 180.0
		if not is_equal_approx(Engine.time_scale, tempo) or not is_equal_approx(baru._tempo, tempo) or baru._kurangi_jam(tempo) or not is_equal_approx(baru.clock, 179.0):
			_gagal("mulai ulang tingkat %d: time_scale %f, tempo %f, jam %f" % [tingkat, Engine.time_scale, baru._tempo, baru.clock])
			return false
		_app.show_screen("beranda")
		await get_tree().process_frame
		await get_tree().process_frame
		if _app._match != null or Engine.time_scale != 1.0:
			_gagal("keluar ke menu tingkat %d: time_scale %f" % [tingkat, Engine.time_scale])
			return false
	# Gerak lambat sesudah gol, lalu keluar sebelum timer pemulihnya bunyi:
	# tempo menu tidak boleh ditimpa lambda laga yang sudah dibebaskan.
	Settings.kecepatan = 2
	_app.start_match({"mode": "laga", "langsung": true, "lapangan": "gang"})
	_m()._lambat(0.35, 0.45)
	if not is_equal_approx(Engine.time_scale, Settings.tempo() * 0.35):
		_gagal("gerak lambat tidak terpasang: %f" % Engine.time_scale)
		return false
	_app.show_screen("beranda")
	await get_tree().create_timer(0.6, true, false, true).timeout
	if _app._match != null or Engine.time_scale != 1.0:
		_gagal("timer gerak lambat menimpa tempo menu: %f" % Engine.time_scale)
		return false
	# Sama untuk mulai ulang: timer laga lama tidak menimpa tempo laga baru.
	_app.start_match({"mode": "laga", "langsung": true, "lapangan": "gang"})
	_m()._lambat(0.35, 0.45)
	_m()._restart()
	await get_tree().create_timer(0.6, true, false, true).timeout
	if _m() == null or not is_equal_approx(Engine.time_scale, Settings.tempo()):
		_gagal("timer gerak lambat laga lama menimpa laga baru: %f" % Engine.time_scale)
		return false
	_app.show_screen("beranda")
	await get_tree().process_frame
	Settings.kecepatan = 0
	Settings.save_settings()
	Engine.time_scale = 3.0      # kecepatan tes ini sendiri, lihat _ready
	print("TES: tempo -2 sampai +2 benar, jam laga normal, mabar normal, mulai ulang menjaga tempo")
	return true

## Latihan tim dan gaya lawan: aturan yang tidak terlihat dari jalannya laga.
func _tes_data() -> bool:
	var koin: int = Data.koin
	var latih = Data.tim.get("latih", {}).duplicate()
	Data.tim["latih"] = {}
	Data.koin = 100
	if Data.beli_latih("lari"):
		_gagal("latihan terbeli padahal koin kurang")
		return false
	Data.koin = 100000
	for i in Data.LATIH_MAKS:
		var harga: int = Data.harga_latih("lari")
		var awal: int = Data.koin
		if not Data.beli_latih("lari") or awal - Data.koin != harga:
			_gagal("harga latihan tidak terpotong benar di tingkat %d" % i)
			return false
	if Data.beli_latih("lari") or Data.tingkat_latih("lari") != Data.LATIH_MAKS:
		_gagal("latihan melewati tingkat tertinggi")
		return false
	Data.tim["latih"] = latih
	Data.koin = koin
	for t in Data.karier["tim"]:
		if String(t["id"]) != "kamu" and not Data.GAYA.has(t.get("gaya", "")):
			_gagal("lawan karier tanpa gaya main: %s" % t["nama"])
			return false
	print("TES: latihan tim dan gaya lawan benar")
	return true

## Level, jurus, dan bintang tantangan.
func _tes_jenjang() -> bool:
	var J = Data.Jenjang
	var simpanan := [Data.level, Data.xp, Data.koin, Data.jurus, Data.bintang]
	Data.level = 1
	Data.xp = 0
	Data.koin = 0
	Data.jurus = []
	Data.bintang = {}
	var salah := ""
	if Data.pasang_jurus("kilat"):
		salah = "jurus terpasang sebelum terbuka"
	var r: Dictionary = Data.tambah_xp(J.butuh(1) + J.butuh(2) + 7)
	if Data.level != 3 or Data.xp != 7 or Data.koin != J.hadiah_level(2) + J.hadiah_level(3) or r["terbuka"].is_empty():
		salah = "naik dua level sekaligus salah: level %d xp %d koin %d" % [Data.level, Data.xp, Data.koin]
	if not Data.pasang_jurus("kilat") or Data.pasang_jurus("warga") or Data.jurus != ["kilat"]:
		salah = "petak jurus tidak membatasi"
	Data.tambah_xp(10000000)
	if Data.level != J.LEVEL_MAKS or Data.isi_level() > 1.0:
		salah = "level melewati batas"
	if Data.babak_terbuka(1):
		salah = "babak 2 terbuka sebelum babak 1 lulus"
	# babak 1: cetak 1 gol, menang, cetak 3 gol
	var st := {"gol": 1}
	if J.nilai(0, [1, 0], st) != [true, true, false] or J.nilai(0, [0, 0], {"gol": 0}) != [false, false, false] or J.nilai(0, [1, 2], st) != [true, false, false]:
		salah = "nilai bintang babak 1 salah"
	# babak 7 dimulai 1-0: tiap bintang berdiri sendiri, seri pun bintang rebutnya tetap dapat
	if J.nilai(6, [1, 1], {"rebut": 9}) != [false, false, true] or J.nilai(6, [1, 0], {"rebut": 9}) != [true, true, true] or J.nilai(0, [1, 0], {"gol": 0}) != [false, true, false]:
		salah = "nilai bintang babak 7 salah"
	Data.koin = 0
	var h1: int = Data.hasil_babak(0, [true, true, false])
	var h2: int = Data.hasil_babak(0, [true, false, false])
	var h3: int = Data.hasil_babak(0, [true, true, true])
	if h1 != 2 * J.hadiah_bintang(0) or h2 != 0 or h3 != J.hadiah_bintang(0) or Data.bintang_babak(0) != 3 or not Data.babak_terbuka(1):
		salah = "hadiah bintang salah: %d %d %d" % [h1, h2, h3]
	# identitas bintang: babak 2 dapat bintang ketiga saja dulu, lalu bintang
	# pertama di laga berikutnya; keduanya menumpuk, yang kedua tetap kosong,
	# babak berikutnya terbuka dari bintang ketiga saja, dan mengulang syarat
	# yang sudah dimiliki tidak membayar koin lagi
	var k1: int = Data.hasil_babak(1, [false, false, true])
	var buka_dari_ketiga := Data.babak_terbuka(2)
	var k2: int = Data.hasil_babak(1, [true, false, false])
	var k3: int = Data.hasil_babak(1, [true, false, true])
	if k1 != J.hadiah_bintang(1) or k2 != J.hadiah_bintang(1) or k3 != 0 or not buka_dari_ketiga \
			or Data.mask_bintang(1) != 0b101 or not Data.bintang_ke(1, 0) or Data.bintang_ke(1, 1) \
			or not Data.bintang_ke(1, 2) or Data.bintang_babak(1) != 2 or Data.total_bintang() != 5 \
			or Data.koin != 3 * J.hadiah_bintang(0) + 2 * J.hadiah_bintang(1):
		salah = "bintang ketiga lalu pertama tidak menumpuk: koin %d %d %d mask %d total %d" % [k1, k2, k3, Data.mask_bintang(1), Data.total_bintang()]
	for b in J.BABAK:
		for s in b["syarat"]:
			if J.teks(s) == "" or not Data.GAYA.has(b["gaya"]):
				salah = "babak %s tidak lengkap" % b["nama"]
	# bertahan setelah disimpan dan dimuat ulang
	Data.jurus = ["kilat"]
	Data.simpan()
	Data.level = 1
	Data.jurus = []
	Data.bintang = {}
	Data.muat()
	if Data.level != J.LEVEL_MAKS or Data.jurus != ["kilat"] or Data.bintang_babak(0) != 3 \
			or Data.mask_bintang(1) != 0b101 or not Data.bintang_ke(1, 2) or Data.bintang_ke(1, 1):
		salah = "level, jurus, atau identitas bintang hilang setelah disimpan: mask babak 2 %d" % Data.mask_bintang(1)
	Data.level = simpanan[0]
	Data.xp = simpanan[1]
	Data.koin = simpanan[2]
	Data.jurus = simpanan[3]
	Data.bintang = simpanan[4]
	if salah != "":
		_gagal(salah)
		return false
	print("TES: level, jurus, dan bintang benar")
	return true

## Meter penuh: tembakan kuat berikutnya harus jadi tendangan geledek dan meter kembali kosong.
var _geledek_tahap := 0
func _tes_geledek(m) -> void:
	if _geledek_tahap == 0 and m.state == "play" and m.ball.holder != null and m.ball.holder.team == 0 and m.ball.holder.role != 0 and not m.ball.holder.siap:
		m.semangat[0] = 1.0
		m.shoot(m.ball.holder, 0.9, 0.0, true)
		_geledek_tahap = 1
		if m.semangat[0] != 0.0:
			_gagal("meter semangat tidak kosong setelah geledek")
	elif _geledek_tahap == 1 and m._last_kind == "geledek":
		_geledek_tahap = 2
		print("TES: tendangan geledek ", m._last_kick)

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _app == null or _app._match == null:
		return
	var m = _m()
	match _stage:
		0:
			if m.state == "end":
				print("TES: karier skor ", m.score, " babak ", m.half, " koin ", Data.koin, " fase ", Data.karier["fase"])
				for g in m.log_goals:
					print("TES: ", g)
				m._lanjut()
				_app._main_karier({"auto": true, "gugur": true})
				_stage = 1
				_frames = 0
			elif _frames > 30000:
				_gagal("laga karier tidak selesai, keadaan " + str(m.state))
		1:
			# paksa skor seri di akhir untuk menguji adu penalti
			if not _forced and _frames > 200 and m.state == "play":
				_forced = true
				m.score = [1, 1]
				m.half = 2
				m.clock = 0.5
			if m.state == "end":
				print("TES: laga 2 skor ", m.score, " penalti ", m.pen, " tendangan ", m.pen_kicks, " fase ", Data.karier["fase"])
				_app.show_screen("karier")
				_app.start_match({"mode": "laga", "auto": true, "babak_detik": 30.0, "lapangan": "gor", "hasil_cb": _app._hasil_cepat})
				_stage = 2
				_frames = 0
			elif _frames > 40000:
				_gagal("adu penalti tidak selesai, keadaan " + str(m.state))
		2:
			_tes_geledek(m)
			if m.state == "end":
				if _geledek_tahap == 0:
					_gagal("tendangan geledek tidak pernah sempat dicoba")
					return
				print("TES: tanding cepat skor ", m.score, " koin ", Data.koin)
				Data.bintang = {}
				Data.xp = 0
				_app._main_babak(5, {"auto": true, "babak_detik": 25.0})
				if m == _app._match or _m().score != [0, 1]:
					_gagal("babak 6 tidak dimulai dengan skor 0-1")
					return
				_stage = 7
				_frames = 0
			elif _frames > 20000:
				_gagal("tanding cepat tidak selesai")
		7:
			if m.state == "end":
				if m.half != 1 or Data.level * 100000 + Data.xp <= 100000:
					_gagal("babak tantangan tidak selesai dalam satu paruh atau tanpa XP")
					return
				print("TES: tantangan skor ", m.score, " bintang ", Data.bintang, " level ", Data.level, " xp ", Data.xp)
				m._lanjut()
				if _app._last_screen != "latihan":
					_gagal("lanjut dari tantangan tidak kembali ke layarnya")
					return
				_app._main_latihan("tembak", {"auto": true})
				_stage = 3
				_frames = 0
			elif _frames > 15000:
				_gagal("babak tantangan tidak selesai")
		3:
			if _frames % 240 == 120 and m.state != "end":
				m._on_press("tendang")
				m.charge = 0.8
				m._on_release("tendang", 0.6)
			if m.state == "end":
				print("TES: latihan tembak skor ", m.drill_score, " tembakan ", m.shots, " rekor ", Data.rekor)
				_app._main_latihan("penalti", {"auto": true})
				_stage = 4
				_frames = 0
			elif _frames > 12000:
				_gagal("latihan tembak tidak selesai, keadaan " + str(m.state))
		4:
			if _frames % 240 == 120 and m.state != "end":
				m._on_press("tendang")
				m.charge = 0.7
				m._on_release("tendang", 0.6)
			if m.state == "end":
				print("TES: latihan penalti skor ", m.drill_score, " tembakan ", m.shots)
				_app._main_latihan("rondo")
				_stage = 5
				_frames = 0
			elif _frames > 12000:
				_gagal("latihan penalti tidak selesai, keadaan " + str(m.state))
		5:
			if _frames % 90 == 45 and m.state != "end":
				m._on_press("oper")
				m._on_release("oper", 0.1)
			if m.state == "end":
				print("TES: latihan oper skor ", m.drill_score, " misi ", Data.misi)
				m._quit()
				_stage = 6
				_frames = 0
			elif _frames > 12000:
				_gagal("latihan oper tidak selesai")

func _process(_dt: float) -> void:
	if _stage == 6 and _app._match == null and _app._screen != null:
		print("TES: kembali ke beranda, koin ", Data.koin)
		print("TES: SELESAI")
		get_tree().quit(0)

func _gagal(msg: String) -> void:
	push_error("TES GAGAL: " + msg)
	print("TES GAGAL: ", msg)
	get_tree().quit(1)
