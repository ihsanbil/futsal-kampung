extends Control
## Buka pack dalam 3D: bungkus foil disobek dengan jari, kartunya naik dari dalam lalu dibalik satu per satu.
## Semua gerakan dari pegas di pentas_kartu.gd. Naskah di sini hanya memindahkan tujuannya, jadi dilewati pun tetap mulus.

signal lagi
signal tutup
signal atur_tim

const UI = preload("res://scripts/ui.gd")
const Dasar = preload("res://scripts/layar/dasar.gd")
const Kartu = preload("res://scripts/kartu_pemain.gd")
const Pentas = preload("res://scripts/pentas_kartu.gd")
const Foto = preload("res://scripts/foto_kartu.gd")
const BUNGKUS := preload("res://assets/kartu/bungkus.webp")
const URUT := {"biasa": 0, "langka": 1, "epik": 2, "legenda": 3}
const SINAR := preload("res://shaders/sinar_kartu.gdshader")
const JEDA := [0.05, 0.15, 0.60, 0.90]      # menahan napas sebelum kartunya dibalik
const SENDIRI := 2.8                        # tidak disentuh selama ini: bungkusnya robek sendiri

var w := 1280.0
var h := 720.0
var daftar := []
var harga := 100
var bisa_lagi := true
var terbuka := false              # semua kartu sudah kelihatan
var asal := Rect2()               # letak bungkus di toko: dari sana ia terbang ke tengah
var kartu: Array = []             # kartu 3D, urut dari yang terbaik

var _tahap := "tunggu"            # tunggu, siap, jalan, akhir
var _pentas: Pentas
var _bungkus: Pentas.Bungkus
var _cahaya: TextureRect
var _sinar: ColorRect
var _kilat: ColorRect
var _kata: Label
var _label: Control
var _kaki: Control
var _tombol_tim: Button
var _slot: Array[Rect2] = []
var _naskah := []                 # [saat, yang dikerjakan], urut waktu
var _t := 0.0
var _diam := 0.0
var _pegang := false
var _awal := Vector2.ZERO
var _geser := 0.0
var _robek0 := 0.0
var _didekatkan: Pentas.Kartu3D = null
var _pergi := false
var _ikut := false                # kartunya masih di dalam bungkus: ikut goyangnya

func _ready() -> void:
	size = Vector2(w, h)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var gelap := ColorRect.new()
	gelap.color = Color(0.008, 0.022, 0.045, 0.99)
	gelap.size = size
	gelap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gelap)
	_sinar = ColorRect.new()
	_sinar.size = size
	_sinar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ms := ShaderMaterial.new()
	ms.shader = SINAR
	ms.set_shader_parameter("rasio", w / h)
	ms.set_shader_parameter("pusat", _pusat() / size)
	ms.set_shader_parameter("laju", 0.0 if Settings.kurangi_gerak else 1.0)
	_sinar.material = ms
	_sinar.modulate.a = 0.0
	_sinar.visible = Settings.grafis > 0
	add_child(_sinar)
	_cahaya = TextureRect.new()
	_cahaya.texture = bulatan()
	_cahaya.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cahaya.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cahaya.size = Vector2.ONE * h * 1.5
	_cahaya.position = _pusat() - _cahaya.size * 0.5
	_cahaya.pivot_offset = _cahaya.size * 0.5
	_cahaya.modulate = Color(0.25, 0.7, 0.95, 0.35)
	add_child(_cahaya)
	_pentas = Pentas.new()
	add_child(_pentas)
	_pentas.siapkan(size)
	_bungkus = _pentas.buat_bungkus(h * 0.66)
	_bungkus.tuju = _pentas.titik(_pusat())
	_bungkus.lompat()
	_bungkus.ayun = 1.0
	_bungkus.kenyal = 1.15
	_bungkus.redam = 0.74
	_bungkus.kenyal_putar = 0.95
	_bungkus.redam_putar = 0.5
	if asal.has_area():
		_bungkus.letak = _pentas.titik(asal.get_center())
		_bungkus._besar = asal.size.y / (h * 0.66)
		_bungkus.sudut = Vector3(0, 0, deg_to_rad(5.0))
		_bungkus.laju = Vector3(0, 3.0, 9.0)
	else:
		_bungkus.letak = _pentas.titik(Vector2(w * 0.5, h * 1.5))
		_bungkus.sudut = Vector3(0.5, -0.9, 0.12)
	_label = Control.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_kata = Dasar.tulisan("", 24, UI.KAIN, true)
	_kata.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kata.position = Vector2(0, h - 150.0)
	_kata.size = Vector2(w, 34)
	_kata.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kata)
	_kilat = ColorRect.new()
	_kilat.color = Color(1, 1, 1, 0)
	_kilat.size = size
	_kilat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kilat)
	if not Settings.kurangi_gerak:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.16)
	if not daftar.is_empty():
		hasil(daftar)

func _pusat() -> Vector2:
	return Vector2(w * 0.5, 28.0 + (h - 186.0) * 0.5)

static func bulatan() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

func kabar(ke: int, dari: int) -> void:
	_kata.text = "" if dari < 2 else "Mengundi kartu %d dari %d" % [ke, dari]

## Kartu dari server sudah datang. Kartunya dibuat satu per bingkai selagi bungkusnya masih utuh.
func hasil(p_daftar: Array) -> void:
	daftar = p_daftar
	daftar.sort_custom(func(a, b) -> bool: return int(a["item"].get("rating", 0)) > int(b["item"].get("rating", 0)))
	for x in daftar:
		Foto.siap(x["item"])
	_tata()
	_buat_kaki()
	if Settings.kurangi_gerak:
		while kartu.size() < daftar.size():
			_buat_kartu()
		_bungkus.visible = false
		_cahaya.modulate = Color(_warna(_terbaik()), 0.4)
		_tahap = "jalan"
		for i in kartu.size():
			_ke_slot(i)
			kartu[i].visible = true
			kartu[i].buka()
			kartu[i].lompat()
		_selesai()

func _terbaik() -> int:
	var t := 0
	for x in daftar:
		t = maxi(t, _nilai(x["item"]))
	return t

static func _nilai(item: Dictionary) -> int:
	return int(URUT.get(String(item.get("tingkat", "biasa")), 0))

static func _warna(nilai: int) -> Color:
	return Kartu.RUPA[URUT.keys()[nilai]][4]

## Letak akhir kartu: satu besar di tengah, atau dua baris berisi lima.
func _tata() -> void:
	var n := daftar.size()
	var kolom := mini(n, 5)
	var baris := ceili(n / float(kolom))
	var tersisa := h - 186.0
	var t := minf(tersisa, 512.0) if n == 1 else (tersisa - 22.0 * (baris - 1)) / baris
	if n > 1 and baris == 1:
		t = minf(t, 330.0)
	var jarak := 18.0
	t = minf(t, (w - 72.0 - jarak * (kolom - 1)) / kolom * Kartu.RASIO)      # layar 4:3: lebarnya yang membatasi
	var uk := Vector2(t / Kartu.RASIO, t)
	var atas := _pusat().y - (t * baris + 22.0 * (baris - 1)) * 0.5
	_slot.clear()
	for i in n:
		var di_baris := mini(kolom, n - int(i / kolom) * kolom)
		_slot.append(Rect2(Vector2(w * 0.5 - (di_baris * (uk.x + jarak) - jarak) * 0.5 + (i % kolom) * (uk.x + jarak), atas + int(i / kolom) * (t + 22.0)), uk))

func _buat_kartu() -> void:
	var i := kartu.size()
	var k := _pentas.buat_kartu(daftar[i]["item"], _slot[i].size.y, daftar.size() > 1, true, 1.0 if daftar.size() == 1 else 1.6)
	k.tutup()
	k.fase = i * 1.9
	k.visible = false
	k.besar = _bungkus.ukuran.x * 0.76 / (k.tinggi / Kartu.RASIO)
	k.tuju = _pentas.titik(_pusat(), -0.012 * i)
	k.lompat()
	k.terlihat.connect(_tampak.bind(k))
	kartu.append(k)

func _ke_slot(i: int) -> void:
	var k: Pentas.Kartu3D = kartu[i]
	k.tuju = _pentas.titik(_slot[i].get_center())
	k.besar = 1.0

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)      # bingkai yang telat tidak membuat gerakannya meloncat
	if _pergi:
		return
	match _tahap:
		"tunggu":
			if not daftar.is_empty():
				_diam += dt
				if Foto.siap(daftar[kartu.size()]["item"]) != null or _diam > 1.2:
					_buat_kartu()
				if kartu.size() == daftar.size():
					_tahap = "siap"
					_diam = 0.0
					_kata.text = "Geser untuk merobek"
					_kata.modulate.a = 0.0
					_kata.create_tween().tween_property(_kata, "modulate:a", 1.0, 0.25)
					_bungkus.warna = _warna(_terbaik())
					_bungkus.isyarat = 1.0
		"siap":
			if not _pegang:
				_diam += dt
				if _diam > SENDIRI:
					_robek_sendiri()
			if _bungkus.tarik >= 1.0 and _bungkus.robek > 0.965:
				_mulai()
		"jalan":
			_t += dt
			while not _naskah.is_empty() and _naskah[0][0] <= _t:
				(_naskah.pop_front()[1] as Callable).call()
	if _ikut:
		for k in kartu:
			k.letak.x = _bungkus.position.x
			k.sudut = Vector3(-_bungkus.rotation.x, _bungkus.rotation.y + PI, -_bungkus.rotation.z)
			k.laju_sudut = Vector3.ZERO
	_pentas.maju(dt)

func _robek_sendiri() -> void:
	if _bungkus.tarik < 1.0:
		_bungkus.tarik = 1.0
		_bunyi_robek()

func _bunyi_robek() -> void:
	Suara.main("sobek", 0.9)
	_getar(18)

func _getar(ms: int) -> void:
	if Settings.getar_hp and not Settings.kurangi_gerak:
		Input.vibrate_handheld(ms)

func _saat(t: float, apa: Callable) -> void:
	_naskah.append([t, apa])

## Bungkusnya terbuka. Dari sini semua langkah hanya memindahkan tujuan pegas.
func _mulai() -> void:
	_tahap = "jalan"
	_t = 0.0
	var n := kartu.size()
	var terbaik := _terbaik()
	_kata.create_tween().tween_property(_kata, "modulate:a", 0.0, 0.12)
	_bungkus.isyarat = 0.0
	_bungkus.bocor = 1.0
	_bungkus.mulut = 1.0
	_bungkus.putus()
	_bungkus.putar = Vector3.ZERO
	_bungkus.kenyal_putar = 1.6
	_bungkus.redam_putar = 0.9
	_bungkus.ayun = 0.0
	_ikut = true
	_pentas.hentak(3.0)
	_getar(30)
	create_tween().tween_property(_cahaya, "modulate", Color(_warna(terbaik), 0.75), 0.5)
	for k in kartu:
		k.visible = true
		k.letak = _bungkus.position + Vector3(0, -0.10, 0)
		k.tuju.y = k.letak.y
		k.kenyal = 1.25
		k.redam = 0.86
	_saat(0.10, func() -> void:
		Suara.main("kartu", 0.7, 0.85)
		for k in kartu:
			k.tuju.y += _bungkus.ukuran.y * 0.74)
	# Bungkusnya jatuh sambil maju ke kamera, jadi lewat di depan kartu dan tidak pernah menembusnya.
	_saat(0.40, func() -> void:
		_ikut = false
		_bungkus.bocor = 0.0
		_bungkus.laju = Vector3(-0.4, -0.6, 7.0)
		_bungkus.laju_sudut = Vector3(0.35, 0.2, 0.35)
		_bungkus.jatuh = Vector3(0, -30.0, 0))
	_saat(1.7, func() -> void: _bungkus.visible = false)
	if n == 1:
		_satu()
	else:
		_banyak(n)
	_naskah.sort_custom(func(a, b) -> bool: return a[0] < b[0])

func _satu() -> void:
	var k: Pentas.Kartu3D = kartu[0]
	var nilai := _nilai(k.item)
	_saat(0.60, func() -> void:
		k.kenyal = 1.15
		k.redam = 0.80
		k.laju += Vector3(0, 0.6, 6.0)
		_ke_slot(0)
		k.ayun = 0.7)
	var t: float = 1.05 + JEDA[nilai]
	if nilai >= 2:
		_saat(0.85, _soroti.bind(nilai, 1.0))
	_balik(k, t, nilai)
	_saat(t + 1.0, _selesai)

func _banyak(n: int) -> void:
	for i in n:
		_saat(0.58 + 0.055 * i, func() -> void:
			var k: Pentas.Kartu3D = kartu[i]
			var dari := k.letak
			_ke_slot(i)
			k.kenyal = 1.35
			k.redam = 0.78
			k.ayun = 0.35
			k.laju += Vector3((k.tuju.x - dari.x) * 1.2, 3.5, 7.0)
			k.laju_sudut += Vector3(1.5, 0, (k.tuju.x - dari.x) * -0.9)
			if i % 3 == 0:
				Suara.main("kartu", 0.4, 1.0 + 0.03 * i))
	var t := 0.58 + 0.055 * n + 0.50
	var singkat := 0.62 if kartu.filter(func(k) -> bool: return _nilai(k.item) >= 2).size() > 2 else 1.0      # banyak yang istimewa: jangan sampai menunggu lama
	# yang terbaik di kiri atas, dibalik paling akhir
	for i in range(n - 1, -1, -1):
		var k: Pentas.Kartu3D = kartu[i]
		var nilai := _nilai(k.item)
		if nilai < 2:
			_balik(k, t, nilai)
			t += 0.12
			continue
		t += 0.22
		_saat(t, func() -> void:
			_soroti(nilai, 1.0)
			k.kenyal = 1.5
			k.tuju = _pentas.titik(_slot[i].get_center().lerp(_pusat(), 0.86), 2.8)
			k.besar = 1.34
			_kartu_lain(k, -0.8))
		t += 0.40 + JEDA[nilai] * 0.35 * singkat
		_balik(k, t, nilai)
		t += 0.95 if i == 0 else 0.95 * singkat
		_saat(t, func() -> void:
			_ke_slot(i)
			_kartu_lain(k, 0.0)
			_soroti(nilai, 0.0))
		t += 0.12
	_saat(t + 0.6, _selesai)

func _kartu_lain(ini: Pentas.Kartu3D, z: float) -> void:
	for k in kartu:
		if k != ini:
			k.tuju.z = z

func _soroti(nilai: int, kuat: float) -> void:
	_sinar.create_tween().tween_property(_sinar, "modulate", Color(_warna(nilai), kuat), 0.35)

## Ancang ancang dulu ke arah sebaliknya, baru berbalik sambil maju ke kamera.
func _balik(k: Pentas.Kartu3D, t: float, nilai: int) -> void:
	_saat(t - (0.34 if nilai >= 2 else 0.14), func() -> void:
		k.kenyal_putar = 1.6
		k.redam_putar = 0.8
		k.putar = Vector3(0.06, PI + (0.42 if nilai >= 2 else 0.24), 0.0))
	_saat(t, func() -> void:
		k.kenyal_putar = 1.25 if nilai >= 2 else 1.45
		k.redam_putar = 0.60
		k.putar = Vector3.ZERO
		k.laju.z += 7.5 if nilai >= 2 else 5.0
		Suara.main("kartu", 0.55, 1.15))

## Tepat saat mukanya mulai kelihatan.
func _tampak(k: Pentas.Kartu3D) -> void:
	var nilai := _nilai(k.item)
	k.kilat([0.35, 0.5, 0.9, 1.15][nilai])
	Suara.main("naik" if nilai >= 2 else "koin", 0.8 if nilai >= 2 else 0.35, 1.0 if nilai >= 2 else 1.0 + 0.05 * nilai)
	if nilai < 2 or Settings.kurangi_gerak:
		return
	_pentas.hentak(5.0 if nilai == 3 else 3.0)
	_getar(60 if nilai == 3 else 35)
	_percik(k)
	if nilai == 3:
		_kilat.color = Color(_warna(nilai), 0.0)
		var tw := _kilat.create_tween()
		tw.tween_property(_kilat, "color:a", 0.24, 0.06)
		tw.tween_property(_kilat, "color:a", 0.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func _selesai() -> void:
	if terbuka:
		return
	terbuka = true
	_tahap = "akhir"
	var baru := 0
	var kembali := 0
	for i in kartu.size():
		var dobel := bool(daftar[i].get("duplikat", false))
		baru += int(not dobel)
		kembali += int(daftar[i].get("kembaliKoin", 0))
		kartu[i].ayun = 1.0 if kartu.size() == 1 else 0.45
		if kartu.size() > 1:
			_tanda(i, dobel, int(daftar[i].get("kembaliKoin", 0)))
	if kartu.size() == 1:
		_kata.text = "Sudah punya, %d koin kembali" % kembali if baru == 0 \
			else {"tim": "Masuk skuadmu", "inventori": "Masuk inventorimu"}.get(String(daftar[0].get("letak", "tim")), "Masuk koleksimu")
	else:
		_kata.text = "%d pemain baru" % baru + (", %d koin kembali dari yang dobel" % kembali if kembali > 0 else "")
	_tombol_tim.visible = daftar.any(func(x: Dictionary) -> bool: return not bool(x["duplikat"]) and String(x.get("letak", "tim")) != "")
	if _terbaik() >= 2:
		Suara.main("sorak", 0.5)
	_kaki.visible = true
	if Settings.kurangi_gerak:
		_kata.modulate.a = 1.0
		return
	_kaki.modulate.a = 0.0
	_kaki.position.y = 46.0
	var tw := _kaki.create_tween().set_parallel(true)
	tw.tween_property(_kata, "modulate:a", 1.0, 0.25)
	tw.tween_property(_kaki, "modulate:a", 1.0, 0.22)
	tw.tween_property(_kaki, "position:y", 0.0, 0.42).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)

## Tanda kecil di tepi bawah kartu: baru, atau koin yang kembali.
func _tanda(i: int, dobel: bool, koin: int) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("0a1826") if dobel else UI.KUNYIT
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 5)
	p.add_child(b)
	if dobel:
		var c := UI.CoinIcon.new()
		c.custom_minimum_size = Vector2(17, 17)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(c)
	var l := Dasar.tulisan("+%d" % koin if dobel else "Baru", 16, UI.EMAS if dobel else UI.KAIN, true)
	if not dobel:
		l.add_theme_color_override("font_color", UI.TINTA)
	b.add_child(l)
	_label.add_child(p)
	p.reset_size()
	var s := _slot[i]
	p.position = s.position + Vector2((s.size.x - p.size.x) * 0.5, s.size.y - p.size.y * 0.5)
	p.pivot_offset = p.size * 0.5
	if not Settings.kurangi_gerak:
		p.scale = Vector2.ONE * 0.001
		p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.34).set_delay(0.03 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _buat_kaki() -> void:
	_kaki = Control.new()
	_kaki.visible = false
	_kaki.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kaki)
	var b := Dasar.baris(14)
	b.size = Vector2(minf(w - 40.0, 840.0), 66)
	b.position = Vector2((w - b.size.x) * 0.5, h - 100.0)
	_kaki.add_child(b)
	var a := tombol_koin("Buka lagi", harga, UI.CABAI if bisa_lagi else UI.REDUP, Vector2(240, 66))
	a.disabled = not bisa_lagi
	a.pressed.connect(func() -> void: lagi.emit())
	_tombol_tim = UI.button("Atur tim", UI.KUNYIT, Vector2(200, 66), 23)
	_tombol_tim.pressed.connect(func() -> void: atur_tim.emit())
	var c := UI.button("Selesai", UI.KAIN, Vector2(200, 66), 23)
	c.pressed.connect(func() -> void: tutup.emit())
	for x in [a, _tombol_tim, c]:
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(x)

## Tombol berharga: tulisan, lalu koin dan angkanya.
static func tombol_koin(teks: String, harga_: int, warna: Color, ukuran: Vector2) -> Button:
	var b := UI.button("", warna, ukuran, 23)
	b.tooltip_text = teks
	b.size = ukuran
	var isi := HBoxContainer.new()
	isi.alignment = BoxContainer.ALIGNMENT_CENTER
	isi.add_theme_constant_override("separation", 9)
	isi.set_anchors_preset(Control.PRESET_FULL_RECT)
	isi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(isi)
	isi.add_child(Dasar.tulisan(teks, 24, UI.KAIN, true))
	var jeda := Control.new()
	jeda.custom_minimum_size.x = 2
	isi.add_child(jeda)
	var c := UI.CoinIcon.new()
	c.custom_minimum_size = Vector2(24, 24)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	isi.add_child(c)
	isi.add_child(Dasar.tulisan(UI.ribuan(harga_), 24, UI.EMAS, true))
	for x in isi.get_children():
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if warna == UI.REDUP:
		isi.modulate.a = 0.5
	return b

func _percik(k: Pentas.Kartu3D) -> void:
	if Settings.grafis == 0:
		return
	var p := Percik.new()
	p.warna = _warna(_nilai(k.item))
	p.position = _pentas.di_layar(k.position)
	var t := k.tinggi * Pentas.F * k.scale.x
	p.jari = Vector2(t / Kartu.RASIO, t) * 0.5
	add_child(p)
	move_child(p, _pentas.get_index())      # memancar dari balik kartunya

## Ketuk: robek, lalu langsung ke hasilnya. Kartunya meluncur ke tempatnya, tidak menghilang lalu muncul.
func lewati() -> void:
	match _tahap:
		"siap":
			_robek_sendiri()
		"jalan":
			if _naskah.is_empty():
				return
			_naskah.clear()
			_ikut = false
			_soroti(0, 0.0)
			_bungkus.jatuh = Vector3(0, -24.0, 0)
			for i in kartu.size():
				var k: Pentas.Kartu3D = kartu[i]
				_ke_slot(i)
				k.kenyal = 1.9
				k.redam = 0.9
				k.kenyal_putar = 1.9
				k.redam_putar = 0.85
				k.putar = Vector3.ZERO
			_saat(_t + 0.30, _selesai)

func _input(e: InputEvent) -> void:
	if _tahap in ["siap", "jalan"] and not _pergi and e.is_action_pressed("ui_accept") and not e.is_echo():
		lewati()
		get_viewport().set_input_as_handled()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			_pegang = true
			_awal = e.position
			_geser = 0.0
			_robek0 = _bungkus.tarik
			_diam = 0.0
		else:
			_lepas(e.position)
	elif e is InputEventMouseMotion and _pegang:
		accept_event()
		var d: Vector2 = e.position - _awal
		_geser = maxf(_geser, d.length())
		if _tahap == "siap":
			_tarik(d)
		elif _tahap == "akhir":
			_miringkan(d)

func _tarik(d: Vector2) -> void:
	if _bungkus.tarik >= 1.0 or absf(d.x) < 6.0:
		return
	if _robek0 < 0.02:
		_bungkus.arah = signf(d.x)
	var maju_ := d.x * _bungkus.arah / (_bungkus.ukuran.x * Pentas.F * 0.80)
	var tuju := clampf(_robek0 + maju_, _bungkus.tarik, 1.0)      # foil yang sudah robek tidak menyambung lagi
	if tuju > 0.05 and _bungkus.tarik <= 0.05:
		_bunyi_robek()
	_bungkus.tarik = 1.0 if tuju > 0.86 else tuju
	_bungkus.isyarat = 0.0
	_bungkus.bocor = 0.75
	_bungkus.putar = Vector3(0.05, _bungkus.arah * 0.16 * tuju, -_bungkus.arah * 0.05 * sin(tuju * PI))

## Kartu ikut miring dengan jari, cahayanya ikut bergeser.
func _miringkan(d: Vector2) -> void:
	var k: Pentas.Kartu3D = kartu[0] if kartu.size() == 1 else _didekatkan
	if k == null or Settings.kurangi_gerak:
		return
	k.kenyal_putar = 2.4
	k.redam_putar = 0.8
	k.putar = Vector3(clampf(d.y / 420.0, -0.5, 0.5), clampf(d.x / 320.0, -0.8, 0.8), 0.0)

func _lepas(p: Vector2) -> void:
	_pegang = false
	if _tahap == "akhir":
		var k: Pentas.Kartu3D = kartu[0] if kartu.size() == 1 else _didekatkan
		if k != null:
			k.kenyal_putar = 1.4
			k.redam_putar = 0.5
			k.putar = Vector3.ZERO
		if _geser < 14.0 and kartu.size() > 1:
			_dekatkan(p)
	elif _geser < 14.0:
		lewati()

## Dari sepuluh kartu, yang diketuk maju ke depan. Ketuk lagi untuk mengembalikannya.
func _dekatkan(p: Vector2) -> void:
	var lama := _didekatkan
	_didekatkan = null
	if lama != null:
		_ke_slot(kartu.find(lama))
	else:
		for i in _slot.size():
			if _slot[i].has_point(p):
				_didekatkan = kartu[i]
				_didekatkan.kenyal = 1.5
				_didekatkan.redam = 0.8
				_didekatkan.tuju = _pentas.titik(_pusat(), 3.0)
				_didekatkan.besar = 1.5
				Suara.main("kartu", 0.5, 1.1)
	_kartu_lain(_didekatkan, 0.0 if _didekatkan == null else -1.2)
	_label.create_tween().tween_property(_label, "modulate:a", 1.0 if _didekatkan == null else 0.0, 0.15)

## Menutup dengan halus; layarnya sudah tidak menerima sentuhan.
func pergi() -> void:
	if _pergi:
		return
	_pergi = true
	remove_from_group("lapis")
	for b in find_children("*", "Button", true, false):
		b.remove_from_group("pilihan")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kaki.visible = false
	if Settings.kurangi_gerak:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.16)
	tw.tween_callback(queue_free)

func sedang_pergi() -> bool:
	return _pergi

## Percikan sekali jalan: butir cahaya lembut beraneka ukuran, terlempar lalu melayang turun.
class Percik extends Control:
	const LAMA := 1.5
	static var _butir: GradientTexture2D
	var warna := Color.WHITE
	var jari := Vector2(100, 140)
	var _t := 0.0
	var _b := []
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _butir == null:
			_butir = GradientTexture2D.new()
			_butir.gradient = Gradient.new()
			_butir.gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.42, 1.0])
			_butir.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
			_butir.width = 64
			_butir.height = 64
			_butir.fill = GradientTexture2D.FILL_RADIAL
			_butir.fill_from = Vector2(0.5, 0.5)
			_butir.fill_to = Vector2(1.0, 0.5)
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
		var r := RandomNumberGenerator.new()
		for i in 64:
			var arah := Vector2.from_angle(r.randf() * TAU)
			_b.append([arah * jari * r.randf_range(0.55, 0.95), arah * r.randf_range(120.0, 760.0) + Vector2(0, -90),
				lerpf(9.0, 34.0, pow(r.randf(), 2.4)), r.randf_range(0.55, 1.0), r.randf() * TAU])
	func _process(dt: float) -> void:
		_t += dt
		if _t > LAMA:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		for b in _b:
			var u: float = _t / (LAMA * b[3])
			if u >= 1.0:
				continue
			var rem := (1.0 - exp(-_t * 3.4)) / 3.4      # terlempar cepat lalu ditahan udara
			var p: Vector2 = b[0] + b[1] * rem + Vector2(sin(_t * 3.0 + b[4]) * 6.0, 105.0 * _t * _t)
			var besar: float = b[2] * (1.0 - u * 0.5)
			var a: float = (1.0 - u) * (0.72 + 0.28 * sin(_t * 17.0 + b[4]))
			draw_texture_rect(_butir, Rect2(p - Vector2.ONE * besar * 0.5, Vector2.ONE * besar), false, Color(warna.lerp(Color.WHITE, 0.35), a))
