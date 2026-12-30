extends "res://scripts/hud.gd"
## Menata tombol laga: geser dengan jari, ketuk lalu - dan + untuk ukurannya. Dibuka dari Atur dan saat jeda.
## Bentuk dan hitungan letaknya diwarisi dari hud.gd, jadi yang terlihat di sini sama persis dengan di laga.

signal selesai

const NAMA := {"tendang": "Tembak", "oper": "Oper", "terobos": "Terobos", "lari": "Lari", "gocek": "Gocek", "jurus": "Jurus", "power": "Powerplay", "stik": "Stik"}
const ATAS := 112.0        # jalur papan skor dan papan pengaturan ini

var nama: Dictionary = NAMA      # tata_jelajah.gd menggantinya
var awalan := ""                 # awalan nama di Settings.letak dan Settings.besar
var pilih := ""            # kosong berarti semua tombol
var _pegang := false
var _selisih := Vector2.ZERO
var _sah := Vector2.ZERO   # letak terakhir yang tidak menimpa apa pun
var _tabrak := false
var _info: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = get_viewport_rect().size
	var p := UI.panel(UI.KAIN, 12, 12)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	_info = UI.label("", 20)
	_info.custom_minimum_size = Vector2(300, 0)
	h.add_child(_info)
	for d in [-1, 1]:
		var b := UI.button("-" if d < 0 else "+", Color.WHITE, Vector2(66, 60), 28)
		b.pressed.connect(ubah.bind(d))
		h.add_child(b)
	var ganti := UI.button("Susunan lain", Color.WHITE, Vector2(160, 60), 18)
	ganti.pressed.connect(func() -> void:
		Settings.susunan = "lama" if Settings.susunan == "umum" else "umum"
		bawaan()
		_tulis("Lari di pojok" if Settings.susunan == "umum" else "Tembak di pojok"))
	ganti.visible = awalan == ""
	h.add_child(ganti)
	var awal := UI.button("Kembalikan awal", Color.WHITE, Vector2(180, 60), 18)
	awal.pressed.connect(bawaan)
	h.add_child(awal)
	var ok := UI.button("Selesai", UI.DAUN, Vector2(140, 60), 20)
	ok.pressed.connect(func() -> void: selesai.emit())
	h.add_child(ok)
	add_child(p)
	p.position = Vector2(20, 12)
	_tulis("Geser tombolnya dengan jari")

func _input(_e: InputEvent) -> void:
	pass

func pakai_pad() -> bool:
	return false      # yang ditata tombol layarnya

func _process(_dt: float) -> void:
	var vs := get_viewport_rect().size
	if size != vs:
		size = vs
		queue_redraw()

func pusat(n: String) -> Vector2:
	return joy_home() if n == "stik" else btn_center(n)

func jari(n: String) -> float:
	return 92.0 * k() * besar(awalan + "stik") if n == "stik" else btn_radius(n)

func _muat(n: String, c: Vector2) -> bool:
	var r := jari(n)
	if c.x < r or c.x > size.x - r or c.y > size.y - r or c.y < r + ATAS:
		return false
	for m in nama:
		if m != n and c.distance_to(pusat(m)) < r + jari(m):
			return false
	var jeda := pause_rect()
	return c.distance_to(c.clamp(jeda.position, jeda.end)) >= r

func _tulis(pesan := "") -> void:
	if pesan == "":
		pesan = "Semua tombol %d%%" % roundi(Settings.button_scale * 100) if pilih == "" else "%s %d%%" % [nama[pilih], roundi(besar(awalan + pilih) * 100)]
	_info.text = pesan
	queue_redraw()

func bawaan() -> void:
	for n in nama:
		Settings.letak.erase(awalan + n)
		Settings.besar.erase(awalan + n)
	Settings.button_scale = 1.0
	pilih = ""
	_simpan()

func ubah(d: int) -> void:
	var dulu := [Settings.button_scale, Settings.besar.duplicate()]
	if pilih == "":
		Settings.button_scale = clampf(snappedf(Settings.button_scale + d * 0.1, 0.1), 0.7, 1.6)
	else:
		Settings.besar[awalan + pilih] = clampf(snappedf(besar(awalan + pilih) + d * 0.1, 0.1), 0.6, 1.8)
	if d > 0 and not nama.keys().all(func(n: String) -> bool: return _muat(n, pusat(n))):
		Settings.button_scale = dulu[0]
		Settings.besar = dulu[1]
		_tulis("Sudah mepet, geser dulu")
		return
	_simpan()

func _simpan() -> void:
	Settings.save_settings()
	_tulis()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			pilih = ""
			var dekat := 1.1
			for n in nama:
				var d: float = e.position.distance_to(pusat(n)) / jari(n)
				if d < dekat:
					dekat = d
					pilih = n
			_pegang = pilih != ""
			if _pegang:
				_sah = pusat(pilih)
				_selisih = _sah - e.position
			_tulis()
		elif _pegang:
			_pegang = false
			_tabrak = false
			if Settings.letak.has(awalan + pilih):
				Settings.letak[awalan + pilih] = _sah / size
			_simpan()
	elif e is InputEventMouseMotion and _pegang:
		if not Settings.letak.has(awalan + pilih):
			if e.position.distance_to(_sah - _selisih) < 8.0:
				return      # cuma ketukan yang sedikit goyang
			for n in nama:      # sejak ini letak semua tombol tetap, tidak ikut bergeser saat ukurannya diubah
				if not Settings.letak.has(awalan + n):
					Settings.letak[awalan + n] = pusat(n) / size
		var r := jari(pilih)
		var c: Vector2 = (e.position + _selisih).clamp(Vector2(r, r + ATAS), size - Vector2(r, r))
		Settings.letak[awalan + pilih] = c / size
		_tabrak = not _muat(pilih, c)
		if not _tabrak:
			_sah = c
		queue_redraw()

## [ikon, tulisan, warna] satu tombol.
func rupa(n: String) -> Array:
	return [BTN[n]["icon"], BTN[n]["teks"], BTN[n]["col"]]

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(UI.TINTA, 0.45))
	var kk := k()
	_stik(kk * besar(awalan + "stik"))
	for n in nama:
		if n == "stik":
			continue
		var r := rupa(n)
		_kaca_bulat(btn_center(n), btn_radius(n), kk, r[2], 0.75 if n == pilih else 0.14)
		_isi_tombol(r[0], r[1], btn_center(n), btn_radius(n), Color.WHITE)
	_kaca(pause_rect(), 10 * kk)
	if pilih != "":
		draw_arc(pusat(pilih), jari(pilih) + 6.0, 0, TAU, 64, UI.CABAI if _tabrak else UI.KUNYIT, 5.0, true)
