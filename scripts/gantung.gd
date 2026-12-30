extends Node3D
## Barang yang dijinjing: menempel di telapak, tapi tetap tegak dan berayun sedikit, tidak ikut miring bersama tangan.

var jarak := Vector3.ZERO
var _ayun := Vector2.ZERO
var _w := Vector2.ZERO
var _lalu := Vector3.ZERO

func _ready() -> void:
	top_level = true
	_lalu = (get_parent() as Node3D).global_position

func _process(dt: float) -> void:
	var t := get_parent() as Node3D
	var p := t.global_position
	var a := (p - _lalu) / maxf(dt, 0.001)
	_lalu = p
	var badan: Node3D = get_parent().get_parent().get_parent()
	var maju := badan.global_basis.z.normalized()
	var ke := Vector2(clampf(-a.dot(maju) * 0.05, -0.3, 0.3), clampf(-a.dot(maju.cross(Vector3.UP)) * 0.05, -0.3, 0.3))
	_w += ((ke - _ayun) * 60.0 - _w * 7.0) * minf(dt, 0.03)
	_ayun += _w * minf(dt, 0.03)
	global_transform = Transform3D(Basis(Vector3.UP, atan2(maju.x, maju.z)) * Basis(Vector3.RIGHT, _ayun.x) * Basis(Vector3.BACK, _ayun.y), p)
	(get_child(0) as Node3D).position = jarak
