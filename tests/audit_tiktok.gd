extends Node
## Regresi bug TikTok QnA: force close pilih mode, menu lag RAM 4,
## pemain hanya rambut, pemain hilang di edit karier HP lemah.
const Pemain = preload("res://scripts/player.gd")
const Panggung = preload("res://scripts/panggung.gd")
const Lancar = preload("res://scripts/lancar.gd")
const JagaSkrip = preload("res://scripts/jaga.gd")
const Potret = preload("res://scripts/potret.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _ready() -> void:
	Settings.pc = false
	# Profil HP dari laporan TikTok
	_cek(JagaSkrip.anjuran("Mali-G57 MC2", 8.0) <= 1, "Redmi Note 14 5G Mali-G57 mulai Sedang ke bawah")
	_cek(JagaSkrip.anjuran("Adreno 610", 4.0) == 0, "Vivo Y15 RAM 4 mulai Rendah")
	_cek(JagaSkrip.anjuran("PowerVR Rogue GE8320", 4.0) == 0, "Infinix Hot 9 Play mulai Rendah")
	# Panggung menu tidak boleh layar penuh MSAA di mutu lemah
	for g in [0, 1]:
		Settings.pilih_grafis(g)
		var p = Panggung.new()
		add_child(p)
		p.ukur(Vector2(1600, 720), Vector2(2400, 1080))
		print("  panggung grafis %d ukuran %s msaa %d" % [g, p.size, p.msaa_3d])
		_cek(p.size.y <= 720, "panggung menu grafis %d tidak di atas 720 baris" % g)
		_cek(p.msaa_3d == Viewport.MSAA_DISABLED, "panggung menu grafis %d tanpa MSAA" % g)
		p.kosongkan()
		# satu bingkai kosong digambar untuk menghapus pemain lama, sesudah itu wajib mati
		for i in 3:
			await get_tree().process_frame
		_cek(p.render_target_update_mode == SubViewport.UPDATE_DISABLED, "panggung kosong tidak dirender")
		p.pajang(0, {}, 4, Vector2(1400, 660), 520.0)
		_cek(p.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE, "panggung berisi pemain dirender")
		p.queue_free()
	# Model menu: badan dan rambut sama-sama di layer terlihat,
	# AABB gabungan jauh menutupi badan penuh supaya tidak terpotong culling
	Settings.pilih_grafis(0)
	var m: Node3D = Pemain.MODEL.instantiate()
	add_child(m)
	Pemain.dandani(m, {"Tampil": {"rambut": 1}}, 4)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1, 20)
	add_child(cam)
	cam.current = true
	await get_tree().process_frame
	var rupa = m.get_node("Rupa")
	rupa._ganti(true)
	await get_tree().process_frame
	var jauh = rupa._jauh      # badannya; rambut punya simpul "Jauh" sendiri
	_cek(jauh != null and jauh.visible, "mesh jauh tampil saat versi jauh")
	if jauh != null:
		print("  jauh aabb ", jauh.get_aabb(), " custom ", jauh.custom_aabb, " margin ", jauh.extra_cull_margin)
		_cek(jauh.custom_aabb.size.y >= 1.8, "AABB jauh menutupi tinggi badan")
		_cek(jauh.extra_cull_margin >= 1.0, "margin culling jauh cukup")
	rupa._ganti(false)
	var rambut = m.find_child("Rambut", true, false)
	_cek(rambut != null and rambut.get_child_count() > 0, "rambut terpasang")
	for c in rupa._bagian:
		_cek(c.layers == 1, "bagian badan kembali layer 1 sesudah dekat: " + String(c.name))
	# Foto wajah beruntun di HP lemah: satu per satu, bukan tiga model sekaligus
	_cek(Potret.batas_jalan() == 1, "foto wajah Rendah satu per satu")
	Settings.pilih_grafis(2)
	_cek(Potret.batas_jalan() >= 2, "foto wajah Tinggi tetap bergantian cepat")
	print("AUDIT TIKTOK ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)
