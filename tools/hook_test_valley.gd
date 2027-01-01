extends Node
## Open tools/hook_test_valley.tscn (road and cliff) or hook_test_valley_2.tscn (gorge
## and saddle) and press F6; both can run at the same time. Throws the grapnel at
## whatever the ring finds along the ways of the valley, in both versions: every throw
## must end on a firm place or hanging, never in the ground and never stuck.

## For each version.
@export var throws: int = 13
@export var ways: Array[String] = ["road", "cliff_way"]
@export var luck: int = 5

var _failures: int = 0
var _player: Player
var _rig: Node3D
var _shape: ValleyShape
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	Options.for_tools = true
	Device.kind = Device.Kind.PAD
	_rng.seed = luck
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared() as ValleyShape
	await _wait(1.0)
	var before: StringName = PlayWays.of(Hooking.LEVEL, Hooking.PULL)
	for version: StringName in [Hooking.PULL, Hooking.SWING]:
		PlayWays.choose(Hooking.LEVEL, version)
		await _throw_around(version)
	PlayWays.choose(Hooking.LEVEL, before)
	print("hook test valley: %d failure(s), %d s" % [_failures, Time.get_ticks_msec() / 1000])
	get_tree().quit(1 if _failures > 0 else 0)


func _throw_around(version: StringName) -> void:
	var ends: Dictionary[String, int] = {"stands": 0, "hangs": 0, "flies": 0}
	var thrown: int = 0
	var bad: PackedStringArray = []
	var looked: int = 0
	var longest: float = 0.0
	while thrown < throws and looked < throws * 12:
		looked += 1
		var line: PackedVector2Array = _way(_pick(ways))
		var i: int = _rng.randi_range(0, line.size() - 2)
		var on: Vector2 = line[i].lerp(line[i + 1], _rng.randf()) + Vector2.from_angle(_rng.randf() * TAU) * 4.0
		if _shape.water_level_at(on.x, on.y) > _shape.height_at(on.x, on.y):
			continue
		_player.put_at(Vector3(on.x, _shape.height_at(on.x, on.y) + 0.1, on.y), _rng.randf() * TAU)
		_rig.set("pitch", _rng.randf_range(0.05, 0.75))
		_player.gear.choose(&"hook")
		_player.gear.draw()
		# Trunks and rocks around a new place become solid one after the other.
		await _wait(0.5)
		var hook := _player.skill as Hooking
		if hook == null or hook.seen == null:
			continue
		thrown += 1
		var goal: Vector3 = hook.seen.at
		var from: Vector3 = _player.global_position
		Input.action_press(&"use")
		await _wait(0.05)
		Input.action_release(&"use")
		var seconds: float = 0.0
		var end: String = ""
		while seconds < 4.0 and end == "":
			await _wait(0.1)
			seconds += 0.1
			var rope := _player.other_way as OnRope
			if rope == null and seconds > 0.3 and _player.is_on_floor():
				end = "stands"
			elif rope != null and rope.state == OnRope.State.EDGE:
				# From the edge one climbs on, and that must end well too.
				Input.action_press(&"jump")
				await _wait(0.05)
				Input.action_release(&"jump")
			elif rope != null and rope.state == OnRope.State.HANG:
				end = "hangs"
			elif rope != null and rope.state == OnRope.State.SWING and seconds > 2.5:
				end = "flies"
		longest = maxf(longest, seconds)
		var at: Vector3 = _player.global_position
		var deep: float = _shape.height_at(at.x, at.z) - at.y
		if end == "" or deep > 0.6:
			bad.append("%s -> %s ended at %s, %s, %.1f m deep, %s" % [from, goal, at, end, deep, _where()])
		else:
			ends[end] += 1
	_check("%s: %d throws end well" % [version, thrown], bad.is_empty() and thrown > throws * 0.5, "%s, longest %.1f s, ring in %d of %d views\n     %s" % [ends, longest, thrown, looked, "\n     ".join(bad)])


func _way(id: String) -> PackedVector2Array:
	var last: Array = ValleyPlan.FILE.data.lines[id][-1]
	for way: GradedWay in _shape.ways:
		if way.line[-1].distance_to(Vector2(last[0], last[1])) < 0.1:
			return way.line
	return PackedVector2Array()


func _pick(from: Array[String]) -> String:
	return from[_rng.randi() % from.size()]


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1


func _where() -> String:
	var rope := _player.other_way as OnRope
	if rope == null:
		return "on foot, floor %s, move %d" % [_player.is_on_floor(), _player.moves.kind]
	return "state %d, edge %s, stand %s, normal %s, leans %.2f" % [rope.state, rope.hold.edge, rope.hold.stand, rope.hold.normal, rope.hold.leans]
