extends Node
## Open tools/mood_music_test.tscn and press F6; also works with --headless
## --fixed-fps 60. Does the right music belong to town, meadow, night, summit,
## bench and storm, does it begin, end and fade? About a minute.

## mood_music_test_summit.tscn and _places.tscn: only the mountain top, only the moods of places and weather.
@export var summit_only: bool = false
@export var places_only: bool = false

var _failures: int = 0


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	if places_only:
		await _places(tree)
		_end(tree)
		return
	if summit_only:
		await _summit(tree)
		_end(tree)
		return
	for all: Array in MoodMusic.PIECES.values():
		for name_of: String in all:
			var stream := load(MoodMusic.FOLDER + name_of + ".ogg") as AudioStreamOggVorbis
			_check(stream != null and stream.get_length() > 10.0 and not stream.loop, "%s can be played once" % name_of)
	await _open(tree, &"lucerne_1478")
	Weather.jump_to(&"clear")
	DayClock.set_hours(11.0)
	var shape: TerrainShape = TerrainShape.shared()
	var player := tree.get_first_node_in_group(&"player") as Player
	var middle := Vector2.ZERO
	for house: Dictionary in shape.houses():
		middle += (house.at as Vector2) / shape.houses().size()
	var best: Vector2 = shape.houses()[0].at
	for house: Dictionary in shape.houses():
		if middle.distance_to(house.at) < middle.distance_to(best):
			best = house.at
	_check(MoodMusic.is_in_town(shape, best), "between the houses is the town")
	_check(not MoodMusic.is_in_town(shape, best + Vector2(5000, 0)), "far out is not the town")
	await _stand(tree, player, shape, best)
	_check(MoodMusic.mood == &"town_day", "town by day, is %s" % MoodMusic.mood)
	MoodMusic._wait = 0.0
	await _seconds(tree, 1.0)
	_check(MoodMusic.piece == "lucerne_day", "the piece of the town begins, is '%s'" % MoodMusic.piece)
	DayClock.set_hours(23.5)
	await _seconds(tree, 2.5)
	_check(MoodMusic.mood == &"town_night" and MoodMusic.piece == "lucerne_day", "night does not cut the piece off")
	Weather.jump_to(&"blizzard" if Weather.states.has(&"blizzard") else &"storm")
	await _seconds(tree, MoodMusic.fade_out_seconds + 3.0)
	_check(MoodMusic.mood == &"silence" and MoodMusic.piece == "", "a storm silences it, is %s '%s'" % [MoodMusic.mood, MoodMusic.piece])
	await _open(tree, &"entlebuch_1478")
	Weather.jump_to(&"clear")
	DayClock.set_hours(11.0)
	await _seconds(tree, 2.5)
	_check(MoodMusic.mood in [&"day", &"village"], "outside by day, is %s" % MoodMusic.mood)
	MoodMusic._wait = 0.0
	await _seconds(tree, 1.0)
	_check(MoodMusic.piece != "", "a thought by day begins, is '%s'" % MoodMusic.piece)
	Journey.play(Cards.find(&"maeris_bench"))
	await Journey.started
	await _seconds(tree, MoodMusic.fade_out_seconds + 2.5)
	_check(MoodMusic.mood == &"silence" and MoodMusic.piece == "", "a bench is silent")
	_end(tree)


func _summit(tree: SceneTree) -> void:
	await _open(tree, &"rigi")
	var shape: TerrainShape = TerrainShape.shared()
	var top := Vector2.ZERO
	var height: float = -INF
	for x: int in range(-400, 401, 20):
		for z: int in range(-400, 401, 20):
			if shape.height_at(x, z) > height:
				height = shape.height_at(x, z)
				top = Vector2(x, z)
	_check(MoodMusic.is_on_summit(shape, top), "the Rigi is a summit at %s" % top)


func _places(tree: SceneTree) -> void:
	await _open(tree, &"entlebuch_1478")
	var shape: TerrainShape = TerrainShape.shared()
	var player := tree.get_first_node_in_group(&"player") as Player
	Weather.jump_to(&"clear")
	var scene: Node = tree.current_scene
	var village := Vector2.INF
	var meadow := Vector2.INF
	for x: int in range(-440, 441, 40):
		for z: int in range(-440, 441, 40):
			var at := Vector2(x, z)
			if MoodMusic.is_in_village(shape, at):
				village = at
			elif shape.building_distance(x, z) > 150.0 and not MoodMusic.is_on_summit(shape, at):
				meadow = at
	_check(village != Vector2.INF and meadow != Vector2.INF, "village at %s, open land at %s" % [village, meadow])
	var out := Vector3(meadow.x, shape.height_at(meadow.x, meadow.y), meadow.y)
	var home := Vector3(village.x, shape.height_at(village.x, village.y), village.y)
	var noon: float = 12.5
	var said: Array = [
		[&"village", home, noon], [&"day", out, noon], [&"dawn", out, DayClock.sunrise() + 0.3],
		[&"dusk", out, DayClock.sunset() - 0.3], [&"night", home, 23.5],
	]
	for row: Array in said:
		var felt: StringName = MoodMusic._feel_place(scene, shape, row[1], row[2])
		_check(felt == row[0], "%s at %.1f h, is %s" % [row[0], row[2], felt])
	Weather.jump_to(&"rain")
	await _seconds(tree, 0.5)
	_check(MoodMusic._feel_place(scene, shape, out, noon) == &"rain", "rain, is %s" % MoodMusic._feel_place(scene, shape, out, noon))
	Weather.jump_to(&"thick_fog")
	await _seconds(tree, 1.5)
	_check(MoodMusic.mood == &"silence", "in thick fog one listens, is %s" % MoodMusic.mood)
	Season.use(&"winter")
	Weather.jump_to(&"clear")
	await _seconds(tree, 0.5)
	_check(MoodMusic._feel_place(scene, shape, out, noon) == &"winter", "snow, is %s" % MoodMusic._feel_place(scene, shape, out, noon))
	for room: RoomZone in tree.get_nodes_in_group(RoomZone.GROUP):
		if room.get_parent() is Inn:
			player.global_position = room.global_position
			DayClock.set_hours(19.0)
			await _seconds(tree, 1.5)
			_check(MoodMusic.mood == &"inn", "evening in the inn, is %s" % MoodMusic.mood)
	await _open(tree, &"ruetli_1291")
	Weather.jump_to(&"clear")
	await _seconds(tree, 1.5)
	_check(MoodMusic.mood == &"ruetli", "the meadow of the oath, is %s" % MoodMusic.mood)


func _end(tree: SceneTree) -> void:
	print("mood_music_test: %d failure(s)" % _failures)
	tree.quit(_failures)


func _open(tree: SceneTree, id: StringName) -> void:
	Journey.travel(id)
	var before: Node = tree.current_scene
	while Journey.is_busy() or tree.current_scene == before or tree.current_scene == null:
		await tree.process_frame
	await _seconds(tree, 1.5)


func _stand(tree: SceneTree, player: Player, shape: TerrainShape, at: Vector2) -> void:
	player.global_position = Vector3(at.x, shape.height_at(at.x, at.y) + 12.0, at.y)
	await _seconds(tree, 1.5)


func _seconds(tree: SceneTree, count: float) -> void:
	await tree.create_timer(count).timeout


func _check(right: bool, what: String) -> void:
	print("ok   " if right else "FAIL ", what)
	if not right:
		_failures += 1
