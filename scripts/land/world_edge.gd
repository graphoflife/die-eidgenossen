class_name WorldEdge
extends Node
## Lets one walk on when a square of the big map ends: near the border, or
## well inside the square of a modelled region, the next one opens around the
## traveller. A short fade hides the building.

@export var border: float = 34.0        ## metres before the end of the square
@export var region_inside: float = 90.0 ## so deep inside a region it takes over
@export var checks_per_second: float = 4.0

## A road may arrive close to the border: whoever begins there has to come
## further in first, or go on to the very end.
@export var very_end: float = 10.0

var _wait: float = 1.0
var _has_been_inside: bool = false


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0 / checks_per_second
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	var shape: TrueShape = TerrainShape.shared() as TrueShape
	if player == null or shape == null:
		return
	var at := Vector2(player.global_position.x, player.global_position.z)
	var here: Vector2 = shape.to_swiss(at.x, at.y)
	var to_end: float = TerrainShape.HALF - maxf(absf(at.x), absf(at.y))
	_has_been_inside = _has_been_inside or to_end > border
	var flies: bool = (player as Player).other_way is Flying
	if flies and to_end < border and Journey.stream.leave():
		return
	if to_end < (border if _has_been_inside else very_end):
		Journey.walk_on(here)
	elif TerrainShape.place == &"open":
		if not Regions.at(here, region_inside).is_empty():
			Journey.walk_on(here)
