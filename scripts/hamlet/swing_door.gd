class_name SwingDoor
extends Node3D
## Board door that swings inwards when the player comes near. The hinge is at
## the origin and the closed leaf points along local -x.

const OPEN_DISTANCE: float = 1.9
const OPEN_ANGLE: float = 105.0
const SPEED: float = 2.6

var width: float = 1.1
var height: float = 1.95
## Stays closed whoever comes.
var shut: bool = false
## Of thick dark planks with iron bands.
var strong: bool = false

## Opens for the player; people of a town hold it open themselves.
var for_player: bool = true

var _held: float = 0.0
var _angle: float = 0.0
var _creak: AudioStreamPlayer3D
var _was_near: bool = false


## Somebody goes through: open for so many seconds more.
func hold_open(seconds: float = 0.7) -> void:
	_held = seconds


func is_closed() -> bool:
	return absf(_angle) < 0.12


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sketch := MeshSketch.new()
	for i: int in 5:
		sketch.box(Vector3(-(i + 0.5) * width / 5.0, height * 0.5, 0), Vector3(width / 5.0 - 0.012, height, 0.06), BuildingParts.shade(BuildingParts.PLANK, rng, 0.3))
	for y: float in [0.35, 1.55]:
		sketch.box(Vector3(-width * 0.5, y, -0.05), Vector3(width * 0.9, 0.14, 0.05), BuildingParts.shade(BuildingParts.PLANK, rng))
	if strong:
		for y: float in [0.30, height * 0.5, height - 0.30]:
			for face: float in [-0.045, 0.045]:
				sketch.box(Vector3(-width * 0.5, y, face), Vector3(width * 0.94, 0.09, 0.02), BuildingParts.DARK * 1.3)
		sketch.box(Vector3(-width * 0.86, height * 0.47, 0.06), Vector3(0.14, 0.20, 0.03), BuildingParts.DARK * 1.3)
	BuildingParts.add_mesh(self, sketch)
	_creak = Sounds.player_3d(self, &"door_open_1", -5.0, 3.0)


func _process(delta: float) -> void:
	_held = maxf(_held - delta, 0.0)
	if not for_player and _held <= 0.0 and not _was_near and _angle < 0.001:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var middle: Vector3 = get_parent_node_3d().to_global(position + Vector3(-width * 0.5, 0, 0))
	var near: bool = not shut and (_held > 0.0 or for_player and middle.distance_to(player.global_position) < OPEN_DISTANCE)
	if near != _was_near:
		_was_near = near
		_creak.stream = Sounds.pick(&"door_open" if near else &"door_close")
		_creak.play()
	_angle = lerpf(_angle, deg_to_rad(OPEN_ANGLE) if near else 0.0, 1.0 - exp(-SPEED * delta))
	rotation.y = _angle
