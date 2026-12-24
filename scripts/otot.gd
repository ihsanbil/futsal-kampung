extends SkeletonModifier3D
## Tulang bantu lengan atas, supaya kulit dan kausnya tidak kempis atau terpelintir saat lengan diangkat.
## otot_bahu berputar setengah dari ayunan lengan; otot_atas memuntir paling jauh sebatas sendi manusia; otot_tengah di antaranya.
## Lengan atas dan lengan bawah sendiri tidak diubah. Harus menjadi pengubah kerangka yang terakhir.

const PUNTIR := 1.35      # radian, batas puntiran di dekat bahu dari sikap istirahat

var _t := []          # [bahu, atas, tengah, lengan atas, putaran istirahat, poros lengan di ruang selangka, puntiran terakhir]

func _process_modification_with_delta(_dt: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _t.is_empty():
		for s in ["l", "r"]:
			var a := sk.find_bone("upperarm_" + s)
			var q0 := sk.get_bone_rest(a).basis.get_rotation_quaternion()
			_t.append([sk.find_bone("otot_bahu_" + s), sk.find_bone("otot_atas_" + s), sk.find_bone("otot_tengah_" + s), a, q0,
				(q0 * sk.get_bone_rest(sk.find_bone("lowerarm_" + s)).origin).normalized(), 0.0])
	for it in _t:
		var q0: Quaternion = it[4]
		var poros: Vector3 = it[5]
		var q := sk.get_bone_pose_rotation(it[3]) * q0.inverse()
		# puntiran diikuti terus dari bingkai sebelumnya, jadi tidak meloncat dari +180 ke -180 derajat
		var p: float = it[6] + wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(poros), q.w) - it[6], -PI, PI)
		if absf(p) > 1.5 * PI:
			p = wrapf(p, -PI, PI)
		it[6] = p
		var ayun := q * Quaternion(poros, -p)
		var batas := PUNTIR * tanh(p / PUNTIR)
		sk.set_bone_pose_rotation(it[0], Quaternion.IDENTITY.slerp(ayun, 0.5) * Quaternion(poros, batas * 0.5) * q0)
		sk.set_bone_pose_rotation(it[1], ayun * Quaternion(poros, batas) * q0)
		sk.set_bone_pose_rotation(it[2], ayun * Quaternion(poros, (batas + p) * 0.5) * q0)
		var letak := sk.get_bone_pose_position(it[3])
		for i in 3:
			sk.set_bone_pose_position(it[i], letak)
