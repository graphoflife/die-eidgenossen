extends "res://tools/stream_jet_test.gd"
## Open tools/jet_bend_test.tscn and press F6. The jet with the afterburner in hard bends, left and right, low over
## real land and beside mountains: do craft, camera and lean run evenly in the picture? Headless with --fixed-fps 47,
## 60 or 97: at 47 it flies more than 6 metres in each picture, as on a slow computer. In a window only with
## --disable-vsync and nothing else running, else the pictures are too uneven for the limits.
## jet_bend_test_uneven makes uneven pictures on purpose, without --fixed-fps, and judges the roll of the view.

## Allowed for 95 of 100 pictures, and at most: metres of the eye against the craft, degrees of its lean and of the view.
@export var eye_limit := Vector2(0.03, 0.12)
@export var lean_limit := Vector2(0.25, 0.9)
@export var view_limit := Vector2(0.12, 0.5)
@export var bends: Array[StringName] = [&"move_left", &"move_right", &"move_left", &"move_left", &"move_right", &"move_right"]
@export var bend_seconds: float = 2.6
## Every fifth picture takes so long, seconds: only uneven pictures show who fights over the camera.
## Needs a run without --fixed-fps. 0 = as they come.
@export var stumble: float = 0.0
## Only these are judged, the others are only written down. The limits of the others suit even pictures.
@export var judged: PackedStringArray = ["eye", "lean", "nose", "view", "up", "roll", "wide"]
## Also with the mouse, in hard and in small moves.
@export var mouse: bool = true
@export var kinds: Array[Aeroplane.Kind] = [Aeroplane.Kind.EASY, Aeroplane.Kind.FEELING]

var _records: bool = false
var _notes: Array[Dictionary] = []
var _clock: float = 0.0
var _real: int = 0
## The hand on the mouse: how quick at most, radians per second, and since when. It swells and fades like a real one.
var _sweeps: float = 0.0
var _swept: float = 0.0


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(hour)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	_watch()
	get_tree().change_scene_to_file(Journey.scene_of(start))
	await get_tree().create_timer(3.0).timeout
	_errors.take()
	_player = get_tree().get_first_node_in_group(&"player")
	_stream = Journey.stream
	_stream.is_on = true
	for kind: Aeroplane.Kind in kinds:
		_take_off()
		_jet.kind = kind
		await get_tree().create_timer(2.5).timeout
		Input.action_press(&"run")
		await get_tree().create_timer(4.0).timeout
		for i: int in bends.size():
			_notes.clear()
			_records = true
			Input.action_press(bends[i])
			await get_tree().create_timer(bend_seconds if kind == Aeroplane.Kind.EASY else 0.4).timeout
			Input.action_release(bends[i])
			if kind == Aeroplane.Kind.FEELING:
				Input.action_press(&"move_back", 0.6)
				await get_tree().create_timer(bend_seconds - 0.4).timeout
				Input.action_release(&"move_back")
			await get_tree().create_timer(0.8).timeout
			_records = false
			_judge("%s, bend %d %s" % ["easy" if kind == Aeroplane.Kind.EASY else "with feeling", i + 1, bends[i]])
		if mouse and kind == Aeroplane.Kind.EASY:
			for sweep: float in [1.1, -1.4, 0.3, -0.3]:
				_notes.clear()
				_records = true
				_sweeps = sweep
				_swept = 0.0
				await get_tree().create_timer(1.2).timeout
				_sweeps = 0.0
				await get_tree().create_timer(2.2).timeout
				_records = false
				_judge("mouse, %.1f radians per second" % sweep)
		Input.action_release(&"run")
		_player.on_foot()
		_jet.queue_free()
		await get_tree().process_frame
	_check("no errors", _errors.take().is_empty(), "")
	print("jet bend test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _process(delta: float) -> void:
	_clock += delta
	if stumble > 0.0 and Engine.get_process_frames() % 5 == 0:
		OS.delay_msec(int(stumble * 1000.0))
	if _sweeps != 0.0:
		_swept = minf(_swept + delta, 1.2)
		var quick: float = sin(PI * _swept / 1.2)
		_player.get_node(^"CameraRig").call("_turn", Vector2(_sweeps, 0.12 * signf(_sweeps)) * quick * delta)
	var now: int = Time.get_ticks_usec()
	if _records:
		var camera: Camera3D = get_viewport().get_camera_3d()
		var body: Transform3D = Smooth.seen(_jet.body.get("_shell"))
		var lies: Basis = body.basis.orthonormalized()
		_notes.append({"t": _clock, "eye": camera.global_position - body.origin, "lean": rad_to_deg(asin(clampf(lies.x.y, -1, 1))), "nose": rad_to_deg(asin(clampf(-lies.z.y, -1, 1))),
				"view": rad_to_deg(camera.global_rotation.y), "up": rad_to_deg(camera.global_rotation.x), "roll": rad_to_deg(camera.global_rotation.z), "ms": (now - _real) / 1000.0,
				"over": _jet.above(), "zero": _stream.land.moved_zero, "wide": camera.fov})
	_real = now


func _judge(what: String) -> void:
	var fine: bool = true
	var words: PackedStringArray = []
	for id: String in ["eye", "lean", "nose", "view", "up", "roll", "wide"]:
		var off: Array[Vector2] = []
		for i: int in range(1, _notes.size() - 1):
			var a: Dictionary = _notes[i - 1]
			var b: Dictionary = _notes[i]
			var c: Dictionary = _notes[i + 1]
			var share: float = (b.t - a.t) / (c.t - a.t)
			if id == "eye":
				off.append(Vector2((b.eye as Vector3).distance_to((a.eye as Vector3).lerp(c.eye, share)), b.t))
			else:
				off.append(Vector2(absf(wrapf(b[id] - (a[id] + wrapf(c[id] - a[id], -180, 180) * share), -180, 180)), b.t))
		off.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x)
		var most: Vector2 = off[-1]
		var usual: float = off[int(off.size() * 0.95) - 1].x
		var limit: Vector2 = eye_limit if id == "eye" else (lean_limit if id in ["lean", "nose"] else view_limit)
		fine = fine and (not id in judged or usual < limit.x and most.x < limit.y)
		words.append("%s %.3f / %.3f (%.2f s)" % [id, usual, most.x, most.y - _notes[0].t])
	var ms: Array = _notes.map(func(one: Dictionary) -> float: return one.ms)
	ms.sort()
	_check(what, fine, "%s; %d pictures, half under %.1f ms, longest %.0f; lowest %.0f m, zero moved %d" % ["; ".join(words), _notes.size(), ms[ms.size() >> 1], ms[-1], _notes.map(func(one: Dictionary) -> float: return one.over).min(), _notes[-1].zero - _notes[0].zero])
