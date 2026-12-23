class_name LedgeFinder
extends RefCounted
## Looks for an edge in front of a body: how high it is, whether something can
## stand on top and whether the wall is thin enough to jump over.

class Ledge:
	## Where the feet stand afterwards.
	var stand := Vector3.ZERO
	## Direction into the wall, level.
	var into := Vector3.ZERO
	## Above the feet, metres.
	var height: float = 0.0
	## Thin, with lower ground behind it: `stand` lies on the other side.
	var thin: bool = false

const FEELERS: Array[float] = [0.30, 0.75, 1.20, 1.65]
## A wall thinner than this can be jumped over.
const THIN: float = 0.75

var _body: CharacterBody3D
var _ray := PhysicsRayQueryParameters3D.new()
var _room := PhysicsShapeQueryParameters3D.new()


func _init(body: CharacterBody3D) -> void:
	_body = body
	_ray.exclude = [body.get_rid()]
	_ray.collision_mask = body.collision_mask
	var stand := CapsuleShape3D.new()
	stand.radius = 0.24
	stand.height = 1.5
	_room.shape = stand
	_room.exclude = _ray.exclude
	_room.collision_mask = body.collision_mask


## Null if there is nothing to climb between these heights.
func find(direction: Vector3, reach: float, lowest: float, highest: float) -> Ledge:
	var feet: Vector3 = _body.global_position
	var wall: Dictionary = {}
	for up: float in FEELERS:
		if up > highest:
			break
		var hit: Dictionary = _cast(feet + Vector3.UP * up, direction * reach)
		if not hit.is_empty() and absf(hit.normal.y) < 0.4 and (wall.is_empty() or hit.position.distance_to(feet) < wall.position.distance_to(feet)):
			wall = hit
	if wall.is_empty():
		return null
	var into: Vector3 = -Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()
	if into.dot(direction) < 0.45:
		return null
	var edge := Vector3(wall.position.x, feet.y + highest + 0.05, wall.position.z)
	if not _cast(feet + Vector3.UP * 1.0, Vector3.UP * maxf(highest - 0.6, 0.2)).is_empty():
		return null  # a ceiling
	var top: Dictionary = _cast(edge + into * 0.10, Vector3.DOWN * (highest + 0.05 - lowest))
	if top.is_empty() or top.normal.y < 0.7:
		return null
	var ledge := Ledge.new()
	ledge.into = into
	ledge.height = top.position.y - feet.y
	var behind: Dictionary = _cast(edge + into * (THIN + 0.35), Vector3.DOWN * (highest + 1.6))
	if behind.is_empty():
		ledge.thin = true
		ledge.stand = Vector3(edge.x, feet.y, edge.z) + into * (THIN + 0.35)
	else:
		ledge.thin = behind.position.y < top.position.y - 0.35
		ledge.stand = behind.position
	if ledge.thin and _is_free(ledge.stand):
		return ledge
	ledge.thin = false
	ledge.stand = top.position + into * 0.28
	return ledge if _is_free(ledge.stand) else null


func _is_free(feet: Vector3) -> bool:
	_room.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 0.90)
	return _body.get_world_3d().direct_space_state.intersect_shape(_room, 1).is_empty()


func _cast(from: Vector3, way: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = from + way
	return _body.get_world_3d().direct_space_state.intersect_ray(_ray)
