extends Node
## Regresi audit berikutnya: fase mabar, powerplay, lorong menu.
const Lancar = preload("res://scripts/lancar.gd")
var gagal := 0
func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)
func _ready() -> void:
	Settings.pc = false
	for g in [0, 1]:
		Settings.pilih_grafis(g)
		_cek(Lancar.msaa_menu() == Viewport.MSAA_DISABLED, "lorong piala grafis %d tanpa MSAA" % g)
	var pusat = load("res://scripts/layar/pusat.gd").new()
	_cek(pusat._mulai_aksi(), "aksi pusat pertama")
	var pusat2 = load("res://scripts/layar/pusat.gd").new()
	_cek(not pusat2._mulai_aksi(), "aksi pusat tidak reset instance baru")
	pusat._aksi_sibuk = false
	print("AUDIT BARU ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)
