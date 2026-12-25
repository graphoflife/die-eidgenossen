class_name Ladder
extends Node3D
## A ladder against a wall. Its origin is the foot; one climbs on its +z side.
## One free hand is enough, two are quicker; with none he stays below.

@export var high: float = 2.2
## Where one stands at the top, seen from the upper end.
@export var step_off := Vector3(0, 0.05, -0.75)

const RUNG: float = 0.32

var _foot := Interactable.new()
var _top := Interactable.new()


func _init(height: float = 2.2) -> void:
	high = height


func _ready() -> void:
	var wood := MeshSketch.new()
	StreetProps.ladder(wood, Vector3(0, -0.1, 0), Vector3(0, high + 0.75, 0), Vector3.RIGHT)
	BuildingParts.add_mesh(self, wood)
	_offer(_foot, Vector3(0, 0, 0.5), "Climb the ladder", 0.0)
	_offer(_top, Vector3(0, high, 0) + step_off, "Climb down", high - 0.5)


func _offer(spot: Interactable, at: Vector3, text: String, from: float) -> void:
	spot.text = text
	spot.radius = 0.95
	spot.position = at
	spot.used.connect(func() -> void:
		var player := get_tree().get_first_node_in_group(&"player") as Player
		if player.hands.free_hands() == 0:
			player.hands.refuse()
			return
		player.go_by(OnLadder.new(self, from)))
	add_child(spot)


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var on_foot: bool = player != null and player.other_way == null and player.skill == null
	for spot: Interactable in [_foot, _top]:
		if on_foot and not spot.enabled:
			spot.start_cooling()
		spot.enabled = on_foot
