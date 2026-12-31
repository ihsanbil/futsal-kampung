extends Object
## Bagian kiri kanan layar iPhone yang tertutup lubang kamera atau sudut bulat, dalam ukuran layar rancangan.
## Menu digambar di antaranya; latar dan peredup tetap sampai ke tepi. Di Android dan PC selalu nol.

const CADANG := 0.6      # jarak aman Apple sudah termasuk ruang napas, dan TEPI menu menambah lagi

static func tepi(layar: Vector2) -> Vector2:
	if OS.has_environment("UJI_PONI"):      # untuk memotret di komputer
		return Vector2.ONE * float(OS.get_environment("UJI_PONI"))
	if not OS.has_feature("ios"):
		return Vector2.ZERO
	var jendela := Vector2(DisplayServer.window_get_size())
	var aman := DisplayServer.get_display_safe_area()
	if aman.size.x <= 0 or jendela.x <= jendela.y:
		return Vector2.ZERO
	var skala := layar.x / jendela.x * CADANG
	return Vector2(maxf(0.0, aman.position.x), maxf(0.0, jendela.x - aman.end.x)) * skala

## Peredup dan latar selebar layar: tepi kiri kanannya ikut tertutup.
static func lebarkan(c: Control, layar: Vector2) -> void:
	var t := tepi(layar)
	c.position.x -= t.x
	c.size.x += t.x + t.y
