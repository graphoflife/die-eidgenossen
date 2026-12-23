class_name EchoFinder
extends RefCounted
## Looks for what throws sound back: steep rock in the land, as far as one can
## hear, and the walls of buildings close by. Works on every place, because it
## only asks TerrainShape for heights. A few directions per frame.

const SOUND_SPEED: float = 343.0
const DIRECTIONS: int = 48
const PER_FRAME: int = 4
## Closer walls belong to the sound itself and are not heard as an echo, metres.
const NEAREST: float = 22.0
const FURTHEST: float = 1500.0
const WALLS_UNTIL: float = 220.0
const EAR: float = 1.6
## Slopes throw back from the first angle on, and well from the second, degrees.
const STEEP_FROM: float = 34.0
const STEEP_FULL: float = 62.0
## Echoes closer together than this melt into one, metres of distance.
const APART: float = 26.0
const MOST: int = 5
const WEAKEST: float = 0.05

## Each: at (Vector3), distance, delay (s), gain (dB, below 0), bright (Hz).
var echoes: Array[Dictionary] = []
var done: bool = false

## The land that answers; the current place if nothing else is said.
var shape: TerrainShape

var _from := Vector3.ZERO
var _next: int = 0
## [distance, strength, place] of every spot that throws something back.
var _spots: Array[Array] = []
var _query := PhysicsRayQueryParameters3D.new()


func begin(from: Vector3, without: Array[RID] = []) -> void:
	_from = from + Vector3.UP * EAR
	_next = 0
	_spots.clear()
	if shape == null:
		shape = TerrainShape.shared()
	_query.exclude = without
	done = false


func advance(space: PhysicsDirectSpaceState3D) -> void:
	for i: int in PER_FRAME:
		if _next >= DIRECTIONS:
			_choose()
			done = true
			return
		_look(TAU * _next / DIRECTIONS, space)
		_next += 1


func _look(angle: float, space: PhysicsDirectSpaceState3D) -> void:
	var way := Vector3(cos(angle), 0.0, sin(angle))
	var free: float = _look_for_wall(way, space)
	var distance: float = 8.0
	var skyline: float = -1.5
	var before: float = _height(way, distance)
	while distance < free:
		var step: float = clampf(distance * 0.05, 5.0, 26.0)
		var here: float = _height(way, distance + step)
		var high: float = atan((here - _from.y) / (distance + step))
		if high > skyline:
			var steep: float = smoothstep(STEEP_FROM, STEEP_FULL, rad_to_deg(atan((here - before) / step)))
			if steep > 0.0 and distance > NEAREST:
				var at: Vector3 = _from + way * (distance + step * 0.5)
				at.y = (here + before) * 0.5
				# Trees swallow most of it.
				var bare: float = 1.0 - 0.75 * shape.forest_at(at.x, at.z, at.y)
				_spots.append([_from.distance_to(at), minf(high - maxf(skyline, -0.3), 0.6) * steep * bare, at])
			skyline = high
		before = here
		distance += step


## The stored grid ends at the edge of the place; beyond it the formula goes on.
func _height(way: Vector3, distance: float) -> float:
	var x: float = _from.x + way.x * distance
	var z: float = _from.z + way.z * distance
	return shape.height_at(x, z) if maxf(absf(x), absf(z)) < TerrainShape.HALF - 1.0 else shape.compute_height(x, z)


## A wall answers only if it faces the player. Returns how far one can hear.
func _look_for_wall(way: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	_query.from = _from
	_query.to = _from + way * WALLS_UNTIL
	var hit: Dictionary = space.intersect_ray(_query)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.4:
		return FURTHEST
	var facing: float = -way.dot(hit.normal)
	var distance: float = _from.distance_to(hit.position)
	if facing > 0.93 and distance * facing > NEAREST:
		_spots.append([distance * facing, 0.30, hit.position])
	return distance


## The strongest spots first; what lies near one of them belongs to it.
func _choose() -> void:
	echoes.clear()
	var bins: Dictionary = {}
	for spot: Array in _spots:
		var bin: int = int(float(spot[0]) / APART)
		if not bins.has(bin):
			bins[bin] = [0.0, 0.0, Vector3.ZERO]
		var sum: Array = bins[bin]
		sum[0] += spot[1]
		sum[1] += spot[0] * spot[1]
		sum[2] += spot[2] * spot[1]
	var order: Array = bins.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return bins[a][0] > bins[b][0])
	var taken: Array[int] = []
	for bin: int in order:
		var strength: float = bins[bin][0]
		if strength < WEAKEST or echoes.size() >= MOST:
			break
		if taken.has(bin - 1) or taken.has(bin + 1):
			continue
		taken.append(bin)
		_add(bins[bin][1] / strength, bins[bin][2] / strength, strength)
	echoes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.delay < b.delay)


func _add(distance: float, at: Vector3, strength: float) -> void:
	echoes.append({at = at, distance = distance, delay = 2.0 * distance / SOUND_SPEED,
		# Gentler than in nature, where only a very quiet valley lets one hear it.
		gain = -7.0 - 4.0 * log(maxf(distance, 50.0) / 50.0) / log(2.0) + 4.3 * log(clampf(strength, 0.05, 1.0)),
		bright = 700.0 + 5200.0 * exp(-distance / 420.0)})
