extends Node
## Foto cepat layar menu saja: LAYAR="beranda,karier,cepat,latihan,tim:0,tim:1,tim:2,tim:3,tantangan,atur".
const App = preload("res://scripts/main.gd")
func _ready() -> void:
	var dir := OS.get_environment("FOTO_DIR")
	if OS.get_environment("KUALITAS") != "":
		Settings.quality = int(OS.get_environment("KUALITAS"))
	Settings.bahasa = int(OS.get_environment("BAHASA")) if OS.get_environment("BAHASA") != "" else 0
	Data.koin = 420
	Data.level = 11
	Data.xp = 300
	Data.klub["jalur"] = {"xp": 1130, "ambil": [0, 1, 2], "musim": 1}
	Data.runtun = 3
	Data.jurus = ["kilat"]
	Data.bintang = {"0": 0b111, "1": 0b011, "2": 0b001, "3": 0b111}
	Data.catat("gol", 9)
	Data.tim["latih"] = {"lari": 2, "tembak": 1}
	_contoh()
	var app = App.new()
	add_child(app)
	Data.awal_selesai = true      # foto menu pemain lama, onboarding sudah selesai
	app.mode = "offline"      # foto layar lama seperti sesudah memilih Mode Offline
	var datar := OS.get_environment("DATAR") != ""      # tanpa latar 3D: jauh lebih cepat
	get_viewport().disable_3d = true
	for l in OS.get_environment("LAYAR").split(","):
		var a := l.split(":")
		if a[0] != "undangan":
			Chat._undangan_ruang.clear()
			Chat._segar_kartu()
		if a[0] not in ["chat", "teman", "chatteman", "undangan", "aturan"]:
			Chat.tutup()
			Chat._foto = false
		if a.size() > 1 and App.LAYAR.has(a[0]) and "_kini" in App.LAYAR[a[0]]:
			App.LAYAR[a[0]].set("_bab" if a[0] == "orang" else "_kini", int(a[1]))
		if a.size() > 2 and a[0] == "toko":      # toko:1:baju/9
			var Tk = App.LAYAR["toko"]
			Tk._jenis = a[2].get_slice("/", 0)
			Tk._pilih = a[2]
		if a[0] == "legenda":      # legenda:0..4 halaman; :5 cadangan di pekan pertama, :6 akhir musim, :7 pensiun
			_contoh_karier(int(a[1]) if a.size() > 1 else 0)
		if a[0] == "vs":
			app.buka_vs(a[1] if a.size() > 1 and a[1] != "" else "bebas", 4)
			if a.size() > 2:
				app.vs["cara"] = int(a[2])
				app.vs["tab"] = 1
		if a[0] == "mabar":
			var langkah_mabar := int(a[1]) if a.size() > 1 else 0
			if langkah_mabar >= 4:      # 4 online belum masuk, 5 online sudah masuk, 6 kode ruang besar, 7 ruang online dengan chat ruang
				app._mabar["tab"] = 1
				app._mabar["langkah"] = "kode_tuan" if langkah_mabar == 6 else "tuan" if langkah_mabar == 7 else ""
				if langkah_mabar in [8, 9]:      # 2 lawan 2: 8 tuan rumah, 9 teman
					app._mabar["langkah"] = "regu"
					app._mabar["kode"] = "482913"
					Mabar.peran = "tuan" if langkah_mabar == 8 else "tamu"
					Mabar.regu = true
					Mabar._teman = int(langkah_mabar == 9)
					Mabar.kursiku = 0 if langkah_mabar == 8 else 2
					Mabar.kursi = [{"username": "pemain_a", "platform": "mobile", "siap": langkah_mabar == 9, "ada": true}, null,
						{"username": "garuda_muda", "platform": "pc", "siap": langkah_mabar == 8, "ada": true}, {"username": "sinta_fc_jaya", "platform": "mobile", "siap": false, "ada": true} if langkah_mabar == 8 else null]
				if langkah_mabar == 7:
					Mabar.jalur = "online"
					Mabar.peran = "tuan"
					Mabar.teman_tim = Mabar.rapikan(Data.tim_laga(app.semua_tim()[9]))
					app._mabar["chat"] = [
						{"id": "foto1", "username": "garuda_muda", "teks": "Siap main, jangan lupa pemanasan"},
						{"id": "foto2", "username": "pemain_a", "teks": "Siap, aku atur lapangan dulu"}]
				app._mabar["kode"] = "482913"
				if langkah_mabar >= 5:
					Online.username = "pemain_a"
					Online._token = "contoh-foto"
					Online.keadaan_save = "tersinkron"
					Online.pesan_save = ""
			else:
				app._mabar["tab"] = 0
				app._mabar["langkah"] = ["", "cari", "tuan", "tamu"][langkah_mabar]
			Mabar.ruang = {"192.168.1.7": {"nama": "Putra Cibening", "cocok": true, "t": 0}}
			Mabar.teman_tim = Mabar.rapikan(Data.tim_laga(app.semua_tim()[9])) if a.size() > 2 else {}
		if a[0] in ["awal", "masukonline", "tanpainternet"]:
			Online.username = ""
			Online._token = ""
			app.mode = "" if a[0] == "awal" else "online"
			app._akun["langkah"] = "masuk"
			app._akun["kembali"] = "awal"
			app._akun["username"] = "pemain_a"
			app._akun["jaringan"] = "tidak" if a[0] == "tanpainternet" else "ada"
		if a[0] == "akun":
			var langkah_akun := ["masuk", "daftar", "verifikasi", "lupa", "reset", "profil", "ganti_pin", "hapus"]
			app._akun["langkah"] = langkah_akun[int(a[1]) if a.size() > 1 else 0]
			app._akun["kembali"] = "awal"
			app._akun["jaringan"] = "ada"
			app.mode = "online"
			app._akun["username"] = "pemain_a"
			app._akun["email"] = "pemain@contoh.id"
			if app._akun["langkah"] in ["profil", "ganti_pin", "hapus"]:
				Online.username = "pemain_a"
				Online._token = "contoh-foto"
			else:
				Online._token = ""
				Online.keadaan_save = "tersinkron"
				Online.pesan_save = ""
		if a[0] == "bentrok":  # nama lama, kini profil auto save tanpa modal
			Online.username = "pemain_a"
			Online._token = "contoh-foto"
			Online.keadaan_save = "tersinkron"
			Online.pesan_save = ""
			app._akun["langkah"] = "profil"
			app.show_screen("akun")
		if a[0] == "pusat":
			app.mode = "online"
			Online.username = "pemain_a"
			Online._token = "contoh"
			app._pusat = {"contoh": true, "data": {
				"pengumuman": {"tampil": true, "bentuk": "modal", "judul": "Turnamen akhir pekan", "teks": "Turnamen online dibuka Sabtu malam. Daftar dari menu Turnamen online, hadiahnya koin hasil main.", "aksi": "tutup", "tombol": "Siap"},
				"riwayat": [{"mode": "ranked", "lawan": "garuda_muda", "skorSaya": 3, "skorLawan": 2, "poin": 25, "platformLawan": "mobile", "waktu": 1798761600000}, {"mode": "seru", "lawan": "bintang_kecil", "skorSaya": 2, "skorLawan": 2, "poin": 0, "platformLawan": "pc", "waktu": 1798675200000}],
				"hadiah": [{"id": "contoh1", "judul": "Hadiah musim Kampung", "isi": "Koin hasil main, bukan uang asli.", "koin": 1000, "diambil": false}, {"id": "contoh2", "judul": "Bonus masuk", "isi": "Sudah kamu ambil.", "koin": 100, "diambil": true}],
				"misi": [{"id": "main", "judul": "Main online sekali", "target": 1, "progres": 1, "koin": 100, "selesai": true, "diambil": false}, {"id": "gol", "judul": "Cetak 3 gol online", "target": 3, "progres": 2, "koin": 150, "selesai": false, "diambil": false}],
				"turnamen": [{"id": "contoh", "nama": "Piala Kampung Sabtu", "mulai": 1798938000000, "platform": "semua", "status": "berjalan", "jumlahPeserta": 4, "hadiahKoin": 2000, "bagan": [{"ronde": 1, "kiri": "pemain_a", "kanan": "garuda_muda", "pemenang": ""}, {"ronde": 1, "kiri": "sinta_fc", "kanan": "bima_11", "pemenang": ""}], "terdaftar": true}],
				"username": "garuda_muda", "online": true, "platform": "pc", "sejak": 1798761600000,
				"ranked": {"mobile": {"poin": 1120, "tingkat": "Kampung", "menang": 8, "kalah": 3, "seri": 1},
					"pc": {"poin": 1240, "tingkat": "Kecamatan", "menang": 14, "kalah": 3, "seri": 1}},
				"event": [{"id": "contoh", "judul": "Event Contoh: Main Bareng Akhir Pekan", "status": "berjalan", "mulai": 1798761600000, "selesai": 1801440000000, "syarat": "Main online 3 kali selama event", "progres": 2, "target": 3, "hadiahKoin": 500, "hadiahPerlengkapan": "Bola panda", "terdaftar": true}],
				"gacha": {"harga": 100, "pityTarget": 25, "peluang": {"biasa": 60, "langka": 28, "epik": 9, "legenda": 3}, "isi": [{"nama": "Seragam Emas Arena", "tingkat": "epik", "jenis": "seragam"}, {"nama": "Kartu Koleksi Legenda Gang", "tingkat": "legenda", "jenis": "kartu pemain"}]},
				"pity": 24, "hasil": {"item": {"nama": "Seragam Emas Arena", "tingkat": "epik", "jenis": "seragam"}, "duplikat": false, "kembaliKoin": 0},
				"statistik": {"lagaOnline": 26, "menang": 22, "kalah": 3, "seri": 1, "gol": 61}}}
			app.buka_pusat(int(a[1]) if a.size() > 1 else 0, "garuda_muda")
		if a[0] in ["berandaonline", "ranked"]:
			app.mode = "online"
			Online.username = "pemain_a"
			Online._token = "foto"
			Online.keadaan_save = "tersinkron"
			Online.pesan_save = ""
			if OS.get_environment("RANKED_KOSONG") == "":
				app._ranked = {"akun": "pemain_a", "platform": "mobile", "contoh": true, "dimuat": true, "sibuk": false, "pesan": "",
					"profil": {"poin": 1075, "tingkat": "Kampung", "menang": 5, "kalah": 2, "seri": 1},
					"saya": {"peringkat": 4, "username": "pemain_a", "poin": 1075, "tingkat": "Kampung", "menang": 5, "kalah": 2, "seri": 1},
					"papan": [
						{"peringkat": 1, "username": "garuda_muda", "platform": "mobile", "poin": 1240, "tingkat": "Kecamatan", "menang": 14, "kalah": 3, "seri": 1, "saya": false},
						{"peringkat": 2, "username": "sinta_fc", "platform": "mobile", "poin": 1165, "tingkat": "Kampung", "menang": 10, "kalah": 4, "seri": 0, "saya": false},
						{"peringkat": 3, "username": "bima_11", "platform": "mobile", "poin": 1100, "tingkat": "Kampung", "menang": 7, "kalah": 3, "seri": 2, "saya": false},
						{"peringkat": 4, "username": "pemain_a", "platform": "mobile", "poin": 1075, "tingkat": "Kampung", "menang": 5, "kalah": 2, "seri": 1, "saya": true},
						{"peringkat": 5, "username": "dodi_rt05", "platform": "mobile", "poin": 1020, "tingkat": "Gang", "menang": 3, "kalah": 2, "seri": 0, "saya": false},
						{"peringkat": 6, "username": "kapten_rt", "platform": "mobile", "poin": 985, "tingkat": "Gang", "menang": 2, "kalah": 2, "seri": 1, "saya": false},
						{"peringkat": 7, "username": "sari_fc", "platform": "mobile", "poin": 950, "tingkat": "Gang", "menang": 2, "kalah": 3, "seri": 0, "saya": false},
						{"peringkat": 8, "username": "bimo_gang", "platform": "mobile", "poin": 915, "tingkat": "Gang", "menang": 1, "kalah": 3, "seri": 1, "saya": false}]}
			load("res://scripts/layar/beranda.gd").set("kelompok", OS.get_environment("KELOMPOK"))
			app.show_screen("beranda" if a[0] == "berandaonline" else "ranked")
			if a[0] == "ranked":
				app._ranked["musim"] = {"nama": "Musim Januari 2027", "mulai": 1798761600000, "selesai": 1801440000000}
				app._ranked["hadiah_musim"] = 1000
				app._ranked["bisa_klaim_musim"] = false
				app.show_screen("ranked")
		elif a[0] == "mulai":
			Data.awal_selesai = false
			app.mode = "offline"
			var Mulai = App.LAYAR["mulai"]
			Mulai._langkah = int(a[1]) if a.size() > 1 else 0
			Mulai._tim = Data.tim.duplicate(true)
			Mulai._tim["nama"] = "Garuda Gang"
			Mulai._tim["kode"] = "GRG"
			Mulai._pemain = {"nama": "Rangga", "nomor": 10, "posisi": 4, "mampu": preload("res://scripts/legenda.gd").calon(4)["mampu"], "bawaan": {"kaki": 0}, "tampil": {"muka": 4, "kulit": 4, "rambut": 1, "warna_rambut": 1, "jambang": 0}}
			app.show_screen("mulai")
		elif a[0] == "awal":
			app.show_screen("awal")
			if OS.get_environment("UPDATE") != "":
				Online.update_web = {"terbaru": "9.9.9", "minimum": "9.9.9", "catatan": "Menu baru, chat lebih aman, ranked lebih adil."}
				Online._segar_update()
				app.tampil_update(Online.wajib_update)
		elif a[0] in ["masukonline", "tanpainternet"]:
			app.show_screen("akun")
		elif a[0] == "aturan":
			app.mode = "online"
			app.show_screen("beranda")
			Chat.contoh_aturan_untuk_foto()
		elif a[0] == "chat":
			app.mode = "online"
			app.show_screen("beranda")
			Chat.contoh_untuk_foto()
		elif a[0] == "teman":
			app.mode = "online"
			app.show_screen("beranda")
			Chat.contoh_teman_untuk_foto()
		elif a[0] == "chatteman":
			app.mode = "online"
			app.show_screen("beranda")
			Chat.contoh_chat_teman_untuk_foto()
		elif a[0] == "undangan":
			app.mode = "online"
			app.show_screen("beranda")
			Chat.contoh_undangan_untuk_foto()
		elif a[0] == "masuk":
			var ms = app.Masuk.new()
			ms.tim = [Data.tim_laga(Data.tim), Data.tim_laga(app.semua_tim()[9])]
			ms.judul = "Piala antar-RT, semifinal"
			ms.tempat = "GOR"
			add_child(ms)
			ms.siap = true
			ms._t = 1.0
		elif a[0] == "beranda":
			load("res://scripts/layar/beranda.gd").set("kelompok", String(a[1]) if a.size() > 1 else "")
			if a.size() > 1 and a[1] == "online":
				app.mode = "online"
				Online.username = "pemain_a"
				Online._token = "foto"
			app.show_screen("beranda")
		elif a[0] not in ["bentrok", "pusat"]:
			app.show_screen(a[0])
		if a[0] == "tombol" and a.size() > 1:      # contoh satu tombol dipilih
			app._screen.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.get_script() == app.TataTombol)[0].pilih = "oper"
		if a.size() > 2 and a[0] == "tim":
			app._peragakan(a[2])      # contoh selebrasi, dipotret di tengah geraknya
		await get_tree().create_timer(1.3).timeout
		get_viewport().disable_3d = datar
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/menu-%s.png" % [dir, l.replace(":", "").replace("/", "-")])
		get_viewport().disable_3d = true
	get_tree().quit()

## Isi klub seolah sudah lama dimainkan: beberapa laga turnamen dan riwayatnya.
func _contoh() -> void:
	Data.tingkat_terbuka = 3
	Data.mulai_karier(2)
	Data.klub["piala"] = {"1": 2, "2": 1}
	for s in [[3, 1], [2, 2], [4, 0], [2, 1]].slice(0, int(OS.get_environment("LAGA")) if OS.get_environment("LAGA") != "" else 4):
		Data.siapkan_ronde()
		var l: Dictionary = Data.karier["laga"][Data.laga_berikut()]
		var lawan: Dictionary = Data.tim_karier(l["b"] if l["a"] == 0 else l["a"])
		var rapor := [{"i": 4, "nama": "Asep", "nomor": 5, "gol": s[0] - 1, "umpan": 0, "nilai": 7.9}, {"i": 2, "nama": "Budi", "nomor": 7, "gol": 1, "umpan": s[0] - 1, "nilai": 7.4}]
		Data.runtun = Data.runtun + 1 if s[0] > s[1] else 0
		Data.catat_rapor(rapor, 4)
		Data.Klub.catat({"skor": s, "pen": null}, Data.tim_laga(lawan), "Liga kelurahan, " + String(l["fase"]))
		Data.hasil_karier(s[0], s[1], null, [rapor, []])
		Data.Klub.cek_target(Data.karier, s)

## Karier satu pemain yang sudah berjalan beberapa musim.
func _contoh_karier(h: int) -> void:
	const L = preload("res://scripts/legenda.gd")
	seed(12)
	L.baru({"nama": "Rangga", "marga": "", "nomor": 10, "posisi": 4}, 3)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var musim: int = 1 if h == 5 else 2
	for x in 300:
		if L.berikut().is_empty():
			if h >= 6 and (h == 6 or int(L.aku()["umur"]) >= 36) and int(Data.legenda["musim"]) >= 2:
				break
			L.pilih(0 if not (Data.legenda["tawaran"] as Array).is_empty() else -1)
			continue
		if int(Data.legenda["musim"]) >= musim and h < 6 and int(L.berikut()["ronde"]) >= (1 if h == 5 else 5):
			break
		var g := r.randi_range(0, 2)
		L.catat({"skor": [g + 1, r.randi_range(0, 2)], "pen": [4, 3], "rapor": [{"nama": L.aku()["nama"], "nomor": 10, "gol": g, "umpan": 1}], "rapor2": [],
			"aku": {"nilai": 6.4 + g + r.randf(), "gol": g, "umpan": 1, "terbaik": int(g > 1), "tugas": 1, "kuning": 0, "merah": 0}})
	if h == 7:
		L.pensiun()
	load("res://scripts/layar/legenda.gd").set("_halaman", h if h < 5 else 0)
