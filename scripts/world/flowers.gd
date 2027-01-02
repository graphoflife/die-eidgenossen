extends PlantCells
## Wild flowers and herbs in drifts, from the lake to the summit, each at its
## true height, on its ground and in its season: see plant_book.gd.

## Tries per cell; most fall on ground where nothing grows.
@export var tries_per_cell: int = 105
## So many blossoms per cell and kind are remembered for butterflies and bees.
@export var remembered: int = 3

## Blossoms in the planted cells, in world space: cell number -> places.
var blossoms: Dictionary[int, PackedVector3Array] = {}
## The same for every kind, whatever the season: cell number -> list of places.
var _heads: Dictionary[int, Array] = {}
## The same while the cell still waits, by cell; written on the other thread.
var _heads_of: Array[Array] = []

## Kinds that look alike or differ by season may share one species. species: data/plants.json, says where and
## when. The look: see flower_meshes.gd, or shape: high_flowers.gd. later = months after the flowers, fruit = shown
## in the time of its fruit, all_year = as long as there are leaves. group = plants per try. insects = do they visit it?
const KINDS: Array[Dictionary] = [
	# Hay meadows and pastures.
	{species = &"dandelion", head = FlowerMeshes.DANDELION, petal = Color(0.480, 0.345, 0.006), size = 0.044, stalk = 0.19, cup = -0.12, stalks = 2, leaf = FlowerMeshes.JAGGED_LEAF, leaves = 6, leaf_size = 0.17, group = 17, insects = true},
	{species = &"dandelion", head = FlowerMeshes.CLOCK, petal = Color(0.50, 0.50, 0.48), size = 0.056, stalk = 0.27, cup = -0.45, stalks = 1, leaf = FlowerMeshes.JAGGED_LEAF, leaves = 5, leaf_size = 0.16, group = 5, later = 0.7},
	{species = &"daisy", head = FlowerMeshes.DAISY, petal = Color(0.50, 0.50, 0.49), size = 0.027, stalk = 0.10, cup = 0.22, stalks = 4, leaf = FlowerMeshes.BROAD_LEAF, leaves = 5, leaf_size = 0.05, group = 11, insects = true},
	{species = &"oxeye_daisy", head = FlowerMeshes.DAISY, petal = Color(0.51, 0.51, 0.50), size = 0.050, stalk = 0.50, cup = -0.22, stalks = 3, leaf = FlowerMeshes.JAGGED_LEAF, leaves = 3, leaf_size = 0.13, leaf_rise = 1.6, group = 11, insects = true},
	{species = &"cuckooflower", head = FlowerMeshes.FOUR_PETALS, petal = Color(0.40, 0.235, 0.49), size = 0.021, stalk = 0.33, cup = 0.25, heads = 6, stalks = 2, group = 15, insects = true},
	{species = &"forget_me_not", head = FlowerMeshes.FORGET_ME_NOT, petal = Color(0.120, 0.250, 0.62), size = 0.013, stalk = 0.18, cup = 0.05, heads = 8, stalks = 3, leaf = FlowerMeshes.BROAD_LEAF, leaves = 5, leaf_size = 0.07, leaf_rise = 1.0, group = 12, insects = true},
	{species = &"cowslip", head = FlowerMeshes.FIVE_PETALS, petal = Color(0.49, 0.38, 0.030), size = 0.019, stalk = 0.20, cup = 0.9, heads = 7, stalks = 1, leaf = FlowerMeshes.BROAD_LEAF, leaves = 5, leaf_size = 0.11, group = 8, insects = true},
	{species = &"oxlip", head = FlowerMeshes.FIVE_PETALS, petal = Color(0.53, 0.48, 0.150), size = 0.023, stalk = 0.17, cup = 0.45, heads = 7, stalks = 1, leaf = FlowerMeshes.BROAD_LEAF, leaves = 6, leaf_size = 0.12, group = 7, insects = true},
	{species = &"buttercup", head = FlowerMeshes.FIVE_PETALS, petal = Color(0.50, 0.37, 0.004), size = 0.027, stalk = 0.46, cup = 0.45, heads = 3, stalks = 2, leaf = FlowerMeshes.JAGGED_LEAF, leaves = 3, leaf_size = 0.10, leaf_rise = 1.2, group = 13, insects = true},
	{species = &"red_clover", head = FlowerMeshes.CLOVER_HEAD, petal = Color(0.42, 0.075, 0.230), size = 0.036, stalk = 0.24, cup = 0.0, side_view = true, stalks = 4, leaf = FlowerMeshes.CLOVER_LEAF, leaves = 9, leaf_size = 0.040, group = 10, insects = true},
	{species = &"meadow_sage", head = FlowerMeshes.PLUME, petal = Color(0.125, 0.072, 0.36), size = 0.10, stalk = 0.47, cup = 0.0, spike = true, stalks = 2, leaf = FlowerMeshes.BROAD_LEAF, leaves = 4, leaf_size = 0.10, group = 8, insects = true},
	{species = &"cow_parsley", head = FlowerMeshes.UMBEL, petal = Color(0.44, 0.45, 0.40), size = 0.13, stalk = 0.66, cup = 0.0, side_view = true, heads = 3, stalks = 2, leaf = FlowerMeshes.FERN, leaves = 3, leaf_size = 0.26, leaf_rise = 1.1, group = 6, insects = true},
	{species = &"sorrel", head = FlowerMeshes.PLUME, petal = Color(0.118, 0.062, 0.034), size = 0.062, stalk = 0.52, cup = 0.0, spike = true, stalks = 2, leaf = FlowerMeshes.BROAD_LEAF, leaves = 3, leaf_size = 0.09, leaf_rise = 1.0, group = 7},
	{species = &"white_clover", stalks = 0, leaf = FlowerMeshes.CLOVER_LEAF, leaves = 16, leaf_size = 0.034, group = 10, all_year = true},
	{species = &"plantain", head = FlowerMeshes.PLUME, petal = Color(0.120, 0.090, 0.050), size = 0.045, stalk = 0.26, cup = 0.0, spike = true, stalks = 2, leaf = FlowerMeshes.BROAD_LEAF, leaves = 6, leaf_size = 0.13, group = 4, all_year = true},
	{species = &"orchid_male", head = FlowerMeshes.ORCHID, petal = Color(0.330, 0.050, 0.300), size = 0.075, stalk = 0.27, cup = 0.0, side_view = true, stalks = 1, leaf = FlowerMeshes.BROAD_LEAF, leaves = 5, leaf_size = 0.10, group = 5, insects = true},
	{species = &"meadow_saffron", head = FlowerMeshes.SIX_PETALS, petal = Color(0.42, 0.20, 0.47), size = 0.058, stalk = 0.095, cup = 0.85, stalks = 2, group = 9, insects = true},
	# Damp ground, springs, still water.
	{species = &"marsh_marigold", head = FlowerMeshes.FIVE_PETALS, petal = Color(0.50, 0.32, 0.004), size = 0.042, stalk = 0.27, cup = 0.40, heads = 2, stalks = 3, leaf = FlowerMeshes.BROAD_LEAF, leaves = 8, leaf_size = 0.13, leaf_rise = 0.9, group = 9, insects = true},
	{species = &"globeflower", shape = &"globe", group = 8, insects = true},
	{species = &"marsh_orchid", head = FlowerMeshes.ORCHID, petal = Color(0.400, 0.070, 0.260), size = 0.085, stalk = 0.24, cup = 0.0, side_view = true, stalks = 1, leaf = FlowerMeshes.BROAD_LEAF, leaves = 5, leaf_size = 0.13, leaf_rise = 1.0, group = 7, insects = true},
	{species = &"cotton_grass", shape = &"wool", group = 12},
	{species = &"marsh_thistle", head = FlowerMeshes.CLOVER_HEAD, petal = Color(0.330, 0.070, 0.300), size = 0.030, stalk = 0.85, cup = 0.0, side_view = true, heads = 4, stalks = 1, leaf = FlowerMeshes.JAGGED_LEAF, leaves = 7, leaf_size = 0.22, leaf_rise = 0.9, group = 3, insects = true},
	{species = &"water_lily", shape = &"water_lily", group = 5, insects = true},
	# Alps and dwarf shrubs.
	{species = &"spiny_thistle", head = FlowerMeshes.CLOVER_HEAD, petal = Color(0.420, 0.420, 0.230), size = 0.050, stalk = 0.32, cup = 0.0, side_view = true, heads = 3, stalks = 1, leaf = FlowerMeshes.JAGGED_LEAF, leaves = 11, leaf_size = 0.24, leaf_rise = 1.2, group = 3, insects = true},
	{species = &"silver_thistle", head = FlowerMeshes.DAISY, petal = Color(0.50, 0.49, 0.44), size = 0.095, stalk = 0.030, cup = 0.10, stalks = 1, leaf = FlowerMeshes.JAGGED_LEAF, leaves = 11, leaf_size = 0.13, leaf_rise = 0.10, group = 2, insects = true},
	{species = &"arnica", head = FlowerMeshes.DAISY, petal = Color(0.520, 0.300, 0.004), size = 0.066, stalk = 0.36, cup = -0.12, stalks = 2, leaf = FlowerMeshes.BROAD_LEAF, leaves = 5, leaf_size = 0.12, group = 7, insects = true},
	{species = &"crocus", head = FlowerMeshes.SIX_PETALS, petal = Color(0.44, 0.40, 0.52), size = 0.042, stalk = 0.065, cup = 1.15, stalks = 3, group = 12, insects = true},
	{species = &"soldanella", shape = &"soldanella", group = 15, insects = true},
	{species = &"gentian_koch", shape = &"trumpet_koch", group = 6, insects = true},
	{species = &"gentian_yellow", shape = &"yellow_gentian", group = 3, insects = true},
	{species = &"vanilla_orchid", head = FlowerMeshes.ORCHID, petal = Color(0.150, 0.014, 0.030), size = 0.030, stalk = 0.145, cup = 0.0, side_view = true, stalks = 1, leaf = FlowerMeshes.BROAD_LEAF, leaves = 6, leaf_size = 0.07, leaf_rise = 1.8, group = 4, insects = true},
	# Sunny limestone, ledges and scree.
	{species = &"edelweiss", shape = &"edelweiss", group = 5, insects = true},
	{species = &"gentian_spring", head = FlowerMeshes.STAR, petal = Color(0.030, 0.085, 0.60), size = 0.024, stalk = 0.055, cup = 0.10, stalks = 6, leaf = FlowerMeshes.BROAD_LEAF, leaves = 7, leaf_size = 0.025, group = 9, insects = true},
	{species = &"gentian_clusius", shape = &"trumpet_clusius", group = 6, insects = true},
	{species = &"alpine_aster", head = FlowerMeshes.DAISY, petal = Color(0.250, 0.160, 0.460), size = 0.042, stalk = 0.105, cup = 0.02, stalks = 4, leaf = FlowerMeshes.BROAD_LEAF, leaves = 8, leaf_size = 0.05, group = 7, insects = true},
	{species = &"mountain_avens", shape = &"avens", group = 6, insects = true, hugs = true},
	{species = &"mountain_avens", head = FlowerMeshes.CLOCK, petal = Color(0.40, 0.39, 0.35), size = 0.034, stalk = 0.085, cup = 0.5, stalks = 4, leaf = FlowerMeshes.BROAD_LEAF, leaves = 14, leaf_size = 0.030, group = 5, fruit = true},
	{species = &"pasque_flower", head = FlowerMeshes.SIX_PETALS, petal = Color(0.53, 0.53, 0.50), size = 0.056, stalk = 0.20, cup = 0.40, stalks = 3, leaf = FlowerMeshes.FERN, leaves = 6, leaf_size = 0.13, leaf_rise = 0.9, group = 6, insects = true},
	{species = &"pasque_flower", head = FlowerMeshes.CLOCK, petal = Color(0.36, 0.33, 0.26), size = 0.060, stalk = 0.27, cup = -0.45, stalks = 3, leaf = FlowerMeshes.FERN, leaves = 6, leaf_size = 0.15, leaf_rise = 0.8, group = 6, fruit = true},
	{species = &"moss_campion", shape = &"cushion", group = 4, insects = true, hugs = true},
	{species = &"auricula", head = FlowerMeshes.FIVE_PETALS, petal = Color(0.53, 0.42, 0.012), size = 0.022, stalk = 0.105, cup = 0.40, heads = 6, stalks = 1, leaf = FlowerMeshes.BROAD_LEAF, leaves = 7, leaf_size = 0.075, leaf_rise = 0.6, group = 6, insects = true},
	{species = &"alpine_poppy", head = FlowerMeshes.FIVE_PETALS, petal = Color(0.54, 0.54, 0.50), size = 0.040, stalk = 0.115, cup = 0.55, stalks = 4, leaf = FlowerMeshes.FERN, leaves = 9, leaf_size = 0.05, group = 3, insects = true},
	{species = &"alpine_toadflax", head = FlowerMeshes.CLOVER_HEAD, petal = Color(0.210, 0.105, 0.430), size = 0.032, stalk = 0.065, cup = 0.0, side_view = true, stalks = 6, leaf = FlowerMeshes.BROAD_LEAF, leaves = 12, leaf_size = 0.030, group = 4, insects = true},
	{species = &"fairy_bellflower", head = FlowerMeshes.FRINGED_BELL, petal = Color(0.190, 0.200, 0.560), size = 0.022, stalk = 0.095, cup = 0.0, hanging = true, stalks = 7, leaf = FlowerMeshes.BROAD_LEAF, leaves = 9, leaf_size = 0.022, group = 6, insects = true},
]
const ALL_YEAR := Vector4(1.0, 1.0, 0.8, 0.0)
## A drift of the same flower begins where the soft noise is above this.
const IN_RUBBLE: float = 0.35   ## of the tries that would find a place in a meadow
const DRIFT_FROM: float = 0.47
## Lilies float this far above the water.
const AFLOAT: float = 0.015
## Half the width of a mat of flowers, metres.
const MAT: float = 0.15

var _species: Array[PlantBook.Species] = []


func _init() -> void:
	reach = 42.0
	low_reach = 0.5
	# Small cells: fewer flowers are worked out that nobody sees.
	cell_size = 16.0


func build_ahead() -> void:
	if PlantStyle.painted():
		tries_per_cell = maxi(tries_per_cell, PlantStyle.FLOWERS)
	super()


func _make_meshes() -> Array[ArrayMesh]:
	_material.set_shader_parameter(&"draws_back", 0.0)
	_material.set_shader_parameter(&"tree_height", 3.0)
	_material.set_shader_parameter(&"grow_with_distance", 1.1)
	_heads_of.resize(_row * _row)
	var meshes: Array[ArrayMesh] = []
	for kind: Dictionary in KINDS:
		_species.append(PlantBook.of(kind.species))
		meshes.append(HighFlowers.make(kind.shape) if kind.has("shape") else FlowerMeshes.build(kind, 900 + meshes.size()))
	return meshes


## Flowers open later higher up.
func _year_of(kind: int, height: float) -> Vector4:
	if KINDS[kind].has("all_year"):
		return ALL_YEAR
	return _species[kind].year_at(_shape.sea_height(height), KINDS[kind].get("later", 0.0), KINDS[kind].has("fruit"))


func _fill_cell(from: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	# Only what can grow at this height, or every try would ask all kinds.
	var low: float = INF
	var high: float = -INF
	for i: int in 9:
		@warning_ignore("integer_division")
		var corner: Vector2 = from + Vector2(i % 3, i / 3) * cell_size * 0.5
		var sea: float = _shape.sea_height(_shape.height_at(corner.x, corner.y))
		low = minf(low, sea)
		high = maxf(high, sea)
	var able := PackedInt32Array()
	for kind: int in KINDS.size():
		if _species[kind].low < high + 10.0 and _species[kind].high > low - 10.0:
			able.append(kind)
	var spot := PlantSpot.new(_shape, _noise)
	for i: int in tries_per_cell:
		_try(from + Vector2(rng.randf(), rng.randf()) * cell_size, able, spot, rng, into)


func _prepare(cell: int, found: Array) -> void:
	super(cell, found)
	var by_kind: Array[PackedVector3Array] = []
	for kind: int in _meshes.size():
		var heads := PackedVector3Array()
		var places: Array[Transform3D] = found[kind][0]
		if KINDS[kind].has("insects"):
			var top := Vector3(0, _meshes[kind].get_aabb().end.y, 0)
			var step: int = maxi(ceili(float(places.size()) / remembered), 1)
			for i: int in range(0, places.size(), step):
				heads.append(places[i] * top)
		by_kind.append(heads)
	_heads_of[cell] = by_kind


func _begin_cell(cell: int) -> void:
	_heads[cell] = _heads_of[cell]
	_heads_of[cell] = []
	_remember(cell)


func _follow_season() -> void:
	super()
	for cell: int in _heads:
		_remember(cell)


## Nearest planted flower of a species that shows now, in world space, or INF.
## Only cells near the camera are planted. For pictures and for quests.
func nearest(species: StringName, to: Vector3) -> Vector3:
	var best := Vector3.INF
	for kind: int in _planted:
		if KINDS[kind].species != species:
			continue
		for instance: MultiMeshInstance3D in _planted[kind]:
			for i: int in instance.multimesh.visible_instance_count:
				var at: Vector3 = instance.position + instance.multimesh.get_instance_transform(i).origin
				if at.distance_squared_to(to) < best.distance_squared_to(to):
					best = at
	return best


## Insects only find what is in flower now.
func _remember(cell: int) -> void:
	var found := PackedVector3Array()
	var height: float = _middle(cell).y
	for kind: int in KINDS.size():
		var heads: PackedVector3Array = _heads[cell][kind]
		found.append_array(heads.slice(0, ceili(heads.size() * _share_of(_year_of(kind, height)))))
	if found.is_empty():
		blossoms.erase(cell)
	else:
		blossoms[cell] = found


## Each kind grows in its own drifts.
func _try(at: Vector2, able: PackedInt32Array, spot: PlantSpot, rng: RandomNumberGenerator, found: Array) -> void:
	if able.is_empty() or _shape.trodden_distance(at.x, at.y) < 2.4 or RockField.of(_shape).stands_at(at.x, at.y):
		return
	var bare: bool = _shape.bare_at(at.x, at.y) > 0.4
	# In rubble and in the cracks of rock only a few hold on.
	if bare and (rng.randf() > IN_RUBBLE or _shape.mapped_kind(at.x, at.y) < 0):
		return
	spot.look(at)
	if bare and not spot.places & (PlantBook.SCREE | PlantBook.LEDGE):
		return
	if spot.forest > 0.35 or spot.places == 0 or spot.snow > 0.0 or (spot.water_depth <= 0.0 and _shape.is_wet(at.x, at.y, 0.2)):
		return
	var first: int = rng.randi() % able.size()
	for step: int in able.size():
		var k: int = able[(first + step) % able.size()]
		var species: PlantBook.Species = _species[k]
		if not species.suits(spot) or rng.randf() > species.common * species.at_height(spot.sea):
			continue
		var drift: Vector2 = (at + _drift_zero()) * 2.3
		if _noise_at(drift.x + k * 53.0, drift.y + k * 91.0) > DRIFT_FROM + rng.randf() * 0.12:
			_plant_group(k, spot, rng, found)
			return


## Which way the ground looks. Mats (hugs) lie along it, all others stand upright.
func _ground_faces(p: Vector2) -> Vector3:
	return Vector3(_shape.height_at(p.x - MAT, p.y) - _shape.height_at(p.x + MAT, p.y), MAT * 2.0,
			_shape.height_at(p.x, p.y - MAT) - _shape.height_at(p.x, p.y + MAT)).normalized()


## A small group instead of a single flower.
func _plant_group(k: int, spot: PlantSpot, rng: RandomNumberGenerator, found: Array) -> void:
	var group: int = KINDS[k].group
	var afloat: bool = _species[k].places & PlantBook.WATER != 0
	for i: int in rng.randi_range(ceili(group * 0.4), group):
		var p: Vector2 = spot.at + Vector2(rng.randfn(), rng.randfn()) * (1.3 if afloat else 0.62)
		var y: float = _shape.height_at(p.x, p.y)
		if afloat:
			if _shape.water_depth_at(p.x, p.y) < 0.4:
				continue
			y = _shape.water_level_at(p.x, p.y) + AFLOAT
		elif _shape.is_wet(p.x, p.y, 0.05) or _shape.water_depth_at(p.x, p.y) > 0.1:
			continue
		var turn := Basis(Vector3.UP, rng.randf() * TAU) if afloat else Basis.from_euler(Vector3(rng.randfn(0.0, 0.14), rng.randf() * TAU, rng.randfn(0.0, 0.14)))
		if KINDS[k].has("hugs"):
			turn = Basis(Quaternion(Vector3.UP, _ground_faces(p))) * Basis(Vector3.UP, rng.randf() * TAU)
		_add(found, k, Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.80, 1.35)), Vector3(p.x, y, p.y)),
				Color(rng.randf_range(0.85, 1.12), rng.randf_range(0.92, 1.08), rng.randf(), 0.0))
