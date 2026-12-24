extends SceneTree
## Menambah dua sikap tangan ke assets/tangan.res.
## "Lemas": tangan yang menggantung, jarinya sedikit menekuk, makin ke kelingking makin menekuk (sikap istirahat Handcraft terlalu lurus).
## "Kartu": tangan wasit memegang kartu; jari mengepal, kartu dijepit di antara jempol
## dan sisi telunjuk. Mulai dari sikap jempol teracung, lalu jempol diturunkan dengan IK sampai menekan kartu.
## Jalankan sesudah bake_tangan.gd: godot --headless --path . -s tools/bake_jepit.gd
## Letak kartu yang dicetak di akhir dipakai oleh scripts/wasit.gd.

const RES := "res://assets/tangan.res"
const JARI := ["index", "middle", "ring", "pinky", "thumb"]
const KARTU := Vector2(0.075, 0.108)
const BINGKAI := 28            # detik 1,4: jempol teracung, jari lain melipat

func _init() -> void:
	var r: Resource = load(RES)
	var klip: Dictionary = r.get_meta("klip")
	var kita: Node = load("res://assets/pemain.glb").instantiate()
	var sk: Skeleton3D = kita.find_children("*", "Skeleton3D", true, false)[0]
	klip["Lemas"] = {"l": _lemas(sk, klip["Rest"]["l"], "l"), "r": _lemas(sk, klip["Rest"]["r"], "r")}
	klip["Kartu"] = {"l": _rata(klip["Lemas"]["l"]), "r": _jepit(sk, klip["Approve"]["r"])}
	r.set_meta("klip", klip)
	print("JEPIT: simpan ", error_string(ResourceSaver.save(r, RES, ResourceSaver.FLAG_COMPRESS)))
	kita.free()
	quit()

static func _bingkai_ke(isi: PackedFloat32Array, n: int, i: int) -> Quaternion:
	var o := n * 60 + i * 4
	return Quaternion(isi[o], isi[o + 1], isi[o + 2], isi[o + 3]).normalized()

## Letak tulang dari rantai putarannya. Di luar permainan, get_bone_global_pose tidak ikut berubah sesudah dibaca sekali.
static func _g(sk: Skeleton3D, b: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	while b >= 0:
		t = Transform3D(Basis(sk.get_bone_pose_rotation(b)).scaled_local(sk.get_bone_pose_scale(b)), sk.get_bone_pose_position(b)) * t
		b = sk.get_bone_parent(b)
	return t

func _rata(isi: PackedFloat32Array) -> PackedFloat32Array:
	var a := isi.slice(0, 60)
	return a + a

const LEMAS := {"index": [10.0, 17.0, 9.0], "middle": [15.0, 21.0, 11.0], "ring": [19.0, 25.0, 13.0], "pinky": [21.0, 27.0, 15.0]}

func _lemas(sk: Skeleton3D, isi: PackedFloat32Array, s: String) -> PackedFloat32Array:
	var H := _g(sk, sk.find_bone("hand_" + s)).origin
	var out := PackedFloat32Array()
	for f in isi.size() / 60:
		for j in 5:
			for k in 3:
				sk.set_bone_pose_rotation(sk.find_bone("%s_%02d_%s" % [JARI[j], k + 1, s]), _bingkai_ke(isi, f, j * 3 + k))
		var jari := (_g(sk, sk.find_bone("middle_01_" + s)).origin - H).normalized()
		var lintang := _g(sk, sk.find_bone("index_01_" + s)).origin - _g(sk, sk.find_bone("pinky_01_" + s)).origin
		var telapak := jari.cross(lintang) * (1.0 if s == "l" else -1.0)
		var sumbu := jari.cross(telapak).normalized()
		for j in 4:
			for k in 3:
				var b := sk.find_bone("%s_%02d_%s" % [JARI[j], k + 1, s])
				var baru := Basis(sumbu, deg_to_rad(LEMAS[JARI[j]][k])) * _g(sk, b).basis
				sk.set_bone_pose_rotation(b, (_g(sk, sk.get_bone_parent(b)).basis.inverse() * baru).orthonormalized().get_rotation_quaternion())
		for j in 5:
			for k in 3:
				var q := sk.get_bone_pose_rotation(sk.find_bone("%s_%02d_%s" % [JARI[j], k + 1, s]))
				var o := (f * 15 + j * 3 + k) * 4 - 60
				if f > 0 and q.dot(Quaternion(out[o], out[o + 1], out[o + 2], out[o + 3])) < 0.0:
					q = -q
				out.append_array([q.x, q.y, q.z, q.w])
	return out

func _jepit(sk: Skeleton3D, isi: PackedFloat32Array) -> PackedFloat32Array:
	var tulang := []
	for j in JARI:
		for k in 3:
			tulang.append(sk.find_bone("%s_%02d_r" % [j, k + 1]))
	for i in 15:
		sk.set_bone_pose_rotation(tulang[i], _bingkai_ke(isi, BINGKAI, i))
	var hi := sk.find_bone("hand_r")
	var H := _g(sk, hi)
	var di := func(n: String) -> Vector3: return _g(sk, sk.find_bone(n)).origin
	var jari: Vector3 = (di.call("middle_01_r") - H.origin).normalized()
	var lintang: Vector3 = di.call("index_01_r") - di.call("pinky_01_r")
	lintang = (lintang - jari * jari.dot(lintang)).normalized()
	var telapak := jari.cross(lintang)          # keluar dari telapak tangan kanan
	if telapak.dot(di.call("thumb_04_leaf_r") - H.origin) < 0.0:
		telapak = -telapak
	# tempat menjepit: sisi ruas tengah telunjuk
	var r2: Vector3 = di.call("index_02_r")
	var r3: Vector3 = di.call("index_03_r")
	var jepit := r2.lerp(r3, 0.55) + lintang * 0.0095
	var atas := (jari - lintang * lintang.dot(jari)).normalized()
	atas = (atas + telapak * 0.18).normalized()
	var pusat := jepit + atas * (KARTU.y * 0.5 - 0.024) + lintang * 0.001
	# jempol: CCD tiga ruas sampai bantalannya menekan kartu
	var tuju := jepit + lintang * 0.0105 + atas * 0.004
	for u in 80:
		for k in [2, 1, 0]:
			var b: int = tulang[12 + k]
			var g := _g(sk, b)
			var q := Quaternion((di.call("thumb_04_leaf_r") - g.origin).normalized(), (tuju - g.origin).normalized())
			var baru := Basis(Quaternion.IDENTITY.slerp(q, [0.4, 0.3, 0.12][k])) * g.basis
			var induk := _g(sk, sk.get_bone_parent(b)).basis
			sk.set_bone_pose_rotation(b, (induk.inverse() * baru).orthonormalized().get_rotation_quaternion())
	print("jempol meleset %.1f mm" % (di.call("thumb_04_leaf_r").distance_to(tuju) * 1000.0))
	var kanan := atas.cross(lintang).normalized()
	var T := H.affine_inverse() * Transform3D(Basis(kanan, atas, kanan.cross(atas)), pusat)
	print("LETAK ", T.origin, " BASIS ", T.basis.orthonormalized().get_rotation_quaternion(), " skala ", H.basis.get_scale())
	var out := PackedFloat32Array()
	for i in 15:
		var q := sk.get_bone_pose_rotation(tulang[i])
		out.append_array([q.x, q.y, q.z, q.w])
	return out + out
