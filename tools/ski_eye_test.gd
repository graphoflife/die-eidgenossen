extends "res://tools/lauberhorn_test.gd"
## Open tools/ski_eye_test.tscn and press F6. What can tremble before the eye on a real course? At several places
## of it, for some seconds each: length of every picture, how far the eye is thrown to and fro, how often its arm
## knocks on something, and whether a hand, a foot or the hips jump. In a real window for the length of the pictures;
## with --headless and `slower` = 4 for all the rest, so that a busy computer does not spoil it.

## Name of the mark, metres after it.
@export var places: Array[Array] = [[&"start", 60.0], [&"hundschopf", -60.0], [&"alpweg", 0.0], [&"hanegg", -30.0], [&"ziel_s", -40.0]]
@export var how_long: float = 5.0
@export var quick: float = 27.0
@export var slower: int = 1
## Also on old skis and with the sledge, down the first of the places.
@export var old_ones: bool = true
## Allowed: millimetres that the eye is thrown, and metres a second that hands and hips move against the body.
@export var eye_limit: float = 8.0
@export var limb_limit: float = 7.0

var _notes: Array[Dictionary] = []
var _records: bool = false
var _clock: float = 0.0
var _camera: Camera3D
var _arm: SpringArm3D


func _test_eye() -> void:
	_camera = get_viewport().get_camera_3d()
	_arm = _rig.get_node(^"Arm")
	process_priority = 1000
	Engine.physics_ticks_per_second = roundi(60.0 / slower)
	Engine.time_scale = 1.0 / slower
	for place: Array in places:
		_begin(0.6)
		var down: float = _run.course.marks[place[0]] + place[1]
		var a: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(down), 0.05)
		var b: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(down + 4.0), 0.05)
		_run.skis.put_back(a, (b - a).normalized() * quick)
		_rig.set("yaw", atan2(a.x - b.x, a.z - b.z))
		_rig.call("snap")
		await _wait(1.0)
		_notes.clear()
		_records = true
		await _wait(how_long)
		_records = false
		_judge("%s %+.0f m" % place)
	_pilot.on = false
	SkiPilot.let_go()
	if old_ones:
		await _old_ones()


func _old_ones() -> void:
	_run.process_mode = Node.PROCESS_MODE_DISABLED
	for way: String in ["old skis", "sledge"]:
		var down: float = _run.course.marks[places[0][0]] + places[0][1]
		var a: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(down), 0.05)
		var b: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(down + 4.0), 0.05)
		_player.on_foot()
		_player.put_at(a, atan2(a.x - b.x, a.z - b.z))
		_rig.set("yaw", atan2(a.x - b.x, a.z - b.z))
		_player.go_by(Skiing.new() if way == "old skis" else Sledging.new(HornSledge.new()))
		_rig.call("snap")
		Input.action_press(&"move_forward")
		await _wait(6.0)
		_notes.clear()
		_records = true
		await _wait(how_long)
		_records = false
		Input.action_release(&"move_forward")
		_judge("%s, %.0f km/h" % [way, _player.velocity.length() * 3.6])
	_player.on_foot()


func _process(delta: float) -> void:
	super(delta)
	_clock += delta
	if not _records or _player.other_way == null:
		return
	var way: OtherWay = _player.other_way
	var given: GivenPose = way.motion.given
	var alpine: AlpineSkiing = way as AlpineSkiing
	var ski: Vector3 = alpine.gear.skis[0].global_position if alpine != null else Vector3.ZERO
	var body: Vector3 = Smooth.place(_player)
	_notes.append({"t": _clock, "eye": _camera.global_position, "from_body": _camera.global_position - body, "body": body, "chest": body + way.figure.global_basis * given.hips, "yaw": float(_rig.get("yaw")), "pitch": _arm.global_rotation.x,
		"free": _camera.position.z / _arm.spring_length, "hips": given.hips, "left": given.hands[0], "right": given.hands[1], "ski": ski, "flying": alpine != null and alpine.run.flying,
		"real": Time.get_ticks_usec(), "state": alpine.state if alpine != null else 0})


func _judge(where: String) -> void:
	var count: int = _notes.size()
	var thrown: Dictionary[String, Array] = {"eye": [], "from_body": [], "body": [], "chest": [], "ski": []}
	var turns: Array[float] = []
	var knocks: int = 0
	var least: float = 1.0
	var limbs: Dictionary[String, Vector2] = {"hips": Vector2.ZERO, "left": Vector2.ZERO, "right": Vector2.ZERO}
	var lengths: Array[float] = []
	for i: int in range(1, count - 1):
		var before: Dictionary = _notes[i - 1]
		var now: Dictionary = _notes[i]
		var after: Dictionary = _notes[i + 1]
		var share: float = (now.t - before.t) / (after.t - before.t)
		for id: String in thrown:
			thrown[id].append((now[id] as Vector3).distance_to((before[id] as Vector3).lerp(after[id], share)) * 1000.0)
		turns.append(rad_to_deg(absf(angle_difference(lerp_angle(before.yaw, after.yaw, share), now.yaw)) + absf(lerpf(before.pitch, after.pitch, share) - now.pitch)))
		knocks += int(absf(now.free - before.free) > 0.01)
		least = minf(least, now.free)
		for id: String in limbs:
			var speed: float = (now[id] as Vector3).distance_to(before[id]) / maxf(now.t - before.t, 0.001)
			if speed > 20.0 and id == "hips":
				print("      %s jumps at %.2f s: %s to %s, state %d to %d, %.4f s, flying %s to %s, body %s to %s" % [id, now.t - _notes[0].t, before[id], now[id], before.state, now.state, now.t - before.t, before.flying, now.flying, before.body, now.body])
			if speed > limbs[id].x:
				limbs[id] = Vector2(speed, now.t - _notes[0].t)
		lengths.append((now.real - before.real) / 1000.0)
	lengths.sort()
	var words: PackedStringArray = []
	for id: String in thrown:
		thrown[id].sort()
		words.append("%s usually %.1f, 95 of 100 below %.1f, worst %.1f mm" % [id, thrown[id][count >> 1], thrown[id][int(count * 0.95) - 2], thrown[id][-1]])
	turns.sort()
	_check("the eye runs smoothly, " + where, thrown["from_body"][int(count * 0.95) - 2] < eye_limit, "%s; view at most %.2f degrees" % ["; ".join(words), turns[-1]])
	_check("nothing knocks on its arm", knocks == 0, "%d pictures, shortest %.0f %%" % [knocks, least * 100.0])
	_check("no limb jumps", limbs["hips"].x < limb_limit and limbs["left"].x < limb_limit and limbs["right"].x < limb_limit, "hips %.1f m/s, left hand %.1f at %.1f s, right hand %.1f at %.1f s" % [limbs["hips"].x, limbs["left"].x, limbs["left"].y, limbs["right"].x, limbs["right"].y])
	print("      %d pictures: half under %.1f ms, 95 of 100 under %.1f, longest five %s" % [count, lengths[count >> 1], lengths[int(count * 0.95) - 2], lengths.slice(-5).map(func(l: float) -> String: return "%.0f" % l)])
