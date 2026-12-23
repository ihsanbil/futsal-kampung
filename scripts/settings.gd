extends Node
## Pengaturan yang disimpan di tablet: bantuan bidik, ukuran tombol, kualitas grafis.

const PATH := "user://pengaturan.cfg"

var assist := 0          # 0 penuh, 1 sedang, 2 manual
var button_scale := 1.0  # 0.8 sampai 1.4
var quality := 1         # 0 ringan, 1 bagus
var skala_3d := 1.0      # resolusi gambar 3D, diatur sendiri oleh lancar.gd
var suara := true
var kamera := 0           # 0 siaran (rendah, serong), 1 atas
var show_fps := false
var nama_pemain := 1       # nama di atas kepala: 0 mati, 1 pemain aktif, 2 timku, 3 semua
var half_minutes := 3     # lama satu babak: 2, 3 atau 5 menit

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
	skala_3d = float(c.get_value("main", "skala_3d", 1.0))
	kamera = clampi(int(c.get_value("main", "kamera", 0)), 0, 1)
	suara = bool(c.get_value("main", "suara", true))
	show_fps = bool(c.get_value("main", "show_fps", false))
	nama_pemain = clampi(int(c.get_value("main", "nama_pemain", 1)), 0, 3)
	half_minutes = int(c.get_value("main", "half_minutes", 3))

func save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("main", "assist", assist)
	c.set_value("main", "button_scale", button_scale)
	c.set_value("main", "quality", quality)
	c.set_value("main", "skala_3d", skala_3d)
	c.set_value("main", "kamera", kamera)
	c.set_value("main", "suara", suara)
	c.set_value("main", "show_fps", show_fps)
	c.set_value("main", "nama_pemain", nama_pemain)
	c.set_value("main", "half_minutes", half_minutes)
	c.save(PATH)
