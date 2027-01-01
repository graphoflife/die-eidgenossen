extends "res://tools/jitter_test_rides.gd"
## Open tools/jitter_look_rides.tscn and press F6; needs a window. The proof with real pictures for horse and motor
## boat: a red mark on the thing and a blue one that stands still in the world are looked for in every picture drawn.

const FAR_OFF: float = 3.0

## Knows how to make and find marks.
var _finder: Node = (load("res://tools/jitter_look.gd") as GDScript).new()
var _red: MeshInstance3D
var _blue: MeshInstance3D
var _wrong: Array[Vector2] = []


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_compare)
	super()


func _exit_tree() -> void:
	_finder.free()


func _record(what: String, keys: Array, settle: float, points: Dictionary[String, Callable]) -> void:
	_red = _finder.call("_mark", Color(1, 0, 1), 0.09)
	_red.position = Vector3(0, 1.0, 0)
	_thing.add_child(_red)
	_blue = _finder.call("_mark", Color(0, 1, 1), 0.12)
	_world.add_child(_blue)
	_blue.global_position = Vector3.DOWN * 100.0
	_wrong.clear()
	var failed: int = _failures
	await super(what, keys, settle, points)
	# With so few pictures in a second the gait itself counts as uneven; here only the marks are judged.
	_failures = failed
	var most := Vector2.ZERO
	var sum := Vector2.ZERO
	for one: Vector2 in _wrong:
		most = most.max(one)
		sum += one / _wrong.size()
	var fine: bool = _wrong.size() > 4 and most.x < FAR_OFF and most.y < FAR_OFF
	_failures += int(not fine)
	print("%s  %s, %d real pictures: thing at most %.1f pixels beside the numbers (mean %.1f), world %.1f (%.1f)" % ["ok  " if fine else "FAIL", what, _wrong.size(), most.x, sum.x, most.y, sum.y])
	_red.queue_free()
	_blue.queue_free()


func _compare() -> void:
	if not _records or _times.is_empty():
		return
	var at: Vector3 = Smooth.seen(_thing) * _red.position
	if _times.size() == 1:
		# Ahead, a little aside, and before the sky: water has the same colour.
		var ahead: Vector3 = -Smooth.seen(_thing).basis.z.normalized()
		_blue.global_position = at + ahead * 20.0 + ahead.cross(Vector3.UP) * 3.0 + Vector3.UP * 5.0
		return
	var picture: Image = get_viewport().get_texture().get_image()
	picture.resize(960, 540, Image.INTERPOLATE_NEAREST)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var share: float = 960.0 / get_viewport().get_visible_rect().size.x
	var off := Vector2.ZERO
	for i: int in 2:
		var there: Vector3 = at if i == 0 else _blue.global_position
		var said: Vector2 = camera.unproject_position(there) * share
		var seen: Vector2 = _finder.call("_middle", picture, said, i == 0) if not camera.is_position_behind(there) else Vector2.INF
		# Half out of the picture its middle is not where it seems.
		if said.x < 40.0 or said.x > 920.0 or said.y < 40.0 or said.y > 500.0:
			seen = Vector2.INF
		if seen != Vector2.INF:
			off[i] = seen.distance_to(said) * 2.0
		elif i == 0:
			return
	_wrong.append(off)
