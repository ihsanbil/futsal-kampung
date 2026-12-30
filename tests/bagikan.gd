extends Node
## Gambar yang dibagikan: gol sungguhan direkam, kartunya dibuat, lalu berkasnya diperiksa. FOTO_DIR=folder menyimpan gambarnya.

const Match = preload("res://scripts/match.gd")
const Bagikan = preload("res://scripts/bagikan.gd")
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
	b.tutup.emit()
	await _tunggu(3)
	_cek(m.papan._bagikan == null and m.papan._tengah_.visible, "ditutup, papan hasil tampak lagi")
	print("BAGIKAN ", "OK" if salah == 0 else "GAGAL %d" % salah)
	get_tree().quit(salah)
