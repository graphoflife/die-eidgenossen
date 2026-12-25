extends LabLane
## Felling: a thin, a middle and a thick tree, and behind them a gap of 9 m
## between two blocks with a spruce beside it. Whoever strikes it from behind
## has a bridge.

## Kind, place in the lane, height in metres.
const TREES: Array[Array] = [
	["birch", Vector2(-6.0, -7.5), 9.5],
	["beech", Vector2(0.0, -10.0), 12.0],
	["oak", Vector2(7.0, -11.5), 13.0],
]
const SPRUCE := Vector2(0.0, -31.2)
const SPRUCE_HIGH: float = 18.0
## The blocks: half their width, height, and z of the way up, the edges and the way down.
const HALF: float = 4.0
const HIGH: float = 2.4
const UP: float = -22.0
const TOP: float = -29.0
const EDGE: float = -34.0
const OTHER_EDGE: float = -43.0
const OTHER_TOP: float = -51.0
const DOWN: float = -58.0

var _felled: int = 0


func _init() -> void:
	id = &"felling"
	title = "Felling"
	title_de = "Fällen"
	card = &"felling"
	long = 64.0
	wide = 24.0


func land() -> LabGround:
	var ground := LabGround.new()
	ground.area = Rect2(-HALF, DOWN, HALF * 2.0, UP - DOWN)
	ground.height = _height
	return ground


static func _height(_x: float, z: float) -> float:
	if z < EDGE and z > OTHER_EDGE:
		return 0.0
	return HIGH * minf(clampf(inverse_lerp(UP, TOP, z), 0.0, 1.0), clampf(inverse_lerp(DOWN, OTHER_TOP, z), 0.0, 1.0))


func furnish() -> void:
	LabParts.wedge(self, -HALF, HALF, UP, 0.0, TOP, HIGH)
	LabParts.wedge(self, -HALF, HALF, TOP, HIGH, EDGE, HIGH)
	LabParts.wedge(self, -HALF, HALF, OTHER_EDGE, HIGH, OTHER_TOP, HIGH)
	LabParts.wedge(self, -HALF, HALF, OTHER_TOP, HIGH, DOWN, 0.0)
	for z: float in [EDGE + 0.12, OTHER_EDGE - 0.12]:
		add_child(LabParts.slab(Vector3(0, HIGH + 0.01, z), Vector3(HALF * 2.0, 0.03, 0.22), LabParts.ACCENT))
	LabParts.floor_words(self, "9 m", Vector3(0, 0.02, (EDGE + OTHER_EDGE) * 0.5), 1.1)


func put_up_loose(to: Node3D) -> void:
	_felled = 0
	for one: Array in TREES:
		_plant(to, one[0], one[1], 0.0, one[2])
	_plant(to, "forest_spruce", SPRUCE, HIGH, SPRUCE_HIGH)


func _plant(to: Node3D, kind: String, at: Vector2, y: float, high: float) -> void:
	var tree := StruckTree.new(StandingTrees.single(kind, Vector3(position.x + at.x, y, at.y), high))
	tree.began_to_fall.connect(func(_way: Vector3) -> void: _felled += 1)
	to.add_child(tree)


func arrive(who: Player) -> void:
	who.gear.choose(&"axe")
	if not who.gear.drawn:
		who.gear.draw()


func leave(who: Player) -> void:
	who.gear.sheathe()
	put_back()


func numbers() -> Array:
	return [["felled", str(_felled)]]
