class_name OnRope
extends OtherWay
## The body on the rope of the grapnel: pulled to the wall just below an edge, where the
## hands catch it and one climbs over; or hanging or swinging where there is no edge; and
## the flight afterwards until the feet touch something. Hooking throws and draws the rope.

enum State {PULL, HANG, EDGE, SWING, FLY}

@export_group("Pull")
@export var pull_speed: float = 24.0
@export var pull_gain: float = 110.0
@export var climbs: float = 11.0
## Without coming closer for so long, one lets go.
@export var stuck_seconds: float = 0.35
@export_group("Edge")
## Feet below the edge while one hangs there, metres, and the body in front of the wall.
@export var hangs_below: float = 1.93
@export var before_wall: float = 0.42
## Whoever keeps forwards pressed climbs on after this moment.
@export var flows_after: float = 0.07
## Swinging slowly just below an edge for so long, the hands take hold of it.
@export var grabs_after: float = 0.35
## The body swings against the wall and the knees take it up.
@export var catch_stiff: float = 150.0
@export var catch_damp: float = 15.0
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

## With less room below the edge one does not hang, but climbs on at once, metres.
const ROOM_TO_HANG: float = 1.80
## Faces that lean back more than this: the same, share of straight up.
const LEANS: float = 0.35
## Hands above the feet, metres.
const HANDS: float = 1.95
## At the edge the hips hang so far below it and so far ahead, metres: the arms are long, but reach it.
const HANGS := Vector2(0.93, 0.05)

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
var _axis := Vector3.UP
## Feet while hanging at the edge.
var _place := Vector3.ZERO
var _grabs: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How far each foot is from the wall, INF = it hangs in the air.
var _walls: Array[float] = [INF, INF]
var _pressed_in: float = 0.0
var _still: float = 0.0
var _presses: float = 0.0
var _was_back: bool = false
## From the pose before into this one, 0 to 1.
var _mix: float = 1.0
var _mix_seconds: float = 0.12
var _from_pose: Array[Vector3] = []


func _init() -> void:
	keeps_skill = true
	runs_smooth = true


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
	if hold.edge != Vector3.INF:
		way = hold.into if level(hold.at - player.global_position).length() < 1.0 else way
		_find_place()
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
			if state == State.EDGE:
				_climb()
				return
			let_go()
		elif Input.is_action_just_pressed(&"sneak") and state != State.PULL:
			drop()
	match state:
		State.PULL:
			_pull(delta)
		State.HANG:
			player.velocity = (_goal() - player.global_position) * 9.0
			player.move_and_slide()
			if _to_edge() and player.global_position.distance_to(_place) < 0.25:
				_catch_edge()
		State.EDGE:
			_hang_at_edge(delta)
		State.SWING:
			_swing(delta)
		State.FLY:
			_fly(delta)
	if player.other_way != self:
		return
	var fast: float = smoothstep(6.0, 18.0, player.velocity.length())
	ease_camera(delta, &"extra_distance", 1.6 * fast, 6.0)
	ease_camera(delta, &"rush", 9.0 * fast, 6.0)
	_turn(delta)
	_mix = minf(_mix + delta / _mix_seconds, 1.0)
	if state == State.EDGE:
		_pose_at_edge()
	else:
		_pose(delta)
	_blend()


# --- Pulled there -------------------------------------------------------------------

## Where the feet are to come.
func _goal() -> Vector3:
	if _to_edge():
		return _place
	if hold.stand != Vector3.INF:
		return hold.stand
	if hold.normal.y < -0.5:
		return hold.at + Vector3.DOWN * (HANDS + 0.35)
	return hold.at + level(hold.normal).normalized() * 0.42 + Vector3.DOWN * (HANDS - 0.15)


func _pull(delta: float) -> void:
	var goal: Vector3 = _goal()
	var to_edge: bool = _to_edge()
	var to_stand: bool = hold.stand != Vector3.INF and not to_edge
	var to: Vector3 = goal + (Vector3.UP * 0.12 if to_stand else Vector3.ZERO) - player.global_position
	var far: float = to.length()
	_speed = minf(move_toward(_speed, pull_speed, pull_gain * delta), 6.0 + far * 7.0)
	if (not to_stand or player.global_position.y >= goal.y) and far < maxf(_speed * delta * 1.3, 0.22):
		_arrive(to_stand)
		return
	if far < _least - 0.02:
		_least = far
		_stuck = 0.0
	else:
		_stuck += delta
	player.velocity = to / far * _speed
	# Under eaves the wall is behind the edge, not before it.
	var before: bool = to_stand or -player.get_wall_normal().dot(level(to).normalized()) > 0.1
	if (to_stand or to_edge) and before and player.is_on_wall() and player.global_position.y < goal.y + 0.05:
		# The wall is in the way: up along it, then over its edge.
		player.velocity = Vector3.UP * climbs - player.get_wall_normal() * 0.5
		_stuck = maxf(_stuck - delta * 0.7, 0.0)
	player.move_and_slide()
	if _stuck > stuck_seconds:
		_stuck = 0.0
		if to_edge and level(to).length() < 1.0 and player.global_position.y < hold.edge.y and hold.edge.y - player.global_position.y < hangs_below + 0.4:
			# Something small holds the body back, the hands are there all the same.
			_place = player.global_position
			_catch_edge()
		elif to_stand or far > 1.6:
			player.velocity = Vector3.UP * 2.0
			drop()
		else:
			state = State.HANG


# --- At the edge --------------------------------------------------------------------

## The top is at one's own feet or lower: then one simply comes down on it.
func _to_edge() -> bool:
	return hold.edge != Vector3.INF and (state == State.EDGE or hold.edge.y > player.global_position.y + 0.4 or _place.y > player.global_position.y - 0.5)


func _find_place() -> void:
	_place = hold.edge - hold.into * before_wall + Vector3.DOWN * hangs_below
	var floor_there: Dictionary = ground_under(_place, hangs_below - 0.15, 0.0)
	if not floor_there.is_empty():
		_place.y = floor_there.position.y + 0.02


func _hangs() -> bool:
	return hold.edge.y - _place.y > ROOM_TO_HANG and hold.leans < LEANS


func _catch_edge() -> void:
	_remember_pose()
	state = State.EDGE
	_for = 0.0
	_stuck = 0.0
	_presses = clampf(player.velocity.length() * 0.28, 0.8, 4.0)
	_was_back = stick().y < -0.5
	player.global_position = _place
	player.velocity = Vector3.ZERO
	var high: float = hold.edge.y - _place.y
	for i: int in 2:
		var side: float = i * 2.0 - 1.0
		var at: Vector3 = hold.hand_at(player, hold.edge, side)
		_grabs[i] = (at if at != Vector3.INF else hold.edge + hold.into.cross(Vector3.UP) * side * HookHold.HANDS_APART + hold.into * 0.05) - hold.into * 0.05
		var foot: Vector3 = _place + Vector3.UP * (high - 1.45 - 0.14 * i) + hold.into.cross(Vector3.UP) * side * 0.12
		var wall: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot - hold.into * 0.1, foot + hold.into * 0.75, player.collision_mask, [player.get_rid()]))
		_walls[i] = (wall.position as Vector3 - _place).dot(hold.into) if not wall.is_empty() else INF
	# How it sounds: BodySounds hears Moves.edge.
	Rumble.hit(0.22)
	player.moves.edge.emit(&"caught", hold.edge)


func _hang_at_edge(delta: float) -> void:
	player.global_position = _place
	player.velocity = Vector3.ZERO
	_presses += (-_pressed_in * catch_stiff - _presses * catch_damp) * delta
	_pressed_in += _presses * delta
	var on: float = _wish().dot(hold.into)
	if not _hangs() or on > 0.3:
		if _for > flows_after:
			_climb()
	elif on < -0.5:
		if not _was_back:
			drop()
	else:
		_was_back = false


## Over the edge with the climbing move that everybody has.
func _climb() -> void:
	var high: float = hold.edge.y - player.global_position.y
	var who: Player = player
	figure.rotation.y = atan2(-hold.into.x, -hold.into.z)
	who.on_foot()
	who.moves.climb_over(hold.stand, hold.into, high, 0.0 if hold.narrow else 0.6)
	who.show_move()


func _arrive(to_stand: bool) -> void:
	if _to_edge():
		_catch_edge()
		return
	if not to_stand:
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
	# Swung out just below the edge: the hands take it, also where no wall is to be touched, as at eaves.
	if hold.edge != Vector3.INF and player.velocity.length() < 3.0 and player.global_position.distance_to(_place) < 1.0:
		_still += delta
		if _still > grabs_after:
			state = State.PULL
			_speed = 3.0
			_least = INF
			_stuck = 0.0
			return
	else:
		_still = maxf(_still - delta, 0.0)
	if hold.edge != Vector3.INF and player.global_position.y > hold.edge.y + 0.1:
		# Swung up over the edge: the rope has done its work, one comes down on top.
		player.velocity = level(player.velocity).limit_length(4.0) + Vector3.UP * minf(player.velocity.y, 3.0)
		drop()
		return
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
		if hold.edge != Vector3.INF and absf(player.get_wall_normal().y) < 0.5 and hold.at.distance_to(_hands()) < long + 1.0 and level(hold.at - player.global_position).length() < 1.2:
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
	elif state == State.EDGE or state == State.PULL and _to_edge() and level(player.global_position - _place).length() < 2.5:
		ahead = hold.into
	elif state == State.HANG and hold.normal.y > -0.5:
		ahead = -level(hold.normal)
	elif state == State.SWING:
		var wish: Vector3 = _wish()
		if wish.length() > 0.5:
			way = way.slerp(wish.normalized(), minf(2.5 * delta, 1.0)) if way.dot(wish) > -0.9 else way.rotated(Vector3.UP, 0.1)
			way = level(way).normalized()
	figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-ahead.x, -ahead.z), 1.0 - exp(-11.0 * delta))


## Hands on the edge, feet against the wall, knees bent; the push of the arrival goes into them.
func _pose_at_edge() -> void:
	var pose: GivenPose = motion.given
	var into: Transform3D = Smooth.seen(figure).affine_inverse()
	var high: float = hold.edge.y - _place.y
	var to_stand: float = 1.0 - smoothstep(1.2, ROOM_TO_HANG, high)
	pose.turn = Quaternion(Vector3.RIGHT, 0.10 - 0.5 * _pressed_in)
	pose.hips = Vector3(0, high - HANGS.x - 0.45 * _pressed_in, -HANGS.y - 0.5 * _pressed_in)
	pose.hips.y = maxf(pose.hips.y, 0.62)
	pose.curl = 4.0 + 40.0 * _pressed_in
	pose.head = -16.0
	pose.closed = 0.55
	pose.fingers = FigureActs.EDGE_FINGERS
	pose.palm = FigureActs.EDGE_PALM
	for i: int in 2:
		var side: float = i * 2.0 - 1.0
		pose.hands[i] = into * _grabs[i] + FigureActs.EDGE_HAND
		pose.elbows[i] = Vector3(side * 0.7, -0.8, 0.35)
		var free: Vector3 = pose.hips + Vector3(side * 0.09, -0.80 + 0.07 * i, 0.10 + 0.05 * i)
		var on_wall := Vector3(side * 0.12, high - 1.45 - 0.14 * i, -minf(_walls[i], 1.0) + 0.145)
		var braced: bool = _walls[i] < 0.72
		pose.ankles[i] = (on_wall if braced else free).lerp(Vector3(side * 0.10, 0.09, -0.02 * side), to_stand)
		pose.tilts[i] = lerpf(0.95 if braced else -0.6, 0.0, to_stand)


func _remember_pose() -> void:
	var pose: GivenPose = motion.given
	_mix = 0.0
	_from_pose = [pose.hips, pose.hands[0], pose.hands[1], pose.ankles[0], pose.ankles[1]]


func _blend() -> void:
	if _mix >= 1.0 or _from_pose.is_empty():
		return
	var pose: GivenPose = motion.given
	var share: float = smoothstep(0.0, 1.0, _mix)
	pose.hips = _from_pose[0].lerp(pose.hips, share)
	for i: int in 2:
		pose.hands[i] = _from_pose[1 + i].lerp(pose.hands[i], share)
		pose.ankles[i] = _from_pose[3 + i].lerp(pose.ankles[i], share)


## The body hangs along the rope, the legs come after; near the wall they come forward for it.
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
	pose.fingers = Vector3.ZERO
	var braces: float = 0.0
	if state == State.PULL and _to_edge():
		braces = smoothstep(4.5, 0.8, player.global_position.distance_to(_place))
	for i: int in 2:
		var side: float = i * 2.0 - 1.0
		pose.ankles[i] = pose.hips + turn * Vector3(side * 0.10, -0.86 + tucked * (1.5 - i), trail * (0.6 + 0.7 * i))
		pose.ankles[i] = pose.ankles[i].lerp(pose.hips + Vector3(side * 0.12, -0.42 - 0.14 * i, -0.36), braces)
		pose.tilts[i] = lerpf(-0.5, 0.9, braces)
		pose.elbows[i] = turn * Vector3(side * 0.8, -0.5, 0.3) if on_the_rope() else Vector3(side * 0.2, -1.0, 0.7)
		if on_the_rope():
			pose.hands[i] = pose.hips + turn * Vector3(side * 0.04, 0.96 + 0.10 * i, -0.22)
		else:
			pose.hands[i] = pose.hips + Vector3(side * 0.52, 0.42 + 0.12 * i, -0.18)
