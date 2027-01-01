class_name Skiing
extends OtherWay
## Wooden skis without steel edges. Gravity pulls, the skis glide along
## themselves and grip sideways, and the lean of the body makes the turn.
## Slope comes from the land, snow and cold from Weather.
##
## Forward: push, climb, and when it runs by itself crouch against the wind.
## Left, right: lean into a turn, step round when slow. Back: snow plough.
## Run: telemark, tighter and steadier; across a slope: step up sideways.
## Jump: hold to crouch, let go to spring. Put away: take the skis off.

enum State {GLIDE, AIR, FALLEN, RISING}

@export_group("Glide")
@export var gravity: float = 9.8
## Friction on a trodden lane, in deep snow, and on ground without snow.
@export var packed_friction: float = 0.035
@export var deep_friction: float = 0.075
@export var bare_friction: float = 0.42
## Added when the snow melts, and in biting cold.
@export var wet_friction: float = 0.055
@export var cold_friction: float = 0.03
## Wind of the ride: loss = this times speed squared.
@export var upright_drag: float = 0.0125
@export var crouched_drag: float = 0.0082
@export var needed_snow: float = 0.22
@export_group("Turns")
## Furthest lean, radians, and how fast the body gets there.
@export var most_lean: float = 0.60
@export var telemark_lean: float = 0.80
@export var lean_speed: float = 3.4
## Long wooden skis do not turn tighter than this, metres.
@export var tightest_turn: float = 7.0
@export var telemark_turn: float = 4.6
## Turning on the spot with small steps, radians per second.
@export var step_turn: float = 1.35
## Turning the skis out of the way they run, in the plough.
@export var skid_turn: float = 2.1
## Hold against slipping sideways, m/s².
@export var grip: float = 9.5
@export var plough_brake: float = 5.6
@export_group("Climb")
@export var push_speed: float = 3.1
@export var hard_push_speed: float = 4.4
@export var push: float = 2.6
## Straight up without slipping back up to this rise, metres per metre.
@export var stride_rise: float = 0.15
@export var steepest_rise: float = 0.85
@export var herringbone_speed: float = 1.15
@export var sidestep_speed: float = 0.42
@export_group("Jump and fall")
@export var jump_speed: float = 1.6
@export var crouched_jump_speed: float = 3.3
## The ground may fall away so far below in the next moment, metres, before the skis leave it.
@export var legs_reach: float = 0.22
## Hitting something at this speed, or the ground at that, throws the skier over, m/s.
@export var crash_speed: float = 3.8
@export var hard_landing: float = 7.2
@export var fall_brake: float = 5.5

const GRAVITY_LOOK: float = 0.30
const PUSH_SECONDS: float = 1.15

var state: State = State.GLIDE
var yaw: float = 0.0
## Radians to the right; how open the plough is, how deep the crouch, how much telemark, 0-1.
var lean: float = 0.0
var plough: float = 0.0
var crouch: float = 0.0
var telemark: float = 0.0
## Herringbone and sidesteps, 0-1; side of the sidestep.
var herringbone: float = 0.0
var sidestep: float = 0.0
var uphill_side: float = 1.0
var pushing: float = 0.0
## Rhythm of pushes and steps, radians.
var beat: float = 0.0
## Speed along the skis and sideways, m/s; how much snow flies, 0-1.
var speed: float = 0.0
var slip: float = 0.0
var spray: float = 0.0
var normal := Vector3.UP
var state_time: float = 0.0
## Metres in the air of the last jump, and its hardest knock.
var air_time: float = 0.0
var knock: float = 0.0
## 1 = steady, 0 = arms flailing.
var balance: float = 1.0
var snow: float = 1.0
## Side on which the skier fell.
var fall_side: float = 1.0

var _gear: SkiGear
var _pose: SkiPose
var _effects: SkiEffects
var _loaded: float = 0.0
var _warned: bool = false


## What the pose reads and the physics changes.
var _between: Between


func _init() -> void:
	runs_smooth = true
	paints_itself = true
	process_priority = -1


func goes_far() -> bool:
	return true


func is_steady() -> bool:
	return state == State.GLIDE


func _begin() -> void:
	yaw = figure.global_rotation.y
	player.floor_max_angle = deg_to_rad(74.0)
	player.floor_stop_on_slope = false
	_gear = SkiGear.new()
	add_child(_gear)
	_pose = SkiPose.new(self, _gear)
	_effects = SkiEffects.new()
	_effects.skis = self
	add_child(_effects)
	_feel_ground(1.0)
	_pose.set_up()
	stand_ready()
	_between = Between.new(self, [&"lean", &"plough", &"crouch", &"telemark", &"herringbone", &"sidestep", &"pushing", &"beat", &"speed", &"slip", &"spray", &"knock", &"balance", &"normal"], [&"yaw"])


func _end() -> void:
	player.velocity = level(player.velocity).limit_length(player.run_speed)


func _advance(delta: float) -> void:
	state_time += delta
	knock = maxf(knock - delta * 2.5, 0.0)
	var wish: Vector2 = stick() if state != State.FALLEN and state != State.RISING else Vector2.ZERO
	if Input.is_action_just_pressed(&"put_away") or _in_water():
		if absf(speed) < 2.0 or _in_water():
			player.on_foot()
			return
		Prompt.tell("Too fast to take them off")
	match state:
		State.GLIDE:
			_glide(delta, wish)
		State.AIR:
			_fly(delta, wish)
		State.FALLEN:
			_tumble(delta)
		State.RISING:
			_rise(delta)
	if player.other_way != self:
		return
	figure.global_rotation.y = yaw
	_between.step()
	survival.effort = clampf(maxf(maxf(pushing * 0.55 * (1.5 if Input.is_action_pressed(&"run") else 1.0), herringbone * 0.8), maxf(sidestep * 0.7, telemark * 0.35)), 0.0, 1.0)


func _picture(delta: float) -> void:
	_between.lend()
	_pose.advance(delta)
	_effects.live(delta)
	_look(delta)
	_between.back()


## The two skis, for tracks and tests.
func ski_places() -> Array[Transform3D]:
	return _pose.skis


# --- On the snow --------------------------------------------------------------------

func _glide(delta: float, wish: Vector2) -> void:
	_feel_ground()
	var run: bool = Input.is_action_pressed(&"run") and survival.can_run()
	var v: Vector3 = player.velocity
	v -= normal * v.dot(normal)
	var fast: float = v.length()
	_turn(delta, wish, run, fast)
	var ahead: Vector3 = _along(yaw)
	var right: Vector3 = ahead.cross(normal)
	var rise: float = ahead.y / maxf(level(ahead).length(), 0.1)
	var pull: Vector3 = Vector3.DOWN * gravity
	pull -= normal * pull.dot(normal)
	var along: float = v.dot(ahead) + pull.dot(ahead) * delta
	var side: float = v.dot(right) + pull.dot(right) * delta

	# The ground holds the skis back.
	plough = move_toward(plough, maxf(-wish.y, 0.0), delta * 3.2)
	along = move_toward(along, 0.0, _friction() * gravity * normal.y * delta)
	along = move_toward(along, 0.0, plough * plough_brake * normal.y * smoothstep(0.0, 0.8, absf(along) + 0.2) * delta)
	along -= along * absf(along) * lerpf(upright_drag, crouched_drag, crouch) * delta
	var hold: float = lerpf(grip, grip * 1.35, telemark) * lerpf(1.0, 0.62, plough) * lerpf(0.75, 1.0, snow)
	var before: float = side
	side = move_toward(side, 0.0, hold * delta)
	slip = lerpf(slip, side, 1.0 - exp(-14.0 * delta))
	# What the edges catch goes on along the skis, a little is lost in the snow.
	along += signf(along) * (absf(before) - absf(side)) * absf(before) / maxf(fast, 1.0) * 0.72 * (1.0 - plough)

	along = _push_on(delta, wish, run, along, rise)
	if along < 0.0 and rise > 0.0:
		along = move_toward(along, 0.0, 6.0 * delta)  # the heels dig in
	var step: Vector3 = _step_up(delta, run, fast, right)
	v = ahead * along + right * side
	if _let_fly(delta, v):
		return
	player.floor_snap_length = 0.5
	_move(v + step)
	_bump(v + step)
	var after: Vector3 = player.velocity - normal * player.velocity.dot(normal)
	speed = after.dot(ahead)
	spray = lerpf(spray, clampf((absf(slip) * 0.22 + plough * absf(speed) * 0.09 + absf(lean) * absf(speed) * 0.045 - 0.05) * snow, 0.0, 1.0), 1.0 - exp(-9.0 * delta))
	_keep_balance(delta)
	if absf(speed) > 7.0:
		did.emit(&"fast")
	if plough > 0.6 and absf(speed) < 0.6 and fast > 0.5:
		did.emit(&"stopped")


func _turn(delta: float, wish: Vector2, run: bool, fast: float) -> void:
	var carving: float = smoothstep(1.2, 3.6, fast)
	telemark = move_toward(telemark, 1.0 if run and carving > 0.3 and pushing < 0.3 else 0.0, delta * 3.0)
	var goal: float = wish.x * lerpf(most_lean, telemark_lean, telemark) * carving
	lean = lerpf(lean, goal, 1.0 - exp(-lean_speed * lerpf(1.0, 0.72, smoothstep(6.0, 18.0, fast)) * delta))
	var turning: float = gravity * tan(lean) / maxf(fast, 2.0)
	var most: float = fast / lerpf(tightest_turn, telemark_turn, telemark)
	turning = clampf(turning, -most, most)
	turning = lerpf(wish.x * step_turn, turning, carving) + wish.x * plough * skid_turn * smoothstep(0.8, 3.0, fast)
	yaw = wrapf(yaw - turning * delta, -PI, PI)
	if absf(lean) > 0.3 and fast > 4.0:
		did.emit(&"turned")
	if absf(wish.x) > 0.3 and carving < 0.3:
		beat += delta * 5.0


## Stick and poles, or crouching when gravity does more than arms can.
func _push_on(delta: float, wish: Vector2, run: bool, along: float, rise: float) -> float:
	var forward: float = maxf(wish.y, 0.0)
	var climbs: bool = rise > stride_rise and along < 1.6
	herringbone = move_toward(herringbone, 1.0 if climbs and rise < steepest_rise else 0.0, delta * 3.0)
	var top: float = (hard_push_speed if run else push_speed) * survival.speed_factor() * clampf(1.0 - rise * 3.6, 0.35, 1.5) * lerpf(0.55, 1.0, snow)
	var needed: bool = forward > 0.1 and along < top
	crouch = move_toward(crouch, maxf(_loaded, forward * smoothstep(5.0, 7.5, along)), delta * 3.0)
	pushing = move_toward(pushing, forward if needed and not climbs else 0.0, delta * 4.0)
	if climbs:
		# The inner edges hold against the slope.
		along += gravity * rise / sqrt(1.0 + rise * rise) * delta * herringbone
		if forward > 0.1 and rise < steepest_rise:
			beat += delta * TAU / PUSH_SECONDS * 0.9
			did.emit(&"climbed")
			var pace: float = herringbone_speed * lerpf(1.0, 0.45, smoothstep(0.2, 0.7, rise)) * survival.speed_factor()
			return lerpf(along, forward * pace * (0.55 + 0.9 * maxf(sin(beat * 2.0), 0.0)), 1.0 - exp(-9.0 * delta))
		if absf(along) < 1.2 and rise < steepest_rise:
			return move_toward(along, 0.0, 9.0 * delta)
		return along
	if needed:
		beat += delta * TAU / PUSH_SECONDS
		# One strong push of the pole and a long glide after it.
		return minf(along + forward * push * (0.35 + 1.5 * pow(maxf(sin(beat), 0.0), 2.0)) * delta, maxf(top, along)) if along > -0.5 else along + push * delta
	if along < 0.35 and rise > -0.06 and forward < 0.1:
		return move_toward(along, 0.0, 1.5 * delta)
	return along


## Across the slope, ski by ski uphill.
func _step_up(delta: float, run: bool, fast: float, right: Vector3) -> Vector3:
	var works: bool = run and fast < 1.1 and absf(right.y) > 0.10 and absf(right.y) < 0.72 and stick().y < 0.3
	if works:
		uphill_side = signf(right.y)
		beat += delta * 5.2
		did.emit(&"climbed")
	sidestep = move_toward(sidestep, 1.0 if works else 0.0, delta * 4.0)
	return right * uphill_side * sidestep_speed * sidestep * survival.speed_factor() * (0.5 + 0.8 * absf(sin(beat))) if works else Vector3.ZERO


## Crouch, spring, or simply run out over an edge.
func _let_fly(delta: float, v: Vector3) -> bool:
	if Input.is_action_pressed(&"jump"):
		_loaded = move_toward(_loaded, 1.0, delta * 2.6)
	var springs: bool = Input.is_action_just_released(&"jump")
	const SOON: float = 0.24
	var there: Vector3 = player.global_position + v * SOON
	var free_height: float = there.y - gravity * SOON * SOON * 0.5
	var hit: Dictionary = ground_under(there, 1.5, 4.0)
	var drops: float = free_height - (hit.position.y if not hit.is_empty() else there.y - 4.0)
	if not springs and drops < legs_reach:
		return false
	if springs:
		v += (normal + Vector3.UP).normalized() * lerpf(jump_speed, crouched_jump_speed, _loaded)
		survival.spend(0.03)
	_loaded = 0.0
	air_time = 0.0
	_enter(State.AIR)
	player.floor_snap_length = 0.0
	player.velocity = v
	player.move_and_slide()
	return true


## The engine forgets how fast a body on the ground sinks; skis must not.
func _move(v: Vector3) -> void:
	player.velocity = v
	player.move_and_slide()
	for i: int in player.get_slide_collision_count():
		var n: Vector3 = player.get_slide_collision(i).get_normal()
		if n.y < 0.45 and v.dot(n) < 0.0:
			v -= n * v.dot(n)
	player.velocity = v


func _friction() -> float:
	var at: Vector3 = player.global_position
	var packed: float = smoothstep(2.2, 0.8, shape.trodden_distance(at.x, at.z))
	var warmth: float = Weather.temperature_at(at.y)
	var value: float = lerpf(deep_friction, packed_friction, packed)
	value += wet_friction * smoothstep(0.0, 4.0, warmth) + cold_friction * smoothstep(-9.0, -20.0, warmth)
	return lerpf(bare_friction, value, snow)


func _feel_ground(how_quick: float = 0.35) -> void:
	var at: Vector3 = player.global_position
	snow = 1.0 if SkiSnow.everywhere else smoothstep(needed_snow * 0.6, needed_snow * 1.5, Weather.snow_cover_at(at.y))
	var hit: Dictionary = ground_under(at, 0.7, 1.4)
	var found := Vector3.UP
	if not hit.is_empty():
		# The stored land is smoother than its triangles.
		found = shape.normal_at(at.x, at.z) if absf(hit.position.y - shape.height_at(at.x, at.z)) < 0.12 else hit.normal
	# lerp, not slerp: when almost nothing is left to turn, slerp cannot work out its axis.
	normal = normal.lerp(found, how_quick).normalized() if normal.dot(found) > 0.3 else found
	if snow < 0.3 and not _warned:
		_warned = true
		Prompt.tell("Not enough snow: the skis stick", 3.5)


func _keep_balance(delta: float) -> void:
	var fast: float = absf(speed)
	var worse: float = smoothstep(17.0, 26.0, fast) * 0.5 * (1.0 - 0.6 * crouch) + smoothstep(4.5, 9.0, absf(slip)) * 0.9
	worse += (1.0 - snow) * smoothstep(3.0, 7.0, fast) * 1.6
	balance = clampf(balance - worse * delta + (0.55 + 0.35 * telemark) * delta, 0.0, 1.0)
	if balance <= 0.0:
		fall()


## A wall, a tree or a fence.
func _bump(wanted: Vector3) -> void:
	var lost: float = 0.0
	for i: int in player.get_slide_collision_count():
		var hit: KinematicCollision3D = player.get_slide_collision(i)
		if hit.get_normal().y < 0.45:
			lost = maxf(lost, -wanted.dot(hit.get_normal()))
	if lost > crash_speed:
		knock = 1.0
		_effects.thud(lost)
		fall()


# --- In the air ------------------------------------------------------------------------

func _fly(delta: float, wish: Vector2) -> void:
	air_time += delta
	var v: Vector3 = player.velocity + Vector3.DOWN * gravity * delta
	yaw = wrapf(yaw - wish.x * 1.1 * delta, -PI, PI)
	lean = lerpf(lean, 0.0, 1.0 - exp(-3.0 * delta))
	crouch = move_toward(crouch, 0.35, delta * 2.0)
	plough = move_toward(plough, 0.0, delta * 3.0)
	spray = 0.0
	slip = 0.0
	player.velocity = v
	player.move_and_slide()
	if player.is_on_floor() or player.get_slide_collision_count() > 0 and state_time > 2.0:
		_come_down(v)


func _come_down(v: Vector3) -> void:
	normal = player.get_floor_normal() if player.is_on_floor() else Vector3.UP
	var hard: float = -v.dot(normal)
	var flat: Vector3 = level(v)
	var askew: float = absf(angle_difference(atan2(-flat.x, -flat.z), yaw)) if flat.length() > 3.0 else 0.0
	knock = clampf(hard / hard_landing, 0.0, 1.0)
	_enter(State.GLIDE)
	if air_time > 0.25:
		_effects.thud(hard)
	player.velocity = v - normal * v.dot(normal)
	# Deep snow is a soft bed; a steep landing takes the blow away by itself.
	if hard > hard_landing or askew > 0.95:
		fall()
	elif air_time > 0.35:
		did.emit(&"jumped")
		balance = minf(balance, 1.0 - 0.6 * smoothstep(3.5, hard_landing, hard) - 0.5 * askew)


# --- Down and up again --------------------------------------------------------------------

func fall() -> void:
	if state == State.FALLEN:
		return
	fall_side = signf(lean) if absf(lean) > 0.1 else (1.0 if slip >= 0.0 else -1.0)
	_enter(State.FALLEN)
	_effects.burst(clampf(absf(speed) / 8.0, 0.4, 1.0))
	survival.spend(0.08)
	survival.dampness = minf(survival.dampness + 0.08 * snow, 1.0)
	did.emit(&"fell")


func _tumble(delta: float) -> void:
	_feel_ground()
	var v: Vector3 = player.velocity
	if player.is_on_floor():
		v -= normal * v.dot(normal)
		var pull: Vector3 = Vector3.DOWN * gravity
		v += (pull - normal * pull.dot(normal)) * delta
		v = v.move_toward(Vector3.ZERO, (fall_brake + gravity * 0.35) * delta)
	else:
		v += Vector3.DOWN * gravity * delta
	player.floor_snap_length = 0.3
	_move(v)
	speed = player.velocity.length()
	lean = lerpf(lean, 0.0, 1.0 - exp(-4.0 * delta))
	plough = 0.0
	pushing = 0.0
	telemark = 0.0
	crouch = 0.0
	herringbone = 0.0
	sidestep = 0.0
	slip = 0.0
	spray = clampf(speed / 6.0, 0.0, 1.0) * snow
	# Skis across the slope, or one slides off again.
	var flat := level(normal)
	if flat.length() > 0.08:
		var across: float = atan2(-flat.z, flat.x)
		if absf(angle_difference(yaw, across)) > PI * 0.5:
			across += PI
		yaw = lerp_angle(yaw, across, 1.0 - exp(-2.6 * delta))
	if state_time > 1.3 and speed < 0.5 or state_time > 9.0:
		player.velocity = Vector3.ZERO
		_enter(State.RISING)


func _rise(_delta: float) -> void:
	player.velocity = Vector3.ZERO
	speed = 0.0
	spray = 0.0
	if state_time > 1.25:
		balance = 1.0
		_enter(State.GLIDE)


func _enter(what: State) -> void:
	state = what
	state_time = 0.0


# --- Helpers --------------------------------------------------------------------------------

## Direction of the skis on the slope.
func _along(at_yaw: float) -> Vector3:
	var flat: Vector3 = heading(at_yaw)
	return (flat - normal * flat.dot(normal)).normalized()


func _in_water() -> bool:
	var at: Vector3 = player.global_position
	return shape.water_depth_at(at.x, at.z) > 0.35 and at.y < shape.water_level_at(at.x, at.z)


func _look(delta: float) -> void:
	var flat: Vector3 = level(player.velocity)
	var goal: float = atan2(-flat.x, -flat.z) if flat.length() > 2.0 else yaw
	var fast: float = flat.length()
	var falling: float = -player.velocity.y / maxf(fast, 1.0) if fast > 2.0 else 0.0
	lead_camera(delta, goal, -0.10 - clampf(falling, -0.3, 0.7) * GRAVITY_LOOK, lerpf(0.8, 1.5, smoothstep(2.0, 12.0, fast)))
	ease_camera(delta, &"extra_distance", 1.3 + 1.5 * smoothstep(3.0, 18.0, fast), 1.6)
	rig.set("rush", 8.0 * smoothstep(7.0, 20.0, fast))
