class_name Lucerne1478Shape
extends TrueShape
## Lucerne in 1478 on the big map, in its true size: swisstopo's land, with the
## shores, quays, ditches and streets of that time laid into it.

const QUAY: float = 1.75              ## height of the streets along the water
const WALL_FOOT: float = 0.9          ## depth of the water at the foot of the quays
const DRY_DITCH: float = 3.2          ## depth of the old ditch below the Musegg
const WOODS_FROM: float = 190.0       ## metres from the town walls to the first wood
const WOODS_FULL: float = 420.0
## The hill in the west, always wooded.
const GUETSCH := Vector2(-690, 240)

var _town_grid := PackedFloat32Array()
const TOWN_CELL: float = 8.0
var _town_side: int = 0
var _old_ditch := PackedVector2Array()
var _old_ditch_half: float = 5.0


func _prepare() -> void:
	zero = Plan1478.ZERO
	_know_around()
	# Read once before the threads ask for it.
	Plan1478.rings()
	Plan1478.wall_distance(0.0, 0.0)
	_old_ditch = Plan1478.points(Plan1478.PLAN.data.old_ditch[1])
	_old_ditch_half = Plan1478.PLAN.data.old_ditch[0]
	var town := TownShores.new(land, zero)
	town.add_brook(func(x: float, z: float) -> float: return land.smooth_height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO, zero)
	shores = town
	_town_side = int(SIZE / TOWN_CELL) + 2
	_town_grid = _run_rows(_measure_town, _town_side)


func _measure_town(row: int) -> void:
	var line := PackedFloat32Array()
	for column: int in _town_side:
		line.append(Plan1478.town_distance(Vector2(column * TOWN_CELL - HALF, row * TOWN_CELL - HALF)))
	_rows[row] = line


## Metres to the town within its walls, from a grid.
func town_distance(x: float, z: float) -> float:
	var column: float = clampf((x + HALF) / TOWN_CELL, 0.0, _town_side - 1.001)
	var row: float = clampf((z + HALF) / TOWN_CELL, 0.0, _town_side - 1.001)
	var i: int = int(row) * _town_side + int(column)
	var part: float = column - int(column)
	return lerpf(lerpf(_town_grid[i], _town_grid[i + 1], part), lerpf(_town_grid[i + _town_side], _town_grid[i + _town_side + 1], part), row - int(row))


func lake_distance(x: float, z: float) -> float:
	return shores.lake_distance(x, z)


## In the border strip the lake keeps its bed: the far land is dug out there too.
func compute_height(x: float, z: float) -> float:
	var height: float = super(x, z)
	if maxf(absf(x), absf(z)) > HALF - RIM and maxf(absf(x), absf(z)) < HALF + 1.0 and shores.lake_distance(x, z) < 0.0:
		return minf(height, _with_water(x, z, height))
	return height


func _with_water(x: float, z: float, height: float) -> float:
	var shore: float = shores.lake_distance(x, z)
	if shore < 0.0:
		var bed: Vector2 = (shores as TownShores).bed_at(x, z)
		var wall: float = (1.0 - smoothstep(4.5, 5.5, town_distance(x, z))) * WALL_FOOT
		return -minf(0.25 + wall - shore * bed.x, maxf(bed.y, 0.0))
	var in_town: float = 1.0 - smoothstep(1.0, 9.0, town_distance(x, z))
	# In the open the shore rises gently, in the town behind a wall of stone.
	height = maxf(height, minf(shore * BEACH_RISE, 0.9) + 0.1)
	var open: float = lerpf(0.05 + shore * BEACH_RISE * 2.0, height, smoothstep(0.0, 14.0, shore))
	if in_town > 0.0:
		height = lerpf(open, maxf(height, QUAY + shore * 0.004), in_town)
		# The stones of the quay stand in front; the ground behind them must not show.
		if shore < 1.5 and town_distance(x, z) < 5.0 and (shores as TownShores).bank_distance(x, z) < 1.5:
			height = lerpf(-0.25 - WALL_FOOT, height, smoothstep(0.4, 1.5, shore))
	else:
		height = open
	var river: Vector4 = shores.river_at(x, z)
	if river.x < 24.0:
		if river.x < 0.0:
			return river.y - river.z
		height = maxf(height, river.y + 0.6)
		height = lerpf(river.y + river.x * 0.35, height, smoothstep(0.0, lerpf(9.0, 0.8, in_town), river.x))
	return height


## Paved and trodden for two hundred years: no bumps in the town.
func detail_at(x: float, z: float, height: float) -> float:
	var town: float = town_distance(x, z)
	var bump: float = super(x, z, height) * smoothstep(0.0, 40.0, town)
	if town < 30.0:
		var here := Vector2(x, z)
		for i: int in _old_ditch.size() - 1:
			var away: float = here.distance_to(Geometry2D.get_closest_point_to_segment(here, _old_ditch[i], _old_ditch[i + 1]))
			if away < _old_ditch_half + 1.5:
				bump = minf(bump, -DRY_DITCH * smoothstep(_old_ditch_half + 1.0, 1.5, away))
	return bump


func water_level_at(x: float, z: float) -> float:
	var level: float = -maxf(shores.lake_distance(x, z) - 6.0, 0.0) * 0.5
	var river: Vector4 = shores.river_at(x, z)
	return maxf(level, river.y - maxf(river.x - 1.0, 0.0) * 1.5) if river.x < 24.0 else level


## The quays and the banks of the ditches stay as they are.
func may_dig(x: float, z: float, _height: float) -> float:
	return smoothstep(3.0, 7.0, shores.lake_distance(x, z)) * smoothstep(0.8, 3.0, shores.river_at(x, z).x)


func is_town() -> bool:
	return true


## People live here, and with them cats, geese, pigeons and sparrows.
func has_valley_life() -> bool:
	return true


func houses() -> Array[Dictionary]:
	return Plan1478.houses()


func footprints() -> Array[Array]:
	var found: Array[Array] = super() + Plan1478.large_buildings()
	for farm: Array in Plan1478.farms():
		found.append([farm[1], Vector2(farm[3], farm[4]), deg_to_rad(farm[2])])
	return found


func crossings() -> Array[Array]:
	var found: Array[Array] = [[Plan1478.bridge("hofbruecke"), 1.8], [Plan1478.bridge("reussbruecke"), 2.5]]
	if WorldTime.year >= Plan1478.MUSEGG_YEAR:
		found.append([Plan1478.bridge("spreuerbruecke"), 1.8])
	if ChapelBridge.stage_of(WorldTime.year) != ChapelBridge.Stage.NONE:
		found.append([Plan1478.bridge("kapellbruecke"), 1.8])
	return found


func building_distance(x: float, z: float) -> float:
	return Plan1478.wall_distance(x, z)


## Everybody needs firewood: no wood near the town, only on the hill in the west.
func forest_at(x: float, z: float, height: float) -> float:
	var hill: float = 1.0 - smoothstep(120.0, 190.0, Vector2(x, z).distance_to(GUETSCH))
	return maxf(wood_at(x, z, height) * smoothstep(WOODS_FROM, WOODS_FULL, town_distance(x, z)), hill) * smoothstep(3.0, 12.0, building_distance(x, z)) * smoothstep(5.0, 14.0, shores.lake_distance(x, z))


func lone_tree_chance(x: float, z: float) -> float:
	return 0.0 if town_distance(x, z) < 12.0 else 0.008


## The lake reached further than today: neither may a tree stand in the drawn one nor in the painted one.
func is_open_water(x: float, z: float, margin: float = 0.0) -> bool:
	return maxf(absf(x), absf(z)) < ShoreMap.REACH and shores.lake_distance(x, z) < margin or super(x, z, margin)


func outer_forest_at(x: float, z: float) -> bool:
	return wood_at(x, z, compute_height(x, z)) > 0.5


## Loudest at the weir and the mills.
func running_water_near(at: Vector3) -> Vector4:
	var x: float = clampf(at.x, -620.0, -40.0)
	var loud: float = lerpf(0.85, 0.2, smoothstep(40.0, 260.0, absf(x + 340.0)))
	var middle: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(-40, 115), Vector2(-300, 118)) if x > -300.0 \
			else Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(-300, 118), Vector2(-620, -50))
	return Vector4(middle.x, 0.0, middle.y, loud)


func sound_places() -> Dictionary[StringName, Array]:
	var smithies: Array = Plan1478.works().filter(func(work: Dictionary) -> bool: return work.kind == &"smithy").map(func(work: Dictionary) -> Vector2: return work.at)
	return {&"squares": Plan1478.squares().map(func(square: Vector3) -> Vector2: return Vector2(square.x, square.y)), &"smithy": smithies,
		&"lake": [Vector2(60, 60), Vector2(150, 40), Vector2(-150, 110), Vector2(230, -120)]}


func bell_position() -> Vector3:
	return on_ground(Plan1478.site("hofkirche"), 34.0)


func places() -> Dictionary:
	return {"Kriens road": Vector2(-405, 540), "Upper gate": Vector2(-300, 345), "Corn market": Plan1478.square("Kornmarkt") + Vector2(0, 5), "Wine market": Plan1478.square("Weinmarkt"), "Mill lanes": Vector2(-262, 8),
		"Chapel bridge": Vector2(88, -30), "Great church": Plan1478.square("Hof"), "Musegg": Vector2(-250, -170), "Hill in the west": Vector2(-560, 330)}


func times() -> Dictionary:
	return BridgeTimes.labels()


func _shape_land() -> void:
	var grader := WayGrader.new(self)
	for street: Array in Plan1478.streets():
		var way := GradedWay.new(street[2], GradedWay.Kind.STREET, street[1])
		grader.grade(way)
		ways.append(way)
	for road: Array in Plan1478.streets(true):
		var suburb: bool = road[0] == "Hof suburb"
		var way := GradedWay.new(road[2], GradedWay.Kind.STREET if suburb else (GradedWay.Kind.FOOT if road[1] < 1.7 else GradedWay.Kind.CART), road[1])
		grader.grade(way)
		ways.append(way)
	fields = FieldMap.new(self, _field_blocks(), Plan1478.farms(), [] as Array[Array], func(at: Vector2) -> float: return _farmland_distance(at))
	fields.wet = 1.6
	fields.lay_out()


## Blocks of strips over the open land, by rule: middle, direction, length, breadth, third, bend.
func _field_blocks() -> Array[Array]:
	const GAP: float = 104.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1352
	var blocks: Array[Array] = []
	for row: int in range(-6, 7):
		for column: int in range(-6, 7):
			var at: Vector2 = Vector2(column, row) * GAP + Vector2(rng.randf_range(-14, 14), rng.randf_range(-14, 14))
			var turn: float = rng.randf_range(-20.0, 20.0) + (90.0 if rng.randf() < 0.35 else 0.0) + (62.0 if at.y > 0.0 else 12.0)
			var third: int = [FieldsPlan.Third.WINTER, FieldsPlan.Third.SUMMER, FieldsPlan.Third.FALLOW][posmod(column + row * 2, 3)]
			var size := Vector2(rng.randf_range(66, 88), rng.randf_range(56, 84))
			# Much stays meadow: this is cattle country.
			if rng.randf() < 0.40 or maxf(absf(at.x), absf(at.y)) > HALF - 45.0 or _farmland_distance(at) < 20.0 or shores.lake_distance(at.x, at.y) < 30.0 or forest_at(at.x, at.y, height_at(at.x, at.y)) > 0.3:
				continue
			blocks.append([at, turn, size.x, size.y, third, rng.randf_range(-6.0, 6.0)])
	return blocks


## Metres to the town, with the slope below the Musegg wall: vines and orchards grow there.
func _farmland_distance(at: Vector2) -> float:
	var town: float = town_distance(at.x, at.y)
	if at.x > -600.0 and at.x < 260.0 and at.y < 0.0 and at.y > -420.0:
		var wall: float = lerpf(-125.0, -400.0, clampf((at.x + 575.0) / 825.0, 0.0, 1.0))
		return clampf(wall - at.y, 0.0, town) if at.y < wall else 0.0
	return minf(town, at.distance_to(Vector2(480, -375)) - 90.0)


func _make_trodden_image() -> Image:
	var all: Array[GradedWay] = ways.duplicate()
	for square: Vector3 in Plan1478.squares():
		var middle := Vector2(square.x, square.y)
		all.append(GradedWay.new(PackedVector2Array([middle, middle + Vector2(0.1, 0.0)]), GradedWay.Kind.STREET, square.z, false))
	for work: Dictionary in Plan1478.works():
		var half_size: Vector2 = work.half
		if half_size == Vector2.ZERO or work.kind in [&"bleaching", &"herb_garden"]:
			continue
		var out := Vector2(sin(work.facing), cos(work.facing)) if half_size.y > half_size.x else Vector2(cos(work.facing), -sin(work.facing))
		var long: float = maxf(absf(half_size.x - half_size.y), 0.1)
		all.append(GradedWay.new(PackedVector2Array([work.at - out * long, work.at + out * long]), GradedWay.Kind.FOOT, minf(half_size.x, half_size.y) + 1.4, false))
		if work.road != Vector2.INF:
			all.append(GradedWay.new(PackedVector2Array([work.at, work.road]), GradedWay.Kind.FOOT, 2.0, false))
	var picture: Image = Trodden.new().paint(all, _yard_distance, Rect2(-480, -200, 610, 560))
	# No grass on ploughed land.
	var values: PackedByteArray = picture.get_data()
	var side: int = picture.get_width()
	var bare: int = int((1.0 - FieldMap.BARE / Trodden.REACH) * 255.0)
	for spot: int in fields.sown_pixels:
		@warning_ignore("integer_division")
		var first: int = (spot / fields.pixels_wide * side + spot % fields.pixels_wide) * Trodden.PER_METRE * 2
		for i: int in [first, first + 2, first + side * 2, first + side * 2 + 2]:
			values[i] = maxi(values[i], bare)
	return Image.create_from_data(side, side, false, Image.FORMAT_RG8, values)


## Bare ground beside the houses and along the quays; gardens behind.
func _yard_distance(x: float, z: float) -> float:
	if town_distance(x, z) > 1.0:
		return 100.0
	var walls: float = Plan1478.wall_distance(x, z)
	var quay: float = shores.lake_distance(x, z)
	return minf(0.4 + maxf(walls - 2.5, 0.0) * 1.4, 0.4 + maxf(quay - 3.0, 0.0) * 1.6)
