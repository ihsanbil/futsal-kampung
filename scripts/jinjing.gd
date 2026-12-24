extends "res://scripts/raih.gd"
## Wasit membawa bola masuk lapangan: bola di depan pinggul kiri, lengan bawah mengarah ke depan, bola duduk di telapak
## dan tiap jari menekuk sampai menyentuh bola.

const LETAK := Vector3(0.225, -0.05, 0.14)       # tengah bola dari tulang pinggang: x ke kiri badan, y ke atas, z ke depan
const LUAR := Vector3(0.58, -0.72, -0.30)        # dari tengah bola ke telapak
const ARAH_JARI := Vector3(-0.32, -0.48, 0.80)
const SIKU := Vector3(0.28, -0.05, -1.0)
const TEBAL := 0.009                             # setengah tebal jari
const JARI := ["index", "middle", "ring", "pinky", "thumb"]

var bola: Node3D
var jari_bola := 0.11
var _pinggang := -1
var _tegak := Basis.IDENTITY
var _jari := []                # per jari: tiga ruas dan ujungnya, lalu putaran awal ketiga ruas

## Dipasang sebelum otot.gd, supaya siku dan lengan bawahnya dibentuk menurut lengan yang sudah menekuk.
func pasang(sk: Skeleton3D, b: Node3D) -> void:
	bola = b
	sk.add_child(b)
	sk.add_child(self)
	var o := sk.get_node_or_null("Otot")
	if o != null:
		sk.move_child(self, o.get_index())

func _process_modification_with_delta(_dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or bola == null:
		return
	if _pinggang < 0:
		_siapkan(sk)
		_pinggang = sk.find_bone("spine_01")
		_tegak = sk.get_bone_global_rest(_pinggang).basis.orthonormalized().inverse()
		for n in JARI:
			var r := []
			for k in 3:
				r.append(sk.find_bone("%s_%02d_l" % [n, k + 1]))
			_jari.append([r, sk.find_bone(n + "_04_leaf_l"), r.map(func(i: int) -> Quaternion: return sk.get_bone_pose_rotation(i))])
	var p := sk.get_bone_global_pose(_pinggang)
	var b := p.basis.orthonormalized() * _tegak
	var c := p.origin + b * LETAK
	bola.position = c
	var luar := (b * LUAR).normalized()
	var jari := b * ARAH_JARI
	jari = (jari - luar * jari.dot(luar)).normalized()
	_lengan(sk, _l[0], c + luar * 0.130 - jari * 0.080, _bingkai(jari, -luar) * (_l[0][3] as Basis), b * SIKU, 1.0, [], 0.0, TEKUK_PELUK)
	var lintang := (sk.get_bone_global_pose(_jari[0][0][0]).origin - sk.get_bone_global_pose(_jari[3][0][0]).origin).normalized()
	for j in _jari.size():
		_bungkus(sk, _jari[j], c, lintang if j < 4 else Vector3.ZERO)

## Ruas demi ruas ditekuk ke arah bola sampai ujung ruas itu menempel di permukaannya.
func _bungkus(sk: Skeleton3D, d: Array, c: Vector3, sumbu: Vector3) -> void:
	for k in 3:
		sk.set_bone_pose_rotation(d[0][k], d[2][k])
	for k in 3:
		var g := sk.get_bone_global_pose(d[0][k])
		var v := sk.get_bone_global_pose(d[0][k + 1] if k < 2 else d[1]).origin - g.origin
		var s := sumbu if sumbu != Vector3.ZERO else v.cross(c - g.origin).normalized()
		if (v.rotated(s, 0.1) + g.origin).distance_to(c) > (v + g.origin).distance_to(c):
			s = -s
		var a := -0.35
		var z := 1.25
		for i in 9:
			var m := (a + z) * 0.5
			if (v.rotated(s, m) + g.origin).distance_to(c) > jari_bola + TEBAL:
				a = m
			else:
				z = m
		g.basis = Basis(s, a) * g.basis
		sk.set_bone_global_pose(d[0][k], g)
