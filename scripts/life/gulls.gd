class_name Gulls
extends LifeKind
## Gulls over the lake: they sail in wide bows, sit on posts and railings, and
## follow a boat that is on its way, close behind the oarsman.

enum {SAIL, FOLLOW, LAND, SIT}

@export var pace: float = 6.4
## How fast they turn, radians per second.
@export var turn_speed: float = 1.5
@export var sail_radius: float = 26.0
@export var low: float = 2.5
@export var high: float = 13.0
@export var shyness: float = 5.0
## A boat this near and this fast is worth following.
@export var sees_boats: float = 90.0
@export var least_boat_pace: float = 0.5
## Share of the decisions that end on a post, if there is one.
@export var rests: float = 0.45
@export var voice_db: float = -5.0
@export var call_pause: float = 13.0
## Free room around the bird, metres.
@export var clearance: float = 0.55
## The same to both sides.
@export var wing_room: float = 0.35

const BOATS: StringName = &"boats"
const SEATS_KNOWN: int = 12
## So far a gull looks for posts, and so far apart are the ones it remembers, metres.
const LOOKS_ACROSS: float = 14.0
const SEATS_APART: float = 0.8
## Solid bodies carry the tops of their piles under this name.
const PILE_TOPS: StringName = &"pile_tops"
const PILE_NEAR: float = 4.0

var _seats: Array[Vector3] = []
var _next_seat: float = 0.0
var _next_call: float = randf_range(2.0, 9.0)
var _boat: Node3D
var _boat_before := Vector3.ZERO
var _boat_pace := Vector3.ZERO


func live(delta: float) -> void:
	_watch_boats(delta)
	if not animals.is_empty():
		_next_seat -= delta
		if _next_seat <= 0.0:
			_next_seat = 0.12 if _seats.size() < 3 else 0.8
			_look_for_seat()
	super(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not animals.is_empty():
		_next_call = call_pause * randf_range(0.4, 1.5) * (0.35 if _boat != null else 1.0)
		say(&"gull", 5, animals.pick_random().at, voice_db)


func _watch_boats(delta: float) -> void:
	if _boat == null or not is_instance_valid(_boat):
		_boat = null
		for node: Node in get_tree().get_nodes_in_group(BOATS):
			if node is Node3D and (node as Node3D).global_position.distance_to(sense.person) < 6.0:
				_boat = node
				_boat_before = _boat.global_position
				_boat_pace = Vector3.ZERO
				break
		return
	var now: Vector3 = _boat.global_position
	_boat_pace = _boat_pace.lerp((now - _boat_before) / maxf(delta, 0.001), 1.0 - exp(-1.5 * delta))
	_boat_before = now
	if now.distance_to(sense.person) > 8.0:
		_boat = null


func _boat_is_going() -> bool:
	return _boat != null and _boat_pace.length() > least_boat_pace


## Posts, railings and piles that stand out of the water. A look across the
## water finds a thin post far sooner than one straight down.
func _look_for_seat() -> void:
	_seats = _seats.filter(func(seat: Vector3) -> bool: return seat.distance_to(sense.eye) < leave)
	if _seats.size() >= SEATS_KNOWN:
		return
	var from: Vector3 = sense.around(sense.eye, 2.0, furthest)
	if sense.water_depth(from.x, from.z) < 0.3:
		return
	from.y = sense.water_level(from.x, from.z) + 0.45
	var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var side: Dictionary = sense.hit(from, from + way * LOOKS_ACROSS)
	if side.is_empty():
		return
	if side.collider.has_meta(PILE_TOPS):
		_remember_pile(side.position, side.collider.get_meta(PILE_TOPS))
		return
	var spot: Vector3 = side.position + way * 0.07
	var top: Dictionary = sense.hit(Vector3(spot.x, from.y + 6.0, spot.z), Vector3(spot.x, from.y - 0.1, spot.z))
	if top.is_empty() or top.normal.y < 0.9 or top.collider is CharacterBody3D or top.collider is AnimatableBody3D:
		return
	if _seats.any(func(seat: Vector3) -> bool: return seat.distance_to(top.position) < SEATS_APART):
		return
	_seats.append(top.position)


## The nearest pile of a row that nothing covers.
func _remember_pile(near: Vector3, tops: PackedVector3Array) -> void:
	var best := Vector3.INF
	for top: Vector3 in tops:
		if absf(top.x - near.x) + absf(top.z - near.z) < absf(best.x - near.x) + absf(best.z - near.z) and sense.is_open(top + Vector3.UP * 2.0, top + Vector3.UP * 0.02):
			best = top
	if best.distance_to(near) < PILE_NEAR and _seats.all(func(seat: Vector3) -> bool: return seat.distance_to(best) > SEATS_APART):
		_seats.append(best)


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	if not sense.is_inside_land(place.x, place.z) or not sense.still_water(place.x, place.z) or sense.water_depth(place.x, place.z) < 0.5:
		return NOWHERE
	return Vector3(place.x, sense.water_level(place.x, place.z), place.z)


func settle(animal: Animal, _number: int) -> void:
	animal.home = animal.group.home
	var angle: float = randf() * TAU
	animal.at = animal.home + Vector3(cos(angle), 0, sin(angle)) * randf_range(4.0, sail_radius * 0.7) + Vector3.UP * randf_range(low + 1.5, high)
	animal.at.y = maxf(animal.at.y, _floor(animal.at) + 3.0)
	animal.fold = 0.0
	animal.state = SAIL
	animal.velocity = animal.ahead() * pace
	animal.left = randf_range(6.0, 25.0)


## Gulls come flying, never out of the water.
func may_begin_here(_animal: Animal) -> bool:
	return false


func _floor(at: Vector3) -> float:
	return maxf(sense.shape.height_at(at.x, at.z), sense.water_level(at.x, at.z))


func act(animal: Animal, delta: float) -> void:
	animal.left -= delta
	if animal.state == SIT:
		_sit(animal, delta)
		return
	if animal.leaving:
		animal.state = SAIL
		animal.gone = animal.at.distance_to(sense.eye) > unseen_from or sense.hidden(animal.at, 1.0)
	elif _boat_is_going() and animal.at.distance_to(_boat.global_position) < sees_boats:
		animal.state = FOLLOW
	elif animal.state == FOLLOW:
		animal.state = SAIL
		animal.group.home = _over_water(sense.person)
		animal.left = randf_range(3.0, 12.0)
	elif animal.left <= 0.0:
		_choose(animal)
	_fly(animal, _wish(animal), delta)


func _over_water(near: Vector3) -> Vector3:
	return Vector3(near.x, _floor(near), near.z)


func _choose(animal: Animal) -> void:
	animal.state = SAIL
	animal.left = randf_range(8.0, 26.0)
	if randf() < rests:
		for seat: Vector3 in _seats:
			if _is_free(seat, animal) and not sense.danger(seat, shyness):
				animal.goal = seat
				animal.state = LAND
				animal.left = 16.0
				return


func _is_free(seat: Vector3, animal: Animal) -> bool:
	return animals.all(func(other: Animal) -> bool:
		return other == animal or ((other.state != SIT or other.at.distance_to(seat) > 0.7) and (other.state != LAND or other.goal.distance_to(seat) > 0.7)))


## Where it would like to be in a moment.
func _wish(animal: Animal) -> Vector3:
	var own: float = animal.luck * TAU
	match animal.state:
		FOLLOW:
			# Behind and beside the boat, now closer, now higher.
			var way: Vector3 = _boat_pace.normalized()
			var side: Vector3 = way.cross(Vector3.UP)
			var t: float = animal.clock * 0.5 + own * 3.0
			return _boat.global_position - way * (3.5 + 3.5 * animal.luck + 2.5 * sin(t * 0.7)) + side * 4.0 * sin(t) + Vector3.UP * (3.2 + 1.6 * sin(t * 1.3 + own))
		LAND:
			var far: float = Vector2(animal.goal.x - animal.at.x, animal.goal.z - animal.at.z).length()
			return animal.goal + Vector3.UP * minf(far * 0.28, 3.0)
	var angle: float = animal.clock * (pace / sail_radius) * (1.0 if animal.luck > 0.5 else -1.0) + own
	var radius: float = sail_radius * (0.55 + 0.45 * sin(animal.clock * 0.11 + own))
	return animal.group.home + Vector3(cos(angle) * radius, lerpf(low, high, 0.5 + 0.5 * sin(animal.clock * 0.19 + own)), sin(angle) * radius)


func _fly(animal: Animal, wish: Vector3, delta: float) -> void:
	var there: Vector3 = wish - animal.at
	var landing: float = smoothstep(5.0, 0.4, there.length()) if animal.state == LAND else 0.0
	if animal.state == LAND and animal.at.distance_to(animal.goal) < 0.35:
		animal.at = animal.goal
		animal.state = SIT
		animal.left = randf_range(20.0, 90.0)
		return
	if animal.state == LAND and (animal.left <= 0.0 or sense.danger(animal.goal, shyness)):
		animal.state = SAIL
		animal.left = randf_range(5.0, 12.0)
	var speed: float = lerpf(pace, 1.6, landing)
	if animal.state == FOLLOW:
		# Those behind hurry, those in front let themselves fall back.
		speed = clampf(_boat_pace.length() + there.dot(_boat_pace.normalized()) * 0.7 + 1.0, 2.2, pace * 1.6)
	var way: Vector3 = animal.velocity.normalized().slerp(there.normalized(), minf(turn_speed * (1.0 + landing * 4.0) * delta, 1.0)) if there.length() > 0.05 and animal.velocity.normalized().dot(there.normalized()) > -0.98 else animal.velocity.normalized().rotated(Vector3.UP, turn_speed * delta)
	way.y = clampf(way.y, -0.45, 0.45) if animal.state != LAND else way.y
	animal.velocity = way.normalized() * move_toward(animal.velocity.length(), speed, 5.0 * delta)
	var next: Vector3 = animal.at + animal.velocity * delta
	if animal.state != LAND:
		next.y = maxf(next.y, minf(_floor(next) + 1.2, animal.at.y + 4.0 * delta))
		next.y = maxf(next.y, _floor(next) + 0.4)
	if not _is_way_free(animal, next):
		# A bridge, a mast or a wall: up and round.
		animal.velocity = (animal.velocity.rotated(Vector3.UP, (2.6 if animal.luck > 0.5 else -2.6) * delta * 4.0) * Vector3(0.9, 0, 0.9) + Vector3.UP * 2.0)
		next = animal.at + Vector3.UP * 2.0 * delta
		if animal.state == LAND:
			animal.state = SAIL
			animal.left = 8.0
		if not sense.is_open(animal.at, next + Vector3.UP * clearance):
			next = animal.at
	animal.at = next
	_pose_in_air(animal, landing, delta)


func _is_way_free(animal: Animal, next: Vector3) -> bool:
	var step: Vector3 = next - animal.at
	var ahead: Vector3 = step.normalized() * (clearance if animal.state != LAND else 0.0)
	if not sense.is_open(animal.at + Vector3.UP * 0.2, next + ahead + Vector3.UP * 0.2):
		return false
	# In the open the wings need room as well, else it would graze a roof.
	return animal.state == LAND or sense.is_way_open(animal.at, next + ahead, wing_room, 0.05, 0.4)


func _pose_in_air(animal: Animal, landing: float, delta: float) -> void:
	var before: float = animal.yaw
	if Vector2(animal.velocity.x, animal.velocity.z).length() > 0.3:
		animal.yaw = lerp_angle(animal.yaw, atan2(-animal.velocity.x, -animal.velocity.z), 1.0 - exp(-7.0 * delta))
	var turning: float = angle_difference(before, animal.yaw) / maxf(delta, 0.001)
	animal.roll = animal.ease_to(animal.roll, clampf(turning * 0.55, -0.75, 0.75), 4.0, delta)
	animal.pitch = animal.ease_to(animal.pitch, clampf(animal.velocity.y / maxf(animal.velocity.length(), 1.0), -0.6, 0.6) * 0.5, 5.0, delta)
	animal.lean = animal.ease_to(animal.lean, landing * 0.8, 6.0, delta)
	animal.fold = animal.ease_to(animal.fold, 0.0, 8.0, delta)
	# Long glides, and a few slow beats to climb or to catch up.
	var climbs: bool = animal.velocity.y > 0.5
	var beat: float = 0.55 if climbs or landing > 0.2 or sin(animal.clock * 0.9 + animal.luck * 9.0) > 0.35 else 0.05
	animal.limb = animal.ease_to(animal.limb, beat, 5.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.35 + 0.35 * float(sin(animal.clock * 0.7) > 0.4), 3.0, delta)
	animal.look = 0.5 * sin(animal.clock * 0.8)
	animal.turn = animal.ease_to(animal.turn, animal.look, 4.0, delta)
	animal.sink = animal.ease_to(animal.sink, 0.0, 6.0, delta)
	animal.going = 0.0


func _sit(animal: Animal, delta: float) -> void:
	animal.fold = animal.ease_to(animal.fold, 1.0, 9.0, delta)
	animal.limb = animal.ease_to(animal.limb, 0.0, 9.0, delta)
	animal.roll = animal.ease_to(animal.roll, 0.0, 9.0, delta)
	animal.pitch = animal.ease_to(animal.pitch, 0.0, 9.0, delta)
	animal.lean = animal.ease_to(animal.lean, 0.0, 6.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.0, 6.0, delta)
	if randf() < delta * 0.5:
		animal.look = randf_range(-1.4, 1.4)
	animal.turn = animal.ease_to(animal.turn, animal.look, 9.0, delta)
	if animal.left <= 0.0 or animal.leaving or sense.danger(animal.at, shyness) or (_boat_is_going() and animal.at.distance_to(_boat.global_position) < 25.0):
		animal.state = SAIL
		animal.left = randf_range(8.0, 25.0)
		animal.velocity = animal.ahead() * 1.5 + Vector3.UP * 1.8
