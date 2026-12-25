extends Node
## Khusus komputer: layar penuh, papan ketik, dan setelan grafis pertama menurut kartu grafisnya. Di HP semuanya mati.
## UJI_PC=1 menyalakannya di Linux, untuk tes.

var aktif := OS.has_feature("windows") or OS.has_environment("UJI_PC")
var ketik := aktif         # sedang memakai papan ketik: tombol layar diganti petunjuk huruf

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(aktif)
	if not aktif:
		return
	if not FileAccess.file_exists(Settings.PATH):
		Settings.pilih_grafis(anjuran(RenderingServer.get_video_adapter_name()))
		Settings.show_fps = true      # hanya selama percobaan: pemilik memotret angkanya
	pasang_layar()

## 0 Rendah: digambar prosesor. 1 Sedang: grafis bawaan prosesor, seperti di kebanyakan laptop. 2 Tinggi: kartu grafis sendiri.
static func anjuran(kartu: String) -> int:
	var n := kartu.to_lower()
	for x in ["llvmpipe", "swiftshader", "basic render", "software"]:
		if n.contains(x):
			return 0
	if n == "":
		return 1
	var sendiri := RegEx.create_from_string("geforce|quadro|nvidia|radeon(\\(tm\\))? (rx \\d{3,4}|pro)|arc(\\(tm\\))? [ab]\\d{3}")
	return 2 if sendiri.search(n) != null else 1

## Sebutan alatnya di tulisan layar.
func alat() -> String:
	return "laptop" if aktif else "HP"

func pasang_layar() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.layar_penuh else DisplayServer.WINDOW_MODE_WINDOWED)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventJoypadButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif e is InputEventScreenTouch and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		ketik = false      # layar laptopnya benar-benar disentuh
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11 or (e.keycode == KEY_ENTER and e.alt_pressed):
			Settings.layar_penuh = not Settings.layar_penuh
			Settings.save_settings()
			pasang_layar()
			get_viewport().set_input_as_handled()
			return
		ketik = true
		if Pad.aktif:
			Pad.lepas()
		if Pad.menu().is_empty():
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _notification(apa: int) -> void:
	if aktif and apa == NOTIFICATION_WM_CLOSE_REQUEST:
		Data.simpan()
