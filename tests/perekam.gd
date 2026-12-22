extends SkeletonModifier3D
## Merekam pose akhir (setelah semua penghalus). Pose dari luar proses ini selalu pose klip mentah.
var pose := {}
var tulang := []
func _process_modification() -> void:
	var sk := get_skeleton()
	for b in tulang:
		pose[b] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))
