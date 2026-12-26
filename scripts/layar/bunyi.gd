extends "res://scripts/layar/dasar.gd"
## Atur, bagian Suara: musik, efek, penonton, dan komentator diatur sendiri-sendiri.

const TINGKAT := ["Mati", "Kecil", "Sedang", "Penuh"]

func isi() -> void:
	kepala("Atur", "Suara")
	tab(app.TAB_ATUR, 4, app.buka_atur)
	var v := panel(Rect2(TEPI, 152, 690, 0), "", {}, 8)
	pilihan(v, "Semua suara", ["Mati", "Nyala"], int(Settings.suara), func(i: int) -> void:
		Settings.suara = i == 1
		_simpan("klik"))
	_baris(v, "Musik", "keras_musik", "musik")
	_baris(v, "Bola dan pemain", "keras_efek", "tendang")
	_baris(v, "Penonton", "keras_penonton", "sorak")
	pilihan(v, "Komentator", ["Mati", "Momen besar", "Ramai"], (1 + int(Settings.komentar_ramai)) if Settings.komentar else 0, func(i: int) -> void:
		Settings.komentar = i > 0
		Settings.komentar_ramai = i != 1
		_simpan("klik"))
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])

## contoh: bunyi yang langsung diperdengarkan sesudah volumenya diganti.
func _baris(v: Node, nama: String, kunci: String, contoh: String) -> void:
	pilihan(v, nama, TINGKAT, int(Settings.get(kunci)), func(i: int) -> void:
		Settings.set(kunci, i)
		_simpan(contoh))

func _simpan(contoh: String) -> void:
	Settings.save_settings()
	Suara.pasang()
	if contoh == "musik":
		Suara.musik("menu")      # lagu menu langsung terdengar pada keras yang baru dipilih
	elif contoh != "":
		Suara.main(contoh, 0.7)
	ulang()
