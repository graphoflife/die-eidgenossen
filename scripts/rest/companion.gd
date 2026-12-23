class_name Companion
extends Node3D
## Somebody who already sits at the fire. Lets a newcomer settle down first,
## then tells a line or two, never the same one again, and listens.

@export var first_wait: float = 7.0
@export var wait_least: float = 22.0
@export var wait_most: float = 48.0

## Group of lines in data/rest_lines.json.
var lines: String = "fire_tale"
var look: FigureLook
var seat_height: float = 0.40
var fire: Node3D
var said: Array[String] = []

var _figure: Figure
var _pose := RestPose.new()
var _wait: float = 0.0
var _speaks: float = 0.0
var _change: float = 9.0
var _guest: bool = false


func _ready() -> void:
	_figure = Figure.new()
	if look == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		look = TownPeople.dress(TownPeople.Kind.CARRIER, rng)
		look.carries = FigureLook.Carries.NOTHING
	_figure.look = look
	_figure.motion_seed = 23
	add_child(_figure)
	_pose.seat = seat_height / _figure.look.height
	_pose.down = 1.0
	_figure.motion.seated = _pose
	_figure.motion.act = &"rest"
	_figure.motion.act_time = 1.0
	_pose.change(&"elbows")


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	if fire != null:
		var to: Vector3 = to_local(fire.global_position) - Vector3(0, 0, _pose.back)
		_pose.toward_fire = clampf(atan2(-to.x, -to.z), -1.0, 1.0)
	var there: Vector3 = to_local(player.global_position)
	var near: bool = there.length() < 5.0
	var guest: bool = near and player.skill is Resting and (player.skill as Resting).phase == Resting.Phase.SIT
	if guest != _guest:
		_guest = guest
		_wait = first_wait
	_speaks = maxf(_speaks - delta, 0.0)
	var motion: FigureMotion = _figure.motion
	motion.talking = move_toward(motion.talking, 1.0 if _speaks > 0.6 else 0.0, delta * 4.0)
	var toward := Vector2(clampf(atan2(-there.x, -there.z), -1.2, 1.2), 0.0)
	motion.look_at = toward if _speaks > 0.0 or near and fmod(motion.time, 17.0) < 4.0 else Vector2(_pose.toward_fire + 0.15 * sin(motion.time * 0.2), -0.35)
	motion.look_weight = 1.0
	motion.warmth = 0.8 if near else 0.0
	if _guest:
		_wait -= delta
		if _wait < 0.0:
			_speak()
	_change -= delta
	if _change < 0.0 and _speaks <= 0.0:
		_change = randf_range(12.0, 25.0)
		_pose.change(([&"elbows", &"warm", &"calm", &"rub"] as Array[StringName]).pick_random())


func _speak() -> void:
	_wait = randf_range(wait_least, wait_most)
	var id: String = Lines.say_new(lines, said, 5.2)
	if id == "":
		return
	_speaks = 4.6
	_pose.change(&"tell")
	_change = 5.0
