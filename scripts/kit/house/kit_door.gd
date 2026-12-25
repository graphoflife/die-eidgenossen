class_name KitDoor
extends SwingDoor
## The door of a house without a room: people of the town go in and out, for the player
## it stays shut. Behind it lies only a dark hall.

const HALL_DEEP: float = 1.75
const HALL_SPARE: float = 0.28
## Boards, alpha 0 = wood.
const DUSK := Color(0.060, 0.047, 0.036, 0.0)

## The leaf in the coordinates of the house.
var leaf: MeshSketch

var _hinge: Vector3


## Hinged at the left edge of its hole, swings into the house.
static func make(of_leaf: MeshSketch, hole: WallHole, deep: float) -> KitDoor:
	var it := KitDoor.new()
	it.leaf = of_leaf
	it.for_player = false
	it.width = hole.w
	it.height = hole.h
	it.name = "Leaf"
	it.position = Vector3(hole.left(), 0, deep)
	it._hinge = it.position
	return it


func build_ahead() -> void:
	var look: MeshInstance3D = BuildingParts.add_mesh(self, leaf)
	look.position = -_hinge
	look.visibility_range_end = KitHouse.PLAIN_FROM
	_creak = Sounds.player_3d(self, &"door_open_1", -5.0, 3.0)


## Floor, ceiling and three walls that no light reaches.
static func hall(brush: HouseBrush, hole: WallHole, z: float) -> void:
	var left: float = hole.left() - HALL_SPARE
	var right: float = hole.right() + HALL_SPARE
	var front: float = z - 0.30
	var back: float = front - HALL_DEEP
	var low: float = hole.y - 0.02
	var high: float = hole.top() + 0.06
	brush.face(brush.base, Vector3(left, low, back), Vector3(right, low, back), Vector3(right, low, z), Vector3(left, low, z), Vector3.UP, DUSK * Color(1.7, 1.6, 1.5, 0.0))
	brush.face(brush.base, Vector3(left, high, back), Vector3(right, high, back), Vector3(right, high, front), Vector3(left, high, front), Vector3.DOWN, DUSK)
	brush.face(brush.base, Vector3(left, low, back), Vector3(right, low, back), Vector3(right, high, back), Vector3(left, high, back), Vector3.BACK, DUSK)
	brush.face(brush.base, Vector3(left, low, back), Vector3(left, low, front), Vector3(left, high, front), Vector3(left, high, back), Vector3.RIGHT, DUSK)
	brush.face(brush.base, Vector3(right, low, back), Vector3(right, low, front), Vector3(right, high, front), Vector3(right, high, back), Vector3.LEFT, DUSK)
