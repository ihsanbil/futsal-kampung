extends Node
## Mencari momen: menjalankan laga tanpa gambar dan mencatat gol, siapa, sejauh apa, dan gocekan sebelumnya.
const Match = preload("res://scripts/match.gd")
const Joki = preload("res://tools/film/joki.gd")
func _ready() -> void:
	for b in OS.get_environment("BENIH").split(","):
		seed(int(b))
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		Settings.pilih_grafis(3)
		Settings.otomatis = false
		Settings.komentar = false
		get_viewport().disable_3d = true
		var m = Match.new({"mode": "laga", "lapangan": OS.get_environment("LAPANGAN"), "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
		add_child(m)
		m.rng.seed = int(b)
		Settings.level = 0
		var joki = Joki.new(m)
		if OS.has_environment("GOCEK"):
			joki.gocekan = Array(OS.get_environment("GOCEK").split("+"))
		var kecele := 0
		var skor := [0, 0]
		var gocek := []
		var lalu := {}
		for i in int(OS.get_environment("N")):
			await get_tree().process_frame
			joki.langkah()
			if int(m.stats["kecele"]) != kecele:
				kecele = int(m.stats["kecele"])
				gocek.append("%d:KECELE" % i)
			for p in m.semua:
				var g: String = p.gocek_jenis if p.gocek_t > 0.0 else ""
				if g != "" and lalu.get(p, "") != g:
					gocek.append("%d:%s:%s" % [i, p.nama, g])
				lalu[p] = g
			if m.score != skor:
				skor = m.score.duplicate()
				if skor[0] + skor[1] > 0: gocek.append("--")
				print("GOL benih %s bingkai %d skor %s oleh %s jarak %.1f cara %s gocek %s" % [b, i, skor, m._last_kicker.nama if m._last_kicker else "?", m._jarak_tembak, m._last_kick, " ".join(gocek.slice(-6))])
		print("SELESAI ", b, " bola ", m.ball.global_position)
		m.queue_free()
		await get_tree().process_frame
	get_tree().quit()
