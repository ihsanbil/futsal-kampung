extends "res://scripts/layar/tim.gd"
## Karier pemain: membuat pemainmu sendiri dan memilih tim gang pertamanya di Liga Gang.

const L = preload("res://scripts/legenda.gd")
const Rupa = preload("res://scripts/rupa.gd")

static var _draf := {}
static var _pilihan := []          # tiga tim RT yang mau menerimamu
static var _ke := 0
static var _pemilik_draf := ""      # username pemilik draf; ganti akun membuang draf akun lama

static func _cek_pemilik() -> void:
	if _pemilik_draf != Online.username:
		_pemilik_draf = Online.username
		_draf = {}
		_pilihan = []
		_ke = 0

func isi() -> void:
	_cek_pemilik()
	if _draf.is_empty():
		_draf = L.calon(4)
		_draf["nama"] = ""
		_draf["nomor"] = 10
		_draf["bawaan"] = {"kaki": 0}
		_draf["tampil"] = {"muka": randi() % Rupa.WAJAH.size(), "kulit": randi_range(2, 6), "jambang": 0}
		_pilihan = range(8)
		_pilihan.shuffle()
		_pilihan.resize(3)
		_ke = 0
	kepala("Karier pemain", "Buat pemainmu")
	var t := L.sisipkan(L.tim(1, int(_pilihan[_ke])), _draf)
	_model(int(_draf["posisi"]), TEPI + 400, w - TEPI - 372, Data.tim_laga(t))
	var v := panel(Rect2(TEPI, 116, 400, h - 116 - 24), "", {}, 9)
	_anak(v, "Nama di punggung")
	v.add_child(_isian(String(_draf["nama"]), 12, func(x: String) -> void: _draf["nama"] = x.strip_edges(), 24))
	_anak(v, "Nomor")
	var a := baris(8)
	for s in [-1, 0, 1]:
		if s == 0:
			var n := tulisan(str(int(_draf["nomor"])), 38, UI.KUNYIT, true)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			a.add_child(n)
			continue
		var b := UI.button("-" if s < 0 else "+", Color.WHITE, Vector2(76, 54), 26)
		b.pressed.connect(func() -> void:
			_draf["nomor"] = wrapi(int(_draf["nomor"]) + s, 1, 100)
			ulang())
		a.add_child(b)
	v.add_child(a)
	_anak(v, "Posisi")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for r in [4, 1, 2, 3]:
		var b := UI.button(Skuad.PERAN[r], UI.KUNYIT if r == int(_draf["posisi"]) else Color.WHITE, Vector2(176, 54), 19)
		b.pressed.connect(func() -> void:
			_draf["posisi"] = r
			_draf["mampu"] = L.calon(r)["mampu"]
			ulang())
		g.add_child(b)
	v.add_child(g)
	v.add_child(tulisan(L.POSISI_ARTI[int(_draf["posisi"])], 16, UI.SAMAR))
	v.add_child(sela())
	var u := UI.button("Ubah wajah dan penampilan", Color.WHITE, Vector2(0, 58), 19)
	u.pressed.connect(func() -> void:
		if String(_draf["nama"]) == "":
			_draf["nama"] = "Kamu"
		app.buka_dandan(t, int(_draf["posisi"]), "legenda_baru"))
	v.add_child(u)
	var k := panel(Rect2(w - TEPI - 372, 116, 372, h - 116 - 116), "Tim pertamamu", {}, 9)
	for i in 3:
		var c := L.tim(1, int(_pilihan[i]))
		var b := _kotak_pilih(i == _ke, Vector2(0, 104), func() -> void:
			_ke = i
			ulang())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lg: Control = app._logo(Data.tim_laga(c), 70)
		lg.position = Vector2(14, 17)
		b.add_child(lg)
		var n := tulisan(String(c["nama"]).to_upper(), 22, UI.KAIN, true)
		n.position = Vector2(98, 24)
		b.add_child(n)
		var q := tulisan("Rata-rata tim %d" % L.rata(1, int(_pilihan[i])), 16, UI.SAMAR)
		q.position = Vector2(98, 54)
		b.add_child(q)
		k.add_child(b)
	k.add_child(paragraf("Mulai di Liga Gang. Main bagus supaya dipercaya pelatih, lalu dilirik klub kampung, kecamatan, kota, sampai nusantara.", 16))
	utama("Mulai karier", "", _mulai, Rect2(w - TEPI - 372, h - 98, 372, 74))
	petunjuk([["A", "Pilih"], ["R3", "Putar pemain"], ["B", "Kembali"]])

func _mulai() -> void:
	if String(_draf["nama"]) == "":
		app.toast("Isi nama pemainmu dulu")
		return
	if Data.nama_ditolak(String(_draf["nama"])):
		app.toast("Nama pemain itu tidak boleh dipakai, pilih nama lain")
		return
	L.baru(_draf, int(_pilihan[_ke]))
	_draf = {}
	Data.simpan()
	app.show_screen("legenda")
