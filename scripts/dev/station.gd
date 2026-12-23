class_name Station
extends Node3D
## A signboard with a title; the interact key starts what is practised here.

signal used

var title: String = ""
var offer: String = ""

var spot := Interactable.new()
## Also works while the player holds a tool.
var always: bool = false


func _init(at: Vector3, turn_deg: float, name_on_board: String, what: String) -> void:
	position = at
	rotation_degrees.y = turn_deg
	title = name_on_board
	offer = what


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(title)
	var sketch := MeshSketch.new()
	for side: float in [-0.62, 0.62]:
		sketch.stick(Vector3(side, -0.4, 0), Vector3(side, 1.95, 0), 0.055, 0.045, 7, BuildingParts.OLD_LOG)
	sketch.box(Vector3(0, 1.62, 0), Vector3(1.42, 0.40, 0.045), BuildingParts.shade(BuildingParts.PLANK, rng))
	BuildingParts.add_mesh(self, sketch)
	for side: int in 2:
		add_child(write(title, Vector3(0, 1.62, 0.028 if side == 0 else -0.028), PI * side, 0.0032))
	if offer == "":
		return
	spot.text = offer
	spot.position.z = 0.6
	spot.used.connect(used.emit)
	add_child(spot)


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	spot.enabled = always or player == null or player.skill == null and player.other_way == null


static func write(text: String, at: Vector3, turn: float, size: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.rotation.y = turn
	label.font_size = 64
	label.pixel_size = size
	label.modulate = Color(0.96, 0.90, 0.74)
	label.outline_modulate = Color(0.08, 0.05, 0.03, 0.9)
	label.outline_size = 10
	label.double_sided = false
	return label
