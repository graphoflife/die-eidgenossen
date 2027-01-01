class_name ValleyShape
extends TerrainShape
## The valley of "The closed road": a shelf high above the land outside, with walls all
## around. Five ways lead out and none quite does: road, lake, cliff, gorge, snow.
## Points and lines: ValleyPlan. The square lies at LEVEL; other heights are counted from there.

const LEVEL: float = 20.0
const OUTSIDE: float = -200.0
## The river out there, half its width, and how far its level valley reaches.
const FAR_RIVER_LEVEL: float = -212.0
const FAR_RIVER_HALF: float = 24.0
const FAR_VALLEY := Vector2(90.0, 620.0)
const RIVER_CELL: float = 80.0
const RIVER_GRID_HALF: float = 6400.0
const FAR_HILLS: float = 190.0
const LAKE_LEVEL: float = -6.0
const LAKE_RADII := Vector2(80.0, 50.0)
const LAKE_DEPTH: float = 7.0
## Terrace in the east through which the gorge is cut.
const TERRACE: float = 23.0
const GORGE_WIDE := Vector2(9.0, 13.0)    ## at the spruce, elsewhere
const SADDLE: float = 125.0
## Metres from the foot of the meadow slope up to the saddle.
const MEADOW_SLOPE: float = 172.0
const FALL_HIGH: float = 23.0
## Snow lies from here on all year.
const SNOW: float = 50.0
## Heights count so many times for the climate, so that woods end below the snow.
const CLIMATE: float = 5.2

## The walls clockwise from the west: [direction from the middle in degrees, height, metres from the
## foot to the crest, metres of level ground on top, how rough 0-1]. High and jagged in the north; low
## and green in the south, for the light; low above the rockfall, where the evening sun comes in.
const WALLS: Array[Array] = [
	[-180.0, 58.0, 58.0, 6.0, 0.4], [-172.0, 40.0, 50.0, 10.0, 0.4], [-162.0, 48.0, 56.0, 10.0, 0.6], [-148.0, 128.0, 90.0, 4.0, 1.0], [-134.0, 150.0, 110.0, 3.0, 1.0], [-122.0, 214.0, 138.0, 2.0, 1.0],
	[-110.0, 176.0, 140.0, 2.0, 1.0], [-101.0, 226.0, 160.0, 2.0, 1.0], [-91.0, 168.0, 165.0, 8.0, 0.8], [-82.0, 150.0, 165.0, 12.0, 0.7], [-68.0, 218.0, 160.0, 2.0, 1.0], [-56.0, 158.0, 122.0, 2.0, 1.0],
	[-42.0, 192.0, 104.0, 2.0, 1.0], [-20.0, 120.0, 74.0, 4.0, 0.9], [8.0, 96.0, 62.0, 6.0, 0.6], [32.0, 80.0, 40.0, 8.0, 0.5], [50.0, 70.0, 44.0, 10.0, 0.4], [64.0, 44.0, 72.0, 14.0, 0.1], [84.0, 36.0, 78.0, 18.0, 0.0],
	[106.0, 40.0, 66.0, 18.0, 0.1], [118.0, 46.0, 26.0, 26.0, 0.1], [130.0, 45.0, 13.0, 32.0, 0.0], [140.0, 46.0, 28.0, 26.0, 0.1], [152.0, 48.0, 72.0, 14.0, 0.1], [170.0, 62.0, 66.0, 8.0, 0.4], [180.0, 58.0, 58.0, 6.0, 0.4]]
const MIDDLE := Vector2(0.0, 30.0)
## Further out there is only the land below.
const SHELF := Rect2(-560.0, -640.0, 1120.0, 1180.0)
## Metres between the stored distances to the level ground.
const CELL: float = 8.0
## Height of the brook's water at each of its points, and of the snow slope: steep, a bend, the hump, a flat end.
const BROOK_LEVELS: Array[float] = [29.0, 5.0, 4.5, 2.5, 1.0, 0.0, -1.4, -2.0, -2.6, -2.8, -4.0, -5.0, -6.0]
const SKI_LEVELS: Array[float] = [125.0, 111.0, 95.0, 82.0, 72.0, 61.0, 54.0, 53.0]
## Groups in the meadows: kind, place, how many. Never in a sight line from the well.
const TREE_GROUPS: Array[Array] = [["birch", Vector2(-92, -48), 4], ["ash", Vector2(92, -52), 3], ["maple", Vector2(-54, 104), 3], ["birch", Vector2(-168, -16), 3], ["ash", Vector2(-176, 62), 4],
	["birch", Vector2(128, 66), 5], ["maple", Vector2(150, 44), 2], ["beech", Vector2(-40, 158), 4], ["birch", Vector2(0, 176), 3], ["maple", Vector2(166, -112), 3], ["beech", Vector2(-20, -84), 3]]
const WAYS_OUT: Array[StringName] = [&"rockfall", &"outlet", &"cliff_top", &"far_side", &"saddle"]
## Half width of the open strip towards each of them: at the well, at its end.
const VIEW_HALF := Vector2(17.0, 34.0)
const KEPT: float = 1.5
## Here a fir hung its boughs across the view on the way through the wood.
const BOUGH := Vector2(-132.0, -91.0)
## Ledges in the cliff: [direction from the middle in degrees, height]. Each lies aside of the one below it, so
## that the line for a hook from one to the next is free and never steeper than half a right angle.
const LEDGES: Array[Vector2] = [Vector2(127.0, 10.0), Vector2(130.6, 21.0), Vector2(127.0, 32.0)]
## Where the way over the ledges ends: a level rim instead of the round shoulder.
const LEDGE_RIM := Vector2(133.0, 43.0)
const LEDGE_HALF_LONG: float = 9.5
## Of the cliff's height so much above and below the ledge goes into its depth: about 3.5 m.
const LEDGE_BAND := Vector2(8.0, 4.0)
const LEDGE_RISE: float = 2.0
## Between these distances from the middle the cliff stands.
const CLIFF := Vector2(190.0, 224.0)
## So far under the crest of the walls the land outside begins.
const BELOW_CREST: float = 14.0
const SKI_HUMP := Vector2(-104.0, -372.0)

## Form of the mountains, see AlpForm.LOOKS.
static var mountains: StringName = &"high"

var _alps: AlpForm
var _town := TownPlaces.new("res://data/valley/town_places.json")
var _floor: PackedVector2Array
var _to_floor: PackedFloat32Array
## Passages under the rock; the first one is the outlet of the lake.
var covered: Array[CoveredWay] = []
var _outlet_box: Rect2
## Every spot of level ground on the ledges of the cliff.
var _ledge_cells: Array[Vector2i] = []
## Squares of KEPT metres with a boulder, wall or hedge of the meadows on them.
var _kept: Dictionary[Vector2i, bool] = {}
var _lake_box: Rect2
## For each whole degree from -180 on: the first of the WALLS at or beyond it. All of them lie at whole degrees.
var _wall_of := PackedInt32Array()
var _to_river: PackedFloat32Array
var _river_columns: int = int(2.0 * RIVER_GRID_HALF / RIVER_CELL) + 1
var _columns: int
var _boxes: Dictionary[StringName, Rect2] = {}
var _lines: Dictionary[StringName, PackedVector2Array] = {}
## Height of each point of a line, if it has any.
var _levels: Dictionary[StringName, PackedFloat32Array] = {}
var _at: Dictionary[StringName, Vector2] = {}


func _prepare() -> void:
	turf_holds = AlpForm.LOOKS[mountains].turf
	_wall_of.clear()
	for degree: int in range(-180, 181):
		_wall_of.append(maxi(WALLS.find_custom(func(wall: Array) -> bool: return wall[0] >= degree), 1))
	for id: String in ValleyPlan.points():
		_at[StringName(id)] = ValleyPlan.point(id)
	# Short grass where the small aeroplane rolls.
	var meadow: Vector2 = (_at[&"meadow_start"] + _at[&"meadow_end"]) * 0.5
	grazed = Vector4(meadow.x, meadow.y, 62.0, 0.8)
	# And where the helicopter stands.
	grazed_too = Vector4(_at[&"heli_place"].x, _at[&"heli_place"].y, 14.0, 0.92)
	_round_off(&"road", [])
	_round_off(&"brook", BROOK_LEVELS, true)
	_round_off(&"ski", SKI_LEVELS)
	_round_off(&"far_river", [])
	for id: StringName in _lines:
		var box := Rect2(_lines[id][0], Vector2.ZERO)
		for point: Vector2 in _lines[id]:
			box = box.expand(point)
		_boxes[id] = box.grow(26.0)
	for id: String in ValleyPlan.caves():
		covered.append(CoveredWay.new(id, ValleyPlan.caves()[id]))
	_outlet_box = covered[0].box
	# Beyond it lake_ratio() is always more than 1.6: 160 m are two radii of the lake, less its wandering shore.
	_lake_box = Rect2(_at[&"lake"], Vector2.ZERO).expand(_at[&"lake"] + Vector2(40, 12)).expand(_at[&"outlet"]).grow(160.0)
	_keep_free()
	_floor = ValleyPlan.floor_ring()
	_columns = int(SHELF.size.x / CELL) + 1
	# Every point against every line: a second on all cores, so it is kept like the land.
	var store: LandStore = LandStore.open(["valley distances", TerrainShape.place])
	_to_floor = store.recall(&"floor", func() -> PackedFloat32Array: return _run_rows(_measure_row, int(SHELF.size.y / CELL) + 1))
	_to_river = store.recall(&"river", func() -> PackedFloat32Array: return _run_rows(_measure_river_row, _river_columns))
	store.close()
	_alps = AlpForm.new(mountains, _ridges, _broad, MIDDLE, _crest_at)


## Where the level ground ends in a direction, and where the crest runs, metres from the middle.
func _crest_at(degrees: float) -> Vector2:
	var way := Vector2.from_angle(deg_to_rad(degrees))
	var foot: float = 60.0
	while foot < 520.0 and _distance_to_floor(MIDDLE + way * foot) < 0.0:
		foot += 4.0
	return Vector2(foot, foot + float(_wall_towards(degrees)[1]) * float(AlpForm.LOOKS[mountains].back))


func _keep_free() -> void:
	_keep(BOUGH, 4.5)
	_keep(ValleyPlan.point("heli_place"), 13.0)
	for group: String in ValleyPlan.boulders():
		for stone: Array in ValleyPlan.boulders()[group]:
			_keep(Vector2(stone[0], stone[1]), float(stone[2]) + 1.2)
	for kind: String in ["walls", "hedges"]:
		for id: String in ValleyPlan.meadow_lines(kind):
			for at: Vector2 in GradedWay.even_steps(ValleyPlan.meadow_line(kind, id), KEPT, true):
				_keep(at, 1.6)


func _keep(at: Vector2, reach: float) -> void:
	var from := Vector2i(((at - Vector2.ONE * reach) / KEPT).floor())
	var to := Vector2i(((at + Vector2.ONE * reach) / KEPT).floor())
	for x: int in range(from.x, to.x + 1):
		for z: int in range(from.y, to.y + 1):
			_kept[Vector2i(x, z)] = true


func _measure_row(row: int) -> void:
	var line := PackedFloat32Array()
	for i: int in _columns:
		var at: Vector2 = SHELF.position + Vector2(i, row) * CELL
		var nearest: float = INF
		for k: int in _floor.size():
			nearest = minf(nearest, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, _floor[k], _floor[(k + 1) % _floor.size()])))
		line.append(sqrt(nearest) * (-1.0 if Geometry2D.is_point_in_polygon(at, _floor) else 1.0))
	_rows[row] = line


## Rounds the bends of a line and lets its levels run along, so that no slope has kinks.
func _round_off(id: StringName, levels: Array[float], begins_with_fall: bool = false) -> void:
	var points: PackedVector2Array = ValleyPlan.line(id)
	var high := PackedFloat32Array(levels)
	high.resize(points.size())
	# Rounded off, a fall would become a slope: lip and foot stay where they are.
	var lip: Vector2 = points[0]
	if begins_with_fall:
		points.remove_at(0)
		high.remove_at(0)
	for turn: int in 2:
		var next := PackedVector2Array([points[0]])
		var next_high := PackedFloat32Array([high[0]])
		for i: int in points.size() - 1:
			for share: float in [0.25, 0.75]:
				if (i > 0 or share > 0.5) and (i < points.size() - 2 or share < 0.5):
					next.append(points[i].lerp(points[i + 1], share))
					next_high.append(lerpf(high[i], high[i + 1], share))
		next.append(points[-1])
		next_high.append(high[-1])
		points = next
		high = next_high
	if begins_with_fall:
		points.insert(0, lip)
		high.insert(0, levels[0])
	_lines[id] = points
	_levels[id] = high


## The brook and its water, for whoever draws it.
func brook() -> PackedVector2Array:
	return _lines[&"brook"]


func brook_levels() -> PackedFloat32Array:
	return _levels[&"brook"]


## Metres to the middle of the brook.
func brook_distance(at: Vector2) -> float:
	return _along(&"brook", at).x


func variant() -> StringName:
	return mountains


func rock_look() -> Dictionary:
	return _alps.look.rock


func climate_share() -> float:
	return CLIMATE


func snow_line() -> float:
	return LEVEL + SNOW


## The square at about 900 m, the saddle at about 2300 m: plants and animals change with every step upwards.
func sea_height(height: float) -> float:
	return 900.0 + (height - LEVEL) * 11.0


# --- Heights ---------------------------------------------------------------------

func compute_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	if not SHELF.has_point(at):
		return LEVEL + _outside(at)
	var out: float = _distance_to_floor(at)
	var ground: float = _floor_height(at)
	var wall: Array = _wall_towards(rad_to_deg((at - MIDDLE).angle()))
	# Scree and meadow rise in a curve before the wall begins. Not at the cliff: it stands straight.
	var soft: float = smoothstep(22.0, 60.0, wall[1])
	ground += 13.0 * soft * pow(smoothstep(-46.0, 14.0, out), 2.0)
	var height: float = ground
	if out > 0.0:
		height = _wall_height(at, out, ground, wall)
	if at.y < -84.0:
		height = _snow_side(at, out, height, ground)
	height = _gap(at, height)
	height = _small_places(at, height)
	height = _lake_bed(at, height)
	return LEVEL + _brook_bed(at, height)


## The ground inside the walls: a square, rolling meadows around it, the terrace in the east.
func _floor_height(at: Vector2) -> float:
	var wild: float = smoothstep(58.0, 120.0, (at * Vector2(1.0, 1.15)).length())
	var broad: float = _broad.get_noise_2d(at.x * 1.7, at.y * 1.7)
	var height: float = broad * 9.0 * wild
	# Three terraces, one above the other, towards the north-west.
	var up: float = (-at.y * 0.8 - at.x * 0.6) + broad * 34.0
	height += (2.6 * smoothstep(74.0, 86.0, up) + 2.8 * smoothstep(122.0, 136.0, up) + 3.0 * smoothstep(172.0, 188.0, up)) * wild * smoothstep(-268.0, -210.0, at.x)
	height -= 4.4 * smoothstep(14.0, 90.0, at.y) * smoothstep(-130.0, -30.0, at.x) * smoothstep(210.0, 130.0, at.x)
	height += TERRACE * smoothstep(134.0, 224.0, at.x - 0.22 * at.y) * smoothstep(104.0, 44.0, at.y)
	# The far side of the gorge stands higher, so that one sees it from the well.
	height += 3.5 * smoothstep(211.0, 224.0, at.x) * smoothstep(30.0, 0.0, at.y)
	height += 9.0 * smoothstep(46.0, 4.0, at.distance_to(_at[&"hump"]))
	height -= 7.0 * smoothstep(38.0, 8.0, at.distance_to(_at[&"old_hollow"]))
	# Dips and swells, so that every fifty metres something new comes into sight.
	height += _broad.get_noise_2d(at.x * 5.0 + 40.0, at.y * 5.0) * 6.0 * wild
	return height + _detail.get_noise_2d(at.x, at.y) * 0.7 * wild


## Metres outside the level ground, negative inside. The edge wanders in and out.
func _distance_to_floor(at: Vector2) -> float:
	var grid: Vector2 = (at - SHELF.position) / CELL
	var i: int = mini(int(grid.y), int(SHELF.size.y / CELL) - 1) * _columns + mini(int(grid.x), _columns - 2)
	var right: float = grid.x - int(grid.x)
	var far: float = lerpf(lerpf(_to_floor[i], _to_floor[i + 1], right), lerpf(_to_floor[i + _columns], _to_floor[i + _columns + 1], right), grid.y - int(grid.y))
	# Not where the story needs its exact place.
	var free: float = smoothstep(30.0, 70.0, minf(at.distance_to(_at[&"cliff_foot"]), minf(at.distance_to(_at[&"rockfall"]), at.distance_to(_at[&"outlet"]))))
	return far + _broad.get_noise_2d(at.x * 3.4 + 300.0, at.y * 3.4) * 34.0 * free


func _wall_height(at: Vector2, out: float, ground: float, wall: Array) -> float:
	# The cliff with its ledges, and what fell onto the road, keep their exact place.
	var free: float = smoothstep(26.0, 58.0, wall[1]) * minf(smoothstep(80.0, 150.0, at.distance_to(_at[&"cliff_foot"])), smoothstep(60.0, 130.0, minf(at.distance_to(_at[&"rockfall"]), at.distance_to(_at[&"outlet"]))))
	if free <= 0.0:
		return _plain_wall(at, out, ground, wall)
	var alp: float = _alps.height(at, out, ground, wall, _outside(at))
	return alp if free >= 1.0 else lerpf(_plain_wall(at, out, ground, wall), alp, free)


func _plain_wall(at: Vector2, out: float, ground: float, wall: Array) -> float:
	var wide: float = wall[1]
	var wildness: float = wall[3]
	# Ribs and gullies.
	var rough: float = (_ridges.get_noise_2d(at.x * 6.0, at.y * 6.0) * 0.6 + _detail.get_noise_2d(at.x, at.y) * 0.35) * smoothstep(0.0, 24.0, out)
	var up: float = clampf(out / wide + rough * 0.10, 0.0, 1.0)
	# The higher the steeper, until the top rounds off.
	var share: float = lerpf(up, lerpf(up * up, smoothstep(0.0, 1.0, up), 0.6), smoothstep(22.0, 60.0, wide))
	var crest: float = wall[0] * (1.0 + rough * 0.42 * wildness)
	var height: float = lerpf(ground, crest, share)
	var beyond: float = out - wide - float(wall[2])
	if beyond > 0.0:
		var fall: float = clampf(beyond / lerpf(70.0, 150.0, smoothstep(60.0, 190.0, wall[0])) + rough * 0.12, 0.0, 1.0)
		height = lerpf(crest, _outside(at), lerpf(smoothstep(0.0, 1.0, fall), sqrt(fall), 0.5))
	return height


## Height, metres to the crest, level metres on top, roughness.
func _wall_towards(degrees: float) -> Array:
	# Due west the angle may come out a hair above 180.
	var i: int = _wall_of[mini(ceili(degrees) + 180, 360)]
	var a: Array = WALLS[i - 1]
	var b: Array = WALLS[i]
	var share: float = smoothstep(a[0], b[0], degrees)
	return [lerpf(a[1], b[1], share), lerpf(a[2], b[2], share), lerpf(a[3], b[3], share), lerpf(a[4], b[4], share)]


## The wide world below, and great mountains behind it.
func _outside(at: Vector2) -> float:
	var away: float = at.length()
	var height: float = OUTSIDE + _broad.get_noise_2d(at.x * 0.5, at.y * 0.5) * 30.0
	var from_river: float = far_river_distance(at)
	if from_river < FAR_VALLEY.x * 2.0:
		height = lerpf(FAR_RIVER_LEVEL + 5.0, height, smoothstep(FAR_RIVER_HALF + 8.0, FAR_VALLEY.x * 2.0, from_river))
		height = lerpf(FAR_RIVER_LEVEL - 4.0, height, smoothstep(FAR_RIVER_HALF - 6.0, FAR_RIVER_HALF + 6.0, from_river))
	# Hills in layers behind its banks.
	height += FAR_HILLS * smoothstep(FAR_VALLEY.x, FAR_VALLEY.y, from_river) * smoothstep(420.0, 1000.0, away) * smoothstep(-0.15, 0.45, _broad.get_noise_2d(at.x * 0.33 + 90.0, at.y * 0.6))
	if away < 900.0:
		return height
	# Bent out of line by a second noise, or all summits would be cones.
	var bend: float = _broad.get_noise_2d(at.x * 0.35, at.y * 0.35) * 300.0
	var peaks: float = 0.5 + 0.5 * _ridges.get_noise_2d(at.x * 0.4 + 700.0 + bend, at.y * 0.32 - bend)
	var ribs: float = _ridges.get_noise_2d(at.x * 2.2, at.y * 2.2) * 34.0 * smoothstep(0.35, 0.75, peaks)
	return height + (480.0 * pow(peaks, 1.5) + ribs) * smoothstep(900.0, 3600.0, away) * smoothstep(FAR_VALLEY.x, FAR_VALLEY.y * 1.4, from_river) + 240.0 * smoothstep(3000.0, 6000.0, away) * peaks


## The river far below, for whoever draws it.
func far_river() -> PackedVector2Array:
	return _lines[&"far_river"]


func far_river_distance(at: Vector2) -> float:
	var grid: Vector2 = (at + Vector2.ONE * RIVER_GRID_HALF) / RIVER_CELL
	if grid.x < 0.0 or grid.y < 0.0 or grid.x >= _river_columns - 1 or grid.y >= _river_columns - 1:
		return FAR_VALLEY.y * 2.0
	var i: int = int(grid.y) * _river_columns + int(grid.x)
	var right: float = grid.x - int(grid.x)
	var rough: float = lerpf(lerpf(_to_river[i], _to_river[i + 1], right), lerpf(_to_river[i + _river_columns], _to_river[i + _river_columns + 1], right), grid.y - int(grid.y))
	# Its banks need the true distance, the hills do not.
	return rough if rough > FAR_VALLEY.x * 2.0 + RIVER_CELL else _along(&"far_river", at).x


func _measure_river_row(row: int) -> void:
	var line := PackedFloat32Array()
	for i: int in _river_columns:
		line.append(_along(&"far_river", Vector2(i, row) * RIVER_CELL - Vector2.ONE * RIVER_GRID_HALF).x)
	_rows[row] = line


## Two things in the north: the meadow slope up to the saddle, and the snow slope beyond it.
func _snow_side(at: Vector2, out: float, height: float, ground: float) -> float:
	var saddle: Vector2 = _at[&"saddle"]
	var beyond: float = smoothstep(saddle.y + 14.0, saddle.y - 12.0, at.y)
	var climbed: float = height
	if beyond < 1.0 and out > 0.0:
		var up: float = clampf((-104.0 - at.y) / MEADOW_SLOPE, 0.0, 1.0)
		var waves: float = _broad.get_noise_2d(at.x * 3.0, at.y * 3.0) * 5.0 * smoothstep(0.0, 0.2, up) * smoothstep(1.0, 0.85, up)
		var slope: float = lerpf(ground, SADDLE, lerpf(up, smoothstep(0.0, 1.0, up), 0.35)) + waves
		var aside: float = absf(at.x - lerpf(76.0, saddle.x, up))
		climbed = lerpf(slope, height, smoothstep(lerpf(66.0, 40.0, up), lerpf(140.0, 150.0, up), aside))
	if beyond <= 0.0:
		return climbed
	var near: Vector2 = _along(&"ski", at) if _boxes[&"ski"].grow(136.0).has_point(at) else Vector2(INF, 0.0)
	if near.x > 160.0:
		return lerpf(climbed, height, beyond)
	var low: float = _outside(at)
	# A trough between two rounded ridges, opening out towards the end. It ends as if cut off.
	var open: float = smoothstep(-130.0, -250.0, at.x)
	var past: float = smoothstep(0.0, 22.0, (at - _at[&"abyss"]).dot(Vector2(-0.95, -0.32)))
	var trough: float = near.y + lerpf(0.012, 0.003, open) * pow(minf(near.x, 46.0), 2.0)
	var from_hump: Vector2 = at - SKI_HUMP
	trough += 2.4 * smoothstep(15.0, 0.0, from_hump.x) * smoothstep(-4.0, 0.0, from_hump.x) * smoothstep(14.0, 8.0, absf(from_hump.y))
	trough = lerpf(trough, low, past)
	var ridge: float = lerpf(trough, low, smoothstep(46.0, 150.0, near.x))
	return lerpf(climbed, lerpf(trough, maxf(height, ridge), smoothstep(28.0, 84.0, near.x)), beyond)


## The road's gap in the western wall, and what fell into it.
func _gap(at: Vector2, height: float) -> float:
	if at.x > -215.0 or absf(at.y - 10.0) > 90.0:
		return height
	var off: float = _along(&"road", at).x
	var road: float = lerpf(3.0, -8.0, smoothstep(-300.0, -430.0, at.x))
	# Outside it runs on over a spur of rock.
	height = lerpf(road, height, maxf(smoothstep(7.0, 26.0, off), smoothstep(-255.0, -215.0, at.x)))
	return maxf(height, _heap_top(at, road))


## Top of the rubble, metres above the square; far below the ground where there is none.
## A cone from the scar in the north down across the road, as steep as broken rock lies.
func _heap_top(at: Vector2, road: float) -> float:
	var fallen: Vector2 = at - _at[&"rockfall"]
	var face: Vector2 = _at[&"rock_face"]
	var beside: float = absf(at.y - face.y)
	# Ragged, and longer towards the valley: nobody has heaped this up.
	var out: float = (fallen.x * 0.8 if fallen.x > 0.0 else fallen.x * -1.2) + _broad.get_noise_2d(at.x * 7.0, at.y * 7.0) * 12.0
	var top: float = road + FALL_HIGH + maxf(-fallen.y, 0.0) * 0.15 + _detail.get_noise_2d(at.x * 2.5, at.y * 2.5) * 6.0
	top -= maxf(out - 5.0, 0.0) * 0.95 + maxf(fallen.y - 14.0, 0.0) * 0.5
	# On the road people have begun to clear it away: level ground before and behind,
	# upright only close to the passage.
	for side: int in 2:
		var over: float = face.x - at.x if side == 0 else at.x - _at[&"rock_through"].x
		var aside: float = maxf(beside - (8.0 if side == 0 else 6.0), 0.0)
		var upright: float = 8.0 * smoothstep(0.0, 1.2, over) + 2.6 * maxf(over - 1.2, 0.0)
		top = minf(top, road - 1.0 + maxf(1.25 * aside, upright + smoothstep(0.0, 0.5, over)))
	return top


## Does rubble of the rockfall lie here?
func is_rubble(at: Vector2) -> bool:
	if absf(at.x + 292.0) > 64.0 or absf(at.y - 6.0) > 74.0:
		return false
	var road: float = lerpf(3.0, -8.0, smoothstep(-300.0, -430.0, at.x))
	var top: float = _heap_top(at, road)
	return top > road + 0.4 and ground_before(at) - LEVEL < top + 1.2


## A rock that looks out over the valley from the edge of the terrace.
func _small_places(at: Vector2, height: float) -> float:
	var off: Vector2 = at - _at[&"lookout"]
	var away: float = (off * Vector2(1.0, 0.8)).length()
	if away > 24.0:
		return height
	# Steep towards the valley, a ramp from behind.
	return height + 6.0 * smoothstep(lerpf(9.0, 24.0, smoothstep(-6.0, 10.0, off.x)), 5.0, away)


func _lake_bed(at: Vector2, height: float) -> float:
	if not _lake_box.has_point(at):
		return height
	var ratio: float = lake_ratio(at)
	if ratio > 1.6:
		return height
	# Shallow at the town, deep along the wall where the water leaves.
	var deep: float = LAKE_DEPTH * lerpf(0.55, 1.0, smoothstep(-30.0, 70.0, (at - _at[&"lake"]).dot(Vector2(0.95, 0.3))))
	var bed: float = LAKE_LEVEL - deep * smoothstep(1.0, 0.55, ratio)
	bed = lerpf(bed, LAKE_LEVEL + 1.5, smoothstep(13.0, 5.0, at.distance_to(_at[&"island"])))
	return lerpf(bed, maxf(height, LAKE_LEVEL + 1.1), smoothstep(1.0, 1.4, ratio))


## 0 in the middle of the lake, 1 at the shore; a bay reaches to the outlet.
func lake_ratio(at: Vector2) -> float:
	var middle: Vector2 = _at[&"lake"]
	var bay: Vector2 = Geometry2D.get_closest_point_to_segment(at, middle + Vector2(40, 12), _at[&"outlet"])
	var wander: float = _broad.get_noise_2d(at.x * 4.0, at.y * 4.0) * 0.30 + _detail.get_noise_2d(at.x, at.y) * 0.06
	return minf(((at - middle) / LAKE_RADII).length(), at.distance_to(bay) / lerpf(26.0, 13.0, smoothstep(100.0, 170.0, at.x))) + wander * smoothstep(20.0, 60.0, at.distance_to(_at[&"outlet"]))


func _brook_bed(at: Vector2, height: float) -> float:
	if not _boxes[&"brook"].has_point(at):
		return height
	var from_lake: float = lake_ratio(at)
	if from_lake < 0.95:
		return height
	var near: Vector2 = _along(&"brook", at)
	var from_spruce: float = absf(at.y - _at[&"spruce"].y)
	var in_gorge: float = smoothstep(150.0, 180.0, at.x) * smoothstep(60.0, 30.0, at.y)
	var wide: float = lerpf(2.2, lerpf(GORGE_WIDE.x, GORGE_WIDE.y, smoothstep(6.0, 30.0, from_spruce)) * 0.5, in_gorge)
	var bed: float = near.y - lerpf(0.55, 1.5, in_gorge)
	# At the shore the water already stands as low as the lake: the bed goes down to it, without banks.
	bed = minf(bed, lerpf(LAKE_LEVEL - 0.6, bed, smoothstep(1.35, 1.8, from_lake)))
	if from_lake < 1.35:
		return lerpf(minf(bed, height), height, smoothstep(wide - 1.2, wide + 5.5, near.x))
	# Steep rock in the gorge, a soft bank below it.
	return lerpf(minf(bed, height), maxf(height, near.y + 0.3) if near.x < 12.0 else height, smoothstep(wide - 1.2, wide + lerpf(5.5, 1.6, in_gorge), near.x))


## Metres to a line, and the level there.
func _along(id: StringName, at: Vector2) -> Vector2:
	var line: PackedVector2Array = _lines[id]
	var levels: PackedFloat32Array = _levels[id]
	var best := Vector2(INF, 0.0)
	for i: int in line.size() - 1:
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
		var off: float = at.distance_to(on)
		if off < best.x:
			best = Vector2(off, lerpf(levels[i], levels[i + 1], line[i].distance_to(on) / line[i].distance_to(line[i + 1])))
	return best


## No earth from the ways falls into the gorge: the water runs through under the bridge.
func may_dig(x: float, z: float, _height: float) -> float:
	if x < 180.0 or z > 45.0:
		return 1.0
	return smoothstep(7.0, 8.8, brook_distance(Vector2(x, z)))


func _shape_land() -> void:
	var grader := WayGrader.new(self)
	for way: Array in [["road", GradedWay.Kind.CART, 1.7], ["east_road", GradedWay.Kind.CART, 1.6], ["saddle_way", GradedWay.Kind.FOOT, 1.7], ["gorge_way", GradedWay.Kind.FOOT, 1.4],
			["far_path", GradedWay.Kind.FOOT, 1.3], ["lake_way", GradedWay.Kind.FOOT, 1.4], ["cliff_way", GradedWay.Kind.FOOT, 1.3], ["wood_way", GradedWay.Kind.FOOT, 1.3]]:
		var line: PackedVector2Array = ValleyPlan.line(way[0])
		if way[0] == "road":
			# As far as the stones let one see it.
			line = line.slice(3)
			line.insert(0, Vector2(-280, 22))
		var graded := GradedWay.new(line, way[1], way[2])
		if way[0] == "saddle_way":
			# Dug deeper into the slope, so that a horse can go everywhere.
			graded.dig = 6.0
		grader.grade(graded)
		ways.append(graded)
	for way: CoveredWay in covered:
		way.dig(heights, LEVEL)
	_cut_ledges()
	# On rubble the ground shows loose stones, however steep it is.
	for z: int in range(-68, 81):
		for x: int in range(-356, -227):
			if is_rubble(Vector2(x, z)):
				banks[(z + int(HALF)) * RES + x + int(HALF)] = 255


## Cut into the finished ground: the rules above only know every second metre.
func _cut_ledges() -> void:
	_ledge_cells.clear()
	for z: int in range(140, 230):
		for x: int in range(-190, -80):
			var from_middle: Vector2 = Vector2(x, z) - MIDDLE
			if from_middle.length() < CLIFF.x or from_middle.length() > CLIFF.y:
				continue
			var i: int = (z + int(HALF)) * RES + x + int(HALF)
			var degrees: float = rad_to_deg(from_middle.angle())
			for ledge: Vector2 in LEDGES + [LEDGE_RIM]:
				var along: float = absf(deg_to_rad(degrees - ledge.x) * from_middle.length())
				var share: float = smoothstep(LEDGE_HALF_LONG + 2.5, LEDGE_HALF_LONG, along) * smoothstep(CLIFF.y, CLIFF.y - 6.0, from_middle.length())
				var over: float = heights[i] - LEVEL - ledge.y
				if share <= 0.0 or over < -LEDGE_BAND.y - LEDGE_RISE or over > LEDGE_BAND.x + LEDGE_RISE:
					continue
				var cut: float = 0.0
				if over > LEDGE_BAND.x:
					cut = (over - LEDGE_BAND.x) / LEDGE_RISE * (LEDGE_BAND.x + LEDGE_RISE)
				elif over < -LEDGE_BAND.y:
					cut = (over + LEDGE_BAND.y) / LEDGE_RISE * (LEDGE_BAND.y + LEDGE_RISE)
				elif share > 0.9 and ledge != LEDGE_RIM:
					_ledge_cells.append(Vector2i(x, z))
				heights[i] = LEVEL + ledge.y + lerpf(over, cut, share)


## Beyond the crest of the walls and well below it: in the wide land outside, from where no way leads back.
## The crest itself is still the valley; so are the snow slope and the passages.
func is_outside(at: Vector3) -> bool:
	var on := Vector2(at.x, at.z)
	if at.z < -250.0 or cave_at(on) != null:
		return false
	if not SHELF.has_point(on):
		return at.y < LEVEL + BELOW_CREST
	var wall: Array = _wall_towards(rad_to_deg((on - MIDDLE).angle()))
	return _distance_to_floor(on) > _to_crest(rad_to_deg((on - MIDDLE).angle()), wall) and at.y < LEVEL + float(wall[0]) - BELOW_CREST


## Metres from the foot of the wall to its crest; the high mountains stand further back.
func _to_crest(degrees: float, wall: Array) -> float:
	var high: float = smoothstep(-165.0, -150.0, degrees) * smoothstep(48.0, 30.0, degrees)
	return float(wall[1]) * lerpf(1.0, AlpForm.LOOKS[mountains].back, high) + float(wall[2]) * 0.5


## On the road behind the rockfall, up to the height of its banks.
func is_behind_rockfall(at: Vector3) -> bool:
	return at.x < _at[&"rock_through"].x - 1.0 and absf(at.z - 12.0) < 60.0 and at.y < LEVEL + BELOW_CREST


## Up on the rockfall, on the side away from the valley: nothing lies firm there. On its top one may stand and look out.
func is_loose(at: Vector3) -> bool:
	var beyond: float = _at[&"rock_through"].x + 1.5 - at.x
	return beyond > 0.0 and beyond < 7.0 and absf(at.z - 6.0) < 78.0 and at.y > LEVEL + 9.0 and is_rubble(Vector2(at.x, at.z))


## The ground as it was before the passages were dug.
func ground_before(at: Vector2) -> float:
	for way: CoveredWay in covered:
		var before: float = way.dug.get(Vector2i(at.round()), INF)
		if before < INF:
			return before
	return height_at(at.x, at.y)


func cave_at(at: Vector2) -> CoveredWay:
	for way: CoveredWay in covered:
		if way.is_inside(at):
			return way
	return null


## Nothing stands on the snow slope, nor where ValleyWayside puts something.
func is_free(x: float, z: float, margin: float) -> bool:
	return super(x, z, margin) and not _kept.has(Vector2i(floori(x / KEPT), floori(z / KEPT))) and (z > -285.0 or _along(&"ski", Vector2(x, z)).x > 48.0)


# --- Water, woods, bare ground -----------------------------------------------------

func water_level_at(x: float, z: float) -> float:
	var at := Vector2(x, z)
	if _lake_box.has_point(at) and lake_ratio(at) < 1.3 or _outlet_box.has_point(at) and _is_flooded(at):
		return LEVEL + LAKE_LEVEL
	# Below the ground everywhere else, but never far: between two points a deep step would swing up again.
	var none: float = minf(height_at(x, z) - 4.0, LEVEL + LAKE_LEVEL - 6.0)
	if _boxes[&"brook"].has_point(at):
		var near: Vector2 = _along(&"brook", at)
		# Between lip and foot the water flies through the air: the wall behind it is dry rock.
		if at.y > _lines[&"brook"][0].y + 0.5 and at.y < _lines[&"brook"][1].y:
			near.y = _levels[&"brook"][1]
		return maxf(LEVEL + near.y - maxf(near.x - 7.0, 0.0) * 1.5, none)
	return none


## The water of the lake stands in the passage behind the outlet too.
func _is_flooded(at: Vector2) -> bool:
	var here: Vector4 = covered[0].at(at)
	return here.x < here.w + 3.0 and here.y < LAKE_LEVEL + 0.5


## The brook, louder where it is steep. The fall has a voice of its own, see CurtainFall.
func running_water_near(at: Vector3) -> Vector4:
	var line: PackedVector2Array = brook()
	var levels: PackedFloat32Array = brook_levels()
	var best := Vector4(at.x, at.y, at.z, 0.0)
	var nearest: float = INF
	for i: int in range(1, line.size() - 1):
		var a := Vector3(line[i].x, LEVEL + levels[i], line[i].y)
		var b := Vector3(line[i + 1].x, LEVEL + levels[i + 1], line[i + 1].y)
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(at, a, b)
		if on.distance_to(at) < nearest:
			nearest = on.distance_to(at)
			best = Vector4(on.x, on.y, on.z, lerpf(0.30, 0.85, smoothstep(0.0, 0.06, (a.y - b.y) / a.distance_to(b))))
	return best


func is_still_water(x: float, z: float) -> bool:
	return lake_ratio(Vector2(x, z)) < 1.2


## Woods: the north-west, and bands on the green slopes. Open around the town and along every way out.
func forest_at(x: float, z: float, height: float) -> float:
	var at := Vector2(x, z)
	if height < LEVEL - 30.0 or z < -250.0 or not SHELF.has_point(at):
		return 0.0
	var wild: float = _forest.get_noise_2d(x * 1.6, z * 1.6)
	var wood: float = smoothstep(92.0, 66.0, at.distance_to(Vector2(-200, -104)) + wild * 40.0)
	wood = maxf(wood, smoothstep(-0.12, 0.10, wild) * smoothstep(2.0, 18.0, _distance_to_floor(at)))
	var open: float = smoothstep(50.0, 90.0, absf(x - 76.0)) if z < -90.0 else 1.0
	open *= smoothstep(34.0, 70.0, at.distance_to(_at[&"rockfall"]))
	open *= smoothstep(30.0, 52.0, at.distance_to(_at[&"cliff_top"]))
	if absf(z - 10.0) < 40.0 and x < -120.0:
		open *= smoothstep(12.0, 26.0, absf(z - x * -0.0667))
	return wood * open * (1.0 - bare_at(x, z))


## The land outside lies so far below that painted woods are enough.
func outer_forest_at(_x: float, _z: float) -> bool:
	return false


## Clear mountain air, for the view from the abyss.
func air() -> Dictionary:
	return {share = _alps.look.air, thins_over = 900.0, dazzle = 0.28, deep_shade = 1.0}


func lone_tree_chance(x: float, z: float) -> float:
	var at := Vector2(x, z)
	if at.length() < 90.0 or z < -250.0 or lake_ratio(at) < 1.3:
		return 0.0
	# None in the way of the eye from the well to the ways out.
	for id: StringName in WAYS_OUT:
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(at, Vector2.ZERO, _at[id])
		if at.distance_to(on) < lerpf(VIEW_HALF.x, VIEW_HALF.y, on.length() / _at[id].length()):
			return 0.0
	# In small groups with open meadow between them, never evenly strewn.
	return 0.05 * _groups(at)


## 1 where a small group of trees stands in the open, 0 between them.
func _groups(at: Vector2) -> float:
	return smoothstep(0.26, 0.42, _forest.get_noise_2d(at.x * 5.0 + 210.0, at.y * 5.0 - 90.0))


## Fruit trees stand together behind some of the houses.
func has_orchard(x: float, z: float) -> bool:
	return _forest.get_noise_2d(x * 3.2 - 400.0, z * 3.2 + 150.0) > 0.08


## One tree on the island, old ones around the hollow.
func planted_trees() -> Array[Array]:
	var trees: Array[Array] = [["maple", _at[&"island"], 0.9]]
	for i: int in 6:
		trees.append([["beech", "maple", "beech"][i % 3], _at[&"old_hollow"] + Vector2.from_angle(i * 1.05 + 0.4) * (13.0 + 4.0 * (i % 2)), 1.35 + 0.1 * (i % 3)])
	for thing: Dictionary in _town.things:
		if thing.kind == "lime_tree":
			trees.append(["lime_tree", Vector2(thing.at[0], thing.at[1]), 1.0])
	for group: Array in TREE_GROUPS:
		for i: int in int(group[2]):
			trees.append([group[0], (group[1] as Vector2) + Vector2.from_angle(i * 2.4 + (group[1] as Vector2).x) * (2.5 + 2.6 * i), 0.85 + 0.12 * (i % 3)])
	return trees


## The scar in the north wall of the gap, and the stones below it.
func bare_at(x: float, z: float) -> float:
	var off: Vector2 = Vector2(x, z) - _at[&"rockfall"] - Vector2(0, -34)
	# Dust lies on the grass before it.
	var dust: float = 0.62 * smoothstep(74.0, 22.0, Vector2(x + 262.0, (z - 12.0) * 0.9).length() + _broad.get_noise_2d(x * 5.0, z * 9.0) * 34.0)
	# On the cliff with its ledges no turf: it would hang over the edges in teeth.
	var from_middle: Vector2 = Vector2(x, z) - MIDDLE
	if from_middle.length() > CLIFF.x and from_middle.length() < CLIFF.y and absf(rad_to_deg(from_middle.angle()) - LEDGES[1].x) < 7.0:
		return 1.0
	if is_rubble(Vector2(x, z)):
		return 1.0
	return maxf(dust, smoothstep(1.15, 0.80, (off / Vector2(32.0 + maxf(-off.y, 0.0) * 0.15, 56.0)).length() + _detail.get_noise_2d(x, z) * 0.18))


## The square stays free until the town is there.
func building_distance(x: float, z: float) -> float:
	return _town.distance(Vector2(x, z)) if cave_at(Vector2(x, z)) == null else 0.0


## The same for painting, which does not care how far away it is beyond its reach.
func _yard_distance(x: float, z: float) -> float:
	return _town.distance(Vector2(x, z), Trodden.REACH) if cave_at(Vector2(x, z)) == null else 0.0


## The square and the ground around the houses are trodden too.
func _make_trodden_image() -> Image:
	var image: Image = Trodden.new().paint(ways, _yard_distance, Rect2(-150, -100, 300, 230))
	_tread_ledges(image)
	# No grass grows under the rock.
	for way: CoveredWay in covered:
		for spot: Vector2i in way.dug:
			if way.dug[spot] - height_at(spot.x, spot.y) < 1.2:
				continue
			var from := Vector2i(((Vector2(spot) + Vector2.ONE * (HALF - 0.5)) * Trodden.PER_METRE).round())
			for z: int in Trodden.PER_METRE:
				for x: int in Trodden.PER_METRE:
					image.set_pixel(from.x + x, from.y + z, Color(1.0, 0.0, 0.0))
	return image


## Goats and people have worn the ledges bare, most of all in the middle.
func _tread_ledges(image: Image) -> void:
	const REACH: int = 3   # pixels around a cell
	for spot: Vector2i in _ledge_cells:
		var middle: Vector2 = (Vector2(spot) + Vector2.ONE * HALF) * Trodden.PER_METRE
		for z: int in range(-REACH, REACH):
			for x: int in range(-REACH, REACH):
				var pixel := Vector2i(middle) + Vector2i(x, z)
				var away: float = (Vector2(pixel) + Vector2.ONE * 0.5).distance_to(middle) / Trodden.PER_METRE
				var worn: float = 1.0 - maxf(away - 0.4, 0.0) * 1.3 / Trodden.REACH
				if worn > image.get_pixelv(pixel).r:
					image.set_pixelv(pixel, Color(worn, 0.0, 0.0))


func current_at(x: float, z: float) -> Vector2:
	var at := Vector2(x, z)
	var nearest: float = INF
	var flow := Vector2.DOWN
	var line: PackedVector2Array = brook()
	for i: int in line.size() - 1:
		var off: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1]))
		if off < nearest:
			nearest = off
			flow = (line[i + 1] - line[i]).normalized()
	return flow


func places() -> Dictionary:
	var found: Dictionary = {}
	for id: StringName in _at:
		found[String(id).capitalize()] = _at[id]
	return found
