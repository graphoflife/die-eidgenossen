class_name StandingTrees
extends RefCounted
## Knows every tree that forest.gd has planted, and can take a single one out
## of the forest: out of all its pictures (near, far, tiny, shadow) and out of
## the collision. falling_tree.gd then puts a real tree there. A script says
## where that is allowed: allow().

class One:
	var kind: String
	## Foot, turn and size, as in the MultiMesh.
	var place: Transform3D
	## Brightness, warmth, luck and kind for the shader.
	var custom: Color

	func foot() -> Vector3:
		return place.origin

	func height() -> float:
		var tall: float = LeafTrees.KINDS[kind].high if TreeKinds.is_leafy(kind) else TreeMeshes.HIGH
		return tall * place.basis.y.length()


class Cell:
	var kinds: Dictionary = {}
	var customs: Dictionary = {}
	## [MultiMesh, the places in it, their colours, its middle].
	var drawn: Array[Array] = []
	var body: RID
	var trunks := PackedVector3Array()


## Too thin to be felled: they are not looked for.
const NOT_FOR_THE_AXE: Array[String] = ["young", "hazel"]
const NOWHERE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


## The trees of one place.
class Store:
	var cells: Dictionary[Vector2i, Cell] = {}
	var cell_size: float = 64.0
	## Middle and radius of the woods where trees may be felled.
	var allowed: Array[Vector3] = []

static var _now := Store.new()
## Those of the next place while it is built and the old one still stands; null = there is none.
static var _next: Store


static func forget() -> void:
	if _next != null and not Ahead.is_game():
		_next = Store.new()
		return
	PreparedTree.forget()
	_now = Store.new()


## From now on other cores build the next place, while the game goes on in this one.
static func begin_next() -> void:
	_next = Store.new()


## The next place takes over, or it is not needed after all.
static func end_next(takes_over: bool) -> void:
	if takes_over and _next != null:
		PreparedTree.forget()
		_now = _next
	_next = null


## The register that is being filled just now: a forest keeps its own, and empties no other.
static func store() -> Store:
	return _store()


## The trees of a place that goes, cell by cell until then: to take apart thousands of lists takes 10 ms and more.
## True = none are left.
static func gives_back(of: Store, until_usec: int) -> bool:
	var cells: Dictionary[Vector2i, Cell] = of.cells
	for key: Vector2i in cells.keys():
		if Time.get_ticks_usec() >= until_usec:
			return false
		cells.erase(key)
	return true


## A forest has gone. If another one stands already, that one is no matter of its.
static func leave(of: Store) -> void:
	if of == _now:
		forget()


static func _store() -> Store:
	return _next if _next != null and not Ahead.is_game() else _now


## A tree that no forest has planted, in the world's metres: for a yard, a
## square, a gap to be crossed. Give it to StruckTree.new() and add that.
static func single(kind: String, foot: Vector3, high: float, turn: float = 0.0) -> One:
	var tree := One.new()
	tree.kind = kind
	tree.place = Transform3D(Basis.IDENTITY, foot)
	var size: float = high / tree.height()
	tree.place = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), foot)
	tree.custom = Color(1.0, 1.0, 0.5, TreeKinds.KINDS[kind][1])
	return tree


## All trees of one cell of the forest.
static func keep(key: Vector2i, size: float, kinds: Dictionary) -> void:
	_store().cell_size = size
	_cell(key).kinds = kinds


static func keep_customs(key: Vector2i, kind: String, customs: Array[Color]) -> void:
	_cell(key).customs[kind] = customs


static func keep_drawn(key: Vector2i, instance: MultiMeshInstance3D, places: Array[Transform3D], customs: Array[Color]) -> void:
	_cell(key).drawn.append([instance.multimesh, places, customs, instance.position])


## feet: in the order of the shapes in the body.
static func keep_body(key: Vector2i, body: RID, feet: PackedVector3Array) -> void:
	_cell(key).body = body
	_cell(key).trunks = feet


static func allow(middle: Vector2, radius: float) -> void:
	_store().allowed.append(Vector3(middle.x, middle.y, radius))


static func may_fell(at: Vector3) -> bool:
	for wood: Vector3 in _store().allowed:
		if Vector2(at.x - wood.x, at.z - wood.y).length() < wood.z:
			return true
	return false


## Will a trunk of the place that is only coming in stand so close to this spot, given in its own numbers?
static func next_stands_at(at: Vector2, reach: float) -> bool:
	if _next == null:
		return false
	var from := Vector2i(((at - Vector2.ONE * reach) / _next.cell_size).floor())
	var to := Vector2i(((at + Vector2.ONE * reach) / _next.cell_size).floor())
	for z: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var cell: Cell = _next.cells.get(Vector2i(x, z))
			if cell == null:
				continue
			for kind: String in cell.kinds:
				for place: Transform3D in cell.kinds[kind]:
					if Vector2(place.origin.x - at.x, place.origin.z - at.y).length_squared() < reach * reach:
						return true
	return false


## All full-grown trees around a point. young: small ones as well.
static func around(at: Vector3, reach: float, young: bool = false) -> Array[One]:
	var found: Array[One] = []
	var from := Vector2i(((Vector2(at.x, at.z) - Vector2.ONE * reach) / _store().cell_size).floor())
	var to := Vector2i(((Vector2(at.x, at.z) + Vector2.ONE * reach) / _store().cell_size).floor())
	for z: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var cell: Cell = _store().cells.get(Vector2i(x, z))
			if cell == null:
				continue
			for kind: String in cell.kinds:
				if not young and kind in NOT_FOR_THE_AXE:
					continue
				var places: Array[Transform3D] = cell.kinds[kind]
				for i: int in places.size():
					var foot: Vector3 = places[i].origin
					if places[i].basis.x == Vector3.ZERO or Vector2(foot.x - at.x, foot.z - at.z).length() > reach:
						continue
					var tree := One.new()
					tree.kind = kind
					tree.place = places[i]
					tree.custom = cell.customs[kind][i] if cell.customs.has(kind) else Color(1, 1, 0.5, TreeKinds.KINDS[kind][1])
					found.append(tree)
	return found


## Every tree with its foot in a square, young ones too: [kind, place] each.
static func in_area(area: Rect2) -> Array[Array]:
	var found: Array[Array] = []
	var from := Vector2i((area.position / _store().cell_size).floor())
	var to := Vector2i((area.end / _store().cell_size).floor())
	for z: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var cell: Cell = _store().cells.get(Vector2i(x, z))
			if cell == null:
				continue
			for kind: String in cell.kinds:
				for place: Transform3D in cell.kinds[kind]:
					if area.has_point(Vector2(place.origin.x, place.origin.z)) and place.basis.x != Vector3.ZERO:
						found.append([kind, place])
	return found


## The kinds that grow in this place.
static func all_kinds() -> Array[String]:
	var found: Array[String] = []
	for cell: Cell in _store().cells.values():
		for kind: String in cell.kinds:
			if not found.has(kind):
				found.append(kind)
	return found


static func nearest(at: Vector3, reach: float) -> One:
	var best: One = null
	for tree: One in around(at, reach):
		if best == null or tree.foot().distance_squared_to(at) < best.foot().distance_squared_to(at):
			best = tree
	return best


## The tree is gone from the forest, for good.
static func take(tree: One) -> void:
	var foot: Vector3 = tree.foot()
	var cell: Cell = _store().cells.get(Vector2i(floori(foot.x / _store().cell_size), floori(foot.z / _store().cell_size)))
	if cell == null:
		return
	for entry: Array in cell.drawn:
		var places: Array[Transform3D] = entry[1]
		for i: int in places.size():
			if places[i].origin == foot:
				places[i] = Transform3D(NOWHERE.basis, foot)
				# All numbers anew: changing one would read them back from the graphics card, and the picture stops.
				(entry[0] as MultiMesh).buffer = Planting.numbers(places, entry[2], entry[3])
	for i: int in cell.trunks.size():
		if cell.trunks[i] == foot and cell.body.is_valid():
			PhysicsServer3D.body_set_shape_disabled(cell.body, i, true)
	for kind: String in cell.kinds:
		var places: Array[Transform3D] = cell.kinds[kind]
		for i: int in places.size():
			if places[i].origin == foot:
				places[i] = Transform3D(NOWHERE.basis, foot)


static func _cell(key: Vector2i) -> Cell:
	if not _store().cells.has(key):
		_store().cells[key] = Cell.new()
	return _store().cells[key]
