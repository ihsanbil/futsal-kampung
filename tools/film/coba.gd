extends RefCounted
func siap(_m, _cam: Camera3D) -> void: pass
func langkah(m, i: int, cam: Camera3D) -> bool:
	var c: Vector3 = m.ball.global_position
	c.y = 0.6
	cam.fov = 50
	cam.look_at_from_position(c + Vector3(4.0 + i * 0.01, 2.0, 5.0), c)
	return false
