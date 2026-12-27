extends Node
## HUD tidak boleh menggambar ulang lapis utamanya tiap bingkai saat
## tidak ada yang bergerak: nama kepala, bidikan, pesan, dan tirai yang
## memang bergerak tetap digambar tiap bingkai supaya mulus.
const Hud = preload("res://scripts/hud.gd")

var salah := 0

func _cek(ok: bool, teks: String) -> void:
	print(("LULUS " if ok else "GAGAL ") + teks)
	salah += int(not ok)

class GamePalsu:
	var state := "end"
	var charge := -1.0
	var charge2 := -1.0
	var isi := [0.0, 0.0]
	var berdua := false
	var human = null
	var orang2 = null

	func bidik_aktif(_siapa := 0) -> bool:
		return false

func _ready() -> void:
	var hud = Hud.new()
	add_child(hud)
	hud.size = Vector2(1280, 720)
	var gambar := [0]
	hud.draw.connect(func() -> void: gambar[0] += 1)
	for i in 30:
		await get_tree().process_frame
	_cek(gambar[0] <= 2,
		"tanpa laga HUD tidak digambar ulang tiap bingkai: %d kali dalam 30 bingkai" % gambar[0])
	hud.set_process(false)
	var game := GamePalsu.new()
	hud.game = game
	_cek(not hud._perlu_gambar_utama(), "laga selesai dan diam: lapis utama tidak perlu digambar")
	hud._msg_t = 1.0
	_cek(hud._perlu_gambar_utama(), "pesan melayang tetap digambar tiap bingkai")
	hud._msg_t = 0.0
	hud._tirai_t = 0.1
	_cek(hud._perlu_gambar_utama(), "tirai tetap digambar tiap bingkai")
	hud._tirai_t = -1.0
	game.state = "play"
	var nama_lama: int = Settings.nama_pemain
	Settings.nama_pemain = 1
	_cek(hud._perlu_gambar_utama(), "nama di atas kepala bergerak mengikuti pemain tiap bingkai")
	Settings.nama_pemain = 0
	_cek(not hud._perlu_gambar_utama(), "nama mati dan tidak ada bidikan: lapis utama diam")
	game.charge = 0.5
	game.human = RefCounted.new()
	_cek(hud._perlu_gambar_utama(), "tenaga tembakan tetap digambar tiap bingkai")
	Settings.nama_pemain = nama_lama
	print("HUD: SELESAI, salah %d" % salah)
	get_tree().quit(1 if salah > 0 else 0)
