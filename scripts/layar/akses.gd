extends "res://scripts/layar/dasar.gd"
## Atur, bagian Aksesibilitas: ukuran huruf, kontras, getar, kurangi gerak.

func isi() -> void:
	kepala("Atur", "Aksesibilitas")
	tab(app.TAB_ATUR, 6, app.buka_atur)
	var v := panel(Rect2(TEPI, 152, 760, 0), "", {}, 12)
	pilihan(v, "Ukuran huruf", ["Biasa", "Besar", "Sangat besar"], Settings.huruf_besar,
		func(i: int) -> void:
			Settings.huruf_besar = i
			_simpan())
	pilihan(v, "Kontras tulisan", ["Biasa", "Tinggi"], int(Settings.kontras_tinggi),
		func(i: int) -> void:
			Settings.kontras_tinggi = i == 1
			_simpan())
	pilihan(v, "Getar HP", ["Mati", "Nyala"], int(Settings.getar_hp),
		func(i: int) -> void:
			Settings.getar_hp = i == 1
			if Settings.getar_hp:
				Input.vibrate_handheld(60)
			_simpan())
	pilihan(v, "Kurangi gerak", ["Mati", "Nyala"], int(Settings.kurangi_gerak),
		func(i: int) -> void:
			Settings.kurangi_gerak = i == 1
			_simpan())
	v.add_child(paragraf("Huruf besar dan kontras tinggi berlaku di menu. Kurangi gerak mematikan ayunan kamera dan gerakan latar yang tidak perlu. Getar HP hanya untuk gol dan tombol penting.", 17, UI.SAMAR))
	var contoh := panel(Rect2(TEPI + 780, 152, w - TEPI * 2.0 - 780, 300), "Contoh", {}, 10)
	contoh.add_child(UI.icon("aturan", 52, UI.KUNYIT))
	contoh.add_child(tulisan("Terbaca jelas", 24, UI.KAIN, true))
	contoh.add_child(paragraf("Tulisan kedua tetap terbaca di layar kecil, tombol tetap besar dan berikon.", 18, UI.SAMAR))
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])

func _simpan() -> void:
	Settings.save_settings()
	ulang()
