extends Node
## Regresi audit berikutnya: POWER tamu, stik, MSAA menu, culling.
const Lancar = preload("res://scripts/lancar.gd")
const Stik = preload("res://scripts/stik.gd")
var gagal := 0

func _cek(ok: bool, n: String) -> void:
	if not ok:
		gagal += 1
		print("GAGAL ", n)

func _ready() -> void:
	# POWER tamu tidak boleh berubah jadi tendang di protokol mabar
	var b := StreamPeerBuffer.new()
	b.data_array = Mabar.bungkus_tombol("power", true, 0.0)
	b.get_u8()
	var t := Mabar.buka_tombol(b)
	_cek(t.size() == 3 and t[0] == "power" and t[1], "tombol POWER tamu tetap power: " + str(t))
	# Stik punya POWER di LT dan bisa ditata ulang
	_cek(Stik.FUNGSI.has("power") and Stik.FUNGSI["power"][0] == "LT", "stik POWER LT")
	_cek(Settings.PAD_AWAL.get("power", "") == "LT", "bawaan stik POWER LT")
	# Menu utama HP lemah tanpa MSAA, sama seperti panggung
	Settings.pc = false
	for g in [0, 1]:
		Settings.pilih_grafis(g)
		var vp := SubViewport.new()
		add_child(vp)
		Lancar.menu(vp)
		_cek(vp.msaa_3d == Viewport.MSAA_DISABLED, "menu grafis %d tanpa MSAA" % g)
		vp.queue_free()
	print("AUDIT LANJUT ", "OK" if gagal == 0 else "GAGAL %d" % gagal)
	get_tree().quit(0 if gagal == 0 else 1)
