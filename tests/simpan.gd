extends Node
## Simpanan aman: simpan lalu muat ulang utuh, berkas utama rusak dipulihkan
## dari cadangan, dan berkas rusak tidak ditimpa simpanan kosong.
## Semua memakai jalur khusus tes, simpanan asli pemain tidak tersentuh.

const DATA_PATH := "user://tes_simpan_data.json"
const SET_PATH := "user://tes_simpan_pengaturan.cfg"
const RUSAK := "isi rusak setengah tertulis {{{"

var salah := 0

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

func _bersih() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for n in d.get_files():
		if n.begins_with("tes_simpan_"):
			DirAccess.remove_absolute("user://" + n)

func _tulis(path: String, isi: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(isi)
	f.close()

func _json(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _ready() -> void:
	# keadaan pemain yang sedang jalan dikembalikan lagi sesudah tes
	var data_lama := [Data.tim.duplicate(true), Data.koin, Data.karier.duplicate(true), Data.misi.duplicate(true),
		Data.rekor.duplicate(true), Data.warna_terbuka.duplicate(), Data.tingkat_terbuka, Data.juara.duplicate(),
		Data.level, Data.xp, Data.runtun, Data.jurus.duplicate(), Data.klub.duplicate(true),
		Data.bintang.duplicate(true), Data.legenda.duplicate(true)]
	var set_lama := [Settings.kecepatan, Settings.assist, Settings.button_scale, Settings.pindahan]

	_bersih()
	_tes_data()
	_tes_data_rusak_tanpa_cadangan()
	_tes_data_format_lama()
	_tes_bintang_format_lama()
	_tes_per_akun()
	_tes_pengaturan()
	_tes_pengaturan_rusak_tanpa_cadangan()
	_tes_data_rusak_sebagian()
	_tes_pengaturan_rusak_sebagian()
	_bersih()

	Data.tim = data_lama[0]
	Data.koin = data_lama[1]
	Data.karier = data_lama[2]
	Data.misi = data_lama[3]
	Data.rekor = data_lama[4]
	Data.warna_terbuka = data_lama[5]
	Data.tingkat_terbuka = data_lama[6]
	Data.juara = data_lama[7]
	Data.level = data_lama[8]
	Data.xp = data_lama[9]
	Data.runtun = data_lama[10]
	Data.jurus = data_lama[11]
	Data.klub = data_lama[12]
	Data.bintang = data_lama[13]
	Data.legenda = data_lama[14]
	Settings.kecepatan = set_lama[0]
	Settings.assist = set_lama[1]
	Settings.button_scale = set_lama[2]
	Settings.pindahan = set_lama[3]
	print("SIMPAN: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)

func _tes_data() -> void:
	Data.koin = 12345
	Data.tim["nama"] = "Tim Uji Aman"
	_cek(Data.simpan(DATA_PATH), "simpan pertama berhasil")
	_cek(not FileAccess.file_exists(DATA_PATH + ".sementara"), "berkas sementara tidak tertinggal")
	_cek(int(_json(DATA_PATH).get("versi", 0)) == Data.VERSI_FORMAT, "nomor versi format tertulis")
	Data.koin = 0
	Data.tim["nama"] = "Berubah"
	_cek(Data.muat(DATA_PATH) and Data.koin == 12345 and Data.tim["nama"] == "Tim Uji Aman",
		"simpan lalu muat ulang utuh: koin %d nama %s" % [Data.koin, Data.tim["nama"]])

	# simpanan kedua mencadangkan simpanan baik sebelumnya
	Data.koin = 22222
	_cek(Data.simpan(DATA_PATH), "simpan kedua berhasil")
	_cek(int(_json(DATA_PATH + ".cadangan").get("koin", 0)) == 12345, "cadangan berisi simpanan baik terakhir")

	# simpan lagi tanpa perubahan (pindah layar, resize) tidak menulis
	# ulang berkas dan tidak memutar cadangan: revisi tetap, cadangan
	# tetap simpanan sebelumnya, bukan salinan isi sekarang
	var revisi_lama := Data.revisi
	_cek(Data.simpan(DATA_PATH) and Data.revisi == revisi_lama
		and int(_json(DATA_PATH + ".cadangan").get("koin", 0)) == 12345,
		"simpan tanpa perubahan tidak menulis ulang dan cadangan tidak berputar")

	# berkas utama rusak: dipulihkan dari cadangan, yang rusak diamankan
	_tulis(DATA_PATH, RUSAK)
	Data.koin = 0
	_cek(Data.muat(DATA_PATH) and Data.koin == 12345, "berkas utama rusak dipulihkan dari cadangan: koin %d" % Data.koin)
	_cek(int(_json(DATA_PATH).get("koin", 0)) == 12345, "berkas utama kembali utuh sesudah pemulihan")
	_cek(FileAccess.get_file_as_string(DATA_PATH + ".rusak") == RUSAK, "berkas rusak diamankan ke .rusak, tidak ditimpa")
	_cek(FileAccess.file_exists(DATA_PATH + ".cadangan"), "cadangan tetap ada sesudah pemulihan")

func _tes_data_rusak_tanpa_cadangan() -> void:
	_bersih()
	_tulis(DATA_PATH, RUSAK)
	Data.koin = 777
	_cek(not Data.muat(DATA_PATH), "rusak tanpa cadangan: muat mengaku tidak ada simpanan")
	_cek(not FileAccess.file_exists(DATA_PATH), "berkas rusak dipindahkan, bukan ditimpa di tempat")
	# simpanan keadaan bawaan di akhir _ready tidak boleh menimpa berkas rusak
	_cek(Data.simpan(DATA_PATH) and int(_json(DATA_PATH).get("koin", 0)) == 777, "simpanan baru tertulis sesudah berkas rusak diamankan")
	_cek(FileAccess.get_file_as_string(DATA_PATH + ".rusak") == RUSAK, "berkas rusak tetap utuh sesudah simpanan baru")

func _tes_data_format_lama() -> void:
	_bersih()
	# simpanan versi lama tanpa nomor versi format tetap dibaca
	_tulis(DATA_PATH, JSON.stringify({"tim": Data.tim_awal(), "koin": 555}))
	Data.koin = 0
	_cek(Data.muat(DATA_PATH) and Data.koin == 555, "simpanan format lama tanpa nomor versi tetap termuat")
	_cek(Data.simpan(DATA_PATH) and int(_json(DATA_PATH).get("versi", 0)) == Data.VERSI_FORMAT,
		"simpanan format lama naik versi saat disimpan lagi")

## Bintang format lama hanya menyimpan jumlah: n dimigrasi menjadi n bintang
## pertama. Sesudah disimpan sebagai versi baru, bitmask-nya dibaca apa adanya
## dan tidak dimigrasi ulang (nilai 2 berarti hanya bintang kedua).
func _tes_bintang_format_lama() -> void:
	_bersih()
	_tulis(DATA_PATH, JSON.stringify({"versi": 1, "tim": Data.tim_awal(), "koin": 555,
		"bintang": {"0": 1, "1": 2, "2": 3, "3": 0}}))
	_cek(Data.muat(DATA_PATH) and Data.mask_bintang(0) == 0b001 and Data.mask_bintang(1) == 0b011
		and Data.mask_bintang(2) == 0b111 and Data.mask_bintang(3) == 0 and Data.total_bintang() == 6
		and Data.bintang_ke(1, 0) and Data.bintang_ke(1, 1) and not Data.bintang_ke(1, 2),
		"bintang versi 1 jumlah n menjadi n bintang pertama: %s" % str(Data.bintang))
	_cek(Data.simpan(DATA_PATH) and int(_json(DATA_PATH).get("versi", 0)) == Data.VERSI_FORMAT
		and int(_json(DATA_PATH)["bintang"]["1"]) == 0b011,
		"hasil migrasi bintang tertulis sebagai bitmask versi baru")
	# bintang ketiga saja di format baru harus bertahan persis, bukan jadi jumlah
	Data.bintang = {"0": 0b100, "1": 0b010}
	_cek(Data.simpan(DATA_PATH), "simpan bitmask bintang ketiga saja berhasil")
	Data.bintang = {}
	_cek(Data.muat(DATA_PATH) and Data.mask_bintang(0) == 0b100 and Data.mask_bintang(1) == 0b010
		and not Data.bintang_ke(0, 0) and Data.bintang_ke(0, 2) and Data.babak_terbuka(1),
		"bitmask format baru termuat apa adanya, tidak dimigrasi ulang: %s" % str(Data.bintang))
	# format paling lama tanpa nomor versi: jumlahnya juga dimigrasi
	_bersih()
	_tulis(DATA_PATH, JSON.stringify({"tim": Data.tim_awal(), "koin": 555, "bintang": {"4": 2}}))
	_cek(Data.muat(DATA_PATH) and Data.mask_bintang(4) == 0b011,
		"bintang format lama tanpa nomor versi menjadi dua bintang pertama")

## Save lokal terpisah per akun: akun B tidak mewarisi progres akun A,
## dan kembali ke A memuat lagi progres A. Offline tetap berkasnya sendiri.
func _tes_per_akun() -> void:
	var a := "user://tes_simpan_akun_a.json"
	var b := "user://tes_simpan_akun_b.json"
	var c := "user://tes_simpan_akun_c.json"
	_cek(Data.jalur_akun("Budi") != Data.jalur_akun("Sari")
		and not Data.jalur_akun("Budi").contains("Budi")
		and Data.jalur_akun("Budi") != Data.PATH,
		"jalur save tiap akun beda, nama tidak terbaca, bukan berkas offline")
	Data.pakai_jalur(a)
	Data.koin = 111
	Data.tim["nama"] = "Tim A"
	Data.simpan()
	Data.pakai_jalur(b)
	_cek(Data.koin == 0 and String(Data.tim.get("nama", "")) != "Tim A",
		"akun B mulai dari bawaan, bukan save akun A: koin %d" % Data.koin)
	Data.koin = 222
	Data.simpan()
	Data.pakai_jalur(a)
	_cek(Data.koin == 111 and String(Data.tim.get("nama", "")) == "Tim A",
		"kembali ke akun A memuat progres A lagi")
	Data.pakai_jalur(c, true)
	_cek(Data.koin == 111, "benih dari save aktif hanya bila diminta terang terangan")
	Data.pakai_jalur(b)
	_cek(Data.koin == 222, "progres akun B utuh sesudah bolak balik")
	Data.pakai_jalur(Data.PATH)
	_cek(Data.jalur_aktif == Data.PATH, "keluar akun kembali ke save offline")

func _tes_pengaturan() -> void:
	_bersih()
	Settings.kecepatan = 2
	Settings.assist = 1
	_cek(Settings.save_settings(SET_PATH), "simpan pengaturan pertama berhasil")
	_cek(not FileAccess.file_exists(SET_PATH + ".sementara"), "berkas sementara pengaturan tidak tertinggal")
	var c := ConfigFile.new()
	_cek(c.load(SET_PATH) == OK and int(c.get_value("main", "versi_format", 0)) == Settings.VERSI_FORMAT,
		"nomor versi format pengaturan tertulis")
	Settings.kecepatan = -2
	_cek(Settings.save_settings(SET_PATH), "simpan pengaturan kedua berhasil")
	Settings.kecepatan = 0
	Settings.assist = 0
	_cek(Settings.load_settings(SET_PATH) and Settings.kecepatan == -2 and Settings.assist == 1,
		"pengaturan simpan lalu muat ulang utuh: kecepatan %d assist %d" % [Settings.kecepatan, Settings.assist])

	_tulis(SET_PATH, RUSAK)
	Settings.kecepatan = 0
	_cek(Settings.load_settings(SET_PATH) and Settings.kecepatan == 2,
		"pengaturan rusak dipulihkan dari cadangan: kecepatan %d" % Settings.kecepatan)
	_cek(FileAccess.get_file_as_string(SET_PATH + ".rusak") == RUSAK, "pengaturan rusak diamankan ke .rusak")
	_cek(FileAccess.file_exists(SET_PATH + ".cadangan"), "cadangan pengaturan tetap ada sesudah pemulihan")

func _tes_pengaturan_rusak_tanpa_cadangan() -> void:
	_bersih()
	_tulis(SET_PATH, RUSAK)
	_cek(not Settings.load_settings(SET_PATH), "pengaturan rusak tanpa cadangan: muat mengaku tidak ada")
	Settings.kecepatan = 1
	_cek(Settings.save_settings(SET_PATH), "pengaturan baru tertulis sesudah berkas rusak diamankan")
	_cek(FileAccess.get_file_as_string(SET_PATH + ".rusak") == RUSAK, "pengaturan rusak tetap utuh sesudah simpanan baru")
	Settings.kecepatan = 0
	_cek(Settings.load_settings(SET_PATH) and Settings.kecepatan == 1, "pengaturan baru termuat utuh")

## Simpanan rusak sebagian: tipe salah, angka di luar rentang, kunci hilang.
## Muat tidak boleh error, nilai dijepit atau diganti bawaan, dan karier yang
## strukturnya rusak dikosongkan supaya bisa dimulai lagi, bukan macet.
func _tes_data_rusak_sebagian() -> void:
	_bersih()
	_tulis(DATA_PATH, JSON.stringify({"versi": 2, "koin": "banyak", "tingkat_terbuka": 99,
		"juara": [0, 3, "x", 3, 99], "warna_terbuka": [10, "x", 99, 10],
		"level": 999, "xp": -50, "runtun": [], "jurus": ["kilat", 123, "kilat"],
		"rekor": {"tembak": "x", "oper": 99999999},
		"bintang": {"0": 7, "99": 7, "x": 7},
		"tim": {"id": "kamu", "nama": 123, "jersey": "bukan warna", "motif": 99, "kekuatan": 7,
			"latih": {"lari": 99, "tembak": "x", "asing": 3},
			"pemain": ["rusak", {"nama": 5, "nomor": 999, "mampu": {"lari": 999}, "tampil": "x"}]},
		"karier": {"tingkat": 99, "tim": [], "laga": "x", "fase": "grup"},
		"misi": {"tanggal": Data._hari(), "daftar": "rusak"},
		"klub": {"catatan": "rusak", "piala": {"1": "x", "3": 2}, "riwayat": "x"},
		"legenda": {"fase": "aneh", "aku": "x"}}))
	_cek(Data.muat(DATA_PATH), "simpanan rusak sebagian tetap termuat tanpa error")
	_cek(Data.koin == 0 and Data.tingkat_terbuka == 5 and Data.juara == [3] and Data.warna_terbuka == [10],
		"koin salah tipe jadi 0, tingkat dijepit 5, juara dan warna disaring: %d %d %s %s" % [Data.koin, Data.tingkat_terbuka, str(Data.juara), str(Data.warna_terbuka)])
	_cek(Data.level == 40 and Data.xp == 0 and Data.runtun == 0 and Data.jurus == ["kilat"],
		"level dijepit, xp dan runtun aman, jurus disaring: %d %d %d %s" % [Data.level, Data.xp, Data.runtun, str(Data.jurus)])
	_cek(Data.tim["nama"] == "Tim" and Data.tim["jersey"] == "c8102e" and Data.tim["motif"] == Data.MOTIF_NAMA.size() - 1
		and Data.tim["latih"] == {"lari": 5, "tembak": 0} and Data.tim["pemain"][1]["nomor"] == 99
		and Data.tim["pemain"][1]["mampu"]["lari"] == 99 and Data.tim["pemain"][1]["mampu"]["oper"] == 60,
		"isi tim rusak sebagian dirapikan: %s" % str(Data.tim["latih"]))
	_cek(Data.karier.is_empty() and Data.misi.is_empty() and Data.legenda.is_empty() and Data.bintang == {"0": 7}
		and Data.rekor["tembak"] == 0 and not Data.klub.has("catatan") and Data.klub["piala"]["3"] == 2,
		"karier, misi, dan legenda rusak dikosongkan untuk dimulai lagi")
	Data.mulai_karier(Data.tingkat_terbuka)
	_cek(Data.laga_berikut() >= 0 and Data.lawan(99, 99, RandomNumberGenerator.new())["nama"] != "",
		"karier bisa dimulai lagi dan lawan di luar rentang dijepit")
	_cek(Data.tim_laga(Data.tim)["nama"] == "Tim" and Data.tim["pemain"].size() >= 10,
		"tim hasil rapihan bisa dipakai laga")
	# karier yang hanya rusak sebagian diteruskan, bukan dibuang
	var karier := Data.karier.duplicate(true)
	karier["grup"] = "rusak"
	karier["tim"][1] = "rusak"
	karier["laga"][0]["skor"] = "rusak"
	_bersih()
	_tulis(DATA_PATH, JSON.stringify({"versi": 2, "tim": Data.tim_awal(), "koin": 9, "karier": karier}))
	_cek(Data.muat(DATA_PATH) and not Data.karier.is_empty() and Data.laga_berikut() >= 0
		and Data.karier["grup"] == [[0, 1, 2, 3], [4, 5, 6, 7]] and Data.karier["laga"][0]["skor"] == null,
		"karier rusak sebagian diteruskan dengan grup dan skor dibersihkan")
	# karier pemain rusak sebagian diteruskan, karier tim lama tetap terbaca
	const L = preload("res://scripts/legenda.gd")
	L.baru({"nama": "Rangga", "nomor": 10, "posisi": 4}, 2)
	var legenda_rusak := Data.legenda.duplicate(true)
	legenda_rusak.erase("ini")
	legenda_rusak.erase("tugas")
	legenda_rusak.erase("hasil_musim")
	legenda_rusak["tawaran"] = [{"tingkat": 99, "klub": 99}, "rusak"]
	legenda_rusak["fase"] = "final"
	_bersih()
	_tulis(DATA_PATH, JSON.stringify({"versi": 2, "tim": Data.tim_awal(), "koin": 9, "karier": karier, "legenda": legenda_rusak}))
	_cek(Data.muat(DATA_PATH) and not Data.legenda.is_empty() and not L.berikut().is_empty()
		and Data.legenda["ini"]["laga"] == 0 and Data.legenda["tugas"]["jenis"] == "oper"
		and Data.legenda["fase"] == "liga" and Data.laga_berikut() >= 0,
		"karier pemain rusak sebagian diteruskan dan karier tim lama tetap terbaca")
	# kunci yang hilang semua: bawaan aman
	_bersih()
	_tulis(DATA_PATH, JSON.stringify({"koin": 42}))
	_cek(Data.muat(DATA_PATH) and Data.koin == 42 and Data.tim.is_empty() and Data.tingkat_terbuka == 1
		and Data.karier.is_empty() and Data.level == 1, "simpanan tanpa kunci lain memakai bawaan aman")

func _tes_pengaturan_rusak_sebagian() -> void:
	_bersih()
	Settings.pantulan = false
	_tulis(SET_PATH, """[main]
versi_format=1
assist=99
button_scale="lebar"
susunan=123
half_minutes=99
level=-9
kecepatan="cepat"
suara="ya"
kamera=99
nama_pemain=99
vs={"cara": "x", "kiri": 999, "kanan": -5, "kit": ["x", 9], "lapangan": "aneh", "gugur": "ya"}
[grafis]
grafis=99
quality=99
fps_batas=17
baris=-50
bayangan=99
penonton=99
pantulan="ya"
halus_tepi=1
otomatis="ya"
hemat_baterai=0
tangga=999
versi="%s"
""" % Settings.VERSI_TANGGA)
	_cek(Settings.load_settings(SET_PATH), "pengaturan rusak sebagian tetap termuat tanpa error")
	_cek(Settings.assist == 2 and Settings.button_scale == 1.0 and Settings.susunan == "umum"
		and Settings.half_minutes == 3 and Settings.level == 0 and Settings.kecepatan == 0
		and Settings.suara and Settings.kamera == 4 and Settings.nama_pemain == 3,
		"assist dan indeks lain dijepit, tipe salah jadi bawaan: assist %d babak %d" % [Settings.assist, Settings.half_minutes])
	_cek(Settings.vs == {"cara": 0, "kiri": 40, "kanan": 0, "kit": [0, 1], "lapangan": "gor", "gugur": false},
		"pilihan VS rusak sebagian dirapikan: %s" % str(Settings.vs))
	_cek(Settings.grafis == 4 and Settings.quality == 1 and Settings.fps_batas == 60 and Settings.baris == 0
		and Settings.bayangan == 2 and Settings.penonton == 2 and Settings.tangga == 7 and not Settings.pantulan,
		"bagian grafis dijepit semua: grafis %d penonton %d tangga %d" % [Settings.grafis, Settings.penonton, Settings.tangga])
	# tingkat hemat yang tersimpan versi lama dibuang, supaya gambar mulai dari yang terbaik
	_tulis(SET_PATH, "[main]\nversi_format=1\n[grafis]\ngrafis=2\ntangga=5\nversi=\"lama\"\n")
	_cek(Settings.load_settings(SET_PATH) and Settings.tangga == 0, "tingkat hemat dari versi lama dibuang: %d" % Settings.tangga)
	# Susunan tombol stik rusak (dua fungsi satu tombol, nama asing)
	# kembali ke bawaan; susunan tukar yang sah tetap dipakai.
	_bersih()
	_tulis(SET_PATH, "[main]\nversi_format=1\npad_tombol={\"oper\": \"A\", \"umpan\": \"A\", \"tembak\": \"ZZ\"}\n")
	_cek(Settings.load_settings(SET_PATH) and Settings.pad_tombol == Settings.PAD_AWAL,
		"susunan tombol stik rusak tidak kembali ke bawaan: %s" % str(Settings.pad_tombol))
	_bersih()
	_tulis(SET_PATH, "[main]\nversi_format=1\npad_tombol={\"oper\": \"B\", \"umpan\": \"A\"}\n")
	_cek(Settings.load_settings(SET_PATH) and Settings.pad_tombol["oper"] == "B" and Settings.pad_tombol["umpan"] == "A"
		and Settings.pad_tombol["jurus"] == "R3",
		"susunan tombol stik sah tidak dipakai: %s" % str(Settings.pad_tombol))
	_bersih()
	_tulis(SET_PATH, "[main]\nversi_format=1\nassist=-5\nhalf_minutes=4\n")
	_cek(Settings.load_settings(SET_PATH) and Settings.assist == 0 and Settings.half_minutes == 3,
		"assist negatif dijepit 0 dan lama babak asing jadi 3 menit")
