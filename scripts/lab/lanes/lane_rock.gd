extends LabLane
## Breaking rock: four rocks from small to large, one with a crystal, and
## behind them a wall three layers deep with a way through it.

## Place in the lane, half width, number of the shape, luck (see StruckRock.has_crystal).
const ROCKS: Array[Array] = [
	[Vector2(-4.8, -6.5), 0.50, 0, 0.30],
	[Vector2(-1.8, -8.0), 0.80, 1, 0.080],
	[Vector2(1.8, -8.0), 1.10, 2, 0.60],
	[Vector2(5.4, -9.0), 1.50, 1, 0.25],
]
const WALL_AT: float = -18.0
const WAY_WIDE: float = 3.0
const HIGH: float = 3.0
const DEEP: float = 6.0
const SIDE: float = 5.4

var _wall: RockWall


func _init() -> void:
	id = &"rock"
	title = "Breaking rock"
	title_de = "Felsen zerschlagen"
	card = &"rock"
	long = 34.0


func furnish() -> void:
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, Vector3(side * (WAY_WIDE + SIDE) * 0.5, 0, WALL_AT - DEEP * 0.5), Vector3(SIDE, HIGH, DEEP))
	add_child(LabParts.slab(Vector3(0, 0.02, WALL_AT - DEEP - 1.5), Vector3(WAY_WIDE, 0.04, 0.3), LabParts.ACCENT))


func put_up_loose(to: Node3D) -> void:
	for row: Array in ROCKS:
		var foot: Vector2 = row[0]
		var radius: float = row[1]
		var middle := Vector3(position.x + foot.x, RockShapes.half_height(RockShapes.Kind.BLOCK) * radius * 0.8, foot.y)
		to.add_child(StruckRock.new(LyingRocks.single(middle, radius, row[2], row[3], foot.x)))
	_wall = RockWall.make(Vector3(0, 0, WALL_AT), Vector3.FORWARD, WAY_WIDE, HIGH, DEEP)
	to.add_child(_wall)


func arrive(who: Player) -> void:
	who.gear.choose(&"pickaxe")
	if not who.gear.drawn:
		who.gear.draw()


func leave(who: Player) -> void:
	who.gear.sheathe()
	put_back()


func numbers() -> Array:
	return [["wall", "%.0f %%" % (_wall.share() * 100.0)], ["layers", "%d / %d" % [_wall.stages_done, _wall.stages]]]
