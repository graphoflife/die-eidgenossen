class_name RestPose
extends RefCounted
## How a figure sits: the way down onto a bench, a log or the ground, and what
## it does there. FigureActs calls pose() while FigureMotion.act is "rest".
## The feet stay where the figure stood; hips and back move, so the owner's
## place in the world never lies inside the seat.

## Seconds from one attitude into the next.
const CHANGE: float = 1.3
## Seats lower than this are sat on like the ground.
const LOW: float = 0.24
## Hips of someone standing, over the feet.
const STANDS: float = 0.912
## Thighs and seat are so thick below the hip joint.
const FLESH: float = 0.066
const LEG: float = 0.805

const ATTITUDES: Array[StringName] = [&"calm", &"elbows", &"legs_out", &"warm", &"rub", &"sky", &"stretch", &"doze", &"whittle", &"tell"]


## One attitude as numbers. Left first, then right.
class Attitude:
	var lean: float = 0.0  # of the hips forward, radians
	var curl: float = 0.10  # of the back forward
	var nod: float = 0.0
	var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var tilts := Vector2.ZERO
	var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var elbows: Array[Vector3] = [Vector3(-1, -0.6, 0.6), Vector3(1, -0.6, 0.6)]
	var fingers: Array[Vector3] = [Vector3(0.1, -0.5, -1), Vector3(-0.1, -0.5, -1)]
	var palms: Array[Vector3] = [Vector3(0, -1, 0.3), Vector3(0, -1, 0.3)]
	var closed := Vector2(0.3, 0.3)
	var lids: float = 0.0
	var smile: float = 0.0

	func toward(other: Attitude, t: float) -> Attitude:
		var result := Attitude.new()
		result.lean = lerpf(lean, other.lean, t)
		result.curl = lerpf(curl, other.curl, t)
		result.nod = lerpf(nod, other.nod, t)
		result.tilts = tilts.lerp(other.tilts, t)
		result.closed = closed.lerp(other.closed, t)
		result.lids = lerpf(lids, other.lids, t)
		result.smile = lerpf(smile, other.smile, t)
		for i: int in 2:
			result.ankles[i] = ankles[i].lerp(other.ankles[i], t)
			# A foot that moves is lifted.
			result.ankles[i].y += 0.10 * sin(PI * t) * minf(ankles[i].distance_to(other.ankles[i]) * 4.0, 1.0)
			result.hands[i] = hands[i].lerp(other.hands[i], t)
			result.elbows[i] = elbows[i].lerp(other.elbows[i], t)
			result.fingers[i] = fingers[i].lerp(other.fingers[i], t)
			result.palms[i] = palms[i].lerp(other.palms[i], t)
		return result


## Height of the seat over the feet, and how far behind them the hips rest, metres.
var seat: float = 0.49
var back: float = 0.47
## 0 = standing, 1 = seated.
var down: float = 0.0
## Direction to the fire, radians to the left; for warming hands.
var toward_fire: float = 0.0
var sword_up: float = 0.62
## Added to every attitude: hips forward or back, and the back's bend, radians.
var extra_lean: float = 0.0
var extra_curl: float = 0.0

var _now: StringName = &"calm"
var _from: Attitude
var _share: float = 1.0
var _age: float = 0.0
## What the hands were measured from before the last change.
var _anchors: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func attitude() -> StringName:
	return _now


func change(to: StringName) -> void:
	if to == _now:
		return
	_from = _mixed()
	_now = to
	_share = 0.0
	_age = 0.0


func sits_low() -> bool:
	return seat < LOW


## Where the hips have to be now, over the feet.
func hips_at() -> Vector3:
	var goal := Vector3(0, seat + FLESH, back)
	var far: float = smoothstep(0.0, 0.78, down) * goal.z
	var high: float = lerpf(STANDS, goal.y, smoothstep(0.10, 1.0, down))
	# No leg is longer than it is.
	var most: float = FigureFeet.ANKLE + sqrt(maxf(LEG * LEG - pow(far - _heel_shift(), 2.0), 0.01))
	return Vector3(0, minf(high, most), far)


func _heel_shift() -> float:
	return 0.05 * down if not sits_low() else 0.0


func pose(m: FigureMotion, bones: Skeleton3D, delta: float) -> void:
	_age += delta
	_share = minf(_share + delta / CHANGE, 1.0)
	var it: Attitude = _mixed()
	var bow: float = 0.62 * sin(PI * clampf(down, 0.0, 1.0)) * (1.0 if not sits_low() else 0.8)
	var settled: float = smoothstep(0.55, 1.0, down)
	var breath: float = sin(m.time * lerpf(1.45, 4.6, m.strain))
	var hips := Quaternion(Vector3.UP, 0.02 * sin(m.time * 0.23)) * Quaternion(Vector3.RIGHT, -(bow + it.lean * settled) + 0.006 * sin(m.time * 0.31))
	m.pelvis = Transform3D(Basis(hips), hips_at())
	# The joint of the hips lies a little above the joints of the thighs.
	m.pelvis.origin -= m.pelvis.basis * ((FigureRig.offset(FigureRig.THIGH_L) + FigureRig.offset(FigureRig.THIGH_R)) * 0.5)
	bones.set_bone_pose_position(FigureRig.HIPS, m.pelvis.origin)
	m.turn(FigureRig.HIPS, hips)
	var look: Vector3 = m._look.value
	var spine := Quaternion(Vector3.UP, look.x * 0.10) * Quaternion(Vector3.RIGHT, -it.curl * settled * 0.5 - bow * 0.15)
	var ribs := Quaternion(Vector3.UP, look.x * 0.14) * Quaternion(Vector3.RIGHT, -it.curl * settled * 0.5 + FigureMotion.CHEST_OUT + breath * lerpf(0.009, 0.028, m.strain))
	m.turn(FigureRig.SPINE, spine)
	m.turn(FigureRig.CHEST, ribs)
	m.chest = m.pelvis * Transform3D(Basis(spine), FigureRig.offset(FigureRig.SPINE)) * Transform3D(Basis(ribs), bones.get_bone_pose_position(FigureRig.CHEST))
	# The head stays level and looks where it is told.
	var wanted := Quaternion(Vector3.UP, look.x) * Quaternion(Vector3.RIGHT, look.y * 0.8 + it.nod * settled - bow * 0.35)
	var local: Quaternion = (hips * spine * ribs).inverse() * wanted
	var neck: Quaternion = Quaternion.IDENTITY.slerp(local, 0.45)
	m.set_head(neck, neck.inverse() * local)
	m.blink = maxf(m.blink, it.lids * settled)
	m.smile = maxf(m.smile, it.smile * settled)
	for bone: int in [FigureRig.COLLAR_L, FigureRig.COLLAR_R]:
		m.turn(bone, Quaternion(Vector3.BACK, (1.0 if bone == FigureRig.COLLAR_R else -1.0) * (0.10 * m.cold + 0.012 * breath)))
	_place_legs(m, it, settled)
	_place_arms(m, bones, it, settled)


func _place_legs(m: FigureMotion, it: Attitude, settled: float) -> void:
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var stood := Vector3(side * 0.110, FigureFeet.ANKLE, 0.02 * side)
		var ankle: Vector3 = stood.lerp(it.ankles[i], settled)
		ankle.y += 0.05 * sin(PI * settled) * minf(stood.distance_to(it.ankles[i]) * 3.0, 1.0)
		if m.feet.ground.is_valid():
			var world: Vector3 = m.feet.place * Vector3(ankle.x, 0.0, ankle.z)
			world.y = m.feet.ground.call(world)
			ankle.y += clampf((m.feet.inside * world).y, -0.25, 0.25)
		m.feet.feet[i].ankle = ankle
		m.place_leg(i, m.pelvis.basis.transposed(), ankle, it.tilts[i] * settled, -side * 0.18, 0.0)


func _place_arms(m: FigureMotion, bones: Skeleton3D, it: Attitude, settled: float) -> void:
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# On the way the hands slide over the thighs and bear the weight.
		var knee: Vector3 = _knee(m, bones, i)
		var hanging: Vector3 = m.chest * Vector3(side * 0.25, -0.46, -0.06)
		var on_thigh: Vector3 = m.pelvis.origin.lerp(knee, 0.72) + Vector3(side * 0.03, 0.085, 0.0)
		var goal: Vector3 = hanging.lerp(on_thigh, smoothstep(0.05, 0.45, down))
		var elbow: Vector3 = Vector3(side, -0.6, 0.7).lerp(it.elbows[i], settled)
		m.hands().guide(i, goal.lerp(_hand(m, it, knee, i), settled), elbow, 1.0, lerpf(0.35, it.closed[i], settled))
		if m.grip_weight[i] < 0.5:
			_point(m, bones, i, it.fingers[i], it.palms[i], smoothstep(0.1, 0.6, down))


## Some hands go with the knees, some with the chest, some lie on the seat.
func _hand(m: FigureMotion, it: Attitude, knee: Vector3, i: int) -> Vector3:
	var anchor: Vector3 = _anchor_of(_now, m, knee)
	if _share >= 1.0 or _from == null:
		_anchors[i] = anchor
	else:
		anchor = _anchors[i].lerp(anchor, smoothstep(0.0, 1.0, _share))
	return it.hands[i] + anchor


func _anchor_of(what: StringName, m: FigureMotion, knee: Vector3) -> Vector3:
	match what:
		&"calm", &"elbows", &"doze":
			return knee
		&"warm", &"rub", &"stretch", &"whittle", &"tell":
			return m.chest.origin
	return Vector3(0, seat, back)


func _knee(m: FigureMotion, bones: Skeleton3D, i: int) -> Vector3:
	var thigh: int = FigureRig.THIGH_L if i == 0 else FigureRig.THIGH_R
	return m.pelvis * (FigureRig.offset(thigh) + bones.get_bone_pose_rotation(thigh) * FigureRig.offset(thigh + 1))


## Turns a hand so that its fingers point one way and its palm another.
func _point(m: FigureMotion, bones: Skeleton3D, i: int, fingers: Vector3, palm: Vector3, share: float) -> void:
	var arm: int = FigureRig.ARM_L if i == 0 else FigureRig.ARM_R
	var y: Vector3 = -fingers.normalized()
	var x: Vector3 = palm * (1.0 if i == 0 else -1.0)
	x = (x - y * x.dot(y)).normalized()
	var fore: Quaternion = Quaternion(m.chest.basis) * bones.get_bone_pose_rotation(arm - 1) * bones.get_bone_pose_rotation(arm) * bones.get_bone_pose_rotation(arm + 1)
	m.turn(arm + 2, bones.get_bone_pose_rotation(arm + 2).slerp(fore.inverse() * Quaternion(Basis(x, y, x.cross(y))), share))


func _mixed() -> Attitude:
	var goal: Attitude = _attitude(_now)
	goal.lean += extra_lean
	goal.curl += extra_curl
	return goal if _share >= 1.0 or _from == null else _from.toward(goal, smoothstep(0.0, 1.0, _share))


# --- The attitudes -------------------------------------------------------------

func _attitude(what: StringName) -> Attitude:
	var a := Attitude.new()
	var low: float = smoothstep(0.44, LOW, seat)
	_usual_legs(a, low)
	var t: float = _age
	match what:
		&"calm":
			a.hands = [Vector3(0.02, 0.075, 0.10), Vector3(-0.02, 0.075, 0.12)]
			a.lean = lerpf(0.03, -0.12, low)
			a.curl = lerpf(0.12, 0.42, low)
		&"elbows":
			a.lean = lerpf(0.48, 0.10, low)
			a.curl = lerpf(0.38, 0.62, low)
			a.hands = [Vector3(0.105, 0.02, -0.10), Vector3(-0.105, 0.005, -0.12)]
			a.elbows = [Vector3(-1.0, -0.9, 0.5), Vector3(1.0, -0.9, 0.5)]
			a.fingers = [Vector3(0.6, -0.7, -0.5), Vector3(-0.6, -0.75, -0.5)]
			a.palms = [Vector3(0.7, 0.1, 0.5), Vector3(-0.7, 0.1, 0.5)]
			a.closed = Vector2(0.7, 0.7)
		&"legs_out":
			a.lean = -0.20
			a.curl = lerpf(0.10, 0.24, low)
			a.ankles = [Vector3(-0.055, FigureFeet.ANKLE - 0.015, back - 0.77), Vector3(0.050, FigureFeet.ANKLE + 0.070, back - 0.76)]
			a.tilts = Vector2(0.35, 0.45)
			a.hands = [Vector3(-0.27, 0.02, 0.13), Vector3(0.27, 0.02, 0.13)]
			_lean_on_hands(a)
		&"sky":
			a.lean = -0.26
			a.curl = -0.04
			a.nod = 0.42 + 0.05 * sin(t * 0.5)
			a.smile = 0.3
			a.hands = [Vector3(-0.29, 0.02, 0.20), Vector3(0.29, 0.02, 0.20)]
			_lean_on_hands(a)
		&"warm":
			var side := Vector3(-sin(toward_fire), 0, -cos(toward_fire))
			a.lean = lerpf(0.22, 0.0, low)
			a.curl = lerpf(0.26, 0.50, low)
			a.nod = -0.12
			for i: int in 2:
				var out: float = -1.0 if i == 0 else 1.0
				a.hands[i] = side * (0.40 + 0.015 * sin(t * 0.9 + i)) + Vector3(out * 0.10, -0.10 + 0.012 * sin(t * 1.3 + i * 2.0), 0)
				a.fingers[i] = (side * 0.75 + Vector3(out * 0.12, 0.75, 0)).lerp(side + Vector3(0, 0.1, 0), 0.5 + 0.5 * sin(t * 0.55))
				a.palms[i] = (side - Vector3(0, 0.55, 0)).lerp(Vector3(0, -1, 0) + side * 0.2, 0.5 + 0.5 * sin(t * 0.55))
			a.closed = Vector2(0.10, 0.10)
		&"rub":
			a.lean = lerpf(0.20, 0.0, low)
			a.curl = lerpf(0.26, 0.50, low)
			a.nod = -0.25
			for i: int in 2:
				var out: float = -1.0 if i == 0 else 1.0
				a.hands[i] = Vector3(out * 0.022, -0.10 + out * 0.026 * sin(t * 10.0), -0.31)
				a.fingers[i] = Vector3(-out * 0.05, 0.55, -0.8)
				a.palms[i] = Vector3(-out, 0, 0)
				a.elbows[i] = Vector3(out, -0.8, 0.2)
			a.closed = Vector2(0.05, 0.05)
		&"stretch":
			var up: float = smoothstep(0.0, 1.6, t) * smoothstep(4.6, 3.2, t)
			a.lean = -0.14 * up
			a.curl = lerpf(0.12, 0.30, low) - 0.30 * up
			a.nod = 0.30 * up
			a.lids = 0.9 * up
			for i: int in 2:
				var out: float = -1.0 if i == 0 else 1.0
				a.hands[i] = Vector3(out * 0.16, -0.26, -0.24).lerp(Vector3(out * lerpf(0.20, 0.34, up), 0.66, 0.02), up)
				a.elbows[i] = Vector3(out, lerpf(-0.8, 0.1, up), 0.3)
				a.fingers[i] = Vector3(-out * 0.5, lerpf(-0.2, 1.0, up), lerpf(-1.0, 0.2, up))
				a.palms[i] = Vector3(-out * 0.6, lerpf(-1.0, 0.2, up), -0.6)
			a.closed = Vector2.ONE * lerpf(0.4, 0.9, up)
		&"doze":
			a.lean = lerpf(0.05, -0.14, low)
			a.curl = 0.40 + 0.02 * sin(t * 0.9)
			a.nod = -0.42 + 0.04 * sin(t * 0.9)
			a.lids = smoothstep(1.0, 4.0, t)
			a.hands = [Vector3(0.075, 0.06, 0.16), Vector3(-0.085, 0.075, 0.18)]
			a.fingers = [Vector3(0.7, -0.2, -0.7), Vector3(-0.7, -0.2, -0.7)]
		&"whittle":
			a.lean = lerpf(0.24, 0.0, low)
			a.curl = lerpf(0.30, 0.52, low)
			a.nod = -0.42
			a.hands = [Vector3(-0.06, -0.22, -0.30), Vector3(0.09, -0.20, -0.32)]
		&"tell":
			a.lean = lerpf(0.10, -0.06, low)
			a.curl = lerpf(0.14, 0.40, low)
			for i: int in 2:
				var out: float = -1.0 if i == 0 else 1.0
				var wave: float = maxf(sin(t * 1.15 + out * 1.9) * 0.7 + 0.3 * sin(t * 0.43), 0.0)
				a.hands[i] = Vector3(out * (0.15 + 0.08 * wave), -0.26 + 0.20 * wave, -0.30 - 0.05 * wave)
				a.fingers[i] = Vector3(-out * 0.35, 0.2 * wave - 0.2, -1.0)
				a.palms[i] = Vector3(-out * 0.6, wave - 0.6, 0.1)
	return a


func _usual_legs(a: Attitude, low: float) -> void:
	if sits_low():
		# On the ground: one knee up, the other leg lies stretched.
		a.ankles = [Vector3(-0.135, FigureFeet.ANKLE, back - 0.44), Vector3(0.150, FigureFeet.ANKLE + 0.01, back - 0.74)]
		a.tilts = Vector2(0.0, 0.40)
		return
	var ahead: float = lerpf(0.045, -0.10, low)
	a.ankles = [Vector3(-0.135, FigureFeet.ANKLE, ahead), Vector3(0.150, FigureFeet.ANKLE, ahead - 0.07)]


static func _lean_on_hands(a: Attitude) -> void:
	a.elbows = [Vector3(-0.6, 0.1, 1.0), Vector3(0.6, 0.1, 1.0)]
	a.fingers = [Vector3(-0.75, -0.35, 0.5), Vector3(0.75, -0.35, 0.5)]
	a.palms = [Vector3(0, -1, 0), Vector3(0, -1, 0)]
	a.closed = Vector2(0.05, 0.05)
