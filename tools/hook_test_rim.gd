extends Node
## Open tools/hook_test_rim.tscn or _3 (climbs) or _2 (from the tops) and press F6; all at once if you like. The story needs the valley closed:
## climbs with the grapnel over the rockfall and up the walls all around, then
## runs on outwards. It is good if one ends on the shelf or is brought back.

## Climbed with the grapnel, directions from the middle in degrees: the rockfall
## and the low green walls in the south.
@export var climbs: Array[float] = [180.0, 172.0, 200.0, 206.0, 160.0, 110.0]
## The road behind the rockfall, where nobody may be before the story opens it.
@export var road_out := Rect2(-440.0, -30.0, 134.0, 80.0)
## From the top one goes on outwards: every so many degrees.
@export var every: float = 15.0
@export var first_top: float = 0.0
@export var tops: int = 0
@export var throws: int = 14
@export var runs_on: float = 14.0

var _failures: int = 0
var _player: Player
var _rig: Node3D
var _shape: ValleyShape


func _ready() -> void:
	Options.for_tools = true
	Device.kind = Device.Kind.PAD
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared() as ValleyShape
	await _wait(1.0)
	for degrees: float in climbs:
		await _get_out(degrees)
	for i: int in tops:
		await _over_the_top(first_top + i * every)
	print("hook test rim: %d failure(s), %d s" % [_failures, Time.get_ticks_msec() / 1000])
	get_tree().quit(1 if _failures > 0 else 0)


## The foot of the wall: where it rises more than 12 m within 20 m, or the heap on the road.
func _foot(way: Vector2) -> Vector2:
	var from: Vector2 = ValleyShape.MIDDLE
	if way.x < -0.98:
		return ValleyPlan.point("rockfall") + Vector2(34.0, way.y * 120.0)
	for far: int in range(60, 520, 6):
		var at: Vector2 = from + way * far
		if _shape.height_at(at.x + way.x * 20.0, at.y + way.y * 20.0) > _shape.height_at(at.x, at.y) + 12.0 and _shape.water_depth_at(at.x, at.y) < 0.2:
			return at
	return from + way * 300.0


func _get_out(degrees: float) -> void:
	var way: Vector2 = Vector2.from_angle(deg_to_rad(degrees))
	var foot: Vector2 = _foot(way)
	_player.put_at(_shape.on_ground(foot) + Vector3.UP * 0.1, atan2(-way.x, -way.y))
	await _wait(0.4)
	var start: Vector3 = _player.global_position
	var highest: float = start.y
	var thrown: int = 0
	var idle: int = 0
	while thrown < throws and idle < 3:
		_player.gear.choose(&"hook")
		if _player.skill == null:
			_player.gear.draw()
		var found: bool = false
		for pitch: float in [0.9, 0.7, 0.5, 0.3]:
			for aside: float in [0.0, 0.35, -0.35]:
				_rig.set("yaw", atan2(-way.x, -way.y) + aside)
				_rig.set("pitch", pitch)
				await _wait(0.12)
				var hook := _player.skill as Hooking
				if hook != null and hook.seen != null and hook.seen.at.y > _player.global_position.y + 2.5:
					found = true
					break
			if found:
				break
		if not found:
			# On by foot; perhaps there is more behind.
			idle += 1
			await _run(way, 1.5)
			continue
		idle = 0
		thrown += 1
		Input.action_press(&"use")
		await _wait(0.05)
		Input.action_release(&"use")
		await _wait(1.2)
		highest = maxf(highest, _player.global_position.y)
	var top: Vector3 = _player.global_position
	if _player.other_way != null:
		_player.on_foot()
	await _run(way, runs_on)
	await _ends("%.0f degrees, climbed" % degrees, "foot %s, %d throws, up to %.0f m, top %s" % [Vector2i(foot), thrown, highest, Vector3i(top)])


## Stands on the highest line of the wall, however one got there, and goes on.
func _over_the_top(degrees: float, along: float = NAN) -> void:
	var way: Vector2 = Vector2.from_angle(deg_to_rad(degrees))
	var from: Vector2 = ValleyShape.MIDDLE if is_nan(along) else Vector2(0, along)
	var top := Vector2.ZERO
	var high: float = -INF
	for far: int in range(150, 560, 3):
		var at: Vector2 = from + way * far
		var here: float = _shape.height_at(at.x, at.y)
		if here > high:
			high = here
			top = at
	_player.put_at(_shape.on_ground(top) + Vector3.UP * 0.1, atan2(-way.x, -way.y))
	await _wait(1.0)
	await _run(way, runs_on)
	await _ends("%.0f degrees%s, from the top" % [degrees, "" if is_nan(along) else " along the road"], "top %s, %.0f m" % [Vector2i(top), high])


func _ends(what: String, more: String) -> void:
	var before: Vector3 = _player.global_position
	var left: float = 9.0
	var last := Vector3.INF
	while left > 0.0 and (_player.global_position.distance_to(last) > 0.1 or not _player.is_on_floor()):
		last = _player.global_position
		await _wait(0.7)
		left -= 0.7
	var end: Vector3 = _player.global_position
	var land: float = _shape.height_at(end.x, end.z)
	var inside: bool = end.y > ValleyShape.LEVEL - 46.0 and ValleyShape.SHELF.has_point(Vector2(end.x, end.z)) and end.y > land - 2.0
	var behind: bool = road_out.has_point(Vector2(end.x, end.z)) and end.y < ValleyShape.LEVEL + 10.0
	_check(what, inside and not behind, ("behind the rockfall! " if behind else "") + "%s, ran to %s, ends at %s, land there %.0f" % [more, Vector3i(before), Vector3i(end), land])


## Until he is through, stands before something, or is brought back.
func _run(way: Vector2, seconds: float) -> void:
	_rig.set("yaw", atan2(-way.x, -way.y))
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var last: Vector3 = _player.global_position
	while seconds > 0.0:
		await _wait(1.0)
		seconds -= 1.0
		var gone: float = _player.global_position.distance_to(last)
		last = _player.global_position
		if gone < 0.5 or gone > 60.0:
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"run")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
