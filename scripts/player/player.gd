class_name Player
extends CharacterBody3D
## Walking, running, sneaking and jumping; everything else the body can do is
## in moves/moves.gd. Slopes, snow and water slow the player down.

const LEVEL: StringName = &"running"
## A change of height of the ground in one step of the physics that counts as a stair, metres.
const STEP_SEEN: float = 0.04
## What the level playful changes: the body answers at once, hills and snow
## hardly slow it down, and it jumps higher. Middle and real: the values below.
const LIGHT: Dictionary = {&"walk_speed": 3.2, &"run_speed": 7.2, &"sneak_speed": 2.0, &"start_response": 13.0, &"stop_response": 15.0, &"air_response": 4.5,
	&"run_response": 1.0, &"turn_speed": 15.0, &"turn_rate_walk": 14.0, &"turn_rate_run": 8.0, &"push": 46.0, &"brake": 55.0, &"climb_factor": 0.80, &"steepest_slope_deg": 52.0, &"snow_drag": 0.12, &"wading_factor": 0.75,
	&"jump_speed": 6.0, &"gravity": 16.0, &"hard_landing": 13.0, &"stumble_seconds": 0.25, &"roll_length": 4.4, &"roll_seconds": 0.48, &"roll_effort": 0.0,
	&"climb_height": 2.6, &"climb_effort": 0.0, &"climb_time": 0.62}

@export_group("Speed")
@export var walk_speed: float = 2.6
@export var run_speed: float = 5.6
@export var sneak_speed: float = 1.25
## How quickly the body follows the stick, per second: higher = more abrupt.
@export var start_response: float = 6.5
@export var stop_response: float = 9.0
@export var air_response: float = 1.4
## A running body has weight: it changes its direction so much more slowly. 1 = like walking.
@export var run_response: float = 0.62
## Downhill the legs run a little by themselves, share more speed on a 25° slope.
@export var downhill_gain: float = 0.10
## How quickly the body turns towards the walking direction.
@export var turn_speed: float = 9.0
@export_subgroup("Steering")
## How quickly the direction of walking swings round, radians per second: walking, running.
@export var turn_rate_walk: float = 8.0
@export var turn_rate_run: float = 4.5
## Share of the speed left in the sharpest corner.
@export var corner_speed: float = 0.72
## The legs push no harder than this, and brake so hard to turn back, m/s².
@export var push: float = 18.0
@export var brake: float = 26.0
## A run back to where one came from: from this angle and this speed on one brakes on the front foot.
@export var turn_back_deg: float = 125.0
@export var turn_back_from: float = 4.4
@export_group("Slopes")
## Share of speed left when climbing straight up a 45° slope.
@export var climb_factor: float = 0.42
@export var steepest_slope_deg: float = 48.0
@export_group("Snow")
## Share of speed lost in full snow away from the path.
@export var snow_drag: float = 0.28
@export_group("Water")
## Deeper than this the player does not go, metres.
@export var wading_depth: float = 1.05
## Share of speed left at that depth.
@export var wading_factor: float = 0.35
@export_group("Jump")
@export var jump_speed: float = 4.3
@export var gravity: float = 13.0
## A jump still works so long after the edge, and is remembered so long before landing, seconds.
@export var late_jump: float = 0.13
@export var early_jump: float = 0.14
## Share of the upward speed left when the key is let go early.
@export var short_jump: float = 0.5
## Falling faster than this hurts, m/s; with speed the body rolls instead.
@export var hard_landing: float = 8.6
@export var stumble_seconds: float = 0.55
@export_group("Moves")
@export var roll_length: float = 3.2
@export var roll_seconds: float = 0.62
@export var roll_effort: float = 0.10
## With a tray in the hand the roll becomes a spin.
@export var spin_length: float = 1.7
@export var spin_seconds: float = 0.50
## With a tray a tap on sneak is a quick bow, seconds.
@export var duck_seconds: float = 0.65
## Lower edges are simply stepped on.
@export var step_height: float = 0.38
@export var ledge_reach: float = 0.75
## Up to here over a thin wall, and up to here onto an edge.
@export var vault_height: float = 1.25
@export var climb_height: float = 2.15
@export var climb_effort: float = 0.07
## Times the usual seconds for climbing and jumping over.
@export var climb_time: float = 1.0
@export_subgroup("Slide")
@export var slide_ends_deg: float = 17.0
## Sneaking while running starts a slide from this slope on.
@export var slide_from_deg: float = 22.0
@export var slide_friction: float = 3.4
@export var slide_steering: float = 5.0
@export var slide_speed: float = 11.0
@export_subgroup("Swim")
## Off: deep water stops the player at its edge.
@export var can_swim: bool = true
@export var swim_speed: float = 1.25
## The body swims from this depth on; its feet hang so far below the surface.
@export var swim_depth: float = 1.3
@export var swim_low: float = 1.35

@onready var _body: Figure = $Body
@onready var _shape: CollisionShape3D = $Shape
@onready var _footsteps: Footsteps = $Footsteps
@onready var _camera_rig: Node3D = $CameraRig
@onready var _survival: Survival = $Survival
@onready var _influence: Influence = $Influence

var moves: Moves
var steering: Steering
## What the player carries, one thing in each hand.
var hands: TwoHands
## What can be drawn and is chosen, and what blows do to the player.
var gear: Gear
var life: PlayerLife
## The tool or craft in hand, null = none; see skills/skill.gd.
var skill: Skill
## Body turned to this direction whatever the legs do, NAN = free. For aiming and fencing.
var facing: float = NAN
## Skills slow the legs down.
var speed_limit: float = INF
## Neither legs nor moves work, for kneeling or a landed fish.
var rooted: bool = false
## Something else says where the legs go, 0-1 long in the world; ZERO = the keys do.
var led := Vector3.ZERO
var sneaking: bool = false
## Skis, saddle or anything else that moves the body instead of the legs, null = on foot.
var other_way: OtherWay

## Jumps in the air, wall runs and glides; null = the other way on foot.
var acrobat: Acrobat

var _usual: Dictionary = {}
var _boat: Node3D
var _since_floor: float = 0.0
var _since_jump: float = 10.0
var _fall_speed: float = 0.0
var _stumble: float = 0.0
var _crouch: float = 0.0
## A quick bow, seconds left.
var _ducks: float = 0.0
var _flying: bool = false
## Share of the speed left on a slope, without the jumps of steps.
var _uphill: float = 1.0
## Turning of the body now, radians per second.
var _spin: float = 0.0
## Height the body still has to catch up with after a step up (or down, negative), metres.
var _step_left: float = 0.0
## Where the last physics step ended.
var _stood := Vector3.INF
var _foot_ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	Smooth.carry(self)
	Smooth.carry(_body)
	for id: StringName in LIGHT:
		_usual[id] = get(id)
	_fit_level()
	Options.changed.connect(_fit_level)
	floor_max_angle = deg_to_rad(steepest_slope_deg)
	floor_snap_length = 0.45
	moves = Moves.new(self)
	steering = Steering.new(self)
	life = PlayerLife.new()
	add_child(life)
	gear = Gear.new()
	add_child(gear)
	_camera_rig.add_child.call_deferred(UnderWater.new())
	add_child(OwnCar.new())
	add_child(OwnPlane.new())
	add_child(OwnHelicopter.new())
	add_child(OwnJet.new())
	add_child(OwnHorse.new())
	var shape: TerrainShape = TerrainShape.shared()
	global_position.y = shape.height_at(global_position.x, global_position.z) + 0.1
	_foot_ray.exclude = [get_rid()]
	_foot_ray.collision_mask = collision_mask
	_body.motion.feet.ground = _ground_at


func _fit_level() -> void:
	var values: Dictionary = LIGHT if Levels.of(LEVEL) == Levels.Kind.PLAYFUL else _usual
	for id: StringName in values:
		set(id, values[id])
	if other_way == null:
		floor_max_angle = deg_to_rad(steepest_slope_deg)
	var agile: bool = Levels.of(LEVEL) == Levels.Kind.PLAYFUL and PlayWays.of(LEVEL, &"quick") == Acrobat.WAY
	if agile != (acrobat != null):
		if acrobat != null:
			acrobat.let_go(_body)
		acrobat = Acrobat.new(self) if agile else null


func _physics_process(delta: float) -> void:
	# Set down somewhere else by a journey, a story or a test.
	if global_position.distance_to(_stood) > 1.0 + velocity.length() * delta * 3.0:
		Smooth.jump(self)
	_step(delta)
	_stood = global_position


func _step(delta: float) -> void:
	if other_way != null:
		other_way.advance(delta)
		return
	var wish: Vector3 = _wish()
	_since_jump = 0.0 if Input.is_action_just_pressed(&"jump") and not Reading.takes(&"jump") else _since_jump + delta
	_stumble = maxf(_stumble - delta, 0.0)
	if moves.busy():
		steering.forget()
		_spin = 0.0
		moves.advance(delta, wish)
		_animate_move(delta)
		return
	var on_floor: bool = is_on_floor()
	_since_floor = 0.0 if on_floor else _since_floor + delta
	if rooted:
		wish = Vector3.ZERO
	elif _start_move(wish):
		return
	_ducks = maxf(_ducks - delta, 0.0)
	_crouch = move_toward(_crouch, 1.0 if sneaking else (0.75 if _ducks > 0.0 else 0.0), delta * (9.0 if _ducks > 0.0 else 5.5))
	# The edges of steps are steep for a moment: only what lasts slows down.
	_uphill = lerpf(_uphill, _slope_factor(wish), 1.0 - exp(-10.0 * delta))
	var goal: Vector3 = wish * _speed_now() * _uphill
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor:
		flat = steering.advance(flat, goal, delta)
	else:
		steering.forget()
		flat = flat.lerp(goal, 1.0 - exp(-air_response * delta)).move_toward(goal, 0.8 * delta)
	flat = _wade(flat, delta)
	velocity.x = flat.x
	velocity.z = flat.z
	var high: float = global_position.y
	if on_floor:
		_step_up(flat, delta)
		if acrobat != null:
			acrobat.landed()
	else:
		velocity.y -= gravity * delta
		if acrobat != null and not rooted and skill == null:
			flat = acrobat.fly(flat, wish, delta)
			if acrobat.gliding or acrobat.wall != Vector3.ZERO or velocity.y > 0.0:
				_fall_speed = 0.0
			velocity.x = flat.x
			velocity.z = flat.z
		_fall_speed = maxf(_fall_speed, -velocity.y)
		if velocity.y > 0.0 and Input.is_action_just_released(&"jump") and (acrobat == null or not acrobat.is_own_jump()):
			velocity.y *= short_jump
	move_and_slide()
	var by_step: float = global_position.y - high
	if on_floor and is_on_floor() and absf(by_step) > STEP_SEEN and absf(by_step) > flat.length() * delta * 0.8:
		# Up or down a step at once: the body follows softly.
		_step_left = clampf(_step_left + by_step, -step_height, step_height)
	if is_on_floor() and _fall_speed > 0.0:
		_land(flat)
	_animate_body(flat, delta)


## Where the stick points, 0-1 long.
func _wish() -> Vector3:
	if led != Vector3.ZERO:
		return led
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	stick = (stick + _influence.drift() * stick.length()).limit_length(1.0)
	return Basis(Vector3.UP, _camera_rig.rotation.y) * Vector3(stick.x, 0.0, stick.y)


func _speed_now() -> float:
	var running: bool = Input.is_action_pressed(&"run") and _survival.can_run() and not sneaking
	var speed: float = run_speed if running else (sneak_speed if sneaking else walk_speed)
	speed = minf(speed, speed_limit) * hands.pace()
	return speed * _survival.speed_factor() * _snow_factor() * lerpf(1.0, 0.25, smoothstep(0.0, stumble_seconds * 0.5, _stumble))


## Jump, roll, climb, slide or swim, if a key or the ground asks for it.
func _start_move(wish: Vector3) -> bool:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var ahead: Vector3 = wish.normalized() if wish.length() > 0.2 else -_body.global_basis.z
	var held: bool = skill != null and skill.holds_body()
	if can_swim and _water_depth() > swim_depth:
		moves.ahead = ahead
		if Levels.of(Swimmer.LEVEL) != Levels.Kind.REAL:
			go_by(Swimmer.chosen())
			return true
		_let_go()
		moves.swim()
		return true
	if Input.is_action_just_pressed(&"roll") and _since_floor < late_jump and _survival.can_run():
		_survival.spend(roll_effort)
		sneaking = false
		if hands.spins():
			moves.spin(ahead, flat.length())
		else:
			moves.roll(ahead, flat.length())
		return true
	if hands.spins():
		if Input.is_action_pressed(&"sneak"):
			_ducks = duck_seconds
	elif Input.is_action_just_pressed(&"sneak"):
		sneaking = not sneaking
	var steep: float = moves.steepness()
	var dives: bool = sneaking and is_on_floor() and flat.length() > walk_speed * 1.2 and steep > deg_to_rad(slide_from_deg)
	if sneaking and Input.is_action_pressed(&"run") and wish.length() > 0.5:
		sneaking = not _has_headroom()
	var falls: bool = not is_on_floor() and steep > floor_max_angle and velocity.y < -0.5 and _since_floor > 0.12
	if falls or dives:
		moves.ahead = ahead
		sneaking = false
		moves.slide()
		return true
	if held:
		return false
	if _since_jump < early_jump and _since_floor < late_jump:
		if wish.length() > 0.2 and hands.free_hands() > 0 and moves.try_ledge(ahead, hands.reach_up(climb_height), true):
			if hands.free_hands() < 2:
				moves.slow_down(hands.slower)
			_survival.spend(climb_effort * moves.edge_height)
			sneaking = false
			_since_jump = 10.0
			return true
		if sneaking:
			sneaking = false
			_since_jump = 10.0
			return false
		velocity.y = jump_speed
		_since_jump = 10.0
		_since_floor = 10.0
	elif not is_on_floor() and wish.length() > 0.5 and velocity.y < 1.5 and hands.free_hands() == 2 and moves.try_ledge(ahead, 1.7, false):
		# In the air the hands catch an edge by themselves.
		_survival.spend(climb_effort * 1.3)
		return true
	return false


func _land(flat: Vector3) -> void:
	var speed: float = _fall_speed
	_fall_speed = 0.0
	Rumble.landing(speed)
	if speed < hard_landing:
		return
	_survival.spend(0.12)
	if flat.length() > 2.0:
		moves.roll(flat, flat.length())
	else:
		_stumble = stumble_seconds


## Low edges, stairs and kerbs: up at once, the body follows softly.
func _step_up(flat: Vector3, delta: float) -> void:
	if flat.length() < 0.15:
		return
	var ahead: Vector3 = flat.normalized() * maxf(flat.length() * delta, 0.06)
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, ahead, hit) or hit.get_angle() < floor_max_angle:
		return
	var up: Vector3 = Vector3.UP * step_height
	if test_move(global_transform, up):
		return
	var raised: Transform3D = global_transform.translated(up)
	var over: Vector3 = flat.normalized() * 0.22
	if test_move(raised, over):
		return
	if not test_move(raised.translated(over), -up, hit) or hit.get_angle() > floor_max_angle:
		return
	var higher: float = step_height + hit.get_travel().y
	if higher > 0.03:
		global_position += Vector3.UP * (higher + 0.01) + flat.normalized() * 0.03


func _has_headroom() -> bool:
	return not test_move(global_transform, Vector3.UP * 0.5)


func _water_depth() -> float:
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector3 = global_position
	var level: float = shape.water_level_at(at.x, at.z)
	return level - at.y if at.y < level else 0.0


## Cold arms and heavy clothes make the strokes shorter.
func swim_now() -> float:
	return swim_speed * _survival.speed_factor() * lerpf(1.0, 0.85, _survival.dampness)


# --- Other ways to move ---------------------------------------------------------

func go_by(way: OtherWay) -> void:
	on_foot()
	if acrobat != null:
		acrobat.let_go(_body)
	if not way.keeps_skill:
		_let_go()
	hands.make_room(way.hands_needed())
	moves.stop()
	other_way = way
	_draw_between(way.runs_smooth)
	_body.position.y = 0.0
	way.begin(self)


## On the own legs, with nothing in the way of simply walking off.
func is_walking() -> bool:
	return other_way == null and _boat == null and skill == null and not rooted and is_on_floor()


func land_changed(by: Vector3) -> void:
	if _stood != Vector3.INF:
		_stood += by


func on_foot() -> void:
	if other_way == null:
		return
	var old: OtherWay = other_way
	other_way = null
	old.end()
	_draw_between(true)
	floor_max_angle = deg_to_rad(steepest_slope_deg)
	floor_snap_length = 0.45
	floor_stop_on_slope = true
	_body.position.y = 0.0
	_fall_speed = 0.0
	_step_left = 0.0


## In between the physics steps, or as the thing one sits on is drawn.
func _draw_between(yes: bool) -> void:
	if yes == is_physics_interpolated():
		return
	for part: Node in [self, _body]:
		if yes:
			Smooth.on(part)
		else:
			Smooth.off(part)
	Smooth.jump(self)


## Puts the player somewhere else at once, whatever he does now: tools, saddle,
## ladder and boat are left, camera and body are as usual again. What the hands
## carry comes along. yaw: where to look, NAN = as before. The only right way to jump.
func put_at(at: Vector3, yaw: float = NAN) -> void:
	if _boat != null:
		if _boat.has_method("let_off"):
			_boat.call("let_off")
		stand_up(at)
	on_foot()
	put_away()
	moves.stop()
	steering.forget()
	_spin = 0.0
	sneaking = false
	velocity = Vector3.ZERO
	_stumble = 0.0
	_ducks = 0.0
	_fall_speed = 0.0
	_step_left = 0.0
	_body.position = Vector3.ZERO
	_body.rotation = Vector3(0.0, _body.rotation.y if is_nan(yaw) else yaw, 0.0)
	global_position = at
	if not is_nan(yaw):
		_camera_rig.set("yaw", yaw)
	_camera_rig.call("snap")


# --- Skills -------------------------------------------------------------------

func take_up(what: Skill) -> void:
	# From the saddle one can strike and shoot.
	if other_way == null or not other_way.lets_use(what):
		on_foot()
	put_away()
	hands.make_room(what.hands_needed())
	skill = what
	skill.begin(self)


func put_away() -> void:
	if skill == null:
		return
	var old: Skill = skill
	skill = null
	old.end()
	facing = NAN
	speed_limit = INF
	rooted = false
	led = Vector3.ZERO
	_camera_rig.set("aim", 0.0)


## Blows of others, see Hit.
func take_hit(hit: Hit) -> StringName:
	return life.take(hit)


## A blow: the body gives way for a moment. shove: metres per second.
func stagger(seconds: float, shove: Vector3 = Vector3.ZERO) -> void:
	_stumble = maxf(_stumble, minf(seconds, stumble_seconds))
	velocity += shove


## Hands are needed for something else.
func _let_go() -> void:
	sneaking = false
	put_away()


## Is the head lower than usual?
func bows() -> float:
	return _crouch


## The boat moves the player from now on; their feet stand on its floor.
func sit_in(boat: Node3D, camera_distance: float, seat_height: float) -> void:
	on_foot()
	_let_go()
	hands.make_room(2)
	moves.stop()
	set_physics_process(false)
	velocity = Vector3.ZERO
	_shape.disabled = true
	_boat = boat
	_body.sit(seat_height)
	_camera_rig.set("extra_distance", camera_distance - float(_camera_rig.get("distance")))
	_camera_rig.call("ignore", boat)


func stand_up(at: Vector3) -> void:
	global_position = at
	_shape.disabled = false
	_boat = null
	_draw_between(true)
	_body.stand()
	_camera_rig.set("extra_distance", 0.0)
	set_physics_process(true)


func _process(_delta: float) -> void:
	RenderingServer.global_shader_parameter_set(&"player_position", Smooth.place(self))
	if _boat != null:
		_hold_oars()
		_animate_head()


## The hands stay on the oars.
func _hold_oars() -> void:
	var handles: Array[Vector3] = []
	for point: Vector3 in _boat.call("handles"):
		handles.append(Smooth.seen(_body).affine_inverse() * point)
	_body.motion.handles = handles


## Water slows the player down and deep water stops them at its edge.
func _wade(flat: Vector3, delta: float) -> Vector3:
	var shape: TerrainShape = TerrainShape.shared()
	var here: Vector3 = global_position
	var depth: float = shape.water_depth_at(here.x, here.z)
	if depth <= 0.05 or here.y > shape.water_level_at(here.x, here.z):
		return flat
	var limit: float = lerpf(run_speed, walk_speed * wading_factor, smoothstep(0.1, wading_depth, depth))
	flat = flat.limit_length(limit)
	if can_swim:
		return flat
	# Slide along the drop-off instead of sticking to it.
	for part: Vector3 in [flat, Vector3(flat.x, 0, 0), Vector3(0, 0, flat.z)]:
		var next: Vector3 = here + part * maxf(delta, 0.05)
		var deeper: float = shape.water_depth_at(next.x, next.z)
		if deeper < wading_depth or deeper < depth:
			return part
	return Vector3.ZERO


## Deep snow is heavy going; the trodden path is easier.
func _snow_factor() -> float:
	var at: Vector3 = global_position
	var off_path: float = smoothstep(0.8, 2.5, TerrainShape.shared().trodden_distance(at.x, at.z))
	return 1.0 - Weather.snow_cover_at(at.y) * lerpf(0.08, snow_drag, off_path) * (1.0 - _survival.inside)


func _slope_factor(direction: Vector3) -> float:
	if not is_on_floor() or direction.length() < 0.05:
		return 1.0
	# 0 on level ground or downhill, 1 straight up a 45° slope.
	var climb: float = -direction.normalized().dot(get_floor_normal()) / 0.7071
	if climb < 0.0:
		# Steeper than this one brakes again.
		return 1.0 + downhill_gain * smoothstep(0.08, 0.60, -climb) * smoothstep(1.0, 0.7, -climb) * (0.0 if sneaking else 1.0)
	return lerpf(1.0, climb_factor, clampf(climb, 0.0, 1.0))


## Turns the figure and tells it what the body does; feet and arms follow the
## footsteps, see FigureMotion.
func _animate_body(flat: Vector3, delta: float) -> void:
	var speed: float = flat.length()
	if not is_nan(facing):
		_turn_to(facing, turn_speed * 2.0, delta)
	elif steering.turning_back:
		_turn_to(atan2(steering.travel.x, steering.travel.z), turn_speed * 1.25, delta)
	elif speed > 0.2:
		_turn_to(atan2(-flat.x, -flat.z), turn_speed * 1.6, delta)
	else:
		_turn_to(_body.rotation.y, turn_speed * 1.6, delta)
	_step_left = _step_left * exp((-11.0 if _step_left > 0.0 else -18.0) * delta)
	_body.position.y = -_step_left
	_set_height(_crouch)
	var motion: FigureMotion = _body.motion
	motion.act = &"hit" if _stumble > 0.0 else &""
	motion.act_time = 1.0 - _stumble / stumble_seconds
	motion.crouch = maxf(_crouch, _stumble / stumble_seconds * 0.8)
	motion.drunk = _influence.unsteady()
	_footsteps.quiet = lerpf(1.0, 0.35, _crouch)
	motion.velocity = flat if is_on_floor() else Vector3(velocity.x, 0.0, velocity.z)
	motion.snow = Weather.snow_cover_at(global_position.y) * (1.0 - _survival.inside)
	motion.airborne = _flies()
	if acrobat != null:
		acrobat.pose(_body, delta)
		motion.airborne = motion.airborne and acrobat.wall == Vector3.ZERO
	motion.rising = velocity.y
	var slope := Vector2.ZERO
	if is_on_floor():
		var up: Vector3 = get_floor_normal()
		slope = -Vector2(up.dot(-_body.basis.z), up.dot(_body.basis.x)) / maxf(up.y, 0.3)
	# The edges of steps point everywhere: the body feels the way, not every edge.
	motion.slope = motion.slope.lerp(slope, 1.0 - exp(-12.0 * delta))
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector3 = global_position
	motion.water = shape.water_depth_at(at.x, at.z) if at.y < shape.water_level_at(at.x, at.z) else 0.0
	_animate_head()


## In the air, but not where the feet only change over the edge of a step.
func _flies() -> bool:
	if is_on_floor():
		_flying = false
	elif not _flying:
		_flying = velocity.y > 0.5 or not test_move(global_transform, Vector3.DOWN * 0.35)
	return _flying


## The body turns like something with weight: softly on, softly off, without swinging past.
func _turn_to(yaw: float, stiff: float, delta: float) -> void:
	var left: float = angle_difference(_body.rotation.y, yaw)
	var side: float = _body.motion.feet.turn_side
	if side != 0.0 and absf(left) > 2.2 and signf(left) != side:
		left += TAU * side  # over the foot that stands, so that the legs do not cross
	_spin += (left * stiff * stiff - 2.0 * stiff * _spin) * delta
	_body.rotation.y = wrapf(_body.rotation.y + _spin * delta, -PI, PI)


## Another way hands the body over in the middle of a movement: no picture of it standing in between.
func show_move() -> void:
	_animate_move(0.0)


## Roll, vault, climb, slide and swim have poses of their own.
func _animate_move(delta: float) -> void:
	var motion: FigureMotion = _body.motion
	var way: float = atan2(-moves.ahead.x, -moves.ahead.z)
	if moves.kind == Moves.Kind.SPIN:
		_body.rotation.y = wrapf(way + moves.turned * TAU * smoothstep(0.0, 1.0, moves.time), -PI, PI)
	else:
		_body.rotation.y = lerp_angle(_body.rotation.y, way, 1.0 - exp(-turn_speed * 1.6 * delta))
	_body.position.y = 0.0
	if acrobat != null:
		acrobat.let_go(_body)
	_step_left = 0.0
	_crouch = 0.0
	_fall_speed = 0.0
	_since_floor = 0.0
	# A swimmer hangs upright in the water; piers and boats must stop the head.
	_set_height({Moves.Kind.NONE: 0.0, Moves.Kind.SPIN: 0.0, Moves.Kind.SWIM: 0.15}.get(moves.kind, 1.0))
	motion.act = Moves.POSES[moves.kind]
	motion.act_time = moves.time
	motion.act_height = moves.edge_height
	motion.act_hangs = moves.hangs
	motion.crouch = 0.0
	motion.velocity = Vector3(velocity.x, 0.0, velocity.z)
	motion.airborne = false
	motion.water = 0.0
	motion.slope = Vector2.ZERO
	_animate_head()


## The body's space gets lower while it sneaks or rolls.
func _set_height(low: float) -> void:
	var tall: float = lerpf(1.78, 1.15, low)
	var capsule: CapsuleShape3D = _shape.shape
	if absf(capsule.height - tall) > 0.005:
		capsule.height = tall
		_shape.position.y = tall * 0.5


## Cold, breath and shelter; the head turns towards what the player looks at.
func _animate_head() -> void:
	var motion: FigureMotion = _body.motion
	motion.strain = _survival.strain()
	motion.cold = smoothstep(0.6, 0.1, _survival.warmth)
	_body.exposed = 1.0 - _survival.inside
	var aside: float = wrapf(float(_camera_rig.get("yaw")) - _body.rotation.y, -PI, PI)
	motion.look_at = Vector2(aside, float(_camera_rig.get("pitch")) + 0.08)
	# Seen from the front, the figure does not twist its neck backwards.
	motion.look_weight = 0.75 * smoothstep(2.3, 1.2, absf(aside))


## Height of whatever a foot would stand on there: grass, stairs, planks.
func _ground_at(point: Vector3) -> float:
	# A long step down a slope ends far below the body: look along the slope, too.
	var way: Vector3 = _body.basis.inverse() * (point - global_position)
	var slope: Vector2 = _body.motion.slope
	var even: float = clampf(-way.z * slope.x + way.x * slope.y, -FigureFeet.LONG_FALL, FigureFeet.LONG_FALL)
	_foot_ray.from = Vector3(point.x, global_position.y + maxf(even + FigureFeet.SLOPE_ROOM, 0.55), point.z)
	_foot_ray.to = Vector3(point.x, global_position.y + minf(even - FigureFeet.SLOPE_ROOM, -0.55), point.z)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_foot_ray)
	# Flying, the ground is out of reach; over an edge a standing foot stays level.
	return hit.position.y if not hit.is_empty() else global_position.y - (0.55 if _flying else 0.0)
