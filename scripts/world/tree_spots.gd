class_name TreeSpots
extends TreeChoice
## Every tree of the open country has its own spot: a grid fixed to Switzerland, one tree at most in
## each cell, with dice of the cell alone. So the same tree stands there for whoever flies over it
## (StreamSquares), walks towards it (NearWoods) and stands before it in an open place (forest.gd).
## WHERE a wood is, the land says: TrueShape.wood_at(). In the square of a modelled place its own trees
## stand, see PlaceTrees. One for each task: it keeps dice.

## So many cells along one square of the country, StreamSquares.SIDE.
const ACROSS: int = 48
const STEP: float = 256.0 / ACROSS
## Far away one tree stands for a block of so many by so many cells, a little fuller than it is.
const BLOCK: int = 3
const FULLER := Vector2(1.5, 1.12)
## Trees stand so far above the line of the woods, metres of the climate.
const ABOVE_THE_LINE: float = 15.0
## Single trees on open grass, below this height of the climate.
const LONE: float = 0.006
const LONE_UP_TO: float = 370.0
const STEEPEST: float = 0.74
const SEED: int = 77
## None nearer to the wall of a real house, metres; as in forest.gd.
const BESIDE_HOUSE: float = 5.0
## Along a river: how many cells of its banks have a tree, and where, metres behind the widest gravel.
const BANK_SHARE: float = 0.07
const BANK := Vector2(-4.0, 4.0)
## Fruit trees on open grass by the real houses: how many cells have one, and how far from the wall, metres.
const ORCHARD_SHARE: float = 0.032
const ORCHARD := Vector2(7.0, 34.0)


class One:
	var kind: String
	## Foot, turn and size, as in a MultiMesh.
	var place: Transform3D
	var size: float
	var forest: float


## Is asked for true land only.
var land: TrueShape
## The modelled places in the square of the country that was asked for last.
var _places: Array[PlaceTrees] = []
var _places_of := Vector2i.MAX
var _banks: RiverBanks
var _own := RandomNumberGenerator.new()


static func on(from: TrueShape) -> TreeSpots:
	return TreeSpots.new(from)


func _init(from: TrueShape) -> void:
	super(from, RandomNumberGenerator.new(), ForestStands.new(SEED), PlantBook.trees(WorldTime.year))
	land = from
	var zero: Vector2 = from.pattern_zero()
	off = Vector3(zero.x, 0.0, zero.y)
	_banks = RiverBanks.on(from.land)


## The cell in which a spot lies: x eastwards, y northwards.
func cell_at(x: float, z: float) -> Vector2i:
	return Vector2i(floori((land.zero.x + x) / STEP), floori((land.zero.y - z) / STEP))


## The tree of a cell; null = none. only_lone: there is no wood here, that is known already.
func tree(cell: Vector2i, only_lone: bool = false) -> One:
	Breath.take()
	var place: PlaceTrees = place_of(cell)
	if place != null:
		return _own_tree(place, cell)
	var found: One = _of_the_land(cell, only_lone)
	if found == null:
		found = _by_river(cell)
	return found if found != null else _by_house(cell)


## The modelled place that has its own tree in this cell, or none there; null = open land.
func place_of(cell: Vector2i) -> PlaceTrees:
	var square := Vector2i((Vector2(cell) / ACROSS).floor())
	if square != _places_of:
		_places_of = square
		_places = PlaceTrees.touching(Rect2(Vector2(square) * ACROSS * STEP, Vector2.ONE * ACROSS * STEP))
	for place: PlaceTrees in _places:
		if place.holds(cell):
			return place
	return null


func _own_tree(place: PlaceTrees, cell: Vector2i) -> One:
	var found: Array = place.tree(cell, land.zero)
	if found.is_empty():
		return null
	var one := One.new()
	one.kind = found[0]
	one.place = found[1]
	one.place.origin.y = land.compute_height(one.place.origin.x, one.place.origin.z)
	one.size = one.place.basis.y.length()
	return one


## Alders, willows and ashes along the rivers of the country.
func _by_river(cell: Vector2i) -> One:
	rng.seed = hash(cell) + 7
	if rng.randf() > BANK_SHARE:
		return null
	var here: Vector2 = (Vector2(cell) + Vector2(rng.randf(), rng.randf())) * STEP
	var river: Vector2 = _banks.at(here)
	var gravel: float = minf(river.y * ShoreMap.GRAVEL_SHARE, ShoreMap.GRAVEL_MOST)
	if river.x < maxf(gravel + BANK.x, 2.0) or river.x > gravel + BANK.y:
		return null
	var at := Vector3(here.x - land.zero.x, 0.0, land.zero.y - here.y)
	at.y = land.compute_height(at.x, at.z)
	if land.growing_height(at.y) > land.tree_line or _normal(at).y < STEEPEST or not land.is_dry_far(at.x, at.z):
		return null
	var one := One.new()
	one.kind = kind_of(at, 0.0, true, false)
	if one.kind == "":
		return null
	one.size = rng.randf_range(0.70, 1.15)
	one.place = stand_up(rng, one.kind, at, one.size)
	return one


## Apple, cherry and pear trees round the houses that really stand there.
func _by_house(cell: Vector2i) -> One:
	rng.seed = hash(cell) + 13
	if rng.randf() > ORCHARD_SHARE or not RealHouses.stand():
		return null
	var x: float = (cell.x + rng.randf()) * STEP - land.zero.x
	var z: float = land.zero.y - (cell.y + rng.randf()) * STEP
	if not is_orchard(x, z):
		return null
	var at := Vector3(x, land.compute_height(x, z), z)
	if land.sea_height(at.y) > PlantBook.of(&"apple").high or land.forest_at(x, z, at.y) > 0.1 or _normal(at).y < STEEPEST \
			or not land.is_dry_far(x, z) or is_by_river(x, z):
		return null
	var one := One.new()
	one.kind = kind_of(at, 0.0, false, true)
	one.size = rng.randf_range(0.70, 1.15)
	one.place = stand_up(rng, one.kind, at, one.size)
	return one


## Round a real house the fruit trees are those of tree(), for every place alike.
func is_orchard(x: float, z: float) -> bool:
	var away: float = land.real_distance(x, z)
	return away > ORCHARD.x and away < ORCHARD.y


func _of_the_land(cell: Vector2i, only_lone: bool) -> One:
	rng.seed = hash(cell)
	stands.dice.seed = rng.seed + 1
	var x: float = (cell.x + rng.randf_range(0.05, 0.95)) * STEP - land.zero.x
	var z: float = land.zero.y - (cell.y + rng.randf_range(0.05, 0.95)) * STEP
	var dice: float = rng.randf()
	# The quick checks first: most spots stay empty.
	if dice > (LONE if only_lone else 0.8):
		return null
	var y: float = land.compute_height(x, z)
	var cool: float = land.growing_height(y)
	if cool > land.tree_line + ABOVE_THE_LINE:
		return null
	var forest: float = land.forest_at(x, z, y)
	# Not even on the best ground: then nobody need ask what the ground is like.
	if dice > maxf(forest * 0.8, LONE if cool < LONE_UP_TO else 0.0):
		return null
	var bare: float = land.bare_at(x, z)
	if bare >= 0.6 or dice > maxf(forest * 0.8, LONE * (1.0 - bare) if cool < LONE_UP_TO else 0.0):
		return null
	if _normal(Vector3(x, y, z)).y < STEEPEST or not land.is_dry_far(x, z):
		return null
	if _banks.at(land.to_swiss(x, z)).x < 0.5:
		return null
	if land.real_distance(x, z) < BESIDE_HOUSE:
		return null
	var here := Vector3(x, y, z)
	var dense: bool = forest > 0.5
	if dense and stands.is_gap(here + off):
		return null
	var kind: String = kind_of_stand(here, forest, "") if dense else ""
	if kind == "":
		kind = kind_of(here, forest, false, false)
	if kind == "":
		return null
	var stunted: float = TerrainShape.TREE_LINE + land.tree_line - TrueShape.WOODS_END
	var small: float = 1.0 - 0.45 * smoothstep(stunted - 115.0, stunted, cool)
	# Trees in the open grow broad, those in the forest slim.
	var size: float = rng.randf_range(0.66, 1.48) * small if forest > 0.3 else rng.randf_range(0.70, 1.15)
	if dense:
		size *= stands.size(here + off)
	var one := One.new()
	one.kind = kind
	one.size = size
	one.forest = forest
	one.place = stand_up(rng, kind, here, size)
	return one


## Then its trees are those of tree(), for every place alike.
func is_by_river(x: float, z: float) -> bool:
	return _banks.at(land.to_swiss(x, z)).x < RiverBanks.REACH


## The one that stands for its block far away; null = nothing grows there.
func of_block(block: Vector2i) -> One:
	var x: float = (block.x + 0.5) * BLOCK * STEP - land.zero.x
	var z: float = land.zero.y - (block.y + 0.5) * BLOCK * STEP
	# Most of the country is meadow: one look for nine cells.
	var no_wood: bool = land.wood_at(x, z, land.compute_height(x, z)) <= 0.0
	for row: int in BLOCK:
		for column: int in BLOCK:
			var found: One = tree(block * BLOCK + Vector2i(column, row), no_wood)
			if found != null:
				found.place.basis = found.place.basis.scaled_local(Vector3(FULLER.x, FULLER.y, FULLER.x))
				return found
	return null


## Colours of a tree for the shader, the same wherever one asks from.
func custom_at(kind: String, x: float, z: float) -> Color:
	_own.seed = hash(cell_at(x, z)) + 2
	var custom: Color = TreeKinds.custom(kind, _own)
	# The stand decides the tone, the single tree differs only a little.
	custom.r = lerpf(1.0, custom.r, 0.6) * stands.tone(Vector3(x, 0.0, z) + off)
	return custom


## Turned, leaning a little, and now and then pushed over by storm or slope.
static func stand_up(dice: RandomNumberGenerator, kind: String, foot: Vector3, size: float) -> Transform3D:
	var lean: float = 0.03 if not TreeKinds.is_leafy(kind) else 0.06
	if dice.randf() < 0.07:
		lean *= 3.2
	var tilt := Basis.from_euler(Vector3(dice.randf_range(-lean, lean), dice.randf() * TAU, dice.randf_range(-lean, lean)))
	var wide: float = size * dice.randf_range(0.88, 1.14)
	return Transform3D(tilt * Basis.from_scale(Vector3(wide, size * dice.randf_range(0.9, 1.15), wide)), foot)


## Of the measured land alone: what a place digs and levels must not move its trees.
func _normal(at: Vector3) -> Vector3:
	return Vector3(land.compute_height(at.x - 2.0, at.z) - land.compute_height(at.x + 2.0, at.z), 4.0,
			land.compute_height(at.x, at.z - 2.0) - land.compute_height(at.x, at.z + 2.0)).normalized()
