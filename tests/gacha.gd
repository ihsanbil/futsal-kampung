extends Node
## Kartu Pahlawan: peluang dan jaminan jelas, buka 1 dan 10, koleksi, kartu dari dekat,
## adegan buka pack sampai tertutup lagi. FOTO_DIR untuk foto.
const App = preload("res://scripts/main.gd")
const Pusat = preload("res://scripts/layar/pusat.gd")
const Buka = preload("res://scripts/buka_kartu.gd")
const Foto = preload("res://scripts/foto_kartu.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _kartu(id: String, nama: String, tingkat: String, rating: int, posisi: String,
		negara: String, kode: String, klub: String, gaya: String, st: Array, klub_id: String, julukan: String, kisah: String) -> Dictionary:
	return {"id": id, "nama": nama, "tingkat": tingkat, "jenis": "kartu pemain",
		"rating": rating, "posisi": posisi, "negara": negara, "kodeNegara": kode,
		"klub": klub, "klubId": klub_id, "julukanKlub": julukan, "gaya": gaya, "kaki": "Kanan",
		"seri": "Legenda Gang: Pahlawan", "nilai": "Berani membela yang lemah",
		"kisah": kisah,
		"statistik": {"lari": st[0], "tembak": st[1], "oper": st[2],
			"gocek": st[3], "jaga": st[4], "fisik": st[5]}}

func _isi() -> Array:
	return [
		_kartu("dipo-wira", "Dipo Wira", "legenda", 95, "PIVO", "Kota Arunika", "ARU", "Universitas Arunika", "Pemimpin Serangan", [90, 96, 90, 93, 58, 86], "univ-arunika", "Surya Gang", "Kapten karangan yang maju paling depan saat timnya terdesak."),
		_kartu("kartika-rara", "Kartika Rara", "legenda", 94, "ALA", "Kota Kirana", "KIR", "Institut Kirana", "Sayap Cahaya", [95, 90, 93, 95, 62, 78], "institut-kirana", "Bintang Pasar", "Pemain karangan yang percaya semua anak berhak belajar dan bermain."),
		_kartu("amara-samudra", "Amara Samudra", "legenda", 92, "GK", "Kota Samudra", "SAM", "Universitas Samudra Raya", "Penjaga Gerbang", [66, 42, 90, 72, 96, 88], "univ-samudra", "Ombak Selatan", "Kiper karangan yang tidak panik walau ombak serangan datang."),
		_kartu("pena-merdeka", "Pena Merdeka", "epik", 89, "ALA", "Kota Pelita", "PLT", "Institut Pelita Kota", "Arsitek Operan", [88, 84, 94, 90, 64, 74], "institut-pelita", "Lentera Lapangan", "Gelandang karangan yang membaca permainan seperti membaca peta."),
		_kartu("bintang-selatan", "Bintang Selatan", "epik", 87, "PIVO", "Kota Bintang", "BIN", "Institut Bintang Pasar", "Pemburu Ruang", [89, 92, 82, 88, 52, 80], "institut-bintang", "Anak Pasar", "Penyerang karangan yang berani menembak saat semua ragu."),
		_kartu("fajar-larik", "Fajar Larik", "langka", 81, "ALA", "Kota Teja", "TEJ", "Universitas Teja Larik", "Lari Pagi", [90, 78, 80, 84, 56, 70], "univ-teja", "Elang Larik", "Pemain karangan yang mengalahkan kantuk sebelum mengalahkan lawan."),
		_kartu("nadia-lentera", "Nadia Lentera", "langka", 80, "PIVO", "Kota Pelita", "PLT", "Institut Pelita Kota", "Finisher Dingin", [82, 86, 76, 82, 50, 74], "institut-pelita", "Lentera Lapangan", "Penyerang karangan yang menunggu momen, bukan memaksa tembakan."),
		_kartu("dedi-arunika", "Dedi Arunika", "biasa", 69, "ALA", "Kota Arunika", "ARU", "Universitas Arunika", "Pekerja Keras", [80, 68, 72, 76, 58, 68], "univ-arunika", "Surya Gang", "Anak gang karangan yang tidak pernah malas mengejar bola."),
		_kartu("agus-wira", "Agus Wira", "biasa", 68, "FIXO", "Kota Wira", "WIR", "Universitas Wira Arum", "Jaga Ketat", [66, 58, 70, 68, 80, 78], "univ-wira", "Banteng Kampus", "Bek karangan yang selalu ingat posisi walau ingin ikut menyerang."),
		_kartu("budi-bintang", "Budi Bintang", "biasa", 62, "PIVO", "Kota Bintang", "BIN", "Institut Bintang Pasar", "Anak Pasar", [70, 68, 62, 68, 46, 66], "institut-bintang", "Anak Pasar", "Penyerang karangan yang berlatih dengan bola plastik.")]

func _foto(n: String) -> void:
	var dir := OS.get_environment("FOTO_DIR")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
	print("FOTO: ", n)

func _tulisan(n: Node) -> Array:
	var out: Array = []
	for c in n.find_children("*", "Label", true, false):
		if (c as Label).is_visible_in_tree():
			out.append((c as Label).text)
	return out

func _ada(n: Node, teks: String) -> bool:
	return _tulisan(n).any(func(t) -> bool: return teks in String(t))

func _tombol(n: Node, nama: String) -> Button:
	for c in n.find_children("*", "Button", true, false):
		if not c.is_queued_for_deletion() and c.is_visible_in_tree() and ((c as Button).text == nama or (c as Button).tooltip_text == nama):
			return c
	return null

func _layar_buka(layar: Node) -> Node:
	for c in layar.get_children():
		if c.get_script() == Buka and not c.is_queued_for_deletion():
			return c
	return null

func _ready() -> void:
	Settings.pilih_grafis(2)
	Settings.kurangi_gerak = false
	Data.koin = 1290
	Data.level = 11
	var app = App.new()
	add_child(app)
	Data.awal_selesai = true
	app.mode = "online"
	Online.username = "pemain_a"
	Online._token = "contoh-foto"
	Online.keadaan_save = "tersinkron"
	app._pusat = {"contoh": true, "data": {
		"gacha": {"harga": 100, "pityTarget": 25,
			"peluang": {"biasa": 60, "langka": 28, "epik": 9, "legenda": 3},
			"isi": _isi()},
		"pity": 24, "koleksi": ["dedi-arunika", "agus-wira", "dipo-wira"], "aktif": true}}
	get_viewport().disable_3d = true
	app.buka_pusat(7, "pemain_a")
	await get_tree().create_timer(1.0).timeout
	var layar = null
	for c in app._screen.get_parent().find_children("*", "Control", true, false):
		if c.has_method("_putar_gacha"):
			layar = c
	_cek(layar != null, "layar pusat tidak ditemukan")
	if layar == null:
		get_tree().quit(1)
		return
	_cek(_tombol(layar, "Buka 1") != null and not _tombol(layar, "Buka 1").disabled, "tombol buka 1 hilang atau mati")
	_cek(_tombol(layar, "Buka 10") != null and not _tombol(layar, "Buka 10").disabled, "tombol buka 10 hilang atau mati")
	_cek(_ada(layar, "pasti Epik atau Legenda"), "jarak jaminan tidak jelas")
	for t in ["Legenda 3%", "Epik 9%", "Langka 28%", "Biasa 60%"]:
		_cek(_ada(layar, t), "peluang tidak tampil: " + t)
	_cek(_ada(layar, "3 dari 10 kartu"), "progres koleksi tidak tampil")
	_cek(_ada(layar, "Kartu Pahlawan"), "judul seri pahlawan tidak tampil")
	_cek(_ada(layar, "tidak menambah kekuatan"), "keterangan kartu hanya koleksi hilang")
	_cek(_tulisan(layar).filter(func(t) -> bool: return String(t) in ["1290", "1.290"]).size() == 1, "koin tampil lebih dari sekali")
	await _foto("gacha")

	# Kartu lama tanpa nilai dilengkapi data yang tetap sama tiap dibuka.
	var lama := Pusat._data_kartu({"id": "seragam-biru", "nama": "Seragam Biru Kampung", "tingkat": "biasa", "jenis": "seragam"})
	_cek(int(lama.get("rating", 0)) > 0 and String(lama.get("posisi", "")) != ""
		and not (lama.get("statistik", {}) as Dictionary).is_empty(), "kartu lama tidak dilengkapi")
	# Semua kartu bawaan punya foto; kartu buatan admin tetap jalan tanpa foto.
	for x in _isi():
		_cek(ResourceLoader.exists(Foto.FOLDER % x["id"]), "foto kartu tidak ada: " + x["id"])

	# Kartu dari dekat, lalu ditutup.
	layar._lihat_kartu(_isi()[1], true)
	await get_tree().create_timer(0.6).timeout
	_cek(_ada(layar, "Sayap Cahaya"), "gaya main tidak tampil di kartu dari dekat")
	await _foto("gacha-dekat")
	_tombol(layar, "Tutup").pressed.emit()
	await get_tree().create_timer(0.2).timeout
	_cek(_tombol(layar, "Tutup") == null, "kartu dari dekat tidak tertutup")

	# Menunggu server: bungkus tampil, tombol kembali tidak membuang kartu yang sedang datang.
	layar._buka_layar(100)
	await get_tree().create_timer(0.5).timeout
	await _foto("gacha-bungkus")
	app._mundur()
	_cek(_layar_buka(layar) != null, "kembali membuang pack yang sedang diundi")
	# Satu kartu.
	layar._data["hasil_daftar"] = [{"item": _isi()[0], "duplikat": false, "kembaliKoin": 0}]
	_layar_buka(layar).hasil(layar._siapkan_hasil(layar._data["hasil_daftar"]))
	await get_tree().create_timer(0.78).timeout
	await _foto("gacha-robek")
	await get_tree().create_timer(2.2).timeout
	_cek(_layar_buka(layar).terbuka, "adegan satu kartu tidak selesai dalam 3 detik")
	_cek(_ada(layar, "Kartu baru untuk koleksimu"), "hasil satu kartu tidak tampil")
	await _foto("gacha-satu")
	_tombol(layar, "Selesai").pressed.emit()
	await get_tree().create_timer(0.2).timeout
	_cek(_layar_buka(layar) == null, "Selesai tidak menutup layar buka pack")
	_cek(_tombol(layar, "Buka 1") != null, "sesudah ditutup tombol buka tidak kembali")

	# Sepuluh kartu, dua dobel; ketukan langsung ke hasilnya.
	var daftar: Array = []
	for i in 10:
		daftar.append({"item": _isi()[i], "duplikat": i < 2, "kembaliKoin": 20 if i < 2 else 0})
	layar._data["hasil_daftar"] = daftar
	layar._data["pity"] = 3
	layar._gambar()
	await get_tree().create_timer(1.75).timeout
	await _foto("gacha-sepuluh-jalan")
	var buka := _layar_buka(layar)
	buka.lewati()
	await get_tree().create_timer(0.4).timeout
	_cek(buka.terbuka, "ketukan tidak melompat ke hasil")
	_cek(_ada(layar, "8 kartu baru, 40 koin kembali"), "ringkasan sepuluh kartu salah")
	var kartu := buka.get_children().filter(func(c) -> bool: return c.has_method("berkilau"))
	_cek(kartu.size() == 10 and kartu.all(func(k) -> bool: return not k.terbalik and is_equal_approx(k.scale.x, 1.0)), "masih ada kartu tertutup")
	await _foto("gacha-sepuluh")
	app._mundur()
	await get_tree().create_timer(0.2).timeout
	_cek(_layar_buka(layar) == null, "tombol kembali tidak menutup hasil")

	# Kurangi gerak: langsung ke hasil, tanpa adegan.
	Settings.kurangi_gerak = true
	layar._data["hasil_daftar"] = daftar.slice(0, 1)
	layar._gambar()
	await get_tree().process_frame
	_cek(_layar_buka(layar) != null and _layar_buka(layar).terbuka, "Kurangi gerak masih memutar adegan")
	_tombol(layar, "Selesai").pressed.emit()
	Settings.kurangi_gerak = false
	# Koin kurang: tombol mati dan diberi tahu kurangnya berapa.
	Data.koin = 40
	layar._gambar()
	await get_tree().process_frame
	_cek(_tombol(layar, "Buka 1").disabled, "tombol buka hidup padahal koin kurang")
	_cek(_ada(layar, "Kurang 60 koin"), "kekurangan koin tidak disebut")
	Data.koin = 1290
	var label: Array = []
	# Tab Komunitas: klub universitas fiktif dan komunitas pemain.
	app._pusat = {"contoh": true, "data": {
		"klubUniversitas": [
			{"id": "univ-arunika", "nama": "Universitas Arunika", "singkat": "ARU", "kota": "Kota Arunika", "julukan": "Surya Gang", "gaya": "Menekan tinggi"},
			{"id": "institut-pelita", "nama": "Institut Pelita Kota", "singkat": "PLT", "kota": "Kota Pelita", "julukan": "Lentera Lapangan", "gaya": "Sabar mengoper"}],
		"saya": {"id": "kom-1", "nama": "Gang Fajar FC", "deskripsi": "Mabar sopan tiap sore",
			"terbuka": true, "klub": {"nama": "Universitas Arunika", "julukan": "Surya Gang"},
			"jumlahAnggota": 12, "batasAnggota": 30, "anggotaSaya": true, "peranSaya": "ketua",
			"anggota": [{"username": "pemain_a", "peran": "ketua", "online": true},
				{"username": "kawan_b", "peran": "anggota", "online": false}],
			"papan": [{"username": "pemain_a", "isi": "Mabar Seru-seruan sore ini"}]},
		"komunitas": [{"id": "kom-1", "nama": "Gang Fajar FC", "anggotaSaya": true,
			"jumlahAnggota": 12, "batasAnggota": 30, "terbuka": true,
			"klub": {"nama": "Universitas Arunika", "julukan": "Surya Gang"}, "papan": []},
			{"id": "kom-2", "nama": "Pasar Bintang", "deskripsi": "Latihan gocek bareng",
			"anggotaSaya": false, "jumlahAnggota": 8, "batasAnggota": 30, "terbuka": true,
			"klub": {"nama": "Institut Bintang Pasar", "julukan": "Anak Pasar"}, "papan": []}]}}
	app.buka_pusat(8, "pemain_a")
	await get_tree().create_timer(0.9).timeout
	label = []
	for c in app._screen.find_children("*", "Label", true, false):
		label.append((c as Label).text)
	_cek(label.any(func(t): return "Gang Fajar FC" in String(t)), "komunitas saya tidak tampil")
	_cek(label.any(func(t): return "Universitas Arunika" in String(t)), "klub universitas fiktif tidak tampil")
	var tombol_kom: Array = []
	for c in app._screen.find_children("*", "Button", true, false):
		tombol_kom.append(c)
	_cek(tombol_kom.any(func(t): return t.text == "Sudah punya komunitas" and t.disabled),
		"tombol gabung komunitas lain tidak mati saat sudah punya komunitas")
	await _foto("sesudah-komunitas")
	print("GACHA ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(1 if gagal else 0)
