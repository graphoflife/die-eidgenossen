class_name TownOccluders
extends OccluderInstance3D
## Tells the engine what stands behind the houses, so that it does not draw it:
## a plain block with a roof in every house, a little smaller than the house.
## Needs the houses as town_houses.gd leaves them (wall_top, ridge).

## Free sides of a block stay so far behind the wall, metres: walls bend and lean.
const BEHIND: float = 0.45
## Blocks of neighbours reach into each other, or one could see through the gap.
const INTO_NEIGHBOUR: float = 0.15
const BELOW_ROOF: float = 0.5
## Share of its length the ridge keeps, because many roofs are hipped.
const RIDGE_SHARE: float = 0.55
const ARCADE_HIGH: float = 3.3

var _points := PackedVector3Array()
var _corners := PackedInt32Array()


func _init(houses: Array[Dictionary]) -> void:
	# Without a window there is nothing to hide, and the engine complains.
	if DisplayServer.get_name() == "headless":
		return
	for house: Dictionary in houses:
		_add_house(house)
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(_points, _corners)
	occluder = shape


func _enter_tree() -> void:
	get_viewport().use_occlusion_culling = true


func _exit_tree() -> void:
	get_viewport().use_occlusion_culling = false


func _add_house(house: Dictionary) -> void:
	var facing: float = house.facing
	var front := Vector2(sin(facing), cos(facing))
	var right := Vector2(front.y, -front.x)
	var half: Vector2 = house.size * 0.5
	var sides: Array = house.sides
	var reach: Array[float] = []
	for side: int in 4:
		reach.append((half.y if side < 2 else half.x) + (INTO_NEIGHBOUR if sides[side] == LucernePlan.Side.COVERED else -BEHIND))
	var top: float = float(house.wall_top) - BELOW_ROOF
	var foot: float = float(house.foot) - 1.0
	var at: Vector2 = house.at
	var ring: Array[Vector2] = [at + front * reach[0] - right * reach[2], at + front * reach[0] + right * reach[3], at - front * reach[1] + right * reach[3], at - front * reach[1] - right * reach[2]]
	if house.arcade:
		var back: Vector2 = front * (TownHouse.ARCADE_DEPTH + BEHIND)
		_add_block([ring[0] - back, ring[1] - back, ring[2], ring[3]], foot, foot + ARCADE_HIGH + 1.0)
		foot += ARCADE_HIGH + 1.0
	_add_block(ring, foot, top)
	_add_roof(ring, top, house.ridge)


func _add_block(ring: Array[Vector2], low: float, high: float) -> void:
	var first: int = _points.size()
	for y: float in [low, high]:
		for p: Vector2 in ring:
			_points.append(Vector3(p.x, y, p.y))
	for i: int in 4:
		var j: int = (i + 1) % 4
		_corners.append_array([first + i, first + j, first + j + 4, first + i, first + j + 4, first + i + 4])
	_corners.append_array([first + 4, first + 5, first + 6, first + 4, first + 6, first + 7])


func _add_roof(ring: Array[Vector2], eaves: float, ridge: Transform3D) -> void:
	var along := Vector2(ridge.basis.z.x, ridge.basis.z.z).normalized()
	var middle := Vector2(ridge.origin.x, ridge.origin.z)
	var long: float = 0.0
	for p: Vector2 in ring:
		long = maxf(long, absf((p - middle).dot(along)))
	var first: int = _points.size()
	for p: Vector2 in ring:
		_points.append(Vector3(p.x, eaves, p.y))
	for way: float in [-1.0, 1.0]:
		var end: Vector2 = middle + along * long * RIDGE_SHARE * way
		_points.append(Vector3(end.x, ridge.origin.y - BELOW_ROOF - 0.3, end.y))
	for i: int in 4:
		var j: int = (i + 1) % 4
		var a: int = _end_of(ring[i] - middle, along)
		var b: int = _end_of(ring[j] - middle, along)
		_corners.append_array([first + i, first + j, first + 4 + b])
		if a != b:
			_corners.append_array([first + i, first + 4 + b, first + 4 + a])


static func _end_of(away: Vector2, along: Vector2) -> int:
	return 1 if away.dot(along) > 0.0 else 0
