class_name Aeroplane
extends Aircraft
## The "Heugümper", a small aeroplane of about 1970 with high wings and fat
## tyres for meadows. Our own design.
## EASY: it goes where one points, never stalls, rises by itself once it is fast
## enough and keeps off slopes. FEELING: roll, pull and throttle, loops too.
## Barrel roll on one button for both. Jumping out opens the parachute.

enum Kind {EASY, FEELING}

## The mouse flies the small aeroplane too, when it flies the easy way. Box in the F1 menu.
static var by_mouse: bool = false

@export_group("On the meadow")
@export var gathers: float = 9.5
@export var brakes: float = 11.0
@export var rolls_out: float = 3.0
@export var backwards: float = 3.0
## Full gas brings it to this speed before it rises, m/s.
@export var rolls_to: float = 26.0
@export var ground_turn: float = 1.25
## So quickly it lies as the ground lies, rolling.
@export var tilts: float = 8.0
## It rises at this speed, m/s: by itself, when pulled.
@export var lifts := Vector2(15.5, 14.0)
## With feeling it rises by itself at last from here.
@export var rises_itself: float = 22.0
## Faster than this it is braked at once when the wheels touch.
@export var lands_most: float = 24.0
@export_group("Easy: back, middle, forward")
## Speed, m/s, without and with full gas.
@export var easy_pace := Vector3(24.0, 28.0, 36.0)
@export var easy_full: float = 13.0
## Angle down, radians.
@export var easy_dip := Vector3(-0.56, 0.0, 0.62)
@export var easy_turn: float = 1.05
## Higher = it turns hard already for a small way to the side of where the mouse looks.
@export var aim_turns: float = 1.9
@export var easy_bank: float = 0.95
## Metres over steep ground.
@export var easy_keeps_off: float = 11.0
@export_group("Feeling")
@export var rolls: float = 2.7
@export var pulls: float = 1.15
@export var bank_turns: float = 0.65
@export var levels: float = 0.7
@export var engine: float = 11.0
@export var drag: float = 0.0046
@export var weight: float = 9.0
## Slower than this the nose sinks.
@export var needs: float = 15.0
@export var throttle_moves: float = 0.9
@export_group("Tricks and mishaps")
@export var trick_seconds: float = 0.75
@export var trick_aside: float = 8.0
## Harder than this one is thrown out, m/s; easy: never.
@export var bears: float = 15.0
@export var sinks_most: float = 9.5
## Comes down harder than this: it hops.
@export var hops_from: float = 3.4
## The threads behind the wing tips begin and are full, m/s.
@export var trails_from := Vector2(24.0, 44.0)

var kind: Kind = Kind.EASY
var pace: float = 0.0
var body: WingedBody = _make_body()
## It rolls about this in the air and nods about that on the ground; so far its nose stands up there, radians.
var heart := Vector3(0, 1.3, 0)
var wheels := Vector3(0, 0.0, -0.75)
var stands_up: float = 0.155

var _climbs_out: bool = false
var _aim_side: float = 1.0
var _held: bool = false
var _trick: float = 0.0
var _trick_side: float = 1.0
var _hops: int = 0
var _tilt := Vector2.ZERO
## The slope under the wheels, already rounded: the land has edges, and the tilt must not start with a knock there.
var _slope_under := Vector2.ZERO
var _in_air: float = 0.0
var _trails := WingTrails.new()
var _hull := CollisionShape3D.new()


func _make_body() -> WingedBody:
	return AeroplaneBody.new()


func _make_sound() -> Node3D:
	return PlaneSound.new(self)


func _init() -> void:
	super()
	usual = 28.0
	fastest = 52.0
	seat = Vector3(0, 1.06, 0.10)
	feet = Vector3(-0.05, 0.86, -0.72)
	ways_out = [Vector3(-1.7, 0.3, 0.2), Vector3(1.7, 0.3, 0.2), Vector3(-2.4, 0.3, 1.2), Vector3(2.4, 0.3, 1.2)]
	door_text = "Fly"
	door_radius = 3.4
	tool = &"car"
	meets_from = 2.9
	camera_far = 4.2
	camera_low = -0.5
	add_child(body)
	var form := CapsuleShape3D.new()
	form.radius = 0.62
	form.height = 5.4
	_hull.shape = form
	_hull.position = Vector3(0, 1.32, 0.3)
	_hull.rotation.x = PI * 0.5
	add_child(_hull)


func _ready() -> void:
	super()
	add_child(_make_sound())
	add_child(_trails)


func put_at(at: Vector3, yaw: float) -> void:
	super(at, yaw)
	pace = 0.0
	_climbs_out = false
	_held = true
	_trick = 0.0
	_hops = 0


func shift(by: Vector3) -> void:
	super(by)
	_trails.shift(by)


func seat_space() -> Transform3D:
	return body.seat_space()


func on_wheel(side: float) -> Vector3:
	return body.on_wheel(side)


func flies_by_mouse() -> bool:
	return by_mouse and kind == Kind.EASY


## The opposite of eye_pitch(): so nothing jerks when keys and mouse take turns.
func aim(view_yaw: float, view_pitch: float) -> void:
	var off: float = angle_difference(_yaw, view_yaw)
	# Behind it: on round the same side, not to and fro.
	if absf(off) > 2.4:
		off = _aim_side * absf(off)
	elif absf(off) > 0.05:
		_aim_side = signf(off)
	steer = clampf(-off * aim_turns, -1.0, 1.0)
	var down: float = -(view_pitch + 0.12) / 0.7
	var most: Vector2 = _dips()
	nose = clampf(down / (most.y if down > 0.0 else most.x), -1.0, 1.0)


## Steepest way up and down, radians, both positive.
func _dips() -> Vector2:
	return Vector2(-easy_dip.x, easy_dip.z)


func trick(side: float) -> void:
	if flying and _trick <= 0.0:
		_trick = 1.0
		_trick_side = side
		pace += 4.0
		happened.emit(&"rolled")


func _show(delta: float) -> void:
	var rolled: float = TAU * smoothstep(0.0, 1.0, 1.0 - _trick) * -_trick_side if _trick > 0.0 else 0.0
	var lies: Basis = global_basis.inverse() * frame * Basis(Vector3.BACK, rolled)
	var pivot: Vector3 = heart
	if not flying:
		pivot = wheels
		var up: float = stands_up * smoothstep(11.0, 4.0, absf(speed))
		lies = Basis(Vector3.RIGHT, up + _tilt.x + _at.x) * Basis(Vector3.BACK, _tilt.y + _at.z)
	body.show_state(Transform3D(lies, pivot - lies * pivot + Vector3.UP * _at.y), Vector3(steer, nose if flying else 0.0, throttle if driver != null else 0.0), delta)
	_trails.follow([body.tip(-1.0), body.tip(1.0)], smoothstep(trails_from.x, trails_from.y, pace) * (0.4 + absf(bank)) if flying else 0.0)
	_trails.on = flying


func _physics_process(delta: float) -> void:
	_clock += delta
	_trick = maxf(_trick - delta / trick_seconds, 0.0)
	if driver == null:
		gas = 0.0
		steer = 0.0
		nose = 0.0
		full = false
		_leave_alone(delta)
	if flying:
		_in_air += delta
		if kind == Kind.EASY:
			_point(delta)
		else:
			_feel(delta)
		_stay_in_room(delta)
		_move()
	else:
		_roll(delta)
	_spring(delta)
	_show(delta)


# --- On the meadow -------------------------------------------------------------------

func _roll(delta: float) -> void:
	_in_air = 0.0
	if gas < 0.3:
		_held = false
	var wants: float = 0.0 if _held else gas
	throttle = move_toward(throttle, wants, delta * 2.0)
	speed = velocity.dot(ahead())
	if wants > 0.05:
		speed = move_toward(speed, rolls_to, gathers * wants * delta)
	elif brake > 0.05 and speed < 0.4:
		speed = move_toward(speed, -backwards, 4.0 * delta)
	else:
		speed = move_toward(speed, 0.0, (brakes * maxf(brake, 1.0 if driver == null else 0.0) + rolls_out) * delta)
	_steer = move_toward(_steer, steer, 5.0 * delta)
	_yaw = wrapf(_yaw - _steer * ground_turn * minf(absf(speed) / 3.0, 1.0) * lerpf(1.0, 0.35, clampf(speed / 20.0, 0.0, 1.0)) * signf(speed + 0.01) * delta, -PI, PI)
	global_basis = Basis(Vector3.UP, _yaw)
	frame = global_basis
	var ground: Dictionary = _ground(1.2, 1.0)
	if ground.is_empty():
		velocity.y -= 14.0 * delta
		if above() > 1.0 and speed > 9.0:
			_rise(0.0)
			return
	else:
		velocity.y = clampf(((ground.position as Vector3).y - global_position.y) * 12.0, -6.0, 6.0)
		var out: Vector3 = global_basis.inverse() * (ground.normal as Vector3)
		var soft: float = 1.0 - exp(-2.0 * tilts * delta)
		_slope_under = _slope_under.lerp(Vector2(atan2(out.z, out.y), atan2(-out.x, out.y)), soft)
		_tilt = _tilt.lerp(_slope_under, soft)
	velocity = ahead() * speed + Vector3.UP * velocity.y
	var wanted: Vector3 = velocity
	move_and_slide()
	_meet_walls(wanted)
	_meet_people()
	if driver == null:
		return
	var pulled: bool = kind == Kind.FEELING and nose < -0.2 and speed > lifts.y
	if pulled or wants > 0.05 and speed > (lifts.x if kind == Kind.EASY else rises_itself):
		_rise(0.17)


func _rise(up: float) -> void:
	flying = true
	pace = maxf(speed, 12.0)
	dip = -up
	bank = 0.0
	_climbs_out = up > 0.0
	_hops = 0
	_tilt = Vector2.ZERO
	_slope_under = Vector2.ZERO
	throttle = maxf(throttle, 0.8)
	frame = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, up)
	happened.emit(&"rose")


# --- Easy ----------------------------------------------------------------------------

## The stick says where to; the rest is the aeroplane's business.
func _point(delta: float) -> void:
	var push: float = _order()
	var goal: float = WingSuit._three(easy_dip, push)
	var top: float = WingSuit._three(easy_pace, push) + (easy_full if full else 0.0)
	var turn: float = steer
	var here: Vector3 = global_position
	var under: float = here.y - _floor(here)
	# Slower where one wants to land.
	if under < 14.0 and push >= 0.0 and not full and not _climbs_out:
		top = minf(top, lerpf(17.0, 26.0, under / 14.0))
	# Whoever points down wants to land, also on a gentle slope.
	var slope: Vector2 = Vector2(0.30, 0.52) if push > 0.3 else Vector2(0.14, 0.36)
	for seconds: float in [0.5, 1.1, 1.9]:
		var flat: float = maxf(pace, 18.0) * seconds
		var there: Vector3 = here + ahead() * flat
		var high: float = _floor(there)
		var steep: float = smoothstep(slope.x, slope.y, (high - _floor(here)) / flat)
		var climbs: float = atan2(here.y - easy_keeps_off * steep - high, flat)
		goal = minf(goal, maxf(climbs, -0.80))
		if climbs < -0.62 and flat > 20.0:
			# Too steep to climb over: round it, to the lower side.
			var left: float = _floor(here + ahead().rotated(Vector3.UP, 0.8) * flat)
			var right: float = _floor(here + ahead().rotated(Vector3.UP, -0.8) * flat)
			turn = -1.0 if left < right else 1.0
	if push > 0.3 and under < 4.0:
		# Just over the grass: down with it, and do not float for ever.
		var falls: float = (_floor(here) - _floor(here + ahead() * 14.0)) / 14.0
		if falls > -0.30:
			goal = maxf(goal, atan(falls) + 0.10)
	dip = lerpf(dip, goal, 1.0 - exp(-(3.4 if goal < dip else 2.4) * delta))
	bank = lerpf(bank, -turn * easy_bank, 1.0 - exp(-4.5 * delta))
	_yaw = wrapf(_yaw + bank / easy_bank * easy_turn * delta, -PI, PI)
	pace = lerpf(pace, top, 1.0 - exp(-1.1 * delta))
	throttle = lerpf(throttle, 1.0 if full else 0.65, 1.0 - exp(-3.0 * delta))
	frame = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -dip) * Basis(Vector3.BACK, bank)
	velocity = -frame.z * pace


## Forward means gas on the ground: until one lets go of it, it does not mean down.
func _order() -> float:
	if _climbs_out:
		if absf(nose) < 0.3 and _in_air > 0.3 or nose < -0.3 or above() > 25.0:
			_climbs_out = false
		else:
			return -0.45
	return nose


# --- With feeling --------------------------------------------------------------------

func _feel(delta: float) -> void:
	var push: float = _order()
	throttle = clampf(throttle + (float(more) - float(less)) * throttle_moves * delta, 0.0, 1.0)
	var holds: float = smoothstep(8.0, 24.0, pace)
	var side: float = frame.x.y
	var turning: float = -steer * rolls
	if absf(steer) < 0.1 and frame.y.y > 0.1:
		turning = -side * levels
	_at.z = lerpf(_at.z, turning, 1.0 - exp(-7.0 * delta))
	_at.x = lerpf(_at.x, -push * pulls * holds, 1.0 - exp(-7.0 * delta))
	frame = frame * Basis(Vector3.BACK, _at.z * delta) * Basis(Vector3.RIGHT, _at.x * delta)
	# On its wing it goes round.
	frame = Basis(Vector3.UP, side * bank_turns * holds * delta) * frame
	# Without speed the nose sinks, softly.
	var lost: float = smoothstep(needs * 1.15, needs * 0.7, pace)
	if lost > 0.0:
		_nod(lost * 1.1 * delta)
	frame = frame.orthonormalized()
	var front: Vector3 = -frame.z
	pace += (engine * throttle - drag * pace * pace - weight * front.y) * delta
	pace = clampf(pace, 7.0, 62.0)
	var goes: Vector3 = velocity.normalized() if velocity.length() > 1.0 else front
	velocity = goes.slerp(front, 1.0 - exp(-6.0 * delta)).normalized() * pace if goes.dot(front) > -0.9 else front * pace
	velocity.y -= lost * 5.0
	dip = -asin(clampf(front.y, -1.0, 1.0))
	bank = clampf(side, -1.0, 1.0)
	if absf(front.y) < 0.86:
		_yaw = atan2(-front.x, -front.z)


# --- Both ----------------------------------------------------------------------------

func _stay_in_room(delta: float) -> void:
	var here: Vector3 = global_position
	var out: float = room.share_out(here)
	var up: float = room.share_up(here, highest)
	if out > 0.0:
		var turn: float = room.turns_back(here, _yaw) * out * 1.5
		_yaw = wrapf(_yaw + turn * delta, -PI, PI)
		frame = Basis(Vector3.UP, turn * delta) * frame
		velocity = velocity.rotated(Vector3.UP, turn * delta)
		if kind == Kind.EASY:
			bank = lerpf(bank, clampf(turn, -1.0, 1.0) * easy_bank, 1.0 - exp(-4.0 * delta))
	if up > 0.0 and velocity.y > 0.0:
		dip = lerpf(dip, 0.0, up * minf(6.0 * delta, 1.0))
		velocity.y *= 1.0 - up
		if kind == Kind.FEELING:
			_nod(up * 1.6 * delta)


func _move() -> void:
	_pass_the_end()
	speed = pace
	global_basis = Basis(Vector3.UP, _yaw)
	if _trick > 0.0:
		velocity += ahead().cross(Vector3.UP) * _trick_side * trick_aside * sin(PI * _trick)
	if driver == null:
		velocity.y -= 4.0 * _empty
	var wanted: Vector3 = velocity
	move_and_slide()
	if get_slide_collision_count() > 0:
		_touch(wanted)
	if flying:
		_come_down(wanted)
	_meet_people()
	if driver == null and _empty > 0.4 and get_slide_collision_count() > 0:
		go_home()


## Wheels near the ground and going down?
func _come_down(wanted: Vector3) -> void:
	if wanted.y > 0.4 or _in_air < 0.25 or driver == null:
		return
	var ground: Dictionary = _ground(0.8, 0.12)
	if ground.is_empty() or (ground.normal as Vector3).y < 0.75:
		return
	_land(-wanted.dot(ground.normal), (ground.position as Vector3).y)


func _land(sinks: float, height: float) -> void:
	if kind == Kind.FEELING and (sinks > sinks_most or frame.y.y < 0.35):
		_break()
		return
	global_position.y = maxf(global_position.y, height)
	SkillSounds.play(self, sound_bump, global_position, clampf(-14.0 + sinks * 2.0, -14.0, 2.0), 0.8)
	Rumble.landing(sinks * 1.6)
	if sinks > hops_from and _hops < 2 and pace > 12.0:
		# Fat tyres: it hops, and comes down again softer.
		_hops += 1
		_in_air = 0.0
		dip = -minf(sinks * 0.02, 0.12)
		frame = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -dip)
		pace *= 0.9
		velocity = -frame.z * pace
		happened.emit(&"hopped")
		return
	flying = false
	speed = minf(pace, lands_most)
	velocity = ahead() * speed
	_going.y -= minf(sinks, 5.0) * 0.18
	_at = Vector3(-dip, 0, 0)
	_held = true
	throttle = 0.0
	_climbs_out = false
	happened.emit(&"landed")


## Rock, a house, a tree: it springs off and turns away.
func _touch(wanted: Vector3) -> void:
	var hard: float = 0.0
	var out := Vector3.UP
	for i: int in get_slide_collision_count():
		var normal: Vector3 = get_slide_collision(i).get_normal()
		if -wanted.dot(normal) > hard:
			hard = -wanted.dot(normal)
			out = normal
	if hard < 0.6 or out.y > 0.75:
		return
	if kind == Kind.FEELING and hard > bears and driver != null:
		_break()
		return
	var goes: Vector3 = wanted + out * (hard * 1.35 + 3.0)
	var flat := Vector3(goes.x, 0, goes.z)
	if flat.length() > 1.0:
		_yaw = atan2(-flat.x, -flat.z)
	dip = minf(dip, -0.12)
	pace = maxf(goes.length() * 0.8, 17.0)
	bank = 0.0
	frame = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -dip)
	velocity = -frame.z * pace
	if _clock - _last_bump > 0.25:
		_last_bump = _clock
		SkillSounds.play(self, sound_bump, global_position, clampf(-6.0 + hard * 0.6, -6.0, 6.0))
		Rumble.hit(clampf(hard / 20.0, 0.3, 1.0))
	happened.emit(&"bumped")


func _spring(delta: float) -> void:
	if flying:
		if kind == Kind.EASY:
			_at = _at.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
		_going = Vector3.ZERO
		return
	_going += (stiff * -_at - damp * _going) * delta
	_at += _going * delta
	_at.y = clampf(_at.y, -0.16, 0.12)
