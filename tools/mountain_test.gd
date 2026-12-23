extends "res://tools/walk_test.gd"
## Open tools/mountain_test.tscn and press F6. Checks path, bridge, shelter,
## snow by height, cold, fire and stamina.

## Heights in the valley and at the pass, metres of the place.
@export var low_down: float = 10.0
@export var high_up: float = 340.0
## Footprints are checked so many points before the end of the path.
@export var prints_from_end: int = 14

var _ways: Ways = Ways.shared()
var _body: Survival


func _run() -> void:
	_body = _player.get_node("Survival")
	await _wait(1.0)
	_test_path_grade()
	_test_brook()
	_test_nothing_in_the_way()
	await _test_path_section("the footbridge can be crossed", _ways.nearest_index(_ways.trail, _ways.crossings[0]) - 5, 10)
	await _test_path_section("the steepest bit can be climbed", _steepest_index() - 4, 9)
	await _test_path_section("the last bends lead to the top", _ways.trail.size() - 14, 12)
	await _test_snow_by_height()
	await _test_cold_and_fire()
	await _test_exhaustion()
	await _test_thunder()
	await _test_footprints()


func _grade(i: int) -> float:
	var a: Vector2 = _ways.trail[i - 2]
	var b: Vector2 = _ways.trail[i + 2]
	var shape: TerrainShape = TerrainShape.shared()
	return absf(shape.height_at(b.x, b.y) - shape.height_at(a.x, a.y)) / maxf(a.distance_to(b), 1.0)


func _steepest_index() -> int:
	var best: int = 6
	for i: int in range(6, _ways.trail.size() - 8):
		if _grade(i) > _grade(best):
			best = i
	return best


func _test_path_grade() -> void:
	var sum: float = 0.0
	var count: int = _ways.trail.size()
	for i: int in range(2, count - 2):
		sum += _grade(i)
	var steepest: float = _grade(_steepest_index())
	_check("the path is never too steep", steepest < 0.85, "average %d %%, steepest %d %%" % [sum / (count - 4) * 100.0, steepest * 100.0])


## A body as wide as the player must fit at every point of the path.
func _test_nothing_in_the_way() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.4
	query.shape = body
	query.exclude = [_player.get_rid()]
	var blocked: Array[int] = []
	for i: int in _ways.trail.size() - 1:
		var at: Vector2 = _ways.trail[i]
		if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF - 14.0:
			continue # The wall at the end of the land.
		# On the bridge the path is higher than the ground.
		var foot: float = maxf(TerrainShape.shared().height_at(at.x, at.y), _ways.trail_heights[i])
		query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, foot + 1.25, at.y))
		if not _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			blocked.append(i)
	_check("nothing blocks the path", blocked.is_empty(), "blocked points %s" % [blocked])


func _test_brook() -> void:
	var uphill: int = 0
	var floating: int = 0
	var shape: TerrainShape = TerrainShape.shared()
	for i: int in range(1, _ways.brook.size()):
		if _ways.brook_levels[i] > _ways.brook_levels[i - 1]:
			uphill += 1
		if shape.height_at(_ways.brook[i].x, _ways.brook[i].y) > _ways.brook_levels[i]:
			floating += 1
	_check("the brook runs downhill in its bed", uphill == 0 and floating < 6, "%d uphill, %d of %d points dry" % [uphill, floating, _ways.brook.size()])


## Steers from point to point like a player would.
func _test_path_section(what: String, from: int, points: int) -> void:
	await _place(_ways.trail[from], 0.0)
	_body.stamina = 1.0
	Input.action_press(&"move_forward")
	var goal: int = from + 1
	var left: float = points * 4.5
	while goal < from + points and left > 0.0:
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		var to: Vector2 = _ways.trail[goal] - here
		if to.length() < 1.4:
			goal += 1
			continue
		_rig.set("yaw", atan2(-to.x, -to.y))
		await _wait(0.1)
		left -= 0.1
	Input.action_release(&"move_forward")
	_check(what, goal == from + points, "%d of %d points, %.0f s left" % [goal - from, points, left])


func _test_snow_by_height() -> void:
	DayClock.set_hours(12.0)
	Weather.jump_to(&"rain")
	_check("valley rain is snow on the pass", Weather.rainfall_at(low_down) > 0.6 and Weather.snowfall_at(high_up) > 0.6,
			"rain %.2f below, snow %.2f above" % [Weather.rainfall_at(low_down), Weather.snowfall_at(high_up)])
	Weather.jump_to(&"clear")
	Weather.jump_to(&"rain")
	Weather.set("_snow", _bare())
	await _wait(12.0)
	var high: float = Weather.snow_cover_at(high_up)
	_check("snow grows only up there", high > 0.03 and Weather.snow_cover_at(low_down) < 0.001, "%.2f above, %.2f below" % [high, Weather.snow_cover_at(low_down)])
	Weather.jump_to(&"clear")
	Weather.set("_snow", _bare(1.0))
	await _wait(9.0)
	_check("mild air melts it", Weather.snow_cover_at(low_down) < 0.99, "%.2f left in the valley" % Weather.snow_cover_at(low_down))


func _bare(value: float = 0.0) -> PackedFloat32Array:
	var bands := PackedFloat32Array()
	bands.resize(Weather.SNOW_BANDS)
	bands.fill(value)
	return bands


func _test_cold_and_fire() -> void:
	var shelter: Node3D = get_node("Main/World/TrailMarks/Shelter")
	Weather.jump_to(&"blizzard")
	var before: Vector3 = shelter.to_global(Vector3(1.2, 0, 5.5))
	await _place(Vector2(before.x, before.z), rad_to_deg(shelter.rotation.y))
	_body.warmth = 1.0
	await _wait(15.0)
	var cold: float = _body.warmth
	_check("a blizzard chills", cold < 0.97, "warmth %.2f after 15 s, feels like %.0f °C" % [cold, _body.felt_temperature])
	Input.action_press(&"move_forward")
	await _wait(3.0)
	Input.action_release(&"move_forward")
	await _wait(0.6)
	var room: Vector3 = shelter.to_local(_player.global_position)
	_check("the shelter can be entered", _body.inside > 0.8 and absf(room.x) < 2.7 and absf(room.z) < 2.5, "inside %.2f at %.1v" % [_body.inside, room])
	_body.warmth = 0.4
	_body.dampness = 0.5
	await _wait(9.0)
	_check("its fire warms and dries", _body.warmth > 0.5 and _body.dampness < 0.45, "warmth 0.40 > %.2f, damp 0.50 > %.2f" % [_body.warmth, _body.dampness])
	var lines: Control = _player.get_node("Hud/Lines")
	_check("the display has room on the screen", lines.size.x > 200.0 and lines.visible, "%s" % lines.size)
	_body.warmth = 0.0
	var frozen: float = _body.speed_factor()
	_body.warmth = 1.0
	_check("cold makes slow", frozen < 0.7 and _body.speed_factor() > 0.99, "%.2f of normal speed" % frozen)


func _test_exhaustion() -> void:
	Weather.jump_to(&"clear")
	Weather.set("_snow", _bare())
	await _place(Vector2(-240, 90), 0.0)
	_body.endless_stamina = false
	_body.stamina = 0.04
	_body.exhausted = false
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(4.0)
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	_check("without stamina nobody runs", _body.exhausted and speed < 2.8, "%.1f m/s" % speed)
	await _wait(8.0)
	_check("rest brings it back", not _body.exhausted and _body.stamina > 0.4, "stamina %.2f" % _body.stamina)


func _test_thunder() -> void:
	var heard: Array[float] = []
	Weather.lightning_struck.connect(func(metres: float) -> void: heard.append(metres))
	Weather.strike(1000.0)
	await _wait(0.02)
	var bright: float = Weather.flash
	await _wait(1.5)
	_check("lightning flashes and fades", heard.size() == 1 and bright > 0.3 and Weather.flash < 0.02, "%.2f > %.3f" % [bright, Weather.flash])


func _test_footprints() -> void:
	# Without a window the engine does not keep the prints, so count them.
	var prints: Node = get_node("Main/Footprints")
	Weather.jump_to(&"snowfall")
	await _place(_ways.trail[_ways.trail.size() - prints_from_end], 0.0)
	var before: int = prints.get("_next")
	Input.action_press(&"move_forward")
	await _wait(4.0)
	Input.action_release(&"move_forward")
	var left_behind: int = posmod(int(prints.get("_next")) - before, int(prints.get("print_count")))
	_check("steps stay in the snow", left_behind >= 4, "%d prints" % left_behind)
