extends Node
## Open one of tools/years_switch_*.tscn and press F6. Changes the year at the
## same spot, again and again: one always stands dry and free with the same view,
## and nothing of the other year stays. The parts can run at the same time.

@export_enum("quay", "quay_more", "water", "memory", "borders_east", "borders_south") var part: String = "quay"

const TIME_SCALE: float = 3.0
const BODY := Vector2(0.30, 1.4)
## Metres one may be moved: from the open lake to the nearest shore.
const FARTHEST: float = 230.0
const HOUR: float = 15.4
## Growth allowed from the first full round to the last, megabytes and objects.
const MORE_MEMORY: float = 12.0
const MORE_OBJECTS: int = 400
const SWITCHES: int = 10
## On a busy computer it ends after so many seconds, but never before six switches.
const LONGEST: float = 225.0

## Swiss coordinates: beside the chapel, on the later quay, in the old lake.
const CHAPEL := Vector2(666062, 211646)
const PROMENADE := Vector2(666500, 211832)
const OPEN_LAKE := Vector2(666420, 211690)

var _failures: int = 0
var _around: Array[String] = []


func _ready() -> void:
	Weather.auto_change = false
	DayClock.running = false
	DayClock.set_hours(HOUR)
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	var root: Window = get_tree().root
	await get_tree().process_frame
	root.remove_child(self)
	root.add_child(self)
	get_tree().current_scene = null
	_around = _outside()
	match part:
		"quay":
			await _start(CHAPEL, 1478)
			await _rounds(CHAPEL, [1950, 1355, 1993, 1700])
		"quay_more":
			await _start(PROMENADE, 1355)
			await _rounds(PROMENADE, [1950, 1700, 1950, 1993, 1950, 1478])
		"water":
			await _start(OPEN_LAKE, 1478)
			await _swim_and_switch()
			await _sit_and_switch()
		"memory":
			await _start(PROMENADE, 1950)
			await _ten_times()
		"borders_east":
			await _start(PROMENADE, 1950)
			await _cross(Vector2(1, 0))
		"borders_south":
			await _start(PROMENADE, 1950)
			await _cross(Vector2(0, -1))
	print("years switch test, %s: %d failure(s)" % [part, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _start(at: Vector2, year: int) -> void:
	Journey.visit(at, "", year)
	await _arrived()
	# The first place builds the row of buttons; from here on nothing may be added.
	_around = _outside()


func _rounds(spot: Vector2, years: Array[int]) -> void:
	for i: int in years.size():
		var turn: float = wrapf(0.7 + i * 0.9, -PI, PI)
		_rig().set(&"yaw", turn)
		var before: Vector2 = _here()
		Journey.change_year(years[i])
		await _arrived()
		_inspect("%d at %s" % [years[i], "the chapel" if spot == CHAPEL else "the promenade"], years[i], before, turn)


func _inspect(what: String, year: int, before: Vector2, turn: float) -> void:
	var player: Player = _player()
	var at: Vector3 = player.global_position
	var shape: TrueShape = TerrainShape.shared()
	var region: Dictionary = Regions.at(before)
	_check("%s: right year and place" % what, WorldTime.year == year and get_tree().current_scene.scene_file_path == region.get("scene", Journey.OPEN_SCENE), "%d %s" % [WorldTime.year, get_tree().current_scene.scene_file_path])
	_check("%s: stands dry and free" % what, player.is_on_floor() and not shape.is_wet(at.x, at.z, 0.1) and at.y > 0.2 and _is_free(player), "%.1f m above the lake, on floor %s, free %s" % [at.y, player.is_on_floor(), _is_free(player)])
	_check("%s: near the same spot" % what, before.distance_to(_here()) < FARTHEST, "%.0f m away" % before.distance_to(_here()))
	_check("%s: same view" % what, absf(angle_difference(_rig().get(&"yaw"), turn)) < 0.06, "%.2f instead of %.2f" % [_rig().get(&"yaw"), turn])
	_check("%s: hour, season and weather go on" % what, absf(DayClock.hours - HOUR) < 0.05 and Season.current == &"summer" and Weather.weights[&"clear"] > 0.99, "%.2f %s" % [DayClock.hours, Season.current])
	_check("%s: nothing is left over" % what, _outside() == _around and get_tree().get_nodes_in_group(&"player").size() == 1, str(_outside().filter(func(one: String) -> bool: return one not in _around)) + " instead of " + str(_around.filter(func(one: String) -> bool: return one not in _outside())) if _outside() != _around else "")


func _swim_and_switch() -> void:
	var player: Player = _player()
	var shape: TrueShape = TerrainShape.shared()
	for year: int in [1950, 1355, 1950]:
		player = _player()
		shape = TerrainShape.shared()
		var deep: Vector2 = shape.from_swiss(OPEN_LAKE)
		player.global_position = Vector3(deep.x, -1.2, deep.y)
		await _wait(2.0)
		_check("swims in the lake before %d" % year, not player.is_on_floor() and player.global_position.y < 0.3, "%.1f" % player.global_position.y)
		var before: Vector2 = _here()
		var turn: float = _rig().get(&"yaw")
		Journey.change_year(year)
		await _arrived()
		_inspect("swimming to %d" % year, year, before, turn)


## A boat is left behind in its year.
func _sit_and_switch() -> void:
	await _start(CHAPEL, 1478)
	var boat: Node = get_tree().current_scene.get_node("World/RowingBoat")
	boat.call(&"board")
	await _wait(1.0)
	var before: Vector2 = _here()
	var turn: float = _rig().get(&"yaw")
	Journey.change_year(1950)
	await _arrived()
	_inspect("from the boat to 1950", 1950, before, turn)
	var from: Vector3 = _player().global_position
	Input.action_press(&"move_forward")
	await _wait(1.5)
	Input.action_release(&"move_forward")
	_check("walks again after the boat", from.distance_to(_player().global_position) > 0.8, "%.1f m" % from.distance_to(_player().global_position))


func _ten_times() -> void:
	var first := Vector3.ZERO
	var last := Vector3.ZERO
	var done: int = 0
	for i: int in SWITCHES:
		if done >= 6 and Time.get_ticks_msec() / 1000.0 > LONGEST:
			break
		Journey.change_year(1478 if i % 2 == 0 else 1950)
		await _arrived()
		if i % 2 == 1:
			await _wait(1.0)
			last = Vector3(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			print("      switch %d: %.1f MB, %d objects, %d orphans" % [i + 1, last.x, last.y, last.z])
			if i == 1:
				first = last
		done = i + 1
	_check("memory does not grow over %d switches" % done, last.x - first.x < MORE_MEMORY, "%.1f MB more than after the second" % (last.x - first.x))
	_check("no objects are left", last.y - first.y < MORE_OBJECTS and last.z <= first.z, "%d more objects, %d more orphans" % [last.y - first.y, last.z - first.z])


## Over the border into the next square and back.
func _cross(way: Vector2) -> void:
	await _start(PROMENADE, 1950)
	for back: bool in [false, true]:
		var shape: TrueShape = TerrainShape.shared()
		var aim: Vector2 = -way if back else way
		var edge: Vector2 = shape.from_swiss(_here())
		if back:
			# Deep enough inside the square of 1950, where it takes over.
			edge = shape.from_swiss((Vector2(667008, 211915) if way.x > 0.0 else Vector2(666540, 212230)))
		else:
			edge = Vector2(616, -215) if way.x > 0.0 else Vector2(60, -616)
		_player().global_position = shape.on_ground(edge, 0.3)
		_rig().set(&"yaw", atan2(-aim.x, -aim.y))
		await _until_moved()
		_check("%s the square %s" % ["back into" if back else "out of", "in the east" if way.x > 0.0 else "in the north"], (TerrainShape.place == &"lucerne_1950") == back and WorldTime.year == 1950 and _player().is_on_floor(), "%s, year %d" % [TerrainShape.place, WorldTime.year])


func _until_moved() -> void:
	var left: float = 12.0
	while not Journey.is_busy() and left > 0.0:
		left -= get_process_delta_time()
		await get_tree().process_frame
	await _arrived()


func _is_free(player: Player) -> bool:
	var form := CapsuleShape3D.new()
	form.radius = BODY.x
	form.height = BODY.y
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = form
	query.exclude = [player.get_rid()]
	query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 1.05)
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Everything in the tree that belongs to no scene, with its sounds and lights.
func _outside() -> Array[String]:
	var found: Array[String] = []
	for child: Node in get_tree().root.get_children():
		# The canvases of LastingPicture outlive every place on purpose.
		if child == self or child == get_tree().current_scene or child is SubViewport:
			continue
		found.append("%s %d" % [child.name, child.find_children("*", "", true, false).size()])
	return found


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _rig() -> Node3D:
	return _player().get_node("CameraRig")


func _here() -> Vector2:
	return (TerrainShape.shared() as TrueShape).to_swiss(_player().global_position.x, _player().global_position.z)


func _arrived() -> void:
	var start: int = Time.get_ticks_msec()
	await get_tree().process_frame
	while Journey.is_busy():
		await get_tree().process_frame
	print("      %d ready after %.1f s" % [WorldTime.year, (Time.get_ticks_msec() - start) / 1000.0])
	await _wait(1.0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok  " if good else "FAIL", what, detail])
	_failures += int(not good)
