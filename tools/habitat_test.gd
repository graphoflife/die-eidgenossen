extends Node
## Open tools/habitat_test.tscn and press F6. Checks that every animal keeps to
## the heights, seasons, hours and years of data/animals.json, in every place.
## Also works with --headless.

## habitat_test_lucerne and habitat_test_high do the other places; all can run at once.
@export var places: Array[StringName] = [&"entlebuch_1478", &"entlebuch_pass_1478"]
## So many spots per place, from the lowest to the highest.
@export var spots: int = 4
@export var hours: PackedFloat32Array = [10.0, 21.5]
## Shorter, and on a busy computer not every kind has found its place yet.
@export var seconds_per_spot: float = 2.0
## Animals that must be met somewhere in a place, in some season.
const MUST_MEET: Dictionary = {
	&"entlebuch_1478": [&"cows", &"goats", &"dipper", &"grey_wagtail", &"buzzard", &"kestrel"],
	&"entlebuch_pass_1478": [&"marmots", &"choughs", &"eagle", &"chamois"],
	&"lucerne_1478": [&"gulls", &"grebes", &"ducks", &"stork"],
	&"pilatus": [&"choughs", &"eagle", &"ibex", &"pipits"],
	&"rigi": [&"eagle", &"kestrel"],
}
## Spots at the river and at the lake.
const WATERS: Dictionary = {&"entlebuch_1478": [Vector2(-312, 88)], &"lucerne_1478": [Vector2(120, 40)]}
const NEVER_IN_1478: Array[StringName] = [&"mute_swan", &"yellow_legged_gull", &"alpine_swift"]

var _failures: int = 0


func _ready() -> void:
	Weather.auto_change = false
	DayClock.running = false
	_test_table()
	for place: StringName in places:
		await _test_place(place)
	print("habitat test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_table() -> void:
	var wrong := PackedStringArray()
	for key: String in AnimalTable.lines():
		var line: Dictionary = AnimalTable.lines()[key]
		for field: String in ["de", "gsw", "where", "metres", "numbers", "hours", "groups", "in_1478"]:
			if not line.has(field):
				wrong.append("%s has no %s" % [key, field])
		if line.has("place") and not LifeCast.PLACES.has(StringName(line.place)):
			wrong.append("%s: unknown place %s" % [key, line.place])
	for id: StringName in NEVER_IN_1478:
		if AnimalTable.lives_in(id, 1478):
			wrong.append("%s in 1478" % id)
	_check("the table is complete", wrong.is_empty(), "%d animals %s" % [AnimalTable.lines().size(), wrong])


func _test_place(place: StringName) -> void:
	var main: Node = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(main)
	Weather.jump_to(&"clear")
	var life: SmallLife = main.get_node("World/SmallLife")
	var player: CharacterBody3D = main.get_node("Player")
	var shape: TerrainShape = TerrainShape.shared()
	var wrong: Dictionary = {}
	var met: Dictionary = {}
	for season: int in 4:
		Season.use([&"spring", &"summer", &"autumn", &"winter"][season])
		for hour: float in hours:
			DayClock.set_hours(hour)
			for spot: Vector3 in _spots(shape):
				player.global_position = spot + Vector3.UP * 0.3
				life.sense.arrive_again()
				await get_tree().create_timer(seconds_per_spot).timeout
				for id: StringName in life.kinds:
					var kind: LifeKind = life.kinds[id]
					for group: LifeGroup in kind.groups:
						if group.members.is_empty() or group.members[0].leaving:
							continue
						var above_sea: float = shape.sea_height(shape.height_at(group.home.x, group.home.z))
						met[id] = Vector2(minf((met.get(id, Vector2(INF, 0)) as Vector2).x, above_sea), maxf((met.get(id, Vector2(INF, 0)) as Vector2).y, above_sea))
						var home: Vector2 = AnimalTable.metres(id, season)
						# A few steps up or down from the first home are allowed.
						if above_sea < home.x - 45.0 or above_sea > home.y + 45.0:
							wrong[id] = "%d m in season %d, home %s" % [above_sea, season, home]
						if (AnimalTable.line(id).numbers as Array)[season] <= 0.0:
							wrong[id] = "there in season %d" % season
						if not AnimalTable.lives_in(id, WorldTime.year):
							wrong[id] = "not in this year"
	_check("%s: every animal at its height and in its season" % place, wrong.is_empty(), str(wrong))
	var missing: Array = MUST_MEET[place].filter(func(id: StringName) -> bool: return not met.has(id))
	var list := PackedStringArray()
	for id: StringName in met:
		list.append("%s %d-%d" % [id, (met[id] as Vector2).x, (met[id] as Vector2).y])
	_check("%s: its own animals are there" % place, missing.is_empty(), "missing %s; met %s" % [missing, ", ".join(list)])
	if place == &"lucerne_1478":
		await _test_gulls(life, player)
	main.free()


## A boat goes out on the lake; gulls must come after it, and never into a wall.
func _test_gulls(life: SmallLife, player: CharacterBody3D) -> void:
	const BOAT_PACE: float = 1.6
	const ROW_TIME: float = 22.0
	Season.use(&"winter")
	DayClock.set_hours(11.0)
	player.set_physics_process(false)
	var boat := Node3D.new()
	boat.add_to_group(Gulls.BOATS)
	add_child(boat)
	boat.global_position = Vector3(120, _lake(), 40)
	player.global_position = boat.global_position + Vector3.UP * 0.4
	life.sense.arrive_again()
	var gulls: Gulls = life.kinds[&"gulls"]
	var closest: float = INF
	var followers: int = 0
	var inside: int = 0
	var before: Dictionary = {}
	var time: float = 0.0
	while time < ROW_TIME:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		time += delta
		boat.global_position += Vector3(1, 0, -0.3).normalized() * BOAT_PACE * delta
		player.global_position = boat.global_position + Vector3.UP * 0.4
		var now: int = 0
		for gull: Animal in gulls.animals:
			if gull.state == Gulls.FOLLOW:
				now += 1
				closest = minf(closest, gull.at.distance_to(boat.global_position))
			if before.has(gull) and not life.sense.is_open(before[gull], gull.at + Vector3.UP * 0.2):
				inside += 1
			before[gull] = gull.at + Vector3.UP * 0.2
		followers = maxi(followers, now)
	boat.queue_free()
	_check("gulls follow a boat", followers > 0 and closest < 9.0, "%d behind it, nearest %.1f m, %d there" % [followers, closest, gulls.animals.size()])
	_check("gulls never fly through anything", inside == 0, "%d steps" % inside)


## Dry, open spots from low to high, always the same ones.
func _spots(shape: TerrainShape) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1478
	var all: Array[Vector3] = []
	for i: int in 400:
		var x: float = rng.randf_range(-430.0, 430.0)
		var z: float = rng.randf_range(-430.0, 430.0)
		var y: float = shape.height_at(x, z)
		if not shape.is_wet(x, z, 0.2) and shape.normal_at(x, z).y > 0.8 and shape.building_distance(x, z) > 3.0:
			all.append(Vector3(x, y, z))
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	var result: Array[Vector3] = []
	for i: int in spots:
		result.append(all[int((all.size() - 1) * float(i) / maxi(spots - 1, 1))])
	for at: Vector2 in WATERS.get(TerrainShape.place, []):
		result.append(Vector3(at.x, shape.height_at(at.x, at.y), at.y))
	return result


func _check(what: String, passed: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, detail])
	if not passed:
		_failures += 1


func _lake() -> float:
	return TerrainShape.shared().water_level_at(120.0, 40.0)
