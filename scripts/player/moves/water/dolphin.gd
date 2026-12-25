class_name Dolphin
extends Swimmer
## The second way of swimming: a body that glides, keeps its speed and flies out
## of the water in long bows.
##
## Stick: glide where the camera looks. Run held: bow after bow, by itself. Jump
## below: straight up and high out. Roll: dash; in the air: turn over, which
## gives speed for the next dive.

const WAY: StringName = &"dolphin"

@export_group("Dolphin")
@export var cruise: float = 7.5
@export var full: float = 11.5
@export var fastest: float = 15.0
## m/s²: gathering speed, losing what is too much, stopping.
@export var gathers: float = 17.0
@export var glides_out: float = 2.4
@export var stops: float = 6.0
## Radians per second.
@export var turns: float = 4.0
## A bow goes down to this depth and then up again, and only from above this.
@export var bow_deep: float = 1.5
@export var bow_from: float = 3.6
@export var flip_seconds: float = 0.55
@export var flip_gives: float = 2.0
## Too shallow for bows.
@export var needs_depth: float = 1.9

var way := Vector3.FORWARD
var pace: float = 0.0
var flips: int = 0

var _up: bool = false
var _flip: float = 0.0
var _gift: float = 0.0


func _init() -> void:
	leap_speed = 8.6
	fastest_leap = 11.5
	crawl_speed = 5.0


func _begin() -> void:
	super()
	_pose.arms_back = 1.0
	_pose.wave = 1.7
	pace = player.velocity.length()
	way = player.velocity.normalized() if pace > 1.0 else _pose.ahead()


func _advance(delta: float) -> void:
	_flip = maxf(_flip - delta / flip_seconds, 0.0)
	_pose.flip = TAU * smoothstep(0.0, 1.0, 1.0 - _flip) if _flip > 0.0 else 0.0
	super(delta)


func _on_surface(delta: float) -> void:
	var wish: Vector3 = _level_wish()
	var here: Vector3 = player.global_position
	if Input.is_action_pressed(&"run") and wish.length() > 0.3 and not player.is_on_wall() and shape.water_depth_at(here.x, here.z) > needs_depth:
		at = At.UNDER
		_under_time = 0.0
		_up = false
		way = (wish.normalized() + Vector3.DOWN * 0.6).normalized()
		pace = maxf(level(player.velocity).length(), cruise)
		SkillSounds.play(self, &"land_water", here, -8.0, 1.1)
		WaterRipples.touch(here, 0.5, -0.05)
		did.emit(&"dived")
		return
	super(delta)
	pace = player.velocity.length()
	if at == At.UNDER:
		way = player.velocity.normalized()


func _under(delta: float) -> void:
	_under_time += delta
	var asks: Vector3 = _free_wish()
	var fast: bool = Input.is_action_pressed(&"run")
	var rises: float = Input.get_action_strength(&"jump") if breath > 0.0 else 1.0
	var sinks: float = Input.get_action_strength(&"sneak") if breath > 0.0 else 0.0
	var steers: bool = asks.length() > 0.2
	var goal: float = (full if fast else cruise) * minf(asks.length(), 1.0) * speed_share
	if rises + sinks > 0.0:
		asks += Vector3.UP * (rises * 1.8 - sinks * 1.5)
		goal = (full if rises > 0.0 or fast else cruise) * speed_share
	elif fast and steers and surface_above() < bow_from and absf(asks.normalized().y) < 0.5:
		if surface_above() > bow_deep or _under_time > 0.7 or above_bed() < 0.5:
			_up = true
		asks = level(asks).normalized() + Vector3.UP * (0.95 if _up else -0.55)
	elif not steers and pace < 2.5:
		# Left alone it always comes up.
		asks = Vector3.UP
		goal = floats_up * 1.5
	pace = move_toward(pace, goal, delta * (gathers if goal > pace else (glides_out if goal > 0.0 else stops)))
	if asks.length() > 0.1:
		_turn_to(asks.normalized(), delta)
	player.velocity = way * pace
	player.move_and_slide()
	if player.get_slide_collision_count() > 0:
		pace = player.velocity.length()
		if pace > 0.5:
			way = player.velocity / pace
		if player.is_on_wall() and surface_above() < 1.4:
			# At an edge: up, and the surface climbs out.
			at = At.SURFACE
			return
	_come_up()


## A slow body turns at once, a fast one in a bow.
func _turn_to(goal: Vector3, delta: float) -> void:
	var off: float = way.angle_to(goal)
	if pace < 1.5 or off < 0.01:
		way = goal
		return
	var axis: Vector3 = way.cross(goal)
	if axis.length() < 0.01:
		axis = Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT
	way = way.rotated(axis.normalized(), minf(off, turns * lerpf(1.7, 1.0, minf(pace / full, 1.0)) * delta)).normalized()


func _plunge(v: Vector3) -> void:
	super(v)
	_up = false
	pace = clampf(v.length() + _gift, 0.0, fastest)
	_gift = 0.0
	_flip = 0.0
	way = v.normalized()
	player.velocity = way * pace


func _start_dash() -> void:
	if at != At.AIR:
		super()
		way = _dash_way
		pace = fastest
		return
	if _flip > 0.0:
		return
	_flip = 1.0
	_gift = minf(_gift + flip_gives, 2.0 * flip_gives)
	flips += 1
	SkillSounds.play(self, &"run_water", player.global_position, 0.0, 1.2)
	did.emit(&"flipped")
