extends Node
## Ukur kehalusan gerakan di laga sungguhan, tiap bingkai, tiap pemain:
##  - sentakan: percepatan sudut tulang di ruang badan. Pose yang meloncat muncul sebagai angka besar.
##  - selip: telapak yang menapak tetapi bergeser di lantai (kaki "berseluncur").
## Jalankan: godot --headless --fixed-fps 60 --path . res://tests/mulus.tscn   (DETIK=30)
const Match = preload("res://scripts/match.gd")
const Perekam = preload("res://tests/perekam.gd")
const TULANG := ["pelvis", "spine_03", "Head", "upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
var m
var lalu := {}
var kejadian := []
var selip := {}
var n := 0
var lama := 20.0
var rekam := {}
var tampak := {}

func _ready() -> void:
	if OS.get_environment("DETIK") != "":
		lama = float(OS.get_environment("DETIK"))
	seed(7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m = Match.new({"mode": "laga", "auto": true, "lapangan": "gang", "tim": [Data.tim_laga(Data.tim), Data.tim_laga(Data.lawan(2, 1, rng))]})
	add_child(m)
	m.rng.seed = int(OS.get_environment("BENIH")) if OS.get_environment("BENIH") != "" else 11
	for p in m.players:
		var r := Perekam.new()
		r.tulang = TULANG + ["ball_l", "ball_r"]
		p.lirik.get_parent().add_child(r)
		rekam[p] = r
	get_tree().process_frame.connect(_ukur)

func _nama_aksi(p) -> String:
	var out := ""
	for i in 2:
		if p.tree.get("parameters/aksi%d/active" % i):
			out += String((p._bt.get_node("aksi_klip%d" % i) as AnimationNodeAnimation).animation).substr(2) + "+"
	return out.trim_suffix("+") if out != "" else "langkah"

func _ukur() -> void:
	n += 1
	for p in m.players:
		var pose: Dictionary = rekam[p].pose
		if pose.is_empty():
			continue
		# di luar layar pose memang diperbarui jarang-jarang
		tampak[p] = int(tampak.get(p, 0)) + 1 if p.tampak else 0
		if tampak[p] < 4:
			lalu.erase(p)
			continue
		var badan: Basis = p.model.global_transform.basis.orthonormalized().inverse()
		var kini := {}
		for b in TULANG:
			kini[b] = (badan * (pose[b] as Transform3D).basis.orthonormalized()).get_rotation_quaternion()
		var kaki := {}
		for b in ["ball_l", "ball_r"]:
			kaki[b] = (pose[b] as Transform3D).origin
		var L: Dictionary = lalu.get(p, {})
		if L.has("w") and n > 30 and not (m.state == "kickoff" and m.state_t < 0.2) and p.global_position.distance_to(L["pos"]) < 0.6:
			var terburuk := 0.0
			var mana := ""
			var w := {}
			for b in TULANG:
				var q: Quaternion = kini[b] * (L["q"][b] as Quaternion).inverse()
				if q.w < 0.0:
					q = -q
				w[b] = Vector3(q.x, q.y, q.z) * 2.0
				var j: float = rad_to_deg((w[b] - L["w"][b]).length())
				if j > terburuk:
					terburuk = j
					mana = b
			kejadian.append([terburuk, mana, _nama_aksi(p), p.role, m._t, p.flat_speed()])
			L["w"] = w
			var mode := "kiper" if p.role == 0 else ("aksi" if _nama_aksi(p) != "langkah" else ("diam" if p.flat_speed() < 0.4 else ("jalan" if p.flat_speed() < 2.5 else ("lari" if p.flat_speed() < 5.0 else "sprint"))))
			var a: Vector3 = kaki["ball_l"]
			var c: Vector3 = kaki["ball_r"]
			var kk := "ball_l" if a.y < c.y else "ball_r"
			var d: Vector3 = kaki[kk] - L["kaki"][kk]
			if kaki[kk].y < 0.06 and L["kaki"][kk].y < 0.06:
				if not selip.has(mode):
					selip[mode] = []
				selip[mode].append(Vector2(d.x, d.z).length() * 60.0)
		else:
			var w0 := {}
			for b in TULANG:
				w0[b] = Vector3.ZERO
			L["w"] = w0
		L["q"] = kini
		L["kaki"] = kaki
		L["pos"] = p.global_position
		lalu[p] = L
	if n > lama * 60:
		get_tree().process_frame.disconnect(_ukur)
		_lapor()

func _lapor() -> void:
	var per := {}
	for k in kejadian:
		var kk: String = ("kiper:" if k[3] == 0 else "") + k[2]
		if not per.has(kk):
			per[kk] = []
		per[kk].append(k[0])
	print("SENTAKAN derajat/bingkai^2   n   median   p95   p99   maks")
	for kk in per:
		var a: Array = per[kk]
		a.sort()
		print("  %-26s %6d %6.1f %6.1f %6.1f %6.1f" % [kk, a.size(), a[a.size() / 2], a[int(a.size() * 0.95)], a[int(a.size() * 0.99)], a[-1]])
	kejadian.sort_custom(func(x, y) -> bool: return x[0] > y[0])
	print("TERBURUK")
	for k in kejadian.slice(0, 400 if OS.has_environment("SEMUA") else 25):
		print("  %5.1f %-11s %-22s peran%d t%.2f laju%.1f" % k)
	print("SELIP telapak m/s: median p90")
	for kk in selip:
		var a: Array = selip[kk]
		a.sort()
		print("  %-8s n%6d %5.2f %5.2f" % [kk, a.size(), a[a.size() / 2], a[int(a.size() * 0.9)]])
	get_tree().quit()
