extends Node
## Open tools/walk_test.tscn and press F6. Walks the player around by itself
## and checks ground contact, speeds, trees, borders and weather blending.

## The place that is tested.
@export_file("*.tscn") var scene: String = "res://scenes/main.tscn"

const TIME_SCALE: float = 3.0

var _player: CharacterBody3D
var _rig: Node3D
var _failures: int = 0


func _ready() -> void:
	var main: Node = (load(scene) as PackedScene).instantiate()
	main.name = "Main"
	add_child(main)
	_player = main.get_node("Player")
	_rig = _player.get_node("CameraRig")
	Season.use(&"spring")
	Weather.auto_change = false
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _run()
	print("walk test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _run() -> void:
	await _wait(1.0)
	_check("stands on the ground", _player.is_on_floor() and absf(_above_ground()) < 0.3, "%.2f m above" % _above_ground())
	await _walk("walks on flat ground", Vector2(-240, 60), 0.0, false, 2.3, 2.8)
	await _walk("runs on flat ground", Vector2(-240, 60), 0.0, true, 5.0, 5.8)
	await _walk("climbs slower than it walks", Vector2(-190, -10), -90.0, false, 0.6, 2.4)
	_test_way_to_pass()
	_test_sun_behind_mountain()
	_test_water_shape()
	await _test_inn()
	await _test_walls()
	await _test_sounds()
	_test_quality()
	await _test_wading()
	await _test_jump()
	await _test_border()
	await _test_tree()
	await _test_blend()


func _walk(what: String, from: Vector2, yaw: float, run: bool, slowest: float, fastest: float) -> void:
	await _place(from, yaw)
	Input.action_press(&"move_forward")
	if run:
		Input.action_press(&"run")
	await _wait(1.0)
	var start: Vector3 = _player.global_position
	await _wait(3.0)
	var speed: float = Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length() / 3.0
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	_check(what, speed >= slowest and speed <= fastest and absf(_above_ground()) < 0.6,
			"%.2f m/s, %.2f m above ground, climbed %.1f m" % [speed, _above_ground(), _player.global_position.y - start.y])


## Flood fill over the height grid: is there a walkable way up?
func _test_way_to_pass() -> void:
	const CELL: float = 4.0
	const CELLS: int = 250
	var shape: EntlebuchShape = EntlebuchShape.valley()
	var start := Vector2i(72, 142)  # near the player start
	var goal := Vector2i(int((EntlebuchShape.PASS_X + 500.0) / CELL), int((EntlebuchShape.PASS_Z + 500.0) / CELL))
	var steepest: float = tan(deg_to_rad(40.0)) * CELL
	var seen: Dictionary = {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty() and not seen.has(goal):
		var cell: Vector2i = open.pop_back()
		var height: float = shape.height_at(cell.x * CELL - 500.0, cell.y * CELL - 500.0)
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + side
			if seen.has(next) or next.x < 0 or next.y < 0 or next.x >= CELLS or next.y >= CELLS:
				continue
			if absf(shape.height_at(next.x * CELL - 500.0, next.y * CELL - 500.0) - height) < steepest:
				seen[next] = true
				open.append(next)
	_check("the pass can be reached on foot", seen.has(goal), "%d cells searched" % seen.size())


func _test_sun_behind_mountain() -> void:
	var shape: EntlebuchShape = EntlebuchShape.valley()
	var valley := Vector3(-262.0, shape.height_at(-262.0, 100.0) + 1.6, 100.0)
	var low: float = shape.degrees_above_skyline(valley, Vector3(1.0, 0.2, 0.0).normalized())
	var high: float = shape.degrees_above_skyline(valley, Vector3(0.3, 1.0, 0.0).normalized())
	_check("mountains hide a low sun", low < 0.0 and high > 0.0, "low sun %.1f°, high sun %.1f° above the skyline" % [low, high])


func _test_water_shape() -> void:
	var shape: EntlebuchShape = EntlebuchShape.valley()
	var uphill: int = 0
	var dry: int = 0
	for z: int in range(-500, 500, 2):
		if shape.water_height(z) > shape.water_height(z + 2) + 0.0001:
			uphill += 1
		if shape.water_depth_at(shape.river_x(z), z) < 0.1:
			dry += 1
	_check("the river always flows downhill", uphill == 0, "%d places uphill" % uphill)
	_check("the river never runs dry", dry == 0, "%d dry places" % dry)


func _test_wading() -> void:
	var shape: EntlebuchShape = EntlebuchShape.valley()
	await _place(Vector2(-268, -133), 90.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(12.0)
	var there: Vector3 = _player.global_position
	var depth: float = shape.water_depth_at(there.x, there.z)
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	_check("the player swims in deep water", (_player as Player).moves.kind == Moves.Kind.SWIM, "%.2f m of water" % depth)
	_rig.set("yaw", deg_to_rad(-90.0))
	Input.action_press(&"move_forward")
	await _wait(22.0)
	Input.action_release(&"move_forward")
	there = _player.global_position
	_check("the player gets out of the water again", shape.water_depth_at(there.x, there.z) < 0.05, "x = %.1f" % there.x)


## Up the steps, through the door, and out again.
func _test_inn() -> void:
	var soundscape: Node = get_node("Main/Soundscape")
	var outside: int = AudioServer.get_bus_index(Sounds.OUTSIDE)
	await _place(Vector2(-219.0, 31.4), 90.0)
	var open_db: float = AudioServer.get_bus_volume_db(outside)
	Input.action_press(&"move_forward")
	await _wait(4.0)
	Input.action_release(&"move_forward")
	await _wait(1.0)
	var there: Vector3 = _player.global_position
	_check("the inn can be entered", there.x < -225.5 and _above_ground() > 0.25, "x = %.1f, %.2f m above ground" % [there.x, _above_ground()])
	_check("the floor sounds of wood", (_player.get_node("Footsteps").call("ground_kind") as String) == "wood", "")
	_check("walls muffle the outside", AudioServer.get_bus_volume_db(outside) < open_db - 6.0 and float(soundscape.get("inside")) > 0.9,
			"%.1f dB > %.1f dB, inside %.2f" % [open_db, AudioServer.get_bus_volume_db(outside), soundscape.get("inside")])
	_rig.set("yaw", deg_to_rad(-90.0))
	Input.action_press(&"move_forward")
	await _wait(4.5)
	Input.action_release(&"move_forward")
	_check("the inn can be left", _player.global_position.x > -221.0, "x = %.1f" % _player.global_position.x)


func _test_walls() -> void:
	var stuck: int = 0
	var names: Array[String] = []
	for id: StringName in HamletPlan.current().sites:
		var site: Dictionary = HamletPlan.current().sites[id]
		# Walk against the back wall, where no door is.
		var back := Vector2(-sin(deg_to_rad(site.facing)), -cos(deg_to_rad(site.facing)))
		await _place((site.at as Vector2) + back * ((site.size as Vector2).y * 0.5 + 2.0), site.facing + 180.0)
		Input.action_press(&"move_forward")
		await _wait(2.0)
		Input.action_release(&"move_forward")
		var p := Vector2(_player.global_position.x, _player.global_position.z)
		if HamletPlan.current().building_distance(p.x, p.y) > 0.05 and p.distance_to(site.at) < (site.size as Vector2).length():
			stuck += 1
		else:
			names.append(id)
	_check("house walls are solid", stuck == HamletPlan.current().sites.size(), "%d of %d, open: %s" % [stuck, HamletPlan.current().sites.size(), names])


func _test_sounds() -> void:
	var soundscape: Node = get_node("Main/Soundscape")
	var rain: AudioStreamPlayer = soundscape.get("_rain")
	var river: AudioStreamPlayer3D = soundscape.get("_river")
	Weather.jump_to(&"clear")
	await _place(Vector2(-250, 60), 0.0)
	var dry: float = rain.volume_linear
	Weather.jump_to(&"rain")
	await _wait(0.5)
	_check("rain can be heard", dry < 0.01 and rain.volume_linear > 0.5 and rain.playing, "%.2f > %.2f" % [dry, rain.volume_linear])
	_check("the river plays from its bank", river.playing and river.global_position.distance_to(_player.global_position) < 20.0,
			"%.1f m away" % river.global_position.distance_to(_player.global_position))
	Weather.jump_to(&"clear")


func _test_quality() -> void:
	var before: StringName = Quality.level
	var scales: Array[float] = []
	for id: StringName in Quality.LEVELS:
		Quality.use(id)
		scales.append(get_tree().root.scaling_3d_scale)
	Quality.use(before)
	_check("quality levels change the picture", scales[0] < scales[1] and scales[1] < scales[2], str(scales))


func _test_jump() -> void:
	await _place(Vector2(-240, 60), 0.0)
	Input.action_press(&"jump")
	await _wait(0.25)
	Input.action_release(&"jump")
	var height: float = _above_ground()
	await _wait(1.2)
	_check("jumps and lands", height > 0.3 and _player.is_on_floor(), "%.2f m high" % height)


func _test_border() -> void:
	await _place(Vector2(-240, 495), 180.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(4.0)
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	_check("stops at the border", _player.global_position.z < 502.0, "z = %.1f" % _player.global_position.z)


func _test_tree() -> void:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var shape: EntlebuchShape = EntlebuchShape.valley()
	var from := Vector3(-150.0, 0.0, 6.0)
	from.y = shape.height_at(from.x, from.z) + 1.5
	var hits: int = 0
	for i: int in 72:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 72.0) * 40.0
		var to: Vector3 = from + out
		to.y = shape.height_at(to.x, to.z) + 1.5
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.05:
			hits += 1
	_check("tree trunks are solid", hits > 0, "%d of 72 rays hit a trunk" % hits)


func _test_blend() -> void:
	Weather.jump_to(&"clear")
	Weather.blend_seconds = 6.0
	await _wait(0.1)
	var before: float = Weather.current.cloud_cover
	Weather.change_to(&"rain")
	await _wait(3.0)
	var middle: float = Weather.current.cloud_cover
	await _wait(3.5)
	var after: float = Weather.current.cloud_cover
	_check("weather blends smoothly", before < middle and middle < after and after > 0.99, "clouds %.2f > %.2f > %.2f" % [before, middle, after])
	_check("rain wets the ground", Weather.wetness > 0.02, "wetness %.2f" % Weather.wetness)
	_check("the pass is colder", Weather.temperature_at(350.0) < Weather.temperature_at(10.0) - 4.0,
			"%.1f and %.1f °C" % [Weather.temperature_at(350.0), Weather.temperature_at(10.0)])


func _place(at: Vector2, yaw: float) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(at.x, TerrainShape.shared().height_at(at.x, at.y) + 0.1, at.y)
	_rig.set("yaw", deg_to_rad(yaw))
	_rig.call("snap")
	await _wait(0.5)


func _above_ground() -> float:
	var p: Vector3 = _player.global_position
	return p.y - TerrainShape.shared().height_at(p.x, p.z)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, passed: bool, detail: String) -> void:
	if not passed:
		_failures += 1
	print("%s  %s (%s)" % ["ok  " if passed else "FAIL", what, detail])
