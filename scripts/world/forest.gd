extends Node3D
## Places trees in square cells, one MultiMesh per kind and cell. Everything
## that grows below them is in undergrowth.gd.

@export_group("Trees")
@export var tree_spacing: float = 5.2
@export var cell_size: float = 64.0
## From here on a tree is only a few spots of leaves. It changes slowly on the way, see
## TreeKinds; how far the detailed ones reach is `tree_detail` in quality.gd.
@export var tiny_distance: float = 115.0
## Beyond this `block_cells` x `block_cells` cells are drawn as one, which spares the
## computer hundreds of orders. A tree felled near by still stands when seen from there.
@export var block_distance: float = 600.0
@export var block_cells: int = 4
## Beyond this its shadow is thrown by those spots as well; further than
## `shadow_reach` there is none, see the sun in sky.tscn.
@export var simple_shadow_distance: float = 110.0
@export var shadow_reach: float = 280.0
## Willows and alders along the water, blossoming fruit trees near houses.
@export var shore_share: float = 0.14
@export var orchard_share: float = 0.032
@export var orchard_reach: float = 34.0
## Young spruces that fill the forest floor, per full-grown spruce.
@export var sapling_share: float = 0.6
## How often young trees stand beside those at the edge of the forest.
@export var edge_growth: float = 0.35
## Time per frame for making trunks solid after a journey, milliseconds.
@export var solid_ms: float = 1.0
@export_group("Outer forest")
@export var outer_reach: float = 1300.0
@export var outer_spacing: float = 17.0
## In open country: the woods outside stand from the start so far from the middle, metres; the rest comes at once after.
@export var plans_at_once: float = 1000.0
## No tree so near to open water, metres.
@export var dry_shore: float = 5.0

const PLACEMENT_SEED: int = 77
## The simple trees around a modelled place, until StreamSquares takes over.
const OUTER: StringName = &"outer_forest"
## No single trees in front of a famous view: from, towards, width per metre.
const OPEN_VIEWS: Dictionary = {&"lucerne": [Vector2(-452, 262), Vector2(-110, -30), 0.42]}
## Above this young growth at the edge is spruce, metres above the sea.
const YOUNG_LEAVES_UP_TO: float = 1300.0
## The map of broad-leaved trees: pixels per side, one every 8 metres.
const LEAF_MAP_SIZE: int = 128

## Where leaves lie and fall in autumn, 0-1.
var leaf_map: ImageTexture

var _shape: TerrainShape
var _trees: Array[PlantBook.Species] = []
var _stands: ForestStands
var _choice: TreeChoice
## Open country: every tree has its spot there, whoever comes from wherever.
var _spots: TreeSpots
## Those outside, until the stream takes them.
var _woods: StreamSquares
var _rng := RandomNumberGenerator.new()
var _trunk := CapsuleShape3D.new()
var _bodies: Array[RID] = []
## Which tree stands where in this forest.
var _register: StandingTrees.Store
## Bodies that are not solid yet, the nearest last, and the middle of each.
var _waiting: Array[RID] = []
var _middles: Dictionary[RID, Vector3] = {}
var _is_sorted: bool = false
var _brought_back: bool = false
var _standing: Dictionary
var _leaf_image: Image = Image.create_empty(LEAF_MAP_SIZE, LEAF_MAP_SIZE, false, Image.FORMAT_L8)


func _ready() -> void:
	var was_ahead: bool = Ahead.finish(self)
	_waiting = _bodies.duplicate()
	if not was_ahead:
		while not _waiting.is_empty():
			_make_solid()
	set_process(true)
	if _woods != null:
		Journey.stream.land.keep_woods(_woods, owner if owner != null else self)
		_woods = null
	add_to_group(Hit.GROUP)
	FirstBlow.prepare(self)


## Trunk after trunk becomes solid, those near the player first.
func _process(_delta: float) -> void:
	if not _brought_back:
		# Not in _ready(): the place may still be asleep, and the land that counts another one.
		_brought_back = true
		LandTraces.bring_back(self)
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null and not _is_sorted:
		_is_sorted = true
		var from: Vector3 = player.global_position
		_waiting.sort_custom(func(a: RID, b: RID) -> bool: return _middles[a].distance_squared_to(from) > _middles[b].distance_squared_to(from))
	var began: int = Time.get_ticks_usec()
	while not _waiting.is_empty() and Time.get_ticks_usec() - began < solid_ms * 1000.0:
		_make_solid()
	set_process(not _waiting.is_empty())


func _make_solid() -> void:
	PhysicsServer3D.body_set_space(_waiting.pop_back(), get_world_3d().space)


## Any tree can be hit, see scripts/hits/hit.gd.
func hit_spots(at: Vector3, reach: float) -> Array[HitSpot]:
	var spots: Array[HitSpot] = []
	# Whoever looks around so far aims, and nobody aims at trees by themselves.
	if reach > 10.0:
		return spots
	for tree: StandingTrees.One in StandingTrees.around(at, reach + 1.0, true):
		var spot: HitSpot = HitSpot.make(self, tree.foot(), StruckTree.radius_of(tree), tree.height(), tree)
		spot.living = false
		spots.append(spot)
	return spots


## Only now the tree is taken out of the forest. An arrow just sticks.
func take_hit(hit: Hit) -> StringName:
	if hit.missile != null or not hit.key is StandingTrees.One:
		return &"wood"
	# A horse brushes past; it fells no wood.
	if hit.tool == &"hoof":
		return Hit.MISSED
	var struck := StruckTree.new(hit.key)
	add_child(struck)
	return struck.take_hit(hit)


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	TreeKinds.set_tiny_distance(tiny_distance)
	_rng.seed = PLACEMENT_SEED
	_trees = PlantBook.trees(WorldTime.year)
	_stands = ForestStands.new(PLACEMENT_SEED)
	_choice = TreeChoice.new(_shape, _rng, _stands, _trees)
	_spots = TreeSpots.on(_shape as OpenShape) if _shape is OpenShape else null
	_trunk.radius = TreeKinds.TRUNK_RADIUS
	_trunk.height = 5.0
	_standing = DeadWoodPlan.begin(_shape)
	StandingTrees.forget()
	_register = StandingTrees.store()
	_plant_forest()
	_plant_outer_forest()
	leaf_map = ImageTexture.create_from_image(_leaf_image)
	add_child(DeadWood.new())
	add_child(Undergrowth.new(_leaf_image))
	add_child(FallingLeaves.new(leaf_map))
	Ahead.listen(Quality.changed, _apply_quality)
	# The first blow must not wait for the graphics card.
	for kind: String in StandingTrees.all_kinds():
		TreeKinds.near_arrays(kind)


func _apply_quality() -> void:
	if is_inside_tree():
		TreeKinds.apply_quality(get_tree())


## The place goes: a little in each picture, thousands of trunks at once make a long one. True = all has gone.
func gives_back(until_usec: int) -> bool:
	_waiting.clear()
	while not _bodies.is_empty() and Time.get_ticks_usec() < until_usec:
		PhysicsServer3D.free_rid(_bodies.pop_back())
	return _bodies.is_empty() and StandingTrees.gives_back(_register, until_usec)


func _exit_tree() -> void:
	if _woods != null:
		_woods.free()
		_woods = null
	for body: RID in _bodies:
		PhysicsServer3D.free_rid(body)
	_bodies.clear()
	StandingTrees.leave(_register)
	if Ahead.next_stands:
		return
	TreeKinds.forget()
	DrawnGround.forget()


## Which tree stands where is kept on disk like the land; what is drawn from it is made anew.
func _plant_forest() -> void:
	var plan: Dictionary = _recall_plan(&"trees", _plan_forest if _spots == null else _plan_open_country)
	if _spots == null and _shape is TrueShape:
		PlaceTrees.keep(TerrainShape.place, WorldTime.year, (_shape as TrueShape).zero, TerrainShape.SIZE, plan)
	_build_cells(plan)
	_build_trunk_collision(plan)


## The plan and how the dice lie after it, so that everything that follows falls the same way.
func _recall_plan(part: StringName, make: Callable) -> Dictionary:
	# Open squares can lie anywhere in the country: they would fill the disk.
	var is_kept: bool = not _shape is OpenShape
	var throw: Callable = func() -> Array: return [make.call(), _rng.state, _stands.dice.state]
	var found: Array
	if is_kept:
		var store: LandStore = LandStore.open(PlaceTrees.about(TerrainShape.place, WorldTime.year, TerrainShape.SIZE) if part == &"trees" else ["forest " + part, TerrainShape.place, WorldTime.year, TerrainShape.SIZE])
		found = store.recall(part, throw)
		store.close()
	else:
		found = throw.call()
	_rng.state = found[1]
	_stands.dice.state = found[2]
	return found[0]


## Decides for every spot what grows there.
func _plan_forest() -> Dictionary:
	var cells: Dictionary = {}
	var count: int = int(TerrainShape.SIZE / tree_spacing)
	var highest: float = (_shape as TrueShape).tree_line + TreeSpots.ABOVE_THE_LINE if _shape is TrueShape else TerrainShape.TREE_LINE + 12.0
	var stunted: float = TerrainShape.TREE_LINE + ((_shape as TrueShape).tree_line - TrueShape.WOODS_END if _shape is TrueShape else 0.0)
	for iz: int in count:
		for ix: int in count:
			var x: float = (ix + _rng.randf_range(0.05, 0.95)) * tree_spacing - TerrainShape.HALF
			var z: float = (iz + _rng.randf_range(0.05, 0.95)) * tree_spacing - TerrainShape.HALF
			var y: float = _shape.height_at(x, z)
			var cool: float = _shape.growing_height(y)
			if cool > highest:
				continue
			var forest: float = _shape.forest_at(x, z, y)
			var lone: float = _shape.lone_tree_chance(x, z)
			var dice: float = _rng.randf()
			# The quick checks first: most spots stay empty.
			if dice > maxf(maxf(forest * 0.8, lone), maxf(shore_share, orchard_share)) or _shape.normal_at(x, z).y < 0.74:
				continue
			var by_house: bool = _is_orchard(x, z, forest)
			var shore: bool = not by_house and _shape.is_wet(x, z, 1.5)
			lone = orchard_share if by_house else (shore_share if shore else lone)
			if dice > maxf(forest * 0.8, 0.0 if _spoils_view(x, z) else lone):
				continue
			if _shape.is_wet(x, z, 0.5) or not _shape.is_free(x, z, 5.0) or RockField.of(_shape).stands_at(x, z, 0.45):
				continue
			var kind: String = _choose_kind(Vector3(x, y, z), forest, shore, by_house)
			if kind == "":
				continue
			var leafy: bool = TreeKinds.is_leafy(kind)
			var small: float = 1.0 - 0.45 * smoothstep(stunted - 115.0, stunted, cool)
			# Trees in the open grow broad, those in the forest slim.
			var size: float = _rng.randf_range(0.66, 1.48) * small if forest > 0.3 else _rng.randf_range(0.70, 1.15)
			var here := Vector3(x, y, z)
			var gap: bool = false
			if forest > 0.5 and not shore and not by_house:
				gap = _stands.is_gap(here)
				kind = _choice.kind_of_stand(here, forest, kind)
				size *= _stands.size(here)
			# In a gap nothing is planted, but the dice roll on as if.
			_add_tree(cells if not gap else {}, kind, here, size)
			if forest > 0.10 and forest < 0.62 and _rng.randf() < edge_growth:
				_add_young_growth(cells, x, z, y)
			if not leafy and _rng.randf() < sapling_share:
				_add_sapling(cells, x, z)
	for one: Array in _shape.planted_trees():
		var at: Vector2 = one[1]
		_add_tree(cells, one[0], Vector3(at.x, _shape.height_at(at.x, at.y), at.y), one[2])
	return cells


## The same trees that one has seen from outside, see TreeSpots, and what only shows close by: young ones,
## those along the water and by the houses.
func _plan_open_country() -> Dictionary:
	var cells: Dictionary = {}
	var rocks: RockField = RockField.of(_shape)
	var from: Vector2i = _spots.cell_at(-TerrainShape.HALF, TerrainShape.HALF)
	var to: Vector2i = _spots.cell_at(TerrainShape.HALF, -TerrainShape.HALF)
	for row: int in range(from.y, to.y + 1):
		for column: int in range(from.x, to.x + 1):
			var cell := Vector2i(column, row)
			var one: TreeSpots.One = _spots.tree(cell)
			_rng.seed = hash(cell) + 3
			if one == null:
				if _spots.place_of(cell) == null:
					_add_by_water_or_house(cells, cell)
				continue
			var x: float = one.place.origin.x
			var z: float = one.place.origin.z
			if maxf(absf(x), absf(z)) >= TerrainShape.HALF or _shape.is_wet(x, z, 0.5) or not _shape.is_free(x, z, 5.0) or rocks.stands_at(x, z, 0.45):
				continue
			var y: float = _shape.height_at(x, z)
			one.place.origin.y = y
			_put_tree(cells, one.kind, one.place)
			if _spots.place_of(cell) != null:
				continue
			if one.forest > 0.10 and one.forest < 0.62 and _rng.randf() < edge_growth:
				_add_young_growth(cells, x, z, y)
			if not TreeKinds.is_leafy(one.kind) and _rng.randf() < sapling_share:
				_add_sapling(cells, x, z)
	_add_young_of_places(cells)
	return cells


## What was young in a modelled place whose square reaches in here.
func _add_young_of_places(cells: Dictionary) -> void:
	var zero: Vector2 = _spots.land.zero
	for place: PlaceTrees in PlaceTrees.touching(Rect2(zero, Vector2.ZERO).grow(TerrainShape.HALF)):
		for known: Array in place.young:
			var one: Array = place.moved(known, zero)
			var stands: Transform3D = one[1]
			if maxf(absf(stands.origin.x), absf(stands.origin.z)) < TerrainShape.HALF - 1.0 and not _shape.is_wet(stands.origin.x, stands.origin.z, 0.3):
				stands.origin.y = _shape.height_at(stands.origin.x, stands.origin.z)
				_put_tree(cells, one[0], stands)


func _add_by_water_or_house(cells: Dictionary, cell: Vector2i) -> void:
	if _rng.randf() > maxf(shore_share, orchard_share):
		return
	var x: float = (cell.x + _rng.randf()) * TreeSpots.STEP - _spots.land.zero.x
	var z: float = _spots.land.zero.y - (cell.y + _rng.randf()) * TreeSpots.STEP
	if maxf(absf(x), absf(z)) >= TerrainShape.HALF:
		return
	var y: float = _shape.height_at(x, z)
	var by_house: bool = _is_orchard(x, z, _shape.forest_at(x, z, y))
	if by_house and _spots.is_orchard(x, z):
		return
	if by_house and _rng.randf() > orchard_share / maxf(shore_share, orchard_share) or not by_house and (not _shape.is_wet(x, z, 1.5) or _spots.is_by_river(x, z)):
		return
	if _shape.is_wet(x, z, 0.5) or not _shape.is_free(x, z, 5.0) or RockField.of(_shape).stands_at(x, z, 0.45):
		return
	var kind: String = _choose_kind(Vector3(x, y, z), 0.0, not by_house, by_house)
	if kind != "":
		_add_tree(cells, kind, Vector3(x, y, z), _rng.randf_range(0.70, 1.15))


## Light reaches the edge of the forest: young trees crowd there.
func _add_young_growth(cells: Dictionary, x: float, z: float, y: float) -> void:
	for i: int in _rng.randi_range(1, 3):
		var sx: float = clampf(x + _rng.randfn(0.0, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
		var sz: float = clampf(z + _rng.randfn(0.0, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
		if not _shape.is_free(sx, sz, 2.5) or _shape.is_wet(sx, sz, 0.4) or RockField.of(_shape).stands_at(sx, sz, 0.25):
			continue
		var kind: String = "young" if _shape.sea_height(y) > YOUNG_LEAVES_UP_TO or _rng.randf() < 0.35 else (["birch", "beech", "maple"] as Array[String])[_rng.randi() % 3]
		_add_tree(cells, kind, Vector3(sx, _shape.height_at(sx, sz), sz), _rng.randf_range(0.12, 0.34) if kind == "young" else _rng.randf_range(0.28, 0.52))


func _add_sapling(cells: Dictionary, x: float, z: float) -> void:
	var sx: float = clampf(x + _rng.randf_range(-3.5, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
	var sz: float = clampf(z + _rng.randf_range(-3.5, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
	if _shape.is_free(sx, sz, 1.5) and not _shape.is_wet(sx, sz, 0.3) and not RockField.of(_shape).stands_at(sx, sz, 0.15):
		_add_tree(cells, "young", Vector3(sx, _shape.height_at(sx, sz), sz), _rng.randf_range(0.07, 0.24))


func _spoils_view(x: float, z: float) -> bool:
	if not OPEN_VIEWS.has(TerrainShape.place):
		return false
	var view: Array = OPEN_VIEWS[TerrainShape.place]
	var ahead: Vector2 = ((view[1] as Vector2) - view[0]).normalized()
	var away: Vector2 = Vector2(x, z) - view[0]
	var far: float = away.dot(ahead)
	return far > 0.0 and far < 190.0 and absf(away.cross(ahead)) < 6.0 + far * float(view[2])


## Fruit trees stand on open grass a few steps from the houses.
func _is_orchard(x: float, z: float, forest: float) -> bool:
	if forest > 0.1 or not _shape.has_orchard(x, z) or _shape.sea_height(_shape.height_at(x, z)) > PlantBook.of(&"apple").high:
		return false
	var away: float = _shape.building_distance(x, z)
	return away > 7.0 and away < orchard_reach


## See TreeChoice.
func _choose_kind(at: Vector3, forest: float, shore: bool, by_house: bool) -> String:
	return _choice.kind_of(at, forest, shore, by_house)


func _add_tree(cells: Dictionary, kind: String, point: Vector3, size: float) -> void:
	_put_tree(cells, kind, TreeSpots.stand_up(_rng, kind, point, size))


func _put_tree(cells: Dictionary, kind: String, place: Transform3D) -> void:
	var key := Vector2i(floori(place.origin.x / cell_size), floori(place.origin.z / cell_size))
	if not cells.has(key):
		cells[key] = {}
	if not cells[key].has(kind):
		cells[key][kind] = [] as Array[Transform3D]
	(cells[key][kind] as Array[Transform3D]).append(place)


func _build_cells(cells: Dictionary) -> void:
	var material: ShaderMaterial = TreeKinds.material()
	# Per block and kind: the places, the customs and the single pictures they stand for.
	var blocks: Dictionary[Vector3i, Dictionary] = {}
	for key: Vector2i in cells:
		var origin := Vector3((key.x + 0.5) * cell_size, 0.0, (key.y + 0.5) * cell_size)
		origin.y = _shape.height_at(origin.x, origin.z)
		var bounds := AABB(Vector3(-cell_size * 0.5, 0.0, -cell_size * 0.5), Vector3(cell_size, 1.0, cell_size))
		var far_places: Dictionary = {}
		var far_customs: Dictionary = {}
		var shadow_places: Dictionary = {}
		var shadow_customs: Dictionary = {}
		var tiny_places: Dictionary = {}
		var tiny_customs: Dictionary = {}
		for group: String in TreeKinds.FAR:
			far_places[group] = [] as Array[Transform3D]
			far_customs[group] = [] as Array[Color]
			shadow_places[group] = [] as Array[Transform3D]
			shadow_customs[group] = [] as Array[Color]
		# What is shown by distance: instance, shape, and does it look the same as the next one.
		var shapes: Array[Array] = []
		var all: Array[Transform3D] = []
		StandingTrees.keep(key, cell_size, cells[key])
		for kind: String in cells[key]:
			var places: Array[Transform3D] = cells[key][kind]
			var customs: Array[Color] = _customs(kind, places)
			_plant_near(key, kind, places, customs, origin)
			all.append_array(places)
			StandingTrees.keep_customs(key, kind, customs)
			for place: Transform3D in places:
				bounds = bounds.expand(Vector3(0.0, place.origin.y - origin.y - 1.0, 0.0)).expand(Vector3(0.0, place.origin.y - origin.y + 20.0, 0.0))
			var group_of: String = TreeKinds.KINDS[kind][0]
			if kind == "young":
				far_places[group_of] = places
				far_customs[group_of] = customs
				continue
			var shadow_of: String = TreeKinds.shadow_group(kind)
			var tiny_of: String = TreeKinds.tiny_group(kind)
			if not tiny_places.has(tiny_of):
				tiny_places[tiny_of] = [] as Array[Transform3D]
				tiny_customs[tiny_of] = [] as Array[Color]
			for i: int in places.size():
				(far_places[group_of] as Array[Transform3D]).append(places[i])
				(far_customs[group_of] as Array[Color]).append(customs[i])
				(tiny_places[tiny_of] as Array[Transform3D]).append(places[i].scaled_local(TreeKinds.tiny_scale(kind)))
				(tiny_customs[tiny_of] as Array[Color]).append(customs[i])
				(shadow_places[shadow_of] as Array[Transform3D]).append(places[i].scaled_local(TreeKinds.shadow_scale(kind)))
				(shadow_customs[shadow_of] as Array[Color]).append(customs[i])
				if TreeKinds.is_leafy(kind):
					_mark_leaves(places[i].origin, places[i].basis.y.length())
		for group: String in TreeKinds.FAR:
			if not (far_places[group] as Array).is_empty():
				var simple: MultiMeshInstance3D = Planting.make(TreeKinds.far(group), far_places[group], far_customs[group], origin, material)
				shapes.append([simple, TreeKinds.Shape.SIMPLE, PlantStyle.trees_painted() and LeafTrees.KINDS.has(group)])
				StandingTrees.keep_drawn(key, simple, far_places[group], far_customs[group])
			# Near and far trees share one simple shadow.
			if not (shadow_places[group] as Array).is_empty():
				var few: ArrayMesh = TreeKinds.far(group.replace("shade", "tiny"))
				var shadow: MultiMeshInstance3D = Planting.make(TreeKinds.far(group), shadow_places[group], shadow_customs[group], origin, TreeKinds.shadow_material())
				shadow.visibility_range_end = simple_shadow_distance
				var beyond: MultiMeshInstance3D = Planting.make(few, shadow_places[group], shadow_customs[group], origin, TreeKinds.shadow_material())
				beyond.visibility_range_begin = simple_shadow_distance
				beyond.visibility_range_end = shadow_reach
				shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				beyond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				for part: MultiMeshInstance3D in [shadow, beyond]:
					_show_cell(part, bounds)
					StandingTrees.keep_drawn(key, part, shadow_places[group], shadow_customs[group])
		for group: String in tiny_places:
			var tiny: MultiMeshInstance3D = Planting.make(TreeKinds.far(group), tiny_places[group], tiny_customs[group], origin, material)
			shapes.append([tiny, TreeKinds.Shape.TINY, false])
			StandingTrees.keep_drawn(key, tiny, tiny_places[group], tiny_customs[group])
			var block := Vector3i(floori(key.x / float(block_cells)), floori(key.y / float(block_cells)), TreeKinds.FAR.find(group))
			if not blocks.has(block):
				blocks[block] = {places = [] as Array[Transform3D], customs = [] as Array[Color], cells = [] as Array[MultiMeshInstance3D], bounds = AABB(origin + bounds.position, bounds.size)}
			var gathered: Dictionary = blocks[block]
			(gathered.places as Array[Transform3D]).append_array(tiny_places[group])
			(gathered.customs as Array[Color]).append_array(tiny_customs[group])
			(gathered.cells as Array[MultiMeshInstance3D]).append(tiny)
			gathered.bounds = (gathered.bounds as AABB).merge(AABB(origin + bounds.position, bounds.size))
		var spread: float = TreeKinds.spread_of(all, origin, bounds)
		for one: Array in shapes:
			_show_cell(one[0], bounds)
			TreeKinds.show_by_distance(one[0], one[1], one[2], spread)
	_show_blocks(blocks, material)


## Detailed trees in quarters of a cell: the smaller a group, the fewer trees are drawn
## in detail that are too far away for it.
func _plant_near(key: Vector2i, kind: String, places: Array[Transform3D], customs: Array[Color], origin: Vector3) -> void:
	for quarter: int in 4:
		var here: Array[Transform3D] = []
		var here_customs: Array[Color] = []
		for i: int in places.size():
			if int(places[i].origin.x > origin.x) + 2 * int(places[i].origin.z > origin.z) == quarter:
				here.append(places[i])
				here_customs.append(customs[i])
		if here.is_empty():
			continue
		var bounds: AABB = TreeKinds.box_of(here, origin)
		var detailed: MultiMeshInstance3D = Planting.make(TreeKinds.near(kind), here, here_customs, origin, TreeKinds.material())
		_show_cell(detailed, bounds)
		TreeKinds.show_by_distance(detailed, TreeKinds.Shape.NEAR, false, TreeKinds.spread_of(here, origin, bounds))
		StandingTrees.keep_drawn(key, detailed, here, here_customs)


## Far away one picture stands for the cells of a block. They name it as the one
## they belong to, so that never both are drawn and never none.
func _show_blocks(blocks: Dictionary[Vector3i, Dictionary], material: ShaderMaterial) -> void:
	for block: Vector3i in blocks:
		var gathered: Dictionary = blocks[block]
		if (gathered.cells as Array).size() < 2:
			continue
		var bounds: AABB = gathered.bounds
		var middle: Vector3 = bounds.get_center()
		var whole: MultiMeshInstance3D = Planting.make(TreeKinds.far(TreeKinds.FAR[block.z]), gathered.places, gathered.customs, middle, material)
		whole.visibility_range_begin = block_distance
		_show_cell(whole, AABB(bounds.position - middle, bounds.size))
		for cell: MultiMeshInstance3D in gathered.cells:
			# Told to the renderer itself: a path would fail while a journey brings the trees in piece by piece.
			RenderingServer.instance_set_visibility_parent(cell.get_instance(), whole.get_instance())


## All parts of a cell share one box, so that near and far trees change
## places at exactly the same distance.
func _show_cell(instance: MultiMeshInstance3D, bounds: AABB) -> void:
	instance.custom_aabb = bounds.grow(4.0)
	add_child(instance)


func _customs(kind: String, places: Array[Transform3D]) -> Array[Color]:
	var customs: Array[Color] = []
	if _spots != null:
		for place: Transform3D in places:
			customs.append(_spots.custom_at(kind, place.origin.x, place.origin.z))
		return customs
	for place: Transform3D in places:
		var custom: Color = TreeKinds.custom(kind, _rng)
		# The stand decides the tone, the single tree differs only a little.
		custom.r = lerpf(1.0, custom.r, 0.6) * _stands.tone(place.origin)
		customs.append(custom)
	return customs


## Leaves lie under the crown and a little around it.
func _mark_leaves(at: Vector3, size: float) -> void:
	var p: Vector2 = (Vector2(at.x, at.z) / (_shape.half * 2.0) + Vector2.ONE * 0.5) * LEAF_MAP_SIZE - Vector2.ONE * 0.5
	for z: int in 2:
		for x: int in 2:
			var cell := Vector2i(p.floor()) + Vector2i(x, z)
			if cell.x < 0 or cell.y < 0 or cell.x >= LEAF_MAP_SIZE or cell.y >= LEAF_MAP_SIZE:
				continue
			var share: float = (1.0 - absf(p.x - cell.x)) * (1.0 - absf(p.y - cell.y)) * size * 1.3
			_leaf_image.set_pixelv(cell, Color(minf(_leaf_image.get_pixelv(cell).r + share, 1.0), 0, 0))


## One static body per cell, all sharing the same trunk shape.
func _build_trunk_collision(cells: Dictionary) -> void:
	for key: Vector2i in cells:
		var body: RID = PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		var feet := PackedVector3Array()
		for kind: String in cells[key]:
			if kind in StandingTrees.NOT_FOR_THE_AXE:
				continue
			for tree: Transform3D in cells[key][kind]:
				DeadWoodPlan.add_standing(_standing, tree.origin)
				feet.append(tree.origin)
				PhysicsServer3D.body_add_shape(body, _trunk.get_rid(), Transform3D(Basis.IDENTITY, tree.origin + Vector3.UP * 2.0))
		_bodies.append(body)
		_middles[body] = feet[0] if not feet.is_empty() else Vector3.ZERO
		StandingTrees.keep_body(key, body, feet)


## Simple trees on the slopes outside the playable square, for depth.
func _plant_outer_forest() -> void:
	if _spots != null:
		# Whoever comes on foot or from the air brings them along, see WorldStream.
		if not Journey.stream.is_away():
			var woods := StreamSquares.new(StreamShape.around(_spots.land.zero, _spots.land.land))
			woods.keep_out(Rect2(-Vector2.ONE * TerrainShape.HALF, Vector2.ONE * TerrainShape.SIZE))
			woods.plan_now(plans_at_once)
			_woods = woods
		return
	var groups: Dictionary = _recall_plan(&"outer", _plan_outer_forest)
	var material: ShaderMaterial = TreeKinds.material().duplicate()
	material.set_shader_parameter(&"draws_back", 0.0)
	TreeKinds.show_always(material, TreeKinds.Shape.TINY)
	for kind: String in groups:
		for key: Vector2i in groups[kind]:
			var origin := Vector3((key.x + 0.5) * 325.0, 100.0, (key.y + 0.5) * 325.0)
			var places: Array[Transform3D] = groups[kind][key]
			var slope: Node3D = Planting.make(TreeKinds.far(TreeKinds.tiny_group(kind)), places, _customs(kind, places), origin, material)
			slope.add_to_group(OUTER)
			add_child(slope)


func _plan_outer_forest() -> Dictionary:
	var noise: Image = NoiseTextures.soft_image()
	var groups: Dictionary = {spruce = {}, fir = {}, larch = {}, beech = {}, ash = {}}
	var count: int = int(outer_reach * 2.0 / outer_spacing)
	for iz: int in count:
		for ix: int in count:
			var x: float = (ix + _rng.randf()) * outer_spacing - outer_reach
			var z: float = (iz + _rng.randf()) * outer_spacing - outer_reach
			if maxf(absf(x), absf(z)) < TerrainShape.HALF:
				continue
			# Same patches as the forest colour in terrain.gdshader.
			var patches: float = noise.get_pixel(posmod(int(x * 0.0019 * NoiseTextures.SIZE), NoiseTextures.SIZE),
					posmod(int(z * 0.0019 * NoiseTextures.SIZE), NoiseTextures.SIZE)).r
			var y: float = _shape.compute_height(x, z)
			if not _shape.is_true_size() and (patches < 0.33 or y > 350.0 - patches * 60.0) or not _shape.outer_forest_at(x, z) or _shape.is_open_water(x, z, dry_shore):
				continue
			var key := Vector2i(floori(x / 325.0), floori(z / 325.0))
			var here := Vector3(x, y, z)
			if _stands.is_gap(here):
				continue
			var kind: String = _outer_kind(here)
			var planted: Dictionary = groups[kind]
			if not planted.has(key):
				planted[key] = [] as Array[Transform3D]
			var size: float = _rng.randf_range(1.1, 1.55) * _stands.size(here)
			(planted[key] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size * 1.25, size, size * 1.25)), Vector3(x, y - 1.0, z)))
	return groups


## Four kinds stand for all on the slopes outside, one for each simple shape.
func _outer_kind(at: Vector3) -> String:
	var dice: float = _stands.dice.randf()
	if _stands.is_leafy(at, _shape.leaf_wood_at(at.x, at.z, at.y)):
		return "ash" if dice < 0.22 else "beech"
	if _shape is TrueShape and _stands.dice.randf() < (_shape as TrueShape).larches * 0.85:
		return "larch"
	return "fir" if _shape.sea_height(at.y) < PlantBook.of(&"fir").high and dice < 0.35 else "spruce"
