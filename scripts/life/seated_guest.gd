class_name SeatedGuest
extends Node3D
## Somebody on a bench at a table who drinks, wants more, and now and then leans
## back into the way of others. The shoulders say so first. Whoever comes fast
## and sure is let through; whoever hesitates gets the elbow. The feet are at
## the origin, the figure looks along -z. Knows no inn by name.

signal bumped(who: Player)
signal emptied(jug: WineJug)

enum Lean {NONE, TELLS, BACK, RETURNS}

## Hips behind the feet, metres.
const HIPS_BACK: float = 0.47
const HIDDEN_FROM: float = 60.0

@export var look: FigureLook
@export var seat_height: float = 0.44
## Never drinks, only holds on to the jug.
@export var abstains: bool = false
@export_group("Leaning back")
@export var every := Vector2(6.0, 14.0)
@export var tells: float = 0.55
@export var stays := Vector2(0.8, 1.7)
@export var leans: float = 0.60
## Whoever comes nearer than this and faster than that is let through.
@export var notices: float = 2.1
@export var sure_speed: float = 1.9
@export var elbow_reach: float = 0.50
@export_group("Drinking")
@export var sip_every := Vector2(5.0, 9.0)
@export var sips: int = 4
@export var content_for := Vector2(3.0, 9.0)

var jug: WineJug
var wants_jug: bool = false
var state: Lean = Lean.NONE
var figure := Figure.new()

var _talker: Talker
var _seat := RestPose.new()
var _time: float = 0.0
var _next_lean: float = 5.0
var _back: float = 0.0
var _next_sip: float = 4.0
var _thirst: float = 0.0
var _sip: float = -1.0
var _jug_home := Transform3D.IDENTITY
var _wave: float = 0.0
var _touched: bool = false
var _stay: float = 1.0
var _hunched: float = 0.0
var _look_left: float = 0.0
var _look_to := Vector3.ZERO


func _ready() -> void:
	figure.look = look
	figure.animate_itself = false
	figure.motion_seed = 5 + absi(hash(position)) % 900
	add_child(figure)
	_talker = Talker.give(figure, &"guest")
	var motion: FigureMotion = figure.motion
	motion.gestures = false
	motion.has_sword = false
	_seat.seat = seat_height / look.height
	_seat.down = 1.0
	motion.seated = _seat
	motion.act = &"rest"
	motion.act_time = 1.0
	motion.grips = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	_next_lean = randf_range(1.0, every.y)
	_thirst = randf_range(0.0, 5.0)


## Where the back is now, in the world, on the floor.
func back_place() -> Vector3:
	return to_global(Vector3(0, 0, HIPS_BACK + 0.14 + 0.42 * _back))


func is_leaning() -> bool:
	return _back > 0.02


func receive(what: WineJug) -> void:
	jug = what
	jug.in_use = true
	wants_jug = false
	_jug_home = what.global_transform
	_next_sip = randf_range(1.2, 3.0)
	glance(what.global_position + Vector3.UP * 0.8, 1.2)


## Looks at something that has just happened.
func glance(at: Vector3, seconds: float) -> void:
	_look_to = at
	_look_left = maxf(_look_left, seconds)


func lean_back() -> void:
	if state == Lean.NONE and _sip < 0.0:
		_go(Lean.TELLS)
		SkillSounds.play(self, &"creak", global_position, -14.0, 1.7, 0.5)


func start_again() -> void:
	jug = null
	wants_jug = false
	_sip = -1.0
	_thirst = randf_range(0.0, 5.0)
	_go(Lean.NONE)


func _go(to: Lean) -> void:
	state = to
	_time = 0.0
	if to == Lean.TELLS:
		_touched = false


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var camera: Camera3D = get_viewport().get_camera_3d()
	if player == null or camera == null:
		return
	visible = camera.global_position.distance_to(global_position) < HIDDEN_FROM
	if not visible:
		return
	_time += delta
	_lean(delta, player)
	_drink(delta)
	_look(delta, player)
	_talker.pose(delta)
	figure.set_near(camera.global_position.distance_to(global_position) < 9.0)
	figure.animate(delta)


func _lean(delta: float, player: Player) -> void:
	var to: Vector3 = player.global_position - back_place()
	var far: float = Vector2(to.x, to.z).length()
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	match state:
		Lean.NONE:
			_next_lean -= delta
			if _next_lean <= 0.0:
				_next_lean = randf_range(every.x, every.y)
				lean_back()
		Lean.TELLS:
			if _time > tells:
				if far < notices and speed > sure_speed:
					# He heard the steps: first the one in a hurry, then his back.
					glance(player.global_position + Vector3.UP * 1.4, 0.9)
					_next_lean = 1.6
					_go(Lean.NONE)
				else:
					_go(Lean.BACK)
					_stay = randf_range(stays.x, stays.y)
		Lean.BACK:
			if _time > _stay:
				_go(Lean.RETURNS)
		Lean.RETURNS:
			if _time > 0.5:
				_go(Lean.NONE)
	var goal: float = 1.0 if state == Lean.BACK else 0.0
	_back = lerpf(_back, goal, 1.0 - exp(-(8.0 if goal > _back else 4.5) * delta))
	var hunch: float = smoothstep(0.0, 0.18, _time) if state == Lean.TELLS else 0.0
	_hunched = lerpf(_hunched, hunch, 1.0 - exp(-14.0 * delta))
	_seat.extra_lean = 0.24 * _hunched - leans * _back
	_seat.extra_curl = 0.20 * _hunched - 0.10 * _back
	if state != Lean.BACK or _touched or _back < 0.35 or far > elbow_reach or absf(to.y) > 1.0:
		return
	_touched = true
	if player.moves.kind == Moves.Kind.SPIN:
		return
	bumped.emit(player)
	_go(Lean.RETURNS)
	glance(player.global_position + Vector3.UP * 1.4, 1.6)


func _drink(delta: float) -> void:
	var motion: FigureMotion = figure.motion
	if jug != null and (not is_instance_valid(jug) or jug.state != Carried.State.STANDS):
		jug = null
		_sip = -1.0
	if jug == null:
		motion.grip_weight[1] = 0.0
		_thirst -= delta
		wants_jug = wants_jug or _thirst <= 0.0
		# The arm goes up now and then, not all the time.
		_wave = move_toward(_wave, 1.0 if wants_jug and fposmod(_thirst, 7.0) > 4.2 else 0.0, delta * 3.0)
		if _wave > 0.0:
			var wag: float = 0.05 * sin(_thirst * 7.0) * _wave
			motion.grips[1] = Transform3D(Basis.IDENTITY, Vector3(0.24 + wag, lerpf(0.95, 1.52, _wave), HIPS_BACK - 0.22) / look.height)
			motion.grip_weight[1] = _wave
		return
	_wave = 0.0
	var share: float = 0.0
	if _sip >= 0.0:
		_sip += delta / 1.9
		share = smoothstep(0.0, 0.30, _sip) * smoothstep(1.0, 0.72, _sip)
		if _sip >= 1.0:
			_sip = -1.0
			_next_sip = randf_range(sip_every.x, sip_every.y)
			jug.full -= 1.0 / sips
			if jug.full <= 0.05:
				_finish()
				return
	elif state == Lean.NONE:
		_next_sip -= delta
		if _next_sip <= 0.0 and not abstains:
			_sip = 0.0
	if share <= 0.0 and jug.global_position.distance_to(_jug_home.origin) > 0.25:
		_jug_home = jug.global_transform
	var mouth: Vector3 = figure.motion.chest * Vector3(0.0, 0.235, -0.20) * look.height
	var tip := Basis(Vector3.RIGHT, 0.75 * smoothstep(0.7, 1.0, share))
	var at_mouth := Transform3D(tip, mouth - tip * Vector3(0, 0.17, -0.03))
	var place: Transform3D = _jug_home.interpolate_with(global_transform * at_mouth, share)
	# Facing the drinker, the handle is on his side.
	if share > 0.0:
		jug.global_transform = place.orthonormalized()
	# He who does not drink holds on to it all the same.
	var holds: float = 1.0 if share > 0.0 or abstains and state == Lean.NONE and _hunched < 0.1 else 0.0
	motion.grips[1] = Transform3D(Basis.IDENTITY, to_local(jug.to_global(jug.grip().origin)) / look.height)
	motion.grip_weight[1] = holds


func _finish() -> void:
	var done: WineJug = jug
	jug = null
	done.full = 0.0
	done.in_use = false
	done.global_transform = _jug_home
	SkillSounds.play(self, &"clay_clink", _jug_home.origin, -10.0, 0.8)
	figure.motion.grip_weight[1] = 0.0
	_thirst = randf_range(content_for.x, content_for.y)
	emptied.emit(done)


func _look(delta: float, player: Player) -> void:
	_look_left -= delta
	var motion: FigureMotion = figure.motion
	var goal: Vector3 = _look_to
	var near: float = player.global_position.distance_to(global_position)
	if _look_left <= 0.0:
		goal = player.global_position + Vector3.UP * 1.45 if near < 2.4 and wants_jug else to_global(Vector3(0.35 * sin(motion.time * 0.31), 1.1, -1.2))
	var there: Vector3 = to_local(goal) - Vector3(0, 1.15, HIPS_BACK)
	motion.look_at = Vector2(clampf(atan2(-there.x, -there.z), -1.15, 1.15), clampf(atan2(there.y, Vector2(there.x, there.z).length()), -0.5, 0.4))
	motion.look_weight = 1.0
	motion.warmth = 1.0 if _look_left > 0.0 or wants_jug and near < 2.4 else 0.2
