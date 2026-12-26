extends "res://scripts/layar/tim.gd"
## Karier pemain: laga berikutnya, kemampuan, klasemen, dan riwayat. Isinya dari legenda.gd.

const L = preload("res://scripts/legenda.gd")
const Klub = preload("res://scripts/klub.gd")
const Piala3D = preload("res://scripts/piala3d.gd")
const HALAMAN := ["Laga", "Jadwal", "Kemampuan", "Klasemen", "Riwayat"]

static var _halaman := 0

func isi() -> void:
	var D := Data.legenda
	var fase := String(D["fase"])
	var t := _tim()
	kepala("Karier pemain", "Timnas Indonesia" if fase == "timnas" else "%s, musim %d" % [L.nama_liga(int(D["tingkat"])), int(D["musim"])])
	tab(HALAMAN, _halaman, func(i: int) -> void:
		_halaman = i
		ulang())
	match _halaman:
		0:
			if fase == "akhir":
				_akhir_musim()
			elif fase == "pensiun":
				_pensiun()
			else:
				_laga()
		1: _jadwal()
		2: _kemampuan()
		3: _klasemen()
		4: _riwayat()
	petunjuk([["A", "Pilih"], ["L1", "Tab"], ["R3", "Putar pemain"], ["B", "Kembali"]])

func _tim() -> Dictionary:
	return L.timnas() if L.di_timnas() else L.timku()

## Kamu dengan seragam timmu, di antara dua panel.
func _aku(kiri: float, kanan: float) -> void:
	_model(int(L.aku()["posisi"]), kiri, kanan, Data.tim_laga(_tim()))

# ------------------------------------------------------------------ laga
func _laga() -> void:
	_aku(TEPI + 372, w - TEPI - 352)
	_berikut(Rect2(TEPI, 150, 372, 350))
	_tugas(Rect2(TEPI, 512, 372, h - 512 - 24))
	var r := Rect2(w - TEPI - 352, 150, 352, 252)
	_kamu(r)
	_kabar_panel(Rect2(r.position.x, 414, 352, h - 414 - 24))

func _berikut(r: Rect2) -> void:
	var l := L.berikut()
	var lawan := L.lawan_berikut()
	var v := panel(r, L.nama_fase(l), {}, 7)
	var b := baris(6)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	for x in [_tim(), null, lawan]:
		if x == null:
			var vs := tulisan("VS", 34, UI.KUNYIT, true)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.add_child(vs)
			continue
		var c := kolom(2)
		c.custom_minimum_size.x = 142
		var lg: Control = app._logo(Data.tim_laga(x), 78)
		lg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(lg)
		var n := tulisan(String(x["nama"]).to_upper(), 18, UI.KAIN, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pas(n, 142)
		c.add_child(n)
		b.add_child(c)
	v.add_child(b)
	var k := tulisan(String(app.LAPANGAN_NAMA[L.lapangan()]), 17, UI.SAMAR)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(k)
	v.add_child(sela())
	if L.diskors():
		var s := tulisan("Kena kartu merah: laga ini kamu menonton", 17, UI.CABAI)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
		v.add_child(tombol_utama("Lihat hasilnya", "", func() -> void:
			var h_ := L.lewati()
			Data.simpan()
			ulang()
			app.toast("Laga berakhir %d - %d" % [h_["skor"][0], h_["skor"][1]]), 66.0))
		return
	var awal := L.sejak_awal()
	var s := tulisan("Kamu main sejak awal" if awal else "Kamu masuk di babak kedua", 18, UI.DAUN if awal else UI.EMAS)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	v.add_child(tombol_utama("Main", "", app.main_legenda, 66.0))

func _tugas(r: Rect2) -> void:
	var v := panel(r, "Tugas dari pelatih", {}, 6)
	v.add_child(tulisan(L.teks_tugas(Data.legenda["tugas"]), 23, UI.KAIN, true))
	v.add_child(paragraf("Kalau berhasil: 1 poin latihan dan pelatih makin percaya.", 16))
	v.add_child(sela())
	if L.status() >= 3:
		v.add_child(tulisan("Kamu juga penendang penalti", 16, UI.EMAS))

func _kamu(r: Rect2) -> void:
	var p := L.aku()
	var ini: Dictionary = Data.legenda["ini"]
	var v := panel(r, "", {}, 6)
	var a := baris(8)
	var n := tulisan("%d  %s" % [int(p["nomor"]), String(p["nama"]).to_upper()], 25, UI.KAIN, true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	a.add_child(n)
	a.add_child(tulisan(str(L.nilai_aku()), 32, UI.KUNYIT, true))
	v.add_child(a)
	v.add_child(tulisan("%s, %d tahun" % [Skuad.PERAN[int(p["posisi"])], int(p["umur"])], 17, UI.SAMAR))
	v.add_child(garis())
	var b := baris(8)
	b.add_child(tulisan("Kepercayaan pelatih", 17, UI.SAMAR))
	b.add_child(sela())
	b.add_child(tulisan(L.STATUS[L.status()], 19, UI.KAIN, true))
	v.add_child(b)
	v.add_child(batang(float(Data.legenda["percaya"]) / 100.0, UI.DAUN, 9))
	v.add_child(sela())
	var c := baris(0)
	for it in [[str(int(ini["laga"])), "Laga"], [str(int(ini["gol"])), "Gol"], [str(int(ini["umpan"])), "Umpan"], ["%.1f" % L.rata_nilai(ini) if int(ini["laga"]) > 0 else "-", "Nilai"]]:
		var k := kolom(-3)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for x in [[it[0], 28, UI.KAIN, true], [it[1], 15, UI.SAMAR, false]]:
			var q := tulisan(x[0], x[1], x[2], x[3])
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			k.add_child(q)
		c.add_child(k)
	v.add_child(c)

func _kabar_panel(r: Rect2) -> void:
	var v := panel(r, "Kabar", {}, 7)
	var d: Array = Data.legenda["kabar"]
	if d.is_empty():
		v.add_child(paragraf("%s, 16 tahun, bergabung dengan %s." % [L.aku()["nama"], L.timku()["nama"]], 17, UI.KAIN))
	for i in mini(4, d.size()):
		if i > 0:
			v.add_child(garis())
		v.add_child(paragraf(String(d[i]["teks"]), 17, UI.KAIN if i == 0 else UI.SAMAR))

# ------------------------------------------------------------------ akhir musim
func _akhir_musim() -> void:
	var D := Data.legenda
	var hs: Dictionary = D["hasil_musim"]
	var ini: Dictionary = D["ini"]
	var v := panel(Rect2(TEPI, 150, 400, h - 150 - 24), "Musim %d selesai" % int(D["musim"]), {"tepi": UI.EMAS, "tebal": 2.0} if not (hs["piala"] as Array).is_empty() else {}, 9)
	v.add_child(tulisan("%s: peringkat %d" % [L.tim(int(D["tingkat"]), L.klubku())["nama"], int(hs["peringkat"])], 18, UI.SAMAR))
	if L.juara_musim() >= 0:
		v.add_child(tulisan("Juara %s: %s" % [L.nama_liga(int(D["tingkat"])), L.tim(int(D["tingkat"]), L.juara_musim())["nama"]], 18, UI.EMAS))
	if int(hs.get("bonus", 0)) > 0:
		var bb := baris(8)
		bb.add_child(tulisan("Bonus akhir musim", 18, UI.SAMAR))
		bb.add_child(UI.coin_row(int(hs["bonus"]), 20, UI.EMAS))
		v.add_child(bb)
	var c := GridContainer.new()
	c.columns = 2
	c.add_theme_constant_override("h_separation", 60)
	c.add_theme_constant_override("v_separation", 8)
	for it in [[str(int(ini["laga"])), "Laga"], ["%.1f" % float(hs["rata"]), "Nilai rata-rata"], [str(int(ini["gol"])), "Gol"], [str(int(ini["umpan"])), "Umpan gol"]]:
		var k := kolom(-4)
		k.add_child(tulisan(it[0], 36, UI.KAIN, true))
		k.add_child(tulisan(it[1], 16, UI.SAMAR))
		c.add_child(k)
	v.add_child(c)
	v.add_child(garis())
	if (hs["piala"] as Array).is_empty():
		v.add_child(paragraf("Belum ada penghargaan musim ini.", 17))
	for x in hs["piala"]:
		var b := baris(8)
		b.add_child(UI.icon("bintang", 28, UI.EMAS))
		b.add_child(paragraf(String(x), 19, UI.EMAS))
		v.add_child(b)
	v.add_child(sela())
	if int(L.aku()["umur"]) >= 30:
		var b := UI.button("Pensiun", Color.WHITE, Vector2(0, 50), 18)
		b.pressed.connect(func() -> void:
			tanya("Pensiun sekarang?", "Kariermu ditutup di umur %d tahun." % int(L.aku()["umur"]), "Pensiun", func() -> void:
				L.pensiun()
				Data.simpan()
				ulang()))
		v.add_child(b)
	_tawaran(Rect2(TEPI + 414, 150, w - TEPI * 2.0 - 414, h - 150 - 24))

func _tawaran(r: Rect2) -> void:
	var D := Data.legenda
	if not L.boleh_lanjut():
		var u := panel(r, "Laga perpisahan", {}, 10)
		u.add_child(paragraf("Di umur %d tahun, ini musim terakhirmu." % int(L.aku()["umur"]), 20))
		u.add_child(sela())
		u.add_child(tombol_utama("Tutup karier", "", func() -> void:
			L.pensiun()
			Data.simpan()
			ulang(), 72.0))
		return
	var v := panel(r, "Pilih klub untuk musim depan", {}, 10)
	if L.boleh_bertahan():
		_baris_klub(v, int(D["tingkat"]), L.klubku(), -1)
	else:
		v.add_child(paragraf("%s tidak memperpanjang kontrakmu." % L.tim(int(D["tingkat"]), L.klubku())["nama"], 18, UI.CABAI))
	for i in (D["tawaran"] as Array).size():
		_baris_klub(v, int(D["tawaran"][i]["tingkat"]), int(D["tawaran"][i]["klub"]), i)
	if (D["tawaran"] as Array).is_empty():
		v.add_child(paragraf("Belum ada klub lain yang menawar. Main lebih bagus musim depan.", 18))

func _baris_klub(v: Control, tingkat: int, klub: int, i: int) -> void:
	var t := L.tim(tingkat, klub)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kaca.buat({"sudut": [12.0, 12.0, 12.0, 12.0], "tepi": UI.KUNYIT if tingkat > int(Data.legenda["tingkat"]) else UI.GARIS, "tebal": 1.6}).isian(14, 10))
	var b := baris(14)
	b.add_child(app._logo(Data.tim_laga(t), 66))
	var k := kolom(0)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_child(tulisan(String(t["nama"]).to_upper(), 23, UI.KAIN, true))
	k.add_child(tulisan(L.nama_liga(tingkat), 17, UI.SAMAR))
	var per := float(Data.legenda["percaya"]) * 0.8 + 8.0 if i < 0 else L.percaya_awal(tingkat, klub)
	var st := 0
	for q in L.STATUS.size():
		st = q if per >= L.BATAS_STATUS[q] else st
	k.add_child(tulisan("Rata-rata tim %d, kamu %s" % [L.rata(tingkat, klub), String(L.STATUS[st]).to_lower()], 17, UI.DAUN if st >= 2 else UI.EMAS))
	b.add_child(k)
	var tb := UI.button("Bertahan" if i < 0 else "Pindah", UI.KUNYIT if i >= 0 else Color.WHITE, Vector2(140, 58), 20)
	tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tb.pressed.connect(func() -> void:
		L.pilih(i)
		Data.simpan()
		Suara.main("naik", 0.7)
		ulang())
	b.add_child(tb)
	p.add_child(b)
	v.add_child(p)

func _pensiun() -> void:
	var D := Data.legenda
	var k: Dictionary = D["karier"]
	_aku(TEPI + 420, w - TEPI - 20)
	var v := panel(Rect2(TEPI, 150, 420, h - 150 - 24), "Karier selesai", {"tepi": UI.EMAS, "tebal": 2.0}, 9)
	v.add_child(tulisan("%d musim, sampai umur %d tahun" % [(D["riwayat"] as Array).size(), int(L.aku()["umur"])], 18, UI.SAMAR))
	for it in [[int(k["laga"]), "laga"], [int(k["gol"]), "gol"], [int(k["umpan"]), "umpan gol"], [(D["piala"] as Array).size(), "penghargaan"], [int(D["timnas"]["main"]), "laga bersama timnas"]]:
		var b := baris(10)
		var n := tulisan(str(it[0]), 32, UI.KAIN, true)
		n.custom_minimum_size.x = 84
		b.add_child(n)
		b.add_child(tulisan(it[1], 19, UI.SAMAR))
		v.add_child(b)
	v.add_child(sela())
	v.add_child(tombol_utama("Mulai karier baru", "", _ganti_karier, 70.0))

func _ganti_karier() -> void:
	Data.legenda = {}
	Data.simpan()
	_halaman = 0
	app.show_screen("legenda_baru")

# ------------------------------------------------------------------ jadwal
## Jadwal semusim: tujuh pekan liga, lalu semifinal dan final. Skor yang
## sudah dimainkan, VS yang belum, laga timmu disorot dan laga berikutnya ditandai.
func _jadwal() -> void:
	var D := Data.legenda
	var lb := (w - TEPI * 2.0) * 0.62
	var v := panel(Rect2(TEPI, 150, lb, h - 150 - 24), "%s, jadwal musim %d" % [L.nama_liga(int(D["tingkat"])), int(D["musim"])], {}, 6)
	var gl := ScrollContainer.new()
	gl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(gl)
	var isi_ := kolom(4)
	isi_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gl.add_child(isi_)
	var berikut := L.berikut()
	var ronde_lalu := 0
	for l in D["laga"]:
		if int(l["ronde"]) != ronde_lalu:
			ronde_lalu = int(l["ronde"])
			var judul := "Pekan %d" % ronde_lalu if String(l["fase"]) == "liga" else ("Semifinal" if String(l["fase"]) == "semi" else "Final")
			var jt := tulisan(judul.to_upper(), 16, UI.DAUN, true)
			isi_.add_child(jt)
		isi_.add_child(_baris_jadwal(l, l == berikut))
	var kx := TEPI + lb + 14
	var p := panel(Rect2(kx, 150, w - TEPI - kx, h - 150 - 24), "Timmu musim ini", {}, 8)
	var aku_tim := {}
	for o in L.klasemen():
		if int(o["i"]) == L.klubku():
			aku_tim = o
	p.add_child(tulisan(String(L.tim(int(D["tingkat"]), L.klubku())["nama"]), 24, UI.KUNYIT, true))
	for it in [["Peringkat", str(L.peringkat())], ["Poin", str(int(aku_tim.get("poin", 0)))],
			["Menang seri kalah", "%d-%d-%d" % [int(aku_tim.get("menang", 0)), int(aku_tim.get("seri", 0)), int(aku_tim.get("kalah", 0))]],
			["Gol", "%d-%d" % [int(aku_tim.get("gm", 0)), int(aku_tim.get("gk", 0))]],
			["Selisih gol", "%+d" % (int(aku_tim.get("gm", 0)) - int(aku_tim.get("gk", 0)))]]:
		var b := baris(8)
		b.add_child(tulisan(it[0], 18, UI.SAMAR))
		b.add_child(sela())
		b.add_child(tulisan(it[1], 22, UI.KAIN, true))
		p.add_child(b)
	var juara := L.juara_musim()
	if juara >= 0:
		p.add_child(garis())
		var jb := baris(8)
		jb.add_child(UI.icon("bintang", 28, UI.EMAS))
		jb.add_child(paragraf("Juara %s: %s" % [L.nama_liga(int(D["tingkat"])), L.tim(int(D["tingkat"]), juara)["nama"]], 19, UI.EMAS))
		p.add_child(jb)
	p.add_child(sela())
	if berikut.is_empty():
		p.add_child(paragraf("Musim selesai. Pilih klubmu untuk musim depan di tab Laga.", 17))
	elif L.diskors():
		p.add_child(paragraf("Kamu kena kartu merah, laga berikutnya kamu menonton.", 17, UI.CABAI))
	else:
		p.add_child(paragraf("Laga berikutnya: %s lawan %s." % [L.nama_fase(berikut).to_lower(), L.lawan_berikut()["nama"]], 17))
		p.add_child(tombol_utama("Main laga berikutnya", "", app.main_legenda, 66.0))

func _baris_jadwal(l: Dictionary, berikutnya: bool) -> Control:
	var tingkat := int(Data.legenda["tingkat"])
	var b := baris(8)
	b.custom_minimum_size.y = 40
	for s in ["a", "b"]:
		var t := L.tim(tingkat, int(l[s]))
		var nama := tulisan(String(t["nama"]), 18, UI.KUNYIT if int(l[s]) == L.klubku() else UI.KAIN, int(l[s]) == L.klubku())
		nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nama.clip_text = true
		if s == "a":
			nama.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.add_child(nama)
			b.add_child(app._logo(Data.tim_laga(t), 30))
			var sk := tulisan("VS" if l["skor"] == null else "%d - %d" % [l["skor"][0], l["skor"][1]] + ("  (%d-%d)" % [l["pen"][0], l["pen"][1]] if l["pen"] != null and String(l["fase"]) != "liga" else ""), 19, UI.DAUN if berikutnya else UI.KAIN, true)
			sk.custom_minimum_size.x = 92
			sk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_child(sk)
		else:
			b.add_child(app._logo(Data.tim_laga(t), 30))
			b.add_child(nama)
			if berikutnya:
				b.add_child(tulisan("BERIKUTNYA", 13, UI.DAUN, true))
	return b

# ------------------------------------------------------------------ kemampuan
func _kemampuan() -> void:
	var p := L.aku()
	_aku(TEPI + 452, w - TEPI - 320)
	var v := panel(Rect2(TEPI, 150, 452, h - 150 - 24), "", {}, 10)
	var a := baris(8)
	a.add_child(tulisan("POIN LATIHAN", 21, UI.KAIN, true))
	a.add_child(sela())
	a.add_child(tulisan(str(int(Data.legenda["poin"])), 34, UI.KUNYIT, true))
	v.add_child(a)
	v.add_child(paragraf("Didapat dari nilai laga dan tugas pelatih.", 16))
	v.add_child(garis())
	for k: String in Skuad.MAMPU:
		var n := int(p["mampu"][k])
		var h_ := L.harga(k)
		var b := baris(12)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var c := kolom(3)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		var d := baris(6)
		d.add_child(tulisan(Skuad.MAMPU[k], 19))
		d.add_child(sela())
		d.add_child(tulisan(str(n), 25, UI.KAIN, true))
		c.add_child(d)
		c.add_child(batang((n - 30.0) / 67.0, UI.KUNYIT, 8))
		b.add_child(c)
		var cukup: bool = int(Data.legenda["poin"]) >= h_ and n < 97 and Data.legenda["fase"] != "pensiun"
		var t := UI.button("+1  (%d)" % h_ if n < 97 else "Penuh", UI.KUNYIT if cukup else Color.WHITE, Vector2(104, 52), 18)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.disabled = not cukup
		t.modulate.a = 1.0 if cukup else 0.5
		t.pressed.connect(func() -> void:
			if L.asah(k):
				Data.simpan()
				Suara.main("naik", 0.4)
				ulang())
		b.add_child(t)
		v.add_child(b)
	var kn := panel(Rect2(w - TEPI - 320, 150, 320, 372), "", {}, 4)
	var e := baris(8)
	e.add_child(tulisan(Skuad.PERAN[int(p["posisi"])], 19, UI.SAMAR))
	e.add_child(sela())
	e.add_child(tulisan(str(L.nilai_aku()), 36, UI.KUNYIT, true))
	kn.add_child(e)
	var s := Enam.new()
	s.orang = p
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kn.add_child(s)
	var ub := UI.button("Ubah penampilan", Color.WHITE, Vector2(320, 60), 20)
	ub.pressed.connect(func() -> void: app.buka_dandan(_tim(), int(p["posisi"]), "legenda"))
	taruh(ub, Vector2(w - TEPI - 320, 536), Vector2(320, 60))

# ------------------------------------------------------------------ klasemen
func _baris_tabel(isi_: Array, col: Color, i := -1, lolos := false) -> Control:
	var b := baris(0)
	var kiri := baris(10)
	kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if i >= 0:
		var tanda := ColorRect.new()
		tanda.color = UI.DAUN if lolos else Color(0, 0, 0, 0)
		tanda.custom_minimum_size = Vector2(4, 34)
		kiri.add_child(tanda)
		var t := L.tim(int(Data.legenda["tingkat"]), i)
		kiri.add_child(app._logo(Data.tim_laga(t), 32))
		kiri.add_child(tulisan(String(t["nama"]), 19, UI.KUNYIT if i == L.klubku() else UI.KAIN))
	else:
		kiri.add_child(tulisan(String(isi_[0]).to_upper(), 20, UI.KAIN, true))
	b.add_child(kiri)
	for n in range(1, isi_.size()):
		var l := tulisan(str(isi_[n]), 20 if n == isi_.size() - 1 and i >= 0 else 17, UI.KUNYIT if i == L.klubku() else col)
		l.custom_minimum_size.x = 76 if n == 5 else (52 if n == 6 else (60 if n >= 7 else 44))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
	return b

func _klasemen() -> void:
	var lb := (w - TEPI * 2.0) * 0.62
	var v := panel(Rect2(TEPI, 150, lb, h - 150 - 24), "", {}, 6)
	v.add_child(_baris_tabel([L.nama_liga(int(Data.legenda["tingkat"])), "Main", "M", "S", "K", "Gol", "SG", "Poin"], UI.SAMAR))
	v.add_child(garis())
	var n := 0
	for o in L.klasemen():
		var b := _baris_tabel(["", o["main"], o["menang"], o["seri"], o["kalah"], "%d-%d" % [o["gm"], o["gk"]], "%+d" % (int(o["gm"]) - int(o["gk"])), o["poin"]], UI.KAIN, int(o["i"]), n < 4)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(b)
		n += 1
	v.add_child(tulisan("Empat teratas lolos ke semifinal", 16, UI.DAUN))
	var kx := TEPI + lb + 14
	var gugur: Array = (Data.legenda["laga"] as Array).filter(func(l: Dictionary) -> bool: return l["fase"] != "liga")
	var tg := 58.0 + 40.0 * gugur.size() if not gugur.is_empty() else 0.0
	if not gugur.is_empty():
		var g := panel(Rect2(kx, 150, w - TEPI - kx, tg), "Semifinal dan final" if gugur.size() > 2 else "Semifinal", {}, 6)
		for l in gugur:
			var b := baris(8)
			for s in ["a", "b"]:
				var t := L.tim(int(Data.legenda["tingkat"]), int(l[s]))
				var q := tulisan(String(t["kode"]), 21, UI.KUNYIT if int(l[s]) == L.klubku() else UI.KAIN, true)
				q.custom_minimum_size.x = 60
				q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if s == "a" else HORIZONTAL_ALIGNMENT_LEFT
				b.add_child(q)
				if s == "a":
					var sk := tulisan("VS" if l["skor"] == null else "%d - %d" % [l["skor"][0], l["skor"][1]] + ("  (%d-%d)" % [l["pen"][0], l["pen"][1]] if l["pen"] != null and String(l["fase"]) != "liga" else ""), 19, UI.SAMAR)
					sk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					sk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					b.add_child(sk)
			g.add_child(b)
		tg += 12.0
	var p := panel(Rect2(kx, 150 + tg, w - TEPI - kx, h - 150 - 24 - tg), "Pencetak gol", {}, 7)
	var d := Klub.teratas(Data.legenda, "gol", 7 if gugur.is_empty() else 4)
	if d.is_empty():
		p.add_child(paragraf("Belum ada gol. Pekan pertama belum dimainkan.", 17))
	for o in d:
		var aku_: bool = int(o["tim"]) == L.klubku() and int(o["nomor"]) == int(L.aku()["nomor"])
		var b := baris(10)
		b.add_child(app._logo(Data.tim_laga(L.tim(int(Data.legenda["tingkat"]), int(o["tim"]))), 30))
		var q := tulisan(String(o["nama"]), 19, UI.KUNYIT if aku_ else UI.KAIN)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(q)
		b.add_child(tulisan(str(int(o["gol"])), 25, UI.KAIN, true))
		p.add_child(b)

# ------------------------------------------------------------------ riwayat
func _riwayat() -> void:
	var D := Data.legenda
	var lb := (w - TEPI * 2.0) * 0.62
	var v := panel(Rect2(TEPI, 150, lb, h - 150 - 24), "Musim demi musim", {}, 8)
	var r: Array = D["riwayat"]
	if r.is_empty():
		v.add_child(paragraf("Musim pertamamu masih berjalan.", 18))
	var gl := ScrollContainer.new()
	gl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(gl)
	var isi_ := kolom(8)
	isi_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gl.add_child(isi_)
	for x in r:
		var t := L.tim(int(x["tingkat"]), int(x["klub"]))
		var b := baris(12)
		b.add_child(app._logo(Data.tim_laga(t), 46))
		var k := kolom(-2)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.add_child(tulisan(String(t["nama"]), 19))
		k.add_child(tulisan("Umur %d, peringkat %d" % [int(x["umur"]), int(x["peringkat"])], 15, UI.SAMAR))
		if not (x["piala"] as Array).is_empty():
			var pj := tulisan(", ".join(x["piala"]), 15, UI.EMAS)
			pj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			k.add_child(pj)
		b.add_child(k)
		for it in [[int(x["laga"]), "laga"], [int(x["gol"]), "gol"], [int(x["umpan"]), "umpan"], ["%.1f" % float(x["rata"]), "nilai"]]:
			var c := kolom(-4)
			c.custom_minimum_size.x = 62
			for y in [[str(it[0]), 22, UI.KAIN, true], [it[1], 14, UI.SAMAR, false]]:
				var q := tulisan(y[0], y[1], y[2], y[3])
				q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				c.add_child(q)
			b.add_child(c)
		isi_.add_child(b)
		isi_.add_child(garis())
	var kx := TEPI + lb + 14
	var p := panel(Rect2(kx, 150, w - TEPI - kx, h - 150 - 24), "Sepanjang karier", {}, 7)
	var kr: Dictionary = D["karier"]
	for it in [[int(kr["laga"]), "Laga"], [int(kr["gol"]), "Gol"], [int(kr["umpan"]), "Umpan gol"], [int(kr["terbaik"]), "Pemain terbaik laga"], [int(D["timnas"]["main"]), "Laga bersama timnas"], [(D["piala"] as Array).size(), "Penghargaan"]]:
		var b := baris(8)
		b.add_child(tulisan(it[1], 18, UI.SAMAR))
		b.add_child(sela())
		b.add_child(tulisan(str(it[0]), 25, UI.KAIN, true))
		p.add_child(b)
	p.add_child(sela())
	if D["fase"] != "pensiun":
		var u := UI.button("Mulai dari awal", Color.WHITE, Vector2(0, 50), 18)
		u.pressed.connect(func() -> void: tanya("Hapus karier ini?", "%s dan semua catatannya akan hilang." % L.aku()["nama"], "Hapus", _ganti_karier))
		p.add_child(u)
