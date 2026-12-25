class_name HorseSense
extends RefCounted
## The eyes of the horse on the levels playful and middle: it jumps over what
## is low, leaps over brooks and ditches, stops only at a cliff, and finds a way
## round what is high. It never says no.

## Directions it tries when something stands in the way, radians to the left.
const TRIES: Array[float] = [0.45, -0.45, 0.9, -0.9, 1.5, -1.5]
const STEP: float = 0.8
const SAMPLES: int = 14

## Speed at which it can still stop.
var safe: float = INF
## Side on which there is room: 1 left, -1 right, 0 = the way is free.
var aside: float = 0.0

var _horse: Horse
var _side: float = 1.0


func _init(horse: Horse) -> void:
	_horse = horse


func look() -> void:
	safe = INF
	aside = 0.0
	if _horse.flying:
		return
	_look_for_walls()
	if not _horse.flying and not _horse.swimming:
		_look_at_ground()


func _look_for_walls() -> void:
	var from: Vector3 = _horse.global_position
	var ahead: Vector3 = -_horse.global_basis.z
	# Along the ground: uphill a level look would only meet the slope.
	var along: Vector3 = (ahead + Vector3.UP * tan(_horse.slope())).normalized()
	var far: float = 2.0 + _horse.speed * 0.5 + Horse.CHEST
	var low: Dictionary = _steep(from + Vector3.UP * 0.45, along * far)
	var high: Dictionary = _steep(from + Vector3.UP * 1.35, along * far)
	var kerb: Dictionary = _steep(from + Vector3.UP * 0.20, along * (Horse.CHEST + 0.25 + _horse.speed * 0.03))
	if low.is_empty() and high.is_empty():
		if not kerb.is_empty() and _horse.speed > 0.3:
			_horse.step_up(_horse.top_of(kerb.position, ahead))
		return
	var clear: float = INF
	for hit: Dictionary in [low, high]:
		if not hit.is_empty():
			clear = minf(clear, from.distance_to(hit.position) - Horse.CHEST)
	# The low glance may go through below the rail of a fence.
	var bar: Dictionary = low if not low.is_empty() else high
	if not bar.is_empty():
		var top: float = _horse.top_of(bar.position, ahead)
		var over: float = _horse.highest_jump + 0.35
		if top > 0.05 and top <= _horse.highest_jump and _steep(from + Vector3.UP * over, along * far).is_empty():
			if clear < 0.7 + _horse.speed * 0.16 and _horse.wish > 1.0:
				_horse.leap(top, maxf(_horse.speed, 5.0))
			return
	safe = sqrt(maxf(2.0 * _horse.haul * 0.8 * (clear - 0.25), 0.0))
	# First on the side it already took: between trunks it would swing to and fro.
	for turn: float in TRIES:
		var way: Vector3 = along.rotated(Vector3.UP, turn * _side)
		var wide: Vector3 = way.cross(Vector3.UP).normalized() * 0.4
		if _steep(from + Vector3.UP * 0.9 + wide, way * 3.8).is_empty() and _steep(from + Vector3.UP * 0.9 - wide, way * 3.8).is_empty():
			aside = signf(turn) * _side
			_side = aside
			return


## Brooks, ditches, cliffs.
func _look_at_ground() -> void:
	var from: Vector3 = _horse.global_position
	var ahead: Vector3 = -_horse.global_basis.z
	var shape: TerrainShape = TerrainShape.shared()
	var before: float = from.y
	var edge: float = -1.0
	var brink: float = 0.0
	var deep: bool = false
	var last: float = Horse.CHEST + 2.0 + _horse.speed * 0.7
	for i: int in SAMPLES:
		var way: float = Horse.CHEST * 0.6 + i * STEP
		if edge < 0.0 and way > last:
			return
		var at: Vector3 = from + ahead * way
		var hit: Dictionary = _horse.ray(Vector3(at.x, before + 2.4, at.z), Vector3.DOWN * 12.0)
		var ground: float = hit.position.y if not hit.is_empty() else before - 12.0
		var water: float = shape.water_level_at(at.x, at.z) - ground
		if edge < 0.0:
			if ground < before - _horse.deepest_drop or water > 0.55:
				edge = way
				brink = before
				deep = ground < before - _horse.deepest_drop
			else:
				before = ground
		elif water < 0.3 and absf(ground - brink) < 1.6:
			# Firm ground again on the other side.
			if _horse.speed > 4.0 and edge - Horse.CHEST < 0.5 + _horse.speed * 0.06:
				_horse.leap_across(way - edge)
			return
	if deep:
		safe = minf(safe, sqrt(maxf(2.0 * _horse.haul * 0.7 * (edge - Horse.CHEST - 0.6), 0.0)))


func _steep(from: Vector3, way: Vector3) -> Dictionary:
	var hit: Dictionary = _horse.ray(from, way)
	return hit if not hit.is_empty() and hit.normal.y < 0.58 else {}
