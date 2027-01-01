class_name QuayShape
extends TrueShape
## The lake front of Lucerne on the big map since the quays were built: level
## ground behind walls of stone, the hills behind as they are. For every year of
## the promenade; what differs stands in data/lucerne_quay.json.

const QUAY: float = 1.5               ## height of promenade and road above the lake
const WALL_FOOT: float = 1.3          ## depth of the water at the foot of the wall
const LEVEL_UP_TO: float = 74.0       ## metres from the water that were filled in and levelled
const HILL_FROM: float = 130.0
const CELL: float = 2.0
const FAR: float = 40.0
const REACH: float = 14.0
const WOODS_FROM: float = 420.0       ## metres from the lake to the first wood

## Quiet houses behind the first row, see BackRows.
var back_rows: Array[Dictionary] = []

var _walls := PackedFloat32Array()
var _side: int = 0


func _prepare() -> void:
	zero = QuayPlan.ZERO
	_know_around()
	shores = QuayShores.new(land, zero)
	# Read once before the threads ask for it.
	QuayPlan.on_square(Vector2.ZERO)
	back_rows = BackRows.lay_out(self)
	_side = int(SIZE / CELL)
	_walls = WallGrid.measure(footprints(), _side, CELL, FAR, REACH)


func footprints() -> Array[Array]:
	var blocks: Array[Array] = []
	for house: Dictionary in QuayPlan.fronts() + back_rows:
		blocks.append([house.at, house.size, house.facing])
	for one: Array in QuayPlan.of_year(place).get("far_shore", []):
		blocks.append([Vector2(one[1], one[2]), Vector2(one[3], one[4]), deg_to_rad(one[5])])
	blocks.append([QuayPlan.great_church(), Vector2(24, 64), -PI * 0.5])
	return blocks


func crossings() -> Array[Array]:
	return [[QuayPlan.seebruecke(), QuayPlan.BRIDGE_WIDE * 0.5], [QuayPlan.chapel_bridge(), 1.8]]


func lake_distance(x: float, z: float) -> float:
	return shores.lake_distance(x, z)


## Ground before the houses, also outside the square: for whatever stands far away.
func natural_height(at: Vector2) -> float:
	return land.smooth_height_at(zero.x + at.x, zero.y - at.y) - SEA_LEVEL_OF_ZERO


func compute_height(x: float, z: float) -> float:
	var height: float = super(x, z)
	# In the border strip the lake keeps its bed: the far land is dug out there too.
	if maxf(absf(x), absf(z)) > HALF - RIM and maxf(absf(x), absf(z)) < HALF + 1.0 and shores.lake_distance(x, z) < 0.0:
		return minf(height, _with_water(x, z, height))
	return height


func _with_water(x: float, z: float, height: float) -> float:
	var shore: float = shores.lake_distance(x, z)
	if shore < 0.0:
		return -minf(WALL_FOOT - shore * 0.13, lerpf(3.4, LAKE_DEPTH, smoothstep(-420.0, -250.0, x)))
	height = lerpf(QUAY, maxf(height, QUAY), smoothstep(LEVEL_UP_TO, HILL_FROM, shore))
	# The curve through the stored points swings up a little behind the wall: keep it under the paving.
	height -= 0.22 * (1.0 - smoothstep(4.5, 9.0, shore))
	# The stones of the quay stand in front; the ground behind them must not show.
	return lerpf(-WALL_FOOT, height, smoothstep(0.3, 1.3, shore)) if shore < 1.3 else height


func detail_at(x: float, z: float, height: float) -> float:
	return super(x, z, height) * smoothstep(LEVEL_UP_TO, 260.0, shores.lake_distance(x, z)) * 0.5


func water_level_at(x: float, z: float) -> float:
	return -maxf(shores.lake_distance(x, z) - 4.0, 0.0) * 0.5


func may_dig(x: float, z: float, _height: float) -> float:
	return smoothstep(LEVEL_UP_TO, LEVEL_UP_TO + 20.0, shores.lake_distance(x, z))


## On the promenade, the squares and the bridges' heads, not in the yards behind the hedges.
func may_arrive(x: float, z: float) -> bool:
	return shores.lake_distance(x, z) < 27.0 and x > -576.0 and x < QuayPlan.LAST_X - 4.0


func is_town() -> bool:
	return true


func building_distance(x: float, z: float) -> float:
	var column: int = clampi(int((x + HALF) / CELL), 0, _side - 1)
	var row: int = clampi(int((z + HALF) / CELL), 0, _side - 1)
	return _walls[row * _side + column]


func forest_at(x: float, z: float, height: float) -> float:
	return wood_at(x, z, height) * smoothstep(WOODS_FROM, WOODS_FROM + 120.0, shores.lake_distance(x, z)) * smoothstep(8.0, 20.0, building_distance(x, z))


## Garden trees between the houses, none on the quay.
func lone_tree_chance(x: float, z: float) -> float:
	return 0.05 if shores.lake_distance(x, z) > 50.0 else 0.0


func outer_forest_at(x: float, z: float) -> bool:
	return is_dry_far(x, z) and Vector2(x, z).length() > 1500.0 and wood_at(x, z, compute_height(x, z)) > 0.5


func running_water_near(at: Vector3) -> Vector4:
	var x: float = clampf(at.x, -640.0, -460.0)
	return Vector4(x, 0.0, 195.0, 0.35)


## Only the lake: hammers, hens and carts belong to an older town, see PlaceSounds.
func sound_places() -> Dictionary[StringName, Array]:
	return {&"lake": [QuayPlan.spot(60, -40), QuayPlan.spot(260, -30), QuayPlan.spot(560, -35), QuayPlan.spot(860, -40)]}


func bell_position() -> Vector3:
	return on_ground(QuayPlan.great_church(), 40.0)


func places() -> Dictionary:
	return {"Schwanenplatz": QuayPlan.spot(12, 10), "Big hotel": QuayPlan.spot(150, 6), "Music pavilion": QuayPlan.spot(float(QuayPlan.PLAN.data.pavilion) + 16.0, 7), "Below the great church": QuayPlan.spot(450, 6),
		"Kursaal": QuayPlan.spot(660, 6), "End of the stroll": QuayPlan.spot(QuayPlan.along_at(QuayPlan.LAST_X) - 30.0, 6), "Station square": Vector2(-310, 246), "Chapel bridge": QuayPlan.chapel_bridge()[1] + Vector2(6, -10)}


## Two rows of chestnuts, open at the pavilion and where people cross to the landing stages.
func planted_trees() -> Array[Array]:
	const GAP: float = 8.4
	const OPEN: float = 15.0
	var found: Array[Array] = []
	var pavilion: float = QuayPlan.PLAN.data.pavilion
	for i: int in int((QuayPlan.along_at(QuayPlan.LAST_X) - 44.0) / GAP):
		for row: int in 2:
			var along: float = 40.0 + i * GAP + row * GAP * 0.5
			if absf(along - pavilion) > OPEN:
				found.append(["chestnut", QuayPlan.spot(along, [QuayPlan.TREES.x, QuayPlan.TREES.y][row]), 0.86 + 0.1 * sin(i * 2.3 + row)])
	return found


func _shape_land() -> void:
	var last: float = QuayPlan.along_at(HALF - 6.0)
	for strip: Vector2 in [QuayPlan.GRAVEL, Vector2(QuayPlan.ROAD.x, QuayPlan.PAVEMENT.y)]:
		var line := PackedVector2Array()
		for i: int in int(last / 6.0) + 1:
			line.append(QuayPlan.spot(i * 6.0, (strip.x + strip.y) * 0.5))
		_add_way(line, (strip.y - strip.x) * 0.5)
	_add_way(PackedVector2Array([Vector2(-630, 162), Vector2(-560, 132), Vector2(-486, 112), Vector2(-430, 70), Vector2(-384, 54)]), 5.0)
	_add_way(PackedVector2Array([Vector2(-630, 268), Vector2(-400, 262), Vector2(-338, 246), Vector2(-190, 232)]), 7.0)
	for street: Array in QuayPlan.PLAN.data.streets:
		var middle: float = (float(street[0]) + float(street[1])) * 0.5
		_add_way(PackedVector2Array([QuayPlan.spot(middle, 24.0), QuayPlan.spot(middle, 70.0)]), 4.5)


## The ground is level already: nothing to grade, only no grass.
func _add_way(line: PackedVector2Array, half: float) -> void:
	var way := GradedWay.new(line, GradedWay.Kind.STREET, half)
	way.survey(self)
	ways.append(way)


func _make_trodden_image() -> Image:
	return Trodden.new().paint(ways, _yard_distance, Rect2(-HALF, -HALF, SIZE, SIZE))


## Everything near the water is paved or gravel; gardens behind the first row.
func _yard_distance(x: float, z: float) -> float:
	var shore: float = shores.lake_distance(x, z)
	if shore < 90.0 and QuayPlan.on_square(Vector2(x, z)):
		return 0.0
	return 0.0 if shore > -3.0 and shore < 30.0 else (minf(0.4 + maxf(building_distance(x, z) - 1.5, 0.0) * 1.2, 100.0))
