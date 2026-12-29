extends Node
## Ranked dari ujung ke ujung: dua proses permainan, dua akun, satu server lokal
## (tests/server_uji.mjs). Antre, lobi, dua pemain menekan SIAP, laga mulai sendiri,
## main sampai selesai, poin berubah. PERAN=a|b, dijalankan tools/uji/ranked.sh.
## SIAPA=satu: hanya a yang menekan SIAP, laga tidak boleh mulai. FOTO=folder: simpan foto lobi.
const App = preload("res://scripts/main.gd")
var _app = null
var _peran := OS.get_environment("PERAN")
var _satu := OS.get_environment("SIAPA") == "satu"
var _foto := OS.get_environment("FOTO")
var _t := 0.0
var _tahap := "masuk"
var _batas := float(OS.get_environment("BATAS")) if OS.get_environment("BATAS") != "" else 220.0

func _kata(t: String) -> void:
	print("RANKED %s: %s" % [_peran, t])

func _gagal(t: String) -> void:
	print("GAGAL ranked %s: %s" % [_peran, t])
	get_tree().quit(1)

func _process(dt: float) -> void:
	_t += dt
	if _t > _batas:
		_gagal("macet di tahap " + _tahap)

func _kode(email: String) -> String:
	while true:
		for b in FileAccess.get_file_as_string(OS.get_environment("SURAT_UJI")).split("\n", false):
			var d = JSON.parse_string(b)
			if d is Dictionary and d.get("to", "") == email:
				var r := RegEx.create_from_string("\\b\\d{6}\\b").search(String(d["text"]))
				if r != null:
					return r.get_string()
		await get_tree().create_timer(0.1).timeout
	return ""

func _potret(nama: String) -> void:
	if _foto == "":
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [_foto, _peran, nama])

func _cari(n: Node, teks: String) -> Button:
	if n is Button:
		for l in n.find_children("*", "Label", true, false):
			if (l as Label).text == teks:
				return n
	for c in n.get_children():
		var b := _cari(c, teks)
		if b != null:
			return b
	return null

func _ready() -> void:
	seed(5 if _peran == "a" else 9)
	get_viewport().disable_3d = true
	Settings.half_minutes = 1
	Online.server = OS.get_environment("FUTSAL_SERVER")
	Data.awal_selesai = true
	Data.tim["nama"] = "Tim " + _peran.to_upper()
	_app = App.new()
	add_child(_app)
	await get_tree().create_timer(0.3).timeout
	var u := "ranked_%s" % _peran
	var email := u + "@contoh.id"
	await Online.daftar(u, email, "aman1234x")
	var r := await Online.verifikasi(u, await _kode(email))
	if not r["ok"]:
		return _gagal("tidak bisa masuk: %s" % r)
	_app.mode = "online"
	Data.awal_selesai = true
	Data.tim["nama"] = "Tim " + _peran.to_upper()
	_app.show_screen("ranked")
	if _peran == "b":      # a antre dulu, jadi b tamu yang masuk ruang lebih awal
		await get_tree().create_timer(2.5).timeout
	_tahap = "antre"
	_app.antre_online("ranked")
	while String(_app._mabar["langkah"]) not in ["tuan", "tamu"]:
		await get_tree().process_frame
	var tuan: bool = _app._mabar["langkah"] == "tuan"
	_kata("berpasangan sebagai %s" % _app._mabar["langkah"])
	_tahap = "sambung"
	while not Mabar.ada_teman():
		await get_tree().process_frame
	_kata("lawan %s tersambung" % Mabar.teman_tim.get("nama", "?"))
	await get_tree().create_timer(0.4).timeout
	_tahap = "siap"
	var b := _cari(_app, "SIAP")
	if b == null or b.disabled:
		return _gagal("tombol SIAP tidak bisa ditekan")
	await _potret("1_lobi")
	if _satu and _peran == "b":
		await get_tree().create_timer(4.0).timeout
		if _app._match != null or Mabar.siap_saya or not Mabar.siap_lawan:
			return _gagal("laga mulai padahal baru satu yang siap")
		await _potret("2_lawan_siap")
		_kata("lawan siap, aku belum, laga menunggu")
		_app.show_screen("beranda")      # keluar lobi, lawan harus diberi tahu
		await get_tree().create_timer(1.0).timeout
		print("RANKED b OK")
		return get_tree().quit()
	if _peran == "b":
		await get_tree().create_timer(1.0).timeout
	b = _cari(_app, "SIAP")
	b.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	await _potret("2_siap")
	if _satu:
		while String(_app._mabar["langkah"]) != "":
			if _app._match != null:
				return _gagal("laga mulai padahal baru satu yang siap")
			await get_tree().process_frame
		_kata("lawan keluar lobi, pesan: %s" % _app._ranked["pesan"])
		print("RANKED a OK")
		return get_tree().quit()
	_tahap = "muat"
	while _app._match == null or _app._match.hud == null:
		await get_tree().process_frame
	var m = _app._match
	_kata("laga mulai, lapangan %s, timku %d" % [m.cfg.get("lapangan", "?") if "cfg" in m else "?", m.timku])
	if m.timku != (0 if tuan else 1):
		return _gagal("tim yang dikendalikan salah")
	_tahap = "laga"
	while is_instance_valid(m) and not m._ended:
		if m.human != null:
			m.hud.joy = Vector2(sin(_t * 1.3), cos(_t * 0.7))
		await get_tree().physics_frame
	_tahap = "hasil"
	_kata("selesai, skor %s" % str(m.score if is_instance_valid(m) else "?"))
	var saya := {}
	while int(saya.get("menang", 0)) + int(saya.get("kalah", 0)) + int(saya.get("seri", 0)) < 1:
		await get_tree().create_timer(1.0).timeout
		var p := await Online.profil_ranked()
		if p["ok"]:
			saya = p["data"]
			saya = saya.get("ranked", saya) if saya.get("ranked") is Dictionary else saya
	_kata("poin %s, menang %s kalah %s seri %s" % [saya.get("poin"), saya.get("menang"), saya.get("kalah"), saya.get("seri")])
	print("RANKED %s OK" % _peran)
	get_tree().quit()
