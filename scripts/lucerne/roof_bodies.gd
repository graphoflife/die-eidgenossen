class_name RoofBodies
extends Node3D
## The solid roofs of a whole town. Making a body of a block takes the physics some
## milliseconds, and only this core can do it: one block with each picture, the nearest first.

## Faces of a block, see RoofSolid, and where it stands.
var _waiting: Array[Array] = []


func _init(blocks: Array[PackedVector3Array], origins: Array[Vector3]) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in blocks.size():
		if not blocks[i].is_empty():
			_waiting.append([blocks[i], origins[i]])


func is_done() -> bool:
	return _waiting.is_empty()


func _process(_delta: float) -> void:
	if _waiting.is_empty():
		set_process(false)
		return
	var eye: Camera3D = get_viewport().get_camera_3d()
	var here: Vector3 = eye.global_position if eye != null else Vector3.ZERO
	var next: int = 0
	for i: int in _waiting.size():
		if here.distance_squared_to(_waiting[i][1]) < here.distance_squared_to(_waiting[next][1]):
			next = i
	var block: Array = _waiting.pop_at(next)
	var body := StaticBody3D.new()
	body.position = block[1]
	RoofSolid.add_faces(body, block[0])
	add_child(body)
