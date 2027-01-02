class_name LogRide
extends OtherWay
## Standing on a log that the stream carries away. Nobody falls off: it is meant to
## be fun. Left, right: across the stream. Forward: faster. Back: brake. Jump: hop,
## and the log with you. Use: step off. Walls knock and turn it aside.

@export_group("Speed")
## Metres per second: carried by the stream, pushed, braked.
@export var drifts: float = 7.0
@export var pushed: float = 11.0
@export var braked: float = 3.0
@export var quickens: float = 1.4
## Where the water stands still the log comes to rest.
@export var still_water: float = 1.6
@export_group("Steering")
@export var across: float = 4.2
@export var answers: float = 5.0
## The log needs so much water below it, metres.
@export var needs: float = 0.22
@export var knock_back: float = 2.6
@export_group("Hop")
@export var hop: float = 4.6
@export var gravity: float = 12.0

var log_: FloatLog
var speed: float = 0.0
## Across the stream, m/s, right = positive.
var side: float = 0.0
var yaw: float = 0.0
var height: float = 0.0

var _rise: float = 0.0
var _lean: float = 0.0
var _shaken: float = 0.0
var _time: float = 0.0
var _until_sound: float = 0.0
var _pressed: bool = true
var _on: float = 0.0
var _from: Vector3
var _level: float = 0.0


func _init(what: FloatLog) -> void:
	log_ = what
	runs_smooth = true


func goes_far() -> bool:
	return true


func lies_deep() -> bool:
	return true


func carries() -> Array[Node3D]:
	return [log_]


func land_changed(by: Vector3) -> void:
	super(by)
	_from += by
	_level += by.y


func _begin() -> void:
	log_.be_ridden(true)
	var flow: Vector2 = shape.current_at(log_.global_position.x, log_.global_position.z)
	yaw = atan2(-flow.x, -flow.y)
	speed = 2.0
	_from = player.global_position
	_level = log_.global_position.y
	rig.set("yaw", yaw)
	set_meta(&"hints", [[[&"move_left", &"move_right"], "steer"], [&"move_forward", "faster"], [&"jump", "hop"], [&"interact", "step off"]])
	Prompt.hints(get_meta(&"hints"), 7.0)


func _end() -> void:
	log_.be_ridden(false)
	player.velocity = heading(yaw) * minf(speed, 3.0) + Vector3.UP * 2.0


func hands_needed() -> int:
	return 2


func _advance(delta: float) -> void:
	_time += delta
	_on = minf(_on + delta * 2.6, 1.0)
	_shaken = maxf(_shaken - delta * 2.2, 0.0)
	# The press that began the ride must not end it.
	if _pressed:
		_pressed = Input.is_action_pressed(&"interact")
	elif Input.is_action_just_pressed(&"interact") and not Talking.has_button():
		player.on_foot()
		return
	var wish: Vector2 = stick()
	var at: Vector3 = log_.global_position
	var flow: Vector2 = shape.current_at(at.x, at.z)
	yaw = lerp_angle(yaw, atan2(-flow.x, -flow.y) - side * 0.05, 1.0 - exp(-3.0 * delta))
	_speed_up(delta, wish, at)
	at = _go_across(delta, wish, at, flow)
	_hop(delta)
	var surface: float = shape.water_level_at(at.x, at.z)
	_level = lerpf(_level, surface, 1.0 - exp(-9.0 * delta))
	_place(delta, Vector3(at.x, _level, at.z))


func _speed_up(delta: float, wish: Vector2, at: Vector3) -> void:
	var goal: float = drifts
	if wish.y > 0.1:
		goal = lerpf(drifts, pushed, wish.y)
	elif wish.y < -0.1:
		goal = lerpf(drifts, braked, -wish.y)
	# How far the surface falls ahead: a lake does not carry anybody.
	var ahead: Vector3 = at + heading(yaw) * 4.0
	if shape.water_level_at(at.x, at.z) - shape.water_level_at(ahead.x, ahead.z) < 0.02:
		goal *= still_water / drifts
	speed = lerpf(speed, goal, 1.0 - exp(-quickens * delta))


func _depth(at: Vector3) -> float:
	return shape.water_level_at(at.x, at.z) - shape.height_at(at.x, at.z)


func _go_across(delta: float, wish: Vector2, at: Vector3, flow: Vector2) -> Vector3:
	var along := Vector3(flow.x, 0.0, flow.y)
	var right := Vector3(-flow.y, 0.0, flow.x)
	side = lerpf(side, wish.x * across, 1.0 - exp(-answers * delta))
	# Towards the deep water, before anything is hit.
	var left_deep: float = _depth(at - right * 0.9 + along * 1.2)
	var right_deep: float = _depth(at + right * 0.9 + along * 1.2)
	if left_deep < needs or right_deep < needs:
		var back: float = 1.0 if left_deep < right_deep else -1.0
		if side * back < -1.6 and height <= 0.05:
			_knock()
			side = back * knock_back
		else:
			side += back * 16.0 * delta
	var next: Vector3 = at + (along * speed + right * side) * delta
	if _depth(next) >= needs * 0.6:
		return next
	# Aground: only where there is water, and never stuck.
	for off: float in [0.3, -0.3, 0.8, -0.8, 1.5, -1.5, 2.5, -2.5]:
		var beside: Vector3 = at + along * speed * delta + right * off
		if _depth(beside) >= needs * 0.6:
			return at.move_toward(beside, (speed + 3.0) * delta)
	speed = 0.0
	return at


func _knock() -> void:
	_shaken = 1.0
	speed *= 0.72
	SkillSounds.play(self, &"chop", log_.global_position, -2.0, 0.6)
	SkillSounds.play(self, &"splash", log_.global_position, -4.0, 1.0)
	did.emit(&"knock")


func _hop(delta: float) -> void:
	if height <= 0.0 and Input.is_action_just_pressed(&"jump"):
		_rise = hop
		height = 0.001
		did.emit(&"hop")
	if height > 0.0:
		_rise -= gravity * delta
		height += _rise * delta
		if height <= 0.0:
			height = 0.0
			_shaken = maxf(_shaken, 0.6)
			SkillSounds.play(self, &"splash", log_.global_position, 0.0, 0.9)


func _place(delta: float, at: Vector3) -> void:
	_lean = lerpf(_lean, clampf(side / across, -1.0, 1.0), 1.0 - exp(-7.0 * delta))
	var quick: float = speed / pushed
	var bob: float = (0.05 * sin(_time * 5.0) + 0.02 * sin(_time * 11.0)) * quick
	# It gives way under a landing and comes up again.
	bob -= 0.16 * _shaken * sin(_shaken * PI)
	var nose: float = clampf(_rise * 0.05, -0.16, 0.2) if height > 0.0 else 0.04 * sin(_time * 4.1) * quick
	log_.global_position = Vector3(at.x, at.y + height + bob, at.z)
	log_.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.BACK, -0.18 * _lean + 0.10 * _shaken * sin(_time * 30.0))
	var on_log: Vector3 = log_.global_position + Vector3.UP * log_.top()
	var arc: float = 0.7 * sin(_on * PI)
	player.velocity = heading(yaw) * speed
	player.global_position = _from.lerp(on_log, smoothstep(0.0, 1.0, _on)) + Vector3.UP * arc if _on < 1.0 else on_log
	figure.global_rotation.y = yaw
	_pose(quick)
	lead_camera(delta, yaw, -0.20, 1.3)
	ease_camera(delta, &"extra_distance", 1.0 + 0.8 * quick, 8.0)
	rig.set("rush", 9.0 * smoothstep(0.4, 1.0, quick))
	survival.effort = 0.1
	_until_sound -= delta
	if _until_sound < 0.0 and height <= 0.0:
		_until_sound = lerpf(1.1, 0.45, quick)
		SkillSounds.play(self, &"splash", log_.global_position, -14.0 + 6.0 * quick, 1.5)


## Sideways like on a plank, knees soft, arms out.
func _pose(quick: float) -> void:
	var it: GivenPose = motion.given
	it.plain()
	var deep: float = 0.10 * quick + 0.18 * _shaken + (0.08 if height > 0.0 else 0.0)
	it.hips = Vector3(0.10 * _lean, 0.86 - deep, 0.04)
	it.turn = Quaternion(Vector3.UP, -0.95) * Quaternion(Vector3.BACK, -0.12 * _lean)
	it.curl = 14.0 + 16.0 * quick
	it.head = -8.0
	it.look = 0.75
	it.closed = 0.2
	var wave: float = 0.05 * sin(_time * 3.1)
	it.ankles[0] = Vector3(-0.02, FigureFeet.ANKLE, -0.30)
	it.ankles[1] = Vector3(0.02, FigureFeet.ANKLE, 0.30)
	for i: int in 2:
		var hand: float = -1.0 if i == 0 else 1.0
		it.yaws[i] = -1.1
		it.hands[i] = Vector3(0.14 * hand + 0.25 * _lean, 1.12 + 0.20 * hand * _lean + wave * hand + 0.18 * _shaken, 0.58 * hand)
		it.elbows[i] = Vector3(0.3, -0.7, 0.4 * hand)
