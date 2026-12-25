extends Node
## Open tools/ride_test.tscn and press F6. Whistles for the horse, gets on while
## it moves, gallops uphill, jumps, swims and rides somebody down.

const TIME_SCALE: float = 2.0

var _player: Player
var _rig: Node3D
var _failures: int = 0
var _shape: TerrainShape
var _own: OwnHorse


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared()
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	_own = OwnHorse.of(_player)
	await _whistle()
	await _reins()
	await _uphill()
	await _jumps()
	await _lake()
	await _down()
	await _levels()
	print("ride test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _whistle() -> void:
	# In the meadow, between things, on the hill, in the wood.
	for one: Array in [["meadow", Vector2(-60, 125)], ["practice walls", Vector2(-24, -4)], ["hill", Vector2(-120, -60)], ["smithy", Vector2(17, 16)], ["shore", Vector2(184, 66)], ["wood", Vector2(-190, 20)], ["snow slope", Vector2(70, -300)]]:
		if is_instance_valid(_own.horse):
			_own.horse.free()
		_player.put_at(_shape.on_ground(one[1], 0.1), 0.0)
		await _wait(0.6)
		await _tap(&"whistle")
		var there: bool = is_instance_valid(_own.horse)
		if not there:
			_check("whistle: %s" % one[0], false, "no horse")
			continue
		var from: float = _own.horse.global_position.distance_to(_player.global_position)
		var seen: bool = OutOfSight.new(_player).is_seen(get_viewport().get_camera_3d(), _own.horse.global_position)
		var seconds: float = await _until(func() -> bool: return not _own.horse.is_coming(), 14.0)
		var far: float = _own.horse.global_position.distance_to(_player.global_position)
		_check("whistle: %s" % one[0], seconds < 9.0 and far < (7.6 if one[0] == "wood" else 4.5) and not seen, "from %.0f m, there after %.1f s, %.1f m away%s" % [from, seconds, far, ", SEEN" if seen else ""])


func _reins() -> void:
	_player.put_at(_shape.on_ground(Vector2(-60, 125), 0.1), PI * 0.5)
	await _wait(0.4)
	await _tap(&"whistle")
	await _until(func() -> bool: return _own.horse.global_position.distance_to(_player.global_position) < 2.9, 12.0)
	var pace: float = _own.horse.speed
	var seconds: float = 0.0
	await _tap(&"interact")
	seconds = await _until(func() -> bool: return _player.other_way is Riding and (_player.other_way as Riding).state == Riding.State.RIDING, 4.0)
	_release()
	_check("gets on while it still moves", _player.other_way is Riding and seconds < 0.8, "at %.1f m/s, in %.1f s" % [pace, seconds])
	var horse: Horse = _own.horse
	await _lead(Vector2(-40, 130), PI * 0.5)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var first: float = await _until(func() -> bool: return horse.speed > 1.0, 3.0)
	var full: float = first + await _until(func() -> bool: return horse.speed > horse.fastest * 0.9, 6.0)
	_check("starts at once", first < 0.15 and full < 2.0, "1 m/s after %.0f ms, gallop %.1f m/s after %.1f s" % [first * 1000.0, horse.speed, full])
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	var from: Vector3 = horse.global_position
	seconds = await _until(func() -> bool: return horse.speed < 3.2, 4.0)
	_check("stops quickly", seconds < 1.2, "%.1f s, %.0f m" % [seconds, from.distance_to(horse.global_position)])
	_release()
	await _lead(Vector2(-60, 125), 0.0)
	Input.action_press(&"move_forward")
	await _wait(1.0)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_right")
	seconds = await _until(func() -> bool: return absf(angle_difference(horse.rotation.y, float(_rig.get("yaw")) - PI * 0.5)) < 0.3, 4.0)
	_check("turns tightly", seconds < 1.0, "a quarter in %.1f s at %.1f m/s" % [seconds, horse.speed])
	_release()


func _uphill() -> void:
	var horse: Horse = _own.horse
	for steep: float in [30.0, 45.0]:
		var ramp := StaticBody3D.new()
		BuildingParts.add_box(ramp, Vector3.ZERO, Vector3(12, 1, 70))
		add_child(ramp)
		var foot: Vector3 = _shape.on_ground(Vector2(-60, 125))
		ramp.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(steep)), foot + Vector3(0, sin(deg_to_rad(steep)) * 34.0 - 0.75, -5.0 - cos(deg_to_rad(steep)) * 34.0))
		await _lead(Vector2(-60, 129), 0.0)
		Input.action_press(&"move_forward")
		Input.action_press(&"run")
		await _wait(3.0)
		var up: float = horse.global_position.y - foot.y
		_check("gallops up %d degrees" % steep, horse.speed > 10.0 and up > 12.0, "%.1f m/s, %.0f m higher after 3 s" % [horse.speed, up])
		_release()
		ramp.queue_free()
		await _wait(0.1)
	# A real hill.
	await _lead(Vector2(70, -190), 0.0)
	var low: float = horse.global_position.y
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(8.0)
	_check("gallops up the long slope", horse.global_position.y - low > 20.0, "%.0f m higher after 8 s, %.1f m/s" % [horse.global_position.y - low, horse.speed])
	_release()


func _jumps() -> void:
	var horse: Horse = _own.horse
	for i: int in RideYard.JUMPS.size():
		var jump: Array = RideYard.JUMPS[i]
		var turn: float = deg_to_rad(jump[1])
		var at: Vector2 = RideYard.PLACE + (jump[0] as Vector2)
		var ahead := Vector2(-sin(turn), -cos(turn))
		await _lead(at - ahead * 14.0, turn)
		Input.action_press(&"move_forward")
		Input.action_press(&"run")
		var flew: Array[bool] = [false]
		await _until(func() -> bool:
			flew[0] = flew[0] or horse.flying
			return (Vector2(horse.global_position.x, horse.global_position.z) - at).dot(ahead) > 5.0, 4.0)
		var beyond: float = (Vector2(horse.global_position.x, horse.global_position.z) - at).dot(ahead)
		_check("jumps the %s of %.2f m by itself" % [jump[2], jump[3]], flew[0] and beyond > 4.0, "%.1f m beyond" % beyond)
		_release()
	await _lead(Vector2(-60, 125), 0.0)
	var ground: float = horse.global_position.y
	await _tap(&"jump")
	var high: Array[float] = [0.0]
	await _until(func() -> bool:
		high[0] = maxf(high[0], horse.global_position.y - ground)
		return false, 0.8)
	_check("jumps with the button, also standing", high[0] > 0.8, "%.1f m" % high[0])


func _lake() -> void:
	var horse: Horse = _own.horse
	await _lead(Vector2(172, 72), -PI * 0.5)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _until(func() -> bool: return horse.swimming, 8.0)
	await _wait(2.0)
	_check("swims through the lake", horse.swimming and horse.speed > 3.0 and _player.other_way is Riding, "%.1f m/s" % horse.speed)
	_release()
	await _tap(&"interact")
	await _wait(1.2)
	_check("one can slip off in the water", _player.other_way is Swimmer, str(_player.other_way))


func _down() -> void:
	_player.put_at(_shape.on_ground(Vector2(-60, 125), 0.1), 0.0)
	await _wait(0.3)
	await _tap(&"whistle")
	await _until(func() -> bool: return _own.horse.global_position.distance_to(_player.global_position) < 2.9, 12.0)
	await _tap(&"interact")
	await _wait(0.7)
	var horse: Horse = _own.horse
	var man := Figure.new()
	add_child(man)
	man.global_position = _shape.on_ground(Vector2(-60, 108))
	var child := Figure.new()
	child.look = FigureLook.new()
	child.look.childlike = 1.0
	add_child(child)
	child.global_position = _shape.on_ground(Vector2(-60.3, 103))
	await _lead(Vector2(-60, 128), 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(2.6)
	_check("a gallop knocks people over", man.blow != null and man.blow.is_down(), "%.1f m/s" % horse.speed)
	_check("and aside", _aside(man) > 0.4, "%.1f m" % _aside(man))
	_check("but never a child", child.blow == null or not child.blow.is_down(), "")
	# A slower gallop throws, too; a trot only pushes.
	for one: Array in [["a canter", 1.0], ["a trot", 0.55]]:
		_release()
		var other := Figure.new()
		add_child(other)
		other.global_position = _shape.on_ground(Vector2(-60, 116))
		await _lead(Vector2(-60, 128), 0.0)
		Input.action_press(&"move_forward", one[1])
		var met: float = await _until(func() -> bool: return other.blow != null and other.blow.busy(), 6.0)
		var pace_then: float = horse.speed
		await _wait(0.4)
		var throws: bool = one[0] == "a canter"
		_check("%s %s" % [one[0], "throws" if throws else "only pushes"], met < 6.0 and other.blow.is_down() == throws, "%.1f m/s" % pace_then)
		other.queue_free()
	Input.action_press(&"run")
	await _wait(1.0)
	# Off at a trot.
	Input.action_release(&"run")
	await _wait(0.8)
	var pace: float = horse.speed
	await _tap(&"interact")
	var seconds: float = await _until(func() -> bool: return _player.other_way == null, 3.0)
	_check("gets off while it moves", _player.other_way == null and seconds < 1.0, "at %.1f m/s, in %.1f s" % [pace, seconds])
	_release()
	await _wait(0.8)
	# The bow from the saddle.
	horse.global_position = _player.global_position + Vector3(1.5, 0.1, 0)
	_player.go_by(Riding.new(horse))
	await _wait(0.8)
	var bow := Archery.new()
	_player.take_up(bow)
	_check("the bow stays in the saddle", _player.other_way is Riding and _player.skill == bow, "")
	Input.action_press(&"move_forward")
	_rig.set("yaw", horse.rotation.y + 0.9)
	Input.action_press(&"use")
	await _wait(1.3)
	Input.action_release(&"use")
	await _wait(0.2)
	_check("and shoots while the horse runs", bow.shots == 1 and horse.speed > 5.0, "%d shot, %.1f m/s" % [bow.shots, horse.speed])
	_release()
	await _tap(&"put_away")
	await _wait(0.2)
	_check("put away: the bow goes, not the rider", _player.skill == null and _player.other_way is Riding, "")


## How far somebody was thrown to the side of the way.
func _aside(who: Figure) -> float:
	return absf(who.blow.held().origin.x - who.global_position.x) if who.blow != null else 0.0


func _levels() -> void:
	Levels.choose(Horse.LEVEL, Levels.Kind.MIDDLE)
	_check("middle is slower", _own.horse.fastest < 12.0 and _own.horse.light, "")
	Levels.choose(Horse.LEVEL, Levels.Kind.REAL)
	_check("real is the old horse", not _own.horse.light and _own.horse.gallop_seconds == 50.0, "")
	Levels.choose_as_all(Horse.LEVEL)


# --- Helpers ----------------------------------------------------------------------

func _lead(at: Vector2, yaw: float) -> void:
	_release()
	var horse: Horse = _own.horse
	horse.global_transform = Transform3D(Basis(Vector3.UP, yaw), _shape.on_ground(at, 0.05))
	horse.speed = 0.0
	horse.turning = 0.0
	horse.velocity = Vector3.ZERO
	horse.flying = false
	_rig.set("yaw", yaw)
	_rig.set("pitch", -0.1)
	if _player.other_way == null:
		_player.go_by(Riding.new(horse))
	await _wait(0.6)


## Seconds until it was so, at most `longest`.
func _until(done: Callable, longest: float) -> float:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
	return seconds


## As an event, like a real key: read at the start of the next picture.
func _tap(key: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = key
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


func _release() -> void:
	for key: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"use", &"interact", &"whistle"]:
		Input.action_release(key)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _check(what: String, good: bool, how: String) -> void:
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, how])
	if not good:
		_failures += 1
