class_name Hauling
extends Skill
## A log on a hook. One man cannot carry it, but he can make it slide: it
## follows like a stubborn goat, slowly on the level, too fast downhill. A pull
## with the use key gives it a jerk. The chute does the rest.

signal let_go_of(piece: LogPiece)

@export var level_speed: float = 0.62
@export var jerk_speed: float = 1.5
@export var jerk_seconds: float = 0.55
@export var jerk_effort: float = 0.055
## From this fall on (metres per metre) the log runs by itself.
@export var runs_from: float = 0.36
@export var tether: float = 1.0
@export var hook_reach: float = 1.5

var piece: LogPiece
var stake := Vector3.INF
var hooked: bool = false

var _hook: Node3D
var _survival: Survival
## End of the log in the hook, and the other one.
var _front := Vector3.ZERO
var _rear := Vector3.ZERO
var _butt_first: bool = true
var _jerk: float = 0.0
var _run: float = 0.0
var _scraped: float = 0.0
var _tool := Transform3D.IDENTITY
var _shape: TerrainShape = TerrainShape.shared()


## A free log whose end is close by.
static func log_near(tree: SceneTree, at: Vector3) -> LogPiece:
	for node: Node in tree.get_nodes_in_group(LogPiece.GROUP):
		var one := node as LogPiece
		if not one.moving and not one.has_meta(&"stored") and minf(one.butt().distance_to(at), one.end().distance_to(at)) < 1.7:
			return one
	return null


func hints() -> Array:
	return [[&"move_forward", "pull"], [&"use", "jerk it loose"], [&"put_away", "let go"]]


func sounds() -> Array[StringName]:
	return [&"breath_out", &"step_gravel", &"step_leaves", &"tools/axe_wood", &"tools/log_lands"]


func _begin() -> void:
	_hook = CraftTools.hook()
	close_around(_hook, -0.20, 0.10)
	_hook.top_level = true
	add_child(_hook)
	_survival = player.get_node("Survival")
	_tool = Skill.pointing(Vector3(0.27, 1.0, -0.18), Vector3(0, 1, -0.12), Vector3.FORWARD)
	Lines.say("haul_start", 5.0)
	if piece != null:
		_hook_in()


func _end() -> void:
	_let_go()


func _wait(_delta: float) -> void:
	_let_go()


func _hook_in() -> void:
	var at: Vector3 = player.global_position
	_butt_first = piece.butt().distance_to(at) <= piece.end().distance_to(at)
	_front = piece.butt() if _butt_first else piece.end()
	_rear = piece.end() if _butt_first else piece.butt()
	piece.set_moving(true)
	hooked = true
	_run = 0.0
	sound(&"tools/axe_wood", _front, -5.0, 1.25)


func _let_go() -> void:
	if not hooked:
		return
	hooked = false
	player.speed_limit = INF
	if is_instance_valid(piece):
		piece.set_moving(false)
		let_go_of.emit(piece)


func _work(delta: float) -> void:
	_jerk = maxf(_jerk - delta / jerk_seconds, 0.0)
	if hooked:
		_drag(delta)
	else:
		player.speed_limit = INF
		var near: LogPiece = Hauling.log_near(get_tree(), player.global_position)
		if near != null:
			Prompt.offer("Hook in")
			if Input.is_action_just_pressed(&"interact"):
				piece = near
				_hook_in()
	_pose(delta)


func _drag(delta: float) -> void:
	if pressed() and _jerk <= 0.15:
		_jerk = 1.0
		_survival.spend(jerk_effort)
		sound(&"breath_out", player.global_position + Vector3.UP * 1.5, 0.0, 0.9)
	var fall: float = (_rear.y - _front.y) / piece.length
	var tired: float = smoothstep(0.0, 0.2, _survival.stamina)
	var speed: float = lerpf(level_speed, jerk_speed, smoothstep(0.0, 0.5, _jerk)) * lerpf(0.5, 1.0, tired)
	speed = clampf(speed * (1.0 + 2.6 * fall), 0.16, 1.9)
	var hand: Vector3 = player.global_position
	var away := Vector3(_front.x - hand.x, 0, _front.z - hand.z)
	player.speed_limit = speed if away.length() > tether * 0.97 else 1.4
	var before: Vector3 = _front
	if away.length() > tether:
		var to: Vector3 = hand + away.normalized() * tether
		_front.x = to.x
		_front.z = to.z
	_run_down(delta, fall)
	_follow_ground()
	_scraped += Vector2(_front.x - before.x, _front.z - before.z).length()
	if _scraped > 0.5:
		_scraped = 0.0
		sound(&"step_gravel", _front, 0.0, 0.5)
		sound(&"step_leaves", _rear, -4.0, 0.6)
	_try_chute()


## Steep ground: the log wants to go first, and it is stronger.
func _run_down(delta: float, fall: float) -> void:
	if fall < runs_from:
		_run = maxf(_run - delta * 3.0, 0.0)
		return
	_run += delta * 4.0 * (fall - runs_from + 0.05)
	var down: Vector3 = _shape.normal_at(_front.x, _front.z)
	var way := Vector3(down.x, 0, down.z).normalized()
	_front += way * _run * delta
	var to_player: Vector3 = player.global_position - _front
	to_player.y = 0.0
	if to_player.length() < 0.55 and _run > 0.35:
		var side: Vector3 = way.cross(Vector3.UP)
		side *= 1.0 if to_player.dot(side) >= 0.0 else -1.0
		player.stagger(0.55, side * 3.5)
		_survival.spend(0.25)
		Lines.say("haul_runs", 4.0)
		_let_go()


## The rear end is drawn behind; both ends lie on the ground.
func _follow_ground() -> void:
	var back := Vector3(_rear.x - _front.x, 0, _rear.z - _front.z).normalized()
	_rear = _front + back * piece.length
	_front.y = _shape.height_at(_front.x, _front.z) + (piece.thick if _butt_first else piece.thin)
	_rear.y = _shape.height_at(_rear.x, _rear.z) + (piece.thin if _butt_first else piece.thick)
	# A lifted head slides better.
	_front.y += 0.16
	_rear = _front + (_rear - _front).normalized() * piece.length
	if _butt_first:
		piece.lay(_front, _rear)
	else:
		piece.lay(_rear, _front)


func _try_chute() -> void:
	for node: Node in get_tree().get_nodes_in_group(LogChute.GROUP):
		var chute := node as LogChute
		if chute.mouth().distance_to(_front) > 2.4 and chute.mouth().distance_to(player.global_position) > 1.8:
			continue
		if not chute.is_free():
			continue
		Prompt.offer("Into the chute")
		if Input.is_action_just_pressed(&"interact"):
			hooked = false
			piece.set_meta(&"stored", true)
			chute.launch(piece)
			let_go_of.emit(piece)
			Lines.say("haul_shout", 2.6)
			sound(&"tools/log_lands", _front, 5.0, 0.95)
			# Back to the axe.
			var axe := Felling.new()
			axe.stake = stake
			player.take_up.call_deferred(axe)
		return


func _pose(delta: float) -> void:
	var goal: Transform3D = Skill.pointing(Vector3(0.27, 1.0, -0.18), Vector3(0, 1, -0.12), Vector3.FORWARD)
	if hooked:
		var beak: Vector3 = Smooth.seen(figure).affine_inverse() * (_front + Vector3.UP * 0.12)
		var flat := Vector3(beak.x, 0, beak.z).normalized()
		var hand: Vector3 = Vector3(0.10, 0.92 + 0.06 * _jerk, 0.0) + flat * (0.26 - 0.10 * _jerk) + Vector3(0.12, 0, 0) * absf(flat.z)
		var handle: Vector3 = (beak - hand).normalized()
		goal = Skill.pointing(beak - handle * minf(0.88, beak.distance_to(hand) + 0.05), handle, Vector3.DOWN)
	_tool = _tool.interpolate_with(goal, 1.0 - exp(-14.0 * delta))
	_hook.global_transform = out(_tool)
	hold(_tool, -0.20, 0.10)
	if not hooked:
		motion.grip_weight.x = 0.0


## Dragged on into the next place, see ComesAlong.
func land_changed(by: Vector3) -> void:
	_shape = Journey.stream.land_now()
	_front += by
	_rear += by
