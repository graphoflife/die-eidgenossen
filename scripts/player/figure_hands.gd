class_name FigureHands
extends RefCounted
## What arms and hands do besides swinging: hold oars, a stick, the hat;
## talk; rub, scratch and hug in the cold; rest on the knees when out of
## breath. Each gesture comes seldom and never twice in a row.

const SECONDS: Dictionary = {&"look_around": 4.5, &"look_up": 4.2, &"belt": 6.5, &"strap": 3.4, &"hat": 2.6, &"neck": 2.8, &"beard": 3.6,
	&"rub_hands": 4.0, &"stretch": 3.8, &"look_down": 3.0}
## An interrupted gesture is given up within this time, seconds.
const LETS_GO: float = 0.40

## 0-1: one hand is on the hat.
var holds_hat: float = 0.0

var _bones: Skeleton3D
var _motion: FigureMotion
var _rng: RandomNumberGenerator
## Gesture that is running: name, age, duration.
var _gesture: StringName = &""
var _last: StringName = &""
var _age: float = 0.0
var _long: float = 1.0
## 0-1: how far an interrupted gesture has been given up.
var _broken_off: float = 0.0
var _pause: float = 3.0
var _out_of_breath: float = 0.0
var _hugging: float = 0.0


func _init(bones: Skeleton3D, motion: FigureMotion, rng: RandomNumberGenerator) -> void:
	_bones = bones
	_motion = motion
	_rng = rng
	_pause = rng.randf_range(1.5, 7.0)


func _arm(i: int) -> int:
	return FigureRig.ARM_L if i == 0 else FigureRig.ARM_R


## One whole arm. closed: 0 = flat hand, 1 = loose fist, 1.6 = grip.
func pose(i: int, upper: Quaternion, bend: float, hand: Quaternion, closed: float) -> void:
	var arm: int = _arm(i)
	_motion.turn(arm, upper)
	_motion.turn(arm + 1, Quaternion(Vector3.RIGHT, bend))
	_motion.turn(arm + 2, hand)
	curl(i, closed)


func curl(i: int, closed: float) -> void:
	var arm: int = _arm(i)
	var side: float = -1.0 if i == 0 else 1.0
	# Palms look at the body: fingers close towards it.
	_motion.turn(arm + 3, Quaternion(Vector3.BACK, -side * closed * 0.85))
	_motion.turn(arm + 4, Quaternion(Vector3.BACK, -side * closed * 0.78))
	_motion.turn(FigureRig.ENDS_L + i, Quaternion(Vector3.BACK, -side * closed * 0.50))
	_motion.turn(arm + 5, Quaternion(Vector3.BACK, -side * closed * 0.50) * Quaternion(Vector3.RIGHT, minf(closed, 1.2) * -0.42))
	_motion.turn(FigureRig.THUMB_END_L + i, Quaternion(Vector3.BACK, side * closed * 0.15))


## Closes around a shaft, share 0-1 from how the hand is now.
func grip(i: int, fist: FigureFist, share: float) -> void:
	var arm: int = _arm(i)
	var side: float = -1.0 if i == 0 else 1.0
	var bones: Array[int] = [arm + 3, arm + 4, FigureRig.ENDS_L + i, arm + 5, FigureRig.THUMB_END_L + i]
	var turns: Array[float] = [fist.bends[0], fist.bends[1], fist.bends[2], fist.thumb[0], fist.thumb[1]]
	for k: int in 5:
		var there := Quaternion(Vector3.BACK, -side * turns[k])
		if k == 3:
			# Beside the first finger, not on it.
			there = Quaternion(Vector3.RIGHT, 0.16) * there
		_motion.turn(bones[k], _bones.get_bone_pose_rotation(bones[k]).slerp(there, share))


func advance(delta: float) -> void:
	_choose_gesture(delta)
	var m: FigureMotion = _motion
	if m.sitting:
		_sit()
		return
	m.stance.rest_hands(m, self, 0.0 if m.talking > 0.0 or m.holds_tool() or m.act != &"" or m.air > 0.0 or m.water > 0.3 or m.brush != Vector2.ZERO or m.crouch > 0.1 or m.burden != 0.0 else 1.0 - m.moving, delta)
	var one_hand_free: bool = m.carries < FigureLook.Carries.STICK or m.carries == FigureLook.Carries.BACK_BASKET or m.carries == FigureLook.Carries.HAND_BASKET
	var storm: float = smoothstep(9.0, 13.0, m.wind.length()) if m.has_hat else 0.0
	holds_hat = move_toward(holds_hat, storm * (1.0 - 0.8 * m.feet.run) * (1.0 - m.air), delta * 2.2)
	if m.carries == FigureLook.Carries.STICK or m.carries == FigureLook.Carries.BOAT_HOOK:
		_hold_stick()
	elif holds_hat > 0.0 or _gesture == &"hat":
		_guide(1, m.on_head(Vector3(0.150, 1.735, -0.095)), Vector3(1.0, -0.25, 0.1), maxf(smoothstep(0.0, 1.0, holds_hat), _doing(&"hat")), Quaternion(Vector3.UP, -0.9) * Quaternion(Vector3.RIGHT, 0.25), 0.9)
	if m.carries == FigureLook.Carries.HAND_BASKET:
		curl(0, 1.5)
	if one_hand_free and holds_hat < 0.5:
		var hips: Vector3 = m.pelvis.origin
		if _gesture == &"belt":
			_guide(1, Vector3(hips.x + 0.180, hips.y + 0.095, -0.075), Vector3(1.0, -0.1, 0.75), _doing(&"belt"), Quaternion(Vector3.UP, 0.7) * Quaternion(Vector3.RIGHT, 0.55), 0.9)
		if _gesture == &"neck":
			_guide(1, m.on_head(Vector3(0.060, 1.600, 0.085)), Vector3(1.0, 0.35, -0.2), _doing(&"neck"), Quaternion(Vector3.UP, -1.0), 0.6)
		if _gesture == &"beard":
			_guide(1, m.on_head(Vector3(0.022, 1.545, -0.125)), Vector3(1.0, -0.9, 0.2), _doing(&"beard"), Quaternion(Vector3.UP, 0.9) * Quaternion(Vector3.RIGHT, 0.3), 0.7)
		if _gesture == &"strap":
			_guide(1, m.chest * Vector3(-0.055, 0.175 + 0.02 * sin(_age * 4.0), -0.165), Vector3(1.0, -0.6, 0.2), _doing(&"strap"), Quaternion(Vector3.UP, 1.1), 1.3)
		_brush_grass()
		if m.whistles > 0.0:
			_guide(1, m.on_head(Vector3(0.050, 1.490, -0.165)), Vector3(1.0, -0.7, 0.2), smoothstep(0.0, 1.0, m.whistles), Quaternion(Vector3.UP, 0.9) * Quaternion(Vector3.RIGHT, 0.3), 0.8)
	_warm_up(delta)
	if m.talking > 0.0:
		_talk()


## The open hand hangs beside the body and lets the ears of the grass run
## through its fingers: slowly to and fro with the steps, palm to the back.
func _brush_grass() -> void:
	var m: FigureMotion = _motion
	for i: int in 2:
		if m.brush[i] <= 0.0 or i == 0 and m.carries == FigureLook.Carries.HAND_BASKET:
			continue
		var side: float = -1.0 if i == 0 else 1.0
		var sway: float = sin(m.feet.phase + (0.0 if i == 0 else PI))
		var at := Vector3(m.pelvis.origin.x + side * (0.40 + 0.02 * sin(m.time * 0.9)), m.pelvis.origin.y - 0.075 + 0.018 * sin(m.time * 1.3 + i), -0.10 + 0.075 * sway)
		_guide(i, at, Vector3(side, -0.25, 0.9), smoothstep(0.0, 1.0, m.brush[i]), Quaternion(Vector3.UP, side * -0.7) * Quaternion(Vector3.RIGHT, -0.35 - 0.12 * sway) * Quaternion(Vector3.BACK, side * 0.30), 0.12)


func _sit() -> void:
	var m: FigureMotion = _motion
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		if m.handles.size() == 2:
			_guide(i, m.handles[i], Vector3(side * 0.8, -1.0, 0.5), 1.0, Quaternion.IDENTITY, 1.55)
			_point_hand(i, Vector3(0, -0.25, -1), Vector3(0, -1, 0.25))
		else:
			_guide(i, Vector3(side * 0.13, m.seat_height + 0.17, m.pelvis.origin.z - 0.32), Vector3(side, -0.6, 0.6), 1.0, Quaternion(Vector3.RIGHT, -0.5), 0.35)


## Turns a hand so that its fingers point one way and its palm another.
func _point_hand(i: int, fingers: Vector3, palm: Vector3) -> void:
	var side: float = -1.0 if i == 0 else 1.0
	var arm: int = _arm(i)
	var y: Vector3 = -fingers.normalized()
	var x: Vector3 = (-palm * side)
	x = (x - y * x.dot(y)).normalized()
	var whole := Quaternion(Basis(x, y, x.cross(y)))
	_motion.turn(arm + 2, (_shoulder(i) * _bones.get_bone_pose_rotation(arm) * _bones.get_bone_pose_rotation(arm + 1)).inverse() * whole)


## Hands under the arms when freezing, on the knees when exhausted.
func _warm_up(delta: float) -> void:
	var m: FigureMotion = _motion
	var stands: float = 1.0 - minf(m.moving * 2.0, 1.0)
	_hugging = move_toward(_hugging, smoothstep(0.45, 0.75, m.cold) * (1.0 - m.feet.run) * (1.0 - holds_hat) * (1.0 - m.air), delta * 1.2)
	_out_of_breath = move_toward(_out_of_breath, smoothstep(0.75, 0.92, m.strain) * stands * (1.0 - _hugging), delta * 1.6)
	var rubbing: float = _doing(&"rub_hands")
	for i: int in 2:
		if i == 1 and (m.carries == FigureLook.Carries.STICK or m.carries == FigureLook.Carries.BOAT_HOOK) or i == 0 and m.carries == FigureLook.Carries.HAND_BASKET:
			continue
		var side: float = -1.0 if i == 0 else 1.0
		if rubbing > 0.0:
			_guide(i, m.chest * Vector3(side * 0.020, 0.03 + side * 0.022 * sin(_age * 12.0), -0.27), Vector3(side, -0.8, 0.2), rubbing, Quaternion(Vector3.RIGHT, 0.3), 0.1)
		if _hugging > 0.0:
			var shiver: float = 0.004 * sin(m.time * 47.0) * m.cold
			_guide(i, m.chest * Vector3(-side * 0.135, 0.05 + 0.05 * i + shiver, -0.165 - 0.035 * i), Vector3(side, -0.7, -0.1), smoothstep(0.0, 1.0, _hugging), Quaternion(Vector3.UP, side * 1.2), 0.5)
		if _out_of_breath > 0.0:
			var knee: Vector3 = m.pelvis.origin + Vector3(side * 0.12, -0.24, -0.16)
			_guide(i, knee, Vector3(side, 0.2, 0.5), smoothstep(0.0, 1.0, _out_of_breath), Quaternion(Vector3.RIGHT, -0.5), 0.3)


func _talk() -> void:
	var m: FigureMotion = _motion
	for i: int in 2:
		if (i == 1 and (m.carries == FigureLook.Carries.STICK or m.carries == FigureLook.Carries.BOAT_HOOK)) or (i == 0 and m.carries == FigureLook.Carries.HAND_BASKET):
			continue
		var side: float = -1.0 if i == 0 else 1.0
		var wave: float = maxf(sin(m.time * 1.15 + side * 1.9) * 0.7 + 0.3 * sin(m.time * 0.43), 0.0)
		_guide(i, m.chest * Vector3(side * (0.17 + 0.09 * wave), -0.14 + 0.18 * wave + 0.025 * sin(m.time * 5.1), -0.26 - 0.07 * wave), Vector3(side, -0.8, 0.5), m.talking * smoothstep(0.0, 0.5, wave), Quaternion(Vector3.FORWARD, side * 0.7), 0.25)


func _choose_gesture(delta: float) -> void:
	var m: FigureMotion = _motion
	_age += delta
	var busy: bool = m.moving > 0.25 or m.sitting or m.airborne or m.holds_tool() or m.act != &""
	if _gesture != &"":
		if busy:  # interrupted: fade out quickly, but from where the hand is now
			_broken_off += delta / LETS_GO
		if _age > _long or _broken_off >= 1.0:
			_last = _gesture
			_gesture = &""
			_pause = _rng.randf_range(4.0, 13.0)
	if not m.gestures or _gesture != &"" or busy or m.talking > 0.1:
		return
	_pause -= delta
	if _pause < 0.0:
		var choice: Array[StringName] = [&"look_around", &"look_around", &"look_up", &"look_down", &"belt", &"neck", &"stretch"]
		if m.has_hat:
			choice.append_array([&"hat", &"beard"])
		if m.has_sword:
			choice.append_array([&"strap", &"belt"])
		if m.cold > 0.25:
			choice = [&"rub_hands", &"rub_hands", &"look_around", &"look_down"]
		_gesture = choice[_rng.randi() % choice.size()]
		if _gesture == _last:
			_gesture = &"look_around" if _last != &"look_around" else &"look_down"
		_age = 0.0
		_broken_off = 0.0
		_long = float(SECONDS[_gesture]) * _rng.randf_range(0.85, 1.2)


## How far a gesture has set in, 0-1.
func _doing(name: StringName) -> float:
	return smoothstep(0.0, 0.6, _age) * smoothstep(0.0, 0.7, _long - _age) * smoothstep(1.0, 0.0, _broken_off) if _gesture == name else 0.0


## The eyes go where the hands are busy.
func guide_look(wanted: Vector2) -> Vector2:
	if _gesture == &"" and _out_of_breath <= 0.0:
		return wanted
	wanted = wanted.lerp(Vector2(0.85 * sin(_age * 1.45), 0.05), _doing(&"look_around"))
	wanted = wanted.lerp(Vector2(0.45 * sin(_age * 0.9 + 0.5), 0.52), _doing(&"look_up"))
	wanted = wanted.lerp(Vector2(0.25, -0.42), _doing(&"look_down"))
	wanted = wanted.lerp(Vector2(-0.12, -0.38), _doing(&"rub_hands"))
	wanted = wanted.lerp(Vector2(0.10, 0.30), _doing(&"stretch"))
	wanted = wanted.lerp(Vector2(0.10, -0.30), _doing(&"strap") * 0.7)
	return wanted.lerp(Vector2(0.0, -0.35), _out_of_breath)


## Moves one hand towards a point (skeleton space); for whole-body movements.
func guide(i: int, target: Vector3, elbow: Vector3, share: float, closed: float) -> void:
	_guide(i, target, elbow, share, Quaternion.IDENTITY, closed)


## Lays a hand down: where, the elbow's direction, where fingers and palm point.
func lay(i: int, target: Vector3, elbow: Vector3, share: float, fingers: Vector3, palm: Vector3, closed: float) -> void:
	var hand: int = _arm(i) + 2
	var before: Quaternion = _bones.get_bone_pose_rotation(hand)
	_guide(i, target, elbow, share, before, closed)
	_point_hand(i, fingers, palm)
	_motion.turn(hand, before.slerp(_bones.get_bone_pose_rotation(hand), share))


## The same with a turn of the hand, share 0-1.
func _guide(i: int, target: Vector3, elbow: Vector3, share: float, hand: Quaternion, closed: float) -> void:
	if share <= 0.001:
		return
	var arm: int = _arm(i)
	var usual: Quaternion = _bones.get_bone_pose_rotation(arm - 1)
	var way: Vector3 = _motion.chest.affine_inverse() * target - _bones.get_bone_pose_position(arm - 1) - usual * FigureRig.offset(arm)
	_motion.turn(arm - 1, usual.slerp(FigureShoulder.reach(way, -1.0 if i == 0 else 1.0) * usual, share))
	var there: Array[Quaternion] = _reach(i, target, elbow)
	_motion.turn(arm, _bones.get_bone_pose_rotation(arm).slerp(there[0], share))
	_motion.turn(arm + 1, _bones.get_bone_pose_rotation(arm + 1).slerp(there[1], share))
	_motion.turn(arm + 2, _bones.get_bone_pose_rotation(arm + 2).slerp(hand, share))
	if share > 0.3:
		curl(i, closed * share)


## The stick is set down with every second step and stays nearly upright.
func _hold_stick() -> void:
	var m: FigureMotion = _motion
	var beat: float = cos(m.feet.phase)
	var at := Vector3(0.30, 1.04 + 0.04 * maxf(sin(m.feet.phase), 0.0) * m.moving, -0.30 - 0.13 * beat * m.moving)
	_guide(1, at, Vector3(0.7, -1.0, 0.6), 1.0, Quaternion.IDENTITY, 1.55)
	var arm: Quaternion = _shoulder(1) * _bones.get_bone_pose_rotation(FigureRig.ARM_R) * _bones.get_bone_pose_rotation(FigureRig.FOREARM_R)
	m.turn(FigureRig.HAND_R, arm.inverse() * Quaternion(Vector3.RIGHT, PI * 0.5 + 0.16 * beat * m.moving))


func _shoulder(i: int) -> Quaternion:
	return _motion.chest.basis.get_rotation_quaternion() * _bones.get_bone_pose_rotation(_arm(i) - 1)


## Turns of upper arm and forearm that bring the hand to a point (skeleton space).
func _reach(i: int, target: Vector3, elbow: Vector3) -> Array[Quaternion]:
	const A: float = FigureMotion.UPPER_ARM
	const B: float = FigureMotion.FOREARM
	var arm: int = _arm(i)
	var collar: Transform3D = _motion.chest * Transform3D(Basis(_bones.get_bone_pose_rotation(arm - 1)), _bones.get_bone_pose_position(arm - 1))
	var inside: Transform3D = collar.affine_inverse()
	var way: Vector3 = inside * target - FigureRig.offset(arm)
	var pole: Vector3 = inside.basis * elbow
	var far: float = clampf(way.length(), 0.12, (A + B) * 0.999)
	var aim: Vector3 = way.normalized()
	var at_shoulder: float = acos(clampf((A * A + far * far - B * B) / (2.0 * A * far), -1.0, 1.0))
	var at_hand: float = acos(clampf((B * B + far * far - A * A) / (2.0 * B * far), -1.0, 1.0))
	# Bend forward around the arm's own x; the elbow then points along its z.
	var z: Vector3 = (pole - aim * pole.dot(aim)).normalized()
	var y: Vector3 = -aim
	var plane := Quaternion(Basis(y.cross(z), y, z).orthonormalized())
	return [plane * Quaternion(Vector3.RIGHT, -at_shoulder), Quaternion(Vector3.RIGHT, at_shoulder + at_hand)]
