extends Node
## Pemilih gerak: rute lari-rem-balik-diam tanpa gambar. Gerak tidak boleh membeku, berdiri harus berdiri,
## laju rekaman harus dekat dengan laju pemain, dan pencariannya harus murah.
const Pemain = preload("res://scripts/player.gd")
const Film = preload("res://tests/film.gd")
class Bola extends Node3D:
	var holder = null
	var in_hands := false
class Laga extends Node3D:
	var ball
	var celebrate_p = null
	var state := "play"
	var score := [0, 0]
	func lelah(_p) -> float: return 0.0
	func jurus(_t, _n) -> bool: return false
	func dikendali(_p) -> bool: return true
func _ready() -> void:
	var g := Laga.new()
	add_child(g)
	g.ball = Bola.new()
	g.add_child(g.ball)
	var p = Pemain.new()
	g.add_child(p)
	p.setup(g, 0, 2, {}, 0)
	p.taruh(Vector3(-6, 0, 0), Vector3(1, 0, 0))
	p.set_physics_process(false)
	p.set_process(false)
	var rinci := OS.get_environment("RINCI") != ""
	var kepala: Array = JSON.parse_string(_kepala())["klip"]
	var beku := 0
	var beku_maks := 0
	var pindah := 0
	var salah_diam := 0
	var beda := []
	var lama := 0
	var fase0 := 0.0
	var n := int(11.0 * 60)
	for i in n:
		var t := i / 60.0
		for x in Film.RUTE:
			if t < x[0]:
				p.move_dir = x[1]
				p.sprinting = x[2]
				p.hadap = p.global_position + Vector3(0, 0, 5) if x[3] else null
				break
		var f0: float = p.padan.f
		p._physics_process(1.0 / 60.0)
		p.padan._bingkai_cari = -1      # semua langkah ini jalan dalam satu bingkai mesin; di game tiap langkah punya bingkai sendiri
		var us := Time.get_ticks_usec()
		p.maju_fase(1.0 / 60.0)
		lama += Time.get_ticks_usec() - us
		var d: float = p.padan.f - f0
		# langkah ajek (siklus.gd) menutupi rekaman bebas: yang tampil fase putarannya, dan itulah yang tidak boleh membeku
		var ajek: bool = p.siklus.penuh()
		if ajek:
			d = wrapf(p.siklus.fase - fase0, -0.5, 0.5) * 24.0
		fase0 = p.siklus.fase
		if absf(d) > 3.0 and not ajek:
			pindah += 1
		beku = beku + 1 if absf(d) < 0.01 else 0
		beku_maks = maxi(beku_maks, beku)
		var s: float = p.flat_speed()
		if s < 0.05 and p.padan.laju() > 0.8:
			salah_diam += 1
		if s > 1.0 and not ajek:
			beda.append(absf(s / maxf(0.1, p.padan.laju() * p.padan.rasio) - 1.0))
		if rinci and i % 6 == 0:
			var k: int = p.padan._klip_ke[int(p.padan.f)]
			print("%.1f laju %.1f rekam %.1f x%.2f  %s%s bingkai %d/%d  beku %d" % [t, s, p.padan.laju(), p.padan.rasio, kepala[k % kepala.size()][0], "c" if k >= kepala.size() else "", int(p.padan.f) - p.padan._batas[k], p.padan._batas[k + 1] - p.padan._batas[k], beku])
	beda.sort()
	print("PADAN pindah %.1f/detik, beku terlama %d bingkai, lari saat diam %d bingkai, beda laju p50 %.2f p90 %.2f, waktu %.0f mikrodetik/bingkai" % [pindah / (n / 60.0), beku_maks, salah_diam, beda[beda.size() / 2], beda[int(beda.size() * 0.9)], float(lama) / n])
	var beres: bool = beku_maks < 8 and salah_diam < 20 and beda[int(beda.size() * 0.9)] < 0.6
	print("PADAN: ", "BERES" if beres else "GAGAL")
	get_tree().quit(0 if beres else 1)
func _kepala() -> String:
	var f := FileAccess.open("res://tools/gerak_bebas.bin", FileAccess.READ)
	return f.get_buffer(f.get_32()).get_string_from_utf8()
