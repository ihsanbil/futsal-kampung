extends Node
## Pengatur kelancaran diuji dengan meniru HP: layar menunggu ketukan 60 Hz, beban gambar sebanding jumlah piksel.
const Lancar = preload("res://scripts/lancar.gd")
var gagal := 0

func _ready() -> void:
	# [nama, sisi pendek layar, ms prosesor, ms gambar pada 1080 baris, HP bisa mengukur kartu grafis]
	for h in [["HP kencang", 1080.0, 6.0, 9.0, true], ["HP sedang", 1080.0, 9.0, 30.0, true], ["HP sedang tanpa ukuran", 1080.0, 9.0, 30.0, false],
			["layar 1440", 1440.0, 9.0, 20.0, false], ["prosesor lemah", 1080.0, 24.0, 8.0, true], ["prosesor lemah tanpa ukuran", 1080.0, 24.0, 8.0, false]]:
		Settings.quality = 1
		Settings.skala_3d = 1.0
		Settings.hemat = 0
		var l := Lancar.new(get_viewport(), h[1])
		var ms := 0.0
		var awal := 0.0
		for i in 14:
			var gpu: float = h[3] * pow(l.skala * h[1] / 1080.0, 2.0) * [1.0, 0.9, 0.8, 0.72][l.hemat]
			ms = ceilf(maxf(h[2], gpu) / 16.667) * 16.667
			if i == 0:
				awal = ms
			l.nilai(ms / 1000.0, gpu if h[4] else 0.0)
		print("  %-28s %.0f -> %.0f fps, gambar %d baris, hemat %d" % [h[0], 1000.0 / awal, 1000.0 / ms, l.skala * h[1], l.hemat])
		if String(h[0]).begins_with("prosesor"):
			_cek(l.skala >= l.atas * 0.79, h[0] + ": gambar dikorbankan percuma")
		else:
			_cek(ms < 17.0, h[0] + ": tidak sampai 60 fps")
		_cek(l.skala * h[1] <= Lancar.PETAK + 1.0 and l.skala * h[1] >= 500.0, h[0] + ": resolusi di luar batas")
	Settings.skala_3d = 1.0
	Settings.hemat = 0
	print("LANCAR ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)
