extends Node
## Open tools/map_test_land.tscn or map_test_walk.tscn and press F6. Tests the big map: years, regions,
## lakes and rivers of open land, and walking on across the border of a square.

## False = the land, true = walking on. Two scenes, so they can run at the same time.
@export var walks: bool = false
## Swiss coordinates: a shore of Lake Uri, and the river below Fluehli.
@export var shore := Vector2(687800, 202600)
@export var river := Vector2(644000, 193500)

var _failures: int = 0


func _ready() -> void:
	if not walks:
		_test_years()
		_test_water()
		_test_seam()
	else:
		# The scene changes now, so this node moves out of it.
		var root: Window = get_tree().root
		await get_tree().process_frame
		root.remove_child(self)
		root.add_child(self)
		root.get_tree().current_scene = null
		await _test_walking_on()
	print("map test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_years() -> void:
	_check("the game starts in the year of the story", WorldTime.year == WorldTime.STORY_YEAR, str(WorldTime.year))
	_check("limits of years", WorldTime.holds({from = 1478, to = 1478}) and not WorldTime.holds({to = 1477}) and not WorldTime.holds({from = 1479}) and WorldTime.holds({}), "")
	for region: Dictionary in Regions.all():
		var whole: bool = region.has_all(["id", "name", "middle", "status", "shape", "scene"]) and ResourceLoader.exists(region.get("shape", "")) and ResourceLoader.exists(region.get("scene", ""))
		_check("region %s is complete" % region.get("id", "?"), whole, "")
		for other: Dictionary in Regions.all():
			var apart: Vector2 = ((region.middle as Vector2) - (other.middle as Vector2)).abs()
			if other.id > region.id and maxf(apart.x, apart.y) < (Regions.side_of(region) + Regions.side_of(other)) * 0.5:
				var at_once: bool = int(region.get("from", -10000)) <= int(other.get("to", 10000)) and int(other.get("from", -10000)) <= int(region.get("to", 10000))
				_check("%s and %s are never there at once" % [region.id, other.id], not at_once, "")
	_check("a region is found at its place", Regions.at(Vector2(679600, 212300)).get("id", "") == "rigi", "")
	_check("open land elsewhere", Regions.at(shore + Vector2(5000, 0)).is_empty(), "")
	# A patch laid over a tiny land.
	var heights: PackedByteArray = PackedInt32Array([0, 0, 0, 0]).to_byte_array()
	var lakes := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	heights.encode_u16(6, 1736)
	_check("numbers of a patch", heights[6] + 256 * heights[7] == 1736 and lakes.size() == 8, "")


func _test_water() -> void:
	OpenShape.choose(shore)
	TerrainShape.use(&"open")
	var shape: TrueShape = TerrainShape.shared()
	var deepest: float = 0.0
	var wet: int = 0
	var flooded: int = 0
	for z: int in range(-400, 401, 20):
		for x: int in range(-400, 401, 20):
			var distance: float = shape.shores.lake_distance(x, z)
			var depth: float = shape.water_depth_at(x, z)
			deepest = maxf(deepest, depth)
			wet += int(depth > 0.0)
			flooded += int(distance > 3.0 and depth > 0.0) + int(distance < -3.0 and depth <= 0.0)
	_check("the lake is deep and ends at its shore", deepest > 10.0 and wet > 100 and flooded == 0, "%d wet, %.1f m deep, %d wrong" % [wet, deepest, flooded])
	_check("the lake lies at the level zero", absf(shape.shores.lake_level(0, 0)) < 0.3, "%.2f m" % shape.shores.lake_level(0, 0))

	OpenShape.choose(river)
	shape = TerrainShape.shared()
	_check("a river runs through this square", not shape.shores.rivers.is_empty(), "")
	var dry: int = 0
	var seen: int = 0
	for stream: Rivers in shape.shores.rivers:
		for i: int in stream.points.size() - 1:
			_failures += int(stream.levels[i] < stream.levels[i + 1])
			var at: Vector2 = shape.from_swiss(stream.points[i])
			if maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF - TrueShape.RIM - 10.0:
				seen += 1
				dry += int(shape.water_depth_at(at.x, at.y) < 0.2)
	_check("water runs in the bed of the river", seen > 10 and dry == 0, "%d points, %d dry" % [seen, dry])


## Two squares side by side must agree about the land between them.
func _test_seam() -> void:
	OpenShape.choose(river)
	var first: TrueShape = TerrainShape.shared()
	var spot := Vector2(300.0, -340.0)
	var here: Vector2 = first.to_swiss(spot.x, spot.y)
	var height: float = first.compute_height(spot.x, spot.y)
	OpenShape.choose(river + Vector2(OpenShape.GRID, 0.0))
	var second: TrueShape = TerrainShape.shared()
	var again: Vector2 = second.from_swiss(here)
	_check("the same land in the next square", first != second and absf(second.compute_height(again.x, again.y) - height) < 0.05, "%.2f and %.2f m" % [height, second.compute_height(again.x, again.y)])


func _test_walking_on() -> void:
	Weather.auto_change = false
	Journey.visit(river)
	await _arrived()
	var shape: TrueShape = TerrainShape.shared()
	var player: CharacterBody3D = get_tree().get_first_node_in_group(&"player")
	_check("arrives on open land", TerrainShape.place == &"open" and player.is_on_floor(), "")
	var old_zero: Vector2 = shape.zero
	var edge := Vector2(TerrainShape.HALF - 30.0, 0.0)
	var before: Vector2 = shape.to_swiss(edge.x, edge.y)
	player.global_position = Vector3(edge.x, shape.height_at(edge.x, edge.y) + 0.2, edge.y)
	await get_tree().create_timer(1.5).timeout
	await _arrived()
	shape = TerrainShape.shared()
	player = get_tree().get_first_node_in_group(&"player")
	var after: Vector2 = shape.to_swiss(player.global_position.x, player.global_position.z)
	_check("the next square opens at the same spot", shape.zero != old_zero and after.distance_to(before) < 40.0, "%.1f m away" % after.distance_to(before))
	_check("not at its border", maxf(absf(player.global_position.x), absf(player.global_position.z)) < OpenShape.GRID * 0.5 + Journey.look_ahead + 10.0, "")
	# Into a modelled region.
	Journey.visit(Vector2(679500 - 700, 212250))
	await _arrived()
	shape = TerrainShape.shared()
	_check("open land beside the Rigi", TerrainShape.place == &"open", "")
	player = get_tree().get_first_node_in_group(&"player")
	var inside: Vector2 = shape.from_swiss(Vector2(679500 - 400, 212250 - 190))
	player.global_position = Vector3(inside.x, shape.height_at(inside.x, inside.y) + 0.2, inside.y)
	await get_tree().create_timer(1.5).timeout
	await _arrived()
	_check("walks into the region", TerrainShape.place == &"rigi", String(TerrainShape.place))


func _arrived() -> void:
	while Journey.is_busy():
		await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout


func _check(what: String, good: bool, details: String) -> void:
	_failures += int(not good)
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, details])
