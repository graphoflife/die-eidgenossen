class_name LucerneShape
extends TerrainShape
## Lucerne and the outlet of the lake. The town is laid out by hand and closer
## together than in reality. Everything beyond it follows swisstopo's height
## model at 1:5, so from the town each mountain stands at its true angle.

const NEAR_WATERS: int = 9       ## so many stretches matter on the playable land
const LEVEL: float = 5.0          ## surface of lake and river
const LAKE_DEPTH: float = 9.0
const RIVER_DEPTH: float = 2.6
const HILL_BENCH := Vector2(-418.0, 260.0)
## A deep cut would hide the view of the town.
const ROAD_DIG: float = 1.4
const ROAD_HALF_WIDTH: float = 2.0
const SHORE_RISE: float = 1.9     ## the quays stand this high above the water

## Water: from x, z, half width, to x, z, half width.
static var WATERS: Array[PackedFloat32Array] = [
	PackedFloat32Array([130, 0, 70, 20, 0, 60]),
	PackedFloat32Array([20, 0, 60, -120, -8, 32]),
	PackedFloat32Array([-120, -8, 32, -260, -6, 25]),
	PackedFloat32Array([-260, -6, 25, -430, -45, 23]),
	PackedFloat32Array([-430, -45, 23, -1300, -420, 28]),
	PackedFloat32Array([130, -60, 50, 168, -140, 36]),
	PackedFloat32Array([130, 0, 70, 560, 60, 230]),
	PackedFloat32Array([560, 60, 230, 1500, -150, 430]),
	PackedFloat32Array([800, 250, 220, 650, 1700, 230]),
	# Only seen from afar:
	PackedFloat32Array([1300, 200, 330, 2600, 1000, 420]),
	PackedFloat32Array([-1300, -420, 28, -3700, -1200, 30]),
]
## Round hills: x, z, height, reach.
static var HILLS: Array[PackedFloat32Array] = [
	PackedFloat32Array([-520, 105, 62, 95]), PackedFloat32Array([-455, 285, 30, 80]), PackedFloat32Array([235, -190, 9, 48]), PackedFloat32Array([420, -330, 60, 150]), PackedFloat32Array([-150, -480, 62, 190]), PackedFloat32Array([-560, -260, 70, 180]),
]
## Musegg: the ridge north of the town that carries the wall.
const MUSEGG_Z: float = -238.0
const MUSEGG_HEIGHT: float = 34.0
const HEIGHTS: Image = preload("res://data/lucerne_heights.png")
const HEIGHTS_NEAR: Image = preload("res://data/lucerne_heights_near.png")
const REAL_SCALE: float = RealLand.SCALE
const REAL_LAKE: float = 434.0        ## metres above the sea
## How much the distant mountains are raised. 1 = true to nature, as the user
## wants it; more makes them look more imposing in a wide game camera.
const EXAGGERATION: float = 1.0
## Between these distances the hand-made land turns into the real one.
const BLEND_FROM: float = 512.0
const BLEND_TO: float = 900.0

## Also read by backdrop.gd.
var real_land: RealLand
var _hilly := FastNoiseLite.new()
var _ground: TownGround
var _shores: Array[ShoreLine] = []


## Metres to the shore, negative on the water.
func lake_distance(x: float, z: float) -> float:
	var nearest: float = 100000.0
	for i: int in NEAR_WATERS if maxf(absf(x), absf(z)) < 560.0 else WATERS.size():
		var w: PackedFloat32Array = WATERS[i]
		var dx: float = w[3] - w[0]
		var dz: float = w[4] - w[1]
		var t: float = clampf(((x - w[0]) * dx + (z - w[1]) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
		var ax: float = x - w[0] - dx * t
		var az: float = z - w[1] - dz * t
		nearest = minf(nearest, sqrt(ax * ax + az * az) - lerpf(w[2], w[5], t))
	# Natural shores wind about; the town has straight quays.
	return nearest + 16.0 * _hilly.get_noise_2d(x * 2.0, z * 2.0) * smoothstep(1.0, 1.5, _from_town(x, z))


func compute_height(x: float, z: float) -> float:
	var away: float = maxf(absf(x), absf(z))
	if away <= BLEND_FROM:
		return _town_height(x, z)
	var real: float = _real_height(x, z)
	# The Reuss is too narrow for the height model and flows on a little.
	if x < 0.0 and away < 1300.0 and lake_distance(x, z) < 0.0:
		return lerpf(_town_height(x, z), real, smoothstep(1100.0, 1300.0, away))
	return real if away >= BLEND_TO else lerpf(_town_height(x, z), real, smoothstep(BLEND_FROM, BLEND_TO, away))


func far_reach() -> float:
	return 7100.0


## Snow and tree line of the real heights, seen at 1:5.
func climb() -> float:
	return 1.5 / EXAGGERATION


func _real_height(x: float, z: float) -> float:
	return real_land.height_at(x, z)


func _load_real() -> void:
	real_land = RealLand.new(HEIGHTS, HEIGHTS_NEAR, REAL_LAKE, LEVEL, EXAGGERATION)


func _town_height(x: float, z: float) -> float:
	var d: float = lake_distance(x, z)
	if d < 0.0:
		return LEVEL - minf(-d * 0.24, lerpf(RIVER_DEPTH, LAKE_DEPTH, smoothstep(-40.0, 110.0, x)))
	var outside: float = smoothstep(1.0, 1.6, _from_town(x, z))
	var land: float = SHORE_RISE * smoothstep(0.0, 4.5, d) + 3.0 * smoothstep(15.0, 220.0, d)
	land += (_broad.get_noise_2d(x, z) * 0.5 + 0.5) * 34.0 * outside * smoothstep(40.0, 420.0, d) * (1.0 - 0.75 * smoothstep(150.0, 420.0, z) * smoothstep(1500.0, 600.0, z))
	# Hundreds of years of ploughing have made the fields smooth.
	var wild: float = 1.0 - 0.85 * fields.openness(x, z)
	land += _detail.get_noise_2d(x, z) * (0.25 + 1.6 * outside) * wild * smoothstep(4.0, 30.0, d)
	var ridge: float = (z - MUSEGG_Z) / 62.0
	land += MUSEGG_HEIGHT * exp(-ridge * ridge) * smoothstep(-345.0, -250.0, x) * smoothstep(120.0, 20.0, x)
	for hill: PackedFloat32Array in HILLS:
		var hx: float = (x - hill[0]) / hill[3]
		var hz: float = (z - hill[1]) / hill[3]
		land += hill[2] * exp(-hx * hx - hz * hz) * smoothstep(0.0, 60.0, d)
	return LEVEL + land


func water_level_at(x: float, z: float) -> float:
	return LEVEL - maxf(lake_distance(x, z) - 12.0, 0.0) * 0.5


func sea_height(height: float) -> float:
	return REAL_LAKE + (height - LEVEL) * REAL_SCALE / EXAGGERATION


func forest_at(x: float, z: float, height: float) -> float:
	var patches: float = _forest.get_noise_2d(x, z)
	var density: float = smoothstep(0.0, 0.18, patches - 0.10 + 0.25 * smoothstep(22.0, 60.0, height))
	# Fields around the town, no trees between the houses.
	# The road over the hill has an open view of the town.
	density *= smoothstep(25.0, 60.0, absf(z - 235.0) - 25.0) if x < -270.0 and z > 100.0 else 1.0
	return density * smoothstep(1.05, 1.5, _from_town(x, z)) * (1.0 - smoothstep(0.1, 0.8, fields.openness(x, z)))


func building_distance(x: float, z: float) -> float:
	return LucernePlan.distance_to_town(Vector2(x, z))


## The quays and the shore stay as they are.
func may_dig(_x: float, _z: float, height: float) -> float:
	return smoothstep(LEVEL + 1.2, LEVEL + 1.9, height)


func lone_tree_chance(x: float, z: float) -> float:
	return 0.012 if lake_distance(x, z) < 45.0 else 0.005


func outer_forest_at(x: float, z: float) -> bool:
	return compute_height(x, z) > LEVEL + 0.5


func boulder_spot(rng: RandomNumberGenerator) -> Vector2:
	var spot: Vector2 = super(rng)
	return spot if lake_distance(spot.x, spot.y) > -3.0 else Vector2(rng.randf_range(-500.0, -330.0), rng.randf_range(-400.0, 480.0))


## The Reuss is loudest at the mills below the town.
func running_water_near(at: Vector3) -> Vector4:
	var x: float = clampf(at.x, -500.0, -30.0)
	var z: float = remap(x, -260.0, -500.0, -6.0, -62.0) if x < -260.0 else -7.0
	return Vector4(x, LEVEL, clampf(at.z, z - 22.0, z + 22.0), lerpf(0.75, 0.25, smoothstep(-240.0, -60.0, x)))


func is_town() -> bool:
	return true


func sound_places() -> Dictionary[StringName, Array]:
	return {&"squares": LucernePlan.SQUARES.map(func(square: Vector3) -> Vector2: return Vector2(square.x, square.y)), &"smithy": [Vector2(-190, 70)],
		&"lake": [Vector2(110, 40), Vector2(150, -40), Vector2(80, 0)]}


func water_line() -> float:
	return LEVEL


func houses() -> Array[Dictionary]:
	return LucernePlan.houses()


func bell_position() -> Vector3:
	return on_ground(LucernePlan.HOFKIRCHE, 24.0)


func places() -> Dictionary:
	return {"Hill road": Vector2(-448, 262), "South gate": Vector2(-172, 140), "Market": Vector2(-112, -90), "Chapel bridge": Vector2(46, 72), "Church": Vector2(214, -170), "Wall": Vector2(-110, -196)}


## The river front of the north or the south quarter.
func shore(south: bool) -> ShoreLine:
	if _shores.is_empty():
		_shores = [ShoreLine.north(self), ShoreLine.south(self)]
	return _shores[int(south)]


## 1 on the edge of an oval around the town, less inside.
func _from_town(x: float, z: float) -> float:
	return Vector2((x + 70.0) / 290.0, (z + 45.0) / 225.0).length()


func _prepare() -> void:
	_setup_noise(_hilly, 0.0045, 2, 7)
	fields = FieldMap.new(self, FieldsPlan.BLOCKS, FieldsPlan.BUILDINGS, FieldsPlan.PADDOCKS, LucernePlan.distance_to_town)
	_load_real()


func _shape_land() -> void:
	_ground = TownGround.new(self)
	_ground.work()
	var grader := WayGrader.new(self)
	for street: Array in LucernePlan.STREETS:
		_add_way(grader, GradedWay.new(PackedVector2Array(street[1]), GradedWay.Kind.STREET, street[0], false))
	for road: PackedVector2Array in LucernePlan.ROADS:
		var way := GradedWay.new(road, GradedWay.Kind.CART, ROAD_HALF_WIDTH)
		way.dig = ROAD_DIG
		_add_way(grader, way)
	for lane: Array in GroundsPlan.LANES:
		var way := GradedWay.new(PackedVector2Array(lane[1]), GradedWay.Kind.FOOT, lane[0])
		# The south quarter is level: nothing to dig, and the land is ready sooner.
		if way.line[0].y > 0.0:
			_add_track(way)
		else:
			_add_way(grader, way)
	for track: Array in FieldsPlan.TRACKS:
		_add_track(GradedWay.new(PackedVector2Array(track[2]), track[0], track[1]))
	for lane: Array in GroundsPlan.RIVER_LANES:
		var front: ShoreLine = shore(lane[0])
		var course := PackedVector2Array()
		for i: int in range(front.nearest(lane[1]), front.nearest(lane[2]) + 1, 3):
			course.append(front.beside(i, GroundsPlan.RIVER_LANE_AWAY))
		_add_track(GradedWay.new(course, GradedWay.Kind.FOOT, GroundsPlan.RIVER_LANE_HALF))
	# A bench on the hill, with the town at one's feet.
	var road: GradedWay = ways[LucernePlan.STREETS.size()]
	var best: int = 0
	for i: int in road.line.size():
		if road.line[i].distance_to(HILL_BENCH) < road.line[best].distance_to(HILL_BENCH):
			best = i
	grader.add_rest(road, best, Vector2(0.5, -0.87))
	fields.lay_out()
	_ground.note_fields(fields)


func _add_way(grader: WayGrader, way: GradedWay) -> void:
	grader.grade(way)
	ways.append(way)


## Nobody has dug for the tracks between the fields: they lie on the land.
func _add_track(way: GradedWay) -> void:
	way.survey(self)
	for i: int in way.line.size():
		way.heights[i] = height_at(way.line[i].x, way.line[i].y)
	ways.append(way)


func _make_trodden_image() -> Image:
	var all: Array[GradedWay] = ways.duplicate()
	for square: Vector3 in LucernePlan.SQUARES:
		var middle := Vector2(square.x, square.y)
		all.append(GradedWay.new(PackedVector2Array([middle, middle + Vector2(0.1, 0.0)]), GradedWay.Kind.STREET, square.z, false))
	const TOWN := Rect2i(-365, -300, 520, 520)
	var picture: Image = Trodden.new().paint(all, _yard_distance, TOWN)
	_ground.paint_outside(picture, TOWN)
	return picture


## Bare ground between the houses.
func _yard_distance(x: float, z: float) -> float:
	var away: float = _ground.bare_distance(x, z)
	if away >= 0.0:
		return away
	return LucernePlan.yard_distance(x, z)


## The Reuss leaves the lake westwards.
func current_at(_x: float, _z: float) -> Vector2:
	return Vector2.LEFT
