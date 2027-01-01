class_name CameraWay
extends RefCounted
## Feels the way from the player back to the camera. Walls, rock and ground stop it; thin things like
## trunks and posts let it pass, or it would jump to and fro at every tree of a wood.

## Trunks, posts and people up to this radius are thin, metres.
const THIN: float = 0.6
## A beam or post with a square end up to this half width.
const THIN_BEAM: float = 0.2
## The camera keeps so far from a wall, metres.
const ROOM: float = 0.2
## Feelers to both sides of the arm: degrees, and how much of what they feel counts.
const FEELERS: Array[Vector2] = [Vector2(9.0, 0.6), Vector2(20.0, 0.25)]
## Half the width of the player, who should be seen beside a trunk.
const FIGURE: float = 0.34
## At most so many thin things one after the other.
const MOST_THIN: int = 8
## The eye goes round something at most so far to the left and to the right of the player, metres.
const ROUND_FROM_TO := Vector2(-1.5, 1.7)

var _ray := PhysicsRayQueryParameters3D.new()
var _around := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()


func _init(player: CollisionObject3D) -> void:
	_ray.exclude = [player.get_rid()]
	_around.exclude = _ray.exclude
	_around.shape = _ball


func ignore(body: RID) -> void:
	_ray.exclude = _ray.exclude + ([body] as Array[RID])
	_around.exclude = _ray.exclude


## How far one gets from here towards the eye, metres. The arm points along z of the frame.
func free_back(space: PhysicsDirectSpaceState3D, from: Vector3, frame: Basis, length: float) -> float:
	var least: float = length
	for corner: Vector2 in [Vector2.ZERO, Vector2(ROOM, ROOM), Vector2(-ROOM, ROOM), Vector2(ROOM, -ROOM), Vector2(-ROOM, -ROOM)]:
		var to: Vector3 = from + frame.z * length + frame.x * corner.x + frame.y * corner.y
		var share: float = _solid_at(space, from, to)
		if share < 1.0:
			least = minf(least, maxf(share * length - ROOM, 0.0))
	# Whatever will soon be in the way pushes a little already, so that no corner comes as a blow.
	for feeler: Vector2 in FEELERS:
		for side: float in [-1.0, 1.0]:
			var there: Vector3 = frame.z.rotated(frame.y, deg_to_rad(feeler.x * side))
			var room: float = maxf(_solid_at(space, from, from + there * length) * length - ROOM, 0.0)
			least = minf(least, lerpf(length, room, feeler.y)) if room < length - ROOM - 0.01 else least
	return least


## So much of a step aside from the player is possible.
func free_aside(space: PhysicsDirectSpaceState3D, from: Vector3, side: Vector3, aside: float) -> float:
	if absf(aside) < 0.01:
		return aside
	var long: float = absf(aside) + ROOM
	return signf(aside) * maxf(_solid_at(space, from, from + side * signf(aside) * long) * long - ROOM, 0.0)


## Where the eye should stand sideways of the player, so that no trunk hides them. usual = where it would
## stand without, now = where it stands.
func round_thin(space: PhysicsDirectSpaceState3D, from: Vector3, side: Vector3, back: Vector3, length: float, usual: float, now: float) -> float:
	_ball.radius = length * 0.5 + 1.0
	_around.transform = Transform3D(Basis.IDENTITY, from + back * length * 0.5)
	var hidden: Array[Vector2] = []
	var flat := Vector3(back.x, 0.0, back.z)
	var far: float = maxf(flat.length() * length, 0.1)
	flat = flat.normalized()
	for hit: Dictionary in space.intersect_shape(_around, 32):
		var thick: float = _thickness(hit.rid, hit.shape)
		if thick < 0.0:
			continue
		var place: Transform3D = _place(hit.rid, hit.shape)
		if absf(place.basis.y.y) < 0.8:
			continue
		var off: Vector3 = place.origin - from
		var behind: float = off.dot(flat)
		if behind < thick + 0.15 or behind > far:
			continue
		var beside: float = off.dot(side)
		var clear: float = thick + 0.08 + FIGURE * (1.0 - behind / far)
		hidden.append(Vector2(beside - clear, beside + clear) * far / behind)
	return _nearest_gap(hidden, usual, now)


## The place outside all of these spans that is nearest to the usual one, and rather on the side where the eye is now.
static func _nearest_gap(hidden: Array[Vector2], usual: float, now: float) -> float:
	var places: Array[float] = [usual]
	for span: Vector2 in hidden:
		places.append(span.x - 0.02)
		places.append(span.y + 0.02)
	var best: float = usual
	var least: float = INF
	for place: float in places:
		if place != usual and (place < ROUND_FROM_TO.x or place > ROUND_FROM_TO.y):
			continue
		if hidden.any(func(span: Vector2) -> bool: return place > span.x and place < span.y):
			continue
		var cost: float = absf(place - usual) + 0.6 * absf(place - now)
		if cost < least:
			least = cost
			best = place
	return best


## Share of the way to the first thing that is not thin, 1 = all of it.
func _solid_at(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> float:
	var way: Vector3 = to - from
	var long: float = way.length()
	if long < 0.01:
		return 1.0
	_ray.to = to
	var start: Vector3 = from
	for k: int in MOST_THIN:
		_ray.from = start
		var hit: Dictionary = space.intersect_ray(_ray)
		if hit.is_empty():
			return 1.0
		var at: float = from.distance_to(hit.position)
		if _thickness(hit.rid, hit.shape) < 0.0:
			return at / long
		# From inside a shape the ray does not see it again.
		if at + 0.02 >= long:
			return 1.0
		start = from + way * ((at + 0.02) / long)
	return 1.0


## Radius of something thin, less than zero for everything else.
static func _thickness(body: RID, number: int) -> float:
	var shape: RID = PhysicsServer3D.body_get_shape(body, number)
	match PhysicsServer3D.shape_get_type(shape):
		PhysicsServer3D.SHAPE_CYLINDER, PhysicsServer3D.SHAPE_CAPSULE:
			var radius: float = PhysicsServer3D.shape_get_data(shape).radius * _place(body, number).basis.x.length()
			return radius if radius <= THIN else -1.0
		PhysicsServer3D.SHAPE_BOX:
			var half: Vector3 = PhysicsServer3D.shape_get_data(shape)
			var middle: float = half.x + half.y + half.z - half[half.max_axis_index()] - half[half.min_axis_index()]
			return middle if middle <= THIN_BEAM else -1.0
	return -1.0


static func _place(body: RID, number: int) -> Transform3D:
	var at: Transform3D = PhysicsServer3D.body_get_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM)
	return at * PhysicsServer3D.body_get_shape_transform(body, number)
