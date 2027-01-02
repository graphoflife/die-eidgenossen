class_name PlaceTrees
extends RefCounted
## The trees of a place somebody has modelled, for the open land around it: whoever leaves it or sees it
## from outside finds the same trees in its square, see TreeSpots. Kept while the game runs; else read
## from what forest.gd has stored on disk, and of a place nobody has been to yet from TreeHints. Any core may ask.

## Its square, Swiss coordinates.
var box: Rect2
## Young ones, too many for one in each cell: [kind, place in metres from zero].
var young: Array[Array] = []
## Trees for which there was no free cell, for tests.
var lost: int = 0

var _zero: Vector2
## Cell of TreeSpots -> [kind, place].
var _trees: Dictionary[Vector2i, Array] = {}

## Place and year -> its trees; null = nothing is known, then the maps say where trees stand.
static var _known: Dictionary[String, PlaceTrees] = {}
static var _lock := Mutex.new()


## plan: cell of the forest -> kind -> places, as forest.gd makes it.
static func keep(place: StringName, year: int, zero: Vector2, size: float, plan: Dictionary) -> void:
	var made := PlaceTrees.new(zero, size, plan)
	_lock.lock()
	_known[_key(place, year)] = made
	_lock.unlock()


## Under this name forest.gd stores its plan.
static func about(place: StringName, year: int, size: float) -> Array:
	return ["forest trees", place, year, size]


## All whose square touches this one, Swiss coordinates.
static func touching(square: Rect2) -> Array[PlaceTrees]:
	var found: Array[PlaceTrees] = []
	for region: Dictionary in Regions.standing():
		var side: float = Regions.side_of(region)
		if not square.intersects(Rect2((region.middle as Vector2) - Vector2.ONE * side * 0.5, Vector2.ONE * side)):
			continue
		var one: PlaceTrees = _of(StringName(region.id), side)
		if one != null and one.box.intersects(square):
			found.append(one)
	return found


## As far as it is known already; null = not at all.
static func known(place: StringName) -> PlaceTrees:
	return _known.get(_key(place, WorldTime.year))


## Kind -> places, in one cell, as forest.gd has them.
func all_trees() -> Dictionary:
	var kinds: Dictionary = {}
	for one: Array in _trees.values() + young:
		(kinds.get_or_add(one[0], [] as Array[Transform3D]) as Array[Transform3D]).append(one[1])
	return {Vector2i.ZERO: kinds}


static func _of(place: StringName, side: float) -> PlaceTrees:
	var key: String = _key(place, WorldTime.year)
	_lock.lock()
	if not _known.has(key):
		var store: LandStore = LandStore.open(about(place, WorldTime.year, side))
		var plan: Array = store.recall(&"trees", func() -> Array: return [])
		var trees: Dictionary = plan[0] if not plan.is_empty() else TreeHints.read(place)
		_known[key] = PlaceTrees.new(Regions.find(place).middle, side, trees) if not trees.is_empty() else null
	var one: PlaceTrees = _known[key]
	_lock.unlock()
	return one


static func _key(place: StringName, year: int) -> String:
	return "%s %d" % [place, year]


func _init(zero: Vector2, size: float, plan: Dictionary) -> void:
	_zero = zero
	box = Rect2(zero - Vector2.ONE * size * 0.5, Vector2.ONE * size)
	for cell: Vector2i in plan:
		for kind: String in plan[cell]:
			for place: Transform3D in plan[cell][kind]:
				if kind in StandingTrees.NOT_FOR_THE_AXE:
					young.append([kind, place])
				else:
					_put(kind, place)


## Every cell holds one tree: a second one goes to a free cell beside it, but stands where it stands.
func _put(kind: String, place: Transform3D) -> void:
	var here := Vector2i(floori((_zero.x + place.origin.x) / TreeSpots.STEP), floori((_zero.y - place.origin.z) / TreeSpots.STEP))
	for off: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.ONE, -Vector2i.ONE, Vector2i(1, -1), Vector2i(-1, 1)]:
		if not _trees.has(here + off) and holds(here + off):
			_trees[here + off] = [kind, place]
			return
	lost += 1


func holds(cell: Vector2i) -> bool:
	return box.has_point((Vector2(cell) + Vector2(0.5, 0.5)) * TreeSpots.STEP)


## How closely they stand here, Swiss coordinates: 0 = open, 1 = a wood, under which hardly any grass grows.
func wood_at(point: Vector2) -> float:
	var middle := Vector2i((point / TreeSpots.STEP).floor())
	var count: int = 0
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			count += int(_trees.has(middle + Vector2i(x, y)))
	return smoothstep(0.5, 3.0, count)


## [kind, place in metres from this zero], or nothing; its height is still that of the modelled place.
func tree(cell: Vector2i, zero: Vector2) -> Array:
	var found: Array = _trees.get(cell, [])
	return found if found.is_empty() else moved(found, zero)


func moved(one: Array, zero: Vector2) -> Array:
	var place: Transform3D = one[1]
	return [one[0], Transform3D(place.basis, place.origin + Vector3(_zero.x - zero.x, 0.0, zero.y - _zero.y))]
