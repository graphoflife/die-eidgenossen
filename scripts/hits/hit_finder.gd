class_name HitFinder
extends RefCounted
## Finds what a swing or an arrow meets: bodies of the physics and the spots of
## crowds, see Hit.

## Rays that look for a wall in front of the chest, radians aside.
const FAN: Array[float] = [0.0, -0.35, 0.35]


## Everything in front of somebody, nearest first. half_angle: radians to each side.
static func in_front(who: Node3D, chest: Vector3, ahead: Vector3, reach: float, half_angle: float, without: Array[RID] = []) -> Array[Hit]:
	var found: Array[Hit] = []
	var seen: Dictionary = {}
	for spot: HitSpot in spots(who, chest, reach):
		var meets: Vector3 = spot.closest(chest + ahead * 0.4)
		var to: Vector3 = (spot.foot - chest) * Vector3(1, 0, 1)
		if spot.thing == who or to.length() - spot.radius > reach:
			continue
		if to.length() > spot.radius + 0.25 and absf(angle_difference(atan2(ahead.x, ahead.z), atan2(to.x, to.z))) > half_angle + asin(minf(spot.radius / to.length(), 1.0)):
			continue
		if absf(clampf(chest.y, spot.foot.y, spot.foot.y + spot.height) - chest.y) > 1.5 or wall_between(who, chest, meets, spot.thing, without):
			continue
		var hit := Hit.new()
		hit.at = meets
		hit.key = spot.key
		hit.set_meta(&"thing", spot.thing)
		seen[Hit.answers(spot.thing)] = true
		found.append(hit)
	var ball := SphereShape3D.new()
	ball.radius = reach * 0.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = chest + ahead * reach * 0.5
	query.exclude = without
	for one: Dictionary in who.get_world_3d().direct_space_state.intersect_shape(query, 24):
		var body: Object = one.collider
		var answers: Object = Hit.answers(body)
		if answers == null or seen.has(answers) or answers == who:
			continue
		seen[answers] = true
		var hit := Hit.new()
		hit.at = _touches(who, chest, ahead, reach, body, without)
		hit.set_meta(&"thing", body)
		found.append(hit)
	found.sort_custom(func(a: Hit, b: Hit) -> bool: return a.at.distance_squared_to(chest) < b.at.distance_squared_to(chest))
	if found.is_empty():
		var wall: Hit = _wall(who, chest, ahead, reach, without)
		if wall != null:
			found.append(wall)
	return found


## The thing that was found.
static func thing(hit: Hit) -> Object:
	return hit.get_meta(&"thing", null)


static func spots(who: Node3D, at: Vector3, reach: float) -> Array[HitSpot]:
	var all: Array[HitSpot] = []
	for one: Node in who.get_tree().get_nodes_in_group(Hit.GROUP):
		all.append_array(one.call(&"hit_spots", at, reach))
	return all


## The first of the crowds that a short way touches, null = none.
static func on_the_way(who: Node3D, from: Vector3, to: Vector3, wide: float, without: Object = null) -> Hit:
	var best: Hit = null
	var least: float = INF
	var middle: Vector3 = (from + to) * 0.5
	for spot: HitSpot in spots(who, middle, from.distance_to(to) * 0.5 + 1.5):
		if spot.thing == without:
			continue
		var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to, spot.foot + Vector3.UP * spot.radius * 0.5, spot.foot + Vector3.UP * maxf(spot.height - spot.radius * 0.5, 0.1))
		if pair[0].distance_to(pair[1]) < spot.radius + wide and pair[0].distance_to(from) < least:
			least = pair[0].distance_to(from)
			best = Hit.new()
			best.at = pair[0]
			best.key = spot.key
			best.set_meta(&"thing", spot.thing)
	return best


static func _ray(who: Node3D, from: Vector3, to: Vector3, without: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = without
	return who.get_world_3d().direct_space_state.intersect_ray(query)


## Nobody is hit through a wall; bodies that answer are no wall.
static func wall_between(who: Node3D, chest: Vector3, meets: Vector3, goal: Object, without: Array[RID]) -> bool:
	var seen: Dictionary = _ray(who, chest, meets, without)
	if seen.is_empty():
		return false
	var answers: Object = Hit.answers(seen.collider)
	return answers == null and seen.collider != goal and (seen.position as Vector3).distance_to(meets) > 0.25


static func _touches(who: Node3D, chest: Vector3, ahead: Vector3, reach: float, body: Object, without: Array[RID]) -> Vector3:
	var node := body as Node3D
	for goal: Vector3 in [chest + ahead * reach, Vector3(node.global_position.x, chest.y, node.global_position.z), node.global_position]:
		var seen: Dictionary = _ray(who, chest, goal, without)
		if not seen.is_empty() and seen.collider == body:
			return seen.position
	return chest + ahead * reach * 0.7


static func _wall(who: Node3D, chest: Vector3, ahead: Vector3, reach: float, without: Array[RID]) -> Hit:
	for turn: float in FAN:
		for down: float in [0.0, -0.35]:
			var seen: Dictionary = _ray(who, chest, chest + (ahead.rotated(Vector3.UP, turn) + Vector3.UP * down).normalized() * reach, without)
			if not seen.is_empty():
				var hit := Hit.new()
				hit.at = seen.position
				hit.out = seen.normal
				hit.set_meta(&"thing", seen.collider)
				return hit
	return null
