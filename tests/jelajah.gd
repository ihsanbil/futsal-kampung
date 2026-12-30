extends Node
## Jelajah Kampung: jalan dari rumah ke lapangan, tembok menahan badan, warga menyapa dan menoleh, anak-anak mengembalikan bola,
## obrolan, tantangan yang membuka laga di lapangan yang sama, lalu kembali jalan-jalan dengan hadiahnya tersimpan.
const Jelajah = preload("res://scripts/jelajah.gd")
const Kampung = preload("res://scripts/kampung.gd")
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

func _ready() -> void:
	Data.awal_selesai = true
	Data.jelajah = {}
	var koin := Data.koin
	j = Jelajah.new()
	add_child(j)
	j.hud.set_process(false)      # stiknya diisi tes, bukan dibaca dari papan ketik
	await _tunggu(30)
	_cek(j.orang.size() == 8, "delapan warga")
	_cek(j.orang.filter(func(p) -> bool: return p.jenis == "anak" and p.ukuran < 0.8).size() == 3, "tiga anak, badannya badan anak")
	var muka := {}
	for p in j.orang:
		muka[_ciri(p.model)] = true
	_cek(muka.size() == 8, "tidak ada dua muka yang sama")
	_cek(j.me.global_position.distance_to(Kampung.RUMAH) < 1.0, "mulai di depan rumah")

	# tembok menahan badan, pintunya tidak
	await _jalan_ke(Vector3(-61.2, 0, 1.0), 240)
	_cek(j.me.global_position.z > 2.6, "rumah tidak bisa ditembus (z %.1f)" % j.me.global_position.z)
	await _jalan_ke(Vector3(-60.0, 0, 7.0), 240)
	# bola dibawa sepanjang gang
	j.ball.place(j.me.global_position + Vector3(0.6, 0, 0))
	await _tunggu(20)
	_cek(j.ball.holder == j.me, "bola yang di kaki langsung dibawa")
	var sapa := {}
	var minta := false
	for x in range(-58, -27, 3):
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
	_cek(j.ball.holder == j.me, "bola masih di kaki sampai ujung gang")

	# anak-anak mengembalikan bola
	j.me.taruh(Vector3(-38.0, 0, 7.0), Vector3(-1, 0, 0))
	var dodo = _orang("Dodo")
	for n in ["Dodo", "Rian", "Sari"]:
		_orang(n).taruh(_orang(n).rumah, Vector3(1, 0, 0))
	j.ball.holder = null
	j.ball.place(Vector3(-41.0, 0, 7.0))
	j._jeda_ambil = 0.0
	var kembali := false
	for i in 900:
		await get_tree().physics_frame
		if j.ball.last_touch != null and j.ball.last_touch != j.me and j.ball.last_touch.jenis == "anak":
			kembali = true
			break
	_cek(kembali, "anak mengejar bola lalu menendangnya")

	# menendang bola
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

	# mengobrol dan tantangan
	var ujang = _orang("Bang Ujang")
	j.me.taruh(ujang.global_position + Vector3(-1.6, 0, 0), Vector3(1, 0, 0))
	await _tunggu(20)
	_cek(j.terdekat() == ujang, "Bang Ujang bisa diajak bicara")
	j._tekan("bicara")
	await _tunggu(40)
	_cek(j.ngobrol == ujang and ujang.facing.dot((j.me.global_position - ujang.global_position).normalized()) > 0.8, "yang diajak bicara menghadap ke kita")
	j.pilih("tantang")
	await _tunggu(2)
	j.hud._hitam = 1.0
	j.hud._process(0.016)
	await _tunggu(30)
	_cek(j.laga != null and j.laga.players.size() == 10, "laga mulai di lapangan yang sama")
	if j.laga != null:
		_cek(not j.me.visible and not j.hud.visible, "dunia jalan-jalan disembunyikan selama laga")
		_cek(get_tree().get_nodes_in_group("sisi_dekat").size() == 1, "lapangannya tidak dibangun dua kali")
		_cek(j.laga.teams[1]["nama"] == "Anak Gang 27", "lawannya anak gang")
		j.laga.score = [3, 1]
		j.laga.half = 2
		j.laga._finish()
		await _tunggu(200)
		_cek(Data.koin == koin + Jelajah.HADIAH_PERTAMA, "hadiah menang pertama masuk (%d)" % (Data.koin - koin))
		_cek(j.menang_dari("Bang Ujang") == 1, "kemenangan tercatat")
		j.laga._lanjut()
		await _tunggu(20)
	_cek(j.laga == null and j.state == "play" and j.me.visible, "kembali jalan-jalan sesudah laga")
	_cek(Data._rapikan_jelajah({"menang": {"Bang Ujang": 2.0, "x": "rusak"}, "kali": "z"}) == {"menang": {"Bang Ujang": 2}}, "simpanan rusak dibersihkan")
	j.toggle_pause()
	_cek(get_tree().paused, "jeda")
	j.toggle_pause()
	_cek(not get_tree().paused, "lanjut")
	print("SELESAI gagal=%d" % gagal)
	get_tree().quit(int(gagal > 0))
