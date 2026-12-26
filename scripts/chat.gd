extends CanvasLayer
## Chat global FUTSAL 27. Hanya akun email terverifikasi yang sudah masuk
## yang bisa membaca dan menulis; nama tampil username saja, email tidak
## pernah tampil. Semua pesan lewat saringan server: kata kasar, tautan,
## nomor HP, email, dan ajakan pindah aplikasi ditahan dan tidak tampil
## ke pemain lain. Tidak ada chat pribadi antar orang asing; yang ada
## chat global ini dan chat ruang teman (mabar.gd), saringannya sama.
## Panel dibuka tutup dari menu tanpa mengganggu laga.

signal minta_masuk

const UI = preload("res://scripts/ui.gd")
const MAKS_TAMPIL := 100
const MAKS_KARAKTER := 200

var terbuka := false
var pesan: Array = []           # {id, username, teks, sistem}
var diblokir := {}              # username -> true, cermin daftar blokir server
var status := ""
var _ws: WebSocketPeer = null
var _auth := false
var _ping_t := 0.0
var _sambung_lagi_t := -1.0
var _foto := false              # contoh untuk foto layar, tanpa jaringan
var _akar: Control
var _daftar: VBoxContainer
var _gulung: ScrollContainer
var _isian: LineEdit
var _status_label: Label
var _tombol_masuk: Button
var _tombol_kirim: Button

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bangun()
	_akar.visible = false
	Online.sesi_berakhir.connect(func() -> void:
		_putus()
		pesan.clear()
		diblokir.clear()
		if terbuka:
			_segar())

# ------------------------------------------------------------------ buka tutup
func buka() -> void:
	terbuka = true
	_akar.visible = true
	_segar()
	if _foto:
		return
	if Online.sudah_masuk() and not Online.server_belum_aktif():
		_sambung()
		_muat_blokir()

func tutup() -> void:
	terbuka = false
	_akar.visible = false
	_putus()

func _sambung() -> void:
	if _ws != null or not Online.sudah_masuk() or Online.server_belum_aktif():
		return
	var url := Online.server
	if url.begins_with("https://"):
		url = "wss://" + url.trim_prefix("https://")
	elif url.begins_with("http://"):
		url = "ws://" + url.trim_prefix("http://")
	else:
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 65536
	_ws.outbound_buffer_size = 65536
	if _ws.connect_to_url(url + "/v1/ws/chat") != OK:
		_ws = null
		status = "Sambungan chat gagal. Periksa internet lalu buka lagi."
		_segar()
		return
	_auth = false
	_ping_t = 0.0
	status = "Menyambung ke chat..."
	_segar()

func _putus() -> void:
	if _ws != null:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.close(1000, "tutup")
		_ws = null
	_auth = false
	_sambung_lagi_t = -1.0

func _muat_blokir() -> void:
	var r := await Online.daftar_blokir()
	if r["ok"]:
		diblokir.clear()
		for u in r["data"].get("blocked", []):
			diblokir[String(u)] = true
		pesan = pesan.filter(func(m: Dictionary) -> bool:
			return bool(m.get("sistem", false)) or not diblokir.has(String(m.get("username", ""))))
		if terbuka:
			_segar()

func _process(dt: float) -> void:
	if _sambung_lagi_t >= 0.0:
		_sambung_lagi_t -= dt
		if _sambung_lagi_t < 0.0 and terbuka and Online.sudah_masuk():
			_sambung()
	if _ws == null:
		return
	_ws.poll()
	var keadaan := _ws.get_ready_state()
	if keadaan == WebSocketPeer.STATE_OPEN:
		if not _auth:
			_auth = true
			# Token sesi hanya di pesan auth pertama ke server kita
			# sendiri, tidak masuk URL dan tidak ke pemain lain.
			_ws.send_text(JSON.stringify({"type": "auth", "sessionToken": Online.token_sesi()}))
		_ping_t += dt
		if _ping_t >= 20.0:
			_ping_t = 0.0
			_ws.send_text(JSON.stringify({"type": "ping"}))
	if keadaan != WebSocketPeer.STATE_CONNECTING:
		while _ws != null and _ws.get_available_packet_count() > 0:
			var paket := _ws.get_packet()
			if _ws.was_string_packet():
				_terima(paket.get_string_from_utf8())
	if keadaan == WebSocketPeer.STATE_CLOSED and _ws != null:
		_ws = null
		_auth = false
		if terbuka and Online.sudah_masuk() and not Online.server_belum_aktif():
			status = "Sambungan chat putus. Mencoba lagi..."
			_sambung_lagi_t = 5.0
			_segar()

func _terima(teks: String) -> void:
	var d = JSON.parse_string(teks)
	if typeof(d) != TYPE_DICTIONARY:
		return
	match String(d.get("type", "")):
		"riwayat":
			pesan.clear()
			for m in d.get("pesan", []):
				_tambah(m)
			status = "Tersambung. Jaga kata kata ya."
		"chat":
			_tambah(d)
		"chat_ditahan", "chat_terlalu_cepat", "chat_dibisukan":
			_tambah_sistem(teks_pemberitahuan(String(d.get("type", "")), d))
		"pong":
			pass
	if terbuka:
		_segar()

## Pemberitahuan generik dari server. Tidak menyebut kata atau pola yang
## kena saringan, supaya saringan tidak gampang diakali.
static func teks_pemberitahuan(jenis: String, d: Dictionary) -> String:
	match jenis:
		"chat_ditahan":
			return "Pesanmu ditahan dan tidak ditampilkan. Jaga kata kata, jangan kirim tautan, nomor HP, email, atau ajakan pindah aplikasi."
		"chat_terlalu_cepat":
			return "Terlalu cepat. Tunggu %d detik sebelum kirim lagi." % maxi(1, int(d.get("tungguDetik", 2)))
		"chat_dibisukan":
			return "Kamu dibisukan sementara karena spam atau pesan tertahan berulang. Coba lagi nanti."
	return ""

func _tambah(m: Dictionary) -> void:
	var username := String(m.get("username", ""))
	if username == "" or diblokir.has(username):
		return
	var id := String(m.get("id", ""))
	for lama in pesan:
		if id != "" and String(lama.get("id", "")) == id:
			return
	pesan.append({"id": id, "username": username,
		"teks": String(m.get("teks", "")).left(MAKS_KARAKTER), "sistem": false})
	while pesan.size() > MAKS_TAMPIL:
		pesan.pop_front()

func _tambah_sistem(teks: String) -> void:
	if teks == "":
		return
	pesan.append({"id": "", "username": "", "teks": teks, "sistem": true})
	while pesan.size() > MAKS_TAMPIL:
		pesan.pop_front()

func kirim(teks: String) -> bool:
	var bersih := teks.strip_edges().left(MAKS_KARAKTER)
	if bersih == "":
		return false
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not _auth:
		_tambah_sistem("Chat belum tersambung. Tunggu sebentar lalu coba lagi.")
		_segar()
		return false
	_ws.send_text(JSON.stringify({"type": "chat", "teks": bersih}))
	return true

func _lapor(m: Dictionary) -> void:
	var r := await Online.lapor_pesan(String(m.get("id", "")))
	_tambah_sistem("Laporan terkirim ke pengelola. Terima kasih." if r["ok"]
		else Online.pesan_galat(String(r["error"])))
	if terbuka:
		_segar()

func _blokir(username: String) -> void:
	diblokir[username] = true
	pesan = pesan.filter(func(m: Dictionary) -> bool:
		return bool(m.get("sistem", false)) or String(m.get("username", "")) != username)
	_tambah_sistem("%s diblokir. Pesannya tidak tampil lagi dan dia tidak bisa gabung ruang kodemu." % username)
	_segar()
	await Online.blokir_pemain(username)

# ------------------------------------------------------------------ tampilan
func _bangun() -> void:
	_akar = Control.new()
	_akar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_akar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_akar)
	var gelap := ColorRect.new()
	gelap.color = Color(0, 0, 0, 0.45)
	gelap.set_anchors_preset(Control.PRESET_FULL_RECT)
	gelap.mouse_filter = Control.MOUSE_FILTER_STOP
	gelap.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			tutup())
	_akar.add_child(gelap)
	var p := UI.panel(UI.KAIN, 16, 18)
	p.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	p.anchor_left = 1.0
	p.anchor_top = 0.0
	p.anchor_bottom = 1.0
	p.offset_left = -500
	p.offset_right = -40
	p.offset_top = 40
	p.offset_bottom = -40
	_akar.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var kepala := HBoxContainer.new()
	kepala.add_theme_constant_override("separation", 10)
	var judul := UI.judul("CHAT GLOBAL", 28, UI.KAIN)
	judul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kepala.add_child(judul)
	var tutup_b := UI.button("Tutup", Color.WHITE, Vector2(104, 48), 18)
	tutup_b.pressed.connect(tutup)
	kepala.add_child(tutup_b)
	v.add_child(kepala)
	var aturan := UI.label("Hanya username yang tampil, email tidak pernah. Pesan disaring: jangan kata kasar, tautan, nomor HP, email, atau ajakan pindah aplikasi. Tidak ada chat pribadi dengan orang asing.", 16, UI.SAMAR, false)
	aturan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(aturan)
	_status_label = UI.label("", 16, UI.KUNYIT, false)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status_label)
	_tombol_masuk = UI.button("Masuk / Daftar", UI.CABAI, Vector2(0, 54), 20)
	_tombol_masuk.pressed.connect(func() -> void:
		tutup()
		minta_masuk.emit())
	v.add_child(_tombol_masuk)
	_gulung = ScrollContainer.new()
	_gulung.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gulung.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_gulung)
	_daftar = VBoxContainer.new()
	_daftar.add_theme_constant_override("separation", 8)
	_daftar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gulung.add_child(_daftar)
	var baris_kirim := HBoxContainer.new()
	baris_kirim.add_theme_constant_override("separation", 8)
	_isian = LineEdit.new()
	_isian.max_length = MAKS_KARAKTER
	_isian.placeholder_text = "Tulis pesan yang sopan..."
	_isian.custom_minimum_size = Vector2(0, 52)
	_isian.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.isian(_isian, 19)
	_isian.text_submitted.connect(func(_t: String) -> void: _kirim_dari_isian())
	baris_kirim.add_child(_isian)
	_tombol_kirim = UI.button("Kirim", UI.KUNYIT, Vector2(104, 52), 19)
	_tombol_kirim.pressed.connect(_kirim_dari_isian)
	baris_kirim.add_child(_tombol_kirim)
	v.add_child(baris_kirim)

func _kirim_dari_isian() -> void:
	if kirim(_isian.text):
		_isian.text = ""

func _segar() -> void:
	if _daftar == null:
		return
	var masuk := Online.sudah_masuk()
	if Online.server_belum_aktif() and not _foto:
		_status_label.text = "Server online belum diaktifkan, jadi chat global belum bisa dipakai."
	elif not masuk and not _foto:
		_status_label.text = "Chat global hanya untuk akun email terverifikasi. Masuk dulu ya."
	else:
		_status_label.text = status
	_tombol_masuk.visible = not masuk and not _foto
	_isian.editable = (masuk or _foto) and not Online.server_belum_aktif() or _foto
	_tombol_kirim.disabled = not _isian.editable
	for anak in _daftar.get_children():
		anak.queue_free()
	if pesan.is_empty():
		var kosong := UI.label("Belum ada pesan. Sapa pemain lain dengan sopan.", 17, UI.SAMAR, false)
		kosong.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_daftar.add_child(kosong)
	for m in pesan:
		_daftar.add_child(_baris_pesan(m))
	_gulung.set_deferred("scroll_vertical", 100000)

func _baris_pesan(m: Dictionary) -> Control:
	var kotak := VBoxContainer.new()
	kotak.add_theme_constant_override("separation", 2)
	if bool(m.get("sistem", false)):
		var l := UI.label(String(m.get("teks", "")), 16, UI.EMAS, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kotak.add_child(l)
		return kotak
	var username := String(m.get("username", ""))
	var nama := UI.label(username, 17, UI.KUNYIT if username == Online.username else UI.DAUN, false)
	kotak.add_child(nama)
	var isi := UI.label(String(m.get("teks", "")), 18, UI.KAIN, false)
	isi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kotak.add_child(isi)
	if username != Online.username and String(m.get("id", "")) != "":
		var baris_ := HBoxContainer.new()
		baris_.add_theme_constant_override("separation", 8)
		var lapor := UI.button("Lapor", Color.WHITE, Vector2(92, 38), 15)
		var salinan: Dictionary = m.duplicate()
		lapor.pressed.connect(func() -> void: _lapor(salinan))
		baris_.add_child(lapor)
		var blokir := UI.button("Blokir", Color.WHITE, Vector2(92, 38), 15)
		blokir.pressed.connect(func() -> void: _blokir(username))
		baris_.add_child(blokir)
		kotak.add_child(baris_)
	return kotak

## Contoh isi untuk foto layar menu (tests/menu.gd), tanpa jaringan.
func contoh_untuk_foto() -> void:
	_foto = true
	Online.username = "pemain_a"
	pesan = [
		{"id": "foto1", "username": "garuda_muda", "teks": "Halo semua, ada yang mau main ruang kode?", "sistem": false},
		{"id": "foto2", "username": "pemain_a", "teks": "Ayo, aku buat ruangnya. Kode aku kirim ke teman sekelas saja.", "sistem": false},
		{"id": "foto3", "username": "bintang_kecil", "teks": "Gol terakhir tadi keren banget", "sistem": false},
		{"id": "", "username": "", "teks": teks_pemberitahuan("chat_ditahan", {}), "sistem": true},
	]
	status = "Tersambung. Jaga kata kata ya."
	buka()
