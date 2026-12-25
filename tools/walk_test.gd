extends Node
## Open tools/walk_test.tscn and press F6. Walks the player around by itself
## and checks ground contact, speeds, houses, a ford, trees and weather blending.
## The path to the pass and the rivers: entlebuch_1478_test_*, the end of the land: map_test_walk,
## swimming: moves_test_water.

## The place that is tested.
@export_file("*.tscn") var scene: String = "res://scenes/entlebuch_1478.tscn"

const TIME_SCALE: float = 3.0
## Level meadow, open for thirty metres to the north, and a slope that rises to the east.
const LEVEL := Vector2(-290.0, -270.0)
const SLOPE := Vector2(200.0, -270.0)
## By the inn, where mountains stand all around.
const HAMLET := Vector2(-206.0, 74.0)
## On the gravel of the Waldemme, at a shallow bend; the other bank is so far west.
const FORD := Vector2(-312.0, 100.0)
const FAR_BANK: float = -337.0
const WOOD := Vector2(200.0, 90.0)
## Heights of the valley floor and the pass, metres of the place.
@export var low_down: float = 470.0
@export var high_up: float = 1164.0

var _player: CharacterBody3D
var _rig: Node3D
var _failures: int = 0


func _ready() -> void:
	# Measured against the realistic body; the playful one: foot_test.
	Levels.choose(Player.LEVEL, Levels.Kind.REAL)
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
	await _walk("walks on flat ground", LEVEL, 0.0, false, 2.3, 2.8)
	await _walk("runs on flat ground", LEVEL, 0.0, true, 5.0, 5.8)
	await _walk("climbs slower than it walks", SLOPE, -90.0, false, 0.6, 2.4)
	_test_sun_behind_mountain()
	await _test_inn()
	await _test_walls()
	await _test_sounds()
	_test_quality()
	await _test_wading()
	await _test_jump()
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


func _test_sun_behind_mountain() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var valley: Vector3 = shape.on_ground(HAMLET, 1.6)
	var low: float = shape.degrees_above_skyline(valley, Vector3(1.0, 0.1, 0.0).normalized())
	var high: float = shape.degrees_above_skyline(valley, Vector3(0.3, 1.0, 0.0).normalized())
	_check("mountains hide a low sun", low < 0.0 and high > 0.0, "low sun %.1f°, high sun %.1f° above the skyline" % [low, high])


func _test_wading() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	await _place(FORD, 90.0)
	var deepest: float = 0.0
	Input.action_press(&"move_forward")
	for i: int in 160:
		await _wait(0.1)
		deepest = maxf(deepest, shape.water_depth_at(_player.global_position.x, _player.global_position.z))
		if _player.global_position.x < FAR_BANK:
			break
	Input.action_release(&"move_forward")
	var there: Vector3 = _player.global_position
	_check("the river can be waded", there.x < FAR_BANK and deepest > 0.4 and deepest < 1.4, "x = %.1f, %.2f m deep" % [there.x, deepest])
	_check("one comes out dry-shod", shape.water_depth_at(there.x, there.z) < 0.05 and _player.is_on_floor(), "%.2f m of water" % shape.water_depth_at(there.x, there.z))


## Up the steps, through the door, and out again.
func _test_inn() -> void:
	var soundscape: Node = get_node("Main/Soundscape")
	var outside: int = AudioServer.get_bus_index(Sounds.OUTSIDE)
	# The front looks east, the door is a little north of its middle.
	var inn: Vector2 = HamletPlan.current().sites[&"inn"].at
	await _place(inn + Vector2(10.0, -2.6), 90.0)
	var open_db: float = AudioServer.get_bus_volume_db(outside)
	Input.action_press(&"move_forward")
	await _wait(4.0)
	Input.action_release(&"move_forward")
	await _wait(1.0)
	var there: Vector3 = _player.global_position
	_check("the inn can be entered", there.x < inn.x + 3.5 and _above_ground() > 0.25, "x = %.1f, %.2f m above ground" % [there.x, _above_ground()])
	_check("the floor sounds of wood", (_player.get_node("Footsteps").call("ground_kind") as String) == "wood", "")
	_check("walls muffle the outside", AudioServer.get_bus_volume_db(outside) < open_db - 6.0 and float(soundscape.get("inside")) > 0.9,
			"%.1f dB > %.1f dB, inside %.2f" % [open_db, AudioServer.get_bus_volume_db(outside), soundscape.get("inside")])
	_rig.set("yaw", deg_to_rad(-90.0))
	Input.action_press(&"move_forward")
	await _wait(4.5)
	Input.action_release(&"move_forward")
	_check("the inn can be left", _player.global_position.x > inn.x + 8.0, "x = %.1f" % _player.global_position.x)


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
	_check("house walls are solid", stuck == HamletPlan.current().sites.size() and stuck > 10, "%d of %d, open: %s" % [stuck, HamletPlan.current().sites.size(), names])


func _test_sounds() -> void:
	var soundscape: Node = get_node("Main/Soundscape")
	var rain: AudioStreamPlayer = soundscape.get("_rain")
	var river: AudioStreamPlayer3D = soundscape.get("_river")
	Weather.jump_to(&"clear")
	await _place(FORD, 0.0)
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
	var differ: bool = true
	var last: Dictionary = {}
	for id: StringName in Quality.LEVELS:
		Quality.use(id)
		scales.append(get_tree().root.scaling_3d_scale)
		differ = differ and Quality.values != last
		last = Quality.values
	Quality.use(before)
	var sorted: Array[float] = scales.duplicate()
	sorted.sort()
	_check("quality levels change the picture, none is coarser than the one below", differ and scales == sorted and scales[0] < scales[-1], str(scales))


func _test_jump() -> void:
	await _place(LEVEL, 0.0)
	Input.action_press(&"jump")
	await _wait(0.25)
	Input.action_release(&"jump")
	var height: float = _above_ground()
	await _wait(1.2)
	_check("jumps and lands", height > 0.3 and _player.is_on_floor(), "%.2f m high" % height)


func _test_tree() -> void:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var shape: TerrainShape = TerrainShape.shared()
	# Only trunks near the player are solid.
	await _place(WOOD, 0.0)
	await _wait(1.0)
	var from: Vector3 = shape.on_ground(WOOD, 1.5)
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
	_check("the pass is colder", Weather.temperature_at(high_up) < Weather.temperature_at(low_down) - 2.5,
			"%.1f and %.1f °C" % [Weather.temperature_at(high_up), Weather.temperature_at(low_down)])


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
