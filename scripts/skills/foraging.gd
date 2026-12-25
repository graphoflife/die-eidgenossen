class_name Foraging
extends Skill
## Look, smell, decide. Interact key kneels down at the nearest plant: the
## camera comes close. Left button cuts it, right button leaves it. What is in
## the basket is judged later, by the teacher or by the stomach.

signal gathered(kind: StringName)

const KNEELING: Array = [[&"interact", "smell"], [&"use", "cut"], [&"aim", "leave it"]]

@export var reach: float = 1.7

## Plants that stand in the field: {node, kind}.
var field: Array[Dictionary] = []
var basket: Array[StringName] = []
var looked_at: StringName = &""

var _kneeling: float = 0.0
var _at: Dictionary = {}
var _knife: Node3D
var _cutting: float = 0.0
var _smelt: bool = false


func _begin() -> void:
	_knife = Tools.knife()
	_knife.top_level = true
	add_child(_knife)


func hints() -> Array:
	return [[&"interact", "kneel and look closely"], [&"put_away", "enough gathered"]]


func holds_body() -> bool:
	return not _at.is_empty()


func _work(delta: float) -> void:
	_kneeling = move_toward(_kneeling, 0.0 if _at.is_empty() else 1.0, delta * 2.6)
	rig.set("extra_distance", -1.35 * smoothstep(0.0, 1.0, _kneeling))
	_cutting = maxf(_cutting - delta, 0.0)
	_knife.visible = _kneeling > 0.3
	if _at.is_empty():
		player.rooted = false
		player.facing = NAN
		motion.act = motion.act if _kneeling <= 0.0 else &"kneel"
		_seek()
		_hold_knife()
		return
	var plant: Node3D = _at.node
	var to: Vector3 = plant.global_position - player.global_position
	player.rooted = true
	player.facing = atan2(-to.x, -to.z)
	motion.act = &"kneel"
	motion.act_time = _kneeling
	motion.look_at = Vector2(0.0, -0.75)
	motion.look_weight = 1.0
	var facts: Dictionary = Plants.KINDS[_at.kind]
	Prompt.tell(tr(facts.seen) + ("\n" + tr(facts.smell) if _smelt else ""), 0.2)
	Prompt.hints((KNEELING.slice(1) if _smelt else KNEELING), 0.2)
	if Input.is_action_just_pressed(&"interact"):
		_smelt = true
	elif pressed() and _cutting <= 0.0:
		_cutting = 0.45
		sound(&"lift_tall_grass", plant.global_position, 2.0, 1.3)
		basket.append(_at.kind)
		gathered.emit(_at.kind)
		field.erase(_at)
		var gone: Node3D = plant
		var fade: Tween = create_tween()
		fade.tween_property(gone, "scale", Vector3.ONE * 0.05, 0.35)
		fade.tween_callback(gone.queue_free)
		_at = {}
		Prompt.tell(tr("%d in the basket") % basket.size(), 1.5)
	elif Input.is_action_just_pressed(&"aim"):
		_at = {}
	_hold_knife()


func _seek() -> void:
	var nearest: Dictionary = {}
	var least: float = reach
	for plant: Dictionary in field:
		var far: float = (plant.node as Node3D).global_position.distance_to(player.global_position)
		if far < least:
			least = far
			nearest = plant
	if nearest.is_empty():
		return
	Prompt.offer("Look closely", &"interact", (nearest.node as Node3D).global_position)
	if Input.is_action_just_pressed(&"interact"):
		_at = nearest
		looked_at = nearest.kind
		_smelt = false


func _hold_knife() -> void:
	var share: float = smoothstep(0.0, 1.0, _kneeling)
	var cut: float = sin(_cutting * 28.0) * 0.05 if _cutting > 0.0 else 0.0
	var place: Transform3D = Skill.pointing(Vector3(0.10 + cut, 0.42, -0.52), Vector3(-0.2, -0.75, -0.55), Vector3.FORWARD)
	motion.grips = [Transform3D(Basis.IDENTITY, Vector3(-0.10, 0.40, -0.50)), place]
	motion.grip_weight = Vector2(0.6, 1.0) * share
	_knife.global_transform = out(place)


func _end() -> void:
	rig.set("extra_distance", 0.0)


## What the basket is worth: [right ones, wrong ones].
func judge() -> Vector2i:
	var right: int = 0
	for kind: StringName in basket:
		right += 1 if Plants.KINDS[kind].good else 0
	return Vector2i(right, basket.size() - right)


## The effect of eating what is in the basket.
func eat() -> void:
	for kind: StringName in basket:
		if not Plants.KINDS[kind].good:
			influence.take(Plants.KINDS[kind].effect, 0.55)
	basket.clear()
