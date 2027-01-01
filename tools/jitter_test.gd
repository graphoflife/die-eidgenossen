extends Node
## Open tools/jitter_test.tscn and press F6. Does the picture run smoothly while one moves?
## Every picture drawn is timed unevenly on purpose, as on a busy computer. Then: how far does the body jump
## to and fro in the picture, and how far does the camera jump against an even way? Works with --headless.

@export_file("*.tscn") var scene: String = "res://scenes/lab.tscn"
## Seconds a picture takes, chosen anew for each one.
@export var quickest: float = 0.012
@export var slowest: float = 0.030
## The whole game runs so many times slower, so that a busy computer still draws the pictures in time.
## In the time of the game nothing changes: pictures as above, 60 physics steps a second.
@export var slower: int = 4
@export var seconds: float = 1.6
## Allowed, pixels at 1080 lines and millimetres.
@export var body_limit: float = 1.5
@export var camera_limit: float = 8.0
## What is held against the body, millimetres. The swing of the arm itself is a few.
@export var held_limit: float = 8.0
@export var part_limit: float = 2.0
## Free floor of the hall, twenty metres to the left.
@export var start := Vector3(0.0, 0.05, 8.0)
## Also in the lane with snow, every way down by itself; and only this, for a short test.
@export var slides: bool = true
@export var only_slides: bool = false

var _player: Player
var _rig: Node3D
var _failures: int = 0
var _rng := RandomNumberGenerator.new()
var _on_screen: Array[Vector2] = []
var _camera_at: Array[Vector3] = []
## The top of the thing in hand, seen from the body.
var _held_at: Array[Vector3] = []
var _body_at: Array[Vector3] = []
var _times: Array[float] = []
## Physics steps so far, with the share of the running one.
var _ticks: Array[float] = []
var _records: bool = false
var _clock: float = 0.0
var _drawn: int = 0
## Things that belong to the body, by name: how they move in the picture, seen against the body.
var _parts: Dictionary[String, Node3D] = {}
var _parts_seen: Dictionary[String, Array] = {}
var _on_way: bool = false
## On the grapnel one brakes from 24 m/s within half a second, and the rope goes taut: real accelerations that lie
## up to 20 mm off a straight line. There the picture in the middle of all counts, not the average.
var _hard_way: bool = false


func _ready() -> void:
	_rng.seed = 3
	Engine.physics_ticks_per_second = roundi(60.0 / slower)
	Engine.time_scale = 1.0 / slower
	process_priority = 1000
	var main: Node = (load(scene) as PackedScene).instantiate()
	main.name = "Main"
	add_child(main)
	_player = main.get_node(^"Player")
	_rig = _player.get_node(^"CameraRig")
	await _wait(2.0)
	print("starts at %s, %d times slower than life" % [_player.global_position, slower])
	if not only_slides:
		await _measure("walk", [&"move_left"])
		await _measure("run", [&"move_left", &"run"])
		await _measure("run while the camera turns", [&"move_left", &"run"], 0.5)
		for tool: StringName in [&"sword", &"axe", &"pickaxe"]:
			_player.gear.choose(tool)
			_player.gear.draw()
			await _measure("run with the %s" % tool, [&"move_left", &"run"])
			_player.put_away()
			await _wait(0.4)
		await _measure_way("pulled by the grapnel", _on_rope())
		await _measure_way("swinging on the grapnel", _on_rope(true))
		await _measure_way("up a ladder", _on_ladder(), [&"move_forward"])
	if slides:
		_ghost()
		await _slide()
	print("jitter test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Down the hill on everything it offers. The hill starts on the flat, so first pushing, then gliding.
func _slide() -> void:
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	hall.go_to(&"snow")
	await _wait(1.5)
	var lane: LabLane = hall.lane(&"snow")
	_on_way = true
	for way: StringName in [&"alpine", &"old", &"sledge"]:
		hall.choose(&"snow", way)
		for glides: bool in [false, true]:
			lane.start()
			var from: Vector3 = _player.global_position
			if not glides:
				# The even top.
				_player.put_at(Vector3(from.x, LabHill.height(0.0, 3.0) + 0.05, LabHill.z_of(3.0)), PI)
				match way:
					&"alpine": _player.go_by(AlpineSkiing.new(false, SkiOutfit.Kind.JACKET))
					&"old": _player.go_by(Skiing.new())
					&"sledge": _player.go_by(Sledging.new(HornSledge.new()))
			await _wait(0.5)
			_find_parts()
			await _measure("%s, %s" % [way, "gliding" if glides else "pushing"], [&"move_forward"], 0.0, 1.6 if glides else 0.9)
			if way == &"old" and glides:
				lane.start()
				await _wait(0.5)
				_find_parts()
				await _measure("old, in a bend", [&"move_forward", &"move_right"], 0.0, 1.4)
	await _swing_on_rope()


## Written down in uneven pictures on a round way at 30 m/s, and read in others.
func _ghost() -> void:
	var there: Callable = func(at: float) -> Vector3: return Vector3(60.0 * cos(at * 0.5), -8.0 * at, 60.0 * sin(at * 0.5))
	var log_of := RunLog.new()
	var t: float = 0.0
	while t < 6.0:
		log_of.write(t, there.call(t), -t * 0.5, 0.0, 0.0)
		t += _rng.randf_range(quickest, slowest)
	var worst: float = 0.0
	t = 0.3
	while t < 5.5:
		var seen: PackedFloat32Array = log_of.read(t)
		worst = maxf(worst, Vector3(seen[0], seen[1], seen[2]).distance_to(there.call(t)) * 1000.0)
		t += _rng.randf_range(quickest, slowest)
	_failures += int(worst > camera_limit)
	print("%s  ghost: at most %.1f mm beside the run it shows" % ["ok  " if worst <= camera_limit else "FAIL", worst])


## Hanging on a rope over nothing: the hook, the hand and the rope belong together.
func _swing_on_rope() -> void:
	_player.on_foot()
	_player.put_at(_player.global_position + Vector3.UP * 30.0, PI)
	var hold := HookHold.new()
	hold.at = _player.global_position + Vector3(0.0, 9.0, -3.0)
	hold.normal = Vector3.DOWN
	var way := OnRope.new()
	_player.go_by(way)
	way.catch(hold, true)
	_parts.clear()
	Input.action_press(&"move_forward")
	await _wait(1.4)
	_start_recording()
	var end: float = _clock + seconds
	while _clock < end:
		await get_tree().process_frame
	_records = false
	Input.action_release(&"move_forward")
	# The middle one of all pictures: a rope that goes taut and a wall give true knocks, one picture long.
	var jumps: Array[float] = []
	for i: int in range(1, _times.size() - 1):
		var share: float = (_times[i] - _times[i - 1]) / (_times[i + 1] - _times[i - 1])
		jumps.append(_body_at[i].distance_to(_body_at[i - 1].lerp(_body_at[i + 1], share)) * 1000.0)
	jumps.sort()
	var usual: float = jumps[jumps.size() >> 1]
	_failures += int(usual > camera_limit)
	print("%s  on the rope: over the ground usually %.1f mm (%d pictures)" % ["ok  " if usual <= camera_limit else "FAIL", usual, _times.size()])
	_player.on_foot()


func _find_parts() -> void:
	_parts.clear()
	var way: OtherWay = _player.other_way
	if way is AlpineSkiing:
		_parts = {"ski": (way as AlpineSkiing).gear.skis[0], "pole": (way as AlpineSkiing).gear.poles[1]}
	elif way is Skiing:
		_parts = {"ski": (way as Skiing)._gear.skis[0], "pole": (way as Skiing)._gear.pole}
	elif way is Sledging:
		_parts = {"sledge": (way as Sledging).sledge}


func _process(delta: float) -> void:
	_clock += delta
	if _records:
		var camera: Camera3D = get_viewport().get_camera_3d()
		var seen: Transform3D = camera.global_transform  # turned and moved with every picture, never drawn in between
		var body: Vector3 = Smooth.place(_player.get_node(^"Body")) + Vector3.UP
		var there: Vector3 = seen.affine_inverse() * body
		var scale: float = 540.0 / tan(deg_to_rad(camera.fov) * 0.5)
		_on_screen.append(Vector2(there.x, -there.y) / -there.z * scale)
		_camera_at.append(seen.origin)
		var tool := _player.skill as Wielding
		if tool != null:
			_held_at.append((_player.get_node(^"Body") as Node3D).get_global_transform_interpolated().affine_inverse() * (tool.get(&"_model") as Node3D).global_transform * Vector3(0, 0.6, 0))
		_body_at.append(body)
		for id: String in _parts:
			if is_instance_valid(_parts[id]):
				var at: Vector3 = seen.affine_inverse() * Smooth.place(_parts[id])
				_parts_seen[id].append(Vector2(at.x, -at.y) / -at.z * scale)
		_times.append(_clock)
		_ticks.append(Engine.get_physics_frames() + Engine.get_physics_interpolation_fraction())
	var now: int = Time.get_ticks_usec()
	var rest: int = _drawn + int(_rng.randf_range(quickest, slowest) * slower * 1e6) - now
	if rest > 0:
		OS.delay_usec(rest)
	_drawn = Time.get_ticks_usec()


## High in the air, so that nothing is in the way: only the going itself is looked at.
func _on_rope(swings: bool = false) -> Callable:
	return func() -> OtherWay:
		var hold := HookHold.new()
		hold.at = _player.global_position + (Vector3(-9.0, 9.0, 0.0) if swings else Vector3(-38.0, 12.0, 0.0))
		hold.normal = Vector3.DOWN if swings else Vector3.RIGHT
		var rope := OnRope.new()
		_player.go_by(rope)
		rope.catch(hold, swings)
		return rope


func _on_ladder() -> Callable:
	return func() -> OtherWay:
		var ladder := Ladder.new()
		ladder.high = 8.0
		add_child(ladder)
		ladder.global_position = _player.global_position
		var way := OnLadder.new(ladder, 0.2)
		_player.go_by(way)
		return way


func _measure_way(what: String, begins: Callable, keys: Array = []) -> void:
	_player.global_position = start + Vector3.UP * 0.1
	await _wait(0.6)
	begins.call()
	_on_way = true
	_hard_way = _player.other_way is OnRope
	await _measure(what, keys, 0.0, 0.2)
	_on_way = false
	_hard_way = false
	_player.on_foot()
	await _wait(0.3)


func _start_recording() -> void:
	_on_screen.clear()
	_camera_at.clear()
	_held_at.clear()
	_body_at.clear()
	_times.clear()
	_ticks.clear()
	for id: String in _parts:
		_parts_seen[id] = []
	_records = true


func _measure(what: String, keys: Array, turns: float = 0.0, first: float = 0.9) -> void:
	if not _on_way:
		_player.global_position = start
		_rig.set("yaw", 0.0)
		await _wait(0.6)
	for key: StringName in keys:
		Input.action_press(key)
	await _wait(first)
	_start_recording()
	var end: float = _clock + seconds
	while _clock < end:
		if turns != 0.0:
			_rig.set("yaw", float(_rig.get("yaw")) + turns * get_process_delta_time())
		await get_tree().process_frame
	_records = false
	for key: StringName in keys:
		Input.action_release(key)
	var body: float = 0.0
	var way: float = 0.0
	var self_way: float = 0.0
	var count: int = _times.size()
	var worst: Vector2 = Vector2.ZERO
	var eyes: Array[float] = []
	var bodies: Array[float] = []
	# How far one picture lies beside the straight line between the one before and the one after.
	for i: int in range(1, count - 1):
		var share: float = (_times[i] - _times[i - 1]) / (_times[i + 1] - _times[i - 1])
		body += (_on_screen[i] - _on_screen[i - 1].lerp(_on_screen[i + 1], share)).length_squared()
		var off: float = _camera_at[i].distance_to(_camera_at[i - 1].lerp(_camera_at[i + 1], share)) * 1000.0
		if off > worst.x:
			worst = Vector2(off, i)
		way += (_camera_at[i] - _camera_at[i - 1].lerp(_camera_at[i + 1], share)).length_squared()
		eyes.append(off)
		bodies.append(_body_at[i].distance_to(_body_at[i - 1].lerp(_body_at[i + 1], share)) * 1000.0)
		self_way += (_body_at[i] - _body_at[i - 1].lerp(_body_at[i + 1], share)).length_squared()
	self_way = sqrt(self_way / (count - 2)) * 1000.0
	body = sqrt(body / (count - 2))
	way = sqrt(way / (count - 2)) * 1000.0
	if _hard_way:
		eyes.sort()
		bodies.sort()
		print("      %s, on average: over the ground %.1f mm, camera %.1f mm; the middle one counts:" % [what, self_way, way])
		way = eyes[eyes.size() >> 1]
		self_way = bodies[bodies.size() >> 1]
	# In a curve the straight line itself is a few millimetres off.
	var fine: bool = body < body_limit and maxf(way, self_way) < camera_limit * (3.0 if turns != 0.0 else 1.0)
	var held: float = 0.0
	if _held_at.size() == count:
		for i: int in range(1, count - 1):
			held += (_held_at[i] - _held_at[i - 1].lerp(_held_at[i + 1], (_times[i] - _times[i - 1]) / (_times[i + 1] - _times[i - 1]))).length_squared()
		held = sqrt(held / (count - 2)) * 1000.0
		print("      in the hand: %.1f mm" % held)
		fine = fine and held < held_limit
	_failures += int(not fine)
	if seconds / count > slowest * 1.3:
		print("      the computer is too busy, only %d pictures: these numbers say nothing" % count)
	print("%s  %s: body jumps %.2f pixels, over the ground %.1f mm, camera %.1f mm (%d pictures, %.1f m)" % ["ok  " if fine else "FAIL", what, body, self_way, way, count, _camera_at[0].distance_to(_camera_at[count - 1])])
	for id: String in _parts:
		var seen: Array = _parts_seen[id]
		var much: float = 0.0
		for i: int in range(1, mini(count, seen.size()) - 1):
			var share: float = (_times[i] - _times[i - 1]) / (_times[i + 1] - _times[i - 1])
			much += ((seen[i] as Vector2) - (seen[i - 1] as Vector2).lerp(seen[i + 1], share)).length_squared()
		much = sqrt(much / maxf(count - 2, 1.0))
		_failures += int(much > part_limit)
		print("%s  %s: %s jumps %.2f pixels" % ["ok  " if much <= part_limit else "FAIL", what, id, much])
	if not fine:
		for i: int in range(maxi(int(worst.y) - 2, 0), mini(int(worst.y) + 3, count)):
			print("      picture %d at %.4f s, tick %s: camera %s, body on screen %s" % [i, _times[i], _ticks[i], _camera_at[i], _on_screen[i]])
	await _wait(0.8)


func _wait(how_long: float) -> void:
	var end: float = _clock + how_long
	while _clock < end:
		await get_tree().process_frame
