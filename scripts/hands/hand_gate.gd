class_name HandGate
extends Node3D
## A board gate that falls shut by itself. It takes one free hand to open it.
## The hinge is at the origin, the closed leaf points along +x.

@export var wide: float = 1.3
@export var high: float = 1.9
@export var open_deg: float = 100.0
@export var stays_open: float = 3.2

## Somebody has propped it open.
var propped: bool = false

var _leaf := AnimatableBody3D.new()
var _spot := Interactable.new()
var _angle: float = 0.0
var _open_for: float = -1.0
var _rattle: float = 0.0
var _way: float = 1.0


func _ready() -> void:
	_leaf.sync_to_physics = false
	add_child(_leaf)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var wood := MeshSketch.new()
	for i: int in 6:
		wood.box(Vector3((i + 0.5) * wide / 6.0, high * 0.5 + 0.06, 0), Vector3(wide / 6.0 - 0.014, high, 0.045), BuildingParts.shade(BuildingParts.PLANK, rng, 0.3))
	for y: float in [0.45, 1.5]:
		wood.box(Vector3(wide * 0.5, y, 0.045), Vector3(wide * 0.94, 0.13, 0.045), BuildingParts.shade(BuildingParts.OLD_LOG, rng))
	BuildingParts.add_mesh(_leaf, wood)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, 0.10)
	shape.shape = box
	shape.position = Vector3(wide * 0.5, high * 0.5, 0)
	_leaf.add_child(shape)
	_spot.text = "Open the gate"
	_spot.radius = 1.35
	_spot.position = Vector3(wide * 0.5, 0, 0)
	_spot.used.connect(_pull)
	add_child(_spot)


func is_open() -> bool:
	return absf(_angle) > 0.9


func shut() -> void:
	propped = false
	_open_for = -1.0


func _pull() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player.hands.free_hands() == 0:
		player.hands.refuse()
		_rattle = 1.0
		SkillSounds.play(self, &"door_close", _spot.global_position, -12.0, 1.4)
		return
	# Away from whoever opens it.
	_way = 1.0 if to_local(player.global_position).z > 0.0 else -1.0
	_open_for = 0.0
	SkillSounds.play(self, &"door_open", _spot.global_position, -4.0)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	_spot.enabled = _open_for < 0.0 and not propped and absf(_angle) < 0.2 and player != null and player.skill == null and player.other_way == null
	if _open_for >= 0.0 and not propped:
		_open_for += delta
		var in_the_way: bool = player != null and player.global_position.distance_to(_spot.global_position) < 1.0
		if _open_for > stays_open and not in_the_way:
			_open_for = -1.0
			SkillSounds.play(self, &"door_close", _spot.global_position, -4.0)
	var goal: float = deg_to_rad(open_deg) * _way if _open_for >= 0.0 or propped else 0.0
	_angle = lerpf(_angle, goal, 1.0 - exp(-(5.0 if goal != 0.0 else 3.0) * delta))
	_rattle = maxf(_rattle - delta * 2.5, 0.0)
	_leaf.rotation.y = _angle + 0.03 * _rattle * sin(_rattle * 40.0)
