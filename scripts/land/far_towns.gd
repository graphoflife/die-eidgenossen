extends Node3D
## Towns and villages seen from kilometres away: a handful of simple houses for
## each settlement of the current year. Two draw calls for all of them.

@export var farthest: float = 40000.0
## Drawn a little larger than true far away, or nobody would find them.
@export var larger: float = 1.25
@export var space_per_house: float = 900.0      ## square metres in a town
@export var space_in_village: float = 3200.0

const TOWN_ROOF := Color(0.34, 0.12, 0.05)
const TOWN_WALL := Color(0.60, 0.54, 0.44)
const SHINGLES := Color(0.20, 0.17, 0.14)
const TIMBER := Color(0.22, 0.12, 0.06)
const STONE := Color(0.60, 0.56, 0.47)

var _shape: TrueShape
var _places: Dictionary[bool, Array] = {true: [], false: []}
var _tints: Dictionary[bool, PackedColorArray] = {true: PackedColorArray(), false: PackedColorArray()}


func _ready() -> void:
	_shape = TerrainShape.shared()
	for place: Dictionary in Settlements.valid():
		var middle: Vector2 = _shape.from_swiss(Settlements.middle_of(place))
		# In the square itself stand real houses.
		if maxf(absf(middle.x), absf(middle.y)) < TerrainShape.HALF or middle.length() > farthest:
			continue
		_add_town(place, middle)
	for is_town: bool in _places:
		_show(is_town)


## Lucerne as it is when one arrives: every house, the walls and the long bridges.
func _add_plan(away: Vector2) -> void:
	for house: Dictionary in Plan1478.houses():
		var size: Vector2 = house.size
		var of_stone: bool = int(house.seed) % 9 < 2
		_put(of_stone, away + (house.at as Vector2), Vector3(size.x, int(house.floors) * 2.7 + 5.0, size.y), house.facing, Color.WHITE * (0.8 + 0.5 * fposmod(float(house.seed) * 0.0137, 1.0)))
	for farm: Array in Plan1478.farms():
		_put(false, away + (farm[1] as Vector2), Vector3(farm[3], 8.0, farm[4]), deg_to_rad(farm[2]), Color.WHITE)
	var pale := Color(1.05, 1.05, 1.0)
	var plan: Dictionary = Plan1478.PLAN.data
	for tower: Array in plan.musegg + plan.small_town_towers + plan.gates + plan.lake_towers:
		if float(tower[3]) > 8.0:
			_put(true, away + Vector2(tower[1], tower[2]), Vector3(8.0, float(tower[3]) + 3.0, 8.0), 0.2, pale)
	var musegg := PackedVector2Array()
	for tower: Array in plan.musegg:
		musegg.append(Vector2(tower[1], tower[2]))
	_put_line(musegg, away, Vector2(2.0, 10.0), true, pale)
	_put_line(Plan1478.line("small_town_wall"), away, Vector2(2.0, 7.0), true, pale)
	for bridge: String in ["kapellbruecke", "hofbruecke", "spreuerbruecke"]:
		_put_line(Plan1478.bridge(bridge), away, Vector2(4.4, 7.0), false, Color(1.2, 1.2, 1.2))
	_put(true, away + Plan1478.site("wasserturm"), Vector3(11, 34, 11), 0.4, pale)
	for church: Array in [["hofkirche", Vector3(20, 23, 58)], ["franciscans", Vector3(18, 21, 46)]]:
		_put(true, away + Plan1478.site(church[0]), church[1], PI * 0.5, Color(1.3, 1.25, 1.2))
	for side: float in [-1.0, 1.0]:
		_put(true, away + Plan1478.site("hofkirche") + Vector2(-21, side * 7.0), Vector3(7, 52, 7), 0.0, Color(1.3, 1.25, 1.2))


## Wall or bridge as one long piece between each two corners.
func _put_line(line: PackedVector2Array, away: Vector2, thick: Vector2, is_town: bool, tint: Color) -> void:
	for i: int in line.size() - 1:
		_put(is_town, away + (line[i] + line[i + 1]) * 0.5, Vector3(thick.x, thick.y, line[i].distance_to(line[i + 1])), PI * 0.5 - (line[i + 1] - line[i]).angle(), tint)


func _add_town(place: Dictionary, middle: Vector2) -> void:
	if place.get("plan", false) and WorldTime.holds(Regions.find(&"lucerne_1478")):
		_add_plan(_shape.from_swiss(Plan1478.ZERO))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = String(place.name).hash()
	var is_town: bool = place.get("town", false)
	var houses: int = Settlements.houses_now(place)
	var radius: float = sqrt(houses * (space_per_house if is_town else space_in_village) / PI)
	var stretched := Vector2(1.25, 0.8).rotated(0.0 if is_town else rng.randf() * PI)
	var main_way: float = rng.randf() * PI
	for i: int in houses * 2:
		if houses <= 0:
			break
		var spot: Vector2 = middle + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * radius * stretched.abs()
		if _is_water(spot) or maxf(absf(spot.x), absf(spot.y)) < TerrainShape.HALF:
			continue
		houses -= 1
		var size := Vector3(rng.randf_range(8, 13), rng.randf_range(11, 16), rng.randf_range(10, 20)) if is_town else Vector3(rng.randf_range(8, 11), rng.randf_range(7, 10), rng.randf_range(9, 14))
		_put(is_town, spot, size, main_way + (PI * 0.5 if rng.randf() < 0.4 else 0.0) + rng.randfn(0.0, 0.12), Color.WHITE * rng.randf_range(0.7, 1.25))
	# The church stands out everywhere.
	_put(is_town, middle, Vector3(11, 16, 26), PI * 0.5, Color(1.3, 1.25, 1.2))
	_put(is_town, middle + Vector2(-16, 0), Vector3(7, 34, 7), 0.0, Color(1.3, 1.25, 1.2))
	var wall: Array = place.get("wall", [])
	for i: int in wall.size():
		var tower: Vector2 = _shape.from_swiss(Vector2(wall[i][0], wall[i][1]))
		_put(true, tower, Vector3(9, 32, 9), 0.2, Color(1.05, 1.05, 1.0))
		if i + 1 < wall.size():
			var next: Vector2 = _shape.from_swiss(Vector2(wall[i + 1][0], wall[i + 1][1]))
			_put(true, (tower + next) * 0.5, Vector3(tower.distance_to(next), 11, 3), -(next - tower).angle(), Color(1.05, 1.05, 1.0))


func _is_water(spot: Vector2) -> bool:
	var at: Vector2 = _shape.to_swiss(spot.x, spot.y)
	if _shape.land.is_lake(at.x, at.y):
		return true
	for river: Rivers in _shape.land.rivers:
		if not river.box.grow(40.0).has_point(at):
			continue
		for i: int in river.points.size() - 1:
			if Geometry2D.get_closest_point_to_segment(at, river.points[i], river.points[i + 1]).distance_to(at) < river.width * 0.5 + 9.0:
				return true
	return false


func _put(is_town: bool, at: Vector2, size: Vector3, turn: float, tint: Color) -> void:
	var grown: Vector3 = size * lerpf(1.0, larger, smoothstep(1500.0, 6000.0, at.length()))
	# Behind the round earth it stands a little lower, as the land there.
	var y: float = _shape.compute_height(at.x, at.y) - at.length_squared() * TrueShape.DROP - 0.6
	(_places[is_town] as Array).append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(grown), Vector3(at.x, y, at.y)))
	_tints[is_town].append(tint)


func _show(is_town: bool) -> void:
	var places: Array = _places[is_town]
	if places.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _house(TOWN_WALL if is_town else TIMBER, TOWN_ROOF if is_town else SHINGLES)
	many.instance_count = places.size()
	for i: int in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_color(i, _tints[is_town][i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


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
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.95
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(paint)
	return tool.commit()


func _quad(tool: SurfaceTool, color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tool.set_color(color)
	for point: Vector3 in [a, c, b, a, d, c]:
		tool.add_vertex(point)
