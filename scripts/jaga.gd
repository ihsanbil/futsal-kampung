extends Node
## Menjaga supaya game tidak terus menutup sendiri di HP yang grafisnya rewel.
##
## Bawaannya OpenGL, yang jalan di semua HP. HP yang dikenal kuat dipindah ke Vulkan (lebih ringan) lewat GRAFIS, berkas
## yang dibaca Godot sebelum game mulai. Berkas itu dihapus begitu Vulkan jalan dan baru ditulis lagi saat game ditinggal
## dengan wajar. Jadi kalau game mati mendadak, bukaan berikutnya pasti OpenGL lagi.

const GRAFIS := "user://grafis.cfg"      # sama dengan application/config/project_settings_override
const CATATAN := "user://jaga.cfg"

var aktif := OS.has_feature("android")
var vulkan := RenderingServer.get_current_rendering_method() != "gl_compatibility"

## Jalur gambar yang benar-benar dipakai.
func jalur() -> String:
	return {"vulkan": "Vulkan", "d3d12": "DirectX 12", "opengl3": "OpenGL", "opengl3_es": "OpenGL ES", "opengl3_angle": "OpenGL lewat DirectX"}.get(RenderingServer.get_current_rendering_driver_name(), "OpenGL")
var pesan := ""            # ditampilkan sekali di beranda
var _boleh := false        # HP ini boleh memakai Vulkan

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if aktif:
		mulai(RenderingServer.get_video_adapter_name(), float(OS.get_memory_info().get("physical", 0)) / 1e9)
	elif OS.has_feature("ios") and not FileAccess.file_exists(Settings.PATH):
		# iPhone/iPad lama jangan mulai Tinggi penuh; anjuran awal disimpan.
		Settings.pilih_grafis(anjuran(RenderingServer.get_video_adapter_name(), float(OS.get_memory_info().get("physical", 0)) / 1e9))
		Settings.save_settings()

func _notification(what: int) -> void:
	if aktif and what == NOTIFICATION_APPLICATION_PAUSED:
		_tandai(false)
	elif aktif and what == NOTIFICATION_APPLICATION_RESUMED:
		_tandai(true)

func _exit_tree() -> void:
	if aktif:
		_tandai(false)

## Kartu grafis baru yang Vulkan-nya bisa dipercaya. Sengaja sempit: kalau Vulkan mati sebelum skrip ini jalan, GRAFIS
## tidak sempat dihapus dan game akan terus gagal dibuka. Yang tidak dikenal tetap memakai OpenGL.
static func kuat(kartu: String, ram_gb: float) -> bool:
	if ram_gb > 0.0 and ram_gb < 3.4:
		return false
	if kartu.to_lower().contains("apple"):    # iPhone/iPad: GPU Apple selalu sanggup Vulkan lewat MoltenVK
		return true
	var k := _kelas(kartu)
	return k[1] >= 640 if k[0] == "adreno" else k[1] >= 310

## Kartu grafis kelas bawah (Helio G80, Snapdragon 680, dan di bawahnya) atau RAM 4 GB ke bawah:
## laga pertama langsung Rendah. RAM 4 GB yang dilaporkan sistem biasanya 3,6 sampai 4,4 GB.
static func lemah(kartu: String, ram_gb: float) -> bool:
	if ram_gb > 0.0 and ram_gb <= 4.6:
		return true
	if kartu.to_lower().contains("apple"):
		return false
	var k := _kelas(kartu)
	return k[1] < 612 if k[0] == "adreno" else k[1] < 57

## Setelan yang pas untuk HP ini, sebelum diukur.
static func anjuran(kartu: String, ram_gb: float) -> int:
	return 0 if lemah(kartu, ram_gb) else (2 if kuat(kartu, ram_gb) else 1)

static func _kelas(kartu: String) -> Array:
	var n := kartu.to_lower()
	if n.contains("immortalis") or n.contains("xclipse"):
		return ["mali-g", 999]
	var r := RegEx.create_from_string("(adreno|mali-g)\\D*(\\d+)").search(n)
	return [r.get_string(1), r.get_string(2).to_int()] if r != null else ["", 0]

func mulai(kartu: String, ram_gb: float) -> void:
	var versi := String(ProjectSettings.get_setting("application/config/version", ""))
	var c := ConfigFile.new()
	var ada := c.load(CATATAN) == OK
	var gagal: bool = c.get_value("jaga", "gagal", "") == versi      # versi baru boleh mencoba lagi
	if ada and c.get_value("jaga", "jalan", false):
		pesan = "Grafis diringankan supaya tidak menutup sendiri"
		if c.get_value("jaga", "vulkan", false):
			gagal = true
		elif Settings.quality > 0:
			Settings.pilih_grafis(0)
			Settings.save_settings()
		else:
			Settings.tangga = 7
			Settings.save_settings()
	elif not ada and not FileAccess.file_exists(Settings.PATH):
		Settings.pilih_grafis(anjuran(kartu, ram_gb))
		Settings.save_settings()
	elif Settings.pindahan:      # dari versi sebelum layar Grafis
		Settings.pilih_grafis(mini(anjuran(kartu, ram_gb), 0 if Settings.quality == 0 else 3))
		Settings.save_settings()
	_boleh = kuat(kartu, ram_gb) and not gagal
	c.set_value("jaga", "gagal", versi if gagal else "")
	c.set_value("jaga", "vulkan", vulkan)
	c.save(CATATAN)
	_tandai(true)

func _tandai(jalan: bool) -> void:
	var c := ConfigFile.new()
	c.load(CATATAN)
	c.set_value("jaga", "jalan", jalan)
	c.save(CATATAN)
	if not jalan and _boleh:
		var g := ConfigFile.new()
		g.set_value("rendering", "renderer/rendering_method.mobile", "mobile")
		g.save(GRAFIS)
	elif FileAccess.file_exists(GRAFIS):
		DirAccess.remove_absolute(GRAFIS)
