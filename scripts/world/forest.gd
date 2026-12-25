extends Node3D
## Places trees in square cells, one MultiMesh per kind and cell. Everything
## that grows below them is in undergrowth.gd.

@export_group("Trees")
@export var tree_spacing: float = 5.2
@export var cell_size: float = 64.0
## Detailed trees up to here, simple ones beyond.
@export var detail_distance: float = 85.0
## Beyond this a tree is only a few spots of leaves.
@export var tiny_distance: float = 230.0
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

const PLACEMENT_SEED: int = 77
## No single trees in front of a famous view: from, towards, width per metre.
const OPEN_VIEWS: Dictionary = {&"lucerne": [Vector2(-452, 262), Vector2(-110, -30), 0.42]}
## Above this young growth at the edge is spruce, metres above the sea.
const YOUNG_LEAVES_UP_TO: float = 1300.0
## Each kind gathers in its own parts of the wood: least and most compared with the average.
const GATHERING := Vector2(0.15, 2.0)
## On the big map single trees stand so far above the line of the woods.
const ABOVE_THE_LINE: float = 15.0
## The same in the stands of a wood.
const STAND_GATHERING := Vector2(0.05, 2.8)
## The map of broad-leaved trees: pixels per side, one every 8 metres.
const LEAF_MAP_SIZE: int = 128

## Where leaves lie and fall in autumn, 0-1.
var leaf_map: ImageTexture

var _shape: TerrainShape
var _noise: Image = NoiseTextures.soft_image()
var _trees: Array[PlantBook.Species] = []
var _stands: ForestStands
var _rng := RandomNumberGenerator.new()
var _trunk := CapsuleShape3D.new()
var _bodies: Array[RID] = []
## Bodies that are not solid yet, the nearest last, and the middle of each.
var _waiting: Array[RID] = []
var _middles: Dictionary[RID, Vector3] = {}
var _is_sorted: bool = false
var _detailed: Array[MultiMeshInstance3D] = []
var _simple: Array[MultiMeshInstance3D] = []
var _leaf_image: Image = Image.create_empty(LEAF_MAP_SIZE, LEAF_MAP_SIZE, false, Image.FORMAT_L8)


func _ready() -> void:
	var was_ahead: bool = Ahead.finish(self)
	_waiting = _bodies.duplicate()
	if not was_ahead:
		while not _waiting.is_empty():
			_make_solid()
	set_process(not _waiting.is_empty())
	add_to_group(Hit.GROUP)
	FirstBlow.prepare(self)
	LandTraces.bring_back.call_deferred(self)


## Trunk after trunk becomes solid, those near the player first.
func _process(_delta: float) -> void:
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
	_rng.seed = PLACEMENT_SEED
	_trees = PlantBook.trees(WorldTime.year)
	_stands = ForestStands.new(PLACEMENT_SEED)
	_trunk.radius = TreeKinds.TRUNK_RADIUS
	_trunk.height = 5.0
	DeadWoodPlan.standing.clear()
	StandingTrees.forget()
	_plant_forest()
	_plant_outer_forest()
	leaf_map = ImageTexture.create_from_image(_leaf_image)
	add_child(DeadWood.new())
	add_child(Undergrowth.new(_leaf_image))
	add_child(FallingLeaves.new(leaf_map))
	Ahead.listen(Quality.changed, _apply_quality)
	_apply_quality()
	# The first blow must not wait for the graphics card.
	for kind: String in StandingTrees.all_kinds():
		TreeKinds.near_arrays(kind)


func _apply_quality() -> void:
	var border: float = minf(detail_distance, Quality.values.tree_detail)
	for instance: MultiMeshInstance3D in _detailed:
		instance.visibility_range_end = border
	for instance: MultiMeshInstance3D in _simple:
		instance.visibility_range_begin = border


func _exit_tree() -> void:
	for body: RID in _bodies:
		PhysicsServer3D.free_rid(body)
	_bodies.clear()
	StandingTrees.forget()
	TreeKinds.forget()
	DrawnGround.forget()


## Which tree stands where is kept on disk like the land; what is drawn from it is made anew.
func _plant_forest() -> void:
	var plan: Dictionary = _recall_plan(&"trees", _plan_forest)
	_build_cells(plan)
	_build_trunk_collision(plan)


## The plan and how the dice lie after it, so that everything that follows falls the same way.
func _recall_plan(part: StringName, make: Callable) -> Dictionary:
	# Open squares can lie anywhere in the country: they would fill the disk.
	var is_kept: bool = not _shape is OpenShape
	var throw: Callable = func() -> Array: return [make.call(), _rng.state, _stands.dice.state]
	var found: Array
	if is_kept:
		var store: LandStore = LandStore.open(["forest " + part, TerrainShape.place, WorldTime.year, TerrainShape.SIZE])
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
	var highest: float = (_shape as TrueShape).tree_line + ABOVE_THE_LINE if _shape is TrueShape else TerrainShape.TREE_LINE + 12.0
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
			if _shape.is_wet(x, z, 0.5) or not _shape.is_free(x, z, 5.0) or RockField.shared().stands_at(x, z, 0.45):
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
				kind = _kind_of_stand(here, forest, kind)
				size *= _stands.size(here)
			# In a gap nothing is planted, but the dice roll on as if.
			_add_tree(cells if not gap else {}, kind, here, size)
			if forest > 0.10 and forest < 0.62 and _rng.randf() < edge_growth:
				_add_young_growth(cells, x, z, y)
			if not leafy and _rng.randf() < sapling_share:
				var sx: float = clampf(x + _rng.randf_range(-3.5, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
				var sz: float = clampf(z + _rng.randf_range(-3.5, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
				if _shape.is_free(sx, sz, 1.5) and not _shape.is_wet(sx, sz, 0.3) and not RockField.shared().stands_at(sx, sz, 0.15):
					_add_tree(cells, "young", Vector3(sx, _shape.height_at(sx, sz), sz), _rng.randf_range(0.07, 0.24))
	for one: Array in _shape.planted_trees():
		var at: Vector2 = one[1]
		_add_tree(cells, one[0], Vector3(at.x, _shape.height_at(at.x, at.y), at.y), one[2])
	return cells


## Light reaches the edge of the forest: young trees crowd there.
func _add_young_growth(cells: Dictionary, x: float, z: float, y: float) -> void:
	for i: int in _rng.randi_range(1, 3):
		var sx: float = clampf(x + _rng.randfn(0.0, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
		var sz: float = clampf(z + _rng.randfn(0.0, 3.5), 1.0 - TerrainShape.HALF, TerrainShape.HALF - 1.0)
		if not _shape.is_free(sx, sz, 2.5) or _shape.is_wet(sx, sz, 0.4) or RockField.shared().stands_at(sx, sz, 0.25):
			continue
		var kind: String = "young" if _shape.sea_height(y) > YOUNG_LEAVES_UP_TO or _rng.randf() < 0.35 else (["birch", "beech", "maple"] as Array[String])[_rng.randi() % 3]
		_add_tree(cells, kind, Vector3(sx, _shape.height_at(sx, sz), sz), _rng.randf_range(0.12, 0.34) if kind == "young" else _rng.randf_range(0.28, 0.52))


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


## Which tree: the kinds of data/plants.json by height and place, and each
## more often in its own parts of the wood. Empty = none can live here.
func _choose_kind(at: Vector3, forest: float, shore: bool, by_house: bool) -> String:
	if by_house:
		var dice: float = _rng.randf()
		return "cherry" if dice < 0.42 else ("apple" if dice < 0.78 else "pear")
	var sea: float = _shape.sea_height(at.y)
	if shore:
		return _pick_tree(at, sea, PlantBook.SHORE, true)
	var open: int = PlantBook.EDGE | PlantBook.MEADOW | PlantBook.PASTURE
	var kind: String = ""
	if _rng.randf() < _shape.leaf_wood_at(at.x, at.z, at.y) * (1.0 if forest > 0.3 else 1.5):
		kind = _pick_tree(at, sea, PlantBook.LEAF_FOREST if forest > 0.5 else open, true)
	if kind == "":
		kind = _pick_tree(at, sea, PlantBook.NEEDLE_FOREST, false)
	# In the dark of the wood the lower boughs have died.
	return "forest_spruce" if kind == "spruce" and forest > 0.75 and _rng.randf() < 0.85 else kind


## Which tree stands in a wood here: the same table, but whole stands together.
func _kind_of_stand(at: Vector3, forest: float, usual: String) -> String:
	var sea: float = _shape.sea_height(at.y)
	var kind: String = ""
	if _stands.is_leafy(at, _shape.leaf_wood_at(at.x, at.z, at.y)):
		kind = _pick_tree(at, sea, PlantBook.LEAF_FOREST, true, _stands.dice.randf())
	if kind == "":
		kind = _pick_tree(at, sea, PlantBook.NEEDLE_FOREST, false, _stands.dice.randf())
	if kind == "":
		return usual
	return "forest_spruce" if kind == "spruce" and forest > 0.75 and _stands.dice.randf() < 0.85 else kind


## dice: 0 to 1 for a tree in a stand; below 0 = roll here. That first choice also
## decides how the dice roll on: keep it as it is, or every tree moves.
func _pick_tree(at: Vector3, sea: float, places: int, leafy: bool, dice: float = -1.0) -> String:
	var shares := PackedFloat32Array()
	var sum: float = 0.0
	var inner: bool = _shape.is_inner_alps(at.x, at.z)
	var stand: bool = dice >= 0.0
	var gathering: Vector2 = STAND_GATHERING if stand else GATHERING
	for i: int in _trees.size():
		var tree: PlantBook.Species = _trees[i]
		var share: float = 0.0
		if tree.places & places and TreeKinds.is_leafy(tree.id) == leafy and (inner or not tree.inner_alps):
			var here: float = _noise.get_pixel(posmod(int(at.x * 0.9 + i * 71.0), NoiseTextures.SIZE), posmod(int(at.z * 0.9 + i * 37.0), NoiseTextures.SIZE)).r
			share = tree.common * tree.at_height(sea) * lerpf(gathering.x, gathering.y, smoothstep(0.42, 0.60, here))
			if stand and tree.id == "fir":
				share *= _stands.firs(_shape.normal_at(at.x, at.z))
		shares.append(share)
		sum += share
	if sum <= 0.0:
		return ""
	dice = (dice if dice >= 0.0 else _rng.randf()) * sum
	for i: int in shares.size():
		dice -= shares[i]
		if dice < 0.0 and shares[i] > 0.0:
			return _trees[i].id
	return ""


func _add_tree(cells: Dictionary, kind: String, point: Vector3, size: float) -> void:
	var key := Vector2i(floori(point.x / cell_size), floori(point.z / cell_size))
	if not cells.has(key):
		cells[key] = {}
	if not cells[key].has(kind):
		cells[key][kind] = [] as Array[Transform3D]
	var lean: float = 0.03 if not TreeKinds.is_leafy(kind) else 0.06
	# Now and then storm or slope has pushed one over.
	if _rng.randf() < 0.07:
		lean *= 3.2
	var tilt := Basis.from_euler(Vector3(_rng.randf_range(-lean, lean), _rng.randf() * TAU, _rng.randf_range(-lean, lean)))
	var wide: float = size * _rng.randf_range(0.88, 1.14)
	(cells[key][kind] as Array[Transform3D]).append(Transform3D(tilt * Basis.from_scale(Vector3(wide, size * _rng.randf_range(0.9, 1.15), wide)), point))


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
		var detailed: Array[MultiMeshInstance3D] = []
		StandingTrees.keep(key, cell_size, cells[key])
		for kind: String in cells[key]:
			var places: Array[Transform3D] = cells[key][kind]
			var customs: Array[Color] = _customs(kind, places)
			detailed.append(Planting.make(TreeKinds.near(kind), places, customs, origin, material))
			StandingTrees.keep_customs(key, kind, customs)
			StandingTrees.keep_drawn(key, detailed[-1], places, customs)
			for place: Transform3D in places:
				bounds = bounds.expand(Vector3(0.0, place.origin.y - origin.y - 1.0, 0.0)).expand(Vector3(0.0, place.origin.y - origin.y + 20.0, 0.0))
			if kind == "young":
				continue
			var group_of: String = TreeKinds.KINDS[kind][0]
			var shadow_of: String = TreeKinds.shadow_group(kind)
			var tiny_of: String = TreeKinds.tiny_group(kind)
			if not tiny_places.has(tiny_of):
				tiny_places[tiny_of] = [] as Array[Transform3D]
				tiny_customs[tiny_of] = [] as Array[Color]
			for i: int in places.size():
				(far_places[group_of] as Array[Transform3D]).append(places[i].scaled_local(TreeKinds.far_scale(kind)))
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
				simple.visibility_range_end = tiny_distance
				_show_cell(simple, bounds)
				_simple.append(simple)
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
			tiny.visibility_range_begin = tiny_distance
			_show_cell(tiny, bounds)
			StandingTrees.keep_drawn(key, tiny, tiny_places[group], tiny_customs[group])
			var block := Vector3i(floori(key.x / float(block_cells)), floori(key.y / float(block_cells)), TreeKinds.FAR.find(group))
			if not blocks.has(block):
				blocks[block] = {places = [] as Array[Transform3D], customs = [] as Array[Color], cells = [] as Array[MultiMeshInstance3D], bounds = AABB(origin + bounds.position, bounds.size)}
			var gathered: Dictionary = blocks[block]
			(gathered.places as Array[Transform3D]).append_array(tiny_places[group])
			(gathered.customs as Array[Color]).append_array(tiny_customs[group])
			(gathered.cells as Array[MultiMeshInstance3D]).append(tiny)
			gathered.bounds = (gathered.bounds as AABB).merge(AABB(origin + bounds.position, bounds.size))
		for instance: MultiMeshInstance3D in detailed:
			_show_cell(instance, bounds)
			_detailed.append(instance)
	_show_blocks(blocks, material)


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
	for place: Transform3D in places:
		var custom: Color = TreeKinds.custom(kind, _rng)
		# The stand decides the tone, the single tree differs only a little.
		custom.r = lerpf(1.0, custom.r, 0.6) * _stands.tone(place.origin)
		customs.append(custom)
	return customs


## Leaves lie under the crown and a little around it.
func _mark_leaves(at: Vector3, size: float) -> void:
	var p: Vector2 = (Vector2(at.x, at.z) / TerrainShape.SIZE + Vector2.ONE * 0.5) * LEAF_MAP_SIZE - Vector2.ONE * 0.5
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
				DeadWoodPlan.add_standing(tree.origin)
				feet.append(tree.origin)
				PhysicsServer3D.body_add_shape(body, _trunk.get_rid(), Transform3D(Basis.IDENTITY, tree.origin + Vector3.UP * 2.0))
		_bodies.append(body)
		_middles[body] = feet[0] if not feet.is_empty() else Vector3.ZERO
		StandingTrees.keep_body(key, body, feet)


## Simple trees on the slopes outside the playable square, for depth.
func _plant_outer_forest() -> void:
	var groups: Dictionary = _recall_plan(&"outer", _plan_outer_forest)
	var material: ShaderMaterial = TreeKinds.material().duplicate()
	material.set_shader_parameter(&"dissolve_distance", 0.0)
	for kind: String in groups:
		for key: Vector2i in groups[kind]:
			var origin := Vector3((key.x + 0.5) * 325.0, 100.0, (key.y + 0.5) * 325.0)
			var places: Array[Transform3D] = groups[kind][key]
			add_child(Planting.make(TreeKinds.far(TreeKinds.tiny_group(kind)), places, _customs(kind, places), origin, material))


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
			if not _shape.is_true_size() and (patches < 0.33 or y > 350.0 - patches * 60.0) or not _shape.outer_forest_at(x, z):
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
