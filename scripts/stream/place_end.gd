class_name PlaceEnd
extends RefCounted
## A place ends at walls that nobody sees (World/Terrain/Walls). They stop walkers; whoever flies fast would bump
## into them before WorldStream takes them away. So flying bodies pass them, and WorldStream hears in time that they go.

## WorldEdge begins the next place so near the end, metres.
const NEAR: float = 34.0


## Every step. True: the end comes within these seconds and the body passes it.
static func pass_through(body: PhysicsBody3D, velocity: Vector3, seconds: float) -> bool:
	if Journey.stream.is_away() or not Journey.stream.is_on:
		return false
	var soon: Vector3 = body.global_position + velocity * seconds
	var here: float = maxf(absf(body.global_position.x), absf(body.global_position.z))
	var there: float = maxf(absf(soon.x), absf(soon.z))
	if maxf(here, there) < TerrainShape.HALF - NEAR:
		return false
	var walls: PhysicsBody3D = _walls(body)
	if walls == null:
		return false
	body.add_collision_exception_with(walls)
	# A new place may come in while one is still outside and on the way in: that is no leaving.
	if there > here:
		Journey.stream.leave.call_deferred()
	return true


## On foot again: the walls are there again.
static func stop_at(body: PhysicsBody3D) -> void:
	var walls: PhysicsBody3D = _walls(body)
	if walls != null:
		body.remove_collision_exception_with(walls)


static func _walls(body: Node) -> PhysicsBody3D:
	var scene: Node = body.get_tree().current_scene
	return scene.get_node_or_null(^"World/Terrain/Walls") as PhysicsBody3D if scene != null else null
