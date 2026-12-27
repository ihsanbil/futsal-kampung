extends "res://scripts/layar/dasar.gd"
## Atur, bagian Bantuan: cara main, online, keamanan, dan privasi dalam
## satu tempat, supaya pemain tidak perlu menebak dari menu lain.
## Daftar blokir di bagian Keamanan memakai API server yang sama dengan
## chat, jadi blokir bisa dibuka lagi dari sini.

const TAB := ["Cara main", "Online", "Keamanan", "Privasi"]
static var _kini := 0
var _daftar_blokir: VBoxContainer

func isi() -> void:
	kepala("Atur", "Bantuan")
	tab(app.TAB_ATUR, 5, app.buka_atur)
	tab(TAB, _kini, func(i: int) -> void:
		_kini = i
		ulang(), 140.0)
	var gl := ScrollContainer.new()
	gl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	taruh(gl, Vector2(TEPI, 196), Vector2(w - TEPI * 2.0, h - 244))
	var isi_v := kolom(12)
	isi_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gl.add_child(isi_v)
	match _kini:
		0: _cara_main(isi_v)
		1: _online(isi_v)
		2: _keamanan(isi_v)
		3: _privasi(isi_v)
	petunjuk([["A", "Pilih"], ["LB", "Bagian lain"], ["B", "Kembali"]])

var _warna_n := 0
var _kartu_kini: VBoxContainer

## Satu topik satu kartu kaca: ikon lingkaran berwarna, judul, lalu teks.
## Bukan dinding teks di satu panel balok.
func _judul(v: VBoxContainer, ikon: String, teks: String) -> void:
	var warna: Color = [UI.DAUN, UI.KUNYIT, UI.CABAI, Color("b478ff"),
		Color("ff5f9e"), UI.EMAS, UI.LANGIT][_warna_n % 7]
	_warna_n += 1
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"miring": 8.0,
		"sudut": [14.0, 14.0, 14.0, 14.0], "tepi": Color(warna, 0.55), "tebal": 1.5,
		"atas": Color(warna.darkened(0.72), 0.92),
		"bawah": Color(0.02, 0.05, 0.09, 0.94)}).isian(18, 13))
	v.add_child(p)
	var b := baris(16)
	p.add_child(b)
	var lingkaran := Panel.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(warna, 0.95)
	ls.set_corner_radius_all(27)
	lingkaran.add_theme_stylebox_override("panel", ls)
	lingkaran.custom_minimum_size = Vector2(54, 54)
	lingkaran.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var ic := UI.icon(ikon, 36, Color("10222e"))
	ic.size = Vector2(36, 36)
	ic.position = Vector2(9, 9)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lingkaran.add_child(ic)
	b.add_child(lingkaran)
	_kartu_kini = kolom(5)
	_kartu_kini.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kartu_kini.add_child(tulisan(teks.to_upper(), 23, UI.KAIN, true))
	b.add_child(_kartu_kini)

func _teks(_v: VBoxContainer, teks: String) -> void:
	_kartu_kini.add_child(paragraf(teks, 18, UI.SAMAR))

func _cara_main(v: VBoxContainer) -> void:
	_judul(v, "bola", "Tujuan laga")
	_teks(v, "Masukkan bola ke gawang lawan lebih banyak sebelum babak selesai. Satu tim lima pemain: kiper, fixo, dua ala, dan pivot.")
	_judul(v, "main", "Tombol dasar")
	_teks(v, "Stik layar menggerakkan pemain. OPER mengumpan, TEMBAK menendang dan ditahan untuk tenaga, LARI membuat sprint tetapi menguras napas, JURUS mengeluarkan gocekan khusus. Posisi dan ukuran tombol bisa digeser lewat tombol Atur tombol di Atur, atau menu jeda saat laga. Nama tim diganti di Tim saya, tab Logo & nama.")
	_judul(v, "taktik", "Penalti dan tendangan bebas")
	_teks(v, "Penanda bidikan muncul di mulut gawang. Geser bidikan dengan stik, tahan TEMBAK untuk tenaga. Tenaga di atas 75 persen dan bidikan pojok membuat bola mudah melambung, jadi bidikan tengah lebih aman tetapi mudah ditangkap kiper.")
	_judul(v, "unduh", "Unduh dan update")
	_teks(v, "Versi terbaru selalu di haqstudio.my.id. Android: ketuk Unduh Android di bagian atas halaman, berkasnya sekitar 250 MB, siapkan ruang kosong 600 MB, tunggu selesai, buka berkas APK dari notifikasi atau folder Unduhan, izinkan memasang dari browser bila Android bertanya, lalu ketuk Pasang. PC: ketuk Unduh PC, berkas zip 159 MB, klik kanan Extract All, lalu buka FUTSAL 27.exe. Progres dari versi lama tetap ada.")
	_judul(v, "latihan", "Baru mulai dari mana")
	_teks(v, "Perjalanan mengajarkan dasar sambil naik wilayah. Latihan bagian Belajar memperagakan gocekan. Karier pemain membawamu dari Liga Gang sampai Nusantara. Misi harian di Misi dan toko memberi koin dari bermain, tidak ada yang dijual dengan uang.")

func _online(v: VBoxContainer) -> void:
	_judul(v, "bola", "Mode Offline")
	_teks(v, "Langsung main tanpa akun. Karier, liga, toko, dan laga jalan, save tersimpan di perangkat ini saja.")
	_judul(v, "dunia", "Mode Online")
	_teks(v, "Wajib masuk akun dulu. Daftar memakai username, email asli, dan PIN, lalu kode verifikasi dikirim ke emailmu. Sesudah masuk, save ikut akun dan bisa lanjut di perangkat lain.")
	_judul(v, "teman", "Seru-seruan dan Main bareng")
	_teks(v, "Seru-seruan santai tanpa poin, boleh PC lawan HP. Ruang kode dan undang teman ada di Main bareng. Chat global bilah kecil di pojok bawah kiri, diketuk panelnya melebar.")
	_judul(v, "piala", "Ranked")
	_teks(v, "Ranked punya menu sendiri dan hanya mempertemukan platform yang sama, PC lawan PC dan HP lawan HP, supaya adil. Menang menambah poin, kalah mengurangi. Putus koneksi sesudah laga mulai dihitung kalah.")

func _keamanan(v: VBoxContainer) -> void:
	_judul(v, "aturan", "Aturan chat")
	_teks(v, "Ngobrol sopan soal game boleh. Kata kasar, hinaan, SARA, konten dewasa, ancaman, perundungan, spam, tautan, nomor HP, email, alamat, ajakan pindah aplikasi, jual beli akun atau koin, curang, dan menyamar jadi admin dilarang. Pesan yang melanggar ditahan, pengirimnya bisa dibisu bertahap, dan pelanggaran berat berulang membatasi akun dari chat dan ranked.")
	_judul(v, "lapor", "Lapor dan blokir")
	_teks(v, "Tombol Lapor di bawah pesan mengirim laporan ke pengelola. Tombol Blokir menghentikan pesan, undangan teman, dan undangan ruang dari pemain itu.")
	_judul(v, "blokir", "Daftar blokir saya")
	_daftar_blokir = kolom(8)
	_kartu_kini.add_child(_daftar_blokir)
	if Online.sudah_masuk():
		_daftar_blokir.add_child(paragraf("Memuat daftar blokir...", 18, UI.SAMAR))
		_muat_blokir()
	else:
		_daftar_blokir.add_child(paragraf("Masuk Mode Online dulu untuk melihat daftar blokirmu.", 18, UI.SAMAR))
	_judul(v, "kunci", "Jaga akunmu")
	_teks(v, "Admin tidak pernah meminta kata sandi, PIN, atau kode verifikasi di chat. Yang meminta itu bukan admin, laporkan dan blokir. PIN diganti di menu Akun, keluar semua perangkat juga di sana.")

func _muat_blokir() -> void:
	var r := await Online.daftar_blokir()
	if not is_instance_valid(_daftar_blokir):
		return
	for c in _daftar_blokir.get_children():
		c.queue_free()
	if not bool(r.get("ok", false)):
		_daftar_blokir.add_child(paragraf("Daftar blokir belum bisa dimuat. Periksa internetmu, lalu buka lagi halaman ini.", 18, Color("ff8a70")))
		return
	var data: Dictionary = r.get("data", {}) if r.get("data", {}) is Dictionary else {}
	var daftar: Array = data.get("blocked", []) if data.get("blocked", []) is Array else []
	if daftar.is_empty():
		_daftar_blokir.add_child(paragraf("Tidak ada pemain yang kamu blokir.", 18, UI.SAMAR))
		return
	for u in daftar:
		var nama := String(u.get("username", "")) if u is Dictionary else String(u)
		if nama == "":
			continue
		var b := baris(12)
		var l := tulisan(nama, 19, UI.KAIN, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(l)
		var tombol := UI.button("Buka blokir", Color.WHITE, Vector2(170, 46), 17)
		tombol.pressed.connect(func() -> void: _buka_blokir(nama))
		b.add_child(tombol)
		_daftar_blokir.add_child(b)

func _buka_blokir(nama: String) -> void:
	var r := await Online.buka_blokir(nama)
	if not is_instance_valid(self):
		return
	if bool(r.get("ok", false)):
		app.toast(nama + " tidak diblokir lagi")
		_muat_blokir()
	else:
		app.toast("Blokir belum bisa dibuka, coba lagi")

func _privasi(v: VBoxContainer) -> void:
	_judul(v, "akun", "Data akun")
	_teks(v, "Email hanya dipakai untuk akun dan pemulihan PIN, tidak tampil ke pemain lain dan tidak untuk promosi. PIN disimpan sebagai hash, bukan teks asli. Save awan, poin ranked, teman, dan daftar blokir tersimpan di server supaya ikut akunmu.")
	_judul(v, "chat", "Chat")
	_teks(v, "Riwayat chat global hanya pesan terakhir di memori server. Laporan moderasi disimpan terbatas untuk ditinjau pengelola. Jangan pernah menulis nomor HP, alamat, atau nama sekolahmu di chat.")
	_judul(v, "sampah", "Hapus akun")
	_teks(v, "Hapus akun ada di menu Akun. Akun, email, sesi, dan save di server dihapus permanen. Save di perangkat ini tetap ada untuk Mode Offline.")
	_judul(v, "aturan", "Tentang")
	_teks(v, "FUTSAL 27 versi %s, buatan HAQ Studio. Dari gang ke arena nasional. Akun sosmed resmi @haqstudioid." % ProjectSettings.get_setting("application/config/version", ""))
