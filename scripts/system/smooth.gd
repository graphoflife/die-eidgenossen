extends Node
## Smooth pictures of everything that moves in the beat of the physics (60 times a second), whatever the beat of
## the screen. Godot draws such a node between its last two places, one physics step late.
##
## Rule: a node that is moved in _physics_process() is given to on(); it and all below it are drawn in between.
## Whatever is moved in _process() must not be: it is off by default, and below a smooth node it is given to off().
## Who looks at a smooth node from _process() asks place(), not global_position. After a jump: jump().


## Nodes that have jumped between two physics steps, and after which step they did.
var _jumped: Array[Node] = []
var _jumped_in: int = -1


func _enter_tree() -> void:
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func on(node: Node) -> void:
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


func off(node: Node) -> void:
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## The node itself runs smoothly; all its parts, also later ones, move by themselves in the beat of the screen
## and are only carried along.
func carry(node: Node) -> void:
	on(node)
	for part: Node in node.get_children():
		_leave(part)
	node.child_entered_tree.connect(_leave)


func _leave(part: Node) -> void:
	if part.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_INHERIT:
		off(part)


## Where a node is in this picture.
func place(node: Node3D) -> Vector3:
	return seen(node).origin


## A part that is only carried along is where its smooth parent is drawn.
func seen(node: Node3D) -> Transform3D:
	if not node.is_inside_tree():
		return node.transform
	if _has_jumped(node):
		return node.global_transform
	if node.is_physics_interpolated_and_enabled():
		return node.get_global_transform_interpolated()
	var above: Node3D = node.get_parent_node_3d()
	return node.global_transform if node.top_level or above == null else seen(above) * node.transform


## It stands somewhere else now and must not be seen flying there.
func jump(node: Node) -> void:
	node.reset_physics_interpolation()
	if Engine.is_in_physics_frame():
		return
	if _jumped_in != Engine.get_physics_frames():
		_jumped.clear()
		_jumped_in = Engine.get_physics_frames()
	_jumped.append(node)


## Until the next physics step Godot still tells the old place of whatever has jumped between two steps: the
## camera would then fly after it from there.
func _has_jumped(node: Node) -> bool:
	if _jumped_in != Engine.get_physics_frames():
		return false
	return _jumped.any(func(one: Variant) -> bool: return is_instance_valid(one) and (one == node or (one as Node).is_ancestor_of(node)))


## Softly after a goal that went from one place to the other in this picture. Exact for any length of a picture:
## with a plain lerp() the distance to a moving goal changes with every uneven picture, and that is seen as trembling.
func follow(from: float, goal_before: float, goal: float, speed: float, delta: float) -> float:
	if delta <= 0.0 or speed <= 0.0:
		return from
	var lag: float = (goal - goal_before) / (delta * speed)
	return goal - lag + (from - goal_before + lag) * exp(-speed * delta)
