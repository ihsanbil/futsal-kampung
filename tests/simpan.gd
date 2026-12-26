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
	_tes_pengaturan()
	_tes_pengaturan_rusak_tanpa_cadangan()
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
