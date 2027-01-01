class_name Sledging
extends OtherWay
## A loaded sledge on snow. The driver sits in front between the horns, and the
## load pushes from behind: it starts slowly, stops slowly, and leans out of
## every bend. Only the heels brake.
##
## Forward: pull on foot, and once it runs lift the feet. Left, right: turn the
## horns; with the heels down it turns tighter. Back: heels into the snow. Run:
## throw the weight to the inside. Jump: run up and jump on. Put away: let go.

enum State {FOOT, RIDE, AIR, TIPPED, RIGHTING}

## What a load changes, empty and full: [EMPTY, HAY, WOOD].
@export_group("Loads")
## Height of the middle of the weight, metres. High tips easily.
@export var weight_high: Array[float] = [0.46, 0.84, 0.60]
## The heels take away so much speed, m/s each second.
@export var heel_brake: Array[float] = [5.2, 3.9, 3.0]
## Hanging out to the side, only one heel is left.
@export var hanging_brake: float = 0.75
## Tightest bend, metres.
@export var tightest_turn: Array[float] = [7.0, 9.0, 11.0]
## The horns answer so quickly, 1/s.
@export var horn_speed: Array[float] = [6.0, 3.6, 2.8]
## With one runner in the air they answer so much quicker.
@export var lifted_answer: float = 1.2
@export var pull_speed: Array[float] = [2.0, 1.45, 1.05]
@export_group("Ride")
@export var gravity: float = 9.8
@export var lane_friction: float = 0.045
## Deep snow beside the lane is a brake, too.
@export var deep_friction: float = 0.15
@export var bare_friction: float = 0.55
@export var feet_friction: float = 0.022
@export var wind_drag: float = 0.006
## Hold against slipping sideways, m/s².
@export var lane_grip: float = 6.4
@export var deep_grip: float = 5.2
@export var needed_snow: float = 0.22
## Dragging the inner heel, a bend is so much tighter.
@export var heel_turn: float = 0.55
@export_group("Balance")
## The driver's weight against tipping, m/s²: sitting, and hanging out to the side.
@export var sitting_weight: float = 0.7
@export var thrown_weight: float = 2.6
## How fast it falls over; small = more time to save it.
@export var tip_speed: float = 0.42
@export_group("Knocks")
@export var legs_reach: float = 0.05
@export var crash_speed: float = 3.2
## Coming down harder than this shakes a piece off, and harder than that throws it over, m/s.
@export var loses_at: float = 4.6
@export var throws_at: float = 7.0

const SIT_FROM: float = 2.4
const FOOT_BELOW: float = 1.1
const GRAVITY_LOOK: float = 0.26

var sledge: HornSledge
var state: State = State.FOOT
var state_time: float = 0.0
var yaw: float = 0.0
## Along the runners, and sideways to the right, m/s.
var speed: float = 0.0
var slip: float = 0.0
## Position of the horns, driver's weight (both -1 to 1, right = positive), heels 0-1.
var horns: float = 0.0
var weight: float = 0.0
var heels: float = 0.0
## 0 = on foot before the sledge, 1 = sitting on it.
var seat: float = 0.0
## Leaning over the right runner, radians; negative = left.
var tilt: float = 0.0
var tilt_speed: float = 0.0
## What pushes it over just now, m/s², and what it bears.
var push_over: float = 0.0
var bears: float = 6.0
var normal := Vector3.UP
var snow: float = 1.0
var packed: float = 1.0
var knock: float = 0.0
var air_time: float = 0.0
var spray: float = 0.0
## Longest time on one runner of this ride, seconds.
var one_runner: float = 0.0

var _pose: SledgePose
var _effects: SledgeEffects
var _warned: bool = false
var _on_one: float = 0.0
## What the pose reads and the physics changes.
var _between: Between


func _init(what: HornSledge) -> void:
	sledge = what
	runs_smooth = true
	paints_itself = true
	process_priority = -1


func goes_far() -> bool:
	return true


func carries() -> Array[Node3D]:
	return [sledge]


func is_steady() -> bool:
	return state in [State.FOOT, State.RIDE]


func _begin() -> void:
	yaw = figure.global_rotation.y
	player.floor_max_angle = deg_to_rad(74.0)
	player.floor_stop_on_slope = false
	if sledge.get_parent() == null:
		player.get_parent().add_child(sledge)
	_pose = SledgePose.new(self)
	_effects = SledgeEffects.new()
	_effects.ride = self
	add_child(_effects)
	_feel_ground(1.0)
	_pose.set_up()
	_between = Between.new(self, [&"speed", &"slip", &"horns", &"weight", &"heels", &"seat", &"tilt", &"knock", &"spray", &"push_over", &"normal"], [&"yaw"])


func _end() -> void:
	player.velocity = level(player.velocity).limit_length(1.5)


func _advance(delta: float) -> void:
	state_time += delta
	knock = maxf(knock - delta * 2.5, 0.0)
	if Input.is_action_just_pressed(&"put_away") and state in [State.FOOT, State.RIDE]:
		if absf(speed) < 1.5 and absf(level(normal).length()) < 0.25:
			player.on_foot()
			return
		Prompt.tell("Not here: it would run away" if absf(speed) < 1.5 else "Too fast to let go")
	match state:
		State.FOOT, State.RIDE:
			_run(delta, stick())
		State.AIR:
			_fly(delta, stick())
		State.TIPPED:
			_slide(delta)
		State.RIGHTING:
			_set_up_again()
	figure.global_rotation.y = yaw
	_between.step()
	var walks: float = (1.0 - seat) * smoothstep(0.2, 1.0, absf(speed)) * (0.15 + 0.35 * sledge.share())
	survival.effort = clampf(maxf(walks, maxf(heels * 0.55 * smoothstep(1.0, 4.0, speed), 0.5 if state == State.RIGHTING else 0.0)), 0.0, 1.0)


func _picture(delta: float) -> void:
	_between.lend()
	_pose.advance(delta)
	_effects.live(delta)
	_look(delta)
	_between.back()


## One value of a load, less as pieces are lost.
func of_load(values: Array[float]) -> float:
	return lerpf(values[0], values[sledge.kind], sledge.share())


# --- On the snow ------------------------------------------------------------------------

func _run(delta: float, wish: Vector2) -> void:
	_feel_ground()
	var v: Vector3 = player.velocity
	v -= normal * v.dot(normal)
	var ahead: Vector3 = _along()
	var fast: float = v.length()
	_steer(delta, wish, v.dot(ahead), fast)
	ahead = _along()
	var right: Vector3 = ahead.cross(normal)
	var pull: Vector3 = Vector3.DOWN * gravity
	pull -= normal * pull.dot(normal)
	var along: float = v.dot(ahead) + pull.dot(ahead) * delta
	var side: float = v.dot(right) + pull.dot(right) * delta

	heels = move_toward(heels, maxf(-wish.y, 0.0) if along > 0.4 or seat > 0.5 else 0.0, delta * 4.5)
	along = move_toward(along, 0.0, _friction(wish) * gravity * normal.y * delta)
	# Heels skip over the snow when it is too fast, and tired legs hold less.
	var bite: float = of_load(heel_brake) * heels * lerpf(1.0, hanging_brake, smoothstep(0.4, 1.0, absf(weight))) * lerpf(1.0, 0.68, smoothstep(6.0, 13.0, fast)) * lerpf(0.55, 1.0, smoothstep(0.0, 0.2, survival.stamina)) * lerpf(0.4, 1.0, snow)
	along = move_toward(along, 0.0, bite * delta)
	along -= along * absf(along) * wind_drag * delta
	along = _pull(delta, wish, along, ahead.y / maxf(level(ahead).length(), 0.1))

	var before: float = side
	side = move_toward(side, 0.0, lerpf(deep_grip, lane_grip, packed) * delta)
	slip = lerpf(slip, side, 1.0 - exp(-12.0 * delta))
	along += signf(along) * (absf(before) - absf(side)) * absf(before) / maxf(fast, 1.0) * 0.6
	_balance(delta, (before - side) / delta)
	if state == State.TIPPED:
		return

	v = ahead * along + right * side
	if _leaves_ground(v):
		return
	player.floor_snap_length = 0.5
	_move(v)
	speed = (player.velocity - normal * player.velocity.dot(normal)).dot(ahead)
	_bump(v)
	seat = move_toward(seat, 1.0 if state == State.RIDE else 0.0, delta * 2.6)
	spray = lerpf(spray, clampf((heels * absf(speed) * 0.13 + absf(slip) * 0.28 + (1.0 - packed) * absf(speed) * 0.05 - 0.04) * snow, 0.0, 1.0), 1.0 - exp(-9.0 * delta))
	if state == State.RIDE and speed > 6.0:
		did.emit(&"fast")
	if heels > 0.6 and speed < 1.2 and seat > 0.5:
		did.emit(&"braked")


func _steer(delta: float, wish: Vector2, along: float, fast: float) -> void:
	# On one runner there is less wood in the snow, so it answers sooner.
	horns = lerpf(horns, wish.x, 1.0 - exp(-of_load(horn_speed) * (1.0 + lifted_answer * smoothstep(0.02, 0.08, absf(tilt))) * delta))
	var thrown: float = 1.0 if Input.is_action_pressed(&"run") and seat > 0.5 else 0.0
	# Thrown weight goes against whatever pushes, a bend or a slope from the side.
	var against: float = -signf(push_over) if absf(push_over) > 0.8 else wish.x
	var lean: float = against if thrown > 0.0 else wish.x * 0.35
	# Nobody leans the way he is falling, even when he steers there.
	if absf(tilt) > 0.02 and lean * tilt >= 0.0:
		lean = -0.35 * signf(tilt)
	weight = lerpf(weight, lean, 1.0 - exp(-5.0 * delta))
	var turning: float = horns * along / of_load(tightest_turn) * (1.0 + heel_turn * heels)
	# On foot the driver swings the front round.
	turning = lerpf(wish.x * 0.95 * lerpf(1.0, 0.6, sledge.share()), turning, smoothstep(0.8, 2.4, fast))
	yaw = wrapf(yaw - turning * delta, -PI, PI)
	if absf(horns) > 0.5 and along > 3.5:
		did.emit(&"turned")


## On foot: pull, or hold it back. It decides itself when it runs.
func _pull(delta: float, wish: Vector2, along: float, rise: float) -> float:
	if state == State.RIDE:
		if along < FOOT_BELOW and (heels < 0.1 or along < 0.25):
			_enter(State.FOOT)
		return along
	var most: float = of_load(pull_speed) * survival.speed_factor() * clampf(1.0 - rise * 1.7, 0.30, 1.25) * lerpf(0.6, 1.0, snow)
	if Input.is_action_just_pressed(&"jump") and rise < 0.08:
		along = maxf(along, 0.0) + 1.3
		survival.spend(0.05)
	if along > SIT_FROM:
		_enter(State.RIDE)
		did.emit(&"rode")
		SkillSounds.play(self, &"gear", sledge.global_position, -6.0, 0.7)
		return along
	if wish.y > 0.1:
		return maxf(along, move_toward(along, most * wish.y, 3.2 * delta)) if along >= 0.0 else move_toward(along, most, 7.0 * delta)
	if wish.y < -0.1 and along < 0.35:
		return move_toward(along, -0.55, 6.0 * delta)
	# Without a word he leans against it and stands.
	return move_toward(along, 0.0, 6.5 * delta)


func _friction(wish: Vector2) -> float:
	var value: float = lerpf(deep_friction, lane_friction, packed)
	value += 0.05 * smoothstep(0.0, 4.0, Weather.temperature_at(player.global_position.y))
	if state == State.RIDE and wish.y < 0.3:
		value += feet_friction
	return lerpf(bare_friction, value, snow)


func _feel_ground(how_quick: float = 0.30) -> void:
	var at: Vector3 = player.global_position
	snow = 1.0 if SkiSnow.everywhere else smoothstep(needed_snow * 0.6, needed_snow * 1.5, Weather.snow_cover_at(at.y))
	packed = smoothstep(2.6, 1.2, shape.trodden_distance(at.x, at.z))
	var hit: Dictionary = ground_under(at, 0.7, 1.4)
	var found := Vector3.UP
	if not hit.is_empty():
		found = shape.normal_at(at.x, at.z) if absf(hit.position.y - shape.height_at(at.x, at.z)) < 0.12 else hit.normal
	normal = normal.lerp(found, how_quick).normalized() if normal.dot(found) > 0.3 else found
	if snow < 0.3 and not _warned:
		_warned = true
		Prompt.tell("Not enough snow: the runners stick", 3.5)


# --- Balance --------------------------------------------------------------------------------

## A box on two runners. In a bend it is pushed outwards; past what it bears,
## one runner lifts, and past the point of no return it goes over.
func _balance(delta: float, sideways: float) -> void:
	push_over = lerpf(push_over, sideways, 1.0 - exp(-10.0 * delta))
	var high: float = of_load(weight_high)
	var half: float = HornSledge.HALF_TRACK
	bears = gravity * normal.y * half / high
	var hangs_out: float = smoothstep(0.35, 1.0, absf(weight))
	var force: float = push_over + weight * lerpf(sitting_weight, thrown_weight, hangs_out)
	var side: float = signf(tilt) if tilt != 0.0 else signf(force)
	var most: float = atan(half / high)
	if tilt == 0.0 and absf(force) <= bears:
		tilt_speed = 0.0
	else:
		tilt_speed += (force - side * bears * (1.0 - absf(tilt) / most)) / high * tip_speed * delta
		tilt_speed -= tilt_speed * 0.8 * delta
		var next: float = tilt + tilt_speed * delta
		if next * side <= 0.0:
			if absf(tilt_speed) > 0.25:
				knock = maxf(knock, clampf(absf(tilt_speed) * 0.5, 0.0, 0.7))
				_effects.thud(2.0 + absf(tilt_speed) * 2.0)
			next = 0.0
			tilt_speed = 0.0
		tilt = next
	if absf(tilt) > 0.05:
		_on_one += delta
		one_runner = maxf(one_runner, _on_one)
	else:
		if _on_one > 0.3:
			did.emit(&"saved")
		_on_one = 0.0
	if absf(tilt) > most * 1.12:
		tip_over(1 if sledge.kind == HornSledge.Load.HAY else 2)
	elif absf(push_over) > 0.8 and hangs_out > 0.5:
		did.emit(&"leaned")


## Over it goes, and some of the load with it.
func tip_over(pieces: int) -> void:
	if state == State.TIPPED:
		return
	if tilt == 0.0:
		tilt = 0.01 if slip >= 0.0 else -0.01
	_enter(State.TIPPED)
	_effects.thud(6.0)
	_effects.burst(clampf(player.velocity.length() / 7.0, 0.4, 1.0))
	for i: int in pieces:
		_drop_piece()
	survival.spend(0.08)
	survival.dampness = minf(survival.dampness + 0.08 * snow, 1.0)
	did.emit(&"tipped")
	Lesson.remark("sledge_tipped", 3.0)


func _drop_piece() -> void:
	var piece: Node3D = sledge.lose_piece()
	if piece == null:
		return
	piece.add_to_group(&"lost_loads")
	var from: Transform3D = piece.global_transform
	var out: Vector3 = _along().cross(normal) * signf(tilt) * 1.3 + level(player.velocity) * 0.45
	var spot: Vector3 = shape.on_ground(Vector2(from.origin.x + out.x, from.origin.z + out.z))
	spot += Vector3.UP * (0.24 if sledge.kind == HornSledge.Load.HAY else 0.08)
	var turned: Basis = Basis(shape.normal_at(spot.x, spot.z).cross(Vector3.UP).normalized() if level(shape.normal_at(spot.x, spot.z)).length() > 0.02 else Vector3.RIGHT, 0.0)
	turned = Basis(Vector3.UP, yaw + randf_range(-1.2, 1.2)) * turned
	var roll: Tween = piece.create_tween()
	roll.tween_method(func(t: float) -> void:
		var at: Vector3 = from.origin.lerp(spot, t) + Vector3.UP * 0.9 * t * (1.0 - t)
		piece.global_transform = Transform3D(from.basis.orthonormalized().slerp(turned.orthonormalized(), t), at), 0.0, 1.0, 0.7)
	roll.tween_callback(func() -> void: SkillSounds.play(piece, &"land_snow", spot, 0.0, 0.8))


func _slide(delta: float) -> void:
	_feel_ground()
	var v: Vector3 = player.velocity
	if player.is_on_floor():
		v -= normal * v.dot(normal)
		var pull: Vector3 = Vector3.DOWN * gravity
		v += (pull - normal * pull.dot(normal)) * delta
		v = v.move_toward(Vector3.ZERO, 8.5 * delta)
	else:
		v += Vector3.DOWN * gravity * delta
	player.floor_snap_length = 0.4
	_move(v)
	speed = player.velocity.length()
	tilt = move_toward(tilt, signf(tilt) * PI * 0.5, delta * (1.6 + 3.0 * absf(tilt)))
	horns = 0.0
	weight = 0.0
	heels = 0.0
	seat = move_toward(seat, 0.0, delta * 2.0)
	spray = clampf(speed / 5.0, 0.0, 1.0) * snow
	if state_time > 1.6 and speed < 0.4 or state_time > 8.0:
		player.velocity = Vector3.ZERO
		_enter(State.RIGHTING)


## Up on its runners with a heave.
func _set_up_again() -> void:
	player.velocity = Vector3.ZERO
	speed = 0.0
	spray = 0.0
	tilt = signf(tilt) * PI * 0.5 * (1.0 - smoothstep(0.5, 1.5, state_time))
	if state_time > 1.6:
		tilt = 0.0
		tilt_speed = 0.0
		push_over = 0.0
		_effects.thud(3.0)
		_enter(State.FOOT)


# --- Over edges -----------------------------------------------------------------------------

func _leaves_ground(v: Vector3) -> bool:
	if v.length() < 3.0:
		# Slow over an edge, or the ground has become another one: down, never along through the air.
		if player.is_on_floor() or not ground_under(player.global_position, 0.7, 0.7).is_empty():
			return false
		air_time = 0.0
		_enter(State.AIR)
		player.floor_snap_length = 0.0
		return false
	const SOON: float = 0.20
	var there: Vector3 = player.global_position + v * SOON
	var hit: Dictionary = ground_under(there, 1.5, 4.0)
	var low: float = hit.position.y if not hit.is_empty() else there.y - 4.0
	if there.y - gravity * SOON * SOON * 0.5 - low < legs_reach:
		return false
	air_time = 0.0
	_enter(State.AIR)
	player.floor_snap_length = 0.0
	player.velocity = v
	player.move_and_slide()
	return true


func _fly(delta: float, wish: Vector2) -> void:
	air_time += delta
	heels = move_toward(heels, 0.0, delta * 3.0)
	horns = lerpf(horns, wish.x * 0.4, 1.0 - exp(-3.0 * delta))
	tilt += tilt_speed * delta
	spray = 0.0
	slip = 0.0
	var v: Vector3 = player.velocity + Vector3.DOWN * gravity * delta
	player.velocity = v
	player.move_and_slide()
	if not player.is_on_floor() and state_time < 6.0:
		return
	normal = player.get_floor_normal() if player.is_on_floor() else Vector3.UP
	var hard: float = -v.dot(normal)
	var flat: Vector3 = level(v)
	var askew: float = angle_difference(yaw, atan2(-flat.x, -flat.z)) if flat.length() > 2.0 else 0.0
	_enter(State.RIDE)
	knock = clampf(hard / loses_at, 0.0, 1.0)
	player.velocity = v - normal * v.dot(normal)
	if air_time > 0.15:
		_effects.thud(hard)
		_effects.burst(clampf(hard / 7.0, 0.1, 1.0))
	if hard > throws_at or absf(askew) > 0.9:
		tip_over(2)
	elif hard > loses_at and not sledge.pieces.is_empty():
		_drop_piece()
		Lesson.remark("sledge_lost", 3.0)
	elif air_time > 0.25:
		did.emit(&"jumped")


func _bump(wanted: Vector3) -> void:
	var lost: float = 0.0
	for i: int in player.get_slide_collision_count():
		var hit: KinematicCollision3D = player.get_slide_collision(i)
		if hit.get_normal().y < 0.45:
			lost = maxf(lost, -wanted.dot(hit.get_normal()))
	if lost > crash_speed:
		knock = 1.0
		tip_over(2)


## The engine forgets how fast a body on the ground sinks; a sledge must not.
func _move(v: Vector3) -> void:
	player.velocity = v
	player.move_and_slide()
	for i: int in player.get_slide_collision_count():
		var n: Vector3 = player.get_slide_collision(i).get_normal()
		if n.y < 0.45 and v.dot(n) < 0.0:
			v -= n * v.dot(n)
	player.velocity = v


# --- Helpers ----------------------------------------------------------------------------------

func _enter(what: State) -> void:
	state = what
	state_time = 0.0


func _along() -> Vector3:
	var flat: Vector3 = heading(yaw)
	return (flat - normal * flat.dot(normal)).normalized()


func _look(delta: float) -> void:
	var fast: float = level(player.velocity).length()
	var falling: float = -player.velocity.y / maxf(fast, 1.0) if fast > 2.0 else 0.0
	lead_camera(delta, yaw, -(0.37 if sledge.kind == HornSledge.Load.HAY else 0.22) - clampf(falling, -0.3, 0.7) * GRAVITY_LOOK, lerpf(0.7, 1.4, smoothstep(1.0, 9.0, fast)))
	ease_camera(delta, &"extra_distance", 2.2 + 1.2 * smoothstep(3.0, 14.0, fast), 1.8)
	ease_camera(delta, &"lower", -lerpf(0.25, 1.45 if sledge.kind == HornSledge.Load.HAY else 0.4, sledge.share()), 1.8)
	rig.set("rush", 7.0 * smoothstep(6.0, 15.0, fast))
