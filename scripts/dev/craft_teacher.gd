class_name CraftTeacher
extends Node3D
## Someone who knows a craft: stands by, turns to whoever comes, and says what
## matters; every line waits until the player goes on. The words are in data/craft_lines.json.

@export var look: FigureLook
@export var notice: float = 14.0
@export var line_seconds: float = 5.2

var figure := Figure.new()
var _lesson: Array[String] = []
var _left: float = 0.0
## The lines wait to be read, see Reading.
var _told: bool = false
var _home: float = 0.0


func _ready() -> void:
	figure.look = look
	figure.motion_seed = hash(name) % 1000
	add_child(figure)
	figure.motion.has_sword = look.armed
	figure.motion.feet.ground = func(p: Vector3) -> float: return TerrainShape.shared().height_at(p.x, p.z)
	_home = rotation.y


## Says all lines of a group in their order. called_out: the player has no hand
## free for reading, the lines go on by themselves.
func teach(group: String, called_out: bool = false) -> void:
	Prompt.reading.forget()
	_told = not called_out
	_lesson.clear()
	if _told:
		Lines.tell_all(group)
	else:
		_lesson = Lines.ids(group)
		_left = 0.0


func stop() -> void:
	_lesson.clear()
	if _told:
		Prompt.reading.forget()
	_told = false


func _process(delta: float) -> void:
	_teach(delta)
	_turn_to_player(delta)


func _teach(delta: float) -> void:
	_left -= delta
	if not _lesson.is_empty() and _left <= 0.0:
		_left = line_seconds
		Lines.say_id(_lesson.pop_front(), line_seconds)
	_told = _told and not Prompt.reading.is_empty()
	var speaks: bool = _told and Prompt.reading.is_writing() or _left > 0.8
	figure.motion.talking = move_toward(figure.motion.talking, 1.0 if speaks else 0.0, delta * 2.0)


func _turn_to_player(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var to: Vector3 = player.global_position - global_position
	var goal: float = _home
	if to.length() < notice:
		goal = atan2(-to.x, -to.z)
		var aside: float = wrapf(goal - rotation.y, -PI, PI)
		figure.motion.look_at = Vector2(aside, 0.0)
		figure.motion.warmth = 1.0
		figure.motion.look_weight = smoothstep(1.4, 0.8, absf(aside))
		if absf(aside) < 0.35:
			goal = rotation.y
	else:
		figure.motion.warmth = 0.0
		figure.motion.look_weight = 0.0
	var turn: float = clampf(wrapf(goal - rotation.y, -PI, PI) * 2.0, -1.4, 1.4)
	rotation.y += turn * delta
	figure.motion.turning = turn
	figure.set_near(to.length() < 12.0)
	figure.visible = to.length() < 140.0
