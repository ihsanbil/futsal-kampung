extends Node3D
## Jelajah Kampung: jalan-jalan dari rumahmu ke lapangan gang, menyapa warga, main bola dengan anak-anak, dan menerima tantangan.
## Laganya match.gd yang biasa, dimainkan di lapangan yang sama tanpa layar muat (cfg "dunia").
## Bagi player.gd dan ball.gd, simpul ini berperan sebagai laganya: state, ball, team_players, dan seterusnya.

signal keluar(tujuan: String)

const Pemain = preload("res://scripts/player.gd")
const Tetangga = preload("res://scripts/tetangga.gd")
const Bola = preload("res://scripts/ball.gd")
const Lapangan = preload("res://scripts/field.gd")
const Kampung = preload("res://scripts/kampung.gd")
const Bayang = preload("res://scripts/bayang.gd")
const Lancar = preload("res://scripts/lancar.gd")
const Legenda = preload("res://scripts/legenda.gd")
const Skuad = preload("res://scripts/skuad.gd")
const Hud = preload("res://scripts/hud_jelajah.gd")
const Laga = preload("res://scripts/match.gd")

const JAUH_KAMERA := 3.7
const TINGGI_KAMERA := 1.55
const HADIAH_PERTAMA := 60
const HADIAH := 20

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
var orang := []                 # tetangga.gd
var pengejar = null             # anak yang sedang mengejar bola
var hud
var cam: Camera3D
var waktu := 0.0
var laga = null
var ngobrol = null              # yang sedang diajak bicara
var pilihan := []               # [tulisan, perintah] di papan obrolan
var _teks := ""
var _kampung: Node3D
var _lapis: CanvasLayer
var _lancar
var _bayang = null
var _putar := 0.0               # arah kamera
var _angguk := 0.10
var _bebas_t := 0.0             # detik sejak kamera digeser sendiri
var _titik := Vector3.ZERO
var _jauh := JAUH_KAMERA
var _ancang := -1.0             # tombol bola ditahan
var _tendang_t := -1.0
var _tendang := {}
var _jeda_ambil := 0.0
var _r := RandomNumberGenerator.new()
var _sapa_global := 0.0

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
	Lapangan.build(self, Settings.quality, "gang", true)
	_kampung = Kampung.bangun(self)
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
	me = Pemain.new()
	add_child(me)
	me.setup(self, 0, 4, Pemain.Rupa.seragam(tim, nomor), _benih())
	me.set_nama(namaku(), int(tim["pemain"][nomor].get("nomor", 10)))
	me.batas = Vector2(200, 200)
	me.collision_mask = Kampung.LAPIS
	semua = [me]
	team_players = [[me], []]
	me.taruh(Kampung.RUMAH, Vector3.RIGHT)
	ball.place(Kampung.RUMAH + Vector3(2.2, 0, 0.5))
	_isi_warga()
	if Bayang.perlu():
		_bayang = Bayang.new()
		add_child(_bayang)
		_bayang.siapkan([me.model] + orang.map(func(p) -> Node3D: return p.model), ball, "gang")
		_bayang.custom_aabb = AABB(Vector3(-90, -1, -40), Vector3(120, 4, 80))
	_lancar = Lancar.new(get_viewport())
	_lancar.pasang.call_deferred()
	_lapis = CanvasLayer.new()
	_lapis.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_lapis)
	hud = Hud.new()
	_lapis.add_child(hud)
	hud.game = self
	hud.aksi_tekan.connect(_tekan)
	hud.aksi_lepas.connect(_lepas)
	hud.jeda_ditekan.connect(toggle_pause)
	_putar = -PI * 0.5
	_titik = me.global_position + Vector3(0, TINGGI_KAMERA, 0)
	_kamera(100.0)
	Suara.musik("")
	hud.pesan("Rumahmu", "Lapangan ada di ujung gang")
	tree_exiting.connect(_bereskan)

func _bereskan() -> void:
	Engine.time_scale = 1.0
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
		{"nama": "Bu Tini", "jenis": "tetangga", "di": Vector3(-48.0, 0, 5.3), "arah": Vector3(0.4, 0, 1), "benih": 6, "teman": 2,
			"baju": {"tudung": true, "rok": true, "kerudung": Warga_SETELAN[1][0], "baju": Warga_SETELAN[1][1], "celana": Warga_SETELAN[1][2]},
			"sapaan": ["Eh, %s! Mau ke lapangan?" % nm, "Hati-hati bolanya, ya."],
			"obrolan": ["Jangan pulang magrib, ya. Nanti dicari ibumu.", "Si Ujang dari tadi di lapangan. Katanya cari lawan.", "Dulu bapakmu juga jago main bola di sini."]},
		{"nama": "Bu Ratna", "jenis": "tetangga", "di": Vector3(-46.9, 0, 5.5), "arah": Vector3(-0.4, 0, 1), "benih": 15, "teman": 1,
			"baju": {"tudung": true, "kerudung": Warga_SETELAN[4][0], "baju": Warga_SETELAN[4][1], "celana": Warga_SETELAN[4][2]},
			"sapaan": ["Sore, %s!" % nm, "Wah, rajin latihan ya."],
			"obrolan": ["Anakku yang pakai seragam SD itu minta diajari menendang, lho.", "Menang nanti, ibu traktir es teh.", "Suara bolanya sampai ke dapur, untung tidak kena kaca."]},
		{"nama": "Pak Haji Darmo", "jenis": "tetangga", "di": Vector3(-59.6, 0, 9.3), "arah": Vector3(0.2, 0, -1), "benih": 22,
			"baju": {"tua": true, "lengan": true, "baju": Color("e9e4d8"), "celana": Color("3f4a3c"), "motif": 0, "badan": 0, "rambut": 0},
			"sapaan": ["Mau latihan lagi, Nak?", "Sore yang bagus buat main bola."],
			"obrolan": ["Main bola itu pakai kepala, Nak. Kakinya tinggal ikut.", "Dulu lapangan itu tanah. Sekarang sudah disemen warga, patungan.", "Kalau capek, duduk dulu. Badan juga perlu istirahat."]},
		{"nama": "Kang Asep", "jenis": "jalan", "di": Vector3(-36.0, 0, 7.8), "arah": Vector3(-1, 0, 0), "benih": 31,
			"rute": [Vector3(-36.0, 0, 8.0), Vector3(-44.0, 0, 7.6), Vector3(-57.0, 0, 6.3), Vector3(-62.0, 0, 5.6), Vector3(-52.0, 0, 6.0), Vector3(-39.0, 0, 6.2)],
			"baju": {"baju": Color("c9793a"), "aksen": Color("7a3f1c"), "motif": 7, "celana": Color("33456a"), "badan": 0, "rambut": 9},
			"sapaan": ["Oi, %s!" % nm, "Mau ke mana?", "Bolanya bagus tuh!"],
			"obrolan": ["Saya mah keliling saja, biar sehat.", "Kemarin Ujang menang lagi. Kamu dong yang lawan.", "Tendang ke tembok gambar itu, pantulannya enak."]},
		{"nama": "Dodo", "jenis": "anak", "di": Vector3(-42.0, 0, 7.2), "arah": Vector3(1, 0, 0), "benih": 4,
			"baju": {"anak": true, "pendek": true, "baju": Color("e0a02c"), "aksen": Color("1f3f6e"), "motif": 4, "celana": Color("2b3a5c"), "rambut": 1, "tinggi": 0.71}},
		{"nama": "Rian", "jenis": "anak", "di": Vector3(-43.4, 0, 6.6), "arah": Vector3(1, 0, 0), "benih": 9,
			"baju": {"anak": true, "pendek": true, "baju": Color("e9e7e1"), "celana": Color("a81f26"), "rambut": 3, "tinggi": 0.76}},
		{"nama": "Sari", "jenis": "anak", "di": Vector3(-41.2, 0, 6.2), "arah": Vector3(1, 0, 0), "benih": 12,
			"baju": {"anak": true, "wanita": true, "pendek": true, "baju": Color("d9748c"), "aksen": Color("f4e3d3"), "motif": 1, "celana": Color("3a2a55"), "rambut": 8, "tinggi": 0.73}},
	]
	for o in daftar:
		var p = Tetangga.new()
		add_child(p)
		p.siap_warga(self, o["baju"], int(o["benih"]))
		p.nama = o["nama"]
		p.jenis = o["jenis"]
		p.rumah = o["di"]
		p.arah_rumah = (o["arah"] as Vector3).normalized()
		p.rute = o.get("rute", [])
		p.sapaan = o.get("sapaan", ["Bang %s!" % nm, "Ayo main, Bang!", "Oper sini, Bang!"])
		p.obrolan = o.get("obrolan", ["Bang, ajari aku menendang kencang!", "Kalau sudah besar aku mau jadi kiper.", "Ayo, Bang, oper-operan!"])
		p.taruh(p.rumah, p.arah_rumah)
		orang.append(p)
	for i in daftar.size():
		if daftar[i].has("teman"):
			orang[i].teman = orang[int(daftar[i]["teman"])]

const Warga_SETELAN := preload("res://scripts/warga.gd").SETELAN

# ---- pertanyaan dari tetangga.gd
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
	for q in orang + [me]:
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
	Suara.main("sentuh", 0.7, _r.randf_range(0.95, 1.08), ball.global_position)
	if me.sentuhan >= 5:
		hud.angka = me.sentuhan
		hud.angka_t = 1.4

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ------------------------------------------------------------------ tiap langkah
func _physics_process(dt: float) -> void:
	if laga != null:
		return
	waktu += dt
	_sapa_global = maxf(0.0, _sapa_global - dt)
	_jeda_ambil = maxf(0.0, _jeda_ambil - dt)
	_aku(dt)
	_atur_pengejar()
	for p in orang:
		if p.visible:
			p.langkah_warga(dt)
	_senggol()
	if ball.global_position.y < -2.0 or absf(ball.global_position.x) > 90.0 or absf(ball.global_position.z) > 40.0:
		_panggil_bola()

func _aku(dt: float) -> void:
	var v: Vector2 = hud.joy if ngobrol == null else Vector2.ZERO
	var maju := Vector3(-sin(_putar), 0, -cos(_putar))
	var kanan := Vector3(-maju.z, 0, maju.x)
	var arah := (kanan * v.x - maju * v.y).limit_length(1.0)
	me.move_dir = arah
	me.sprinting = hud.is_down("lari")
	me.base_speed = lerpf(2.0, 4.3, clampf(arah.length() * 1.15, 0.0, 1.0))      # stik didorong sedikit: jalan santai
	me.sprint_speed = 6.6
	if arah.length() > 0.05:
		me.move_dir = arah.normalized() * clampf(arah.length() * 1.3, 0.6, 1.0)
	me.stamina = 1.0
	if ngobrol != null:
		me.hadap = ngobrol.global_position
		me.tatap = ngobrol.kepala()
	else:
		me.tatap = null
		if ball.holder != me and me.global_position.distance_to(ball.global_position) > 6.0:
			var t = terdekat(6.0)
			me.tatap = t.kepala() if t != null else me.global_position + me.facing * 8.0 + Vector3(0, 1.4, 0)
	# mengambil bola yang lewat di kaki
	var j := flat_dist(me.global_position, ball.global_position)
	if ball.holder == null and _jeda_ambil <= 0.0 and me.kick_cool <= 0.0 and j < 0.8 and ball.global_position.y < 0.9 and ball.linear_velocity.length() < 13.0 and ngobrol == null:
		ball.holder = me
		ball.last_touch = me
		if ball.linear_velocity.length() > 4.0:
			me.aksi("kontrol")
			Suara.main("kontrol", 0.6, 1.0, me.global_position)
	if _tendang_t >= 0.0:
		_tendang_t -= dt
		if _tendang_t < 0.0:
			me.siap = false
			if ball.holder == me:
				ball.kick(_tendang["v"], me)
				_jeda_ambil = 0.45
				Suara.main("tendang" if _tendang["keras"] else "oper", 0.8, 1.0, me.global_position)
	if ball.holder == me and _ancang >= 0.0 and waktu - _ancang > 0.35 and hud.joy.length() < 0.15 and me.lintas == "" and not me.siap:
		me.mulai_juggling()

func _atur_pengejar() -> void:
	pengejar = null
	if ball.holder != null:
		return
	var dekat := 12.0
	for p in orang:
		if p.jenis != "anak" or not p.visible:
			continue
		var j := flat_dist(p.global_position, ball.global_position)
		if j < dekat:
			dekat = j
			pengejar = p
	# bola yang sedang kudatangi sendiri tidak direbut anak-anak
	if pengejar != null and flat_dist(me.global_position, ball.global_position) + 1.0 < dekat:
		pengejar = null

func _senggol() -> void:
	for p in orang:
		var j: Vector3 = me.global_position - p.global_position
		j.y = 0
		var n := j.length()
		if n < 0.62 and n > 0.01:
			me.sentak(j / n * (0.62 - n) * 0.6)
			p.sentak(-j / n * (0.62 - n) * 0.6)

## Warga terdekat yang bisa diajak bicara.
func terdekat(jarak := 2.4):
	var pilih = null
	for p in orang:
		var j := flat_dist(p.global_position, me.global_position)
		if j < jarak and p.visible:
			jarak = j
			pilih = p
	return pilih

func _panggil_bola() -> void:
	ball.place(me.global_position + me.facing * 1.0)
	Suara.main("sentuh", 0.8)

# ------------------------------------------------------------------ tombol
func _tekan(n: String) -> void:
	if laga != null or get_tree().paused:
		return
	if ngobrol != null:
		return
	match n:
		"bola":
			if ball.holder == me:
				_ancang = waktu
			elif flat_dist(me.global_position, ball.global_position) > 9.0:
				_panggil_bola()
		"bicara":
			var p = terdekat()
			if p != null:
				bicara_dengan(p)

func _lepas(n: String, _lama: float) -> void:
	if laga != null:
		return
	if n == "bola" and _ancang >= 0.0:
		var lama := waktu - _ancang
		_ancang = -1.0
		if me.lintas != "":
			me.selesai_juggling()
		elif ball.holder == me and not me.siap:
			tendang_bola(clampf(lama / 0.7, 0.0, 1.0))

func tendang_bola(kuat: float) -> void:
	var arah: Vector3 = me.move_dir if me.move_dir.length() > 0.2 else me.facing
	arah = arah.normalized()
	var keras := kuat > 0.45
	var laju := lerpf(8.5, 19.0, kuat)
	if not keras:      # umpan pelan dibantu ke anak yang ada di depan
		for p in orang:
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

# ------------------------------------------------------------------ mengobrol dan tantangan
func bicara_dengan(p) -> void:
	ngobrol = p
	p.diajak = true
	_ancang = -1.0
	me.siap = false
	_ucap(p.jawab(), [["Tantang main", "tantang"], ["Nanti dulu", "tutup"]] if p.jenis == "penantang" else [["Lanjut", "lanjut"], ["Dadah", "dadah"]])
	Suara.main("klik", 0.5)

func _ucap(t: String, pil: Array) -> void:
	_teks = t
	pilihan = pil
	ngobrol.kata(t, 3.2)
	hud.dialog(ngobrol.nama, t, pil)

func pilih(perintah: String) -> void:
	if ngobrol == null:
		return
	Suara.main("klik", 0.6)
	match perintah:
		"lanjut":
			_ucap(ngobrol.jawab(), pilihan)
		"tantang":
			var p = ngobrol
			selesai_bicara()
			p.kata("Sip, ayo ke lapangan!", 2.0)
			mulai_laga(p)
		_:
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

func menang_dari(nama: String) -> int:
	return int((Data.jelajah.get("menang", {}) as Dictionary).get(nama, 0))

## Anak gang sini: penantangnya jadi pivo, sisanya warga kampung.
func tim_gang(p) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 27
	var t: Dictionary = Skuad.lengkap(Data.lawan(1, 2, rng).duplicate(true))
	t["id"] = "gang27"
	t["nama"] = "Anak Gang 27"
	t["kode"] = "G27"
	t["jersey"] = "1f7a4d"
	t["celana"] = "16181d"
	t["kaos"] = "1f7a4d"
	t["kiper"] = "e8590c"
	t["pemain"][4]["nama"] = p.nama.trim_prefix("Bang ")
	t["pemain"][4]["wajah"] = p.benih
	t["kekuatan"] = 0.24 + 0.05 * mini(menang_dari(p.nama), 6)
	return Data.tim_laga(t)

func mulai_laga(p) -> void:
	state = "pindah"
	hud.gelap(func() -> void: _buka_laga(p))

func _buka_laga(p) -> void:
	_tampilkan_dunia(false)
	var cfg := {"mode": "laga", "lapangan": "gang", "dunia": true, "langsung": true, "babak_detik": 60.0, "judul": "Tantangan %s" % p.nama,
		"tim": [Data.tim_laga(Data.tim) if not Legenda.ada() else tim, tim_gang(p)], "hasil_cb": _hasil.bind(p)}
	laga = Laga.new(cfg)
	laga.keluar.connect(func(tujuan: String) -> void: _usai(tujuan, p))
	add_child(laga)
	state = "laga"

func _hasil(res: Dictionary, p) -> Dictionary:
	var s: Array = res["skor"]
	var menang: bool = int(s[0]) > int(s[1])
	var m: Dictionary = Data.jelajah.get("menang", {})
	var koin := 5
	if menang:
		koin = HADIAH_PERTAMA if menang_dari(p.nama) == 0 else HADIAH
		m[p.nama] = menang_dari(p.nama) + 1
		Data.jelajah["menang"] = m
		Data.catat("menang", 1)
	var st: Dictionary = res["stats"]
	for k in ["gol", "gol_jauh", "oper", "rebut", "juggling", "gaya", "salto"]:
		Data.catat(k, int(st.get(k, 0)))
	Data.koin += koin
	var xp := Data.tambah_xp(40 if menang else 15)
	Data.simpan()
	return {"judul": "Menang!" if menang else ("Kalah" if int(s[0]) < int(s[1]) else "Seri"), "baris": ["%s traktir %d koin" % [p.nama, koin] if menang else "Main lagi kapan saja"], "koin": koin, "xp": xp}

func _usai(tujuan: String, p) -> void:
	var skor: Array = laga.score.duplicate()
	var tuntas: bool = laga._ended
	get_tree().paused = false
	laga.queue_free()
	laga = null
	if tujuan == "ulang":
		_buka_laga.call_deferred(p)
		return
	_tampilkan_dunia(true)
	cam.current = true
	me.taruh(p.global_position + Vector3(-2.2, 0, -1.4), Vector3(1, 0, 0.5))
	ball.place(me.global_position + Vector3(0.7, 0, -0.3))
	_putar = atan2(-(p.global_position.x - me.global_position.x), -(p.global_position.z - me.global_position.z))
	_titik = me.global_position + Vector3(0, TINGGI_KAMERA, 0)
	state = "play"
	_kamera(100.0)
	hud.terang()
	Suara.musik("")
	Settings.pasang_fps(true)
	_lancar.pasang()
	if tuntas:
		p._sapa_t = 30.0
		if int(skor[0]) > int(skor[1]):
			p.kata("Mantap! Kamu jago juga.", 3.5)
			p.aksi("sorak", 1.6)
			for q in orang:
				if q.jenis == "anak":
					q.kata("Horeee!", 2.0)
		else:
			p.kata("Latihan lagi, terus balik ke sini!", 3.5)
			p.aksi("bangga", 1.8)

## Selama laga, warga dan gang disembunyikan; yang tampil penonton di pinggir lapangan.
func _tampilkan_dunia(ya: bool) -> void:
	for p in orang + [me]:
		p.visible = ya
		p.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
	ball.visible = ya
	ball.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
	ball.collision_layer = 4 if ya else 0
	ball.freeze = not ya
	if _bayang != null:
		_bayang.visible = ya
		_bayang.process_mode = Node.PROCESS_MODE_INHERIT if ya else Node.PROCESS_MODE_DISABLED
	hud.visible = ya
	hud.process_mode = Node.PROCESS_MODE_ALWAYS if ya else Node.PROCESS_MODE_DISABLED
	Kampung.tabrakan(_kampung, ya)
	Lapangan.tampil_penonton(not ya)

# ------------------------------------------------------------------ jeda
func toggle_pause() -> void:
	if laga != null:
		laga.toggle_pause()
		return
	if ngobrol != null:
		pilih("tutup")
		return
	if state != "play":
		return
	var p := not get_tree().paused
	get_tree().paused = p
	hud.papan_jeda(p)

func pulang() -> void:
	get_tree().paused = false
	Data.simpan()
	keluar.emit("menu")

# ------------------------------------------------------------------ gambar
func _process(dt: float) -> void:
	if laga != null:
		return
	_kamera(dt)
	_cek_tampak()
	_lancar.langkah(dt / maxf(0.05, Engine.time_scale))

func putar_kamera(d: Vector2) -> void:
	_putar = wrapf(_putar - d.x, -PI, PI)
	_angguk = clampf(_angguk + d.y, -0.25, 0.75)
	_bebas_t = 0.0

func _kamera(dt: float) -> void:
	_bebas_t += dt
	var p: Vector3 = me.get_global_transform_interpolated().origin if me.is_inside_tree() else me.position
	var laju: float = me.flat_speed()
	var jauh := JAUH_KAMERA + 0.5 * smoothstep(3.0, 6.5, laju)
	var ke := p + Vector3(0, TINGGI_KAMERA, 0)
	var putar := _putar
	if ngobrol != null:
		# dari balik bahu: keduanya terlihat
		var g: Vector3 = ngobrol.global_position - p
		putar = atan2(-g.x, -g.z) - 0.55
		ke = p + Vector3(g.x, 0, g.z) * 0.55 + Vector3(0, 1.38 if ngobrol.ukuran > 0.9 else 1.12, 0)
		jauh = 2.9
		_putar = lerp_angle(_putar, putar, 1.0 - exp(-dt * 4.0))
		_angguk = lerpf(_angguk, 0.06, 1.0 - exp(-dt * 4.0))
	elif _bebas_t > 1.1 and laju > 0.8:
		# kamera menyusul ke belakang badan; kalau berjalan ke arah kamera ia tidak memaksa berputar
		var belakang := atan2(-me.facing.x, -me.facing.z)
		var beda := wrapf(belakang - _putar, -PI, PI)
		var mau := smoothstep(0.8, 4.0, laju) * (1.0 - smoothstep(2.1, 2.9, absf(beda)))
		_putar = wrapf(_putar + beda * (1.0 - exp(-dt * 1.9 * mau)), -PI, PI)
		_angguk = lerpf(_angguk, 0.10, 1.0 - exp(-dt * 0.9 * mau))
	_titik = _titik.lerp(ke, 1.0 - exp(-dt * 11.0))
	var arah := Vector3(sin(_putar) * cos(_angguk), sin(_angguk), cos(_putar) * cos(_angguk))
	# tembok di antara kamera dan badan: kamera maju, lalu pelan-pelan mundur lagi
	var bisa := jauh
	if is_inside_tree() and dt < 50.0:
		var q := PhysicsRayQueryParameters3D.create(_titik, _titik + arah * (jauh + 0.3), Kampung.LAPIS)
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			bisa = maxf(_titik.distance_to(h["position"]) - 0.3, 0.7)
	_jauh = bisa if bisa < _jauh or dt > 50.0 else lerpf(_jauh, bisa, 1.0 - exp(-dt * 3.0))
	cam.fov = lerpf(cam.fov, 58.0 + 5.0 * smoothstep(4.0, 6.6, laju), 1.0 - exp(-dt * 3.0))
	cam.global_position = _titik + arah * _jauh
	cam.look_at(_titik + Vector3(0, 0.05, 0))

func _cek_tampak() -> void:
	var inv := cam.global_transform.affine_inverse()
	var vs := get_viewport().get_visible_rect().size
	var ty := tan(deg_to_rad(cam.fov * 0.5))
	var tx := ty * vs.x / maxf(vs.y, 1.0)
	for p in orang + [me]:
		var q: Vector3 = inv * (p.global_position + Vector3(0, 0.9, 0))
		p.jauh = -q.z * cam.fov / 40.0
		p.tampak = q.z < 1.5 and absf(q.x) < -q.z * tx + 2.4 and absf(q.y) < -q.z * ty + 2.4
		if p != me:      # di ujung gang yang lain: tidak digambar dan tidak dihitung sampai didatangi
			var ada: bool = p.global_position.distance_squared_to(me.global_position) < 46.0 * 46.0
			if ada != p.visible:
				p.visible = ada
				p.process_mode = Node.PROCESS_MODE_INHERIT if ada else Node.PROCESS_MODE_DISABLED
