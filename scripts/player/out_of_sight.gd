class_name OutOfSight
extends RefCounted
## Finds a place near the player from which something may come that was called:
## open ground, a free way to them, and not in the picture. For the horse and the car.

## Slopes flatter than this, as the upright part of the normal.
var flattest: float = 0.74
## Water up to here is no hindrance, metres.
var wades: float = 0.5
## Half the width that must be free on the way.
var half: float = 0.0
## Room needed around the place itself, metres; 0 = one point is enough.
var room: float = 0.0

var _player: Player
var _query := PhysicsRayQueryParameters3D.new()


func _init(player: Player) -> void:
	_player = player
	_query.exclude = [player.get_rid()]


func leave_out(bodies: Array[RID]) -> void:
	_query.exclude = [_player.get_rid()] + bodies


## The best hidden place, facing the player. An empty array = there is none.
func find(distances: Array) -> Array[Transform3D]:
	var best := Vector3.INF
	var least: float = INF
	var camera: Camera3D = _player.get_viewport().get_camera_3d()
	var looks: Vector3 = -camera.global_basis.z if camera != null else Vector3.FORWARD
	var behind: float = atan2(-looks.x, -looks.z)
	for far: float in distances:
		for i: int in 16:
			var turn: float = ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0) * TAU / 16.0
			var way := Vector3(sin(behind + turn), 0, cos(behind + turn))
			var spot: Vector3 = ground(_player.global_position + way * far)
			if spot == Vector3.INF or not _has_room(spot):
				continue
			var cost: float = absf(turn) * 0.5
			if camera != null and is_seen(camera, spot):
				cost += 20.0
			if not is_free(spot, _player.global_position):
				cost += 6.0
			cost += absf(spot.y - _player.global_position.y) * 0.08
			if cost < least:
				least = cost
				best = spot
		if least < 4.0:
			break
	if best == Vector3.INF:
		return []
	var to: Vector3 = _player.global_position - best
	return [Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), best)]


## Open ground there to stand on, INF = none.
func ground(at: Vector3) -> Vector3:
	var shape: TerrainShape = TerrainShape.shared()
	if maxf(absf(at.x), absf(at.z)) > TerrainShape.HALF - 6.0 or shape.building_distance(at.x, at.z) < 1.5:
		return Vector3.INF
	var high: float = shape.height_at(at.x, at.z)
	if shape.water_level_at(at.x, at.z) - high > wades or shape.normal_at(at.x, at.z).y < flattest:
		return Vector3.INF
	var hit: Dictionary = _cast(Vector3(at.x, high + 3.2, at.z), Vector3(at.x, high - 1.0, at.z))
	# Stones, fences, carts and roofs are no place to stand.
	if hit.is_empty() or absf(hit.position.y - high) > 0.35:
		return Vector3.INF
	return hit.position + Vector3.UP * 0.05


func is_free(from: Vector3, to: Vector3) -> bool:
	var aside: Vector3 = (to - from).cross(Vector3.UP).normalized() * half
	for up: float in [0.9, 1.7]:
		for side: float in ([-1.0, 1.0] if half > 0.0 else [0.0]):
			var by: Vector3 = aside * side + Vector3.UP * up
			if not _cast(from + by, to + by).is_empty():
				return false
	return true


func _has_room(spot: Vector3) -> bool:
	if room <= 0.0:
		return true
	for i: int in 6:
		var next: Vector3 = ground(spot + Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0)) * room)
		if next == Vector3.INF or absf(next.y - spot.y) > room * 0.5:
			return false
	return true


func is_seen(camera: Camera3D, spot: Vector3) -> bool:
	var chest: Vector3 = spot + Vector3.UP * 1.4
	if not camera.is_position_in_frustum(chest):
		return false
	return _cast(camera.global_position, chest).is_empty()


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	_query.from = from
	_query.to = to
	return _player.get_world_3d().direct_space_state.intersect_ray(_query)
