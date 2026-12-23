extends Node
## Open tools/years_test_land.tscn or years_test_walk.tscn and press F6. The same spot in other
## years: the rockslide of Goldau changes the land exactly where its patch says
## so and nowhere else, and one can walk in both Goldaus and on the Ruetli.

## False = the land, true = walking. Two scenes, so they can run at the same time.
@export var walks: bool = false
@export var patch_file: String = "res://data/land/patches/goldau_before_1806"
## So far around the patch nothing else may differ, metres.
@export var around: float = 2000.0
@export var step: float = 25.0
## Regions with their year.
@export var regions: Dictionary[StringName, int] = {&"goldau_1478": 1478, &"goldau_1807": 1807, &"ruetli_1291": 1291}
## A stretch of the first ways that is really walked: at most so many seconds.
@export var walk_seconds: float = 18.0

const AS_TODAY: int = 128
const LAKE: int = 255
## What stands in the way: a body of this size, this high above the ground.
const BODY := Vector2(0.35, 1.5)
const LIFTED: float = 1.35

var _failures: int = 0


func _ready() -> void:
	if walks:
		# The scene changes now, so this node moves out of it.
		var root: Window = get_tree().root
		await get_tree().process_frame
		root.remove_child(self)
		root.add_child(self)
		root.get_tree().current_scene = null
		for id: StringName in regions:
			await _test_walking(id)
	else:
		_test_patch()
		for id: StringName in regions:
			_test_ways(id)
	print("years test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_patch() -> void:
	var patch: Dictionary = (load(patch_file + ".json") as JSON).data
	var picture: Image = (load(patch_file + ".png") as Image)
	var corner := Vector2(patch.corner[0], patch.corner[1])
	WorldTime.use(1806)
	var before: SwissLand = SwissLand.shared()
	WorldTime.use(1807)
	var after: SwissLand = SwissLand.shared()
	var outside: int = 0
	var inside: int = 0
	var unchanged: int = 0
	var wrong: int = 0
	var lakes: int = 0
	var highest: float = 0.0
	var margin: int = int(around / step)
	for row: int in range(-margin, picture.get_height() + margin):
		for column: int in range(-margin, picture.get_width() + margin):
			var at: Vector2 = corner + Vector2(column, -row) * step
			var apart: float = before.height_at(at.x, at.y) - after.height_at(at.x, at.y)
			var differs: bool = absf(apart) > 0.01 or before.is_lake(at.x, at.y) != after.is_lake(at.x, at.y)
			if column < 0 or row < 0 or column >= picture.get_width() or row >= picture.get_height() or picture.get_pixel(column, row).b8 == AS_TODAY:
				outside += int(differs)
				continue
			inside += 1
			unchanged += int(not differs)
			highest = maxf(highest, absf(apart))
			var said: Color = picture.get_pixel(column, row)
			wrong += int(absf(before.height_at(at.x, at.y) - (said.r8 + 256 * said.g8) * 0.25) > 0.01) + int(before.is_lake(at.x, at.y) != (said.b8 == LAKE))
			lakes += int(before.is_lake(at.x, at.y) and not after.is_lake(at.x, at.y))
	_check("nothing changes outside the patch", outside == 0, "%d points" % outside)
	_check("the patch lies as it was made", inside > 5000 and wrong == 0, "%d points, %d wrong" % [inside, wrong])
	_check("almost all of it differs from today", unchanged < inside * 0.05, "%d the same, up to %.0f m apart" % [unchanged, highest])
	_check("Lake Lauerz loses about a seventh", lakes * step * step > 350000.0 and lakes * step * step < 750000.0, "%.2f km2" % (lakes * step * step / 1e6))
	_check("bare ground only after the slide", before.cover_at(684300, 211370) == 0.0 and after.cover_at(684300, 211370) < -0.9 and after.cover_at(679500, 212250) == 0.0, "")


func _test_ways(id: StringName) -> void:
	WorldTime.use(regions[id])
	_check("%s is valid in its year" % id, Regions.at(Regions.find(id).middle).get("id", "") == String(id), "")
	TerrainShape.use(id)
	var shape: SettledShape = TerrainShape.shared()
	var wet: int = 0
	var walled: int = 0
	var steepest: float = 0.0
	for way: GradedWay in shape.ways:
		for i: int in way.line.size():
			var at: Vector2 = way.line[i]
			if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF - 4.0:
				continue
			wet += int(shape.is_wet(at.x, at.y))
			# The last steps lead to a door.
			walled += int(shape.building_distance(at.x, at.y) < 0.6 and i > 1 and i < way.line.size() - 2)
			if way.kind == GradedWay.Kind.CART:
				steepest = maxf(steepest, absf(way.grade_at(i)))
	_check("%s: ways are dry and lead past the houses" % id, wet == 0 and walled == 0, "%d wet, %d in a wall" % [wet, walled])
	_check("%s: a cart can use the roads" % id, steepest < 0.30, "steepest %.2f" % steepest)


func _test_walking(id: StringName) -> void:
	var region: Dictionary = Regions.find(id)
	Weather.auto_change = false
	Journey.visit(region.middle, "", regions[id])
	while Journey.is_busy():
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_check("opens %s" % id, TerrainShape.place == id, String(TerrainShape.place))
	var shape: SettledShape = TerrainShape.shared()
	var player: CharacterBody3D = get_tree().get_first_node_in_group(&"player")
	var form := CapsuleShape3D.new()
	form.radius = BODY.x
	form.height = BODY.y
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = form
	query.exclude = [player.get_rid()]
	var blocked := PackedVector2Array()
	for way: GradedWay in shape.ways:
		for i: int in range(1, way.line.size() - 2):
			var at: Vector2 = way.line[i]
			if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF - 26.0:
				continue
			query.transform = Transform3D(Basis.IDENTITY, shape.on_ground(at, LIFTED))
			if not player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				blocked.append(at)
	_check("%s: nothing stands on the ways" % id, blocked.is_empty(), "%d spots %s" % [blocked.size(), blocked.slice(0, 5)])
	# Really walk: across the bridge in Goldau, out of the forest on the Ruetli.
	var line: PackedVector2Array = shape.ways[0].line
	var from: Vector2 = line[-1] if String(id).begins_with("goldau") else line[int(line.size() * 0.55)]
	var to: Vector2 = shape.ways[1].line[2] if String(id).begins_with("goldau") else line[int(line.size() * 0.55) + 8]
	player.global_position = shape.on_ground(from, 0.2)
	player.get_node("CameraRig").set("yaw", Vector2(-(to - from).x, -(to - from).y).angle_to(Vector2(0, 1)))
	await get_tree().create_timer(0.8).timeout
	Input.action_press(&"move_forward")
	var closest: float = INF
	var steps: int = int(walk_seconds * Engine.physics_ticks_per_second)
	while steps > 0 and closest > 1.6:
		await get_tree().physics_frame
		steps -= 1
		closest = minf(closest, Vector2(player.global_position.x, player.global_position.z).distance_to(to))
	Input.action_release(&"move_forward")
	_check("%s: walked %.0f m on the way" % [id, from.distance_to(to)], closest <= 1.6, "%.1f m missing" % closest)


func _check(what: String, good: bool, details: String) -> void:
	_failures += int(not good)
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, details])
