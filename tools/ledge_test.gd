extends Node
## Climbs the cliff of the valley with the grapnel, from ledge to ledge, and walks along each of them.
## Open ledge_test.tscn, press F6; also with --headless.

## A ledge must offer at least so many good throws to the next one.
const WANTED: int = 3
const REACH: float = 32.0
## Steeper than this the camera is uncomfortable, degrees.
const STEEPEST: float = 50.0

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
	PlayWays.choose(Hooking.LEVEL, Hooking.PULL)
	var from: Array[Vector2] = []
	var foot: Vector2 = ValleyPlan.point("cliff_foot")
	for i: int in 5:
		from.append(foot + Vector2(-8.0 + 4.0 * i, -7.0))
	var names: Array[String] = ["foot", "ledge 1", "ledge 2", "ledge 3", "top"]
	for step: int in ValleyShape.LEDGES.size() + 1:
		var to: Array[Vector2] = _spots(step) if step < ValleyShape.LEDGES.size() else _top()
		if step > 0:
			await _walk_along(names[step], from)
		await _climb(names[step], names[step + 1], from, to)
		from = to
	print("ledge test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The middle of a ledge, from one end to the other.
func _spots(ledge: int) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var degrees: Dictionary[int, Array] = {}
	for cell: Vector2i in _shape._ledge_cells:
		if absf(_shape.height_at(cell.x, cell.y) - ValleyShape.LEVEL - ValleyShape.LEDGES[ledge].y) < 0.3:
			var way: int = floori(rad_to_deg((Vector2(cell) - ValleyShape.MIDDLE).angle()) * 2.0)
			(degrees.get_or_add(way, []) as Array).append(Vector2(cell))
	var ways: Array = degrees.keys()
	ways.sort()
	for way: int in ways:
		var sum := Vector2.ZERO
		for at: Vector2 in degrees[way]:
			sum += at
		found.append(sum / degrees[way].size())
	return found


func _top() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for i: int in 9:
		found.append(ValleyShape.MIDDLE + Vector2.from_angle(deg_to_rad(130.4 + i * 0.65)) * 217.0)
	return found


func _walk_along(what: String, spots: Array[Vector2]) -> void:
	await _put(spots[0])
	var began: float = _player.global_position.y
	var lowest: float = began
	Input.action_press(&"move_forward")
	var reached: int = 0
	var seconds: float = 0.0
	while reached < spots.size() and seconds < 25.0:
		var on: Vector2 = spots[reached] - Vector2(_player.global_position.x, _player.global_position.z)
		_rig.set("yaw", atan2(-on.x, -on.y))
		if on.length() < 1.0:
			reached += 1
		await get_tree().physics_frame
		seconds += get_physics_process_delta_time()
		lowest = minf(lowest, _player.global_position.y)
	Input.action_release(&"move_forward")
	_check("%s: walked along" % what, reached == spots.size() and lowest > began - 0.8, "%d of %d spots, %.1f m long, at most %.2f m down" % [reached, spots.size(), spots[0].distance_to(spots[-1]), began - lowest])


func _climb(what: String, next: String, from: Array[Vector2], to: Array[Vector2]) -> void:
	var good: int = 0
	var tried: int = 0
	var ends := PackedStringArray()
	for a: int in range(0, from.size(), 2):
		for b: int in range(0, to.size(), 3):
			# A little below the edge, on the side of the thrower.
			var goal := Vector3(to[b].x, _shape.height_at(to[b].x, to[b].y) - 0.4, to[b].y)
			var inwards: Vector2 = (to[b] - ValleyShape.MIDDLE).normalized()
			while _shape.height_at(goal.x, goal.z) > goal.y:
				goal -= Vector3(inwards.x, 0, inwards.y) * 0.2
			var eye: Vector3 = _shape.on_ground(from[a], 1.6)
			var steep: float = rad_to_deg(asin((goal - eye).normalized().y))
			if eye.distance_to(goal) > REACH - 2.0 or steep > STEEPEST or good >= WANTED:
				continue
			tried += 1
			await _put(from[a])
			for turn: int in 3:
				var way: Vector3 = (goal - get_viewport().get_camera_3d().global_position).normalized()
				_rig.set("yaw", atan2(-way.x, -way.z))
				_rig.set("pitch", asin(way.y))
				await _wait(0.2)
			var hook := _player.skill as Hooking
			if hook == null or hook.seen == null:
				ends.append("%d-%d no hold" % [a, b])
				continue
			Input.action_press(&"use")
			await _wait(0.05)
			Input.action_release(&"use")
			await _wait(3.0)
			# The hands hold the edge now: one more press climbs over it.
			if not _player.is_on_floor():
				Input.action_press(&"jump")
				await _wait(0.05)
				Input.action_release(&"jump")
				await _wait(1.8)
			var up: float = _player.global_position.y - goal.y
			if up > -0.3 and _player.is_on_floor():
				good += 1
			else:
				ends.append("%d-%d ended %.1f m from the edge" % [a, b, up])
	_check("%s to %s" % [what, next], good >= WANTED, "%d of %d throws stand up there. %s" % [good, tried, ", ".join(ends)])


func _put(at: Vector2) -> void:
	_player.put_at(_shape.on_ground(at, 0.1), 0.0)
	_player.gear.choose(&"hook")
	_player.gear.draw()
	await _wait(0.4)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
