extends Button
## Tombol bulat atau kotak dengan ikon gambar; tulisan kecil di bawah ikon bila perlu.

const Ikon = preload("res://scripts/icons.gd")
const UI = preload("res://scripts/ui.gd")

var kind := "main"
var bg := Color("e3262e")
var round_shape := true
var caption := ""
var caption_size := 18

## Nama tombol ikon untuk tooltip dan pembaca layar: ikon saja tidak
## boleh tanpa label. Caption atau tooltip yang dipasang pemanggil menang.
const NAMA := {"kembali": "Kembali", "silang": "Tutup", "atur": "Atur",
	"keluar": "Keluar", "ganti": "Mode", "teman": "Teman", "akun": "Akun",
	"lonceng": "Kabar", "hadiah": "Hadiah", "main": "Main", "bola": "Main"}

func _ready() -> void:
	if tooltip_text == "":
		tooltip_text = caption if caption != "" else String(NAMA.get(kind, ""))
	flat = true
	focus_mode = Control.FOCUS_NONE
	add_to_group("pilihan")
	text = ""
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	pressed.connect(func() -> void: Suara.main("klik", 0.5))

func _draw() -> void:
	var turun := 2.0 if is_pressed() else 0.0
	var biasa := bg == UI.KAIN or bg == Color.WHITE
	var dasar := UI.PAPAN if biasa else bg
	var fg := UI.TINTA if bg == UI.KUNYIT else UI.KAIN
	var c := size / 2.0 + Vector2(0, turun)
	var s := minf(size.x, size.y)
	if round_shape:
		draw_circle(c, s * 0.48, dasar if not is_pressed() else dasar.lightened(0.15), true, -1.0, true)
		Ikon.draw(self, kind, c, s * 0.52, fg)
		return
	var bawah := StyleBoxFlat.new()
	bawah.bg_color = dasar if not is_pressed() else dasar.lightened(0.12)
	bawah.set_corner_radius_all(3)
	draw_style_box(bawah, Rect2(Vector2.ZERO, size))
	var ic := Vector2(c.x, c.y - 3.0 - (caption_size * 0.62 if caption != "" else 0.0))
	Ikon.draw(self, kind, ic, s * (0.44 if caption != "" else 0.55), fg)
	if caption != "":
		draw_string(UI.badan(800), Vector2(0, size.y - 8 - caption_size * 0.62 + turun), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, caption_size, fg)
