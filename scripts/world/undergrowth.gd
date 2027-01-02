class_name Undergrowth
extends PlantCells
## What grows below and between the trees: ferns, wild garlic, anemones,
## liverleaf, bilberries, brambles, mushrooms and moss, more of it around dead
## wood; twigs, cones and fallen leaves; hazel at the edge, nettles behind the
## barns, rushes on wet ground; mountain pine, juniper and alpine roses high up.
## What grows where: see plant_book.gd. Hidden on low quality.

## Average distance between two plants on the forest floor.
@export var spacing: float = 1.7

## Patches of fallen leaves per cell where broad-leaved trees stand closely.
@export var litter_per_cell: int = 720

enum {FERN, GARLIC, ANEMONE, LIVERLEAF, BILBERRY, BRAMBLE, MOREL, MOSS, TWIGS, CONES, RUSH, SEDGE, NETTLE, FLY_AGARIC, CHANTERELLE, CEP, LITTER,
	HAZEL, MOUNTAIN_PINE, JUNIPER, ALPINE_ROSE, ROSE_BLOOM, HAIRY_ROSE, HAIRY_BLOOM, GREEN_ALDER, STRAWBERRY, STRAWBERRIES, SLIPPER, KIND_COUNT}
## How many of its kind may stand around each plant, in the order above.
const MATES: Array[int] = [2, 6, 6, 5, 2, 1, 2, 1, 1, 2, 5, 4, 7, 2, 2, 1, 0, 0, 0, 1, 2, 0, 2, 0, 1, 6, 0, 3]
## How much of it there is in spring, summer, autumn and winter.
const YEARS: Array[Vector4] = [Vector4(1, 1, 1, 0.6), Vector4(1, 0.35, 0, 0), Vector4(1, 0, 0, 0), Vector4(1, 0, 0, 0), Vector4.ONE, Vector4.ONE, Vector4(1, 0, 0, 0),
	Vector4.ONE, Vector4.ONE, Vector4.ONE, Vector4.ONE, Vector4.ONE, Vector4(0.7, 1, 0.8, 0), Vector4(0, 0.1, 1, 0), Vector4(0, 0.5, 1, 0), Vector4(0, 0.2, 1, 0), Vector4(0.40, 0.10, 1, 0.5),
	Vector4.ONE, Vector4.ONE, Vector4.ONE, Vector4.ONE, Vector4(0, 1, 0, 0),
	Vector4.ONE, Vector4(0, 1, 0, 0), Vector4.ONE, Vector4(1, 1, 1, 0.4), Vector4(0, 1, 0, 0), Vector4(1, 0.4, 0, 0)]
## The number that tells the shader how the plant goes through the year:
## 1 fades, 2 turns rusty, 3 lies on the ground; the others in plant_seasons.gdshaderinc.
const SHADES: Array[int] = [2, 1, 1, 1, 11, 10, 0, 0, 13, 15, 1, 1, 1, 0, 0, 0, 3, 9, 0, 0, 0, 0, 0, 0, 3, 1, 0, 0]
## The kinds in data/plants.json, in the order above. Empty = fallen from trees.
const SPECIES: Array[StringName] = [&"fern", &"ramsons", &"wood_anemone", &"liverleaf", &"bilberry", &"bramble", &"morel", &"moss", &"", &"", &"rush", &"sedge", &"nettle", &"fly_agaric",
	&"chanterelle", &"cep", &"", &"hazel", &"mountain_pine", &"juniper", &"alpine_rose_rusty", &"alpine_rose_rusty", &"alpine_rose_hairy", &"alpine_rose_hairy", &"green_alder",
	&"wild_strawberry", &"wild_strawberry", &"ladys_slipper"]
## These hold on to steep rock.
const HIGH_UP: Array[int] = [MOUNTAIN_PINE, JUNIPER, HAIRY_ROSE]
## Here the flowers alone are a mesh of their own, so they follow the height.
const BLOOMS: Array[int] = [ROSE_BLOOM, HAIRY_BLOOM, SLIPPER]
## Leaves also gather between the crowns, not only right below them.
const LITTER_THICKNESS: float = 2.6
const STRAWBERRY_PLAN: Dictionary = {head = FlowerMeshes.FIVE_PETALS, petal = Color(0.53, 0.53, 0.51), size = 0.017, stalk = 0.085, cup = 0.15, heads = 2, stalks = 2,
	leaf = FlowerMeshes.CLOVER_LEAF, leaves = 9, leaf_size = 0.050}
## Nettles grow where cattle stood: this far around the barns, metres.
const NETTLES: Vector2 = Vector2(4.0, 11.0)


## Where broad-leaved trees stand, see forest.gd.
var _leaf_image: Image
var _species: Array[PlantBook.Species] = []


func _init(leaf_image: Image) -> void:
	reach = 44.0
	_leaf_image = leaf_image
	for id: StringName in SPECIES:
		_species.append(PlantBook.of(id) if id != &"" else null)


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	super()
	Ahead.listen(Quality.changed, _apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	visible = Quality.level != &"low"


func _make_meshes() -> Array[ArrayMesh]:
	_shadow_kinds = [HAZEL, MOUNTAIN_PINE, GREEN_ALDER]
	_years = YEARS
	return [
		UndergrowthMeshes.fern(),
		UndergrowthMeshes.flower_carpet(11, 5, 0.25),
		UndergrowthMeshes.flower_carpet(6, 9, 0.16),
		UndergrowthMeshes.flower_carpet(6, 8, 0.13, Color(0.20, 0.22, 0.78, 0.4)),
		UndergrowthMeshes.low_bush(15, 0.62, 0.36, 0.30),
		UndergrowthMeshes.low_bush(26, 1.15, 0.85, 0.55, 16),
		UndergrowthMeshes.morels(),
		UndergrowthMeshes.moss_cushion(),
		UndergrowthMeshes.fallen_twigs(),
		UndergrowthMeshes.cones(),
		UndergrowthMeshes.rush(),
		UndergrowthMeshes.sedge(),
		UndergrowthMeshes.nettle(),
		UndergrowthMeshes.fly_agaric(),
		UndergrowthMeshes.chanterelles(),
		UndergrowthMeshes.ceps(),
		UndergrowthMeshes.litter(),
		LeafTrees.near("hazel"),
		UndergrowthMeshes.mountain_pine(),
		UndergrowthMeshes.juniper(),
		UndergrowthMeshes.low_bush(17, 0.60, 0.48, 0.30),
		UndergrowthMeshes.alpine_rose_bloom(17, 0.60, 0.48, Color(0.42, 0.040, 0.105)),
		UndergrowthMeshes.low_bush(18, 0.52, 0.38, 0.26),
		UndergrowthMeshes.alpine_rose_bloom(18, 0.52, 0.38, Color(0.500, 0.110, 0.230)),
		LeafTrees.near("hazel"),
		FlowerMeshes.build(STRAWBERRY_PLAN, 940),
		HighFlowers.make(&"strawberries"),
		HighFlowers.make(&"slipper"),
	]


## Bushes stand all year; their flowers open later higher up.
func _year_of(kind: int, height: float) -> Vector4:
	return _species[kind].year_at(_shape.sea_height(height)) if BLOOMS.has(kind) else super(kind, height)


func _fill_cell(from: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	var count: int = int(cell_size * cell_size / (spacing * spacing))
	var spot := PlantSpot.new(_shape, _noise)
	for i: int in count:
		var at: Vector2 = from + Vector2(rng.randf(), rng.randf()) * cell_size
		spot.leaves = _leaves_at(at)
		spot.look(at)
		var kind: int = _choose(spot, rng)
		if kind >= 0:
			_plant_group(kind, at, rng, into)
	_grow_on_dead_wood(from, rng, into)
	_grow_nettles(from, rng, into)
	_strew_leaves(from, rng, into)


## Herbs and ferns stand together, bushes alone.
func _plant_group(kind: int, at: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	var wet_feet: float = 0.05 if kind == RUSH or kind == SEDGE else 0.35
	if _shape.normal_at(at.x, at.y).y < (0.60 if HIGH_UP.has(kind) else 0.76) or _shape.is_wet(at.x, at.y, wet_feet) or not _shape.is_free(at.x, at.y, 4.0 if _shadow_kinds.has(kind) else 1.6):
		return
	for i: int in 1 + rng.randi() % (MATES[kind] + 1) + (MATES[kind] >> 1):
		var p: Vector2 = at if i == 0 else at + Vector2(rng.randfn(), rng.randfn()) * 0.75
		if (i == 0 or (_shape.is_free(p.x, p.y, 1.2) and not _shape.is_wet(p.x, p.y, wet_feet))) and not RockField.of(_shape).stands_at(p.x, p.y, 0.05):
			_plant(kind, p, rng, into)


func _plant(kind: int, at: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	var size: float = rng.randf_range(0.70, 1.35) if kind != HAZEL else rng.randf_range(0.6, 1.15)
	if kind == GREEN_ALDER:
		size *= 0.62
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	# What lies follows the ground, plants stand upright.
	if kind == MOSS or kind == TWIGS or kind == CONES or kind == JUNIPER:
		turn = Basis(Quaternion(Vector3.UP, _shape.normal_at(at.x, at.y))) * turn
	var place := Transform3D(turn.scaled(Vector3.ONE * size), Vector3(at.x, _shape.height_at(at.x, at.y) - (0.02 if kind != TWIGS and kind != CONES else 0.0), at.y))
	var look := Color(rng.randf_range(0.80, 1.20), rng.randf_range(0.80, 1.25), rng.randf(), SHADES[kind])
	_add(into, kind, place, look)
	if kind == ALPINE_ROSE and rng.randf() < 0.8:
		_add(into, ROSE_BLOOM, place, Color(1.0, 1.0, look.b, 0.0))
	elif kind == HAIRY_ROSE and rng.randf() < 0.8:
		_add(into, HAIRY_BLOOM, place, Color(1.0, 1.0, look.b, 0.0))
	elif kind == STRAWBERRY and rng.randf() < 0.6:
		_add(into, STRAWBERRIES, place, Color(1.0, 1.0, look.b, 0.0))


## Rotting wood keeps water: moss, ferns and mushrooms gather around it, and
## the crown of a fallen tree has left its twigs.
func _grow_on_dead_wood(from: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	for site: DeadWoodPlan.Site in DeadWoodPlan.sites(Vector2i((from / DeadWoodPlan.CELL + Vector2.ONE * 0.01).floor()), _shape):
		if not Rect2(from, Vector2.ONE * cell_size).has_point(site.at):
			continue
		var end: Vector2 = site.end()
		var beside: Vector2 = site.way.orthogonal()
		match site.kind:
			DeadWoodPlan.OLD_TRUNK:
				for i: int in 7:
					_plant_beside(MOSS if i % 2 == 0 else FERN, site.at.lerp(end, rng.randf()) + beside * rng.randf_range(0.35, 0.75) * (1.0 if rng.randf() < 0.5 else -1.0), rng, into)
				_plant_beside(CHANTERELLE if rng.randf() < 0.5 else CEP, site.at.lerp(end, 0.4) + beside * 0.9, rng, into)
			DeadWoodPlan.FRESH_TRUNK, DeadWoodPlan.UPROOTED:
				for i: int in 7:
					_plant_beside(TWIGS if i < 5 else CONES, site.at.lerp(end, rng.randf_range(0.45, 1.05)) + beside * rng.randfn() * 1.1, rng, into)
			DeadWoodPlan.STUMP, DeadWoodPlan.SNAG:
				for i: int in 4:
					_plant_beside(MOSS if i < 2 else (FERN if i == 2 else FLY_AGARIC), site.at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 1.0), rng, into)
			_:
				for i: int in 3:
					_plant_beside(TWIGS, site.at + Vector2(rng.randfn(), rng.randfn()) * 0.8, rng, into)


func _plant_beside(kind: int, at: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	if _lives_at(kind, _shape.sea_height(_shape.height_at(at.x, at.y))) and _shape.is_free(at.x, at.y, 1.2) and not _shape.is_wet(at.x, at.y, 0.05) and not RockField.of(_shape).stands_at(at.x, at.y):
		_plant(kind, at, rng, into)


func _grow_nettles(from: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	for barn: Vector3 in _shape.barns():
		if not _lives_at(NETTLE, _shape.sea_height(barn.y)):
			continue
		for i: int in 14:
			var at: Vector2 = Vector2(barn.x, barn.z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(NETTLES.x, NETTLES.y)
			if Rect2(from, Vector2.ONE * cell_size).has_point(at) and _shape.building_distance(at.x, at.y) > 0.5 and _drift(at, 0.9, 40) > 0.46:
				_plant_group(NETTLE, at, rng, into)


## Leaves lie where the crowns above are thick, never on lanes or in water.
func _strew_leaves(from: Vector2, rng: RandomNumberGenerator, into: Array) -> void:
	for i: int in litter_per_cell:
		var at: Vector2 = from + Vector2(rng.randf(), rng.randf()) * cell_size
		if rng.randf() > _leaves_at(at) * LITTER_THICKNESS or _shape.is_wet(at.x, at.y, 0.1) or not _shape.is_free(at.x, at.y, 0.5):
			continue
		var turn: Basis = Basis(Quaternion(Vector3.UP, _shape.normal_at(at.x, at.y))) * Basis(Vector3.UP, rng.randf() * TAU)
		_add(into, LITTER, Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), _shape.on_ground(at)),
				Color(rng.randf_range(0.8, 1.15), rng.randf_range(0.85, 1.1), rng.randf(), SHADES[LITTER]))


## How thick the crowns of broad-leaved trees are above this spot, 0-1.
func _leaves_at(at: Vector2) -> float:
	var pixel := Vector2i(((at / (_shape.half * 2.0) + Vector2.ONE * 0.5) * _leaf_image.get_width()).floor())
	return _leaf_image.get_pixelv(pixel.clampi(0, _leaf_image.get_width() - 1)).r


func _lives_at(kind: int, sea: float) -> bool:
	return _species[kind] == null or sea >= _species[kind].low and sea <= _species[kind].high


## Does it grow on this spot? Rarer towards its limits.
func _grows(kind: int, spot: PlantSpot, rng: RandomNumberGenerator) -> bool:
	return _species[kind].suits(spot) and rng.randf() < _species[kind].at_height(spot.sea)


## Every plant has its own places: shade, ground and height come from
## data/plants.json, the drifts and how close they stand from here.
func _choose(spot: PlantSpot, rng: RandomNumberGenerator) -> int:
	var at: Vector2 = spot.at
	var drift: float = _drift(at, 0.9, 0)
	var dice: float = rng.randf()
	if spot.water_depth > 0.0:
		return -1
	if spot.forest < 0.4:
		var bush: int = _choose_bush(spot, drift, rng)
		if bush >= 0:
			return bush
	if spot.places & (PlantBook.DAMP | PlantBook.SHORE) and spot.forest < 0.35 and dice < 0.32:
		var wet_kind: int = RUSH if drift > 0.50 and _grows(RUSH, spot, rng) else SEDGE
		return wet_kind if _grows(wet_kind, spot, rng) else -1
	if spot.forest < 0.12:
		return -1
	var kind: int = _choose_at_edge(dice, drift) if spot.forest < 0.60 else _choose_in_forest(spot, dice, drift)
	return kind if kind < 0 or _species[kind] == null or _grows(kind, spot, rng) else -1


## Above the forest: lying pines, junipers and alpine roses in patches.
func _choose_bush(spot: PlantSpot, drift: float, rng: RandomNumberGenerator) -> int:
	var dice: float = rng.randf()
	if dice < 0.09 and drift > 0.52 and spot.forest < 0.4 and _grows(MOUNTAIN_PINE, spot, rng):
		return MOUNTAIN_PINE
	if dice < 0.12 and drift < 0.50 and _grows(GREEN_ALDER, spot, rng):
		return GREEN_ALDER
	if dice < 0.80:
		return -1
	var patch: float = _drift(spot.at, 0.5, 60)
	if patch > 0.54:
		for rose: int in [ALPINE_ROSE, HAIRY_ROSE]:
			if _grows(rose, spot, rng):
				return rose
	if patch > 0.44 and _grows(BILBERRY, spot, rng):
		return BILBERRY
	if patch < 0.41 and dice > 0.92 and _grows(JUNIPER, spot, rng):
		return JUNIPER
	return SEDGE if patch < 0.50 and dice > 0.90 and _grows(SEDGE, spot, rng) else -1


## The edge of the forest, where the light comes in.
func _choose_at_edge(dice: float, drift: float) -> int:
	if dice < 0.05:
		return HAZEL
	if dice < 0.15:
		return BRAMBLE
	if dice < 0.25:
		return FERN
	if dice < 0.45 and drift > 0.50:
		return LIVERLEAF
	if dice < 0.62 and drift < 0.50:
		return STRAWBERRY
	if dice > 0.92:
		return TWIGS
	return SLIPPER if dice > 0.905 and drift > 0.55 else -1


func _choose_in_forest(spot: PlantSpot, dice: float, drift: float) -> int:
	if dice < 0.055:
		return MOSS if dice < 0.020 else (FLY_AGARIC if dice < 0.026 else (CHANTERELLE if dice < 0.036 else (CEP if dice < 0.045 else MOREL)))
	if dice < 0.115:
		return TWIGS
	# Cones only where no broad-leaved trees stand.
	if dice < 0.20 and spot.leaves < 0.25:
		return CONES
	# Every part of the forest has its own face: one plant rules, others visit.
	var zone: float = _drift(spot.at, 0.22, 90)
	if dice > 0.90:
		return FERN
	if spot.places & PlantBook.LEAF_FOREST and spot.sea < _species[GARLIC].high:
		if zone > 0.56:
			return GARLIC if drift > 0.44 else (ANEMONE if dice < 0.4 else -1)
		if zone > 0.49:
			return ANEMONE if drift > 0.50 else (LIVERLEAF if drift < 0.42 else (MOSS if dice < 0.15 else -1))
	if zone > 0.42:
		return FERN if dice < 0.42 else -1
	return BILBERRY if drift > 0.42 and dice < 0.80 else (MOSS if dice < 0.30 else -1)


func _drift(at: Vector2, scale_of: float, shift: float) -> float:
	at += _drift_zero()
	return _noise_at(at.x * 4.0 * scale_of + shift, at.y * 4.0 * scale_of - shift)
