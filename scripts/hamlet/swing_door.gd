class_name SwingDoor
extends Node3D
## Board door that swings inwards when the player comes near. The hinge is at
## the origin and the closed leaf points along local -x.

const OPEN_DISTANCE: float = 1.9
const OPEN_ANGLE: float = 105.0
const SPEED: float = 2.6

var width: float = 1.1
var height: float = 1.95

var _angle: float = 0.0
var _creak: AudioStreamPlayer3D
var _was_near: bool = false


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sketch := MeshSketch.new()
	for i: int in 5:
		sketch.box(Vector3(-(i + 0.5) * width / 5.0, height * 0.5, 0), Vector3(width / 5.0 - 0.012, height, 0.06), BuildingParts.shade(BuildingParts.PLANK, rng, 0.3))
	for y: float in [0.35, 1.55]:
		sketch.box(Vector3(-width * 0.5, y, -0.05), Vector3(width * 0.9, 0.14, 0.05), BuildingParts.shade(BuildingParts.PLANK, rng))
	BuildingParts.add_mesh(self, sketch)
	_creak = Sounds.player_3d(self, &"door_open_1", -5.0, 3.0)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var middle: Vector3 = get_parent_node_3d().to_global(position + Vector3(-width * 0.5, 0, 0))
	var near: bool = middle.distance_to(player.global_position) < OPEN_DISTANCE
	if near != _was_near:
		_was_near = near
		_creak.stream = Sounds.pick(&"door_open" if near else &"door_close")
		_creak.play()
	_angle = lerpf(_angle, deg_to_rad(OPEN_ANGLE) if near else 0.0, 1.0 - exp(-SPEED * delta))
	rotation.y = _angle
