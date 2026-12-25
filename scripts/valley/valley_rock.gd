class_name ValleyRock
extends Node3D
## The blocks in the passage through the rockfall. They stand there in every visit to
## the valley, with a quest or without, and nobody can break them until a story allows
## it. This node knows no story: put_up() says how far it is, allow() lets one strike.

const GROUP: StringName = &"valley_rock"

## Larger than the passage, so that its ring of broken blocks is hidden too, metres.
@export var wide: float = 5.0
@export var high: float = 5.0
@export var deep: float = 6.0
## The first layer stands so far before the face, towards the valley.
@export var before: float = 1.4
## Usual blows with the pickaxe for each of the three layers.
@export var blows: float = 4.0

var wall: RockWall


static func here(tree: SceneTree) -> ValleyRock:
	return tree.get_first_node_in_group(GROUP)


func _ready() -> void:
	add_to_group(GROUP)
	put_up()


## layers_down: 0 = closed, 3 = open. Whoever puts it up anew allows blows anew.
func put_up(layers_down: int = 0) -> RockWall:
	if wall != null:
		wall.queue_free()
	var face: Vector2 = ValleyPlan.point("rock_face")
	var inwards: Vector2 = face.direction_to(ValleyPlan.point("rock_through"))
	var foot: Vector3 = TerrainShape.shared().on_ground(face - inwards * before)
	wall = RockWall.make(foot, Vector3(inwards.x, 0, inwards.y), wide, high, deep, blows, layers_down)
	wall.locked = true
	wall.fallen = true
	add_child(wall)
	return wall


func allow(may_be_broken: bool) -> void:
	wall.locked = not may_be_broken
