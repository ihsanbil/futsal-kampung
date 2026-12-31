extends Node
## Jelajah Kampung: jalan dari rumah ke lapangan, tembok menahan badan, warga menyapa dan menoleh, anak-anak mengembalikan bola,
## obrolan, tantangan yang membuka laga di lapangan yang sama, lalu kembali jalan-jalan dengan hadiahnya tersimpan.
const Jelajah = preload("res://scripts/jelajah.gd")
const Kampung = preload("res://scripts/kampung.gd")
var _ribut_ke := 0
var gagal := 0
var j

func _cek(b: bool, t: String) -> void:
	print("%s %s" % ["ok   " if b else "GAGAL", t])
	gagal += int(not b)

func _tunggu(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _orang(n: String):
	for p in j.orang:
		if p.nama == n:
			return p
	return null

## Berjalan ke titik itu lewat stik, seperti pemain sungguhan.
func _jalan_ke(t: Vector3, lama := 600, dekat := 0.6) -> bool:
	for i in lama:
		var a: Vector3 = t - j.me.global_position
		a.y = 0
		if a.length() < dekat:
			j.hud.joy = Vector2.ZERO
			return true
		a = a.normalized()
		var maju := Vector3(-sin(j._putar), 0, -cos(j._putar))
		var kanan := Vector3(-maju.z, 0, maju.x)
		_arah = Vector2(a.dot(kanan), -a.dot(maju))
		j.hud.joy = _arah
		await get_tree().physics_frame
	j.hud.joy = Vector2.ZERO
	return false
var _arah := Vector2.ZERO

## Bentuk mukanya dari geseran yang terpasang di model, bukan dari resepnya.
func _ciri(m: Node3D) -> String:
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi.find_blend_shape_by_name("hidung") >= 0 or mi.get_blend_shape_count() > 8:
			var t := ""
			for i in mi.get_blend_shape_count():
				t += "%.2f " % mi.get_blend_shape_value(i)
			return t
	return ""

const Perjalanan = preload("res://scripts/perjalanan.gd")
const Ujian = preload("res://scripts/ujian.gd")

## Kain paha yang terbuang waktu kulit kaki dijadikan pipa celana. Paha badan gempal saling menempel dan melewati garis tengah;
## dulu kainnya di sana dikira milik kaki sebelah lalu dibuang, dan kelihatan bolong waktu duduk.
func _celana_bolong(badan: int) -> int:
	const Warga = preload("res://scripts/warga.gd")
	var m: Node3D = preload("res://scripts/player.gd").MODEL.instantiate()
	add_child(m)
	preload("res://scripts/player.gd").dandani(m, {"Tampil": {"badan": badan}}, 3)
	var b: MeshInstance3D = m.find_child("Badan", true, false)
	var kaki := func(v: Vector3) -> bool: return v.y > 0.45 and v.y < 0.74 and absf(v.x) < 0.24
	var hilang := 0
	for s in b.mesh.get_surface_count():
		if b.mesh.surface_get_material(s).resource_name == "Kulit":
			var a := b.mesh.surface_get_arrays(s)
			var pipa := Warga._pipa(a, kaki, 0.012, Warga._sumbu([a], kaki))
			hilang += (Warga._pilah(a, kaki).size() - (pipa[Mesh.ARRAY_INDEX] as PackedInt32Array).size()) / 3
	m.queue_free()
	return hilang

func _gelap() -> void:
	await _tunggu(2)
	j.hud._hitam = 1.0
	j.hud._process(0.016)
	await _tunggu(4)

func _ready() -> void:
	Data.awal_selesai = true
	Data.jelajah = {}
	var koin := Data.koin
	j = Jelajah.new()
	add_child(j)
	j.hud.set_process(false)      # stiknya diisi tes, bukan dibaca dari papan ketik
	await _tunggu(30)
	match OS.get_environment("BAGIAN"):
		"jalan":
			await _uji_jalan()
		"sepeda":
			await _uji_sepeda()
		"ujian":
			await _uji_ujian()
		"ribut":
			await _uji_ribut()
		"laga":
			await _uji_laga(koin)
		"tombol":
			await _uji_tombol()
		_:
			await _uji_tombol()
			# bagian jalan menguji keadaan awal: mulai lagi dari depan rumah, bola di dalam tas
			j.free()
			Data.jelajah = {}
			j = Jelajah.new()
			add_child(j)
			j.hud.set_process(false)
			await _tunggu(30)
			await _uji_jalan()
			await _uji_sepeda()
			await _uji_ujian()
			await _uji_ribut()
			await _uji_laga(koin)
	print("SELESAI gagal=%d" % gagal)
	get_tree().quit(int(gagal > 0))

func _kirim_pad(b: int, tekan: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = tekan
	j.hud._input(e)

func _kirim_sumbu(b: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = b
	e.axis_value = v
	j.hud._input(e)

func _kirim_tuts(b: int, tekan: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = b
	e.pressed = tekan
	j.hud._input(e)

## Lewat jalur masukan yang sebenarnya, jadi layar paling atas menerimanya lebih dulu.
func _ketuk_tuts(b: int) -> void:
	for tekan in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = b
		e.keycode = b
		e.pressed = tekan
		get_viewport().push_input(e)

func _kirim_klik(b: int, tekan: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = tekan
	e.position = j.hud.size * 0.5
	j.hud._input(e)

## Tombol stik, papan ketik, dan tetikus susunan GTA V, letak tombol layar, dan kepekaan kamera.
func _uji_tombol() -> void:
	j.me.taruh(Vector3(-40.0, 0, 7.0), Vector3(1, 0, 0))
	await _tunggu(5)
	_kirim_pad(JOY_BUTTON_A, true)
	_cek(j.hud.is_down("lari"), "stik A: lari")
	_kirim_pad(JOY_BUTTON_A, false)
	_cek(not j.hud.is_down("lari"), "stik A dilepas: berhenti lari")
	_kirim_pad(JOY_BUTTON_LEFT_SHOULDER, true)
	await _tunggu(3)
	_cek(j.hud.roda.terbuka, "stik L1 ditahan: roda tas")
	_kirim_pad(JOY_BUTTON_LEFT_SHOULDER, false)
	await _tunggu(3)
	if j.hud.roda.terbuka:
		j.hud.roda.tutup()
	await _tunggu(20)
	_cek(Engine.time_scale == 1.0, "waktu kembali biasa")
	_kirim_sumbu(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	_cek(j.hud.is_down("bola"), "stik R2: bola")
	_kirim_sumbu(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_cek(not j.hud.is_down("bola"), "stik R2 dilepas")
	await _tunggu(90)
	_cek(not j.di_tas, "bolanya keluar dari tas")
	_kirim_sumbu(JOY_AXIS_TRIGGER_LEFT, 0.9)
	_cek(not j.hud.is_down("lari"), "stik L2 diam saat jalan biasa")
	_kirim_sumbu(JOY_AXIS_TRIGGER_LEFT, 0.0)
	j.putar_kamera(Vector2(1.7, 0))
	_kirim_pad(JOY_BUTTON_RIGHT_STICK, true)
	_cek(absf(wrapf(j._putar - atan2(-j.me.facing.x, -j.me.facing.z), -PI, PI)) < 0.05, "stik R3: kamera ke belakang badan")
	_kirim_pad(JOY_BUTTON_BACK, true)
	await _tunggu(3)
	_cek(j.hud.peta.besar, "stik Back: peta")
	_kirim_tuts(KEY_ESCAPE, true)
	await _tunggu(20)
	_cek(not j.hud.peta.besar and not get_tree().paused, "Esc menutup peta, bukan menjeda")
	# papan ketik dan tetikus
	for t in [[KEY_SHIFT, "lari"], [KEY_J, "bola"]]:
		_kirim_tuts(t[0], true)
		_cek(j.hud.is_down(t[1]), "tuts %s: %s" % [OS.get_keycode_string(t[0]), t[1]])
		_kirim_tuts(t[0], false)
	PC.pegang = true
	var putar: float = j._putar
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(100, 0)
	j.hud._input(e)
	_cek(absf(wrapf(j._putar - putar, -PI, PI)) > 0.2, "tetikus memutar kamera tanpa menekan apa pun")
	_kirim_klik(MOUSE_BUTTON_LEFT, true)
	_cek(j.hud.is_down("bola"), "klik kiri: bola")
	_kirim_klik(MOUSE_BUTTON_LEFT, false)
	PC.pegang = false
	var w = j.cari("Bu Tini")
	j.me.taruh(w.global_position + Vector3(0, 0, 1.3), Vector3(0, 0, -1))
	await _tunggu(6)
	_kirim_tuts(KEY_F, true)
	_kirim_tuts(KEY_F, false)
	_cek(j.ngobrol != null, "tuts F: ngobrol")
	await _uji_obrolan(w)
	await _tunggu(10)
	# letak tombol layar
	var laga_dulu: Dictionary = Settings.letak.duplicate()
	j.toggle_pause()
	j.hud.menata_tombol()
	await get_tree().process_frame
	var t = j.hud._lapis_tata.get_child(0)
	_cek(j.hud.menata and not j.hud._papan.visible, "penata tombol terbuka di atas permainan")
	for n in t.nama:
		_cek(t.pusat(n).distance_to(j.hud.joy_home() if n == "stik" else j.hud.btn_center(n)) < 1.0, "letak %s sama dengan di permainan" % n)
	var dari: Vector2 = t.pusat("bola")
	for k in 3:
		var g: InputEventMouse = InputEventMouseMotion.new() if k == 1 else InputEventMouseButton.new()
		if g is InputEventMouseButton:
			g.button_index = MOUSE_BUTTON_LEFT
			g.pressed = k == 0
		g.position = dari if k == 0 else dari - Vector2(40, 140)
		t._gui_input(g)
	_cek(j.hud.btn_center("bola").distance_to(dari - Vector2(40, 140)) < 2.0, "tombol bola pindah, dan permainannya ikut")
	_cek(not Settings.letak.has("bola") and Settings.letak.has("j_bola"), "letak tombol laga tidak tersentuh")
	t.ubah(1)
	_cek(is_equal_approx(Settings.besar.get("j_bola", 1.0), 1.1), "tombol bola membesar")
	Settings.load_settings()
	_cek(Settings.letak.has("j_bola"), "letaknya tersimpan")
	t.bawaan()
	_cek(j.hud.btn_center("bola").distance_to(dari) < 2.0 and Settings.letak == laga_dulu, "kembalikan awal")
	j.toggle_pause()
	_cek(not j.hud.menata and j.hud._papan.visible and get_tree().paused, "kembali ke papan jeda")
	j.toggle_pause()
	_cek(not get_tree().paused, "lanjut bermain")
	await _tunggu(5)

## Layar obrolan: tiap pilihan berikon, bisa dipilih dengan tuts dan ketukan, dan cerita lurus cukup diketuk di mana saja.
func _uji_obrolan(w) -> void:
	var o = j.hud._papan
	_cek(j.hud.mengobrol() and o._tombol.size() == j.pilihan.size() and not o.lurus, "pilihannya tampil semua")
	for x in j.pilihan:
		_cek(o.IKON.has(x[1]), "pilihan \"%s\" punya ikon" % x[0])
	_cek(o.mengetik() and not o._tombol[0].visible, "pilihan menunggu ucapannya selesai")
	_ketuk_tuts(KEY_F)
	_cek(not o.mengetik() and o._tombol[0].visible, "F menyelesaikan ketikan, pilihannya keluar")
	await _tunggu(20)
	var t: Button = o._tombol[o._tombol.size() - 1]
	_cek(Rect2(Vector2.ZERO, o.size).encloses(t.get_global_rect()), "pilihan tidak keluar layar")
	_ketuk_tuts(KEY_UP)
	_cek(o._sorot == o._tombol.size() - 1, "panah atas: pilihan terakhir")
	_ketuk_tuts(KEY_ENTER)
	_cek(j.ngobrol == null and not j.hud.mengobrol(), "Enter di pilihan terakhir: selesai mengobrol")
	var beres := [false]
	j.obrolkan([["Bu Tini", "Satu."], ["Bu Tini", "Dua."]], w, func() -> void: beres[0] = true)
	for k in 2:
		o = j.hud._papan
		_cek(o.lurus and o._tombol.is_empty(), "cerita lurus tanpa tombol")
		o._maju()
		_cek(not o.mengetik() and j.hud._papan == o, "ketukan pertama melengkapi teks")
		await _tunggu(12)
		o._maju()
	_cek(beres[0] and not j.hud.mengobrol(), "ketukan berikutnya melanjutkan sampai habis")
	if j.ngobrol != null:
		j.selesai_bicara()

## Sepeda di dekat rumah: naik, mengayuh lewat Gang 27, membunyikan bel, menabrak tembok tidak tembus, lalu turun.
func _uji_sepeda() -> void:
	var b = j.ramai.sepeda[0]
	j.me.taruh(b.global_position + Vector3(0.9, 0, 0.2), Vector3(-1, 0, 0))
	await _tunggu(10)
	_cek(j.sasaran() == b and j.hud.rupa_tombol("bicara")[1] == "NAIK", "tombolnya jadi NAIK di dekat sepeda")
	j._tekan("bicara")
	await _tunggu(40)
	_cek(j.me.naik == b and j.sikap() == "naik", "naik sepeda")
	_cek(j.hud.rupa_tombol("bicara")[1] == "TURUN" and not j.hud.ada("tas"), "tombolnya jadi TURUN, tas ditutup")
	_cek(j.hud.radar_tampil(), "peta kecil tetap tampil selagi naik")
	var awal: float = j.me.global_position.x
	var cepat := 0.0
	var lompat := 0.0
	var lalu: Vector3 = j.me.global_position
	for i in 420:
		await _setir(Vector3(-46.0, 0, 7.0))
		cepat = maxf(cepat, j.laju_pemain())
		lompat = maxf(lompat, j.me.global_position.distance_to(lalu))
		lalu = j.me.global_position
		if j.me.global_position.x > -47.0:
			break
	_cek(j.me.global_position.x > awal + 14.0 and cepat > 4.0, "mengayuh menyusuri gang (%.1f m, %.1f m/detik)" % [j.me.global_position.x - awal, cepat])
	_cek(lompat < 0.2, "jalannya tidak melompat (paling jauh %.2f m selangkah)" % lompat)
	var sk: Skeleton3D = j.me.model.find_children("*", "Skeleton3D", true, false)[0]
	# pose akhirnya hanya terbaca saat kerangka selesai dihitung, sesudah naik.gd
	var jarak := [9.0]
	var ukur := func() -> void:
		var K: Transform3D = b.ke_kerangka()
		jarak[0] = sk.get_bone_global_pose(sk.find_bone("ball_r")).origin.distance_to(K * b.pedal(1.0))
	sk.skeleton_updated.connect(ukur)
	await _tunggu(3)
	sk.skeleton_updated.disconnect(ukur)
	_cek(jarak[0] < 0.12, "kaki kanan di pedal (%.2f m)" % jarak[0])
	j._tekan("bola")      # bel
	for i in 200:      # ke tembok rumah di sisi utara
		await _setir(Vector3(j.me.global_position.x, 0, -4.0))
	_cek(j.me.global_position.z > 2.6, "sepeda tidak menembus rumah (z %.1f)" % j.me.global_position.z)
	j.hud.joy = Vector2.ZERO
	var ada: Array = j.orang.filter(func(q) -> bool: return q.visible and j.menunggu(q))
	_cek(not ada.is_empty(), "ada yang menunggu diajak bicara")
	if not ada.is_empty():
		var asal: Vector3 = ada[0].global_position
		ada[0].global_position = j.me.global_position + Vector3(1.6, 0, 0)
		_cek(j.hud.rupa_tombol("bicara")[1] == "BICARA" and j.hud.ada("tas") and j.hud.rupa_tombol("tas")[1] == "TURUN", "di dekat orang, TURUN tetap ada di sebelah BICARA")
		ada[0].global_position = asal
	j._tekan("bicara")
	await _tunggu(30)
	_cek(j.me.naik == null and b.orang == null and j.me.global_position.distance_to(b.global_position) < 1.4, "turun, sepedanya berdiri di samping")
	var andre = _orang("Andre")
	_cek(andre.naik != null, "Andre bersepeda")
	j.me.taruh(andre.global_position + Vector3(9.0, 0, 2.2), Vector3(-1, 0, 0))
	await _tunggu(5)
	var dari: Vector3 = andre.global_position
	await _tunggu(240)
	_cek(andre.global_position.distance_to(dari) > 8.0, "Andre berkeliling (%.1f m)" % andre.global_position.distance_to(dari))
	# angkot mengerem kalau ada orang di depannya
	var angkot = j.ramai.akar.get_children().filter(func(n) -> bool: return n.has_method("_acak") and n.get("arah") == 1.0)[0]
	angkot.jalur = angkot.Jalur.new(RandomNumberGenerator.new())
	angkot.jalur.mulai(preload("res://scripts/daerah.gd").aktif, -1, false)      # Jalan Raya kampung, dari barat ke timur
	angkot.taruh(Vector2(-20.0, 49.85), Vector2.RIGHT)
	angkot.laju = 9.0
	j.me.taruh(Vector3(-6.0, 0, angkot.position.z), Vector3(0, 0, -1))
	await _tunggu(240)
	_cek(angkot.position.x < j.me.global_position.x - 1.5, "angkot berhenti di depan orang (%.1f m)" % (j.me.global_position.x - angkot.position.x))
	j.me.taruh(Kampung.RUMAH, Vector3.RIGHT)
	await _tunggu(10)

func _setir(t: Vector3) -> void:
	var a: Vector3 = t - j.me.global_position
	a.y = 0
	a = a.normalized()
	var maju := Vector3(-sin(j._putar), 0, -cos(j._putar))
	var kanan := Vector3(-maju.z, 0, maju.x)
	j.hud.joy = Vector2(a.dot(kanan), -a.dot(maju))
	await get_tree().physics_frame

func _uji_jalan() -> void:
	for badan in 3:
		var bolong := _celana_bolong(badan)
		_cek(bolong == 0, "celana panjang badan %d utuh (%d kain terbuang)" % [badan, bolong])
	var kapten: int = j.orang.filter(func(p) -> bool: return p.jenis == "kapten").size()
	_cek(j.orang.size() - kapten == 37 and kapten == 6, "tiga puluh tujuh warga dan enam kapten desa (%d, %d)" % [j.orang.size() - kapten, kapten])
	_cek(j.orang.filter(func(p) -> bool: return p.jenis == "anak" and p.ukuran < 0.8).size() == 5, "lima anak, badannya badan anak")
	var muka := {}
	for p in j.orang:
		var c := _ciri(p.model)
		if muka.has(c):
			print("sama mukanya: ", p.nama, " dan ", muka[c])
		muka[c] = p.nama
	_cek(muka.size() == j.orang.size(), "tidak ada dua muka yang sama")
	_cek(j.me.global_position.distance_to(Kampung.RUMAH) < 1.0, "mulai di depan rumah")
	_cek(j.me.kit["Polos"] == 1 and int(j.me.kit["Tampil"]["kaki"]) == 3, "mulai dengan kaos polos dan sandal")
	_cek(j.di_tas and not j.ball.visible and j.me.model.find_child("Tas", true, false) != null, "bola di dalam tas punggung")
	await _jalan_ke(Vector3(-61.2, 0, 1.0), 240)
	_cek(j.me.global_position.z > 2.6, "rumah tidak bisa ditembus (z %.1f)" % j.me.global_position.z)
	await _jalan_ke(Vector3(-60.0, 0, 7.0), 240)
	j._tekan("bola")
	var tinggi := 0.0
	for i in 100:
		await get_tree().physics_frame
		tinggi = maxf(tinggi, j.ball.global_position.y if j.ball.visible else 0.0)
	_cek(tinggi > 0.8, "bolanya keluar lewat tangan dulu (%.2f m)" % tinggi)
	_cek(not j.di_tas and j.ball.visible and j.ball.holder == j.me, "bola keluar dari tas saat dipakai")
	var sapa := {}
	var minta := false
	for x in range(-58, -39, 3):
		if not await _jalan_ke(Vector3(x, 0, 7.4), 400, 0.9):
			_cek(false, "sampai di x %d, berhenti di %s" % [x, j.me.global_position])
			break
		for p in j.orang:
			if p.bicara != "":
				sapa[p.nama] = true
			minta = minta or p.lapis_lengan == "minta"
	print("yang menyapa: ", sapa.keys())
	_cek(sapa.size() >= 3, "warga menyapa yang lewat")
	_cek(minta, "anak-anak mengangkat tangan minta dioper")
	_cek(j.ball.holder == j.me, "bola masih di kaki")
	# anak-anak mengembalikan bola
	j.me.taruh(Vector3(-46.5, 0, 7.0), Vector3(1, 0, 0))
	for n in ["Dodo", "Rian", "Sari"]:
		_orang(n).taruh(_orang(n).rumah, Vector3(-1, 0, 0))
	j.ball.holder = null
	j.ball.place(Vector3(-43.0, 0, 7.0))
	var kembali := false
	for i in 900:
		await get_tree().physics_frame
		if j.ball.last_touch != null and j.ball.last_touch != j.me and j.ball.last_touch.jenis == "anak":
			kembali = true
			break
	_cek(kembali, "anak mengejar bola lalu menendangnya")
	j.ball.place(j.me.global_position + j.me.facing * 0.5)
	j.me.kick_cool = 0.0
	await _tunggu(20)
	_cek(j.ball.holder == j.me, "bola diambil lagi")
	j._tekan("bola")
	await _tunggu(3)
	j._lepas("bola", 0.05)
	var lepas := false
	for i in 60:
		await get_tree().physics_frame
		lepas = lepas or j.ball.holder == null and j.ball.linear_velocity.length() > 3.0
	_cek(lepas, "tombol bola menendang")
	j.simpan_bola()
	_cek(j.di_tas and not j.ball.visible, "bola disimpan lagi")
	Data.jelajah["es"] = 1
	j.tenaga = 40.0
	j.minum()
	_cek(j.tenaga == 90.0 and Data.jelajah["es"] == 0, "es teh menambah tenaga")
	await _uji_roda()
	_cek(Perjalanan.rapikan({"bab": 9.0, "laga": "x", "ujian": ["oper", "ngawur"], "es": -3}) == {"bab": 6, "ujian": ["oper"], "es": 0}, "simpanan rusak dibersihkan")
	j.toggle_pause()
	_cek(get_tree().paused, "jeda")
	j.toggle_pause()
	_cek(not get_tree().paused, "lanjut")

## Roda tas: ditahan, diarahkan, dilepas; diketuk lalu disentuh; stik; dan waktunya selalu kembali berjalan biasa.
func _uji_roda() -> void:
	var r = j.hud.roda
	j.hud.size = Vector2(1280, 720)
	r.size = Vector2(1280, 720)
	j.me.taruh(Vector3(-56, 0, 7.0), Vector3(1, 0, 0))
	j.hud.joy = Vector2.ZERO
	Data.jelajah["es"] = 0
	var titik := func(i: int) -> Vector2: return r._pusat() + Vector2.from_angle(-PI * 0.5 + i * TAU / r.isi.size()) * 160.0 * j.hud.k()
	var jari := func(di: Vector2, tekan: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = di
		e.pressed = tekan
		j.hud._input(e)
	var tombol: Vector2 = j.hud.btn_center("tas")
	# ditahan lalu digeser ke atas: bola keluar
	jari.call(tombol, true)
	await _bingkai(40)
	_cek(r.terbuka and r.tahan and Engine.time_scale < 0.3, "TAS ditahan: roda terbuka dan waktu melambat (%.2f)" % Engine.time_scale)
	_cek(r.isi.size() == 6, "enam pilihan di roda")
	var g := InputEventScreenDrag.new()
	g.index = 0
	g.position = tombol + Vector2(4, -90)
	j.hud._input(g)
	_cek(r.pilih == 0, "digeser ke atas menunjuk bola")
	jari.call(tombol + Vector2(4, -90), false)
	await _tunggu(90)
	_cek(not r.terbuka and not j.di_tas and j.ball.holder == j.me, "dilepas: bola keluar ke kaki")
	_cek(Engine.time_scale == 1.0, "waktu berjalan biasa lagi (%.2f)" % Engine.time_scale)
	# jari kembali ke tengah: batal
	jari.call(tombol, true)
	await _bingkai(25)
	j.hud._input(g)
	g.position = tombol
	j.hud._input(g)
	jari.call(tombol, false)
	_cek(not r.terbuka and not j.di_tas, "jari kembali ke tengah: tidak jadi")
	await _tunggu(40)
	# diketuk: tetap terbuka, lalu pilihannya disentuh
	jari.call(tombol, true)
	jari.call(tombol, false)
	await _bingkai(20)
	_cek(r.terbuka and not r.tahan, "diketuk: roda tetap terbuka")
	jari.call(titik.call(1), true)
	jari.call(titik.call(1), false)
	_cek(r.terbuka and Data.jelajah["es"] == 0, "es teh habis: tidak terpakai, roda tetap terbuka")
	jari.call(titik.call(0), true)
	jari.call(titik.call(0), false)
	var tinggi := 0.0
	for i in 80:
		await get_tree().physics_frame
		tinggi = maxf(tinggi, j.ball.global_position.y if j.ball.visible else 0.0)
	_cek(j.di_tas and not j.ball.visible and tinggi > 0.9, "bola dipungut lalu dimasukkan lewat bahu (%.2f m)" % tinggi)
	# stik: tahan LB, arahkan, lepas; cabang gaya
	var lb := InputEventJoypadButton.new()
	lb.button_index = JOY_BUTTON_LEFT_SHOULDER
	lb.pressed = true
	j.hud._input(lb)
	await _bingkai(20)
	r.arah(Vector2.from_angle(-PI * 0.5 + 2.0 * TAU / 6.0))
	lb.pressed = false
	j.hud._input(lb)
	_cek(r.terbuka and r.cabang == "gaya" and r.isi.size() == 6, "Gaya membuka roda kedua")
	r.arah(Vector2.from_angle(-PI * 0.5 + 1.0 * TAU / 6.0))
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	_orang("Rian").taruh(j.me.global_position + Vector3(2.0, 0, 0.6), Vector3(-1, 0, 0))
	j.hud._input(a)
	_cek(not r.terbuka and j.me.aksi_nama == "joget", "A memilih joget")
	var tanggap := false
	for i in 130:
		await get_tree().physics_frame
		tanggap = tanggap or _orang("Rian").bicara != "" and _orang("Rian")._tonton == "joget"
	_cek(tanggap, "anak di dekatnya menanggapi jogetnya")
	j.hud.joy = Vector2(0, -1)
	await _tunggu(30)
	_cek(j.me.flat_speed() > 1.5, "stik digerakkan: jogetnya berhenti dan ia jalan")
	j.hud.joy = Vector2.ZERO
	await _tunggu(30)
	# baju, juggling, minum
	Data.jelajah["bab"] = 2
	j.pakai("baju:4")
	_cek(j._baju_t < 0.0 and Perjalanan.baju() != 4, "baju yang masih terkunci tidak bisa dipakai")
	j.pakai("baju:0")
	await _tunggu(60)
	_cek(Data.jelajah["pakai"] == 0 and j.me.kit["Polos"] == 1, "baju berganti di tengah gerakan")
	Data.jelajah["bab"] = 0
	Data.jelajah.erase("pakai")
	j.ganti_baju()
	j.pakai("juggling")
	await _tunggu(200)
	_cek(j.me.lintas == "juggling" and j.me.sentuhan > 0, "juggling dari roda: bola dikeluarkan dulu, lalu juggling")
	j.pakai("juggling")
	_cek(j.me.lintas == "", "juggling berhenti")
	Data.jelajah["es"] = 1
	j.tenaga = 40.0
	j.pakai("es")
	await _tunggu(20)
	_cek(j.tenaga > 85.0 and j._gelas != null and j.me.lapis_lengan == "minum", "minum: gelasnya di tangan")
	await _tunggu(130)
	_cek(j._gelas == null and j.me.lapis_lengan == "", "gelasnya disimpan lagi")
	# dijeda selagi roda terbuka: waktu tidak boleh tertinggal lambat
	r.game = j
	r.buka()
	await _bingkai(30)
	j.toggle_pause()
	_cek(get_tree().paused and Engine.time_scale == 1.0 and not r.terbuka, "jeda menutup roda")
	j.toggle_pause()
	r.buka()
	await _bingkai(20)
	j.bicara_dengan(_orang("Rian"))
	await _bingkai(3)
	_cek(not r.terbuka, "diajak bicara menutup roda")
	j.selesai_bicara()
	await _tunggu(60)
	_cek(Engine.time_scale == 1.0, "waktu biasa sesudah semuanya")
	j.simpan_bola()

func _bingkai(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Menggiring seperti orang: kejar bola yang lepas, dan membelok menjauhi anak yang menghadang.
func _lewat_mana() -> Vector3:
	var aku: Vector3 = j.me.global_position
	if j.ball.holder != j.me:
		return j.ball.global_position
	var ke: Vector3 = Ujian.TITIK[mini(j.ujian.maju, 5)]
	var arah := (ke - aku).normalized()
	for p in j.orang:
		var a: Vector3 = p.global_position - aku
		if p.pencuri and a.length() < 2.6 and a.dot(arah) > 0.0:
			var sisi := 1.0 if a.cross(arah).y > 0.0 else -1.0
			if aku.z < 5.2:
				sisi = signf(arah.cross(Vector3(0, 0, 1)).y) * -1.0
			elif aku.z > 8.8:
				sisi = signf(arah.cross(Vector3(0, 0, -1)).y) * -1.0
			return aku + arah.rotated(Vector3.UP, sisi * 1.1) * 2.0
	return ke

func _uji_ujian() -> void:
	Data.jelajah = {"cerita": 5}
	# juggling: mengetuk pas irama lulus, tidak mengetuk gagal
	for pintar in [true, false]:
		j.mulai_ujian("juggling")
		await _gelap()
		for i in 1500:
			if j.ujian == null:
				break
			if pintar and j.me.lintas == "juggling" and j.ujian.berikut() < 0.05 and not j.ujian._dini:
				j._tekan("bola")
			await get_tree().physics_frame
		_cek(j.ujian == null and Perjalanan.ujian().has("juggling"), "juggling %s" % ("pas irama lulus" if pintar else "tanpa mengetuk berakhir"))
		if pintar:
			_cek(j.me.lintas == "", "bola turun lagi")
		else:
			_cek(j.hud._judul == "Gagal", "yang tidak mengetuk gagal")
	# asal pencet harus gagal
	j.mulai_ujian("juggling")
	await _gelap()
	for i in 400:
		if j.ujian == null:
			break
		if i % 7 == 0:
			j._tekan("bola")
		await get_tree().physics_frame
	_cek(j.ujian == null and j.hud._judul == "Gagal", "juggling asal pencet gagal")
	# oper-operan
	j.me.taruh(Vector3(-48.0, 0, 7.0), Vector3(1, 0, 0))
	j.mulai_ujian("oper")
	await _gelap()
	for i in 4000:
		if j.ujian == null:
			break
		if j.ball.holder == j.me and not j.me.siap and i % 20 == 0:
			var t = _orang("Rian")
			j.me.face_dir((t.global_position - j.me.global_position).normalized())
			j.tendang_bola(0.1)
		elif j.ball.holder == null and j.ball.last_touch != j.me and j.flat_dist(j.ball.global_position, j.me.global_position) > 0.8:
			var a: Vector3 = j.ball.global_position - j.me.global_position
			a.y = 0
			var maju := Vector3(-sin(j._putar), 0, -cos(j._putar))
			var kanan := Vector3(-maju.z, 0, maju.x)
			j.hud.joy = Vector2(a.normalized().dot(kanan), -a.normalized().dot(maju))
		else:
			j.hud.joy = Vector2.ZERO
		await get_tree().physics_frame
	j.hud.joy = Vector2.ZERO
	_cek(Perjalanan.ujian().has("oper"), "oper-operan bisa diluluskan (%s)" % j.hud._judul_kecil)
	# menggiring lewat lingkaran sambil dikejar
	var lulus := 0
	for k in 3:
		j.mulai_ujian("giring")
		await _gelap()
		j.hud._down["lari"] = true
		while j.ujian != null:
			await _jalan_ke(_lewat_mana(), 6, 0.5)
			await get_tree().physics_frame
		j.hud._down["lari"] = false
		lulus += int(j.hud._judul == "Lulus!")
		print("giring: ", j.hud._judul, " ", j.hud._judul_kecil)
		await _tunggu(20)
	_cek(lulus >= 1, "menggiring bisa diluluskan (%d dari 3)" % lulus)
	await _uji_tembok()
	_cek(j.orang.all(func(p) -> bool: return not p.pencuri) and j.ujian == null, "anak-anak kembali bermain sesudah ujian")

func _uji_tembok() -> void:
	await _tembak_tembok(0)
	_cek(Perjalanan.ujian().has("tembok"), "sasaran bisa dikenai (%s %s)" % [j.hud._judul, j.hud._judul_kecil])
	# bab terakhir: sasarannya kecil dan bergeser terus, jadi diincar ke tempatnya sebentar lagi
	var lulus := 0
	for k in 3:
		await _tunggu(20)
		await _tembak_tembok(3)
		lulus += int(j.hud._judul == "Lulus!")
		print("tembok bab 4: ", j.hud._judul, " ", j.hud._judul_kecil)
	_cek(lulus >= 1, "sasaran bab terakhir bisa dikenai (%d dari 3)" % lulus)

func _tembak_tembok(bab: int) -> void:
	j.mulai_ujian("tembok")
	await _gelap()
	j.ujian.soal = Perjalanan.SOAL["tembok"][bab]
	j.ujian.sisa = float(j.ujian.soal["detik"])
	j.ujian._pasang_sasaran()
	for i in 3600:
		if j.ujian == null:
			break
		if j.ball.holder == j.me and not j.me.siap and j._ancang < 0.0 and i % 20 == 0:
			j._tekan("bola")
		elif j.ujian.membidik():      # digeser sampai sejajar, dilepas waktu tingginya pas
			var s: Vector3 = j.ujian._tanda[0].position
			var geser := float(j.ujian.soal["geser"])
			if geser > 0.0:
				s.x = -33.0 + 1.75 * sin((j.ujian._waktu + 0.75) * geser + 1.3 * j.ujian.maju)
			j.hud.joy = Vector2(clampf((s.x - j.ujian.bidik.x) * 4.0, -1.0, 1.0), 0)
			if absf(s.x - j.ujian.bidik.x) < 0.06 and absf(s.y - j.ujian.bidik.y) < 0.06:
				j._lepas("bola", 0.0)
				j.hud.joy = Vector2.ZERO
		elif j.ball.holder == null and j.ball.linear_velocity.z > -1.0:
			await _jalan_ke(j.ball.global_position, 4, 0.4)
		if i % 600 == 599:
			print("tembok ", j.ujian.maju, " sisa ", snappedf(j.ujian.sisa, 0.1), " bola ", j.ball.global_position, " aku ", j.me.global_position, " pegang ", j.ball.holder == j.me, " siap ", j.me.siap, " ancang ", j._ancang)
		await get_tree().physics_frame

## Berantem dimainkan robot: pintar menangkis yang kuning dan menghindari yang merah; asal hanya memencet pukul.
func _berantem(pintar: bool, bab: int) -> String:
	Data.jelajah = {"bab": bab, "preman": bab, "cerita": 5}
	j.tenaga = 100.0
	j.set_darah(0.0)
	for n in ["Gepeng", "Jabrik"]:
		var q = _orang(n)
		q.kalah = false
		q.hentikan_aksi()
		q.taruh(q.rumah_asal, q.arah_rumah)
	j.me.taruh(_orang("Gepeng").global_position + Vector3(-1.4, 0, 0), Vector3(1, 0, 0))
	j.mulai_ribut(_orang("Gepeng"))
	_ribut_ke += 1
	j.ribut._r.seed = 400 + _ribut_ke      # hasilnya sama tiap kali dijalankan
	var hasil := ""
	for i in 7200:
		if j.ribut == null:
			break
		var t = j.ribut.terdekat()
		if t != null:
			var a: Vector3 = t.global_position - j.me.global_position
			a.y = 0
			var maju := Vector3(-sin(j._putar), 0, -cos(j._putar))
			var kanan := Vector3(-maju.z, 0, maju.x)
			var bahaya: bool = t.serang.get("klip", "") == "dorong_kaki"
			var ancam: bool = j.ribut.lawan.any(func(p) -> bool: return not p.serang.is_empty() and p.serang["klip"] != "dorong_kaki" and p.serang["t"] < 0.2)
			var ke := Vector3.ZERO
			if a.length() > 1.0:
				ke = a.normalized()
			if pintar and bahaya and t.serang["t"] < 0.5:
				ke = -a.normalized()
			j.hud.joy = Vector2(ke.dot(kanan), -ke.dot(maju))
			if pintar and ancam:
				if not j.ribut.tangkis:
					j._tekan("lari")
			elif j.ribut.tangkis:
				j._lepas("lari", 0.1)
			elif a.length() < 1.1 and (not pintar or t.serang.is_empty() and j.ribut.napas > 30.0) and i % 8 == 0:
				j._tekan("bola")
		await get_tree().physics_frame
		hasil = j.hud._judul
	j.hud.joy = Vector2.ZERO
	if j.state == "pindah":
		hasil = "Kamu kalah"
		await _gelap()
	return hasil if j.ribut == null else "tidak selesai"

func _uji_ribut() -> void:
	Data.jelajah = {"cerita": 5}
	j.me.taruh(Vector3(-40.0, 0, 7.0), Vector3(1, 0, 0))
	await _jalan_ke(Vector3(-30.0, 0, 7.0), 200)
	_cek(j.ngobrol != null and j.ngobrol.jenis == "preman", "preman menghadang jalan ke lapangan")
	j.pilih("mundur")
	await _tunggu(100)
	_cek(j.me.global_position.x < Jelajah.HADANG_X, "mundur menjauh dari preman")
	var catat := {}
	for bab in [0, 1, 2, 3]:
		for pintar in [true, false]:
			var h := []
			for k in 2:
				h.append(await _berantem(pintar, bab))
				if h[k] == "Menang!":
					_cek(not Perjalanan.dihadang(), "jalan terbuka sesudah menang")
				await _tunggu(10)
			catat["%d %s" % [bab + 1, "pintar" if pintar else "asal"]] = h
			print("bab %d %s: %s, sisa tenaga %d" % [bab + 1, "pintar" if pintar else "asal pencet", h, j.tenaga])
	_cek(catat["1 pintar"].has("Menang!"), "bab 1 bisa dimenangkan yang menangkis")
	_cek(catat["3 asal"] == ["Kamu kalah", "Kamu kalah"], "asal pencet tidak mempan di bab 3")
	_cek(j.me.lapis_lengan == "" and Engine.time_scale == 1.0, "sesudah berantem kembali biasa")
	_cek(j.orang.all(func(p) -> bool: return p.ribut == false), "hanya preman yang ikut")

func _uji_laga(koin: int) -> void:
	Data.jelajah = {"preman": 1, "cerita": 5}
	koin = Data.koin
	var ujang = _orang("Bang Ujang")
	j.me.taruh(ujang.global_position + Vector3(-1.6, 0, 0), Vector3(1, 0, 0))
	await _tunggu(20)
	_cek(j.terdekat() == ujang, "Bang Ujang bisa diajak bicara")
	j._tekan("bicara")
	await _tunggu(40)
	_cek(j.ngobrol == ujang and ujang.facing.dot((j.me.global_position - ujang.global_position).normalized()) > 0.8, "yang diajak bicara menghadap ke kita")
	j.pilih("tantang")
	await _gelap()
	await _tunggu(30)
	_cek(j.laga != null and j.laga.players.size() == 10, "laga mulai di lapangan yang sama")
	if j.laga == null:
		return
	_cek(not j.me.visible and not j.hud.visible, "dunia jalan-jalan disembunyikan selama laga")
	_cek(get_tree().get_nodes_in_group("sisi_dekat").size() == 1, "lapangannya tidak dibangun dua kali")
	_cek(j.laga.teams[1]["nama"] == "Anak Gang 27" and j.laga.teams[0].get("polos") == 1, "lawannya anak gang, timku berkaos polos")
	j.laga.score = [3, 1]
	j.laga._finish()
	await _tunggu(200)
	_cek(Data.koin > koin and Perjalanan.laga() == 1, "menang: koin masuk dan lawan berikutnya terbuka")
	j.laga._lanjut()
	await _tunggu(20)
	_cek(j.laga == null and j.state == "play" and j.me.visible and j.di_tas, "kembali jalan-jalan sesudah laga")
	Data.jelajah["bab"] = 1
	j.bicara_dengan(ujang)
	_cek(j.pilihan.size() == 1, "bab baru: premannya dulu, baru boleh menantang")
	j.selesai_bicara()
	j.bicara_dengan(_orang("Bu Tini"))
	_cek(not j.pilihan.any(func(x: Array) -> bool: return x[1] == "ujian"), "ujian di dekat preman menunggu premannya kalah")
	j.selesai_bicara()
	Data.jelajah["preman"] = 2
	j.bicara_dengan(_orang("Bu Tini"))
	_cek(j.pilihan[0][1] == "ujian", "Bu Tini menawarkan ujian menggiring")
	j.selesai_bicara()
	# aturan perjalanan
	Data.jelajah = {"laga": 2, "preman": 1}
	Perjalanan.catat_laga(false)
	_cek(Perjalanan.laga() == 2, "kalah sekali tidak mundur")
	_cek(Perjalanan.catat_laga(false)["mundur"] and Perjalanan.laga() == 1, "kalah dua kali beruntun mundur satu lawan")
	Data.jelajah = {"laga": 4, "preman": 1, "cerita": 5, "ujian": ["oper"]}
	_cek(Perjalanan.terkunci(), "bos menunggu semua ujian lulus")
	Data.jelajah["ujian"] = Perjalanan.UJIAN.duplicate()
	_cek(not Perjalanan.terkunci() and Perjalanan.catat_laga(true)["bab"] and Perjalanan.bab() == 1 and Perjalanan.cerita() == 0 and Perjalanan.misi()["judul"] == "Papan Merah", "bab tamat membuka bab dan cerita berikutnya")
	Perjalanan.catat_cerita()
	_cek(Perjalanan.dihadang(), "sesudah cerita pertama, preman bab itu menghadang")
	_cek(not Perjalanan.lolos(Perjalanan.BAB[0]["lawan"][4], [2, 1], {}), "menang tipis belum cukup untuk bos")
	for b in 7:
		Data.jelajah = {"bab": b}
		j.ganti_baju()
		await _tunggu(2)
	_cek(j.me.kit["Polos"] == 0, "baju terakhir lengkap bernama")
