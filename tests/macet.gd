extends Node
## Cari bola mati yang macet: pelanggaran di banyak titik, saat penggiring diam, mengayun operan,
## mengayun tembakan, atau mengocek. Pemain manusia tidak menyentuh apa pun.
## Jalankan: godot --headless --fixed-fps 60 --path . res://tests/macet.tscn   (BENIH=1)
const Match = preload("res://scripts/match.gd")
var m

func _ready() -> void:
	var benih := int(OS.get_environment("BENIH")) if OS.get_environment("BENIH") != "" else 1
	seed(benih)
	var rng := RandomNumberGenerator.new()
	rng.seed = benih
	var macet := {}
	var n := 0
	# BAGIAN=0..2 membagi pekerjaan ke beberapa proses
	var bagian := OS.get_environment("BAGIAN")
	for tim in 2:
		for gerak in ["diam", "oper", "tembak", "gocek"]:
			for i in 6:
				if bagian != "" and i % 3 != int(bagian):
					continue
				m = Match.new({"mode": "laga", "lapangan": "gang", "tim": [Data.tim_laga(Data.tim_awal()), Data.tim_laga(Data.lawan(1 + i % 5, 1, rng))]})
				add_child(m)
				m.rng.seed = benih * 100 + i
				m.set_process(false)
				m._on_press("oper")
				for f in 60:
					await get_tree().physics_frame
				m._antre.clear()
				m.state = "play"
				for p in m.players:
					p.siap = false
				var c = m.role_of(tim, 1 + i % 4)
				var a = m.role_of(1 - tim, 1 + (i + 1) % 4)
				var pos := Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-8, 8))
				c.taruh(pos, Vector3(m.attack_sign(tim), 0, 0))
				a.taruh(pos + Vector3(-1.2 * m.attack_sign(tim), 0, 0), c.facing)
				m.ball.place(pos + c.facing * 0.5)
				m._give(c)
				match gerak:
					"oper": m.do_pass(c, c.facing, "biasa")
					"tembak": m.shoot(c, 0.7, 0.0, true)
					"gocek": m.gocek(c, Vector3(0, 0, 1))
				m._pelanggaran(a, c)
				var lama := 0.0
				while m.state in ["kartu", "ambil", "setpiece"] and lama < 21.0:
					await get_tree().physics_frame
					lama += 1.0 / 60.0
				n += 1
				if lama >= 21.0 or c.siap and not m._antre.any(func(x) -> bool: return x["p"] == c):
					var k := "tim%d %s" % [tim, gerak]
					macet[k] = macet.get(k, 0) + 1
				m.queue_free()
				await get_tree().physics_frame
	print("MACET: %d dari %d bola mati %s" % [macet.values().reduce(func(x, y) -> int: return x + y, 0), n, macet])
	print("MACET: SELESAI" if macet.is_empty() else "MACET: GAGAL")
	get_tree().quit(0 if macet.is_empty() else 1)
