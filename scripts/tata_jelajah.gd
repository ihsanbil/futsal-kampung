extends "res://scripts/tata_tombol.gd"
## Menata tombol Jelajah Kampung. Caranya sama dengan tombol laga, simpanannya terpisah (awalan "j_").

const Hud = preload("res://scripts/hud_jelajah.gd")

func _init() -> void:
	nama = {"bola": "Bola", "bicara": "Ngobrol", "lari": "Lari", "tas": "Tas", "stik": "Stik"}
	awalan = "j_"

func rupa(n: String) -> Array:
	return {"bola": ["bola", "BOLA", Hud.MERAH], "bicara": ["chat", "NGOBROL", Hud.HIJAU], "lari": ["lari", "LARI", Hud.KUNING], "tas": ["tas", "TAS", Color("5b4a8c")]}[n]

func btn_center(n: String) -> Vector2:
	return Settings.letak["j_" + n] * size if Settings.letak.has("j_" + n) else size - (Hud.LETAK[n][0] as Vector2) * k()

func btn_radius(n: String) -> float:
	return float(Hud.LETAK[n][1]) * k() * besar("j_" + n)

func joy_home() -> Vector2:
	return Settings.letak["j_stik"] * size if Settings.letak.has("j_stik") else super()

func pause_rect() -> Rect2:
	var s := 58.0 * k()
	return Rect2(Vector2(size.x - s - 18.0, 16), Vector2(s, s))

## Radarnya di pojok kiri atas, jangan sampai tertutup.
func _muat(n: String, c: Vector2) -> bool:
	return super(n, c) and (c.x - jari(n) > 270.0 * k() or c.y - jari(n) > 190.0 * k())
