extends "res://tools/jitter_test.gd"
## Open tools/jitter_look.tscn and press F6; needs a window. The proof with real pictures: a red mark on the body and a
## blue one on the floor are looked for in every picture drawn, and have to be where the numbers say.

const FAR_OFF: float = 3.0

var _red: MeshInstance3D
var _blue: MeshInstance3D
var _wrong: Array[Vector2] = []
var _marks: int = 0


func _mark(color: Color, size: float) -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	mark.mesh = ball
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	paint.no_depth_test = true
	paint.disable_fog = true
	paint.render_priority = 100
	mark.material_override = paint
	return mark


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_compare)
	super()


func _compare() -> void:
	if not _records or _times.size() < 2:
		return
	if _red == null:
		_red = _mark(Color(1, 0, 1), 0.09)
		_red.position = Vector3(0.0, 1.0, 0.0)
		(_player.get_node(^"Body") as Node3D).add_child(_red)
		_blue = _mark(Color(0, 1, 1), 0.12)
		_player.get_parent().add_child(_blue)
		_blue.global_position = Vector3(-9.0, 0.3, 4.0)
		return
	var picture: Image = get_viewport().get_texture().get_image()
	picture.resize(960, 540, Image.INTERPOLATE_NEAREST)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var wide: Vector2 = get_viewport().get_visible_rect().size
	var body: Vector2 = camera.unproject_position(Smooth.seen(_red.get_parent()) * _red.position) / wide.x * 960.0
	var floor_mark: Vector2 = camera.unproject_position(_blue.global_position) / wide.x * 960.0
	var found_body: Vector2 = _middle(picture, body, true)
	var found_floor: Vector2 = _middle(picture, floor_mark, false)
	_marks += int(found_body != Vector2.INF)
	if found_body != Vector2.INF:
		_wrong.append(Vector2(found_body.distance_to(body), found_floor.distance_to(floor_mark) if found_floor != Vector2.INF else 0.0) * 2.0)


## Middle of the mark near this point.
func _middle(picture: Image, near: Vector2, red: bool) -> Vector2:
	var sum := Vector2.ZERO
	var count: int = 0
	for y: int in range(maxi(int(near.y) - 60, 0), mini(int(near.y) + 60, 540)):
		for x: int in range(maxi(int(near.x) - 60, 0), mini(int(near.x) + 60, 960)):
			var c: Color = picture.get_pixel(x, y)
			if (c.r > 0.55 and c.g < 0.45 and c.b > 0.55) if red else (c.r < 0.45 and c.g > 0.55 and c.b > 0.55):
				sum += Vector2(x + 0.5, y + 0.5)
				count += 1
	return sum / count if count > 5 else Vector2.INF


func _measure(what: String, keys: Array, turns: float = 0.0) -> void:
	_wrong.clear()
	await super(what, keys, turns)
	var most := Vector2.ZERO
	for one: Vector2 in _wrong:
		most = most.max(one)
	var fine: bool = _wrong.size() > 4 and most.x < FAR_OFF and most.y < FAR_OFF
	_failures += int(not fine)
	print("%s  %s, %d real pictures: body at most %.1f pixels beside the numbers, floor %.1f" % ["ok  " if fine else "FAIL", what, _wrong.size(), most.x, most.y])
