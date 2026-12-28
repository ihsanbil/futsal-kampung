extends Node
## Pengatur kelancaran diuji dengan meniru HP: layar menunggu ketukan 60 Hz, beban gambar sebanding jumlah piksel.
const Lancar = preload("res://scripts/lancar.gd")
var gagal := 0

func _hp(l, h: Array, n: int) -> float:
	var ms := 0.0
	for i in n:
		var gpu: float = h[3] * pow(l.skala * h[1] / 1080.0, 2.0) * [1.0, 0.9, 0.8, 0.72][l.hemat]
		ms = ceilf(maxf(h[2], gpu) / 16.667) * 16.667
		l.nilai(ms / 1000.0, gpu if h[4] else 0.0)
	return ms

func _hp_hz(l, h: Array, n: int, hz: float) -> float:
	var ms := 0.0
	for i in n:
		var gpu: float = h[3] * pow(l.skala * h[1] / 1080.0, 2.0) * [1.0, 0.9, 0.8, 0.72][l.hemat]
		ms = ceilf(maxf(h[2], gpu) / (1000.0 / hz)) * (1000.0 / hz)
		l.nilai(ms / 1000.0, gpu if h[4] else 0.0)
	return ms

func _ready() -> void:
	Settings.pc = false
	var JagaSkrip = preload("res://scripts/jaga.gd")
	_cek(JagaSkrip.anjuran("Adreno 610", 3.0) == 0, "HP lemah RAM 3GB harus Rendah")
	_cek(JagaSkrip.anjuran("Mali-G52", 4.0) == 0, "HP lemah Mali-G52 harus Rendah")
	_cek(JagaSkrip.anjuran("Adreno 619", 6.0) == 1, "HP standar harus Sedang")
	_cek(JagaSkrip.anjuran("Adreno 619", 4.0) == 0, "RAM 4 GB harus Rendah walau GPU standar")
	_cek(Lancar.tangga_awal(4.0, 0, false) == 2, "RAM 4 GB mulai dua anak tangga hemat")
	_cek(Lancar.tangga_awal(8.0, 0, false) == 0, "RAM besar mulai gambar penuh")
	_cek(Lancar.tangga_awal(4.0, 0, true) == 0, "komputer tidak ikut tangga awal HP")
	Settings.pilih_grafis(1)
	_cek(Lancar.msaa(1) == Viewport.MSAA_DISABLED, "Sedang hemat 1 mematikan penghalus tepi")
	# Lag berat turun dua anak tangga sekaligus, tidak menunggu belasan detik
	var lag_berat := Lancar.new(get_viewport(), 1080.0)
	lag_berat.nilai(1.0 / 30.0, 30.0)
	_cek(lag_berat.langkah_ke >= 2, "lag 30 fps turun dua anak tangga (ke %d)" % lag_berat.langkah_ke)
	_cek(JagaSkrip.anjuran("Adreno 730", 8.0) == 2, "HP bagus harus Tinggi")
	print("  profil awal: lemah Rendah 720, standar Sedang 900, bagus Tinggi 1080")
	# [nama, sisi pendek layar, ms prosesor, ms gambar pada 1080 baris, HP bisa mengukur kartu grafis]
	for h in [["HP kencang", 1080.0, 6.0, 9.0, true], ["HP sedang", 1080.0, 9.0, 30.0, true], ["HP sedang tanpa ukuran", 1080.0, 9.0, 30.0, false],
			["layar 1440", 1440.0, 9.0, 20.0, false], ["prosesor lemah", 1080.0, 24.0, 8.0, true], ["prosesor lemah tanpa ukuran", 1080.0, 24.0, 8.0, false]]:
		Settings.pilih_grafis(1)
		var l := Lancar.new(get_viewport(), h[1])
		var ms := _hp(l, h, 80)
		print("  %-28s %.0f fps, gambar %d baris, hemat %d" % [h[0], 1000.0 / ms, l.skala * h[1], l.hemat])
		if String(h[0]).begins_with("prosesor"):
			_cek(l.skala >= l.atas * 0.99, h[0] + ": gambar dikorbankan percuma")
		else:
			_cek(ms < 17.0, h[0] + ": tidak sampai 60 fps")
		_cek(l.skala * h[1] <= 1081.0 and l.skala * h[1] >= 599.0, h[0] + ": resolusi di luar batas")
	# HP yang sempat berat (panas, aplikasi lain) lalu lancar lagi: ketajamannya kembali
	for ukur in [true, false]:
		Settings.pilih_grafis(1)
		var l := Lancar.new(get_viewport(), 1080.0)
		_hp(l, ["", 1080.0, 9.0, 34.0, ukur], 20)
		var buram: float = l.skala
		_hp(l, ["", 1080.0, 6.0, 8.0, ukur], 90)
		_cek(buram < l.atas * 0.95 and l.langkah_ke <= 1, "sesudah lancar tetap buram (%.2f, anak tangga %d)" % [buram, l.langkah_ke])
		Settings.tangga = 6      # tersimpan buram dari laga kemarin
		l = Lancar.new(get_viewport(), 1080.0)
		_hp(l, ["", 1080.0, 6.0, 8.0, ukur], 90)
		_cek(l.langkah_ke == 0, "laga berikutnya masih buram")
	# Tinggi dan Ultra: seberat apa pun, gambarnya tidak pernah pecah
	for g in [2, 3]:
		for ukur in [true, false]:
			Settings.pilih_grafis(g)
			var l := Lancar.new(get_viewport(), 1080.0)
			_cek(l.skala >= (1.29 if g == 3 else 0.99), "grafis %d: mulai dari %.2f" % [g, l.skala])
			_hp(l, ["", 1080.0, 9.0, 60.0, ukur], 120)
			_cek(l.skala * 1080.0 >= 599.0 and l.hemat == 3, "grafis %d tangga akhir tidak hemat penuh: %d baris, hemat %d" % [g, l.skala * 1080.0, l.hemat])
	# komputer: seberat apa pun tidak pernah di bawah 900 baris, dan yang dikorbankan lebih dulu bayangan
	Settings.pc = true
	for g in [1, 2, 3]:
		for berat in [14.0, 24.0, 60.0]:
			Settings.pilih_grafis(g)
			var l := Lancar.new(get_viewport(), 1080.0)
			_cek(l.skala >= 0.99 and Lancar.msaa(l.hemat) == Viewport.MSAA_4X, "komputer grafis %d: mulai dari %.2f" % [g, l.skala])
			_hp(l, ["", 1080.0, 6.0, berat, true], 120)
			_cek(l.skala * 1080.0 >= 899.0 and Lancar.msaa(l.hemat) != Viewport.MSAA_DISABLED, "komputer grafis %d diburamkan: %d baris" % [g, l.skala * 1080.0])
			_cek(l.skala >= l.atas * 0.99 or l.hemat == 2, "komputer: gambar dikecilkan sebelum bayangannya disederhanakan")
			l.nilai(1.0 / 40.0, 18446741929984.0)
	# Frame pacing: rata-rata 60 fps tetapi 25 persen bingkai tersendat
	# tetap harus menuruni tangga, bukan dinyatakan lancar.
	Settings.pc = false
	Settings.pilih_grafis(1)
	var pacing := Lancar.new(get_viewport(), 1080.0)
	pacing.nilai(1.0 / 60.0, 8.0, 0.25)
	_cek(pacing.langkah_ke > 0, "frame pacing buruk tidak menuruni tangga")
	# Layar 120 Hz dan batas 120 fps dipilih pemain: tangga adaptif harus
	# mengejar 120, bukan berhenti puas di 60. HP ini sanggup 120 sesudah
	# gambar diringankan sedikit; dulu targetnya dikunci 60 jadi tetap 60.
	Settings.pc = false
	Settings.pilih_grafis(1)
	Settings.fps_batas = 120
	var l120 := Lancar.new(get_viewport(), 1080.0)
	var ms120 := _hp_hz(l120, ["", 1080.0, 3.0, 14.0, true], 120, 120.0)
	print("  layar 120 Hz                 %.0f fps, gambar %d baris, hemat %d" % [1000.0 / ms120, l120.skala * 1080.0, l120.hemat])
	_cek(ms120 <= 8.34, "batas 120 fps tidak dikejar tangga adaptif: %.1f ms per bingkai" % ms120)
	_cek(l120.skala * 1080.0 >= 599.0, "mengejar 120 fps gambarnya kelewat kasar")
	Settings.fps_batas = 60
	Settings.pc = OS.has_environment("UJI_PC")
	Settings.pilih_grafis(2)
	# mati: setelan pemain tidak disentuh
	Settings.otomatis = false
	Settings.tangga = 6
	_cek(is_equal_approx(Lancar.new(get_viewport(), 1080.0).skala, 1.0), "otomatis mati tetapi diburamkan")
	Settings.otomatis = true
	Settings.pilih_grafis(2)
	print("LANCAR ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)
