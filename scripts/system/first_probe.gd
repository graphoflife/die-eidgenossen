class_name FirstProbe
extends ReflectionProbe
## The first probe that comes into view makes the renderer build something for every surface there is: one picture
## of 60 to 70 ms if a whole valley stands already. So the game shows it a tiny empty one as soon as there is a
## camera, on the title, where little stands. After that this goes.

## So many pictures it stays in view: all six sides have been drawn by then.
const PICTURES: int = 12
const BEFORE_EYE: float = 1.0

var _seen: int = 0


func _init() -> void:
	size = Vector3.ONE * 0.05
	cull_mask = 0
	intensity = 0.0
	interior = true
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null:
		return
	global_position = eye.global_position - eye.global_basis.z * BEFORE_EYE
	_seen += 1
	if _seen > PICTURES:
		queue_free()
