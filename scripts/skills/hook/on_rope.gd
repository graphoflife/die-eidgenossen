class_name OnRope
extends OtherWay
## The body on the rope of the grapnel: pulled straight there, or swinging below
## it, and the flight afterwards until the feet touch something. Hooking throws
## and draws the rope.

enum State {PULL, HANG, SWING, FLY}

@export_group("Pull")
@export var pull_speed: float = 24.0
@export var pull_gain: float = 110.0
@export var climbs: float = 11.0
## Without coming closer for so long, one lets go.
@export var stuck_seconds: float = 0.35
@export_group("Swing")
@export var swing_gravity: float = 17.0
## The stick gives so much swing, and the first step off the ground.
@export var swing_push: float = 9.0
@export var first_push: float = 5.0
@export var fastest: float = 16.0
@export var reel_speed: float = 10.0
@export var shortest: float = 2.6
## Slack is taken in down to this length, metres.
@export var tightest: float = 5.0
## The feet pass so high above the ground below the hook, if the rope can be that short.
@export var clear: float = 0.7
@export_group("Letting go")
@export var gravity: float = 14.0
@export var leap_up: float = 4.2
## The leap adds nothing beyond this, or one flies out of sight.
@export var leap_most: float = 9.0
@export var steering: float = 9.0
## Faster than this one rolls off on landing.
@export var rolls_from: float = 8.5

## The body passes an edge so far in front of it, metres.
const IN_FRONT: float = 0.42
## Hands above the feet, metres.
const HANDS: float = 1.95

var hold: HookHold
var state: State = State.FLY
## Rope between the hook and the hands.
var long: float = 0.0
var way := Vector3.FORWARD

var _wanted: float = 0.0
var _speed: float = 0.0
var _least: float = INF
var _stuck: float = 0.0
var _for: float = 0.0
var _fast: float = 0.0
var _axis := Vector3.UP


func _init() -> void:
	keeps_skill = true


func hands_needed() -> int:
	return 0


func on_the_rope() -> bool:
	return state != State.FLY


## The hook has caught. swings: hang below it instead of being pulled there.
func catch(what: HookHold, swings: bool) -> void:
	hold = what
	_for = 0.0
	_stuck = 0.0
	_least = INF
	_speed = maxf(player.velocity.length(), 9.0)
	way = level(hold.at - player.global_position).normalized() if level(hold.at - player.global_position).length() > 0.3 else -figure.global_basis.z
	var over: float = hold.at.y - player.global_position.y
	if not swings or over < HANDS + shortest * 0.7:
		state = State.PULL
		return
	state = State.SWING
	long = hold.at.distance_to(_hands())
	_wanted = long * 0.92
	var below: Dictionary = ground_under(hold.at + hold.normal * 0.4, 0.0, 60.0)
	if not below.is_empty():
		_wanted = minf(_wanted, hold.at.y - below.position.y - HANDS - clear)
	_wanted = maxf(_wanted, shortest)
	if level(player.velocity).length() < first_push:
		player.velocity += way * first_push


func let_go() -> void:
	if state == State.FLY:
		return
	if state == State.SWING:
		player.velocity.y = maxf(minf(player.velocity.y, leap_most), minf(player.velocity.y + leap_up, leap_most))
		player.velocity += way * signf(player.velocity.dot(way)) * 1.5
	elif state == State.HANG:
		player.velocity = hold.normal * 3.5 + Vector3.UP * 5.5
	state = State.FLY
	_for = 0.0


## Down, without a leap.
func drop() -> void:
	state = State.FLY
	_for = 0.0


func _begin() -> void:
	motion.given.plain()
	player.floor_snap_length = 0.0
	player.sneaking = false


func _hands() -> Vector3:
	return player.global_position + Vector3.UP * HANDS


func _advance(delta: float) -> void:
	_for += delta
	if state != State.FLY:
		if Input.is_action_just_pressed(&"jump"):
			let_go()
		elif Input.is_action_just_pressed(&"sneak") and state != State.PULL:
			drop()
	match state:
		State.PULL:
			_pull(delta)
		State.HANG:
			player.velocity = (_goal() - player.global_position) * 9.0
			player.move_and_slide()
		State.SWING:
			_swing(delta)
		State.FLY:
			_fly(delta)
	if player.other_way != self:
		return
	_fast = lerpf(_fast, smoothstep(6.0, 18.0, player.velocity.length()), 1.0 - exp(-6.0 * delta))
	rig.set("extra_distance", 1.6 * _fast)
	rig.set("rush", 9.0 * _fast)
	_turn(delta)
	_pose(delta)


# --- Pulled there -------------------------------------------------------------------

## Where the feet are to come.
func _goal() -> Vector3:
	if hold.stand != Vector3.INF:
		return hold.stand
	if hold.normal.y < -0.5:
		return hold.at + Vector3.DOWN * (HANDS + 0.35)
	return hold.at + level(hold.normal).normalized() * 0.42 + Vector3.DOWN * (HANDS - 0.15)


func _pull(delta: float) -> void:
	var goal: Vector3 = _goal()
	var stands: bool = hold.stand != Vector3.INF
	var to: Vector3 = goal + (Vector3.UP * 0.12 if stands else Vector3.ZERO) - player.global_position
	if stands and hold.normal.y < HookHold.FLAT and player.global_position.y < goal.y:
		# First up in front of the edge, then over it.
		var before: Vector3 = hold.at + level(hold.normal).normalized() * IN_FRONT
		to = Vector3(before.x, goal.y + 0.25, before.z) - player.global_position
	var far: float = to.length()
	_speed = minf(move_toward(_speed, pull_speed, pull_gain * delta), 6.0 + far * 7.0)
	if (not stands or player.global_position.y >= goal.y) and far < maxf(_speed * delta * 1.3, 0.22):
		_arrive(stands)
		return
	if far < _least - 0.02:
		_least = far
		_stuck = 0.0
	else:
		_stuck += delta
	player.velocity = to / far * _speed
	if stands and player.is_on_wall() and player.global_position.y < goal.y + 0.05:
		# The wall is in the way: up along it, then over its edge.
		player.velocity = Vector3.UP * climbs - player.get_wall_normal() * 0.5
		_stuck = maxf(_stuck - delta * 0.7, 0.0)
	player.move_and_slide()
	if _stuck > stuck_seconds:
		_stuck = 0.0
		if stands or far > 1.6:
			player.velocity = Vector3.UP * 2.0
			drop()
		else:
			state = State.HANG


func _arrive(stands: bool) -> void:
	if not stands:
		state = State.HANG
		player.velocity = Vector3.ZERO
		return
	player.global_position = hold.stand + Vector3.UP * 0.02
	player.velocity = level(player.velocity).limit_length(0.0 if hold.narrow else 3.5)
	Rumble.landing(6.0)
	SkillSounds.play(self, &"land_dirt", player.global_position, -6.0)
	state = State.FLY
	player.on_foot()


# --- Swinging -----------------------------------------------------------------------

func _swing(delta: float) -> void:
	var v: Vector3 = player.velocity
	v.y -= swing_gravity * delta
	var wish: Vector3 = _wish()
	var out: Vector3 = (_hands() - hold.at).normalized()
	v += (wish - out * wish.dot(out)) * swing_push * delta
	long = move_toward(long, _wanted, reel_speed * delta)
	# A slack rope is taken in, so that it always carries.
	long = minf(long, maxf(_hands().distance_to(hold.at) + 0.05, tightest))
	var next: Vector3 = _hands() + v * delta - hold.at
	var over: float = next.length() - long
	if over > 0.0:
		out = next.normalized()
		# Only what pulls away from the hook is taken, never the swing itself.
		v -= out * maxf(v.dot(out), 0.0)
		v -= out * minf(over / delta, reel_speed)
	player.velocity = v.limit_length(fastest)
	player.move_and_slide()
	if player.is_on_wall() and _for > 0.15:
		if hold.stand != Vector3.INF and absf(player.get_wall_normal().y) < 0.5 and hold.at.distance_to(_hands()) < long + 1.0 and level(hold.at - player.global_position).length() < 1.2:
			# It hangs on this very wall: up.
			_speed = climbs
			_least = INF
			state = State.PULL
		elif _climbs_edge():
			return
	if player.is_on_floor() and _for > 0.6 and wish.length() < 0.2 and level(player.velocity).length() < 1.5:
		drop()


## Whoever swings against an edge and pushes on gets up there by the usual climbing.
func _climbs_edge() -> bool:
	var wish: Vector3 = _wish()
	if wish.length() < 0.3 or -player.get_wall_normal().dot(wish) < 0.2:
		return false
	if not player.moves.try_ledge(wish.normalized(), player.climb_height, false):
		return false
	player.on_foot()
	return true


# --- In the air afterwards -------------------------------------------------------------

func _fly(delta: float) -> void:
	var v: Vector3 = player.velocity
	v.y -= gravity * delta
	var flat: Vector3 = level(v)
	var wish: Vector3 = _wish()
	if wish.length() > 0.1:
		var most: float = maxf(flat.length(), 7.0)
		flat = (flat + wish * steering * delta).limit_length(most)
	player.velocity = Vector3(flat.x, v.y, flat.z)
	player.move_and_slide()
	if player.is_on_floor() and v.y <= 0.0:
		_land(flat)
	elif player.is_on_wall() and _for > 0.1 and wish.length() > 0.3 and -player.get_wall_normal().dot(wish) > 0.2:
		_climbs_edge()
	elif shape.water_level_at(player.global_position.x, player.global_position.z) > player.global_position.y + 0.8:
		player.on_foot()


func _land(flat: Vector3) -> void:
	player.on_foot()
	Rumble.landing(6.0)
	if flat.length() > rolls_from:
		player.moves.roll(flat, flat.length() * 0.8)
	else:
		player.velocity = flat


func _wish() -> Vector3:
	var pushed: Vector2 = stick()
	return Basis(Vector3.UP, rig.rotation.y) * Vector3(pushed.x, 0.0, -pushed.y)


# --- Looks ------------------------------------------------------------------------------

func _turn(delta: float) -> void:
	var ahead: Vector3 = way
	if state == State.FLY and level(player.velocity).length() > 2.0:
		ahead = level(player.velocity)
	elif state == State.HANG and hold.normal.y > -0.5:
		ahead = -level(hold.normal)
	elif state == State.SWING:
		var wish: Vector3 = _wish()
		if wish.length() > 0.5:
			way = way.slerp(wish.normalized(), minf(2.5 * delta, 1.0)) if way.dot(wish) > -0.9 else way.rotated(Vector3.UP, 0.1)
			way = level(way).normalized()
	figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-ahead.x, -ahead.z), 1.0 - exp(-11.0 * delta))


## The body hangs along the rope, the legs come after.
func _pose(delta: float) -> void:
	var pose: GivenPose = motion.given
	var goal := Vector3.UP
	if on_the_rope():
		goal = (figure.global_basis.inverse() * (hold.at - player.global_position - Vector3.UP)).normalized()
		var most: float = 0.95 if state == State.PULL else 0.8
		if goal.angle_to(Vector3.UP) > most:
			goal = Vector3.UP.slerp(goal, most / goal.angle_to(Vector3.UP))
	_axis = _axis.slerp(goal, 1.0 - exp(-12.0 * delta)).normalized()
	var turn := Quaternion(Vector3.UP, _axis)
	pose.turn = turn
	pose.hips = Vector3(0, 0.98, 0)
	var speed: float = player.velocity.dot(-figure.global_basis.z)
	var trail: float = clampf(speed * 0.028, -0.35, 0.35) if state in [State.SWING, State.FLY] else 0.18 * float(state == State.PULL)
	var tucked: float = 0.16 if state == State.PULL else 0.28 if state == State.FLY else 0.08
	pose.curl = 6.0
	pose.head = -14.0 if on_the_rope() else 4.0
	pose.closed = 1.0 if on_the_rope() else 0.5
	for i: int in 2:
		var side: float = i * 2.0 - 1.0
		pose.ankles[i] = pose.hips + turn * Vector3(side * 0.10, -0.86 + tucked * (1.5 - i), trail * (0.6 + 0.7 * i))
		pose.tilts[i] = -0.5
		pose.elbows[i] = turn * Vector3(side * 0.8, -0.5, 0.3) if on_the_rope() else Vector3(side * 0.2, -1.0, 0.7)
		if on_the_rope():
			pose.hands[i] = pose.hips + turn * Vector3(side * 0.04, 0.96 + 0.10 * i, -0.22)
		else:
			pose.hands[i] = pose.hips + Vector3(side * 0.52, 0.42 + 0.12 * i, -0.18)
