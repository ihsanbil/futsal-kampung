extends Node3D
## Sudut leher dan kepala tiap klip terhadap badan (derajat). miring: ke samping, tunduk: ke depan, toleh: berputar.
const Pemain = preload("res://scripts/player.gd")
func _sudut(b: Basis) -> Vector3:
	return Vector3(rad_to_deg(asin(clampf(-b.y.x, -1, 1))), rad_to_deg(atan2(b.y.z, b.y.y)), rad_to_deg(atan2(b.z.x, b.z.z)))
func _ready() -> void:
	var m: Node3D = Pemain.MODEL.instantiate()
	add_child(m)
	Pemain.dandani(m, {}, 0)
	var ap := Pemain.pasang_gerakan(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for k in ap.get_animation_list():
		if not k.begins_with("g/"):
			continue
		ap.play(k)
		var n := 8
		var t := {}
		for b in ["spine_03", "neck_01", "Head"]:
			t[b] = Vector3.ZERO
		var maks := 0.0
		for i in n:
			ap.seek(ap.current_animation_length * i / n, true)
			for b in t:
				var j := sk.find_bone(b)
				var g := sk.get_bone_global_pose(j).basis.orthonormalized() * sk.get_bone_global_rest(j).basis.orthonormalized().inverse()
				var s := _sudut(g)
				t[b] += s / n
				if b == "Head":
					maks = maxf(maks, absf(s.x))
		print("%-14s dada miring %5.1f tunduk %5.1f | leher %5.1f %5.1f | kepala %5.1f %5.1f toleh %5.1f | miring maks %.1f" % [k, t["spine_03"].x, t["spine_03"].y, t["neck_01"].x, t["neck_01"].y, t["Head"].x, t["Head"].y, t["Head"].z, maks])
	get_tree().quit()
