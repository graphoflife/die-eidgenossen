extends Node
## Walks and skis through the valley by itself. Open valley_test.tscn, press F6; also with --headless.
## _2, _3 and _4 run the other ways, _caves the rest; all at once if you like.

const TIME_SCALE: float = 2.0
## Walked ways, each with the longest time it may take, seconds.
const WALKS: Dictionary[String, float] = {"road": 110.0, "saddle_way": 260.0, "gorge_way": 70.0, "lake_way": 45.0, "cliff_way": 85.0}
const POINT_REACHED: float = 2.5
const LOADS_WITHIN: int = 8000

## Ways this scene runs. ":1" and ":2" = only the first or the second half of a long one.
@export var walks: Array[String] = ["road", "lake_way"]
@export var snow_and_water: bool = true
## valley_test_caves.tscn: ski run, edge, rockfall and caves. Otherwise the ways, water and snow.
@export var under_the_rock: bool = false

var _player: Player
var _rig: Node3D
var _shape: ValleyShape
var _failures: int = 0
var _deepest: float = 0.0


func _ready() -> void:
	var began: int = Time.get_ticks_msec()
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	var loaded: int = Time.get_ticks_msec() - began
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared() as ValleyShape
	# Not the season that the player left the game in.
	Season.use(&"spring")
	Weather.jump_to(&"clear")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	print("loaded in %d ms, wanted: %d" % [loaded, LOADS_WITHIN])
	if under_the_rock:
		await _test_ski_run()
		await _test_edge()
		_check_rockfall()
		await _test_outlet()
		await _walk_in("toll_cave")
		await _walk_in("powder_store")
		await _test_closed()
		await _test_passage()
	else:
		for id: String in walks:
			await _walk(id)
		if snow_and_water:
			_check_snow()
			_check_water()
	print("valley test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _physics_process(_delta: float) -> void:
	if _player != null:
		_deepest = maxf(_deepest, _shape.height_at(_player.global_position.x, _player.global_position.z) - _player.global_position.y)


func _walk(what: String) -> void:
	var id: String = what.get_slice(":", 0)
	var seconds: float = WALKS[id]
	var line: PackedVector2Array = _way(id)
	if what.contains(":"):
		# The halves share a point, so nothing is left out.
		var half: int = line.size() >> 1
		line = line.slice(0, half + 1) if what.ends_with(":1") else line.slice(half)
		seconds *= 0.6
	await _place(line[0], 0.0)
	_deepest = 0.0
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var left: float = seconds
	var next: int = 1
	while next < line.size() and left > 0.0:
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		var out: Vector2 = line[next] - here
		if out.length() < POINT_REACHED:
			next += 1
			continue
		_rig.set(&"yaw", atan2(-out.x, -out.y))
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	_release()
	_check("one can run along %s" % what, next == line.size(), "%d of %d points, %.0f s, at most %.2f m in the ground" % [next, line.size(), seconds - left, _deepest])


func _way(id: String) -> PackedVector2Array:
	var last: Array = ValleyPlan.FILE.data.lines[id][-1]
	for way: GradedWay in _shape.ways:
		if way.line[-1].distance_to(Vector2(last[0], last[1])) < 0.1:
			return way.line
	return PackedVector2Array()


func _check_snow() -> void:
	var saddle: Vector2 = ValleyPlan.point("saddle")
	var up: float = Weather.snow_cover_at(_shape.height_at(saddle.x, saddle.y))
	var end: Vector2 = ValleyPlan.point("abyss") + Vector2(20, 6)
	var down: float = Weather.snow_cover_at(_shape.height_at(end.x, end.y))
	_check("snow on the saddle and to the end of the run, none in town", up > 0.9 and down > 0.5 and Weather.snow_cover_at(ValleyShape.LEVEL) < 0.1, "%.2f, %.2f, %.2f" % [up, down, Weather.snow_cover_at(ValleyShape.LEVEL)])


func _check_water() -> void:
	var outlet: Vector2 = ValleyPlan.point("outlet")
	var deep: float = _shape.water_depth_at(outlet.x, outlet.y)
	_check("deep water at the outlet, dry at the well", deep > 5.0 and not _shape.is_wet(0.0, 0.0), "%.1f m" % deep)
	var stray: int = 0
	for z: int in range(-160, 230, 5):
		for x: int in range(-290, 300, 5):
			var at := Vector2(x, z)
			if not _shape.covered[0].box.has_point(at) and _shape.is_wet(x, z) and _shape.lake_ratio(at) > 1.35 and _shape.brook_distance(at) > 9.0:
				stray += 1
	# Down the bed no dam: across the brook the lowest ground always lies under the water.
	var line: PackedVector2Array = _shape.brook()
	var dams := PackedStringArray()
	# Between its first two points it falls through the air.
	for i: int in range(1, line.size() - 1):
		var across: Vector2 = (line[i + 1] - line[i]).normalized().orthogonal()
		for k: int in ceili(line[i].distance_to(line[i + 1])):
			var middle: Vector2 = line[i].move_toward(line[i + 1], k)
			if _shape.lake_ratio(middle) < 1.2:
				continue
			var deepest: float = -INF
			for off: int in range(-3, 4):
				var spot: Vector2 = middle + across * off
				deepest = maxf(deepest, _shape.water_level_at(spot.x, spot.y) - _shape.height_at(spot.x, spot.y))
			if deepest < 0.15:
				dams.append("(%.0f, %.0f)" % [middle.x, middle.y])
	_check("the brook runs from the fall to the lake without a dam", dams.is_empty(), ", ".join(dams))
	_check("no water where none belongs", stray == 0, "%d spots" % stray)


func _test_ski_run() -> void:
	var line: PackedVector2Array = ValleyPlan.line("ski")
	await _place(line[0] + Vector2(-2, -8), 0.0)
	var skis := Skiing.new()
	_player.go_by(skis)
	_deepest = 0.0
	var fastest: float = 0.0
	var left: float = 120.0
	var calm: float = 0.0
	# Steers down the middle of the run.
	while left > 0.0 and calm < 3.0:
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		var ahead: Vector2 = _ahead(line, here, 26.0) - here
		var turn: float = angle_difference(skis.yaw, atan2(-ahead.x, -ahead.y))
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		if absf(turn) > 0.08:
			Input.action_press(&"move_left" if turn > 0.0 else &"move_right")
		await get_tree().physics_frame
		var step: float = get_physics_process_delta_time()
		left -= step
		fastest = maxf(fastest, _player.velocity.length())
		calm = calm + step if _player.velocity.length() < 0.5 else 0.0
	_release()
	var end: Vector3 = _player.global_position
	var to_edge: float = Vector2(end.x, end.z).distance_to(line[-1])
	_check("the run leads to the flat end and lets one stop before the abyss", to_edge < 110.0 and end.y > ValleyShape.LEVEL + 45.0 and calm >= 3.0,
			"stands %.0f m from the edge, fastest %.0f km/h, %.0f s" % [to_edge, fastest * 3.6, 120.0 - left])


## Over the edge of the abyss: a moment later one stands on safe ground again.
func _test_edge() -> void:
	var safe: Vector2 = ValleyPlan.point("abyss") + Vector2(40, 14)
	await _place(safe, 0.0)
	await _wait(2.0)
	var stood: Vector3 = _player.global_position
	var beyond: Vector2 = ValleyPlan.point("abyss") + Vector2(-90, -30)
	_player.global_position = Vector3(beyond.x, stood.y + 5.0, beyond.y)
	var left: float = 20.0
	while left > 0.0 and _player.global_position.distance_to(stood) > 4.0:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	await _wait(1.5)
	_check("whoever falls into the abyss stands at the last safe place", _player.global_position.distance_to(stood) < 4.0 and _player.is_on_floor(), "after %.1f s, %.1f m away" % [20.0 - left, _player.global_position.distance_to(stood)])


## The road is closed: solid blocks as high as a house stand across the whole gap.
func _check_rockfall() -> void:
	var middle: Vector2 = ValleyPlan.point("rockfall")
	var lowest: float = INF
	for z: int in range(-30, 21, 5):
		var top: float = -INF
		for x: int in range(-14, 19, 4):
			var from := Vector3(middle.x + x, 120.0, middle.y + z)
			var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 160.0)
			var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				top = maxf(top, (hit.position as Vector3).y)
		lowest = minf(lowest, top)
	_check("the heap closes the road across the whole gap", lowest > ValleyShape.LEVEL + 10.0, "at least %.1f m above the square" % (lowest - ValleyShape.LEVEL))


## Dives through the outlet with the keys: under the rock, into the hall, ashore, and up to the bars.
func _test_outlet() -> void:
	var way: CoveredWay = _shape.covered[0]
	var level: float = ValleyShape.LEVEL + ValleyShape.LAKE_LEVEL
	var begin: Vector2 = ValleyPlan.point("outlet") + Vector2(-12, -7)
	await _place(begin, 0.0)
	_player.global_position.y = level - 1.0
	await _wait(0.5)
	Input.action_press(&"move_forward")
	var bars: Vector2 = ValleyPlan.point("grating")
	var left: float = 60.0
	var under_rock: float = 0.0
	var furthest: float = 0.0
	while left > 0.0:
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		var out: Vector2 = bars - here
		furthest = maxf(furthest, begin.distance_to(here))
		if out.length() < 1.4:
			break
		_rig.set(&"yaw", atan2(-out.x, -out.y))
		_rig.set(&"pitch", 0.0)
		var inside: Vector4 = way.at(here)
		var is_sunk: bool = inside.x < INF and ValleyShape.LEVEL + inside.z < level
		var in_hall: bool = here.distance_to(ValleyPlan.point("hall")) < 6.0 or out.length() < 18.0
		if is_sunk:
			under_rock += get_physics_process_delta_time()
		# Four metres down until the hall, then up.
		_press(&"sneak", not in_hall and _player.global_position.y > level - 4.0)
		_press(&"jump", in_hall and _player.global_position.y < level - 0.6)
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	_release()
	await _wait(0.5)
	var end: Vector3 = _player.global_position
	_check("one dives through the outlet into the hall and walks to the bars", left > 0.0 and end.y > level + 0.8 and under_rock > 1.0,
			"%.0f s, %.1f s of it under rock, %.0f m, feet %.1f m above the water" % [60.0 - left, under_rock, furthest, end.y - level])
	Input.action_press(&"move_forward")
	await _wait(2.0)
	_release()
	var stands := Vector2(_player.global_position.x, _player.global_position.z)
	_check("the bars hold", bars.distance_to(stands) < 3.0 and _player.global_position.y > level, "%.1f m from them" % bars.distance_to(stands))


func _press(action: StringName, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


## From outside to the end of a cave on foot.
func _walk_in(id: String) -> void:
	for way: CoveredWay in _shape.covered:
		if way.id != id:
			continue
		var length: float = way.length()
		var from: Vector2 = way.along(0.0)[0]
		await _place(from - from.direction_to(way.along(1.0)[0]) * 4.0, 0.0)
		Input.action_press(&"move_forward")
		var left: float = 20.0
		var next: float = 1.0
		while left > 0.0 and next < length - 2.0:
			var here := Vector2(_player.global_position.x, _player.global_position.z)
			var out: Vector2 = (way.along(next)[0] as Vector2) - here
			if out.length() < 1.0:
				next += 1.0
				continue
			_rig.set(&"yaw", atan2(-out.x, -out.y))
			await get_tree().physics_frame
			left -= get_physics_process_delta_time()
		_release()
		var end: Vector3 = _player.global_position
		var ray := PhysicsRayQueryParameters3D.create(end + Vector3.UP, end + Vector3.UP * 12.0)
		ray.exclude = [_player.get_rid()]
		var roof: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
		_check("one can walk into %s, and it has a roof" % id, left > 0.0 and not roof.is_empty() and absf(end.y - _shape.height_at(end.x, end.z)) < 0.5,
				"%.0f of %.0f m, roof %.1f m up" % [next, length, (roof.position.y - end.y) if not roof.is_empty() else -1.0])


## Without any quest: the passage is shut, no light comes through, and the pickaxe changes nothing.
## In the end the blocks are taken away, as a story would, for the walk that follows.
func _test_closed() -> void:
	var rock: ValleyRock = ValleyRock.here(get_tree())
	var face: Vector2 = ValleyPlan.point("rock_face")
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var holes: int = 0
	for y: int in 12:
		for z: int in 13:
			var from := Vector3(face.x + 5.0, rock.wall.global_position.y + 0.2 + y * 0.35, face.y - 2.1 + z * 0.35)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.LEFT * 22.0))
			holes += 1 if hit.is_empty() else 0
	await _place(face + Vector2(6, 0), PI * 0.5)
	Input.action_press(&"move_forward")
	await _wait(3.0)
	var stood: float = _player.global_position.x
	_player.gear.choose(&"pickaxe")
	_player.gear.draw()
	await _wait(0.6)
	var met: Array[int] = [0]
	(_player.skill as Wielding).landed.connect(func(_what: Object, _material: StringName) -> void: met[0] += 1)
	for i: int in 8:
		# At the start of a frame, like a real key: a press after a timer is seen by nobody.
		await get_tree().process_frame
		Input.action_press(&"use")
		await _wait(0.1)
		Input.action_release(&"use")
		await _wait(1.0)
	_release()
	_player.put_away()
	_check("the passage is closed without a quest, and blows change nothing", holes == 0 and stood > face.x and _player.global_position.x > face.x and met[0] >= 5 and rock.wall.share() == 0.0,
			"%d holes, stopped %.1f m before the face, %d blows met, share %.2f" % [holes, stood - face.x, met[0], rock.wall.share()])
	rock.put_up(3)
	await _wait(0.2)


## Through the rockfall at the height of the road; level, free ground before it.
func _test_passage() -> void:
	var face: Vector2 = ValleyPlan.point("rock_face")
	var through: Vector2 = ValleyPlan.point("rock_through")
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var lowest: float = INF
	var highest: float = -INF
	var stones: int = 0
	for x: int in range(2, 13):
		for z: int in range(-5, 6):
			var at := Vector2(face.x + x, face.y + z)
			var ground: float = _shape.height_at(at.x, at.y)
			lowest = minf(lowest, ground)
			highest = maxf(highest, ground)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 70.0, at.y), Vector3(at.x, 0.0, at.y), 0xFFFFFFFF, [_player.get_rid()]))
			if hit.is_empty() or absf((hit.position as Vector3).y - ground) > 0.4:
				stones += 1
	_check("ten by ten metres of level, free ground before the rock", highest - lowest < 0.8 and stones == 0, "%.2f m between lowest and highest, %d spots taken" % [highest - lowest, stones])
	await _place(face + Vector2(6, 0), 0.0)
	Input.action_press(&"move_forward")
	var left: float = 15.0
	var roof: float = INF
	while left > 0.0 and _player.global_position.x > through.x - 3.0:
		_rig.set(&"yaw", PI * 0.5)
		var here: Vector3 = _player.global_position
		if here.x < face.x - 2.0 and here.x > through.x + 2.0:
			var ray := PhysicsRayQueryParameters3D.create(here + Vector3.UP, here + Vector3.UP * 20.0)
			ray.exclude = [_player.get_rid()]
			var above: Dictionary = space.intersect_ray(ray)
			roof = minf(roof, (above.position as Vector3).y - here.y if not above.is_empty() else 99.0)
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	_release()
	_check("one can walk through the rockfall, under a roof", left > 0.0 and roof > 2.2 and roof < 5.0, "%.1f s, roof %.1f m up, %.0f m long" % [15.0 - left, roof, face.x - through.x])


## The point of a line so many metres further than the nearest one.
func _ahead(line: PackedVector2Array, here: Vector2, metres: float) -> Vector2:
	var best: float = INF
	var piece: int = 0
	var on: Vector2 = line[0]
	for i: int in line.size() - 1:
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(here, line[i], line[i + 1])
		if spot.distance_to(here) < best:
			best = spot.distance_to(here)
			piece = i
			on = spot
	while piece < line.size() - 1:
		var rest: float = on.distance_to(line[piece + 1])
		if rest >= metres:
			return on.move_toward(line[piece + 1], metres)
		metres -= rest
		piece += 1
		on = line[piece]
	return on


func _place(at: Vector2, yaw: float) -> void:
	_release()
	_player.on_foot()
	_player.velocity = Vector3.ZERO
	_player.global_position = _shape.on_ground(at, 0.05)
	_rig.set(&"yaw", yaw)
	_rig.call(&"snap")
	await _wait(0.4)


func _release() -> void:
	for action: StringName in [&"move_forward", &"run", &"move_left", &"move_right", &"sneak", &"jump"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
