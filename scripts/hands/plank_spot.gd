class_name PlankSpot
extends RefCounted
## Where a plank comes to lie when somebody lets it down straight ahead: one end
## at the feet, the other on the first thing that carries it. Bridge or ramp.

## Steeper than this nobody could walk on it, degrees up and down.
const UP: float = 36.0
const DOWN: float = 24.0
## Metres between two looks along the plank.
const EVERY: float = 0.25
## Carried nearer than at this share of its length it would tip over.
const CARRIED_FROM: float = 0.45

## Middle of its lower side, its length along z.
var place: Transform3D


## Null = nothing carries it there, or it is too steep.
static func find(player: Player, ahead: Vector3, long: float) -> PlankSpot:
	ahead = (ahead * Vector3(1, 0, 1)).normalized()
	var feet: Vector3 = player.global_position
	var foot: Vector3 = _top(player, feet + ahead * 0.35, 0.4, 0.4)
	if foot == Vector3.INF:
		foot = feet
	var steepest: float = -INF
	var carried_at: float = 0.0
	var out: float = 0.6
	while out <= long:
		var at: Vector3 = _top(player, foot + ahead * out, out * tan(deg_to_rad(UP)) + 0.5, long)
		if at != Vector3.INF and (at.y - foot.y) / out > steepest:
			steepest = (at.y - foot.y) / out
			carried_at = out
		out += EVERY
	# On level ground everything carries it.
	if carried_at < long * CARRIED_FROM and absf(steepest) > 0.02 or steepest > tan(deg_to_rad(UP)) or steepest < -tan(deg_to_rad(DOWN)):
		return null
	var way: Vector3 = (ahead + Vector3.UP * steepest).normalized()
	# Nothing may be in the way above it: a wall that begins higher, a ceiling.
	var query := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.35, foot + way * long + Vector3.UP * 0.35, player.collision_mask, [player.get_rid()])
	if not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return null
	var spot := PlankSpot.new()
	spot.place = Transform3D(Basis.looking_at(way, Vector3.UP), foot + way * long * 0.5 + Vector3.UP * 0.01)
	return spot


## The surface at a point, looked for from so far above to so far below.
static func _top(player: Player, at: Vector3, above: float, below: float) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * above, at + Vector3.DOWN * below, player.collision_mask, [player.get_rid()])
	var seen: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	return seen.position if not seen.is_empty() else Vector3.INF
