extends MoveCourse
## Open tools/move_test.tscn and press F6, works with --headless; use --fixed-fps 60.
## Steering in numbers, then for each clip of MoveCourse: how far standing feet slip and the
## worst jerk of a joint (change of its turning from one picture to the next).

## Limits: seconds, metres, centimetres, degrees per picture.
@export var first_answer: float = 0.034
@export var to_run: float = 0.30
@export var stop_way: float = 0.95
@export var round_seconds: float = 0.50
@export var slip_limit: float = 2.5
## A runner's knee reaches 22 by itself.
@export var jerk_limit: float = 35.0
@export var only: Array[String] = []
## Names every jerk above the limit, with what both feet do.
@export var tells: bool = false

const WATCHED: Array[String] = ["hips", "spine", "chest", "head", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "arm_l", "forearm_l", "hand_l", "arm_r", "forearm_r", "hand_r"]

var _failures: int = 0


func _ready() -> void:
	await open()
	if only.is_empty():
		await _steering()
	if only.is_empty() or "posture" in only:
		for id: String in ["stroll", "stroll_brisk", "walk", "run"]:
			await _posture(id)
	for id: String in clips:
		if only.is_empty() or id in only:
			await _watch(id)
	release()
	print("move test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, good: bool, seen: String) -> void:
	print("%s  %-44s %s" % ["ok  " if good else "FAIL", what, seen])
	if not good:
		_failures += 1


func _flat() -> Vector3:
	return Vector3(player.velocity.x, 0, player.velocity.z)


# ---- steering ----

func _steering() -> void:
	for how: String in ["walk", "run"]:
		var most: float = player.walk_speed if how == "walk" else player.run_speed
		var keys: String = "move_forward" if how == "walk" else "run move_forward"
		await _stand()
		_press(keys)
		var answer: float = await _until(func() -> bool: return _flat().length() > 0.3)
		var full: float = answer + await _until(func() -> bool: return _flat().length() > most * 0.9)
		_check("%s: answers and reaches its speed" % how, answer <= first_answer and full <= to_run, "first after %.0f ms, 90 %% after %.0f ms" % [answer * 1000, full * 1000])
		await steps(40)
		var from: Vector3 = player.global_position
		release()
		var stops: float = await _until(func() -> bool: return _flat().length() < 0.15)
		_check("%s: stops" % how, from.distance_to(player.global_position) <= stop_way, "%.0f ms, %.2f m" % [stops * 1000, from.distance_to(player.global_position)])
		# Straight back.
		await _stand()
		_press(keys)
		await steps(60)
		from = player.global_position
		Input.action_release(&"move_forward")
		Input.action_press(&"move_back")
		var back: float = await _until(func() -> bool: return _flat().z > most * 0.9)
		var furthest: float = _furthest
		_check("%s: turns round" % how, back <= round_seconds, "%.0f ms, runs on %.2f m, body faces there after %.0f ms" % [back * 1000, furthest, _faced * 1000])
		# Round a corner.
		await _stand()
		_press(keys)
		await steps(60)
		from = player.global_position
		Input.action_release(&"move_forward")
		Input.action_press(&"move_left")
		var slowest: float = most
		var turned: float = 0.0
		while _flat().normalized().dot(Vector3.LEFT) < 0.985 and turned < 2.0:
			await get_tree().physics_frame
			turned += 1.0 / 60.0
			slowest = minf(slowest, _flat().length())
		print("      %s: corner of 90°: %.0f ms, %.2f m wide, keeps %.0f %% of its speed" % [how, turned * 1000, from.z - player.global_position.z, slowest / most * 100])


var _furthest: float = 0.0
var _faced: float = 0.0


func _until(there: Callable) -> float:
	var seconds: float = 0.0
	var from: Vector3 = player.global_position
	_furthest = 0.0
	_faced = 0.0
	while not there.call() and seconds < 3.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		_furthest = maxf(_furthest, from.z - player.global_position.z)
		if absf(angle_difference(body.rotation.y, PI)) > 0.35:
			_faced = seconds
	return seconds


func _press(keys: String) -> void:
	for key: String in keys.split(" "):
		Input.action_press(key)


func _stand() -> void:
	release()
	player.put_at(Vector3(0, HIGH + 0.02, 12), 0.0)
	await steps(40)


# ---- posture of a stride ----

## Lean of the trunk, and where a foot comes down seen from the hip. Runners lean forwards and
## land with a bent knee nearly under the hips; then no leg brakes them.
func _posture(id: String) -> void:
	await begin(id)
	var bones: Skeleton3D = body.motion._bones
	var landed: Array[bool] = [false, false]
	var note := func(left: bool, _speed: float, _high: float) -> void: landed[0 if left else 1] = true
	var trunk: float = 0.0
	var count: int = 0
	var ahead: Array[float] = []
	var knees: Array[float] = []
	var furthest: float = 0.0
	var straightest: float = PI
	await steps_on(100)
	body.motion.feet.touched.connect(note)
	for i: int in 120:
		await step_on()
		await get_tree().process_frame
		var neck: Vector3 = bones.get_bone_global_pose(FigureRig.NECK).origin
		var hips: Vector3 = bones.get_bone_global_pose(FigureRig.HIPS).origin
		trunk += atan2(hips.z - neck.z, neck.y - hips.y)
		count += 1
		for k: int in 2:
			var thigh: int = FigureRig.THIGH_L if k == 0 else FigureRig.THIGH_R
			var reach: float = bones.get_bone_global_pose(thigh).origin.z - bones.get_bone_global_pose(thigh + 2).origin.z
			var knee: float = bones.get_bone_pose_rotation(thigh + 1).get_angle()
			furthest = maxf(furthest, reach)
			if reach > 0.1:
				straightest = minf(straightest, knee)
			if landed[k]:
				landed[k] = false
				ahead.append(reach)
				knees.append(rad_to_deg(knee))
	body.motion.feet.touched.disconnect(note)
	var steps_made: int = maxi(ahead.size(), 1)
	print("      %-13s trunk %4.1f° forwards, ankle lands %.2f m before the hip with the knee bent %.0f°, reaches out %.2f m, straightest knee ahead %.0f°, %d steps in 2 s" % [id, rad_to_deg(trunk / count), ahead.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / steps_made, knees.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / steps_made, furthest, rad_to_deg(straightest), ahead.size()])


func steps_on(many: int) -> void:
	for i: int in many:
		await step_on()


# ---- feet and joints ----

func _watch(id: String) -> void:
	await begin(id)
	var clip: Array = clips[id]
	var bones: Skeleton3D = body.motion._bones
	var end: float = maxf(float(clip[2]), 0.0) + float(clip[3])
	var time: float = 0.0
	var before: Dictionary = {}
	var turned: Dictionary = {}
	var worst: float = 0.0
	var where: String = ""
	var slip: Array[float] = [0.0, 0.0]
	var most: float = 0.0
	var deepest: float = 0.0
	var stood: Array[Vector3] = [Vector3.INF, Vector3.INF]
	while time < end:
		await step_on()
		await get_tree().process_frame
		time += 1.0 / 60.0
		for bone: String in WATCHED:
			var now: Quaternion = bones.get_bone_pose_rotation(FigureRig.NAMES.find(bone))
			if before.has(bone):
				var step: Quaternion = now * (before[bone] as Quaternion).inverse()
				var change: Vector3 = _turn(step)
				if turned.has(bone):
					var jerk: float = rad_to_deg(change.distance_to(turned[bone]))
					if tells and jerk > jerk_limit:
						print("      %.2f s  %-9s %5.1f°  %s" % [time, bone, jerk, ", ".join(body.motion.feet.feet.map(func(f: FigureFeet.Foot) -> String: return "%s share %.2f tilt %.2f yaw %.2f" % [FigureFeet.Mode.find_key(f.mode), f.share, f.tilt, f.yaw]))])
					if jerk > worst:
						worst = jerk
						where = "%s at %.2f s" % [bone, time]
				turned[bone] = change
			before[bone] = now
		for i: int in 2:
			deepest = maxf(deepest, _depth(body.motion.feet.feet[i]))
			var foot: FigureFeet.Foot = body.motion.feet.feet[i]
			var flat: bool = foot.mode == FigureFeet.Mode.PLANTED and absf(foot.tilt - foot.ramp) < 0.05 and body.motion.act == &""
			# A standing foot turns on its ball: that point must not move.
			var at: Vector3 = body.motion.feet.place * (foot.ankle + Basis(Vector3.UP, foot.yaw) * FigureFeet.BALL)
			if flat and stood[i] != Vector3.INF:
				slip[i] += Vector2(at.x - stood[i].x, at.z - stood[i].z).length()
				most = maxf(most, slip[i])
			elif not flat:
				slip[i] = 0.0
			stood[i] = at if flat else Vector3.INF
	_check(id, most * 100.0 <= slip_limit and worst <= jerk_limit, "slips %.1f cm, worst jerk %.1f° (%s), a free foot %.1f cm in the ground" % [most * 100.0, worst, where, deepest * 100.0])


static func _turn(q: Quaternion) -> Vector3:
	q = q.normalized() if q.w >= 0.0 else -q.normalized()
	return q.get_axis() * q.get_angle() if q.get_angle() > 0.00001 else Vector3.ZERO


## How far heel or ball of a foot that is in the air is below the ground, metres. Only told.
func _depth(foot: FigureFeet.Foot) -> float:
	var feet: FigureFeet = body.motion.feet
	if foot.mode != FigureFeet.Mode.SWING or not feet.ground.is_valid():
		return 0.0
	var lies := Basis(Vector3.UP, foot.yaw) * Basis(Vector3.RIGHT, foot.tilt)
	var deep: float = 0.0
	for part: Vector3 in [FigureFeet.HEEL, FigureFeet.BALL]:
		var at: Vector3 = feet.place * (foot.ankle + lies * part)
		deep = maxf(deep, float(feet.ground.call(at)) - at.y)
	return deep
