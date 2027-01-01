extends Node3D
## Towns and villages seen from kilometres away: a handful of simple houses for
## each settlement of the current year. One draw call for each look.

@export var farthest: float = 40000.0
## Drawn a little larger than true far away, or nobody would find them.
@export var larger: float = 1.25
@export var space_per_house: float = 900.0      ## square metres in a town
@export var space_in_village: float = 3200.0

## Village: timber under old shingles. Town: white under tiles; before SHINGLES_UNTIL most houses there are of
## planks, and some white ones have shingles too, as HouseStyle builds them. Wall: town walls, grey up to the top.
enum Look { VILLAGE, TOWN, PLANKS, LIME, WALL }
const SHINGLES_UNTIL: int = 1600
## Shares of the houses of such a town: planks, white under shingles; the rest has tiles.
const OLD_TOWN := Vector2(0.68, 0.10)

const TOWN_ROOF := Color(0.34, 0.12, 0.05)
const TOWN_WALL := Color(0.60, 0.54, 0.44)
const SHINGLES := Color(0.20, 0.17, 0.14)
const TIMBER := Color(0.22, 0.12, 0.06)
const TOWN_SHINGLES := Color(0.27, 0.225, 0.145)
const TOWN_PLANKS := Color(0.19, 0.088, 0.042)
const LIME_WALL := Color(0.78, 0.72, 0.60)
const WALL_TOP := Color(0.27, 0.25, 0.21)
const TOWN_STONE := Color(0.35, 0.32, 0.26)
## Our own time: more houses, plastered walls, brown tiles, spread along the shores.
const TODAY_FROM: int = 1950
const TODAY_WALL := Color(0.72, 0.69, 0.62)
const TODAY_ROOF := Color(0.200, 0.105, 0.070)
## In mountain villages with `timber` most houses are of dark wood; so many are plastered.
const TODAY_TIMBER := Color(0.36, 0.21, 0.13)
const PLASTERED: float = 0.22
const TODAY_SPACE: float = 1150.0
## No houses where the land rises more than this, metres per metre.
const TODAY_STEEPEST: float = 0.42
## Metres between a house and the bank.
const FROM_RIVER: float = 9.0

## False: also in the square itself, for the view from high above.
var leaves_place_out: bool = true
## Metres lower with distance, as the round earth.
var bends: bool = true

## Only these, see Settlements; empty = all of the current year.
var only: Array[Dictionary] = []
## So many of the houses of our time stand there, 0-1; 0 = fewer with distance.
var share: float = 0.0
## The houses sink behind the round earth as seen from the eye, for a flier who
## crosses the country. Then `bends` is false.
var sinks: bool = false

## Nobody needs them any more: whoever builds them on another core ends soon.
var stops: bool = false

## The land to build on; null = the one of the place.
var shape: TrueShape
var _shape: TrueShape
var _banks: RiverBanks
var _places: Dictionary[Look, Array] = {}
## Houses of our time; TownLights lets them shine at night.
var today: Array[Transform3D] = []
var _today_tints := PackedColorArray()
var _tints: Dictionary[Look, PackedColorArray] = {}


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_shape = shape if shape != null else TerrainShape.shared()
	_banks = RiverBanks.on(_shape.land)
	# Of a place, today: the houses that really stand there, also in the square itself.
	var real: bool = leaves_place_out and only.is_empty() and RealHouses.stand()
	if real:
		var houses := HouseTiles.new(_shape)
		houses.place_half = _shape.half
		houses.fill(Vector2.ZERO)
		add_child(houses)
	for place: Dictionary in (only if not only.is_empty() else Settlements.valid()):
		if real and RealHouses.covers(Settlements.middle_of(place)):
			continue
		var middle: Vector2 = _shape.from_swiss(Settlements.middle_of(place))
		if stops:
			return
		# In the square itself stand real houses.
		if leaves_place_out and maxf(absf(middle.x), absf(middle.y)) < _shape.half or only.is_empty() and middle.length() > farthest:
			continue
		_add_town(place, middle)
	for look: Look in _places:
		_show(look)
	if not today.is_empty():
		_show_many(today, _today_tints, _house(TODAY_WALL, TODAY_ROOF))
		add_child(TownLights.new(today, sinks))


## Lucerne as it is when one arrives: every house, the walls and the long bridges.
func _add_plan(away: Vector2) -> void:
	for house: Dictionary in Plan1478.houses():
		var size: Vector2 = house.size
		var rng := RandomNumberGenerator.new()
		# As TownHouse draws the same house.
		rng.seed = house.seed
		var style: HouseStyle = HouseStyle.from(house, rng)
		var along: float = 0.0
		if not style.gable_to_street:
			# The ridge runs along the street.
			size = Vector2(size.y, size.x)
			along = PI * 0.5
		var tiles: bool = style.tile.r > style.tile.g * 1.9
		var look: Look = Look.TOWN if tiles else Look.PLANKS if style.build == HouseStyle.Build.BOARDS else Look.LIME
		_put(look, away + (house.at as Vector2), Vector3(size.x, int(house.floors) * 2.5 + size.x * 0.4, size.y), float(house.facing) + along, Color.WHITE * (0.8 + 0.5 * fposmod(float(house.seed) * 0.0137, 1.0)))
	for farm: Array in Plan1478.farms():
		_put(Look.VILLAGE, away + (farm[1] as Vector2), Vector3(farm[3], 8.0, farm[4]), deg_to_rad(farm[2]), Color.WHITE)
	var pale := Color(1.05, 1.05, 1.0)
	var plan: Dictionary = Plan1478.PLAN.data
	for tower: Array in plan.musegg + plan.small_town_towers + plan.gates + plan.lake_towers:
		if float(tower[3]) > 8.0:
			_put(Look.TOWN, away + Vector2(tower[1], tower[2]), Vector3(8.0, float(tower[3]) + 3.0, 8.0), 0.2, pale)
	var musegg := PackedVector2Array()
	for tower: Array in plan.musegg:
		musegg.append(Vector2(tower[1], tower[2]))
	_put_line(musegg, away, Vector2(2.0, 10.0), Look.WALL, pale)
	_put_line(Plan1478.line("small_town_wall"), away, Vector2(2.0, 7.0), Look.WALL, pale)
	for bridge: String in ["kapellbruecke", "hofbruecke", "spreuerbruecke"]:
		_put_line(Plan1478.bridge(bridge), away, Vector2(4.4, 7.0), Look.VILLAGE, Color(1.2, 1.2, 1.2))
	_put(Look.TOWN, away + Plan1478.site("wasserturm"), Vector3(11, 34, 11), 0.4, pale)
	for church: Array in [["hofkirche", Vector3(20, 23, 58)], ["franciscans", Vector3(18, 21, 46)]]:
		_put(Look.TOWN, away + Plan1478.site(church[0]), church[1], PI * 0.5, Color(1.3, 1.25, 1.2))
	for side: float in [-1.0, 1.0]:
		_put(Look.TOWN, away + Plan1478.site("hofkirche") + Vector2(-21, side * 7.0), Vector3(7, 52, 7), 0.0, Color(1.3, 1.25, 1.2))


## Wall or bridge as one long piece between each two corners.
func _put_line(line: PackedVector2Array, away: Vector2, thick: Vector2, look: Look, tint: Color) -> void:
	for i: int in line.size() - 1:
		_put(look, away + (line[i] + line[i + 1]) * 0.5, Vector3(thick.x, thick.y, line[i].distance_to(line[i + 1])), PI * 0.5 - (line[i + 1] - line[i]).angle(), tint)


func _add_town(place: Dictionary, middle: Vector2) -> void:
	if place.get("plan", false) and WorldTime.holds(Regions.find(&"lucerne_1478")):
		_add_plan(_shape.from_swiss(Plan1478.ZERO))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = String(place.name).hash()
	var is_town: bool = place.get("town", false)
	if WorldTime.year >= TODAY_FROM:
		_add_today(place, middle, rng)
		return
	var houses: int = Settlements.houses_now(place)
	var radius: float = sqrt(houses * (space_per_house if is_town else space_in_village) / PI)
	var stretched := Vector2(1.25, 0.8).rotated(0.0 if is_town else rng.randf() * PI)
	var main_way: float = rng.randf() * PI
	for i: int in houses * 2:
		if houses <= 0:
			break
		var spot: Vector2 = middle + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * radius * stretched.abs()
		if _is_water(spot) or leaves_place_out and maxf(absf(spot.x), absf(spot.y)) < _shape.half:
			continue
		houses -= 1
		var size := Vector3(rng.randf_range(8, 13), rng.randf_range(11, 16), rng.randf_range(10, 20)) if is_town else Vector3(rng.randf_range(8, 11), rng.randf_range(7, 10), rng.randf_range(9, 14))
		_put(_look_at(spot) if is_town else Look.VILLAGE, spot, size, main_way + (PI * 0.5 if rng.randf() < 0.4 else 0.0) + rng.randfn(0.0, 0.12), Color.WHITE * rng.randf_range(0.7, 1.25))
	if _is_water(middle):
		return
	# The church stands out everywhere.
	var church: Look = Look.TOWN if is_town else Look.VILLAGE
	_put(church, middle, Vector3(11, 16, 26), PI * 0.5, Color(1.3, 1.25, 1.2))
	_put(church, middle + Vector2(-16, 0), Vector3(7, 34, 7), 0.0, Color(1.3, 1.25, 1.2))
	var wall: Array = place.get("wall", [])
	for i: int in wall.size():
		var tower: Vector2 = _shape.from_swiss(Vector2(wall[i][0], wall[i][1]))
		_put(Look.TOWN, tower, Vector3(9, 32, 9), 0.2, Color(1.05, 1.05, 1.0))
		if i + 1 < wall.size():
			var next: Vector2 = _shape.from_swiss(Vector2(wall[i + 1][0], wall[i + 1][1]))
			_put(Look.WALL, (tower + next) * 0.5, Vector3(3, 11, tower.distance_to(next)), PI * 0.5 - (next - tower).angle(), Color(1.05, 1.05, 1.0))


## Far away fewer and larger houses stand for all of them.
func _add_today(place: Dictionary, middle: Vector2, rng: RandomNumberGenerator) -> void:
	var all: int = Settlements.houses_now(place)
	var part: float = share if share > 0.0 else lerpf(1.0, 0.12, smoothstep(7000.0, 18000.0, middle.length()))
	var left: int = int(all * part)
	var radius: float = sqrt(all * TODAY_SPACE / PI)
	var level: float = _shape.compute_height(middle.x, middle.y)
	for i: int in left * 5:
		if left <= 0 or stops:
			break
		var spot: Vector2 = middle + Vector2.from_angle(rng.randf() * TAU) * pow(rng.randf(), 0.62) * radius * 1.5
		if leaves_place_out and maxf(absf(spot.x), absf(spot.y)) < _shape.half:
			continue
		# The floor of the valley and the shore fill up first.
		var high: float = _shape.compute_height(spot.x, spot.y)
		if high > level + 25.0 + 70.0 * rng.randf() or _is_steep(spot, high) or _is_water(spot):
			continue
		left -= 1
		var block: bool = rng.randf() < 0.12
		var size := Vector3(rng.randf_range(14, 20), rng.randf_range(11, 16), rng.randf_range(20, 34)) if block else Vector3(rng.randf_range(9, 13), rng.randf_range(7.5, 10.5), rng.randf_range(10, 15))
		size *= Vector3(1, 0.7, 1) * (1.0 / part - 1.0) * 0.22 + Vector3.ONE
		var turn: float = rng.randf() * PI
		var tint: Color = Color.WHITE * rng.randf_range(0.75, 1.3)
		if place.get("timber", false) and rng.randf() > PLASTERED:
			tint *= TODAY_TIMBER
		_put_today(spot, size, turn, tint)
	if _is_water(middle):
		return
	_put_today(middle, Vector3(12, 17, 28), PI * 0.5, Color.WHITE * 1.2)
	_put_today(middle + Vector2(-17, 0), Vector3(7, 38, 7), 0.0, Color.WHITE * 1.2)


func _is_steep(spot: Vector2, high: float) -> bool:
	return absf(_shape.compute_height(spot.x + 20.0, spot.y) - high) + absf(_shape.compute_height(spot.x, spot.y + 20.0) - high) > 20.0 * TODAY_STEEPEST


func _put_today(at: Vector2, size: Vector3, turn: float, tint: Color) -> void:
	var y: float = _shape.compute_height(at.x, at.y) - (at.length_squared() * TrueShape.DROP if bends else 0.0) - 0.8
	today.append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), Vector3(at.x, y, at.y)))
	_today_tints.append(tint)


func _is_water(spot: Vector2) -> bool:
	var at: Vector2 = _shape.to_swiss(spot.x, spot.y)
	if _shape.land.is_water(at.x, at.y):
		return true
	return _banks.at(at).x < FROM_RIVER


func _put(look: Look, at: Vector2, size: Vector3, turn: float, tint: Color) -> void:
	var grown: Vector3 = size * (lerpf(1.0, larger, smoothstep(1500.0, 6000.0, at.length())) if bends else larger)
	# Behind the round earth it stands a little lower, as the land there.
	var y: float = _shape.compute_height(at.x, at.y) - (at.length_squared() * TrueShape.DROP if bends else 0.0) - 0.6
	if not _places.has(look):
		_places[look] = []
		_tints[look] = PackedColorArray()
	(_places[look] as Array).append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(grown), Vector3(at.x, y, at.y)))
	_tints[look].append(tint)


## The town before 1600: nobody has counted them, so by place and chance, always the same.
func _look_at(spot: Vector2) -> Look:
	if WorldTime.year >= SHINGLES_UNTIL:
		return Look.TOWN
	var at: Vector2 = _shape.to_swiss(spot.x, spot.y).round()
	var dice: float = float(hash(Vector2i(at)) % 1000) / 1000.0
	return Look.PLANKS if dice < OLD_TOWN.x else Look.LIME if dice < OLD_TOWN.x + OLD_TOWN.y else Look.TOWN


func _show(look: Look) -> void:
	var wall: Color = [TIMBER, TOWN_WALL if WorldTime.year >= SHINGLES_UNTIL else LIME_WALL, TOWN_PLANKS, LIME_WALL, TOWN_STONE][look]
	var roof: Color = [SHINGLES, TOWN_ROOF, TOWN_SHINGLES, TOWN_SHINGLES, WALL_TOP][look]
	_show_many(_places[look], _tints[look], _house(wall, roof))


func _show_many(places: Array, tints: PackedColorArray, house: ArrayMesh) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = house
	many.instance_count = places.size()
	many.buffer = as_buffer(places, tints)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## All at once: one call to the renderer instead of several for each house.
static func as_buffer(places: Array, tints: PackedColorArray, extra := PackedColorArray()) -> PackedFloat32Array:
	var buffer := PackedFloat32Array()
	for i: int in places.size():
		var at: Transform3D = places[i]
		var x: Vector3 = at.basis.x
		var y: Vector3 = at.basis.y
		var z: Vector3 = at.basis.z
		var tint: Color = tints[i]
		buffer.append_array([x.x, y.x, z.x, at.origin.x, x.y, y.y, z.y, at.origin.y, x.z, y.z, z.z, at.origin.z, tint.r, tint.g, tint.b, tint.a])
		if not extra.is_empty():
			buffer.append_array([extra[i].r, extra[i].g, extra[i].b, extra[i].a])
	return buffer


## One metre in every direction, with a gable roof over the upper part.
func _house(wall: Color, roof: Color) -> ArrayMesh:
	const EAVES: float = 0.58
	const OUT: float = 0.56
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for side: float in [-1.0, 1.0]:
		var x: float = 0.5 * side
		var z: float = 0.5 * side
		_quad(tool, wall, Vector3(x, 0, -x), Vector3(x, 0, x), Vector3(x, EAVES, x), Vector3(x, EAVES, -x))
		_quad(tool, wall, Vector3(z, 0, z), Vector3(-z, 0, z), Vector3(-z, EAVES, z), Vector3(z, EAVES, z))
		_quad(tool, wall, Vector3(z, EAVES, z), Vector3(-z, EAVES, z), Vector3(0, 1, z), Vector3(0, 1, z))
		var low: float = EAVES - (OUT - 0.5) * (1.0 - EAVES) * 2.0
		_quad(tool, roof, Vector3(OUT * side, low, -OUT * side), Vector3(OUT * side, low, OUT * side), Vector3(0, 1.02, OUT * side), Vector3(0, 1.02, -OUT * side))
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/far_house.gdshader")
	if not sinks:
		paint.set_shader_parameter(&"sinks", 0.0)
		paint.set_shader_parameter(&"at_night", 1.0)
	tool.set_material(paint)
	return tool.commit()


func _quad(tool: SurfaceTool, color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tool.set_color(color)
	for point: Vector3 in [a, c, b, a, d, c]:
		tool.add_vertex(point)
