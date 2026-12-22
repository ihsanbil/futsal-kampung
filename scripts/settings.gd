extends Node
## Pengaturan yang disimpan di tablet: bantuan bidik, ukuran tombol, kualitas grafis.

const PATH := "user://pengaturan.cfg"

var assist := 0          # 0 penuh, 1 sedang, 2 manual
var button_scale := 1.0  # 0.8 sampai 1.4
var quality := 1         # 0 ringan, 1 bagus
var show_fps := false
var half_minutes := 3     # lama satu babak: 2, 3 atau 5 menit
var sound := true

func _ready() -> void:
	load_settings()
	Engine.max_fps = 60

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	assist = int(c.get_value("main", "assist", 0))
	button_scale = float(c.get_value("main", "button_scale", 1.0))
	quality = int(c.get_value("main", "quality", 1))
	show_fps = bool(c.get_value("main", "show_fps", false))
	half_minutes = int(c.get_value("main", "half_minutes", 3))
	sound = bool(c.get_value("main", "sound", true))

func save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("main", "assist", assist)
	c.set_value("main", "button_scale", button_scale)
	c.set_value("main", "quality", quality)
	c.set_value("main", "show_fps", show_fps)
	c.set_value("main", "half_minutes", half_minutes)
	c.set_value("main", "sound", sound)
	c.save(PATH)
