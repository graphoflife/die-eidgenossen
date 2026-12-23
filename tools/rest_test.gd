extends Node
## Open one of the rest_test scenes and press F6. The player sits down and gets
## up everywhere, lights and feeds a fire, warms and dries there. The second
## scene does the first part at the benches of a real place.

@export var scene: String = "res://scenes/dev_world.tscn"
@export var with_corner: bool = true
## How many benches of the place are tried.
@export var most_benches: int = 6

const TIME_SCALE: float = 2.5

var _player: Player
var _places: RestPlaces
var _failures: int = 0


func _ready() -> void:
	var world: Node = (load(scene) as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_places = _player.get_node("RestPlaces")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	await _benches()
	if with_corner:
		await _corner()
	print("rest test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## From the front, from the side and from behind.
func _benches() -> void:
	var seats: Array[Node] = get_tree().get_nodes_in_group(RestSeat.GROUP)
	_check("there are seats", not seats.is_empty(), "%d" % seats.size())
	for i: int in mini(seats.size(), most_benches):
		var seat: RestSeat = seats[i]
		for from: Vector3 in [Vector3(0.3, 0, 1.1), Vector3(-seat.width * 0.5 - 0.7, 0, 0.1), Vector3(0.2, 0, -0.85)]:
			await _sit_and_rise("%s %d from %s" % [seat.get_parent().name, i, from], seat.to_global(from), seat)


func _sit_and_rise(what: String, from: Vector3, seat: RestSeat) -> void:
	_put(from)
	await _wait(0.5)
	if not _places.sit_down():
		_check(what, false, "nothing offered")
		return
	var skill := _player.skill as Resting
	await _until(func() -> bool: return _player.skill == null or skill.phase == Resting.Phase.SIT, 9.0)
	if _player.skill == null:
		_check(what, false, "gave up on the way")
		return
	await _wait(1.0)
	var ground: float = TerrainShape.shared().height_at(_player.global_position.x, _player.global_position.z)
	var hips: Vector3 = _hips()
	var good: bool = absf(_player.global_position.y - ground) < 0.35 or seat == null
	var details: String = "feet %.2f m over the ground" % (_player.global_position.y - ground)
	if seat != null:
		var on: Vector3 = seat.to_local(hips)
		good = good and absf(on.x) < seat.width * 0.5 and absf(on.z - seat.hips_ahead) < 0.10 and absf(on.y - seat.height - RestPose.FLESH) < 0.05
		details += ", hips %.2f m behind the edge line, %.2f m over the seat" % [seat.hips_ahead - on.z, on.y - seat.height]
	# "Just pressed" only counts within one frame, so press at its beginning.
	await get_tree().process_frame
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.skill == null, 4.0)
	await _wait(0.7)
	Input.action_release(&"move_forward")
	var stood: Vector3 = _player.global_position
	good = good and _player.skill == null and not _player.rooted
	# It can walk away again, in at least one direction.
	var far: float = 0.0
	for turn: int in 4:
		_player.get_node("CameraRig").set("yaw", turn * PI * 0.5)
		Input.action_press(&"move_forward")
		await _wait(0.5)
		Input.action_release(&"move_forward")
		far = maxf(far, _player.global_position.distance_to(stood))
	_check(what, good and far > 0.5, details + ", then walked %.1f m" % far)


func _corner() -> void:
	# Stone, block and stairs of the test world, and the bare ground.
	await _sit_and_rise("ledge: wall of 0.5 m", Vector3(-44.0, DevShape.LEVEL, -7.2), null)
	await _sit_and_rise("ground: meadow", Vector3(4.0, DevShape.LEVEL, 2.0), null)
	var hill: Vector2 = DevShape.HILL + Vector2(6, 30)
	await _sit_and_rise("ground: slope", TerrainShape.shared().on_ground(hill), null)
	_put(Vector3(44.0, 9.0, 0.0))
	await _wait(0.4)
	_check("nobody sits down in the water", not _places.sit_down() and _player.skill == null, "")
	var corner: RestCorner = get_tree().root.find_children("*", "RestCorner", true, false)[0]
	await _fire(corner)
	await _company(corner)


func _fire(corner: RestCorner) -> void:
	var fire: CampFire = corner.cold_fire
	_put(fire.global_position + Vector3(0, 0, 1.2))
	await _wait(0.4)
	_player.take_up(FireLighting.new(fire))
	var skill := _player.skill as FireLighting
	var seconds: float = 0.0
	while not fire.burns() and seconds < 60.0:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		if skill.step == FireLighting.Step.STRIKE:
			Input.action_release(&"use")
			await _wait(0.75)
			seconds += 0.75
			await get_tree().process_frame
			Input.action_press(&"use")
			await get_tree().process_frame
		elif skill.glow < 0.55:
			Input.action_press(&"use")
		elif skill.glow > 0.72:
			Input.action_release(&"use")
	Input.action_release(&"use")
	_check("a fire can be lit", fire.burns(), "%d strokes, %.0f s" % [skill.strokes, seconds])
	await _until(func() -> bool: return _player.skill == null, 4.0)
	var before: float = fire.fuel
	_check("wood feeds it", fire.feed() and fire.fuel > before + 0.9, "")
	# Cold and wet, then half a minute on the log.
	var survival: Survival = _player.get_node("Survival")
	survival.warmth = 0.3
	survival.dampness = 0.8
	_put(corner.seats[2].to_global(Vector3(0, 0, 1.0)))
	await _wait(0.4)
	_places.sit_down()
	await _wait(3.0)
	var hours: float = DayClock.hours
	var warm: float = survival.warmth
	Input.action_press(&"aim")
	await _wait(5.0)
	Input.action_release(&"aim")
	_check("time runs while one rests", DayClock.hours - hours > 0.5, "%.1f hours in 5 s" % (DayClock.hours - hours))
	_check("the fire warms and dries", survival.warmth > warm + 0.2 and survival.dampness < 0.5, "warmth %.2f to %.2f, dampness %.2f" % [warm, survival.warmth, survival.dampness])
	_player.put_away()
	fire.fuel = 0.01
	fire.pace = 20.0
	await _until(func() -> bool: return not fire.burns(), 5.0)
	fire.pace = 1.0
	_check("without wood it goes out", not fire.burns() and survival.pace == 1.0, "")


func _company(corner: RestCorner) -> void:
	corner.companion.first_wait = 1.0
	corner.companion.wait_least = 2.0
	corner.companion.wait_most = 3.0
	_put(corner.seats[0].to_global(Vector3(0, 0, 1.0)))
	await _wait(0.4)
	_places.sit_down()
	await _wait(9.0)
	var said: Array[String] = corner.companion.said
	_check("the man at the fire talks", said.size() >= 2 and said[0] != said[1], str(said))
	# Every attitude: no hand far inside the body, no foot in the ground.
	var skill := _player.skill as Resting
	for what: StringName in RestPose.ATTITUDES:
		skill.take(what)
		await _wait(1.8)
		var bones: Skeleton3D = _player.find_children("*", "Skeleton3D", true, false)[0]
		var low: float = INF
		for bone: int in [FigureRig.FOOT_L, FigureRig.FOOT_R, FigureRig.HAND_L, FigureRig.HAND_R]:
			var at: Vector3 = bones.global_transform * bones.get_bone_global_pose(bone).origin
			low = minf(low, at.y - TerrainShape.shared().height_at(at.x, at.z))
		if low < 0.03 or not is_equal_approx(skill.pose.down, 1.0):
			_check("attitude %s" % what, false, "%.2f m over the ground" % low)
	_check("all attitudes stay above the ground", true, "")
	_player.put_away()


# --- Helpers ------------------------------------------------------------------

func _hips() -> Vector3:
	var bones: Skeleton3D = (_player.get_node("Body") as Figure).find_children("*", "Skeleton3D", true, false)[0]
	return bones.global_transform * ((bones.get_bone_global_pose(FigureRig.THIGH_L).origin + bones.get_bone_global_pose(FigureRig.THIGH_R).origin) * 0.5)


func _put(at: Vector3) -> void:
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(at.x, maxf(at.y, TerrainShape.shared().height_at(at.x, at.z)) + 0.05, at.z)
	_player.get_node("CameraRig").call("snap")


func _until(done: Callable, longest: float) -> void:
	var left: float = longest
	while left > 0.0 and not done.call():
		await get_tree().physics_frame
		left -= 1.0 / 60.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
