extends Node3D
## Wasit di garis samping seberang: berlari mengikuti bola, menghadap ke permainan.

const Pemain = preload("res://scripts/player.gd")
const Lapangan = preload("res://scripts/field.gd")

var game
var model: Node3D
var anim: AnimationPlayer
var vel := Vector3.ZERO
var _cur := ""
var _card: MeshInstance3D
var _card_t := 0.0
var _spot := Vector3.ZERO
var _spot_t := 0.0

func setup(g) -> void:
	game = g
	model = (Pemain.MODELS[1] as PackedScene).instantiate()
	add_child(model)
	model.rotation.y = PI
	Pemain.paint(model, {"Jersey": Color("1b1b20"), "Kaos kaki": Color("1b1b20"), "Celana": Color("1b1b20")})
	anim = Pemain.find_anim(model)
	Pemain.prepare_anims(anim)
	position = Vector3(0, 0, -(Lapangan.HZ + 0.7))
	_play("diam", 1.0)
	_card = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 0.13, 0.012)
	_card.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ffd60a")
	_card.material_override = mat
	_card.position = Vector3(0.18, 2.12, 0.0)
	_card.visible = false
	add_child(_card)

## Wasit mendekat ke tempat pelanggaran sebentar.
func whistle_at(pos: Vector3) -> void:
	_spot = pos
	_spot_t = 2.2

## Mengangkat kartu di atas kepala selama beberapa detik.
func show_card(col: Color) -> void:
	(_card.material_override as StandardMaterial3D).albedo_color = col
	_card.visible = true
	_card_t = 2.6

func _play(n: String, sc: float) -> void:
	if anim == null or not anim.has_animation(n):
		return
	if n != _cur:
		anim.play(n, 0.3)
		_cur = n
	anim.speed_scale = sc

func _physics_process(dt: float) -> void:
	if game == null or game.ball == null:
		return
	var b: Vector3 = game.ball.global_position
	_card_t = maxf(0.0, _card_t - dt)
	_card.visible = _card_t > 0.0
	if _card.visible:
		_card.global_rotation = Vector3.ZERO
	_spot_t = maxf(0.0, _spot_t - dt)
	if _spot_t > 0.0:
		b = _spot
	var tx := clampf(b.x * 0.9, -Lapangan.HX + 3.0, Lapangan.HX - 3.0)
	var target := Vector3(tx, 0, -(Lapangan.HZ + 0.7))
	var d := target - position
	d.y = 0
	var want := Vector3.ZERO
	if d.length() > 0.6:
		var spd := clampf(d.length() * 1.2, 0.0, 5.2)
		want = d.normalized() * spd
	vel = vel.lerp(want, 1.0 - exp(-dt * 4.0))
	position += vel * dt
	var s := vel.length()
	if s > 2.0:
		_play("lari", s / 3.89)
	elif s > 0.35:
		_play("jalan", maxf(0.6, s / 1.16))
	else:
		_play("diam", 1.0)
	# menghadap bola, sedikit ke arah lari
	var look := Vector3(b.x, 0, b.z) - position
	if s > 2.5:
		look = look.normalized() * 0.4 + vel.normalized()
	if look.length() > 0.1:
		var yaw := atan2(-look.x, -look.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-dt * 6.0))
