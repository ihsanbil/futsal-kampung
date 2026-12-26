extends "res://scripts/layar/dasar.gd"
## Pusat online: pengumuman dari panel web, riwayat laga, kotak hadiah,
## misi harian online, turnamen terjadwal, dan profil pemain. Panel dan
## kartu mengikuti bahasa visual beranda, ikon gaya yang sama.

const Bahasa = preload("res://scripts/bahasa.gd")
const TAB := ["Pengumuman", "Riwayat", "Kotak hadiah", "Misi online", "Turnamen online", "Profil", "Event", "Gacha"]
static var _kini := 0
static var profil_nama := ""
var _isi: VBoxContainer
var _data := {}

func isi() -> void:
	kepala(Bahasa.t(TAB[_kini]), "Dari HAQ Studio, untuk pemain online")
	tab(TAB, _kini, func(i: int) -> void:
		_kini = i
		ulang())
	var v := panel(Rect2(TEPI, 152, w - TEPI * 2.0, h - 196), "", {}, 8)
	var gl := ScrollContainer.new()
	gl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gl)
	_isi = kolom(10)
	_isi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gl.add_child(_isi)
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])
	if bool(app._pusat.get("contoh", false)):
		_data = app._pusat.get("data", {})
		_gambar()
	elif _kini == 0:
		_isi.add_child(paragraf("Memuat pengumuman dari haqstudio.my.id...", 18, UI.SAMAR))
		_muat_pengumuman()
	elif not Online.sudah_masuk():
		_kosong("akun", "Masuk Mode Online dulu", "Menu ini memakai akunmu supaya riwayat, hadiah, dan misimu ikut tersimpan.")
	else:
		_isi.add_child(paragraf("Memuat...", 18, UI.SAMAR))
		_muat()

func _muat_pengumuman() -> void:
	var r := await Online.muat_pengumuman()
	if not is_instance_valid(_isi):
		return
	_data = {"pengumuman": r.get("data", {})}
	_gambar()
	if r["ok"]:
		Online.tandai_pengumuman_dibaca()

func _muat() -> void:
	var r: Dictionary
	match _kini:
		1: r = await Online.riwayat_laga()
		2: r = await Online.kotak_hadiah()
		3: r = await Online.misi_online()
		4: r = await Online.turnamen_online()
		5: r = await Online.profil_pemain(profil_nama if profil_nama != "" else Online.username)
		6: r = await Online.event_online()
		7: r = await Online.gacha_online()
		_: r = {"ok": true, "data": {}}
	if not is_instance_valid(_isi):
		return
	if not bool(r.get("ok", false)):
		_data = {"galat": Online.pesan_galat(String(r.get("error", "")))}
	else:
		_data = r.get("data", {})
	_gambar()

func _gambar() -> void:
	for c in _isi.get_children():
		c.queue_free()
	if String(_data.get("galat", "")) != "":
		_kosong("wifi", "Belum bisa dimuat", String(_data["galat"]))
		return
	match _kini:
		0: _pengumuman()
		1: _riwayat()
		2: _hadiah()
		3: _misi()
		4: _turnamen()
		5: _profil()
		6: _event()
		7: _gacha()

func _kartu(ikon: String, warna: Color, judul: String, isi_teks: String,
		tombol := "", tekan := Callable(), mati := false) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({
		"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": Color(warna, 0.65), "tebal": 2.0,
		"atas": Color(warna.darkened(0.78), 0.82)}).isian(16, 12))
	var b := baris(14)
	p.add_child(b)
	b.add_child(UI.icon(ikon, 44, warna))
	var v := kolom(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(tulisan(judul, 21, UI.KAIN, true))
	if isi_teks != "":
		v.add_child(paragraf(isi_teks, 17, UI.SAMAR))
	b.add_child(v)
	if tombol != "":
		var t := UI.button(tombol, UI.KUNYIT if not mati else UI.REDUP, Vector2(150, 48), 17)
		t.disabled = mati
		if tekan.is_valid():
			t.pressed.connect(tekan)
		b.add_child(t)
	_isi.add_child(p)

func _kosong(ikon: String, judul: String, isi_teks: String) -> void:
	_kartu(ikon, UI.KUNYIT, judul, isi_teks)

func _pengumuman() -> void:
	var p: Dictionary = _data.get("pengumuman", {}) if _data.get("pengumuman", {}) is Dictionary else {}
	if not bool(p.get("tampil", false)):
		_kosong("lonceng", "Belum ada pengumuman", "Pengumuman dari panel admin haqstudio.my.id akan muncul di sini dan di web sekaligus.")
		return
	var penting := String(p.get("bentuk", "modal")) == "modal"
	_kartu("lonceng", UI.EMAS if penting else UI.KUNYIT,
		String(p.get("judul", "Pengumuman")) if String(p.get("judul", "")) != "" else "Pengumuman",
		String(p.get("teks", "")) + ("\n\nPengumuman penting dari HAQ Studio." if penting else ""))
	_kartu("dunia", UI.DAUN, "Satu sumber dengan web",
		"Pengumuman ini ditulis IHSAN dari panel admin haqstudio.my.id, tayang di web dan di game sekaligus.")

func _riwayat() -> void:
	var daftar: Array = _data.get("riwayat", [])
	if daftar.is_empty():
		_kosong("riwayat", "Belum ada laga online", "Hasil Seru-seruan dan Ranked akan tercatat di sini sesudah laga selesai.")
		return
	for r in daftar:
		var hasil := String(r.get("hasil", ""))
		var warna := UI.DAUN if hasil == "menang" else UI.CABAI if hasil == "kalah" else UI.SAMAR
		_kartu("piala" if String(r.get("mode", "")) == "ranked" else "dunia", warna,
			"%s lawan %s" % [hasil.capitalize(), String(r.get("lawan", ""))],
			"%s, skor %s - %s, poin %s, %s" % [
				"Ranked" if String(r.get("mode", "")) == "ranked" else "Seru-seruan",
				str(r.get("skorSaya", "-")), str(r.get("skorLawan", "-")),
				("+" if int(r.get("poin", 0)) > 0 else "") + str(int(r.get("poin", 0))),
				Online.nama_platform(String(r.get("platformLawan", "")))])

func _hadiah() -> void:
	var daftar: Array = _data.get("hadiah", [])
	if daftar.is_empty():
		_kosong("hadiah", "Kotak hadiah kosong", "Hadiah misi, musim ranked, dan kiriman HAQ Studio terkumpul di sini.")
		return
	for h in daftar:
		var diambil := bool(h.get("diambil", false))
		var id_h := String(h.get("id", ""))
		_kartu("hadiah", UI.SAMAR if diambil else UI.EMAS, String(h.get("judul", "Hadiah")),
			String(h.get("isi", "")) + "\n%d koin" % int(h.get("koin", 0)),
			"Sudah diambil" if diambil else "Ambil hadiah",
			func() -> void: _ambil_hadiah(id_h), diambil)

func _ambil_hadiah(id_h: String) -> void:
	var r := await Online.ambil_hadiah(id_h)
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		Data.koin += int(r["data"].get("koin", 0))
		Data.simpan()
		Online.unggah_sekarang()
		app.toast("Hadiah masuk, koin bertambah")
		_muat()
	else:
		app.toast(Online.pesan_galat(String(r.get("error", ""))))

func _misi() -> void:
	var daftar: Array = _data.get("misi", [])
	if daftar.is_empty():
		_kosong("bintang", "Misi hari ini belum ada", "Misi online diatur dari panel admin HAQ Studio.")
		return
	for m in daftar:
		var selesai := bool(m.get("selesai", false))
		var diambil := bool(m.get("diambil", false))
		var id_m := String(m.get("id", ""))
		_kartu("bintang", UI.EMAS if selesai and not diambil else UI.KUNYIT,
			String(m.get("judul", "Misi")),
			"Progres %d dari %d, hadiah %d koin masuk kotak hadiah" % [
				int(m.get("progres", 0)), int(m.get("target", 1)), int(m.get("koin", 0))],
			"Sudah diambil" if diambil else "Ambil misi" if selesai else "Belum selesai",
			func() -> void: _ambil_misi(id_m), diambil or not selesai)

func _ambil_misi(id_m: String) -> void:
	var r := await Online.ambil_misi(id_m)
	if is_instance_valid(self):
		app.toast("Hadiah misi masuk kotak hadiah" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

func _turnamen() -> void:
	var daftar: Array = _data.get("turnamen", [])
	if daftar.is_empty():
		_kosong("piala", "Belum ada turnamen online", "Jadwal turnamen diatur dari panel admin HAQ Studio dan tampil di sini.")
		return
	for t in daftar:
		var status := String(t.get("status", "daftar"))
		var teks_status: String = {"daftar": "Pendaftaran dibuka", "ditunda": "Ditunda, peserta kurang dari 4",
			"berjalan": "Bagan sudah dibuat"}.get(status, status)
		var bagan_teks := ""
		for pasangan in t.get("bagan", []):
			bagan_teks += "\n%s lawan %s" % [String(pasangan.get("kiri", "")),
				String(pasangan.get("kanan", "bye")) if pasangan.get("kanan") != null else "bye"]
		var id_t := String(t.get("id", ""))
		_kartu("piala", UI.EMAS, String(t.get("nama", "Turnamen online")),
			"%s, %d peserta, hadiah %d koin%s" % [teks_status,
				int(t.get("jumlahPeserta", 0)), int(t.get("hadiahKoin", 0)), bagan_teks],
			"Sudah daftar" if bool(t.get("terdaftar", false)) else "Daftar turnamen",
			func() -> void: _daftar_turnamen(id_t),
			bool(t.get("terdaftar", false)) or status != "daftar")

func _daftar_turnamen(id_t: String) -> void:
	var r := await Online.daftar_turnamen(id_t)
	if is_instance_valid(self):
		app.toast("Kamu terdaftar di turnamen" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()

func _profil() -> void:
	if String(_data.get("username", "")) == "":
		_kosong("akun", "Profil belum dimuat", "Ketuk username di chat atau daftar teman untuk melihat profil pemain.")
		return
	var st: Dictionary = _data.get("statistik", {})
	var rk: Dictionary = _data.get("ranked", {})
	var plat := String(_data.get("platform", ""))
	_kartu(Online.ikon_platform(plat) if plat != "" else "akun", UI.KUNYIT,
		String(_data["username"]),
		"%s%s" % ["Online, main di " + Online.nama_platform(plat) if bool(_data.get("online", false)) else "Sedang offline",
			", sejak " + Time.get_date_string_from_unix_time(int(int(_data.get("sejak", 0)) / 1000)) if int(_data.get("sejak", 0)) > 0 else ""])
	for plat_r in ["mobile", "pc"]:
		var p: Dictionary = rk.get(plat_r, {})
		_kartu("piala", UI.EMAS, "Ranked " + Online.nama_platform(plat_r),
			"%s, %d poin, menang %d, kalah %d, seri %d" % [String(p.get("tingkat", "Gang")),
				int(p.get("poin", 1000)), int(p.get("menang", 0)),
				int(p.get("kalah", 0)), int(p.get("seri", 0))])
	_kartu("taktik", UI.DAUN, "Statistik online",
		"%d laga, %d gol, menang %d, kalah %d, seri %d" % [int(st.get("lagaOnline", 0)),
			int(st.get("gol", 0)), int(st.get("menang", 0)),
			int(st.get("kalah", 0)), int(st.get("seri", 0))])
	if String(_data["username"]) != Online.username:
		var nama := String(_data["username"])
		_kartu("teman", UI.KUNYIT, "Jadi teman", "Undang " + nama + " jadi teman. Undangan harus diterima dulu.",
			"Undang teman", func() -> void: _undang(nama))

func _undang(nama: String) -> void:
	var r := await Online.undang_teman(nama)
	if is_instance_valid(self):
		app.toast("Undangan teman terkirim" if bool(r.get("ok", false))
			else Online.pesan_galat(String(r.get("error", ""))))


func _event() -> void:
	var daftar: Array = _data.get("event", [])
	if daftar.is_empty():
		_kosong("kalender", "Belum ada event", "Event dari panel admin HAQ Studio akan tampil di sini.")
		return
	for e in daftar:
		var status := String(e.get("status", "berjalan"))
		var teks_status: String = {"berjalan": "Berjalan", "akan_datang": "Akan datang", "selesai": "Selesai"}.get(status, status)
		var id_e := String(e.get("id", ""))
		var progres := int(e.get("progres", 0))
		var target := int(e.get("target", 1))
		var tombol := "Ikut event"
		var mati := status == "selesai"
		if bool(e.get("terdaftar", false)):
			tombol = "Klaim hadiah" if progres >= target else "Sedang ikut"
			mati = progres < target
		_kartu("kalender", UI.EMAS, String(e.get("judul", "Event")),
			"%s, %s sampai %s\n%s\nTarget %d dari %d, hadiah %d koin%s" % [teks_status,
				Time.get_date_string_from_unix_time(int(int(e.get("mulai", 0)) / 1000)),
				Time.get_date_string_from_unix_time(int(int(e.get("selesai", 0)) / 1000)),
				String(e.get("syarat", "")), progres, target, int(e.get("hadiahKoin", 0)),
				", " + String(e.get("hadiahPerlengkapan", "")) if String(e.get("hadiahPerlengkapan", "")) != "" else ""],
			tombol, func() -> void: _aksi_event(id_e, bool(e.get("terdaftar", false))), mati)

func _aksi_event(id_e: String, sudah_ikut: bool) -> void:
	var r := await Online.klaim_event(id_e) if sudah_ikut else await Online.ikut_event(id_e)
	if is_instance_valid(self):
		app.toast("Hadiah event masuk kotak hadiah" if sudah_ikut and bool(r.get("ok", false)) else "Kamu ikut event" if bool(r.get("ok", false)) else Online.pesan_galat(String(r.get("error", ""))))
		if bool(r.get("ok", false)):
			_muat()


func _gacha() -> void:
	var g: Dictionary = _data.get("gacha", {})
	if g.is_empty():
		_kosong("hadiah", "Gacha belum dibuka", "Isi gacha diatur dari panel admin HAQ Studio.")
		return
	var peluang: Dictionary = g.get("peluang", {})
	var hasil: Dictionary = _data.get("hasil", {})
	if not hasil.is_empty():
		var item: Dictionary = hasil.get("item", {})
		_kartu("hadiah", UI.EMAS, "Dapat: " + String(item.get("nama", "")),
			"Tingkat %s, %s.%s" % [String(item.get("tingkat", "")), String(item.get("jenis", "")),
				" Duplikat, kembali %d koin." % int(hasil.get("kembaliKoin", 0)) if bool(hasil.get("duplikat", false)) else ""])
	_kartu("hadiah", UI.KUNYIT, "Gacha kosmetik",
		"Harga %d koin hasil main. Tidak ada uang asli, tidak ada pembelian koin. Isinya kosmetik dan koleksi, tidak mengubah kekuatan laga.\nPeluang: Biasa %d%%, Langka %d%%, Epik %d%%, Legenda %d%%.\nPity: Epik atau Legenda dijamin pada putaran ke-%d, sekarang %d. Duplikat kembali 20%% koin." % [
			int(g.get("harga", 100)), int(peluang.get("biasa", 60)), int(peluang.get("langka", 28)),
			int(peluang.get("epik", 9)), int(peluang.get("legenda", 3)),
			int(g.get("pityTarget", 25)), int(_data.get("pity", 0))],
		"Putar %d koin" % int(g.get("harga", 100)), _putar_gacha,
		Data.koin < int(g.get("harga", 100)))
	for item in g.get("isi", []):
		_kartu("bintang", UI.EMAS if String(item.get("tingkat", "")) in ["epik", "legenda"] else UI.KUNYIT,
			String(item.get("nama", "")), "Tingkat %s, %s" % [String(item.get("tingkat", "")), String(item.get("jenis", ""))])

func _putar_gacha() -> void:
	var g: Dictionary = _data.get("gacha", {})
	var harga := int(g.get("harga", 100))
	if Data.koin < harga:
		app.toast("Koin hasil main belum cukup")
		return
	var r := await Online.putar_gacha()
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		Data.koin = Data.koin - harga + int(r["data"].get("kembaliKoin", 0))
		Data.simpan()
		Online.unggah_sekarang()
		_data["hasil"] = r["data"]
		_data["pity"] = int(r["data"].get("pity", 0))
		_data["koleksi"] = r["data"].get("koleksi", [])
		_gambar()
	else:
		app.toast(Online.pesan_galat(String(r.get("error", ""))))
