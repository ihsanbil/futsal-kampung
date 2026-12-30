extends Node
## Gambar dan video yang dibagikan: gol sungguhan direkam, kartu dan videonya dibuat, lalu berkasnya diperiksa.
## FOTO_DIR=folder menyimpan gambarnya. VIDEO=1080x1920 membuat videonya sebesar itu (lambat), bawaannya kecil.

const Match = preload("res://scripts/match.gd")
const Bagikan = preload("res://scripts/bagikan.gd")
const Cuplikan = preload("res://scripts/cuplikan.gd")
var salah := 0

func _cek(ya: bool, apa: String) -> void:
	print("BAGIKAN: ", "" if ya else "GAGAL ", apa)
	if not ya:
		salah += 1

func _tunggu(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	seed(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var m = Match.new({"mode": "laga", "langsung": true, "lapangan": "gor", "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(2, 2, rng))]})
	add_child(m)
	get_viewport().disable_3d = true
	RenderingServer.render_loop_enabled = false      # selama laganya jalan tidak ada yang digambar, supaya cepat
	await _tunggu(30)
	m.state = "play"
	for giliran in 2:
		var p = m.role_of(giliran, 4)
		var s := 1.0 if giliran == 0 else -1.0
		var gk = m.role_of(1 - giliran, 0)
		p.taruh(Vector3(7.0 * s, 0, -3.0), Vector3(s, 0, 0))
		m.ball.place(Vector3(7.5 * s, 0, -3.0))
		m._give(p)
		for i in 80:
			await get_tree().physics_frame
		m.state = "play"
		gk.taruh(Vector3(19.0 * s, 0, 3.0), Vector3(-s, 0, 0))
		p.taruh(Vector3(11.0 * s, 0, -1.0), Vector3(s, 0, 0))
		m.ball.place(Vector3(11.5 * s, 0, -1.0))
		m._give(p)
		await get_tree().physics_frame
		m.shoot(p, 0.6, 0.0, true)
		var lama := 0
		while m.ulangan.simpanan.size() <= giliran and lama < 900:
			lama += 1
			if m.state != "goal":
				gk.stun = 0.5
			await get_tree().physics_frame
		while m.state != "play" and lama < 2400:
			lama += 1
			if m.state == "ulang":
				m.ulangan.habis = true
			await get_tree().physics_frame
		print("skor ", m.score, " simpanan ", m.ulangan.simpanan.size(), " keadaan ", m.state, " lama ", lama)
	_cek(m.ulangan.simpanan.size() >= 1, "gol terekam (%d)" % m.ulangan.simpanan.size())
	m._finish()
	await _tunggu(20)
	_cek(m.papan != null and m.papan.jenis == "hasil", "papan hasil terbuka")
	RenderingServer.render_loop_enabled = true
	m.papan.bagikan()      # layar utamanya tetap tanpa 3D; fotonya digambar di ruang sendiri
	for i in 40:
		await get_tree().process_frame
		if not m.papan._bagikan._sibuk:
			break
	var b = m.papan._bagikan
	_cek(not b._sibuk, "kartunya selesai dibuat")
	_cek(not m.ulangan.aktif, "rekaman tidak ditinggal menyala")
	_cek(m.semua.all(func(p) -> bool: return p.visible) , "semua pemain tampak lagi")
	var map := OS.get_environment("FOTO_DIR")
	if DisplayServer.get_name() != "headless":
		_cek(b._tampil.texture != null and b._tampil.texture.get_size() == Vector2(1080, 1920), "ukuran kartu 1080 x 1920")
		if map != "" and b._tampil.texture != null:
			await _tunggu(3)
			b._tampil.texture.get_image().save_png(map + "/kartu.png")
			get_viewport().get_texture().get_image().save_png(map + "/layar.png")
			if b._pilihan.size() > 1:
				b._ke = 1
				await b._buat()
				b._tampil.texture.get_image().save_png(map + "/kartu2.png")
	var g := Image.create(108, 192, false, Image.FORMAT_RGB8)
	var hasil := Bagikan.kirim(g, "FUTSAL27_uji.jpg", "uji")
	var ada := FileAccess.file_exists(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("FUTSAL 27/FUTSAL27_uji.jpg")) or FileAccess.file_exists(OS.get_user_data_dir().path_join("FUTSAL 27/FUTSAL27_uji.jpg"))
	_cek(hasil.begins_with("Tersimpan") and ada, "berkas tersimpan: " + hasil)
	_cek(Bagikan.pencetak([[0, "Asep", 4], [1, "Yudi", 9], [0, "Asep", 18]]) == [["Asep 4' 18'"], ["Yudi 9'"]], "nama pencetak digabung")
	if Cuplikan.bisa():
		await _video(m, b, map)
	else:
		_cek(DisplayServer.get_name() == "headless", "pembuat video ada")
		_rakit()
	b.tutup.emit()
	await _tunggu(3)
	_cek(m.papan._bagikan == null and m.papan._tengah_.visible, "ditutup, papan hasil tampak lagi")
	print("BAGIKAN ", "OK" if salah == 0 else "GAGAL %d" % salah)
	get_tree().quit(salah)

## Video dua gol: dibuat, dibaca lagi kotak MP4-nya, dibatalkan di tengah jalan, dan keadaan game kembali seperti semula.
func _video(m, b, map: String) -> void:
	var minta := OS.get_environment("VIDEO").split("x")
	Cuplikan.ukuran_uji = Vector2i(int(minta[0]), int(minta[1])) if minta.size() == 2 else Vector2i(180, 320)
	var laga_3d := get_viewport().disable_3d
	b._kirim_video()
	await _tunggu(3)
	_cek(b._maju.visible and not b._tombol.visible, "kemajuan tampil selama video dibuat")
	b._video.batal = true
	await _tunggu(6)
	_cek(b._video == null and b._tombol.visible and b._berkas.is_empty() and b._kabar.text == "", "dibatalkan tanpa sisa")
	_cek(not m.ulangan.dipinjam and not m.ulangan.aktif and Engine.time_scale == 1.0 and get_viewport().disable_3d == laga_3d, "laga kembali seperti semula")
	b._ke = 0
	await b._buat()
	b._semua = map == ""
	var t := Time.get_ticks_msec()
	b._kirim_video()
	var n := 0
	while b._sibuk and Time.get_ticks_msec() - t < 1800000:
		await get_tree().process_frame
		n += 1
		if map != "" and n == 60:
			get_viewport().get_texture().get_image().save_png(map + "/layar_video.png")
	print("video ", n, " gambar, ", (Time.get_ticks_msec() - t) / 1000.0, " detik, kabar ", b._kabar.text)
	_cek(b._berkas.size() == 1, "video jadi")
	_cek(not m.ulangan.dipinjam and Engine.time_scale == 1.0, "rekaman dikembalikan")
	if b._berkas.is_empty():
		return
	var jalur: String = b._berkas.values()[0]
	var isi := FileAccess.get_file_as_bytes(jalur)
	_cek(isi.size() > 20000 and isi.slice(4, 8).get_string_from_ascii() == "ftyp", "berkas MP4 %d bait" % isi.size())
	print("BERKAS ", jalur)
	# ditekan sekali lagi: berkas yang sama dipakai, tidak dibuat ulang
	b._kirim_video()
	_cek(not b._sibuk and b._berkas.size() == 1, "video yang sudah jadi langsung dipakai")

## Tanpa layar tidak ada yang bisa digambar, jadi pembuat videonya diuji dengan gambar dan suara buatan.
func _rakit() -> void:
	var v = ClassDB.instantiate("PerekamVideo")
	_cek(v != null and v.mulai(160, 288, 30, 800) and not v.mulai(160, 288, 30, 800), "pembuat video menyala")
	if v == null:
		return
	var ok := true
	for i in 20:
		var g := Image.create(160, 288, false, Image.FORMAT_RGBA8)
		g.fill(Color(i / 20.0, 0.4, 0.2))
		g.fill_rect(Rect2i(i * 5, 100, 40, 40), Color.WHITE)
		ok = v.bingkai(g.get_data()) and ok
	var s := PackedVector2Array()
	s.resize(44100)
	s.fill(Vector2(0.1, 0.1))
	_cek(ok and v.suara(s, 0.0, 1.0) and not v.bingkai(PackedByteArray([1, 2, 3])), "bingkai dan suara diterima")
	var b: PackedByteArray = v.selesai()
	var isi := b.hex_encode()
	_cek(["ftyp", "moov", "avc1", "mp4a", "mdat"].all(func(k: String) -> bool: return isi.contains(k.to_ascii_buffer().hex_encode())), "MP4 %d bait berisi gambar dan suara" % b.size())
	_cek((v.selesai() as PackedByteArray).is_empty(), "sesudah selesai tidak bisa dipakai lagi")
