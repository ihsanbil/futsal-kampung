extends Node3D
## Pemain versi kamera laga: semua badan dan perlengkapan ikut, dan tidak ada data per benda yang meluap di OpenGL.
const Player = preload("res://scripts/player.gd")
const Rupa = preload("res://scripts/rupa.gd")
const MODEL := preload("res://assets/pemain.glb")
# Tinggi dan Ultra memakai bentuk penuh, untuk HP yang kuat
const BATAS_TITIK := [9000, 12000, 30000, 30000]
var salah := 0

func _cek(ok: bool, teks: String) -> void:
	if not ok:
		salah += 1
		print("GAGAL ", teks)

## Nomor punggung dan tulisan dada berbagi satu gambar: tidak boleh saling masuk ke jatah yang lain.
func _cetakan() -> void:
	const Cetak = preload("res://scripts/cetak.gd")
	_cek(FileAccess.get_file_as_string("res://shaders/cetak.gdshaderinc").count("step(%s, uv.y)" % Cetak.BATAS) == 2, "batas punggung dan dada di shader sama dengan di cetak.gd")
	for h in 3:
		for t in [["88", "RANGGA", ""], ["", "", "WARGA"]]:
			var img: Image = Cetak._tulis(t[0], t[1], t[2], h).get_image()
			img.clear_mipmaps()
			img.convert(Image.FORMAT_RGBA8)
			var y := int(Cetak.BATAS * img.get_height())
			var kosong := true
			for b in [y - 5, y - 1, y, y + 5]:
				for x in img.get_width():
					kosong = kosong and img.get_pixel(x, b).r < 0.02
			_cek(kosong, "huruf %d, %s: jalur antara nomor dan tulisan dada kosong" % [h, t])

func _ready() -> void:
	for map in ["res://shaders", "res://scripts"]:
		for f in DirAccess.get_files_at(map):
			if f.get_extension() in ["gd", "gdshader", "gdshaderinc"]:
				var isi := FileAccess.get_file_as_string(map + "/" + f)
				_cek(not isi.contains("instance uniform ") and not isi.contains("set_instance_shader"), f + ": instance uniform hanya cukup untuk 16 benda di OpenGL")
	_cetakan()
	# hemat CPU: fase tiap pemain bergeser menurut benihnya, tidak serentak
	var fase_t := {}
	var fase_ke := {}
	var contoh := MODEL.instantiate()
	add_child(contoh)
	for benih in 10:
		Player.dandani(contoh, {"Tampil": {}}, benih)
		var rc = contoh.get_node("Rupa")
		fase_t[snappedf(rc._hemat_t, 0.0001)] = true
		fase_ke[rc._hemat_ke] = true
	_cek(fase_t.size() >= 8 and fase_ke.size() >= 5,
		"fase hemat CPU menyebar: %d fase kain, %d fase kaus" % [fase_t.size(), fase_ke.size()])
	contoh.free()
	var root := MODEL.instantiate()
	add_child(root)
	var n := 0
	var paling := 0
	var titik := []
	var asal := Settings.grafis
	for g in 4:
		Settings.grafis = g
		for badan in 3:
			for kaki in 4:
				for alat in [0, 1]:
					var t := {"kaki": kaki, "badan": badan, "bandana": alat, "gelang": alat, "lutut": alat, "handuk": alat, "sarung": alat}
					Player.dandani(root, {"Tampil": t, "Motif": 5}, n)
					var r = root.get_node("Rupa")
					r._ganti(true)
					var ada := 0
					var nama := "grafis %d badan %d kaki %d alat %d" % [g, badan, kaki, alat]
					for i in r._bagian.size():
						_cek(r._bagian[i].layers == 0, nama + ": potongan dekat masih tergambar")
						if r._bagian[i].visible and r._nama_bagian[i] != "Rinci":
							var pt: Dictionary = Rupa.POTONG.get_meta(Rupa.MUTU[g])
							_cek(pt.has(r._nama_bagian[i]), nama + ": tidak ada " + r._nama_bagian[i])
							ada += pt.get(r._nama_bagian[i], []).size()
					paling = maxi(paling, ada)
					_cek(ada <= 16, nama + ": bahan lebih dari 16")
					titik.append(r._jauh.mesh.surface_get_array_len(0))
					# versi dekat menghitung sekitar 28.000 titik per bingkai
					_cek(r._jauh.mesh.get_surface_count() == 1 and titik[-1] < BATAS_TITIK[g], nama + ": terlalu berat, %d titik" % titik[-1])
					r._ganti(false)
					_cek(not r._jauh.visible and r._bagian[0].layers == 1, nama + ": tidak kembali ke versi dekat")
					n += 1
	# HP kewalahan di Ultra: bentuk penuh ditukar yang sedang selagi main, lalu kembali
	var kam := Camera3D.new()
	add_child(kam)
	kam.position = Vector3(0, 2, 20)
	kam.current = true
	var rp = root.get_node("Rupa")
	Settings.grafis = 3
	rp._ganti(false)
	rp._jauh = null
	for hm in [false, true, false]:
		Rupa.hemat = hm
		for i in 200:
			await get_tree().process_frame
		_cek(rp._dari_jauh and rp._mutu_ini == ("rapi" if hm else "penuh") and rp._jauh.visible, "hemat %s: mutu %s" % [hm, rp._mutu_ini])
	# warga kampung: semua dandanannya punya versi jauh, tidak ada bagian badan yang hilang
	const Warga = preload("res://scripts/warga.gd")
	var berat := 0
	for g in 4:
		Settings.grafis = g
		for o in [{}, {"badan": 1}, {"tudung": true}, {"tudung": true, "rok": true}, {"anak": true, "pendek": true}, {"anak": true}, {"lengan": true, "badan": 2}]:
			var m := MODEL.instantiate()
			add_child(m)
			Warga.dandani(m, o.merged({"benih": n}))
			var rw = m.get_node("Rupa")
			_cek(not rw.dekat_terus, "warga %s tidak punya versi jauh" % o)
			rw._ganti(true)
			_cek(rw._dari_jauh and rw._jauh != null and rw._jauh.visible, "warga %s tidak berganti" % o)
			for i in rw._bagian.size():
				_cek(rw._bagian[i].layers == 0 and (not rw._bagian[i].visible or rw._nama_bagian[i] == "Rinci" or not rw._potongan(rw._nama_bagian[i]).is_empty()), "warga %s: %s hilang dari jauh" % [o, rw._nama_bagian[i]])
			var tk: int = rw._jauh.mesh.surface_get_array_len(0)
			berat = maxi(berat, tk)
			_cek(tk < (10000 if g >= 2 else 6500), "warga %s terlalu berat, %d titik" % [o, tk])
			m.free()
			n += 1
	print("JAUH: warga paling banyak %d titik" % berat)
	Settings.grafis = asal
	_cek(root.find_children("Jauh*", "MeshInstance3D", true, false).size() == 1, "versi jauh menumpuk")
	print("JAUH: %d dandanan, paling banyak %d bahan, %d sampai %d titik" % [n, paling, titik.min(), titik.max()])
	print("JAUH: SELESAI" if salah == 0 else "JAUH: GAGAL %d" % salah)
	get_tree().quit(0 if salah == 0 else 1)
