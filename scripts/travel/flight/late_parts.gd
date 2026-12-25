class_name LateParts
extends Node
## What a fresh place takes in piece by piece, so that the picture never stops: solid bodies,
## the ground first, near before far. Belongs to the place and goes with it at any moment.
## PlaceLoader.wake() makes one.

## From now on the player looks on: so much time per picture, milliseconds. One body may take longer.
const SEEN_MS: float = 1.5

## Everything stands.
signal completed

var is_complete: bool = false
var _from: Vector3
var _budget_ms: float
## For each part its bodies, the nearest last: [distance, body].
var _of: Dictionary[Node, Array] = {}
var _waiting: Array[Array] = []


func _init(from: Vector3 = Vector3.ZERO, budget_ms: float = 4.0) -> void:
	name = "LateParts"
	_from = from
	_budget_ms = budget_ms


func _ready() -> void:
	set_process(false)


## Bodies of a sleeping part stay asleep when the part itself wakes up.
func hold_back(part: Node) -> void:
	var found: Array[Array] = []
	for node: Node in part.find_children("*", "PhysicsBody3D", true, false):
		if (node is StaticBody3D or node is RigidBody3D) and node.process_mode == Node.PROCESS_MODE_INHERIT:
			var body: PhysicsBody3D = node
			body.process_mode = Node.PROCESS_MODE_DISABLED
			# What falls comes after everything it could lie on.
			found.append([body.global_position.distance_to(_from) + (1.0e6 if body is RigidBody3D else 0.0), body])
	found.sort_custom(_farther)
	_of[part] = found


## The bodies of this part, which is awake now. Those further away than this wait until go_on();
## the ground itself never waits.
func take_in(part: Node, near: float) -> void:
	var bodies: Array = _of.get(part, [])
	_of.erase(part)
	var is_ground: bool = part.name == &"Terrain"
	var began: int = Time.get_ticks_usec()
	if is_ground:
		for solid: Node in part.find_children("*", "CollisionShape3D", true, false):
			_prepare(solid as CollisionShape3D)
			if Time.get_ticks_usec() - began > _budget_ms * 1000.0:
				await get_tree().process_frame
				began = Time.get_ticks_usec()
	while not bodies.is_empty() and (is_ground or bodies[-1][0] < near):
		_wake(bodies.pop_back())
		if Time.get_ticks_usec() - began > _budget_ms * 1000.0:
			await get_tree().process_frame
			began = Time.get_ticks_usec()
	_waiting.append_array(bodies)


## The physics calculates a shape when it meets it for the first time, and keeps the result. Here it
## meets it in a body of its own, for a moment: so a body of many big shapes need not take all at once.
static func _prepare(solid: CollisionShape3D) -> void:
	if solid.shape == null or not solid.is_inside_tree():
		return
	var trial: RID = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(trial, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(trial, 0)
	PhysicsServer3D.body_set_collision_mask(trial, 0)
	PhysicsServer3D.body_add_shape(trial, solid.shape.get_rid())
	PhysicsServer3D.body_set_space(trial, solid.get_world_3d().space)
	PhysicsServer3D.free_rid(trial)


## The rest follows by itself.
func go_on() -> void:
	_waiting.sort_custom(_farther)
	_budget_ms = minf(_budget_ms, SEEN_MS)
	set_process(true)


func _process(_delta: float) -> void:
	var began: int = Time.get_ticks_usec()
	while not _waiting.is_empty() and Time.get_ticks_usec() - began < _budget_ms * 1000.0:
		_wake(_waiting.pop_back())
	if _waiting.is_empty():
		set_process(false)
		is_complete = true
		completed.emit()


func _wake(one: Array) -> void:
	if is_instance_valid(one[1]):
		(one[1] as Node).process_mode = Node.PROCESS_MODE_INHERIT


static func _farther(a: Array, b: Array) -> bool:
	return a[0] > b[0]
