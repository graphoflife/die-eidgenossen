class_name MotorBoat
extends Vehicle
## A small quick motor boat of the sixties. It rises onto the water at speed,
## leaps off every wave and off its own wake, and slides through bends with a
## high fan of spray. Jump: hold in a bend to slide, tap straight on to hop.
## Runs up a flat shore and pushes itself off again: never stuck.

@export_group("Going")
@export var backwards: float = 5.0
@export var pull: float = 10.5
@export var brakes: float = 11.0
@export var rolls_out: float = 3.2
@export_group("Bends")
@export var tightest: float = 6.0
@export var turns: float = 1.45
@export var turns_fast: float = 0.92
@export var steer_response: float = 5.0
## Sideways speed lost per second, usual and in a slide.
@export var grip: float = 3.0
@export var slide_grip: float = 1.0
@export var slide_turns: float = 1.55
@export var slides_from: float = 6.0
@export var push_after: float = 0.8
@export var push_gives: float = 6.0
@export_group("Water and air")
@export var gravity: float = 12.5
@export var hop: float = 4.3
## Metres it rides higher at speed.
@export var rises: float = 0.04
## Share of a wave's slope that becomes a leap, and the highest leap, m/s.
@export var leaps: float = 0.62
@export var leaps_most: float = 5.6

const BOW := Vector3(0, 0, -2.1)
const STERN: Array[Vector3] = [Vector3(-0.65, 0, 1.9), Vector3(0.65, 0, 1.9)]
const KEEL: float = 0.32

## Ramps that lie in the water: it glides up on them.
var ramps: Array[StaticBody3D] = []:
	set(value):
		ramps = value
		for one: StaticBody3D in ramps:
			add_collision_exception_with(one)
var body := MotorBoatBody.new()
var wake := BoatWake.new()

var _shape: TerrainShape
var _turning: float = 0.0
var _surface: float = 0.0
var _slopes := Vector2.ZERO
var _wet: bool = true
var _shown: bool = false
var _aground: bool = false
var _asked: bool = false
var _leapt: float = -1.0
var _spray: BoatSpray
## How fast the water under it rises because it runs up a slope, m/s.
var _climbs: float = 0.0
var _on_ramp: bool = false
var _hull := CollisionShape3D.new()
var _query := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	super()
	usual = 14.5
	fastest = 23.0
	stiff = 42.0
	damp = 6.5
	seat = Vector3(-0.38, 0.45, 0.62)
	feet = Vector3(-0.38, 0.20, -0.24)
	ways_out = [Vector3(-1.7, 0.4, 0.3), Vector3(1.7, 0.4, 0.3), Vector3(-2.6, 0.4, 0.3), Vector3(2.6, 0.4, 0.3), Vector3(0, 0.6, -3.7), Vector3(0, 0.4, 3.5)]
	floats = true
	door_radius = 3.6
	sound_in = &"step_wood"
	camera_far = 1.5
	camera_low = 0.15
	add_child(body)
	var form := BoxShape3D.new()
	form.size = Vector3(1.7, 0.55, 5.2)
	_hull.shape = form
	_hull.position.y = 0.42
	add_child(_hull)


func _ready() -> void:
	super()
	_shape = TerrainShape.shared()
	add_to_group(&"motor_boat")
	_query.exclude = [get_rid()]
	add_child(wake)
	_spray = BoatSpray.new(self)
	add_child(_spray)
	add_child(BoatSound.new(self))


func put_at(at: Vector3, yaw: float) -> void:
	super(at, yaw)
	wake.clear()
	_surface = at.y


func shift(by: Vector3) -> void:
	super(by)
	_surface += by.y
	wake.shift(by)


func land_changed(_by: Vector3) -> void:
	_shape = Journey.stream.land_now()


func seat_space() -> Transform3D:
	return body.seat_space()


func on_wheel(side: float) -> Vector3:
	return body.on_wheel(side)


## Radians, positive = to the left.
func leaning() -> float:
	return _at.z


func is_wet() -> bool:
	return _wet and not _on_ramp


func _process(delta: float) -> void:
	super(delta)
	# Only under the seats: there the hull is always in the water.
	if driver != null or absf(speed) > 0.5 or not _shown:
		_shown = true
		Swell.show_on(get_tree(), self, Vector2.ZERO if flying or absf(speed) > 7.0 else Vector2(0.74, 1.25))


## Water with all its waves here; on land the ground under the keel.
func water_at(at: Vector3) -> float:
	var level: float = _shape.water_level_at(at.x, at.z)
	var bed: float = _shape.height_at(at.x, at.z)
	if level - bed < 0.05:
		return bed + KEEL
	return maxf(maxf(level + Swell.height_at(at, level - bed) + wake.height_at(at), bed + KEEL), _ramp_at(at))


func _ramp_at(at: Vector3) -> float:
	for one: StaticBody3D in ramps:
		if not is_instance_valid(one) or one.global_position.distance_squared_to(at) > 400.0:
			continue
		_query.from = Vector3(at.x, global_position.y + 1.3, at.z)
		_query.to = _query.from + Vector3.DOWN * 3.0
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
		if not hit.is_empty() and hit.collider == one:
			return (hit.position as Vector3).y + KEEL
	return -INF


## As water_at(); but a quay beside deep water is a wall and lifts no bow.
func _probe(at: Vector3, middle: float, deep: bool) -> float:
	if deep and _shape.water_level_at(at.x, at.z) - _shape.height_at(at.x, at.z) < 0.05:
		return middle
	return water_at(at)


func _physics_process(delta: float) -> void:
	_clock += delta
	if driver == null:
		gas = 0.0
		steer = 0.0
		slide = false
		brake = 0.0
	_steer = move_toward(_steer, steer, steer_response * delta * (1.6 if steer * _steer < 0.0 else 1.0))
	var before: Vector3 = velocity
	_feel()
	var was_flying: bool = flying
	var gap: float = global_position.y - _surface - _rise()
	flying = gap > (0.04 if was_flying else 0.16)
	if flying:
		_fly(delta)
	else:
		if was_flying:
			_come_down()
		_run(delta)
		_float(delta, gap)
	global_basis = Basis(Vector3.UP, _yaw)
	var wanted: Vector3 = velocity
	move_and_slide()
	_meet_walls(wanted)
	_meet_people()
	_leave_wake(delta)
	_spring(delta, (velocity - before) / delta)
	body.show_state(_at, _steer, delta)


func _rise() -> float:
	return rises * smoothstep(6.0, 14.0, absf(speed)) if _wet else 0.0


## The water under bow, stern and middle.
func _feel() -> void:
	var here: Vector3 = global_position
	var level: float = _shape.water_level_at(here.x, here.z)
	var bed: float = _shape.height_at(here.x, here.z)
	_wet = level - bed > 0.05
	var deep: bool = level - bed > 1.2
	var middle: float = water_at(here)
	var bow: float = _probe(global_transform * BOW, middle, deep)
	var left: float = _probe(global_transform * STERN[0], middle, deep)
	var right: float = _probe(global_transform * STERN[1], middle, deep)
	var tip: Vector3 = global_transform * BOW
	_aground = level - bed < KEEL or _shape.water_level_at(tip.x, tip.z) - _shape.height_at(tip.x, tip.z) < KEEL * 0.7
	_surface = middle * 0.4 + bow * 0.3 + (left + right) * 0.15
	_slopes = Vector2((bow - (left + right) * 0.5) / 4.0, (right - left) / 1.3)
	# A new wake or the end of a ramp is no slope to follow downwards.
	_climbs = clampf(_slopes.x * speed, 0.0, 9.0)
	_hull.rotation.x = lerpf(_hull.rotation.x, clampf(atan(_slopes.x), -0.4, 0.4), 0.3)
	# A wave under the bow throws it up.
	var ramp: float = (bow - middle) / 2.1
	_on_ramp = _ramp_at(here) > -INF or _ramp_at(global_transform * BOW) > -INF
	if not flying and not _aground and not _on_ramp and sliding == 0.0 and ramp > 0.05 and speed > 8.0 and _clock - _leapt > 0.55:
		var up: float = minf(ramp * speed * leaps * 1.6, leaps_most)
		if up > 1.6:
			_leapt = _clock
			_leap(up)


func _leap(up: float) -> void:
	velocity.y = maxf(velocity.y, up)
	global_position.y += 0.18
	flying = true
	air_time = 0.0
	happened.emit(&"leapt")


# --- On the water --------------------------------------------------------------------

func _run(delta: float) -> void:
	air_time = 0.0
	var front: Vector3 = ahead()
	speed = velocity.dot(front)
	drifts = velocity.dot(front.cross(Vector3.UP))
	_gather(delta)
	_slide(delta)
	var turn: float = _turn_rate()
	if sliding > 0.0:
		turn *= slide_turns * (smoothstep(1.0, 0.5, atan2(absf(drifts), maxf(speed, 0.1))) if drifts * turn > 0.0 else 1.0)
	_turning = lerpf(_turning, turn, 1.0 - exp(-7.0 * delta))
	var goes: Vector3 = front * speed + front.cross(Vector3.UP) * drifts
	_yaw = wrapf(_yaw + _turning * delta, -PI, PI)
	front = ahead()
	var along: float = goes.dot(front)
	var across: float = goes.dot(front.cross(Vector3.UP))
	var much: float = Vector2(along, across).length()
	across *= exp(-(slide_grip if sliding > 0.0 else grip) * delta)
	speed = lerpf(along, sqrt(maxf(much * much - across * across, 0.0)) * (-1.0 if along < 0.0 else 1.0), 0.8)
	drifts = across
	if _aground:
		_scrape(delta)
	var up: float = velocity.y
	velocity = front * speed + front.cross(Vector3.UP) * drifts
	velocity.y = up


func _gather(delta: float) -> void:
	var top: float = fastest if full else usual
	if gas > 0.05 and speed > -0.5:
		if speed < top * gas:
			speed = minf(speed + pull * gas * lerpf(1.0, 0.3, clampf(speed / fastest, 0.0, 1.0)) * delta, top * gas)
		else:
			speed = move_toward(speed, top * gas, rolls_out * delta)
	elif gas > 0.05 or brake > 0.05 and speed > 0.3:
		speed = move_toward(speed, 0.0, brakes * maxf(gas, brake) * delta)
	elif brake > 0.05:
		speed = move_toward(speed, -backwards * brake, pull * 0.6 * delta)
	else:
		speed = move_toward(speed, 0.0, (rolls_out + absf(speed) * 0.12) * delta)


## Sand under the keel: soon still, but out into the lake it always goes.
func _scrape(delta: float) -> void:
	drifts = move_toward(drifts, 0.0, 12.0 * delta)
	var wants: float = 1.0 if gas > 0.05 else (-1.0 if brake > 0.05 else 0.0)
	var deeper: bool = false
	for metres: float in [3.4, 8.0, 16.0, 28.0]:
		var there: Vector3 = global_position + ahead() * metres * wants
		deeper = deeper or wants != 0.0 and _shape.water_level_at(there.x, there.z) - _shape.height_at(there.x, there.z) > KEEL * 1.2
	if deeper and speed * wants < 5.0:
		speed = move_toward(speed, 5.0 * wants, 12.0 * delta)
	else:
		speed = move_toward(speed, 0.0, (9.0 + absf(speed)) * delta)


func _slide(delta: float) -> void:
	var hops: bool = slide and not _asked
	_asked = slide
	if hops and absf(steer) <= 0.25 and not _aground:
		_leap(hop)
		SkillSounds.play(self, &"run_water", global_position, 2.0, 0.8)
		return
	if slide and speed > slides_from * (0.6 if sliding > 0.0 else 1.0) and (sliding > 0.0 or absf(steer) > 0.25):
		if sliding == 0.0:
			drifts -= signf(steer) * speed * 0.30
			happened.emit(&"slides")
		sliding += delta
		return
	if sliding > push_after:
		speed = minf(speed + push_gives, fastest * 1.12)
		_going.x += 1.2
		_spray.splash(0.5)
		happened.emit(&"pushed")
	sliding = 0.0


## Radians per second, positive = to the left. The screw turns it even when it hardly moves.
func _turn_rate() -> float:
	var fast: float = clampf(absf(speed) / fastest, 0.0, 1.0)
	var pace: float = maxf(absf(speed), 2.0 * gas)
	return -_steer * (signf(speed) if absf(speed) > 0.4 else 1.0) * minf(pace / tightest, lerpf(turns, turns_fast, fast))


func _float(delta: float, gap: float) -> void:
	if flying:
		return
	velocity.y += (-gap * 60.0 - (velocity.y - _climbs) * 14.0) * delta
	if _on_ramp and gap < 0.0:
		# Hard ground: never through it.
		global_position.y -= gap
		velocity.y = maxf(velocity.y, _climbs)
	if _aground:
		velocity.y = _climbs - gap * 10.0
	velocity.y = clampf(velocity.y, -8.0, 9.0)


# --- In the air ----------------------------------------------------------------------

func _fly(delta: float) -> void:
	air_time += delta
	# A short hop over a wave does not end a slide.
	if not slide or air_time > 0.5:
		sliding = 0.0
	_asked = slide
	velocity.y -= gravity * delta
	_turning = lerpf(_turning, -_steer * 0.6, 1.0 - exp(-3.0 * delta))
	_yaw = wrapf(_yaw + _turning * delta, -PI, PI)
	speed = velocity.dot(ahead())
	drifts = velocity.dot(ahead().cross(Vector3.UP))


func _come_down() -> void:
	var hard: float = clampf(-velocity.y / 7.0, 0.0, 1.0)
	if air_time < 0.12:
		return
	_going.y += maxf(velocity.y, -7.0) * 0.16
	velocity.y *= 0.35
	if _wet:
		_spray.splash(0.3 + hard)
		SkillSounds.play(self, &"land_water", global_position, -4.0 + 9.0 * hard, 0.75)
		WaterRipples.touch(global_position, 1.4, -0.05)
	else:
		SkillSounds.play(self, sound_bump, global_position, -8.0 + 8.0 * hard, 0.6)
	Rumble.landing(-velocity.y * 2.0)
	happened.emit(&"landed")


func _leave_wake(delta: float) -> void:
	var stern: Vector3 = global_transform * Vector3(0, 0, 2.0)
	var level: float = _shape.water_level_at(stern.x, stern.z)
	stern.y = level + Swell.height_at(stern, level - _shape.height_at(stern.x, stern.z))
	var strength: float = 0.0 if flying or not _wet else smoothstep(3.0, 11.0, absf(speed)) * (1.25 if sliding > 0.0 else 1.0)
	wake.follow(stern, ahead().cross(Vector3.UP), strength, delta)
	if strength > 0.02:
		WaterRipples.touch(stern, 0.7, 0.02 * strength)


## Nods with the waves and the gas, leans into the bend.
func _spring(delta: float, pushed: Vector3) -> void:
	_pushes = _pushes.lerp(pushed.limit_length(40.0), 1.0 - exp(-8.0 * delta))
	var pace: float = absf(speed)
	# The bow stands up until the hull runs on top of the water.
	var climbs: float = 0.15 * smoothstep(2.0, 6.5, pace) * smoothstep(13.5, 7.5, pace) * gas + 0.035 * smoothstep(8.0, 14.0, pace)
	var goal := Vector3(climbs + clampf(_pushes.dot(ahead()) * 0.004, -0.09, 0.09), 0.0, clampf(_turning * pace * 0.024, -0.42, 0.42))
	if flying:
		goal.x = clampf(velocity.y * 0.045, -0.16, 0.26)
		goal.z *= 0.6
	else:
		goal.x += atan(_slopes.x) * 0.8
		goal.z += atan(_slopes.y) * 0.7
		goal.x += 0.010 * sin(_clock * 1.7)
		goal.z += 0.014 * sin(_clock * 1.25 + 1.0)
	_going += (stiff * (goal - _at) - damp * _going) * delta
	_at += _going * delta
	_at.y = clampf(_at.y, -0.18, 0.18)
