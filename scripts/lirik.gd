extends SkeletonModifier3D
## Kepala, leher, dan sedikit bahu mengikuti bola setelah klip gerakan dihitung.

var sasaran := Vector3.ZERO
var kuat := 1.0
var _w := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _laju := Vector2.ZERO
var _tulang := []          # [indeks, porsi]

func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _tulang.is_empty():
		for it in [["spine_03", 0.16], ["neck_01", 0.32], ["Head", 0.42]]:
			_tulang.append([sk.find_bone(it[0]), it[1]])
	_w = move_toward(_w, kuat, dt * 4.0)
	var kepala := sk.get_bone_global_pose(_tulang[2][0])
	var d := sk.global_transform.affine_inverse() * sasaran - kepala.origin
	var yaw := atan2(d.x, d.z)
	# bola di belakang: kepala kembali ke depan, bukan berputar seperti burung hantu
	var depan := 1.0 - smoothstep(1.9, 2.6, absf(yaw))
	var ty := clampf(yaw, -1.25, 1.25) * depan
	var tp := clampf(atan2(-d.y, Vector2(d.x, d.z).length()) - 0.12, -0.4, 0.5) * depan
	# pegas redam kritis: kepala mulai dan berhenti menoleh dengan halus
	var w := 13.0
	var x := Vector2(_yaw - ty, _pitch - tp)
	var dorong := (_laju + x * w) * dt
	var l := exp(-w * dt)
	_laju = (_laju - dorong * w) * l
	x = (x + dorong) * l
	_yaw = ty + x.x
	_pitch = tp + x.y
	if _w < 0.01:
		return
	for it in _tulang:
		var g := sk.get_bone_global_pose(it[0])
		var q := Basis(Vector3.UP, _yaw * _w * it[1]) * Basis(Vector3.RIGHT, _pitch * _w * it[1])
		g.basis = q * g.basis
		sk.set_bone_global_pose(it[0], g)
