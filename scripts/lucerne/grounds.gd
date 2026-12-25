extends Node3D
## Everything people have built and planted around the houses. Each part of the
## town becomes meshes for large shapes, things that show nearby, and leaves.
## The pieces are drawn on all cores, then added to the scene.

@export var cell_size: float = 72.0
@export var reach: float = 1000.0
@export var detail_reach: float = 72.0
## Shadows of small things, metres to the middle of their cell.
@export var shadow_reach: float = 50.0

const Use := GroundsPlan.Use
## So many cells in each direction share the mesh of their large shapes.
const SHARED: float = 3.0

var trees := PlantedTrees.new()

var _shape: TerrainShape = TerrainShape.shared()
var _cells: Dictionary = {}
var _sites: Array[SiteSketch] = []
var _works: Array[Array] = []
## Numbers of the sites that share one mesh for their large shapes.
var _groups: Array[Array] = []
var _task: int = -1
var _leaves: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_plan()
	_begin_drawing()
	add_child(trees)
	if not is_inside_tree():
		_finish()


## What there is to draw. Another town plans its own.
func _plan() -> void:
	_plan_gardens()
	_plan_farms()
	_plan_river()
	_plan_churches()
	TradeSites.plan(_shape as LucerneShape, at)
	Harbour.plan(at)


## The workers draw while the rest of the scene is built. All is there before
## the first frame.
func _process(_delta: float) -> void:
	_finish()


## After a slow start physics may come first, and it needs the walls.
func _physics_process(_delta: float) -> void:
	_finish()


func _finish() -> void:
	set_process(false)
	set_physics_process(false)
	if _task < 0:
		return
	_finish_drawing()
	trees.grow()
	Ahead.listen(Season.changed, _change_season)
	_change_season(Season.current)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)


## Remembers a piece of work: a function whose first argument is a SiteSketch.
func at(place: Vector2, work: Callable) -> void:
	var key := Vector2i((place / cell_size).floor())
	if not _cells.has(key):
		_cells[key] = [] as Array[Callable]
	(_cells[key] as Array[Callable]).append(work)


func _begin_drawing() -> void:
	var groups: Dictionary = {}
	for key: Vector2i in _cells:
		var big := Vector2i((Vector2(key) / SHARED).floor())
		if not groups.has(big):
			groups[big] = _groups.size()
			_groups.append([] as Array[int])
		var group: Array[int] = _groups[groups[big]]
		var site := SiteSketch.new(_shape.on_ground((Vector2(big) + Vector2.ONE * 0.5) * cell_size * SHARED), _shape)
		if not group.is_empty():
			site.base = _sites[group[0]].base
		group.append(_sites.size())
		site.rng.seed = key.x * 71 + key.y * 1009 + 14
		_sites.append(site)
		_works.append(_cells[key])
	_cells.clear()
	_task = WorkerThreadPool.add_group_task(_draw, _groups.size())


func _finish_drawing() -> void:
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	for site: SiteSketch in _sites:
		for i: int in site.meshes.size():
			var instance := MeshInstance3D.new()
			instance.mesh = site.meshes[i]
			instance.material_override = BuildingParts.material()
			instance.position = site.origin
			instance.visibility_range_end = detail_reach if site.meshes[i] == site.near_mesh else reach
			add_child(instance)
			if site.meshes[i] == site.near_mesh:
				var shadow := instance.duplicate() as MeshInstance3D
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shadow.visibility_range_end = shadow_reach
				add_child(shadow)
		if site.leaf_mesh != null:
			var leaves: MultiMeshInstance3D = BuildingParts.leaf_instance(site.leaf_mesh, site.origin, detail_reach * 1.4)
			leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_leaves.append(leaves)
			add_child(leaves)
		_add_solids(site)
	_sites.clear()
	_works.clear()
	_groups.clear()


## Neighbouring cells share their large shapes, which are seen from afar.
func _draw(index: int) -> void:
	var group: Array[int] = _groups[index]
	for number: int in group:
		for work: Callable in _works[number]:
			work.call(_sites[number])
	for number: int in group:
		_sites[number].finish(number == group[0])


## One body for each part of the town, without a node for every box.
func _add_solids(site: SiteSketch) -> void:
	if site.box_places.is_empty():
		return
	var body := StaticBody3D.new()
	body.set_meta(&"pile_tops", site.pile_tops)
	for i: int in site.box_places.size():
		var box := BoxShape3D.new()
		box.size = site.box_sizes[i]
		var holder: int = body.create_shape_owner(body)
		body.shape_owner_set_transform(holder, site.box_places[i])
		body.shape_owner_add_shape(holder, box)
	add_child(body)


## Beds and vines are bare in winter.
func _change_season(id: StringName) -> void:
	for leaves: MultiMeshInstance3D in _leaves:
		leaves.visible = id != &"winter"


func _plan_gardens() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for upper: bool in [false, true]:
		for garden: Array in (GroundsPlan.UPPER_ROW if upper else GroundsPlan.LOWER_ROW):
			var corners: PackedVector2Array = GroundsPlan.row_corners(upper, garden)
			var use: GroundsPlan.Use = garden[3]
			var middle: Vector2 = (corners[0] + corners[2]) * 0.5
			at(middle, Yards.draw_terraces.bind(corners, garden[2], use))
			_border(corners, use, rng)
			if use == Use.ORCHARD:
				_orchard(corners, rng, garden[2])
			elif rng.randf() < 0.6:
				trees.add([&"apple", &"cherry", &"pear"][rng.randi() % 3], _shape.on_ground(Yards.inside(corners, rng.randf_range(0.1, 0.9), 0.93)), 0.85)
	for yard: Array in GroundsPlan.YARDS:
		_yard(PackedVector2Array(yard[0]), yard[1], rng)


## Neighbours keep apart: a fence, a wall or a hedge on the left side and a
## fence along the lane below.
func _border(corners: PackedVector2Array, use: GroundsPlan.Use, rng: RandomNumberGenerator) -> void:
	var kind: int = 1 if use == Use.GOATS or use == Use.HAY else (0 if rng.randf() < 0.55 else 2)
	var gap: float = rng.randf_range(0.3, 0.7)
	var half: float = 1.1 / corners[0].distance_to(corners[1])
	at((corners[0] + corners[1]) * 0.5, YardParts._fence.bind(corners[0], corners[0].lerp(corners[1], gap - half), kind))
	at((corners[0] + corners[1]) * 0.5, YardParts._fence.bind(corners[0].lerp(corners[1], gap + half), corners[1], kind))
	if rng.randf() < 0.45:
		_hedge(corners[0], corners[3], rng)
	else:
		at((corners[0] + corners[3]) * 0.5, YardParts._fence.bind(corners[0], corners[3], kind))


func _yard(corners: PackedVector2Array, use: GroundsPlan.Use, rng: RandomNumberGenerator) -> void:
	at((corners[0] + corners[2]) * 0.5, Yards.draw_yard.bind(corners, use))
	if use == Use.ORCHARD:
		_orchard(corners, rng, 0)
	elif use == Use.GRAVES:
		trees.add(&"lime", _shape.on_ground(Yards.inside(corners, 0.9, 0.12)), 0.8)
	elif use == Use.POND:
		for spot: Vector2 in [Vector2(0.15, 0.9), Vector2(0.95, 0.75)]:
			trees.add(&"willow", _shape.on_ground(Yards.inside(corners, spot.x, spot.y)), 0.9)


## Fruit trees in loose rows, of different age, some missing.
func _orchard(corners: PackedVector2Array, rng: RandomNumberGenerator, terraces: int) -> void:
	var wide: float = corners[0].distance_to(corners[1])
	var deep: float = corners[1].distance_to(corners[2])
	var columns: int = maxi(int(wide / 6.2), 1)
	var rows: int = terraces if terraces > 0 else maxi(int(deep / 6.2), 1)
	for row: int in rows:
		for i: int in columns:
			if rng.randf() < 0.18:
				continue
			var spot := Vector2((i + 0.5 + rng.randf_range(-0.22, 0.22)) / columns, (row + 0.5 + rng.randf_range(-0.12, 0.12)) / rows)
			trees.add([&"apple", &"apple", &"cherry", &"pear"][rng.randi() % 4], _shape.on_ground(Yards.inside(corners, spot.x, spot.y)), 0.55 if rng.randf() < 0.2 else rng.randf_range(0.8, 1.05))


func _hedge(from: Vector2, to: Vector2, rng: RandomNumberGenerator) -> void:
	var count: int = maxi(int(from.distance_to(to) / 1.7), 1)
	for i: int in count:
		if rng.randf() < 0.12:
			continue
		trees.add(&"hedge", _shape.on_ground(from.lerp(to, (i + rng.randf_range(0.2, 0.8)) / count) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))), rng.randf_range(0.75, 1.15))


func _plan_farms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for building: Array in FieldsPlan.BUILDINGS:
		at(building[1], FarmBuildings.draw.bind(building))
	for paddock: Array in FieldsPlan.PADDOCKS:
		_yard(PackedVector2Array(paddock[0]), paddock[1], rng)
	# Hedges and single trees between the blocks and along the tracks.
	for block: Array in FieldsPlan.BLOCKS:
		if block[4] == FieldsPlan.Third.PLOTS:
			continue
		var along: Vector2 = Vector2.from_angle(deg_to_rad(block[1]))
		var side: float = 1.0 if rng.randf() < 0.5 else -1.0
		var line: Vector2 = (block[0] as Vector2) + along.orthogonal() * side * (float(block[3]) * 0.5 + 4.0)
		var from: float = rng.randf_range(-0.5, -0.2) * float(block[2])
		while from < float(block[2]) * 0.45:
			var spot: Vector2 = line + along * from
			if _is_open(spot):
				if rng.randf() < 0.14:
					trees.add([&"lime", &"pear", &"cherry"][rng.randi() % 3], _shape.on_ground(spot), rng.randf_range(0.85, 1.1))
				else:
					trees.add(&"bush" if rng.randf() < 0.3 else &"hedge", _shape.on_ground(spot), rng.randf_range(0.8, 1.35))
			from += rng.randf_range(1.5, 2.4) if rng.randf() < 0.9 else rng.randf_range(6.0, 13.0)


func _plan_river() -> void:
	RiverFront.plan(_shape as LucerneShape, at)
	var south: ShoreLine = (_shape as LucerneShape).shore(true)
	at(Vector2(-190, 26), RiverFront.tannery.bind(south, south.nearest(Vector2(-199, 21)), south.nearest(Vector2(-181, 22))))
	for house: Dictionary in LucernePlan.houses():
		if house.has("water"):
			at(house.at, RiverFront.house_foot.bind(house))
	for line: PackedVector2Array in GroundsPlan.LAKE_WALLS:
		at(line[0], RiverFront.lake_wall.bind(line))
	for tower: Vector4 in GroundsPlan.SHORE_TOWERS:
		at(Vector2(tower.x, tower.y), RiverFront.shore_tower.bind(tower))
	for line: PackedVector2Array in GroundsPlan.STOCKADES:
		for i: int in line.size() - 1:
			at(line[i], RiverFront.stockade.bind(line[i], line[i + 1]))


func _plan_churches() -> void:
	var great := Transform3D(Basis(Vector3.UP, -PI * 0.5), _shape.on_ground(LucernePlan.HOFKIRCHE, 0.05))
	at(LucernePlan.HOFKIRCHE, Church.draw.bind(great, Vector3(11.0, 11.8, 40.0), true))
	var friars := Transform3D(Basis.IDENTITY, _shape.on_ground(LucernePlan.FRANCISCANS, 0.05))
	at(LucernePlan.FRANCISCANS, Church.draw.bind(friars, Vector3(9.0, 10.2, 30.0), false))
	Churchyard.plan(at, trees, _shape as LucerneShape)


func _is_open(spot: Vector2) -> bool:
	return maxf(absf(spot.x), absf(spot.y)) < 500.0 and _shape.fields.crop_at(spot.x, spot.y) == FieldsPlan.Crop.NONE and _shape.trodden_distance(spot.x, spot.y) > 2.4 \
			and (_shape as LucerneShape).lake_distance(spot.x, spot.y) > 5.0 and LucernePlan.distance_to_town(spot) > 6.0
