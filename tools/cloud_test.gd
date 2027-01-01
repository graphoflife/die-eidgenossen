extends Node
## Open tools/cloud_test.tscn and press F6. Clouds keep their place over the land and their height
## above the sea, whether somebody rises, or the point zero of the scene moves while one flies.
## Also works with --headless; what the graphics card draws of it is only seen in cloud_look.tscn.

## Metres that somebody rises.
const RISE: float = 3000.0
## Metres that the point zero moves, as in WorldStream._move_zero().
const SHIFT := Vector2(17300.0, -8400.0)
## The same spot may differ by this much, kilometres.
const SAME: float = 0.0005
## Summits and high valleys where one plays, Swiss coordinates and metres above the sea: name, spot, height.
const HIGH: Array[Array] = [["Rigi", Vector2(679500, 212250), 1798.0], ["Pilatus", Vector2(661900, 203500), 2128.0],
	["Corviglia", Vector2(782500, 154000), 2486.0], ["Stellisee", Vector2(629000, 95500), 2537.0], ["Lauberhorn", Vector2(638500, 159500), 2472.0],
	["Aletsch", Vector2(648500, 139500), 2650.0]]

var _failures: int = 0
var _place: Node
var _sky: Node3D
var _clouds: Clouds


func _ready() -> void:
	_place = (load("res://scenes/lucerne_1478.tscn") as PackedScene).instantiate()
	add_child(_place)
	Weather.auto_change = false
	DayClock.running = false
	DayClock.set_hours(12.0)
	Weather.jump_to(&"fair")
	_sky = _place.get_node(^"Sky")
	_clouds = _sky.get_node(^"Clouds")
	await get_tree().process_frame
	_test_heights()
	await _test_rising()
	await _test_wind()
	await _test_above_rain()
	await _test_zero()
	print("cloud test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_heights() -> void:
	var floors: CloudFloor = _clouds.floor_map()
	var town: float = floors.at(Vector2(666.0, -211.5)) * 1000.0
	_check("over Lucerne the bases lie between 1850 and 2000 m", town > 1850.0 and town < 2000.0, "%.0f" % town)
	for one: Array in HIGH:
		var base: float = (floors.at(Vector2(one[1].x, -one[1].y) * 0.001) + Clouds.COVER_UP) * 1000.0
		_check("rain clouds hang above whoever stands on the %s" % one[0], base > float(one[2]) + 60.0, "%.0f m, summit %.0f m" % [base, one[2]])
	var steepest: float = 0.0
	for east: int in range(490, 830, 3):
		for north: int in range(80, 295, 3):
			steepest = maxf(steepest, absf(floors.at(Vector2(east + 1.0, -north)) - floors.at(Vector2(east, -north))))
	_check("the bases rise by less than one in twenty", steepest < 0.05, "%.3f" % steepest)


func _test_rising() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	camera.global_position = Vector3(120.0, 60.0, -40.0)
	var spot := Vector3(3000.0, 1900.0, -2500.0)
	await _frames(3)
	var travel: Vector2 = _clouds.travel()
	var drift: Vector2 = _clouds.drift
	var before: Vector3 = _clouds.place_of(spot)
	var base: float = _clouds.base_at(spot)
	for i: int in 30:
		camera.global_position.y += RISE / 30.0
		await get_tree().process_frame
	var blown: Vector2 = _clouds.drift - drift
	var after: Vector3 = _clouds.place_of(spot) + Vector3(blown.x, 0.0, blown.y)
	_check("rising %d m moves no cloud" % int(RISE), before.distance_to(after) < SAME, "%.5f km" % before.distance_to(after))
	_check("and their bases stay at their height", absf(_clouds.base_at(spot) - base) < 0.01, "%.2f m" % (_clouds.base_at(spot) - base))
	_check("only the wind carries them", (_clouds.travel() - travel - blown).length() < SAME, "%s" % (_clouds.travel() - travel - blown))
	_check("one stands above the heaps now", camera.global_position.y > base + 1150.0, "%.0f over %.0f" % [camera.global_position.y, base])


func _test_wind() -> void:
	var before: Vector2 = _clouds.drift
	var blown: Vector2 = Weather.wind_travel
	await _frames(20)
	blown = (Weather.wind_travel - blown) * float(_sky.get(&"cloud_speed")) * 0.001
	# The sky reads the wind once per picture.
	_check("clouds drift with the wind", _clouds.drift != before and (_clouds.drift - before - blown).length() < 0.002, "%s of %s" % [_clouds.drift - before, blown])


func _test_above_rain() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	Weather.jump_to(&"rain")
	camera.global_position.y = 60.0
	await _frames(3)
	var grey: float = _sky.call(&"clouded_now")
	_check("rain below its clouds", Weather.rainfall_at(60.0) > 0.5 and grey > 0.9, "%.2f, grey %.2f" % [Weather.rainfall_at(60.0), grey])
	camera.global_position.y = 4200.0
	await _frames(3)
	grey = _sky.call(&"clouded_now")
	_check("sun and no rain above them", Weather.rainfall_at(4200.0) + Weather.snowfall_at(4200.0) < 0.001 and grey < 0.01, "grey %.2f" % grey)
	Weather.jump_to(&"fair")


## Last: the place cannot be used any more afterwards.
func _test_zero() -> void:
	var shape := TerrainShape.shared() as TrueShape
	var spot := Vector3(900.0, 1700.0, 4100.0)
	var before: Vector3 = _clouds.place_of(spot)
	var drift: Vector2 = _clouds.drift
	var zero: Vector2 = shape.zero + SHIFT
	var by := Vector3(shape.zero.x - zero.x, 0.0, zero.y - shape.zero.y)
	_sky.call(&"move_zero", StreamShape.around(zero, shape.land), by, 60000.0)
	var after: Vector3 = _clouds.place_of(spot + by)
	_check("a cloud stays over its land when zero moves", before.distance_to(after) < SAME, "%.5f km" % before.distance_to(after))
	await _frames(3)
	var blown: Vector2 = _clouds.drift - drift
	after = _clouds.place_of(spot + by) + Vector3(blown.x, 0.0, blown.y)
	_check("and in the pictures after it", before.distance_to(after) < SAME, "%.5f km" % before.distance_to(after))


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _check(what: String, good: bool, found: String) -> void:
	print("%s: %s (%s)" % ["ok" if good else "FAIL", what, found])
	if not good:
		_failures += 1
