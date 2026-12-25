class_name LyingRocks
extends RefCounted
## Knows every solid rock that rocks.gd has laid out and can take a single one
## away: out of its picture and out of the collision. struck_rock.gd then puts
## a real one there. As StandingTrees for trees.

class One:
	var rock: RockField.Rock
	var custom: Color
	var body: StaticBody3D
	## Number of its shape in the body, -1 = a node of its own (in the water).
	var holder: int = -1
	var ball: CollisionShape3D
	var gone: bool = false
	## Its picture: a row of Drawn and the place in it.
	var drawn: Drawn
	var index: int = 0

	func foot() -> Vector3:
		return rock.place.origin

	func radius() -> float:
		return rock.radius


## A block that no land has laid out, in the world's metres: for StruckRock.new().
## luck decides about its colour and the crystal, see StruckRock.has_crystal().
static func single(middle: Vector3, radius: float, number: int, luck: float, turn: float = 0.0) -> One:
	var one := One.new()
	one.rock = RockField.Rock.new()
	one.rock.kind = RockShapes.Kind.BLOCK
	one.rock.number = number
	one.rock.radius = radius
	one.rock.luck = luck
	one.rock.place = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(1.0, 1.1, 1.0) * radius), middle)
	one.custom = Color(1.0, 0.20, luck, 0.7)
	return one


## One MultiMesh with rocks.
class Drawn:
	var picture: MultiMesh
	var places: Array[Transform3D]
	var customs: Array[Color]
	var origin: Vector3


const CELL: float = 8.0

static var _cells: Dictionary[Vector2i, Array] = {}


static func forget() -> void:
	_cells.clear()


static func keep(one: One) -> void:
	var key := Vector2i(floori(one.foot().x / CELL), floori(one.foot().z / CELL))
	if not _cells.has(key):
		_cells[key] = []
	_cells[key].append(one)


static func around(at: Vector3, reach: float) -> Array[One]:
	var found: Array[One] = []
	var wide: float = reach + RockField.LARGEST
	var from := Vector2i(((Vector2(at.x, at.z) - Vector2.ONE * wide) / CELL).floor())
	var to := Vector2i(((Vector2(at.x, at.z) + Vector2.ONE * wide) / CELL).floor())
	for z: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			for one: One in _cells.get(Vector2i(x, z), []):
				if not one.gone and one.foot().distance_to(at) < reach + one.radius():
					found.append(one)
	return found


static func take(one: One) -> void:
	one.gone = true
	if one.holder >= 0:
		one.body.shape_owner_set_disabled(one.holder, true)
	elif one.ball != null:
		one.ball.set_deferred(&"disabled", true)
	var drawn: Drawn = one.drawn
	if drawn == null:
		return
	drawn.places[one.index] = Transform3D(StandingTrees.NOWHERE.basis, one.foot())
	drawn.picture.buffer = Planting.numbers(drawn.places, drawn.customs, drawn.origin)
