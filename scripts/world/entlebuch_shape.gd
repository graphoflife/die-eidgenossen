class_name EntlebuchShape
extends TerrainShape
## The valley in the Entlebuch. It runs north-south in the west, the pass lies
## in the east.

const VALLEY_X: float = -290.0
const PASS_X: float = 430.0
const PASS_Z: float = -40.0
const PASS_HEIGHT: float = 350.0
const WEST_RIDGE_HEIGHT: float = 170.0
const FLOOR_HALF_WIDTH: float = 55.0
## The river widens into a small lake here.
const LAKE_CENTER := Vector2(-322.0, -133.0)
const LAKE_RADII := Vector2(36.0, 56.0)
const LAKE_BENCH := Vector2(-274.5, -147.0)
const LAKE_LEVEL: float = 5.3
const LAKE_DEPTH: float = 4.5
## Beyond the playable land follows the real one, south of Fluehli, at 1:5:
## Schrattenfluh in the west, Brienzer Rothorn and the Alps in the south.
const HEIGHTS: Image = preload("res://data/entlebuch_heights.png")
const HEIGHTS_NEAR: Image = preload("res://data/entlebuch_heights_near.png")
const REAL_ZERO: float = 800.0         ## metres above the sea
const EXAGGERATION: float = 2.0        ## 1 = true to nature
const BLEND_FROM: float = 540.0
const BLEND_TO: float = 1000.0
## No water further than this from the valley line, which saves a lot of maths.
const WATER_REACH: float = 95.0
## Half of the level strip of a lane and of a foot path.
const CART_HALF_WIDTH: float = 1.7
const FOOT_HALF_WIDTH: float = 1.3

## Also read by backdrop.gd.
var real_land: RealLand


## The valley, for scripts that only exist here.
static func valley() -> EntlebuchShape:
	return TerrainShape.shared() as EntlebuchShape


func valley_x(z: float) -> float:
	return VALLEY_X + 34.0 * sin(z * 0.0085) + 13.0 * sin(z * 0.023 + 1.0)


## The river winds a little inside its valley.
func river_x(z: float) -> float:
	return valley_x(z) + 7.0 * sin(z * 0.045 + 0.5) + 2.5 * sin(z * 0.11)


## Sideways distance from the middle of the river, square to the current.
func across_river(x: float, z: float) -> float:
	var bend: float = (river_x(z + 1.0) - river_x(z - 1.0)) * 0.5
	return (x - river_x(z)) / sqrt(1.0 + bend * bend)


func river_width(z: float) -> float:
	return 5.0 + 1.3 * sin(z * 0.031) + 0.9 * sin(z * 0.083 + 2.0)


## Pools and shallows take turns.
func river_depth(z: float) -> float:
	return 0.75 + 0.32 * sin(z * 0.052 + 1.0) + 0.15 * sin(z * 0.13)


## Height of the water surface. It falls to the north and is level in the lake,
## with a short rapid where the river enters and leaves.
func water_height(z: float) -> float:
	var in_lake: float = smoothstep(-58.0, -76.0, z) * smoothstep(-208.0, -190.0, z)
	return lerpf(z * 0.012 + 6.9, LAKE_LEVEL, in_lake)


## 0 in the middle of the lake, 1 at its shore.
func lake_ratio(x: float, z: float) -> float:
	var p := (Vector2(x, z) - LAKE_CENTER) / LAKE_RADII
	if p.length_squared() > 9.0:
		return 3.0
	var a: float = p.angle()
	return p.length() / (1.0 + 0.13 * sin(2.0 * a + 1.0) + 0.09 * sin(3.0 * a + 0.5) + 0.05 * sin(5.0 * a))


## Water surface near this spot; sinks away from the water, so dry land is dry.
func water_level_at(x: float, z: float) -> float:
	if absf(x - valley_x(z)) > WATER_REACH:
		return water_height(z) - 60.0
	var away: float = minf(absf(across_river(x, z)), maxf(lake_ratio(x, z) - 1.0, 0.0) * LAKE_RADII.x)
	return water_height(z) - maxf(away - 13.0, 0.0) * 0.5


## Height from the formula. Works anywhere, also outside the playable square.
func compute_height(x: float, z: float) -> float:
	var away: float = maxf(absf(x), absf(z))
	if away >= BLEND_TO:
		return real_land.height_at(x, z)
	var height: float = _natural_height(x, z)
	if away > BLEND_FROM:
		return lerpf(height, real_land.height_at(x, z), smoothstep(BLEND_FROM, BLEND_TO, away))
	return hamlet.levelled(Vector2(x, z), height)


## The mountains around are drawn at 1:5 and twice as high.
func sea_height(height: float) -> float:
	return REAL_ZERO + height * RealLand.SCALE / EXAGGERATION


## 0 = open meadow, 1 = dense forest.
func forest_at(x: float, z: float, height: float) -> float:
	var from_stream: float = absf(x - valley_x(z))
	var patches: float = _forest.get_noise_2d(x, z)
	var bias: float = lerpf(-0.45, 0.24, smoothstep(45.0, 190.0, from_stream))
	var density: float = smoothstep(-0.03, 0.17, patches + bias)
	density *= 1.0 - smoothstep(TREE_LINE - 50.0, TREE_LINE + 15.0, height + patches * 40.0)
	return density * smoothstep(12.0, 34.0, building_distance(x, z))


func _natural_height(x: float, z: float) -> float:
	var d: float = x - valley_x(z)
	var side: float = absf(d)
	var height: float = z * 0.012 + 8.0 + 3.0 * smoothstep(8.0, FLOOR_HALF_WIDTH, side)
	if d > 0.0:
		var away: float = absf(z - PASS_Z)
		var crest: float = PASS_HEIGHT + 105.0 * smoothstep(50.0, 330.0, away)
		var run: float = PASS_X - valley_x(z) - FLOOR_HALF_WIDTH
		var t: float = clampf((d - FLOOR_HALF_WIDTH) / run, 0.0, 1.0)
		height += crest * lerpf(t, smoothstep(0.0, 1.0, t), 0.6)
		if x > PASS_X:
			height -= 0.42 * (sqrt((x - PASS_X) ** 2 + 1600.0) - 40.0) * smoothstep(1500.0, 300.0, x - PASS_X)
	else:
		var t: float = clampf((side - FLOOR_HALF_WIDTH) / 560.0, 0.0, 1.0)
		height += WEST_RIDGE_HEIGHT * smoothstep(0.0, 1.0, t)
	var rough: float = smoothstep(25.0, 170.0, side)
	height += _broad.get_noise_2d(x, z) * 46.0 * rough
	height += _detail.get_noise_2d(x, z) * (0.5 + 4.5 * rough) * smoothstep(5.0, 22.0, side)
	if side > WATER_REACH:
		return height
	var lake: float = lake_ratio(x, z)
	if lake < 1.8:
		var bowl: float = LAKE_LEVEL + (-LAKE_DEPTH * (1.0 - lake) if lake < 1.0 else (lake - 1.0) * 2.4)
		height = lerpf(bowl, height, smoothstep(1.0, 1.75, lake))
	var bed: float = water_height(z) - river_depth(z)
	if bed < height:
		height = lerpf(height, bed, exp(-pow(across_river(x, z) / river_width(z), 2.0)))
	return height


func far_reach() -> float:
	return 7100.0


func building_distance(x: float, z: float) -> float:
	return hamlet.building_distance(x, z)


func may_dig(x: float, z: float, height: float) -> float:
	var free: float = smoothstep(0.2, 1.6, building_distance(x, z)) * smoothstep(5.6, 7.4, Vector2(x, z).distance_to(Ways.shared().shelter))
	return free * smoothstep(0.25, 0.9, height - water_level_at(x, z))


func is_free(x: float, z: float, margin: float) -> bool:
	return super(x, z, margin) and Vector2(x, z).distance_to(Ways.shared().shelter) >= 5.0 + margin


func lone_tree_chance(x: float, z: float) -> float:
	var lake: float = lake_ratio(x, z)
	return 0.045 if lake > 1.12 and lake < 1.7 else 0.006


func outer_forest_at(x: float, z: float) -> bool:
	return absf(x - valley_x(z)) >= 45.0


## Every fifth boulder lies along the stream.
func boulder_spot(rng: RandomNumberGenerator) -> Vector2:
	var spot: Vector2 = super(rng)
	if rng.randf() < 0.2:
		spot.x = river_x(spot.y) + rng.randfn(0.0, 4.2)
	return spot


## The river plays from its nearest point; the still lake is almost silent.
func running_water_near(at: Vector3) -> Vector4:
	var best := Vector3(river_x(at.z), water_height(at.z), at.z)
	for step: int in range(-6, 7):
		var z: float = clampf(at.z + step * 6.0, -500.0, 500.0)
		if z > -190.0 and z < -76.0:
			continue
		var point := Vector3(river_x(z), water_height(z), z)
		if point.distance_squared_to(at) < best.distance_squared_to(at):
			best = point
	return Vector4(best.x, best.y, best.z, 0.16 if best.z > -190.0 and best.z < -76.0 else 1.0)


func bell_position() -> Vector3:
	return on_ground(hamlet.sites[&"chapel"].at, 7.0)


func is_still_water(x: float, z: float) -> bool:
	return lake_ratio(x, z) < 1.1


func stony_at(height: float) -> float:
	return smoothstep(RockField.PASS_FROM, RockField.PASS_TO, height)


func barns() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for id: StringName in [&"hut_barn", &"brook_barn", &"slope_barn"]:
		result.append(on_ground(hamlet.sites[id].at, 1.2))
	return result


func places() -> Dictionary:
	var known: Ways = Ways.shared()
	var last: int = known.trail.size() - 1
	return {"Hamlet": Vector2(-212, 78), "Bridge": known.trail[known.nearest_index(known.trail, known.crossings[0]) - 5],
		"Shelter": known.shelter_turn(), "Pass": known.trail[last - 6]}


func _prepare() -> void:
	real_land = RealLand.new(HEIGHTS, HEIGHTS_NEAR, REAL_ZERO, 8.0, EXAGGERATION)
	hamlet = OldHamletPlan.new()
	hamlet.level_plots(_natural_height)


func _shape_land() -> void:
	var grader := WayGrader.new(self)
	for lane: Array in hamlet.lanes:
		var way := GradedWay.new(PackedVector2Array(lane[1]), lane[0], CART_HALF_WIDTH if lane[0] == GradedWay.Kind.CART else FOOT_HALF_WIDTH)
		grader.grade(way)
		ways.append(way)
	# A bench by the lake.
	var lane: GradedWay = ways[0]
	grader.add_rest(lane, Ways.shared().nearest_index(lane.line, LAKE_BENCH), Vector2.LEFT)
	Ways.shared().shape_land(self, grader)


func _add_water(levels: PackedFloat32Array) -> void:
	Ways.shared().add_water(levels)


func _make_trodden_image() -> Image:
	return Trodden.new().paint(ways, hamlet.building_distance, hamlet.area())
