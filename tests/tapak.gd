extends Node3D
## Selip telapak pada laju tetap: tiap arah dan laju, dengan dan tanpa bola.
const Pemain = preload("res://scripts/player.gd")
class Bola extends Node3D:
	var holder = null
	var in_hands := false
	func kecepatan() -> Vector3:
		return Vector3.ZERO
	func colek(_f, _s) -> Array:
		return [[0.0, "punggung"], [0.0, "punggung"]]
class Laga extends Node3D:
	var ball
	var celebrate_p = null
	var state := "play"
	var team_players := [[], []]
func _ready() -> void:
	var g := Laga.new()
	add_child(g)
	g.ball = Bola.new()
	g.add_child(g.ball)
	var p = Pemain.new()
	g.add_child(p)
	p.setup(g, 0, 2, {}, 0)
	var r = preload("res://tests/perekam.gd").new()
	r.tulang = ["ball_l", "ball_r"]
	p.lirik.get_parent().add_child(r)
	var gagal := 0
	# tulang bantu lengan harus dihitung paling akhir; kalau tidak, bahunya tertinggal satu bingkai atau kempis
	var urut: Array = p.lembut.get_parent().get_children().filter(func(x) -> bool: return x is SkeletonModifier3D and x != r)
	if urut.is_empty() or urut[-1].name != "Otot":
		gagal += 1
		print("GAGAL pengubah kerangka terakhir bukan Otot: ", urut)
	for bawa in [false, true]:
		for arah in ([Vector2(0, 1)] if bawa else [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(0.7, -0.7)]):
			for laju in ([1.4, 2.5, 3.5, 4.7, 6.4] if arah.y == 1.0 else [1.0, 2.2, 3.4]):
				g.ball.holder = p if bawa else null
				p.taruh(Vector3.ZERO, Vector3(0, 0, 1))
				p.set_physics_process(false)
				p.set_process(false)
				var lama := {}
				var s := []
				var tinggi := []
				for i in 150:
					# gerak tetap tanpa percepatan
					p.velocity = Vector3(arah.x, 0, arah.y) * laju
					p.global_position += p.velocity / 60.0
					p.facing = Vector3(0, 0, 1)
					p._niat = p.velocity
					p._niat_arah = p.facing
					p._hadap_ada = arah.y < 1.0
					p.tegang = 1.0 if arah.y < 1.0 else 0.0
					p._process(1.0 / 60.0)
					await get_tree().process_frame
					if i < 60:
						continue
					var a := {}
					for b in ["ball_l", "ball_r"]:
						a[b] = r.pose[b].origin
					var k := "ball_l" if a["ball_l"].y < a["ball_r"].y else "ball_r"
					if lama.has(k) and a[k].y < 0.055 and lama[k].y < 0.055:
						var d: Vector3 = a[k] - lama[k]
						s.append(Vector2(d.x, d.z).length() * 60.0)
						tinggi.append(a[k].y)
					lama = a
				if s.is_empty():
					gagal += 1
					print("GAGAL bawa=%s arah=%s laju=%.1f: telapak tidak pernah menyentuh lantai" % [bawa, arah, laju])
					continue
				s.sort()
				tinggi.sort()
				print("bawa=%s arah=%s laju=%.1f selip median %.2f p75 %.2f p90 %.2f tinggi %.3f..%.3f" % [bawa, arah, laju, s[s.size() / 2], s[int(s.size() * 0.75)], s[int(s.size() * 0.9)], tinggi[0], tinggi[-1]])
	get_tree().quit(1 if gagal > 0 else 0)
