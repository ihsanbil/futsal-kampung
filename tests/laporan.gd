extends Node
## Laporan kelancaran: hitungan fps, isi yang dikirim, dan kiriman sungguhan ke server web (kalau WEB_UJI diisi).
const Laporan = preload("res://scripts/laporan.gd")
var salah := 0

func _cek(ok: bool, n: String) -> void:
	print("LULUS " if ok else "GAGAL ", n)
	salah += int(not ok)

func _main_kan(mode: String, detik: float, fps: float) -> void:
	for i in int(detik * fps):
		Laporan.bingkai(mode, 1.0 / fps)

func _ready() -> void:
	Laporan.berkas = "user://uji_kelancaran.cfg"
	DirAccess.remove_absolute(Laporan.berkas)
	_cek(Laporan.ukuran("laga").is_empty() and not Laporan.isi().has("laga"), "belum main: tidak ada angka karangan")
	_main_kan("laga", 10.0, 60.0)
	_cek(Laporan.ukuran("laga").is_empty(), "main 10 detik belum cukup untuk diukur")
	_main_kan("laga", 40.0, 60.0)
	_main_kan("laga", 10.0, 20.0)
	Laporan.bingkai("laga", 40.0)      # aplikasi ditinggal sebentar
	var u: Dictionary = Laporan.ukuran("laga")
	_cek(u["fps"] in [52, 53, 54] and u["berat"] == 20 and u["detik"] in range(55, 59), "rata-rata dan saat berat benar, jeda panjang tidak dihitung %s" % u)
	Laporan.simpan()
	_main_kan("jelajah", 30.0, 30.0)
	_cek(Laporan.ukuran("jelajah")["fps"] == 30 and Laporan.ukuran("laga") == u, "Jelajah diukur sendiri, angka laga tetap")
	Laporan.simpan()
	Laporan._detik = {}
	Laporan._sudah_baca = false
	_cek(Laporan.ukuran("laga") == u, "angka laga terakhir masih ada sesudah game dibuka lagi")
	var d: Dictionary = Laporan.isi("  patah saat hujan  ")
	_cek(d["catatan"] == "patah saat hujan" and d["hp"] != "" and d.has("laga"), "isi laporan lengkap")
	_cek(d.keys().all(func(k: String) -> bool: return k in ["versi", "hp", "os", "gpu", "ram", "layar", "mutu", "batas", "tangga", "catatan", "laga", "jelajah"]), "tidak ada data lain yang ikut")
	print(Laporan.bacaan(d))
	_cek(await Laporan.kirim(self, d, "http://127.0.0.1:9") != "", "server mati: pemain diberi tahu, game jalan terus")
	var web := OS.get_environment("WEB_UJI")
	if web != "":
		_cek(await Laporan.kirim(self, d, web) == "", "terkirim ke server web")
		_cek((await Laporan.kirim(self, {"versi": "1.3.1"}, web)).contains("tidak lengkap"), "alasan server sampai ke pemain")
	DirAccess.remove_absolute(Laporan.berkas)
	print("LAPORAN: SELESAI, salah %d" % salah)
	get_tree().quit(int(salah > 0))
