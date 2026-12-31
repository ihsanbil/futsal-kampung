extends Node
## Cari kecamatan, unduh petanya dari pelayan kecil di dalam tes ini, pindah ke sana, lalu pasang "Rumahku".
const Jelajah = preload("res://scripts/jelajah.gd")
const Daerah = preload("res://scripts/daerah.gd")
const Unduh = preload("res://scripts/unduh_daerah.gd")
const PORT := 18765
const TUJUAN := "32.15.01"      # Karawang Barat; isinya di tes ini salinan peta bawaan
const RUSAK := "32.15.06"
var gagal := 0
var _pelayan := TCPServer.new()
var _tamu := []                 # [sambungan, permintaan, sisa jawaban]
var _berkas := {}
var _pelan := false

func _cek(b: bool, n: String) -> void:
	print("ok    " if b else "GAGAL ", n)
	if not b:
		gagal += 1

func _kempis(t: String) -> PackedByteArray:
	var b := t.to_utf8_buffer()
	var o := PackedByteArray()
	o.resize(4)
	o.encode_u32(0, b.size())
	o.append_array(b.compress(FileAccess.COMPRESSION_DEFLATE))
	return o

func _siapkan_berkas() -> void:
	var isi := FileAccess.get_file_as_bytes(Daerah.berkas(Daerah.BAWAAN))
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(isi)
	var sidik := h.finish().hex_encode().left(16)
	var cacat := isi.duplicate()
	cacat[cacat.size() / 2] ^= 255
	_berkas = {"/%s.f27" % TUJUAN: isi, "/%s.f27" % RUSAK: cacat,
		"/paket.bin": _kempis(JSON.stringify({"versi": 1, "paket": {"32.15": {TUJUAN: [isi.size(), sidik, 1000], RUSAK: [isi.size(), sidik, 1000]}}}))}

func _process(_dt: float) -> void:
	while _pelayan.is_connection_available():
		_tamu.append([_pelayan.take_connection(), "", PackedByteArray()])
	for t in _tamu.duplicate():
		var s: StreamPeerTCP = t[0]
		s.poll()
		if s.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_tamu.erase(t)
			continue
		if t[2].is_empty():
			if s.get_available_bytes() > 0:
				t[1] += s.get_string(s.get_available_bytes())
			if (t[1] as String).contains("\r\n\r\n"):
				var b: PackedByteArray = _berkas.get((t[1] as String).get_slice(" ", 1), PackedByteArray())
				t[2] = ("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["404 Tidak ada" if b.is_empty() else "200 OK", b.size()]).to_utf8_buffer() + b
				t[1] = ""
		else:
			var n: int = s.put_partial_data(t[2].slice(0, 2000 if _pelan else 200000))[1]
			t[2] = t[2].slice(n)
			if t[2].is_empty():
				s.disconnect_from_host()
				_tamu.erase(t)

func _sampai(syarat: Callable, detik := 20.0) -> bool:
	var habis := Time.get_ticks_msec() + detik * 1000.0
	while Time.get_ticks_msec() < habis:
		if syarat.call():
			return true
		await get_tree().process_frame
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.quality = 0
	Settings.otomatis = false
	Data.awal_selesai = true
	Data.jelajah = {}
	for f in DirAccess.get_files_at(Unduh.SIMPAN) if DirAccess.dir_exists_absolute(Unduh.SIMPAN) else PackedStringArray():
		DirAccess.remove_absolute(Unduh.SIMPAN + f)
	_siapkan_berkas()
	_cek(_pelayan.listen(PORT, "127.0.0.1") == OK, "pelayan tes menyala")
	Unduh.sumber = "http://127.0.0.1:%d/" % PORT
	_cek(Unduh.jumlah() > 7000, "nama %d kecamatan ada di dalam game" % Unduh.jumlah())
	_cek(Unduh.cari("tirtamulya")[0] == Daerah.BAWAAN, "mencari Tirtamulya")
	_cek(Unduh.cari("karawang barat")[0] == TUJUAN and Unduh.cari("tirtamulya karawang")[0] == Daerah.BAWAAN, "mencari dicampur nama kabupaten")
	_cek(Unduh.cari("zzzz").is_empty(), "nama ngawur: kosong")
	var j = Jelajah.new()
	add_child(j)
	j.toggle_pause()
	j.buka_kecamatan()
	var l = j.hud._papan
	_cek(l.has_method("pilih") and get_tree().paused, "layar pilih kecamatan terbuka")
	_cek(await _sampai(func() -> bool: return Unduh.daftar_siap()), "daftar paket diterima")
	l._cari.text = "karawang"
	l._isi_daftar()
	l.pilih(TUJUAN)
	_pelan = true
	l._jalankan()
	_cek(await _sampai(func() -> bool: return l.unduh.maju > 0.01, 5.0) and l.unduh.sedang == TUJUAN, "sedang mengunduh")
	l._jalankan()
	await _sampai(func() -> bool: return l.unduh.sedang == "", 5.0)
	_cek(l.unduh.sedang == "" and not Daerah.ada(TUJUAN), "unduhan bisa dibatalkan")
	_pelan = false
	l._jalankan()
	await _sampai(func() -> bool: return l.unduh.sedang == "")
	_cek(Daerah.ada(TUJUAN) and l.unduh.galat == "", "terunduh %s" % l.unduh.galat)
	await l.unduh.unduh(RUSAK)
	_cek(not Daerah.ada(RUSAK) and l.unduh.galat != "", "berkas yang rusak ditolak: %s" % l.unduh.galat)
	await l.unduh.unduh("11.01.01")
	_cek(l.unduh.galat.contains("belum dibuat"), "yang belum ada bilang apa adanya: %s" % l.unduh.galat)
	var pindah := [""]
	j.keluar.connect(func(t: String) -> void: pindah[0] = t)
	l.pilih(TUJUAN)
	l._jalankan()
	await _sampai(func() -> bool: return pindah[0] != "", 40.0)
	_cek(pindah[0] == "pindah_daerah" and Jelajah.Rumah.daerah() == TUJUAN and not get_tree().paused, "berangkat ke sana")
	j.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	j = Jelajah.new()
	add_child(j)
	_cek(Jelajah.Rumah.daerah() == TUJUAN and j.rumahku().is_empty(), "main di kecamatan yang baru, belum punya rumah")
	var d = Daerah.aktif
	var rm: Array = []
	for x in range(5, 60):
		rm = d.rumah(d.sel_di(Vector2(x * 40.0, 300)))
		if not rm.is_empty():
			break
	j.buka_peta()
	j.hud.peta.pasang(rm[0][0] + Vector2(1, 1), "Penanda")
	_cek(j.hud.peta._rumah_penanda().size() == 3, "rumah yang diketuk dikenali")
	j.hud.peta._perintah("rumahku")
	_cek(j.rumahku().size() == 3 and j.rumahku()[0] == rm[0][0], "Rumahku tersimpan")
	_cek(d.rumah_dekat(j.rumahku()[1], 0.5).is_empty(), "tempat mulainya di luar tembok")
	j.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	j = Jelajah.new()
	add_child(j)
	_cek(Vector2(j.me.global_position.x, j.me.global_position.z).distance_to(j.rumahku()[1]) < 0.5, "berikutnya mulai dari depan Rumahku")
	# game ditutup lalu dibuka lagi: semuanya dibaca ulang dari berkas
	var rk: Array = j.rumahku()
	j.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_cek(not JSON.stringify(Data.isi_simpan()).contains(TUJUAN), "letak rumah dan kecamatan tidak ikut simpanan yang dikirim ke server")
	Data.simpan()
	Data.jelajah = {}
	Jelajah.Rumah.lupa()
	Data.muat()
	j = Jelajah.new()
	add_child(j)
	_cek(Daerah.aktif.kode == TUJUAN and j.rumahku() == rk, "sesudah game dibuka lagi masih di kecamatan dan rumah yang sama")
	# simpanan 1.2.0 menaruh rumahnya di simpanan utama
	Data.jelajah["rumahku"] = {TUJUAN: [1.0, 2.0, 3.0, 4.0, 1.0, 0.0], "ngawur": 5}
	Data.jelajah["daerah"] = TUJUAN
	Data.simpan()
	Jelajah.Rumah.atur(TUJUAN, [])
	Jelajah.Rumah.atur_daerah("")
	Jelajah.Rumah.lupa()
	Data.muat()
	_cek(Jelajah.Rumah.di(TUJUAN).size() == 6 and Jelajah.Rumah.daerah() == TUJUAN and not Data.jelajah.has("rumahku") and not Data.jelajah.has("daerah"), "rumah dari 1.2.0 ikut dipindahkan")
	print("SELESAI gagal=%d" % gagal)
	get_tree().quit(int(gagal > 0))
