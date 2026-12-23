extends Node
## Pengaturan yang disimpan di tablet: bantuan bidik, ukuran tombol, kualitas grafis.

const PATH := "user://pengaturan.cfg"

var assist := 0          # 0 penuh, 1 sedang, 2 manual
var button_scale := 1.0  # 0.7 sampai 1.6
var letak := {}          # letak tombol pilihan pemain: nama -> Vector2 bagian layar; kosong = letak bawaan
var besar := {}          # ukuran tombol satu per satu, dikali button_scale
var quality := 1         # 0 ringan, 1 bagus
var skala_3d := 1.0      # resolusi gambar 3D, diatur sendiri oleh lancar.gd
var hemat := 0            # hiasan yang dimatikan supaya lancar, diatur sendiri oleh lancar.gd
var suara := true
var komentar := true      # komentator laga
var ulangan := true       # tayangan ulang sesudah gol
var kamera := 0           # urutan Kamera.NAMA: siaran, atas, lebar, belakang
var kam_tinggi := 0       # -5 sampai 5
var kam_jarak := 0
var kam_sudut := 0
var show_fps := false
var nama_pemain := 1       # nama di atas kepala: 0 mati, 1 pemain aktif, 2 timku, 3 semua
var level := 1             # kepintaran lawan: 0 mudah, 1 normal, 2 sulit
var half_minutes := 3     # lama satu babak: 2, 3 atau 5 menit

func _ready() -> void:
	load_settings()
	Engine.max_fps = 60

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	assist = int(c.get_value("main", "assist", 0))
	button_scale = clampf(float(c.get_value("main", "button_scale", 1.0)), 0.7, 1.6)
	letak = {}
	besar = {}
	for n in c.get_section_keys("tombol") if c.has_section("tombol") else []:
		var v = c.get_value("tombol", n)
		if v is Vector3:
			besar[n] = clampf(v.z, 0.6, 1.8)
			if v.x >= 0.0:
				letak[n] = Vector2(clampf(v.x, 0.0, 1.0), clampf(v.y, 0.0, 1.0))
	quality = int(c.get_value("main", "quality", 1))
	skala_3d = float(c.get_value("main", "skala_petak", 1.0))
	hemat = clampi(int(c.get_value("main", "hemat", 0)), 0, 3)
	kamera = clampi(int(c.get_value("main", "kamera", 0)), 0, 3)
	kam_tinggi = clampi(int(c.get_value("main", "kam_tinggi", 0)), -5, 5)
	kam_jarak = clampi(int(c.get_value("main", "kam_jarak", 0)), -5, 5)
	kam_sudut = clampi(int(c.get_value("main", "kam_sudut", 0)), -5, 5)
	suara = bool(c.get_value("main", "suara", true))
	komentar = bool(c.get_value("main", "komentar", true))
	ulangan = bool(c.get_value("main", "ulangan", true))
	show_fps = bool(c.get_value("main", "show_fps", false))
	nama_pemain = clampi(int(c.get_value("main", "nama_pemain", 1)), 0, 3)
	level = clampi(int(c.get_value("main", "level", 1)), 0, 2)
	half_minutes = int(c.get_value("main", "half_minutes", 3))

const LEVEL := ["Mudah", "Normal", "Sulit"]
## Kekuatan lawan sesudah level komputer. Lawan yang lebih kuat juga memberi XP lebih banyak.
func kuat_lawan(k: float) -> float:
	return [k * 0.4, k, lerpf(k, 1.0, 0.4)][level]

func save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("main", "assist", assist)
	c.set_value("main", "button_scale", button_scale)
	for n in letak.keys() + besar.keys():
		var p: Vector2 = letak.get(n, Vector2(-1, -1))
		c.set_value("tombol", n, Vector3(p.x, p.y, besar.get(n, 1.0)))
	c.set_value("main", "quality", quality)
	c.set_value("main", "skala_petak", skala_3d)
	c.set_value("main", "hemat", hemat)
	c.set_value("main", "kamera", kamera)
	c.set_value("main", "kam_tinggi", kam_tinggi)
	c.set_value("main", "kam_jarak", kam_jarak)
	c.set_value("main", "kam_sudut", kam_sudut)
	c.set_value("main", "suara", suara)
	c.set_value("main", "ulangan", ulangan)
	c.set_value("main", "komentar", komentar)
	c.set_value("main", "show_fps", show_fps)
	c.set_value("main", "nama_pemain", nama_pemain)
	c.set_value("main", "level", level)
	c.set_value("main", "half_minutes", half_minutes)
	c.save(PATH)
