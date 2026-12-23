class_name SeatFinder
extends RefCounted
## Finds a place to sit: a made seat close by, else a stone, log or wall of the
## right height, else the ground.

## A made seat is offered from so far away, metres.
const REACH: float = 1.5
const LOWEST: float = 0.26
const HIGHEST: float = 0.66
## The hips rest so far behind the feet.
const BACK: float = 0.47
const GROUND_BACK: float = 0.36
## Steeper ground is not for sitting, height per metre.
const STEEPEST: float = 0.62


class Place:
	## Where the feet stand, where the body looks (level), height of the seat above them.
	var foot := Vector3.ZERO
	var view := Vector3.FORWARD
	var height: float = 0.0
	var back: float = BACK
	var kind: StringName = &"ground"
	## Way round the seat for someone who comes from behind.
	var around := PackedVector3Array()
	var fire: Node3D


var _player: Player
var _query := PhysicsRayQueryParameters3D.new()


func _init(player: Player) -> void:
	_player = player
	_query.exclude = [player.get_rid()]
	_query.collision_mask = player.collision_mask


## The nearest made seat within reach, or null.
func made_seat() -> Place:
	var here: Vector3 = _player.global_position
	var nearest: RestSeat = null
	var least: float = REACH
	for seat: RestSeat in _player.get_tree().get_nodes_in_group(RestSeat.GROUP):
		if absf(seat.global_position.x - here.x) > 6.0 or absf(seat.global_position.z - here.z) > 6.0 or absf(seat.global_position.y - here.y) > 1.0:
			continue
		var local: Vector3 = seat.to_local(here)
		var far: float = Vector2(maxf(absf(local.x) - seat.width * 0.5, 0.0), local.z).length()
		if far < least:
			least = far
			nearest = seat
	return _on(nearest) if nearest != null else null


func _on(seat: RestSeat) -> Place:
	var here: Vector3 = seat.to_local(_player.global_position)
	var half: float = maxf(seat.width * 0.5 - 0.32, 0.0)
	var x: float = clampf(here.x, -half, half)
	var place := Place.new()
	place.kind = &"seat"
	place.view = seat.global_basis.z
	place.view.y = 0.0
	place.view = place.view.normalized()
	place.fire = seat.fire
	place.foot = ground_below(seat.to_global(Vector3(x, 0, seat.hips_ahead + BACK)), 1.2)
	place.height = clampf(seat.global_position.y + seat.height - place.foot.y, 0.05, 0.75)
	if here.z < seat.hips_ahead + 0.30:
		var side: float = signf(here.x) if absf(here.x) > 0.05 else 1.0
		var beside: float = side * (seat.width * 0.5 + 0.55)
		if here.z < 0.0 and absf(here.x) < seat.width * 0.5 + 0.4:
			place.around.append(seat.to_global(Vector3(beside, 0, minf(here.z, -0.5))))
		place.around.append(seat.to_global(Vector3(beside, 0, seat.hips_ahead + BACK)))
	return place


## A stone, a log, a low wall around the player, else the ground here. Null = not here.
func any_place(view: Vector3) -> Place:
	var best: Place = null
	var worst: float = INF
	for k: int in 12:
		var way: Vector3 = view.rotated(Vector3.UP, TAU * k / 12.0)
		var place: Place = _ledge(way)
		if place == null:
			continue
		# As little turning as possible, and close by.
		var cost: float = place.foot.distance_to(_player.global_position) + 0.15 * absf(place.view.signed_angle_to(view, Vector3.UP))
		if cost < worst:
			worst = cost
			best = place
	return best if best != null else _ground(view)


## Something flat to sit on in this direction? Then one looks away from it.
func _ledge(way: Vector3) -> Place:
	var here: Vector3 = _player.global_position
	for far: float in [0.45, 0.62, 0.80, 1.0]:
		var top: Dictionary = _ray(here + way * far + Vector3.UP * 1.1, here + way * far + Vector3.UP * LOWEST)
		if top.is_empty() or top.normal.y < 0.88 or top.position.y - here.y > HIGHEST or not top.collider is StaticBody3D:
			continue
		var edge: Vector3 = top.position
		var room: bool = true
		for spot: Vector3 in [edge + way * 0.13, edge + way.cross(Vector3.UP) * 0.16, edge - way.cross(Vector3.UP) * 0.16]:
			var beside: Dictionary = _ray(spot + Vector3.UP * 0.30, spot - Vector3.UP * 0.10)
			room = room and not beside.is_empty() and absf(beside.position.y - edge.y) < 0.09
		if not room or not _ray(edge + Vector3.UP * 0.12, edge + Vector3.UP * 1.0).is_empty():
			continue
		var place := Place.new()
		place.kind = &"ledge"
		place.view = -way
		place.foot = ground_below(edge + way * 0.05 - way * BACK, 0.7)
		place.height = edge.y - place.foot.y
		if place.height > LOWEST and place.height < HIGHEST and _stands_free(place.foot):
			return place
	return null


func _ground(view: Vector3) -> Place:
	var here: Vector3 = _player.global_position
	var shape: TerrainShape = TerrainShape.shared()
	if shape.water_depth_at(here.x, here.z) > 0.03 and here.y < shape.water_level_at(here.x, here.z) + 0.05:
		return null
	var place := Place.new()
	place.back = GROUND_BACK
	place.foot = here
	place.view = view
	# On a slope one looks downhill.
	var up: Vector3 = _player.get_floor_normal() if _player.is_on_floor() else Vector3.UP
	var down := Vector3(up.x, 0, up.z)
	if down.length() > 0.12:
		place.view = down.normalized()
	if down.length() / maxf(up.y, 0.1) > STEEPEST:
		return null
	var behind: Vector3 = here - place.view * GROUND_BACK
	if not _ray(here + Vector3.UP * 0.5, behind - place.view * 0.25 + Vector3.UP * 0.5).is_empty():
		place.view = -place.view if down.length() <= 0.12 else place.view
		behind = here - place.view * GROUND_BACK
	place.height = clampf(ground_below(behind, 0.6).y - here.y, -0.05, 0.22) + 0.045
	return place


func _stands_free(foot: Vector3) -> bool:
	var probe := Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.12)
	return absf(foot.y - _player.global_position.y) < 0.3 and not _player.test_move(probe, Vector3.UP * 0.01)


func ground_below(at: Vector3, reach: float) -> Vector3:
	var hit: Dictionary = _ray(at + Vector3.UP * reach, at - Vector3.UP * reach)
	return hit.position if not hit.is_empty() else TerrainShape.shared().on_ground(Vector2(at.x, at.z))


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	_query.from = from
	_query.to = to
	return _player.get_world_3d().direct_space_state.intersect_ray(_query)
