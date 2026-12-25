class_name CheckBumps
extends RefCounted
## Collision where nothing is seen, and things one walks through.

const WAYS: int = 8
## Twigs, stakes and washing need not hold anybody: a thing counts from this width on.
const WIDE: float = 0.3
## A thing that sticks out of something solid by less than the player's body is wide
## cannot be walked through: ivy, a shelf, a drain.
const BODY: float = 0.3

var _check: Node


func _init(check: Node) -> void:
	_check = check


func run(area: Rect2) -> void:
	var shape: TerrainShape = _check.shape()
	var asked: int = 0
	for row: int in int(area.size.y / _check.grid):
		for column: int in int(area.size.x / _check.grid):
			var at: Vector2 = area.position + Vector2(column + 0.5, row + 0.5) * _check.grid
			if shape.town_distance(at.x, at.y) > _check.town_reach or _check.is_wet(at):
				continue
			var foot: Vector3 = shape.on_ground(at)
			# Where paving lies above the land, one stands on the paving.
			var floor_hit: Dictionary = _check.ray(foot + Vector3.UP * 2.0, foot, false)
			if not floor_hit.is_empty() and floor_hit.normal.y > 0.7:
				foot = floor_hit.position
			if _check.is_inside(foot + Vector3.UP * 0.6):
				continue
			asked += 1
			for i: int in WAYS:
				var way: Vector2 = Vector2.from_angle((i + 0.5 * (row % 2)) * TAU / WAYS)
				_look(foot, Vector3(way.x, 0, way.y))
	print("looked around from %d places" % asked)


func _look(foot: Vector3, way: Vector3) -> void:
	var solid: Dictionary = {}
	for high: float in [0.55, 1.1]:
		var from: Vector3 = foot + Vector3.UP * high
		solid = _check.ray(from, from + way * _check.look, false)
		if not solid.is_empty():
			break
	if not solid.is_empty() and not solid.collider is QuarryBody:
		var maker: String = VisibleCopy.owner_of(solid.collider)
		var level: float = (solid.normal as Vector3).y
		if not maker in ["terrain", "forest", "rocks", "planted_trees", "trees and rocks"] and level < 0.5 and not _is_seen_near(foot, way, solid):
			_check.found().add("invisible wall", maker, solid.position)
	# The other way round: seen at two heights, but nothing holds.
	var hits: Array[Dictionary] = []
	for high: float in [0.6, 1.15]:
		var from: Vector3 = foot + Vector3.UP * high
		var seen: Dictionary = _check.ray(from, from + way * _check.look, true)
		if seen.is_empty():
			return
		var near: float = _flat(seen, foot)
		var held: Dictionary = _check.ray(from, from + way * (near + _check.apart * 2.0), false)
		if not held.is_empty() and absf(((held.position as Vector3) - (seen.position as Vector3)).dot(seen.normal)) < _check.apart:
			return
		if not held.is_empty() and _flat(held, foot) < near:
			return
		hits.append(seen)
	if _is_thin(foot, way, hits[0]) or _check.is_solid_near(hits[0].position, BODY):
		return
	_check.found().add("one walks through", VisibleCopy.owner_of(hits[0].collider), hits[0].position)


func _is_thin(foot: Vector3, way: Vector3, seen: Dictionary) -> bool:
	var side: Vector3 = way.cross(Vector3.UP) * WIDE * 0.5
	for high: float in [0.6, 1.15]:
		var held: int = 0
		for shift: Vector3 in [side, -side]:
			var from: Vector3 = foot + Vector3.UP * high + shift
			var hit: Dictionary = _check.ray(from, from + way * _check.look, true)
			held += int(not hit.is_empty() and absf(_flat(hit, foot) - _flat(seen, foot)) < 0.5)
		if held == 0:
			return true
	return false


func _is_seen_near(foot: Vector3, way: Vector3, solid: Dictionary) -> bool:
	var spot: Vector3 = solid.position
	var side: Vector3 = way.cross(Vector3.UP) * 0.12
	for high: float in _check.HEIGHTS:
		for shift: Vector3 in [Vector3.ZERO, side, -side]:
			var from := Vector3(foot.x, foot.y + high, foot.z) + shift
			var seen: Dictionary = _check.ray(from, from + way * (_check.look + 1.0), true)
			if not seen.is_empty() and absf(((seen.position as Vector3) - spot).dot(solid.normal)) < _check.apart:
				return true
			if not seen.is_empty() and _flat(seen, foot) < _flat(solid, foot):
				return true
	return false


func _flat(hit: Dictionary, foot: Vector3) -> float:
	return Vector2(hit.position.x - foot.x, hit.position.z - foot.z).length()
