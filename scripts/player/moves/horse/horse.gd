class_name Horse
extends CharacterBody3D
## A horse. The rider only asks: `wish` (m/s) and `rein`. It looks at the ground
## ahead by itself. On the levels playful and middle it does whatever is asked,
## see HorseSense: it gallops uphill, jumps, swims and never tires. On the level
## real it has a will of its own: it refuses, tires, takes fright, and
## remembers who is kind.

## What it does: refused, jumped, landed, shied, tired, calmed.
signal happened(what: StringName)
## It stands beside whoever called it, or it cannot find the way.
signal arrived
signal lost

const LEVEL: StringName = &"riding"
## What the easier levels change; everything else stays.
const LIGHT: Dictionary = {
	Levels.Kind.PLAYFUL: {&"quicken": 11.0, &"slow_down": 6.0, &"haul": 18.0, &"turn_rate": 3.8, &"side_pull": 30.0, &"highest_jump": 1.45, &"deepest_drop": 3.5, &"gallop_seconds": INF, &"fastest": 14.0},
	Levels.Kind.MIDDLE: {&"quicken": 5.5, &"slow_down": 3.0, &"haul": 10.0, &"turn_rate": 2.5, &"side_pull": 14.0, &"highest_jump": 1.2, &"deepest_drop": 2.0, &"gallop_seconds": 120.0, &"fastest": 11.5}}

@export_group("Movement")
@export var quicken: float = 2.1
@export var slow_down: float = 1.3
@export var haul: float = 5.0
@export var gravity: float = 12.0
## Gallop, m/s, on the easier levels.
@export var fastest: float = 14.0
@export var swims_at: float = 5.0
## Smallest circle at a walk, and how much sideways pull it stands at speed, m/s².
@export var turn_rate: float = 1.5
@export var side_pull: float = 6.0
@export_group("Will")
@export var highest_jump: float = 1.05
@export var deepest_ford: float = 0.75
@export var steepest_deg: float = 34.0
@export var deepest_drop: float = 1.1
## Seconds of gallop until it has no breath left, and of standing until it is back.
@export var gallop_seconds: float = 50.0
@export var rest_seconds: float = 28.0
@export var start_trust: float = 0.5
@export_group("Alone")
@export var roams: float = 7.0
@export_group("Trampling")
## From this speed on it knocks people over.
@export var tramples_from: float = 7.0
@export var pushes_from: float = 2.0

const HALF_LONG: float = 0.55
const CHEST: float = 0.95
## Its feet hang so far below the surface when it swims.
const SWIMS_LOW: float = 1.22

## Asked for by the rider: m/s, turn -1 (right) to 1 (left), hard hand on the reins.
var wish: float = 0.0
var rein: float = 0.0
var hauling: bool = false
var ridden: bool = false

var trust: float = 0.5
var fear: float = 0.0
var wind: float = 1.0
var speed: float = 0.0
var turning: float = 0.0
var flying: bool = false
var body := HorseBody.new()
## Playful or middle.
var light: bool = false
var swimming: bool = false
var rider: Player

var _shape: TerrainShape = TerrainShape.shared()
var _home := Vector3.ZERO
var _jump_asked: float = 0.0
var _slope: float = 0.0
var _bolts: float = 0.0
var _bolt_side: float = 1.0
var _flash_before: float = 0.0
var _refused: float = 0.0
var _graze: float = 4.0
var _walk_to := Vector3.INF
var _toss: float = 0.0
var _air: float = 0.0
## Something low lies in the way, so it waits for the right stride.
var _sees_jump: bool = false
## It brakes by itself for what it has seen.
var _brakes: bool = false
var _sense := HorseSense.new(self)
var _usual: Dictionary = {}
## Whom it runs to, null = nobody called.
var _caller: Node3D
var _nearest: float = INF
var _no_way: float = 0.0
var _round: float = 0.0
var _round_for: float = 0.0
var _climbed: float = 0.0
## Who was met -> from when on again, in seconds of _clock.
var _trampled: Dictionary = {}
var _clock: float = 0.0
var _next_trample: float = 0.0
var _query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	trust = start_trust
	for id: StringName in LIGHT[Levels.Kind.PLAYFUL]:
		_usual[id] = get(id)
	_fit_level()
	Options.changed.connect(_fit_level)
	floor_snap_length = 0.5
	var form := CapsuleShape3D.new()
	form.radius = 0.40
	form.height = 1.55
	var hull := CollisionShape3D.new()
	hull.shape = form
	hull.position.y = 0.80
	add_child(hull)
	# Chest and rump, so that nobody walks through it.
	for z: float in [-0.45, 0.42]:
		var ball := CollisionShape3D.new()
		var round_form := SphereShape3D.new()
		round_form.radius = 0.34
		ball.shape = round_form
		ball.position = Vector3(0, 1.05, z)
		add_child(ball)
	add_child(body)
	body.hoof_down.connect(_on_hoof)
	_home = global_position
	_query.collision_mask = collision_mask


func _fit_level() -> void:
	var kind: Levels.Kind = Levels.of(LEVEL)
	light = kind != Levels.Kind.REAL
	var values: Dictionary = LIGHT[kind] if light else _usual
	for id: StringName in values:
		set(id, values[id])
	floor_max_angle = deg_to_rad(56.0 if light else 46.0)
	floor_constant_speed = light
	# Before its rider, who is then placed on its back: otherwise they hang one
	# step behind the saddle, 23 cm at a gallop.
	process_physics_priority = -1


# --- What people can do ---------------------------------------------------------------

func ask_jump() -> void:
	if light:
		if not flying and (is_on_floor() or swimming):
			leap(0.75, speed)
		return
	_jump_asked = 0.75


## A hand on the neck.
func stroke() -> void:
	trust = minf(trust + 0.05, 1.0)
	fear = maxf(fear - 0.35, 0.0)
	_toss = 0.5
	SkillSounds.play(self, &"life_horse", global_position + Vector3.UP * 1.4, -9.0, 0.9)
	happened.emit(&"calmed")


## Something loud or strange. strength 0-1.
func frighten(strength: float) -> void:
	if light and (ridden or _caller != null):
		_toss = 0.6
		return
	fear = minf(fear + strength * lerpf(1.0, 0.45, trust), 1.0)
	if fear > 0.5 and _bolts <= 0.0:
		_bolts = 1.7
		_bolt_side = -1.0 if randf() < 0.5 else 1.0
		trust = maxf(trust - 0.03, 0.0)
		SkillSounds.play(self, &"horse_neigh", global_position + Vector3.UP * 1.6, 0.0)
		happened.emit(&"shied")


func take_hit(hit: Hit) -> StringName:
	_caller = null
	fear = 0.0
	frighten(minf(0.7 + 0.3 * hit.strength, 1.0) / lerpf(1.0, 0.45, trust))
	return &"flesh"


## Runs to somebody and waits beside them.
func come_to(who: Node3D) -> void:
	_caller = who
	_nearest = INF
	_no_way = 0.0
	_bolts = 0.0
	fear = 0.0


func is_coming() -> bool:
	return _caller != null


func slope() -> float:
	return _slope


func saddle() -> Transform3D:
	return body.global_transform * body.back()


# --- Every step --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_feel(delta)
	if ridden:
		_caller = null
	elif _caller != null:
		_come(delta)
	else:
		_live(delta)
	var goal: float = _goal_speed(delta)
	var faster: bool = goal > speed
	speed = move_toward(speed, goal, (quicken if faster else (haul if hauling or _brakes or _refused > 0.0 else slow_down)) * delta)
	var most: float = minf(turn_rate, side_pull / maxf(absf(speed), 0.5))
	var pull: float = clampf(rein + (_bolt_side * 0.7 if _bolts > 0.0 else 0.0), -1.0, 1.0)
	turning = lerpf(turning, pull * most * (0.25 if flying else 1.0), 1.0 - exp(-lerpf(5.0, 2.6, smoothstep(2.0, 9.0, speed)) * delta))
	if absf(turning) > 0.001:
		rotation.y += turning * delta
	if light:
		_move_light(delta)
		if ridden and speed > pushes_from:
			_trample(delta)
	else:
		_move(delta)
	_pose(delta)


func _goal_speed(delta: float) -> float:
	var goal: float = wish
	if _bolts > 0.0:
		_bolts -= delta
		goal = maxf(goal, 7.0)
	if wind < 0.12:
		goal = minf(goal, HorseGait.SPEED[HorseGait.Kind.TROT])
	if _refused > 0.0:
		_refused -= delta
		goal = minf(goal, 0.0)
	if flying:
		return speed
	_brakes = false
	if light:
		if goal > 0.0 or speed > 0.3:
			_sense.look()
			_brakes = _sense.safe < goal or _sense.safe < speed
			goal = minf(goal, _sense.safe)
		return minf(goal, swims_at) if swimming else goal
	if goal > 0.0 or speed > 0.1:
		var safe: float = _look_ahead()
		_brakes = safe < goal or safe < speed
		goal = minf(goal, safe)
	return goal


## Tired and afraid, or not.
func _feel(delta: float) -> void:
	var work: float = 0.0
	match body.gait.kind:
		HorseGait.Kind.GALLOP: work = 1.0
		HorseGait.Kind.CANTER: work = 0.30
		HorseGait.Kind.TROT: work = 0.03
	var before: float = wind
	if work > 0.0 and speed > 1.0:
		wind = maxf(wind - delta * work / gallop_seconds, 0.0)
	else:
		wind = minf(wind + delta / rest_seconds, 1.0)
	if before >= 0.12 and wind < 0.12:
		happened.emit(&"tired")
		SkillSounds.play(self, &"life_horse", global_position + Vector3.UP * 1.4, 2.0)
	fear = maxf(fear - delta * lerpf(0.05, 0.16, trust), 0.0)
	if not light and Weather.flash > 0.35 and _flash_before <= 0.35:
		frighten(0.75)
	_flash_before = Weather.flash
	if ridden and fear < 0.2 and speed > 1.0:
		trust = minf(trust + delta * 0.0012, 1.0)


## Alone it grazes, looks up, and takes a few steps.
func _live(delta: float) -> void:
	hauling = false
	rein = 0.0
	wish = 0.0
	_graze -= delta
	if _graze < 0.0:
		_graze = randf_range(6.0, 15.0)
		if randf() < 0.55:
			_walk_to = _home + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * roams
	if _walk_to != Vector3.INF:
		var to: Vector3 = _walk_to - global_position
		to.y = 0.0
		var off: float = angle_difference(rotation.y, atan2(-to.x, -to.z))
		if to.length() < 1.2 or _graze < 1.0:
			_walk_to = Vector3.INF
		else:
			rein = clampf(off * 1.4, -1.0, 1.0)
			wish = 0.9 if absf(off) < 1.0 else 0.35


## Called: at a gallop to whoever whistled, round everything that stands between.
func _come(delta: float) -> void:
	hauling = false
	if not is_instance_valid(_caller):
		_caller = null
		return
	var to: Vector3 = (_caller.global_position - global_position) * Vector3(1, 0, 1)
	var far: float = to.length()
	# In a thicket near is near enough.
	if far < 2.7 or far < 7.5 and _no_way > 1.2:
		_caller = null
		wish = 0.0
		rein = 0.0
		_home = global_position
		_walk_to = Vector3.INF
		_graze = 14.0
		_toss = 0.6
		SkillSounds.play(self, &"horse_snort", global_position + Vector3.UP * 1.5, 0.0)
		arrived.emit()
		return
	var off: float = angle_difference(rotation.y, atan2(-to.x, -to.z))
	if _sense.aside != 0.0:
		_round = _sense.aside
		_round_for = 0.45
	_round_for -= delta
	rein = _round if _round_for > 0.0 else clampf(off * 2.6, -1.0, 1.0)
	var pace: float = fastest if far > 10.0 else (7.5 if far > 5.5 else 3.6)
	wish = pace * lerpf(1.0, 0.30, smoothstep(0.4, 1.5, absf(off) if _round_for <= 0.0 else 0.7))
	if far < _nearest - 0.6:
		_nearest = far
		_no_way = 0.0
	else:
		_no_way += delta
		if _no_way > 1.4:
			_no_way = 0.0
			_nearest = INF
			lost.emit()


# --- Eyes -----------------------------------------------------------------------------------

## Speed at which it can still stop or turn before what lies ahead.
func _look_ahead() -> float:
	var ahead: Vector3 = -global_basis.z
	var far: float = 1.6 + speed * 0.5 + speed * speed / (2.0 * haul)
	var from: Vector3 = global_position
	var clear: float = far
	var low: Dictionary = ray(from + Vector3.UP * 0.42, ahead * (far + CHEST))
	var high: Dictionary = ray(from + Vector3.UP * 1.30, ahead * (far + CHEST))
	for hit: Dictionary in [low, high]:
		if not hit.is_empty() and hit.normal.y < 0.6:
			clear = minf(clear, from.distance_to(hit.position) - CHEST)
	_sees_jump = false
	if clear < far and high.is_empty() and _jump_asked > 0.0 and speed > 3.0:
		var top: float = top_of(low.position, ahead)
		if top < highest_jump and trust > 0.2 and wind > 0.06:
			# It measures the last stride by itself.
			_sees_jump = true
			_jump_asked = maxf(_jump_asked, 0.1)
			if clear < 0.55 + speed * 0.17:
				_leap(top)
			return maxf(speed, 4.4)
	# Water, edges and steep ground.
	var before: float = from.y
	var step: float = 0.8
	var way: float = CHEST
	while way < far + CHEST:
		way += step
		var at: Vector3 = from + ahead * way
		var hit: Dictionary = ray(Vector3(at.x, before + 1.2, at.z), Vector3.DOWN * 4.0)
		var ground: float = hit.position.y if not hit.is_empty() else before - 4.0
		var deep: float = _shape.water_level_at(at.x, at.z) - ground
		if ground < before - deepest_drop * step or ground > before + step * tan(deg_to_rad(steepest_deg)) * 1.25 or deep > deepest_ford:
			clear = minf(clear, way - step - CHEST)
			break
		before = ground
	if clear >= far:
		return INF
	var safe: float = sqrt(maxf(2.0 * haul * 0.8 * (clear - 0.35), 0.0))
	if clear < 0.5 and wish > 1.0 and _refused <= 0.0:
		_refused = 0.9
		_toss = 1.0
		trust = maxf(trust - 0.01, 0.0)
		SkillSounds.play(self, &"life_horse", global_position + Vector3.UP * 1.4, -2.0)
		happened.emit(&"refused")
	return safe


func top_of(at: Vector3, ahead: Vector3) -> float:
	var top: float = 0.0
	for more: float in [0.08, 0.25, 0.5]:
		var p: Vector3 = at + ahead * more
		var hit: Dictionary = ray(Vector3(p.x, global_position.y + 2.2, p.z), Vector3.DOWN * 2.4)
		if not hit.is_empty():
			top = maxf(top, hit.position.y - global_position.y)
	return top


func ray(from: Vector3, way: Vector3) -> Dictionary:
	_query.from = from
	_query.to = from + way
	_query.exclude = [get_rid()]
	if _caller is CollisionObject3D:
		# Whoever called is the goal, not a wall.
		_query.exclude = [get_rid(), (_caller as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(_query)


# --- Body on the easier levels ------------------------------------------------------------

## Over something so high.
func leap(high: float, pace: float) -> void:
	_fly(sqrt(2.0 * gravity * (maxf(high, 0.35) + 0.42)), pace)


## Over a brook or ditch so wide.
func leap_across(wide: float) -> void:
	var pace: float = maxf(speed, 7.0)
	_fly(clampf(gravity * (wide + 2.0) / pace * 0.5, 4.2, 8.0), pace)


func _fly(up: float, pace: float) -> void:
	flying = true
	swimming = false
	_air = 0.0
	speed = pace
	velocity.y = up
	SkillSounds.play(self, &"life_horse", global_position + Vector3.UP * 1.4, -4.0, 1.1)
	happened.emit(&"jumped")


## Kerbs and steps: up at once, the body follows softly.
func step_up(high: float) -> void:
	if high < 0.05 or high > 0.6 or test_move(global_transform, Vector3.UP * (high + 0.03)):
		return
	global_position += Vector3.UP * (high + 0.02) - global_basis.z * 0.05
	_climbed = minf(_climbed + high, 0.6)


func _move_light(delta: float) -> void:
	var at: Vector3 = global_position
	var level: float = _shape.water_level_at(at.x, at.z)
	var was_in: bool = swimming
	swimming = not flying and at.y < level - SWIMS_LOW + 0.12 and _shape.height_at(at.x, at.z) < level - SWIMS_LOW
	if flying and velocity.y < 0.0 and at.y < level - 0.9:
		flying = false
		swimming = true
	if swimming and not was_in:
		SkillSounds.play(self, &"land_water", at, 4.0, 0.8)
		WaterRipples.touch(at, 1.1, -0.12)
	var fall: float = 0.0
	if swimming:
		fall = clampf((level - SWIMS_LOW - at.y) * 6.0, -3.0, 4.0)
		WaterRipples.touch(at - global_basis.z * 0.8, 0.5, 0.004 * minf(speed, 4.0))
	elif flying or not is_on_floor():
		fall = velocity.y - gravity * delta
	velocity = -global_basis.z * speed + Vector3.UP * fall
	floor_snap_length = 0.0 if flying or swimming else 0.6
	move_and_slide()
	# What was really done, also uphill: the way along the ground counts, not its shadow.
	var done: float = (global_position - at).length() / delta
	if done < absf(speed) * 0.7 and not flying:
		speed = move_toward(speed, done * signf(speed), 40.0 * delta)
	if flying:
		_air += delta
		if is_on_floor() and _air > 0.12:
			flying = false
			SkillSounds.play(self, &"hoof_1", global_position, 3.0, 0.8)
			SkillSounds.play(self, &"land_dirt", global_position, 0.0, 0.8)
			if ridden:
				Rumble.landing(6.0)
			happened.emit(&"landed")


## Whoever stands in the way: thrown aside by a gallop, only pushed by a trot.
func _trample(delta: float) -> void:
	# The clock of the game, not of the computer: tests run faster than real time.
	_clock += delta
	if _clock < _next_trample:
		return
	_next_trample = _clock + 0.05
	var ahead: Vector3 = -global_basis.z
	var without: Array[RID] = [get_rid()]
	if rider != null:
		without.append(rider.get_rid())
	for found: Hit in HitFinder.in_front(self, global_position + Vector3.UP * 1.0 + ahead * 0.5, ahead, 1.3, 0.7, without):
		var thing: Object = HitFinder.thing(found)
		var who: Variant = found.key if found.key != null else Hit.answers(thing)
		if who == null or _clock < float(_trampled.get(who, 0.0)):
			continue
		_trampled[who] = _clock + 1.2
		var aside: float = signf((found.at - global_position).dot(global_basis.x))
		var way: Vector3 = ahead + global_basis.x * (aside if aside != 0.0 else 1.0) * 0.8
		var throws: bool = speed > tramples_from
		var hit: Hit = Hit.make(&"hoof", 4.6 if throws else 0.1, way, found.at, rider)
		hit.key = found.key
		hit.fells = throws
		hit.push = 2.4 if throws else 1.1
		hit.on(thing)
		happened.emit(&"trampled" if throws else &"pushed")


# --- Body -----------------------------------------------------------------------------------

func _leap(high: float) -> void:
	flying = true
	_air = 0.0
	_jump_asked = 0.0
	velocity.y = sqrt(2.0 * gravity * (maxf(high, 0.35) + 0.38))
	wind = maxf(wind - 0.03, 0.0)
	SkillSounds.play(self, &"life_horse", global_position + Vector3.UP * 1.4, -4.0, 1.1)
	happened.emit(&"jumped")


func _move(delta: float) -> void:
	_jump_asked = maxf(_jump_asked - delta, 0.0)
	if not flying and not _sees_jump and _jump_asked > 0.0 and _jump_asked < 0.35 and speed > 3.0 and is_on_floor():
		_leap(0.35)
	var fall: float = velocity.y - gravity * delta if flying or not is_on_floor() else 0.0
	var v: Vector3 = -global_basis.z * speed
	velocity = Vector3(v.x, fall, v.z)
	floor_snap_length = 0.0 if flying else 0.5
	move_and_slide()
	var real: float = Vector2(velocity.x, velocity.z).dot(Vector2(-global_basis.z.x, -global_basis.z.z))
	if absf(real) < absf(speed) - 0.3:
		speed = real
	if flying:
		_air += delta
		if is_on_floor() and _air > 0.12:
			flying = false
			trust = minf(trust + 0.008, 1.0)
			SkillSounds.play(self, &"hoof_1", global_position, 3.0, 0.8)
			SkillSounds.play(self, &"land_dirt", global_position, 0.0, 0.8)
			happened.emit(&"landed")


func _pose(delta: float) -> void:
	var ahead: Vector3 = -global_basis.z
	var goal: float = 0.0
	if not flying:
		var front: Dictionary = ray(global_position + ahead * HALF_LONG + Vector3.UP * 0.9, Vector3.DOWN * 2.0)
		var hind: Dictionary = ray(global_position - ahead * HALF_LONG + Vector3.UP * 0.9, Vector3.DOWN * 2.0)
		if not front.is_empty() and not hind.is_empty():
			goal = atan((front.position.y - hind.position.y) / (HALF_LONG * 2.0))
	else:
		goal = clampf(velocity.y * 0.075, -0.32, 0.36)
	_slope = lerpf(_slope, clampf(goal, -0.9, 0.9), 1.0 - exp(-8.0 * delta))
	_climbed *= exp(-12.0 * delta)
	body.position.y = -_climbed
	body.rotation.x = _slope
	body.rotation.z = clampf(turning * speed * 0.022, -0.22, 0.22)
	body.tucked = lerpf(body.tucked, 0.9 * smoothstep(0.0, 0.16, _air) if flying else 0.0, 1.0 - exp(-10.0 * delta))
	_toss = maxf(_toss - delta, 0.0)
	body.blown = 1.0 - wind
	var fast: float = smoothstep(4.0, 10.0, speed)
	# Alone: head in the grass. Under the saddle: high when afraid or held, stretched in the gallop.
	var head: float = -0.10 + 0.30 * fast - 0.18 * float(hauling) - 0.28 * fear
	if not ridden and _walk_to == Vector3.INF and fear < 0.1 and speed < 0.3:
		head = body.graze_nod() * smoothstep(1.0, 2.5, _graze)
	body.nod = head + 0.30 * sin(_toss * 17.0) * minf(_toss, 0.5)
	body.look = clampf(turning * 0.45 + 0.15 * sin(Time.get_ticks_msec() * 0.0006) * float(speed < 0.3), -0.7, 0.7)
	body.advance(delta, speed, turning)


func _on_hoof(which: int) -> void:
	var loud: float = [-11.0, -6.0, -3.0, -1.0][body.gait.kind]
	SkillSounds.play(self, StringName("hoof_%d" % (which + 1)), global_position, loud, 1.0 if which < 2 else 0.9)
	if _shape.water_depth_at(global_position.x, global_position.z) > 0.05:
		SkillSounds.play(self, &"step_water", global_position, loud, 0.8)
		WaterRipples.touch(global_position, 0.4, 0.02)
