class_name Surroundings
extends RefCounted
## What all animals know about the world in this frame: the viewer, the
## traveller, open ground. Weather and time are only read, never kept.

## Bigger jumps of the viewer than this count as an arrival, metres.
const ARRIVAL: float = 45.0
## After standing still this long, animals have grown used to the traveller.
const USED_TO: float = 9.0
## So long they still run from the place of a noise, seconds.
const REMEMBERED: float = 5.0
## A longer picture counts only this much, seconds.
const LISTENS: float = 0.1
## Half the width a wall must have for a cat or a lizard, metres.
const LEDGE_WIDTH: float = 0.11

var shape: TerrainShape = TerrainShape.shared()
var eye := Vector3.ZERO
## Where the viewer looks, level.
var ahead := Vector3.FORWARD
var person := Vector3.ZERO
var person_speed: float = 0.0
## Seconds the traveller has stood still.
var stillness: float = 0.0
## True for one moment after the scene starts or the viewer jumps.
var arrived: bool = true

## A loud noise that frightens animals: its place, its reach in metres, and
## until when on _clock.
static var _noise_at := Vector3.ZERO
static var _noise_reach: float = 0.0
static var _noise_until: float = 0.0
## Seconds in which animals could listen. Not the clock on the wall: on a slow computer a
## bang would be over before those further away have had their turn.
static var _clock: float = 10.0
static var _counted: int = -1
## A bang: the same for the tame as for the shy.
static var _is_bang: bool = false

var _world: World3D
var _view: Array[Plane] = []
var _traveller: Node3D
var _query := PhysicsRayQueryParameters3D.new()
var _since_arrival: float = -1.0


func update(from: Node3D, delta: float) -> bool:
	var camera: Camera3D = from.get_viewport().get_camera_3d()
	if camera == null or delta <= 0.0:
		return false
	if _counted != Engine.get_process_frames():
		_counted = Engine.get_process_frames()
		_clock += minf(delta, LISTENS)
	_world = from.get_world_3d()
	if not is_instance_valid(_traveller):
		_traveller = from.get_tree().get_first_node_in_group(&"player")
		if _traveller is CollisionObject3D:
			_query.exclude = [(_traveller as CollisionObject3D).get_rid()]
	var before: Vector3 = eye
	eye = camera.global_position
	_view = camera.get_frustum()
	var look: Vector3 = -camera.global_basis.z
	ahead = Vector3(look.x, 0.0, look.z).normalized() if absf(look.x) + absf(look.z) > 0.01 else ahead
	# The solid world needs a moment before rays can hit it.
	arrived = false
	if before.distance_to(eye) > ARRIVAL or _since_arrival < 0.0:
		_since_arrival = 0.0
	if _since_arrival < 0.15:
		_since_arrival += delta
		arrived = _since_arrival >= 0.15
	_watch_traveller(delta)
	return _since_arrival >= 0.15


## Everything starts anew, as after a journey.
func arrive_again() -> void:
	_since_arrival = -1.0


func _watch_traveller(delta: float) -> void:
	if _traveller == null:
		person = eye
		return
	var there: Vector3 = _traveller.global_position
	person_speed = lerpf(person_speed, minf(there.distance_to(person) / delta, 8.0), 1.0 - exp(-8.0 * delta))
	person = there
	stillness = stillness + delta if person_speed < 0.3 else 0.0


## Does the traveller come too close? Running frightens from further away,
## standing still makes one part of the landscape.
func danger(at: Vector3, shyness: float) -> bool:
	var reach: float = shyness * lerpf(1.0, 0.35, clampf(stillness / USED_TO, 0.0, 1.0))
	if person_speed > 3.6:
		reach *= 1.6
	if _noise_until > _clock and at.distance_to(_noise_at) < _noise_reach * (1.0 if _is_bang else clampf(shyness / 5.0, 0.3, 1.0)):
		return true
	return at.distance_squared_to(person) < reach * reach


## What an animal here runs away from: a noise just now, else the traveller.
func threat(at: Vector3) -> Vector3:
	return _noise_at if _noise_until + REMEMBERED > _clock and at.distance_to(_noise_at) < _noise_reach else person


## A whistle, a shot: everything shy within reach takes fright.
static func make_noise(at: Vector3, reach: float, seconds: float = 0.5) -> void:
	# One noise at a time is remembered: a cry must not drown a bang.
	if _is_bang and _noise_until > _clock and reach < _noise_reach:
		return
	_noise_at = at
	_noise_reach = reach
	_noise_until = _clock + seconds
	_is_bang = false


## Powder bursts: even cows and goats run away from it, see bang_near.
static func make_bang(at: Vector3, reach: float, seconds: float = 1.0) -> void:
	_is_bang = false
	make_noise(at, reach, seconds)
	_is_bang = true


## Where it banged just now, if it was near; INF = nothing.
static func bang_near(at: Vector3) -> Vector3:
	return _noise_at if _is_bang and _noise_until > _clock and at.distance_to(_noise_at) < _noise_reach else Vector3.INF


func out_of_view(at: Vector3, radius: float) -> bool:
	for plane: Plane in _view:
		if plane.distance_to(at) > radius:
			return true
	return false


## Can the viewer not see this spot now?
func hidden(at: Vector3, radius: float = 1.0) -> bool:
	return out_of_view(at, radius) or not is_open(eye, at + Vector3.UP * 0.3)


## No wall, roof, trunk or ground between two points?
func is_open(from: Vector3, to: Vector3) -> bool:
	_query.from = from
	_query.to = to
	return _world.direct_space_state.intersect_ray(_query).is_empty()


## The same for a walker: free for its feet and its back, and for both sides
## of its body. half: half its width, metres.
func is_way_open(from: Vector3, to: Vector3, half: float, low: float, high: float) -> bool:
	var aside: Vector3 = (to - from).cross(Vector3.UP).normalized() * half
	for up: float in ([low, high] if high > low else [low]):
		for side: float in [-1.0, 1.0]:
			if not is_open(from + aside * side + Vector3.UP * up, to + aside * side + Vector3.UP * up):
				return false
	return true


## Height of the water surface from the stored grid: many times cheaper than
## the formula. On dry land it lies below the ground.
func water_level(x: float, z: float) -> float:
	var ix: int = clampi(roundi((x + TerrainShape.HALF) / TerrainShape.STEP), 0, TerrainShape.RES - 1)
	var iz: int = clampi(roundi((z + TerrainShape.HALF) / TerrainShape.STEP), 0, TerrainShape.RES - 1)
	return shape._water_levels[iz * TerrainShape.RES + ix]


func water_depth(x: float, z: float) -> float:
	return maxf(water_level(x, z) - shape.height_at(x, z), 0.0)


## The first solid thing between two points: position and normal, or empty.
func hit(from: Vector3, to: Vector3) -> Dictionary:
	_query.from = from
	_query.to = to
	return _world.direct_space_state.intersect_ray(_query)


## Flat top of a wall, a bench, a stone or a stack of wood near a place, big
## enough to lie on. half_length: free room to both sides, along its yaw.
## Returns (x, height, z) and the yaw, or an empty array.
func ledge_near(middle: Vector3, reach: float, half_length: float, lowest: float, highest: float) -> Array:
	var spot: Vector3 = around(middle, 0.0, reach)
	var top: Dictionary = hit(spot + Vector3.UP * (highest + 0.5), spot + Vector3.UP * lowest)
	if top.is_empty() or top.normal.y < 0.94 or top.position.y - spot.y > highest or not is_open(top.position + Vector3.UP * 4.0, top.position + Vector3.UP * 0.1):
		return []
	# Other animals are no walls, and the top of a fence is no bed.
	if top.collider is AnimatableBody3D:
		return []
	for i: int in 6:
		var yaw: float = PI * i / 6.0
		var level: bool = true
		for way: Vector2 in [Vector2(half_length, 0.0), Vector2(-half_length, 0.0), Vector2(0.0, LEDGE_WIDTH), Vector2(0.0, -LEDGE_WIDTH)]:
			var along: Vector3 = Vector3(sin(yaw), 0, cos(yaw)) * way.x + Vector3(cos(yaw), 0, -sin(yaw)) * way.y
			var end: Dictionary = hit(top.position + along + Vector3.UP * 0.3, top.position + along - Vector3.UP * 0.08)
			level = level and not end.is_empty() and end.normal.y > 0.94 and absf(end.position.y - top.position.y) < 0.03
		if level:
			return [top.position, yaw + (PI if randf() < 0.5 else 0.0)]
	return []


func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, shape.height_at(x, z), z)


## Free ground under the open sky: no roof above, not inside a wall.
func is_outside(at: Vector3) -> bool:
	return is_open(at + Vector3.UP * 26.0, at + Vector3.UP * 0.12)


func is_inside_land(x: float, z: float) -> bool:
	return maxf(absf(x), absf(z)) < TerrainShape.HALF - 8.0


## Lake, not running river.
func still_water(x: float, z: float) -> bool:
	return is_lake(shape, x, z)


static func is_lake(land: TerrainShape, x: float, z: float) -> bool:
	return x > -90.0 if land is LucerneShape else land.is_still_water(x, z)


## Random spot in a ring around a point, on the ground.
func around(middle: Vector3, nearest: float, furthest: float) -> Vector3:
	var angle: float = randf() * TAU
	var away: float = lerpf(nearest, furthest, sqrt(randf()))
	return on_ground(middle.x + cos(angle) * away, middle.z + sin(angle) * away)


## The same, but only in front of the viewer.
func in_front(nearest: float, furthest: float) -> Vector3:
	var out: Vector3 = ahead.rotated(Vector3.UP, randf_range(-0.55, 0.55)) * randf_range(nearest, furthest)
	return on_ground(eye.x + out.x, eye.z + out.z)
