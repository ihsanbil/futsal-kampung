extends Node
## Memotret pemain di kartu koleksi bawaan server ke assets/kartu.
## DAFTAR berkas JSON hasil gachaBawaan().isi (lihat docs/PENGEMBANGAN.md), KE folder tujuan, BAGI "ke/dari" untuk dikerjakan paralel.
const Foto = preload("res://scripts/foto_kartu.gd")

func _ready() -> void:
	Settings.pc = true
	Settings.pilih_grafis(3)
	var isi: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("DAFTAR")))
	var bagi := OS.get_environment("BAGI").split("/")
	var ke := OS.get_environment("KE")
	for i in isi.size():
		if bagi.size() == 2 and i % int(bagi[1]) != int(bagi[0]):
			continue
		var img := await Foto.potret(isi[i], Foto.UKURAN * 2, true)
		img.resize(Foto.UKURAN.x, Foto.UKURAN.y, Image.INTERPOLATE_LANCZOS)
		img.save_webp("%s/%s.webp" % [ke, isi[i]["id"]], true, 0.9)
		print("FOTO ", isi[i]["id"])
	get_tree().quit()
