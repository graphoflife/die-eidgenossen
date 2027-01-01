extends Node
## Checks in numbers how people move: feet that slide, knees and elbows,
## jerks, and cloth that comes through the body. Open tools/figure_test.tscn
## and press F6, or run it with --headless. That is everything in one go, some minutes;
## figure_test_01 to _12 share the same cases among them and can run side by side.

## Largest values that still pass.
@export var slide_cm: float = 1.0
@export var cloth_depth_cm: float = 0.0
## Change of a joint's speed from one picture to the next, degrees per second,
## for even walking. Tests with harder steps name their own: a run, stairs, a landing.
@export var jerk: float = 520.0
@export var rates: Array[int] = [60, 30]
## Only these tests; empty = all.
@export var only: Array[String] = []
## This scene runs every parts-th case, beginning with number part (from 1). A new case
## finds its scene by itself.
@export var part: int = 1
@export var parts: int = 1

const WATCHED: Array[int] = [FigureRig.HIPS, FigureRig.SPINE, FigureRig.CHEST, FigureRig.HEAD, FigureRig.ARM_L, FigureRig.FOREARM_L, FigureRig.ARM_R, FigureRig.FOREARM_R,
	FigureRig.THIGH_L, FigureRig.SHIN_L, FigureRig.FOOT_L, FigureRig.THIGH_R, FigureRig.SHIN_R, FigureRig.FOOT_R]
## Name, seconds, then rows of [from second, speed m/s, turning degrees/s]; optional extras.
const TESTS: Array[Dictionary] = [
	{name = "stand", seconds = 6.0, plan = [[0.0, 0.0, 0.0]]},
	{name = "walk", seconds = 6.0, plan = [[0.0, 1.4, 0.0]], steady = true},
	{name = "brisk walk", jerk = 850.0, seconds = 6.0, plan = [[0.0, 2.6, 0.0]], steady = true},
	{name = "run", jerk = 900.0, seconds = 6.0, plan = [[0.0, 5.6, 0.0]], steady = true},
	{name = "start and stop", jerk = 1100.0, seconds = 6.0, plan = [[0.0, 0.0, 0.0], [1.0, 2.6, 0.0], [2.5, 0.0, 0.0], [3.5, 5.6, 0.0], [5.0, 0.0, 0.0]]},
	{name = "curves", jerk = 950.0, seconds = 6.0, plan = [[0.0, 2.3, 0.0], [1.0, 2.3, 150.0], [2.5, 5.6, -150.0], [4.5, 5.6, 300.0], [5.2, 0.0, 0.0]]},
	{name = "turn on the spot", jerk = 700.0, seconds = 5.0, plan = [[0.0, 0.0, 0.0], [1.0, 0.0, 140.0], [2.5, 0.0, 0.0], [3.0, 0.0, -200.0], [4.0, 0.0, 0.0]]},
	{name = "uphill", jerk = 1100.0, seconds = 5.0, plan = [[0.0, 1.6, 0.0]], ramp = 0.45, steady = true},
	{name = "downhill", jerk = 800.0, seconds = 5.0, plan = [[0.0, 2.0, 0.0]], ramp = -0.45, steady = true},
	{name = "stairs", jerk = 1500.0, seconds = 5.0, plan = [[0.0, 1.3, 0.0]], stairs = 0.17, steady = true},
	{name = "jumps", jerk = 2300.0, seconds = 5.0, plan = [[0.0, 0.0, 0.0], [2.0, 5.6, 0.0]], jumps = [0.8, 2.8, 3.9]},
	{name = "storm behind", jerk = 750.0, seconds = 5.0, plan = [[0.0, 0.0, 0.0], [2.5, 2.3, 0.0]], wind = Vector3(0, 0, -15)},
	{name = "storm in front", jerk = 900.0, seconds = 5.0, plan = [[0.0, 0.0, 0.0], [2.5, 5.6, 0.0]], wind = Vector3(0, 0, 15)},
	{name = "storm from the side", jerk = 750.0, seconds = 5.0, plan = [[0.0, 0.0, 0.0], [2.5, 2.3, 0.0]], wind = Vector3(-15, 0, 0)},
	{name = "in the boat", seconds = 4.0, plan = [[0.0, 0.0, 0.0]], boat = true},
	{name = "teleport", jerk = 900.0, seconds = 3.0, plan = [[0.0, 2.3, 0.0]], teleport = 1.5},
	# way: direction of walking against the body, degrees to the right.
	{name = "to the right", jerk = 1100.0, seconds = 4.0, plan = [[0.0, 1.8, 0.0]], way = 90.0},
	{name = "to the left", jerk = 1100.0, seconds = 4.0, plan = [[0.0, 1.8, 0.0]], way = -90.0},
	{name = "backwards", jerk = 1100.0, seconds = 4.0, plan = [[0.0, 1.8, 0.0]], way = 180.0},
	{name = "back and aside", jerk = 1100.0, seconds = 4.0, plan = [[0.0, 1.5, 0.0]], way = 135.0},
	{name = "sneak", jerk = 900.0, seconds = 5.0, plan = [[0.0, 1.1, 0.0]], values = {crouch = 1.0}},
	{name = "drunk", jerk = 900.0, seconds = 6.0, plan = [[0.0, 1.2, 0.0]], values = {drunk = 1.0}},
	# act: from second 1.5 on, for so many seconds; going: metres it travels.
	{name = "roll", jerk = 6000.0, seconds = 3.0, plan = [[0.0, 0.0, 0.0]], act = &"roll", lasts = 0.62, going = 3.2, share = true, cloth = 1.0},
	{name = "climb", jerk = 6000.0, seconds = 3.5, plan = [[0.0, 0.0, 0.0]], act = &"climb", lasts = 1.0, share = true, cloth = 1.0},
	{name = "vault", jerk = 6000.0, seconds = 3.0, plan = [[0.0, 0.0, 0.0]], act = &"vault", lasts = 0.62, going = 1.4, share = true, cloth = 1.0},
	{name = "swim", jerk = 3000.0, seconds = 5.0, plan = [[0.0, 1.0, 0.0]], act = &"swim", lasts = 3.0, cloth = 1.0},
	{name = "tread water", jerk = 3000.0, seconds = 5.0, plan = [[0.0, 0.0, 0.0]], act = &"swim", lasts = 3.0, cloth = 1.0},
	{name = "slide", jerk = 3000.0, seconds = 4.0, plan = [[0.0, 0.0, 0.0]], act = &"slide", lasts = 2.0, cloth = 1.0},
	{name = "kneel", jerk = 3000.0, seconds = 6.0, plan = [[0.0, 0.0, 0.0]], act = &"kneel", lasts = 3.5, cloth = 1.0},
	{name = "drink", jerk = 3000.0, seconds = 4.0, plan = [[0.0, 0.0, 0.0]], act = &"drink", lasts = 1.7, share = true},
	{name = "hit", jerk = 3000.0, seconds = 3.0, plan = [[0.0, 0.0, 0.0]], act = &"hit", lasts = 0.6, share = true}]
## Hands on a tool: how far they may miss it, centimetres and degrees; widest bend of the elbow.
const GRIP_CM: float = 0.6
const GRIP_DEG: float = 3.0

var failures: int = 0
var _worst_place: String = ""
## Which rods of the body each corner of the cloak can touch.
var _rods: Array[PackedInt32Array] = []


func _ready() -> void:
	Season.use(&"spring")
	Weather.auto_change = false
	var number: int = 0
	for rate: int in rates:
		for test: Dictionary in TESTS:
			if _mine(number, test.name):
				_run(test, rate)
			number += 1
	if _mine(number, "grips"):
		_check_grips()
	print("figure test, part %d of %d: %d failure(s)" % [part, parts, failures])
	get_tree().quit(mini(failures, 1))


func _mine(number: int, case_name: String) -> bool:
	return number % parts == part - 1 and (only.is_empty() or only.has(case_name))


func _run(test: Dictionary, rate: int) -> void:
	var figure := Figure.new()
	figure.animate_itself = false
	add_child(figure)
	var motion: FigureMotion = figure.motion
	var ramp: float = test.get("ramp", 0.0)
	var stair: float = test.get("stairs", 0.0)
	# The way leads along -z.
	motion.feet.ground = func(p: Vector3) -> float: return -p.z * ramp if stair == 0.0 else floorf(-p.z / 0.30) * stair
	var steps: Array[int] = [0]
	motion.feet.touched.connect(func(_left: bool, _speed: float, _landing: float) -> void: steps[0] += 1)
	var bones: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var cloak: Cloak = figure.find_children("*", "Cloak", true, false)[0]
	Weather.wind_override = 0.0
	Weather.wind = Vector2.ZERO
	var delta: float = 1.0 / rate
	_worst_place = ""
	var speed: float = 0.0
	var height: float = 0.0
	var before: Dictionary = {}
	var speeds: Dictionary = {}
	var contact: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var slid: Array[float] = [0.0, 0.0]
	var worst_slide: float = 0.0
	var all_slides: float = 0.0
	var stands: int = 0
	var slid_at: float = 0.0
	var knee := Vector2(999, -999)
	var elbow := Vector2(999, -999)
	var hip := Vector2(999, -999)
	var hips_high := Vector2(999, -999)
	var sharpest: float = 0.0
	var sharpest_at: String = ""
	var depth: float = 0.0
	var inside: int = 0
	var checked: int = 0
	var rising: float = 0.0
	var up: float = 0.0
	for n: int in int(test.seconds * rate):
		var time: float = n * delta
		var row: Array = test.plan[0]
		for other: Array in test.plan:
			if time >= other[0]:
				row = other
		speed = move_toward(speed, row[1], (11.0 if row[1] > speed else 15.0) * delta)
		figure.rotation.y += deg_to_rad(row[2]) * delta
		var ahead: Vector3 = (-figure.basis.z).rotated(Vector3.UP, -deg_to_rad(test.get("way", 0.0)))
		figure.position += ahead * speed * delta
		for key: String in test.get("values", {}):
			motion.set(key, test.values[key])
		if test.has("act"):
			var gone: float = time - 1.5
			var acts: bool = gone >= 0.0 and gone < test.lasts
			motion.act = test.act if acts else &""
			motion.act_time = gone / test.lasts if test.has("share") else gone
			if acts:
				figure.position += ahead * test.get("going", 0.0) / test.lasts * delta
		for at: float in test.get("jumps", []):
			if time >= at and time - delta < at:
				rising = 4.3
				up = 0.001
		if up > 0.0:
			up += rising * delta
			rising -= 13.0 * delta
			if up <= 0.0:
				up = 0.0
		height = -figure.position.z * (ramp if stair == 0.0 else stair / 0.30)
		figure.position.y = height + up
		if test.has("teleport") and time >= test.teleport and time - delta < test.teleport:
			figure.position += Vector3(40, 0, 30)
			figure.settle()
			before.clear()
			speeds.clear()
			contact = [Vector3.INF, Vector3.INF]
		motion.airborne = up > 0.0
		motion.rising = rising
		motion.velocity = ahead * speed
		motion.slope = Vector2(ramp if stair == 0.0 else stair / 0.30, 0.0) * -ahead.z
		if test.has("boat") and not motion.sitting:
			figure.sit(RowingBoat.SEAT_HEIGHT)
		if motion.sitting:
			var swing: float = RowingBoat.SWING * cos(time * 2.6)
			var inner: float = RowingBoat.INSIDE * cos(RowingBoat.DIP)
			var pivot: Vector3 = RowingBoat.PIVOT - RowingBoat.SEAT
			motion.handles = [] as Array[Vector3]
			for side: float in [-1.0, 1.0]:
				motion.handles.append(Vector3(side * (pivot.x - inner * cos(swing)), pivot.y + RowingBoat.INSIDE * sin(RowingBoat.DIP), pivot.z + inner * sin(swing)))
		var blow: Vector3 = test.get("wind", Vector3.ZERO)
		Weather.wind = Vector2(blow.x, blow.z)
		figure.animate(delta)
		var settled: bool = time > 1.0
		# Feet that stand must not move.
		for i: int in 2:
			var foot: FigureFeet.Foot = motion.feet.feet[i]
			var bone: int = FigureRig.FOOT_L if i == 0 else FigureRig.FOOT_R
			var pose: Transform3D = bones.global_transform * bones.get_bone_global_pose(bone)
			var rolled: float = foot.tilt - foot.ramp
			var point: Vector3 = pose * (FigureFeet.HEEL if rolled > 0.02 else FigureFeet.BALL)
			var kind: float = signf(rolled - 0.02)
			if FigureActs.WHOLE.has(motion.act):  # rolling, climbing: the body carries the feet along
				contact[i] = Vector3.INF
				slid[i] = 0.0
				continue
			if foot.mode != FigureFeet.Mode.PLANTED:
				if contact[i] != Vector3.INF:
					if slid[i] > worst_slide:
						worst_slide = slid[i]
						slid_at = time
					all_slides += slid[i]
					stands += 1
				contact[i] = Vector3.INF
				slid[i] = 0.0
				continue
			if contact[i] != Vector3.INF and kind == foot.get_meta(&"kind", kind):
				var way: float = Vector2(point.x - contact[i].x, point.z - contact[i].z).length() * 100.0
				slid[i] += way
			foot.set_meta(&"kind", kind)
			contact[i] = point
		if settled:
			for bone: int in WATCHED:
				var how: Quaternion = bones.get_bone_pose_rotation(bone)
				if before.has(bone):
					var turned: Quaternion = (before[bone] as Quaternion).inverse() * how
					var angle: float = turned.get_angle()
					var now: Vector3 = turned.get_axis() * (angle if angle < PI else angle - TAU) / delta if angle > 0.00001 else Vector3.ZERO
					if speeds.has(bone):
						var change: float = rad_to_deg((now - (speeds[bone] as Vector3)).length()) * rate / 60.0
						if bone == FigureRig.FOOT_L or bone == FigureRig.FOOT_R:
							change *= 0.35  # heels hit the ground hard
						if change > 800.0 and OS.has_environment("FEET"):
							var l: FigureFeet.Foot = motion.feet.feet[0]
							var r: FigureFeet.Foot = motion.feet.feet[1]
							print("  %.2f s %s jerk %.0f | L mode %d share %.2f since %.2f knee %.0f | R mode %d share %.2f since %.2f knee %.0f | hip %.3f" % [time, FigureRig.NAMES[bone], change, l.mode, l.share, l.since, rad_to_deg(bones.get_bone_pose_rotation(FigureRig.SHIN_L).get_angle()), r.mode, r.share, r.since, rad_to_deg(bones.get_bone_pose_rotation(FigureRig.SHIN_R).get_angle()), motion.pelvis.origin.y])
						if change > sharpest:
							sharpest = change
							sharpest_at = "%s at %.2f s" % [FigureRig.NAMES[bone], time]
					speeds[bone] = now
				before[bone] = how
			var bend: float = rad_to_deg(bones.get_bone_pose_rotation(FigureRig.SHIN_R).get_angle())
			knee = Vector2(minf(knee.x, bend), maxf(knee.y, bend))
			bend = rad_to_deg(bones.get_bone_pose_rotation(FigureRig.FOREARM_R).get_angle())
			elbow = Vector2(minf(elbow.x, bend), maxf(elbow.y, bend))
			var thigh: Vector3 = (bones.get_bone_global_pose(FigureRig.THIGH_R).basis * Vector3.DOWN)
			bend = rad_to_deg(atan2(-thigh.z, -thigh.y))
			hip = Vector2(minf(hip.x, bend), maxf(hip.y, bend))
			var high: float = motion.pelvis.origin.y
			hips_high = Vector2(minf(hips_high.x, high), maxf(hips_high.y, high))
		if n % (3 if test.has("act") else 7) == 0:
			var found: Vector3 = _check_cloth(cloak)
			depth = maxf(depth, found.x)
			inside += int(found.y)
			checked += int(found.z)
	var mean: float = all_slides / maxi(stands, 1)
	var bad: String = ""
	if worst_slide > slide_cm:
		bad += " SLIDE"
	if depth * 100.0 > test.get("cloth", cloth_depth_cm):
		bad += " CLOTH"
	if sharpest > test.get("jerk", jerk):
		bad += " JERK"
	failures += 1 if bad != "" else 0
	print("%-5s %-20s at %d: slide %.2f/%.2f cm (%.2f s), steps %d, hip %d..%d, knee %d..%d, elbow %d..%d, pelvis %.1f cm, jerk %d (%s), cloth inside %d of %d, deepest %.2f cm %s%s" % ["FAIL" if bad != "" else "ok", test.name, rate, mean, worst_slide, slid_at, steps[0], hip.x, hip.y, knee.x, knee.y, elbow.x, elbow.y,
			(hips_high.y - hips_high.x) * 100.0, sharpest, sharpest_at, inside, checked, depth * 100.0, _worst_place, bad])
	figure.free()


## Both hands on a sword in all its positions.
func _check_grips() -> void:
	var figure := Figure.new()
	figure.animate_itself = false
	add_child(figure)
	var motion: FigureMotion = figure.motion
	var off: float = 0.0
	var turned: float = 0.0
	for side: Array in SwordPlay.WAYS:
		for goal: Array in side:
			var tool: Transform3D = Skill.pointing(goal[0], goal[1], Vector3.DOWN if absf(goal[1].y) < 0.7 else Vector3.FORWARD)
			motion.grips = [tool.translated_local(Vector3(0, -0.13, 0)), tool]
			motion.grip_weight = Vector2.ONE
			for n: int in 90:
				figure.animate(1.0 / 60.0)
			for i: int in 2:
				off = maxf(off, motion.hand_place(i).origin.distance_to(motion.grips[i].origin) * 100.0)
				turned = maxf(turned, rad_to_deg(motion.hand_place(i).basis.y.angle_to(motion.grips[i].basis.y)))
	var bad: bool = off > GRIP_CM or turned > GRIP_DEG
	failures += 1 if bad else 0
	print("%-5s %-20s off by %.2f cm, %.1f degrees%s" % ["FAIL" if bad else "ok", "grips", off, turned, " GRIP" if bad else ""])
	figure.free()


## Corners, middles of edges and of triangles: deepest, how many inside, how many looked at.
func _check_cloth(cloak: Cloak) -> Vector3:
	var points: PackedVector3Array = cloak.drawn_points()
	var wide: int = Cloak.ACROSS + 1
	var worst: float = 0.0
	var inside: int = 0
	var count: int = 0
	if _rods.is_empty():
		for i: int in Cloak.ACROSS * Cloak.DOWN:
			_rods.append(cloak.body.rods_for(float(i % Cloak.ACROSS) / Cloak.ACROSS, floorf(float(i) / Cloak.ACROSS) / Cloak.DOWN, 0.0))
	for y: int in range(3, Cloak.DOWN):
		for x: int in Cloak.ACROSS:
			var i: int = y * wide + x
			var a: Vector3 = points[i]
			var b: Vector3 = points[i + 1]
			var c: Vector3 = points[i + wide]
			var column: float = float(x) / Cloak.ACROSS
			var rods: PackedInt32Array = _rods[y * Cloak.ACROSS + x]
			for p: Vector3 in [a, (a + b) * 0.5, (a + c) * 0.5, (b + c) * 0.5, (a + b + c) / 3.0]:
				var deep: float = cloak.body.depth(p, rods)
				count += 1
				if deep > 0.0:
					inside += 1
					if deep > worst:
						worst = deep
						_worst_place = "(%s, column %.2f, row %.2f)" % [cloak.body.deepest_rod(p, column), column, float(y) / Cloak.DOWN]
	return Vector3(worst, inside, count)
