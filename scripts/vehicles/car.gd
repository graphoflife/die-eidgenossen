class_name Car
extends Vehicle
## A small open car of about 1970 with physics of its own: four rays feel the
## ground, a heading and a speed do the rest, and springs let the body nod and
## lean. Playful: quick, forgiving, never on its roof, slides at one button.

@export_group("Going")
@export var backwards: float = 9.0
@export var pull: float = 13.0
@export var brakes: float = 26.0
@export var rolls_out: float = 3.5
@export_group("Bends")
## Radius of the tightest bend, metres; radians per second, slow and at full speed.
@export var tightest: float = 4.4
@export var turns: float = 1.95
@export var turns_fast: float = 1.0
@export var steer_response: float = 7.0
## How quickly sideways speed is lost, per second.
@export var grip: float = 9.0
@export_group("Sliding")
@export var slides_from: float = 7.0
@export var slide_grip: float = 2.4
@export var slide_turns: float = 1.7
## Without full speed a slide is this quick, so that one can go round a post.
@export var slide_usual: float = 14.0
## The tail never comes further round than this, radians.
@export var slide_most: float = 0.85
## A slide of so many seconds gives a push at its end.
@export var push_after: float = 0.8
@export var push_gives: float = 7.0
@export_group("Air and ground")
@export var gravity: float = 17.0
## Hanging on something so long, seconds, it hops off: so fast ahead and up, m/s.
@export var hangs_most: float = 0.4
@export var hop := Vector2(3.0, 4.0)
@export var lifts_off: float = 2.0
@export var reach_up: float = 0.75
@export var reach_down: float = 0.55
@export var drowns_at: float = 1.0

## Speed at which the next gear comes, m/s.
const GEARS: Array[float] = [0.0, 6.0, 12.0, 19.0, 27.0, 38.0]

var body: CarBody

var _turning: float = 0.0
var _up := Vector3.UP
var _ground: float = 0.0
var _plane := Vector3.UP
var _found: int = 0
var _ahead_found: bool = true
var _drops: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _hung: float = 0.0
var _deep: float = 0.0
var _marks: TyreMarks
var _query := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	super()
	ways_out = [Vector3(-1.35, 0, 0.2), Vector3(1.35, 0, 0.2), Vector3(-1.35, 0, 1.2), Vector3(1.35, 0, 1.2), Vector3(0, 0, 2.7)]
	body = _make_body()
	add_child(body)
	var form := BoxShape3D.new()
	form.size = Vector3(1.50, 0.42, 3.75)
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position.y = 0.66
	add_child(shape)


func _ready() -> void:
	super()
	add_to_group(&"car")
	_query.exclude = [get_rid()]
	add_child(_make_sound())
	_marks = TyreMarks.new(self)
	add_child(_marks)
	add_child(MakeWay.new(self))


## What another car has of its own.
func _make_body() -> CarBody:
	return CarBody.new()


func _make_sound() -> Node3D:
	return CarSound.new(self)


func put_at(at: Vector3, yaw: float) -> void:
	super(at, yaw)
	_up = Vector3.UP
	_feel_water()


func seat_space() -> Transform3D:
	return body.seat_space()


func on_wheel(side: float) -> Vector3:
	return body.on_wheel(side)


## Too deep to go on, metres of water over the ground.
func in_water() -> bool:
	return _deep > drowns_at


func _feel_water() -> void:
	_deep = TerrainShape.shared().water_level_at(global_position.x, global_position.z) - global_position.y


func _show(delta: float) -> void:
	var counter: float = _steer * 0.55
	if sliding > 0.0 and speed > 3.0:
		# The front wheels look where it really goes.
		counter = clampf(atan2(drifts, speed) + _steer * 0.15, -0.7, 0.7)
	body.show_state(_at, counter, speed, _drops, delta)


func _physics_process(delta: float) -> void:
	_clock += delta
	if driver == null:
		gas = 0.0
		steer = 0.0
		slide = false
		brake = 0.35 if absf(speed) > 0.3 else 0.0
	_steer = move_toward(_steer, steer, steer_response * delta * (1.6 if steer * _steer < 0.0 else 1.0))
	var before: Vector3 = velocity
	_probe()
	_feel_water()
	var climbs: float = -(_plane.x * velocity.x + _plane.z * velocity.z) / maxf(_plane.y, 0.3)
	var gap: float = global_position.y - _ground
	var was_flying: bool = flying
	flying = _found < 2 or gap > (0.10 if was_flying else 0.32) or velocity.y - climbs > lifts_off and gap > -0.05 or not _ahead_found and speed > 5.0
	if flying:
		_fly(delta)
	else:
		if was_flying:
			_land(velocity.y - climbs)
		_drive(delta)
		velocity.y -= clampf(gap * 14.0, -8.0, 8.0)
	_turn_body(delta)
	var wanted: Vector3 = velocity
	move_and_slide()
	if flying and get_slide_collision_count() > 0:
		_lies_on_something(delta)
	else:
		_hung = 0.0
	_meet_walls(wanted)
	_meet_people()
	var pushed: Vector3 = (velocity - before) / delta
	_spring(delta, Vector3(pushed.dot(ahead()), 0, pushed.dot(ahead().cross(Vector3.UP))))
	_show(delta)


# --- Ground --------------------------------------------------------------------------

## What the four wheels feel: height, slope, and how many of them stand.
func _probe() -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var points: Array[Vector3] = []
	var hits: Array[bool] = []
	_found = 0
	var sum: float = 0.0
	for i: int in 4:
		var hub: Vector3 = global_transform * (body.wheels[i] * Vector3(1, 0, 1))
		_query.from = hub + Vector3.UP * reach_up
		_query.to = hub + Vector3.DOWN * reach_down
		var hit: Dictionary = space.intersect_ray(_query)
		var good: bool = not hit.is_empty() and hit.normal.y > 0.55
		hits.append(good)
		points.append(hit.position if good else hub)
		if good:
			_found += 1
			sum += hit.position.y
	_ahead_found = hits[0] or hits[1]
	if _found == 0:
		_plane = Vector3.UP
		_ground = -INF
		return
	_ground = sum / _found
	if _found >= 3:
		var front: Vector3 = _between(points, hits, 0, 1)
		var back: Vector3 = _between(points, hits, 2, 3)
		var left: Vector3 = _between(points, hits, 0, 2)
		var right: Vector3 = _between(points, hits, 1, 3)
		if _found == 4:
			_plane = (right - left).cross(front - back).normalized()
		else:
			_plane = (global_basis.x).cross(front - back).normalized()
	for i: int in 4:
		var at: Vector3 = global_transform.affine_inverse() * points[i]
		_drops[i] = clampf(at.y, -0.14, 0.14) if hits[i] and not flying else -0.12


static func _between(points: Array[Vector3], hits: Array[bool], a: int, b: int) -> Vector3:
	if hits[a] and hits[b]:
		return (points[a] + points[b]) * 0.5
	return points[a] if hits[a] else points[b]


func _drive(delta: float) -> void:
	air_time = 0.0
	var flat_ahead: Vector3 = ahead()
	var side: Vector3 = flat_ahead.cross(Vector3.UP)
	speed = velocity.dot(flat_ahead) / maxf(_slope_along(flat_ahead).dot(flat_ahead), 0.3)
	drifts = velocity.dot(side)
	_gather(delta)
	_slide(delta)
	var turn: float = _turn_rate()
	if sliding > 0.0:
		turn *= slide_turns
		# The further the tail is out, the less it still comes round.
		var out: float = atan2(absf(drifts), maxf(speed, 0.1))
		if drifts * turn > 0.0:
			turn *= smoothstep(slide_most, slide_most * 0.55, out)
	_turning = lerpf(_turning, turn, 1.0 - exp(-14.0 * delta))
	# The body turns, the way it goes follows with its grip.
	var goes: Vector3 = flat_ahead * speed + side * drifts
	_yaw = wrapf(_yaw + _turning * delta, -PI, PI)
	flat_ahead = ahead()
	side = flat_ahead.cross(Vector3.UP)
	var along: float = goes.dot(flat_ahead)
	var across: float = goes.dot(side)
	var much: float = Vector2(along, across).length()
	across *= exp(-(slide_grip if sliding > 0.0 else grip) * delta)
	# What sideways loses, ahead gets back: bends cost hardly any speed.
	var kept: float = sqrt(maxf(much * much - across * across, 0.0)) * (-1.0 if along < 0.0 else 1.0)
	speed = lerpf(along, kept, 0.85)
	drifts = across
	var up_hill: Vector3 = _slope_along(flat_ahead)
	speed -= gravity * 0.45 * up_hill.y * delta
	# Water holds it back.
	speed *= exp(-clampf(_deep - 0.15, 0.0, 1.0) * 3.0 * delta)
	velocity = up_hill * speed + side * drifts
	velocity.y = -(_plane.x * velocity.x + _plane.z * velocity.z) / maxf(_plane.y, 0.3)


func _slope_along(way: Vector3) -> Vector3:
	return (way - _plane * way.dot(_plane)).normalized()


func _gather(delta: float) -> void:
	var top: float = fastest if full else (slide_usual if sliding > 0.0 else usual)
	if gas > 0.05 and speed > -0.5:
		if speed < top * gas:
			speed = minf(speed + pull * gas * lerpf(1.0, 0.25, clampf(speed / fastest, 0.0, 1.0)) * delta, top * gas)
		else:
			speed = move_toward(speed, top * gas, rolls_out * delta)
	elif gas > 0.05:
		speed = move_toward(speed, 0.0, brakes * delta)
	elif brake > 0.05 and speed > 0.3:
		speed = move_toward(speed, 0.0, brakes * brake * delta)
	elif brake > 0.05 and driver != null:
		speed = move_toward(speed, -backwards * brake, pull * 0.8 * delta)
	else:
		speed = move_toward(speed, 0.0, rolls_out * delta)


func _slide(delta: float) -> void:
	var may: bool = slide and speed > slides_from * (0.6 if sliding > 0.0 else 1.0)
	if may and (sliding > 0.0 or absf(_steer) > 0.25):
		if sliding == 0.0:
			# The tail goes at once.
			drifts -= signf(_steer) * speed * 0.16
			_going.z += signf(_steer) * 1.2
			happened.emit(&"slides")
		sliding += delta
		return
	if sliding > push_after:
		speed = minf(speed + push_gives, fastest * 1.12)
		_going.x += 1.4
		body.puff(1.0)
		SkillSounds.play(self, &"car_pop", global_position, 2.0)
		happened.emit(&"pushed")
	elif slide and speed > 1.0 and absf(_steer) <= 0.25:
		speed = move_toward(speed, 0.0, 12.0 * delta)
	sliding = 0.0


## Radians per second, positive = to the left.
func _turn_rate() -> float:
	var fast: float = clampf(absf(speed) / fastest, 0.0, 1.0)
	return -_steer * signf(speed) * minf(absf(speed) / tightest, lerpf(turns, turns_fast, fast))


# --- Air -----------------------------------------------------------------------------

func _fly(delta: float) -> void:
	air_time += delta
	sliding = 0.0
	velocity.y -= gravity * delta
	_turning = lerpf(_turning, -_steer * 0.7, 1.0 - exp(-4.0 * delta))
	_yaw = wrapf(_yaw + _turning * delta, -PI, PI)
	speed = velocity.dot(ahead())
	drifts = velocity.dot(ahead().cross(Vector3.UP))


## On a trunk or between two rocks, no wheel on the ground: it must not gather speed downwards all the
## while (after half a minute it went through the ground), and with gas it hops off again.
func _lies_on_something(delta: float) -> void:
	velocity.y = maxf(velocity.y, get_real_velocity().y - gravity * delta)
	_hung = _hung + delta if get_real_velocity().length() < 0.6 else 0.0
	if _hung > hangs_most and (gas > 0.1 or brake > 0.5):
		_hung = 0.0
		velocity += ahead() * hop.x * (1.0 if gas > 0.1 else -1.0) + Vector3.UP * hop.y


func _land(falls: float) -> void:
	if air_time < 0.12:
		return
	_going.y += maxf(falls, -9.0) * 0.32
	var hard: float = clampf(-falls / 9.0, 0.0, 1.0)
	if hard > 0.15:
		SkillSounds.play(self, &"car_bump", global_position, -12.0 + 10.0 * hard, 0.7)
		_marks.dust(0.4 + hard)
		Rumble.landing(-falls)
	happened.emit(&"landed")


func _turn_body(delta: float) -> void:
	var goal: Vector3 = _plane
	var quick: float = 16.0
	if flying:
		# The nose follows the way it flies.
		var along: float = clampf(velocity.y / maxf(velocity.length(), 4.0), -0.55, 0.55)
		goal = (Vector3.UP - ahead() * along).normalized()
		quick = 2.2
	_up = _up.slerp(goal, 1.0 - exp(-quick * delta)).normalized()
	var x: Vector3 = ahead().cross(_up).normalized()
	global_basis = Basis(x, _up, x.cross(_up))


# --- Springs -------------------------------------------------------------------------

## pushed: x = gathering speed ahead, z = pulled to the right, m/s².
func _spring(delta: float, pushed: Vector3) -> void:
	_pushes = _pushes.lerp(pushed.limit_length(40.0), 1.0 - exp(-12.0 * delta))
	var goal := Vector3(clampf(_pushes.x * 0.0065, -0.12, 0.10), 0.0, clampf(_pushes.z * 0.0075, -0.17, 0.17))
	if flying:
		goal.y = 0.10
	_going += (stiff * (goal - _at) - damp * _going) * delta
	_at += _going * delta
	_at.y = clampf(_at.y, -0.15, 0.16)
