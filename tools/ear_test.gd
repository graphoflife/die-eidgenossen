extends Node
## Open tools/ear_test.tscn and press F6. Checks finding by ear in numbers:
## loudness, side, walls, answers. Whether it sounds right only an ear can tell.

const TIME_SCALE: float = 2.0
## Weaker than this nobody hears it beside wind and waves, dB.
const AUDIBLE: float = -30.0

var _player: Player
var _rig: Node3D
var _shore: FogShore
var _failures: int = 0


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shore = world.find_children("*", "FogShore", true, false)[0]
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	await _starts()
	await _ears()
	await _walls()
	await _call()
	await _search()
	await _leave()
	print("ear test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Another place is opened, or the player is put elsewhere, in the middle of it.
func _leave() -> void:
	_shore.begin()
	await _wait(0.4)
	_player.global_position = TerrainShape.shared().on_ground(Vector2(0, 30), 0.1)
	await _wait(0.4)
	_check("put elsewhere, the search is over and the fog goes", not _shore.searching and Weather.target_state != &"thick_fog", Weather.target_state)
	_shore.begin()
	await _wait(0.4)
	_shore.get_parent().remove_child(_shore)
	_check("a new place does not inherit the fog", Weather.target_state != &"thick_fog", Weather.target_state)
	_shore.queue_free()
	await _wait(0.3)


func _starts() -> void:
	var nearest: float = INF
	var furthest: float = 0.0
	var wet: int = 0
	var shallow: float = INF
	var berths: Dictionary = {}
	var shape: TerrainShape = TerrainShape.shared()
	for i: int in 24:
		_shore.begin()
		var at: Vector3 = _player.global_position
		var boat: Vector3 = _shore.boat.global_position
		var far: float = Vector2(at.x - boat.x, at.z - boat.z).length()
		nearest = minf(nearest, far)
		furthest = maxf(furthest, far)
		wet += 1 if shape.water_depth_at(at.x, at.z) > 0.0 else 0
		shallow = minf(shallow, shape.water_depth_at(boat.x, boat.z))
		berths[roundi(boat.x)] = true
	_check("24 beginnings: fair distances, dry feet", nearest > 34.0 and furthest < 60.0 and wet == 0, "%.0f to %.0f m, %d in the water" % [nearest, furthest, wet])
	_check("the boat floats, in different places", shallow > 0.3 and berths.size() == 3, "%.1f m deep, %d places" % [shallow, berths.size()])
	await _wait(0.5)
	_check("the fog is thick", Weather.current.fog_density > 0.1 and Weather.current.fog_top > _player.global_position.y + 20.0, "%.2f per metre: half is gone after %.0f m" % [Weather.current.fog_density, log(2.0) / Weather.current.fog_density])


func _ears() -> void:
	var listening: Listening = Listening.of(self)
	# 40 metres inland of the boat, looking along the shore to the east.
	await _put_from_boat(40.0)
	await _wait(3.5)
	var spot: SoundSpot = _shore.creak
	var ear: Vector3 = _ear()
	var standing: float = spot.at_ear_db(ear)
	_check("who stands hears the boat 40 m away", listening.still > 0.99 and standing > AUDIBLE, "%.0f dB" % standing)
	Input.action_press(&"move_back")
	await _wait(1.5)
	var walking: float = spot.at_ear_db(_ear())
	_check("who walks does not", listening.still < 0.05 and walking < AUDIBLE, "%.0f dB" % walking)
	Input.action_press(&"run")
	await _wait(1.0)
	_release()
	await _wait(1.6)
	var after: float = listening.still
	await _wait(4.0)
	_check("after running the ears need longer", after < 0.5 and listening.still > 0.99, "%.2f after 1.6 s" % after)
	var before: float = INF
	var falls: bool = true
	for metres: float in [2.0, 5.0, 10.0, 20.0, 40.0]:
		var loud: float = spot.at_ear_db(spot.global_position + Vector3(0, 0, metres))
		falls = falls and loud <= before
		before = loud
	_check("nearer is louder, everywhere", falls, "%.0f dB at 40 m, %.0f dB at 2 m" % [before, spot.at_ear_db(spot.global_position + Vector3(0, 0, 2))])
	# Turning the head.
	var sides: Array[float] = []
	for turn: float in [0.0, PI * 0.5, -PI * 0.5]:
		var way: Vector3 = spot.global_position - _ear()
		sides.append(SoundSpot.side_of(spot.global_position, _ear(), way.rotated(Vector3.UP, turn)))
	_check("ahead is in the middle, turned left it is on the right", absf(sides[0]) < 0.05 and sides[1] > 0.95 and sides[2] < -0.95, "%.2f, %.2f, %.2f" % sides)
	# The engine hears with the camera: is that where the player looks?
	var camera: Camera3D = get_viewport().get_camera_3d()
	_check("the ear is the camera and stands level", camera == _rig.get_node("Arm/Camera") and absf(camera.global_basis.x.y) < 0.02, "")


func _walls() -> void:
	# The boathouse stands between ear and boat, or not.
	var house: Vector2 = FogShore.shore(FogShore.HOUSE_AT, -1.5)
	var spot: SoundSpot = _shore.creak
	_shore._moor(0)
	var boat := Vector2(_shore.boat.position.x, _shore.boat.position.z)
	var way: Vector2 = (house - boat).normalized()
	var behind: Vector2 = house + way * 9.0
	await _put(behind, atan2(way.x, way.y))
	await _wait(1.0)
	var dull: bool = spot.behind_wall
	var with_wall: float = spot.at_ear_db(_ear())
	spot.behind_wall = false
	var without: float = spot.at_ear_db(_ear())
	_check("behind the boathouse the boat sounds dull", dull and with_wall < without - 5.0, "%.0f instead of %.0f dB, %.0f Hz" % [with_wall, without, spot.dull_hz])
	await _put_from_boat(14.0)
	await _wait(1.0)
	_check("on the open shore it does not", not spot.behind_wall, "")


func _call() -> void:
	var answers: Array[Array] = []
	var whistling: Whistling = _player.get_node("Whistling")
	var began: Array[int] = [0]
	whistling.called.connect(func(_at: Vector3) -> void: began[0] = Engine.get_physics_frames())
	whistling.answered.connect(func(from: Vector3, loud: float) -> void: answers.append([from, loud, (Engine.get_physics_frames() - began[0]) / float(Engine.physics_ticks_per_second) * TIME_SCALE]))
	var house: Vector2 = FogShore.shore(FogShore.HOUSE_AT, -1.5)
	var inland: Vector2 = (FogShore.MIDDLE - house).normalized()
	var from: Vector2 = house + inland * 34.0
	await _put(from, 0.0)
	_shore.cow.begin(TerrainShape.shared().on_ground(from + Vector2(24, 4)))
	var cow_far: float = _shore.cow.global_position.distance_to(_player.global_position)
	_shore.searching = true
	await get_tree().physics_frame
	Input.action_press(&"whistle")
	await _wait(0.7)
	Input.action_release(&"whistle")
	await _wait(2.5)
	var side: float = -1.0
	if not answers.is_empty():
		var to: Vector3 = ((answers[0][0] as Vector3) - _player.global_position) * Vector3(1, 0, 1)
		var real := Vector3(house.x - from.x, 0, house.y - from.y)
		side = to.normalized().dot(real.normalized())
	_check("the boathouse answers a whistle from its side", side > 0.95 and answers[0][1] > -15.0, "%d answers, %.0f dB, after %.2f s" % [answers.size(), answers[0][1] if not answers.is_empty() else -99.0, answers[0][2] if not answers.is_empty() else -1.0])
	await _wait(14.0)
	var now: float = _shore.cow.global_position.distance_to(_player.global_position)
	_check("and the cow comes to whoever whistles", now < cow_far - 8.0 and now > 1.5, "from %.0f to %.1f m" % [cow_far, now])


func _search() -> void:
	_check("no rings unless somebody wants them", not Listening.rings, "")
	Listening.rings = true
	_shore.begin()
	await _wait(3.0)
	_shore.creak.sound_now()
	await get_tree().process_frame
	_check("with the setting every sound sends a ring", not _shore.rings._rings.is_empty(), "")
	Listening.rings = false
	# Somebody who only follows the creaking.
	var seconds: float = 0.0
	while _shore.searching and seconds < 90.0:
		var way: Vector3 = (_shore.boat.global_position - _player.global_position) * Vector3(1, 0, 1)
		_rig.set("yaw", atan2(-way.x, -way.z))
		Input.action_press(&"move_forward")
		await get_tree().physics_frame
		seconds += get_physics_process_delta_time()
	_release()
	_check("following the creak leads to the boat", not _shore.searching, "after %.0f s of walking" % seconds)
	await _wait(1.0)
	_check("a board for the next round stands there", _shore.again.visible and _shore.again.global_position.distance_to(_player.global_position) < 12.0, "%.0f m away" % _shore.again.global_position.distance_to(_player.global_position))
	await _wait(9.0)
	_check("and the fog lifts", Weather.current.fog_density < 0.01, "%.3f" % Weather.current.fog_density)
	_shore.again.used.emit()
	await _wait(0.6)
	_check("the next round begins at once", _shore.searching and Weather.current.fog_density > 0.1 and not _shore.again.visible, "")
	_player.global_position = TerrainShape.shared().on_ground(Vector2(0, 8), 0.1)
	await _wait(2.5)
	_check("who leaves takes no fog along", not _shore.searching and Weather.current.fog_density < 0.01, "")


# --- Helpers ----------------------------------------------------------------------------

func _ear() -> Vector3:
	return get_viewport().get_camera_3d().global_position


## So far inland of the boat, away from the lake.
func _put_from_boat(metres: float) -> void:
	_shore._moor(1)
	_shore.searching = false
	var boat := Vector2(_shore.boat.position.x, _shore.boat.position.z)
	await _put(boat + (FogShore.MIDDLE + Vector2(-14, 14) - boat).normalized() * metres, 0.0)


func _put(at: Vector2, yaw: float) -> void:
	_release()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_rig.set("yaw", yaw)
	_rig.call("snap")
	await _wait(0.4)


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"run", &"whistle"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
