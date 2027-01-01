class_name FigureMelt
extends RefCounted
## Lets trunk and sleeve flow into each other. Both are drawn as round shapes of their own;
## here every point near the seam moves onto one common soft surface around both, and
## takes its direction from there. So neck, shoulder and arm have one outline, and no edge
## runs round the arm. Works out how far a point is from trunk and arm.

## How wide the soft crossing is, metres; it ends between these heights, over the armpit: there sleeve and trunk part when an arm goes up.
const WIDTH: float = 0.085
const LOW := Vector2(1.360, 1.430)
const HIGH: float = 1.52
## What lies inside of the other shape is hidden this deep under the common surface.
const HIDDEN: float = 0.005
## Deeper inside than this nobody sees it: it stays where it is.
const DEEP: float = 0.030
const NEAR: float = 0.002

## Outer direction of the last point().
var normal := Vector3.ZERO

var _trunk: Array[BodySketch.Ring] = []
var _arm: Array[BodySketch.Ring] = []
var _boxy: float
var _piece: int = 0


## trunk: from below to above. arm: the right one, from the shoulder down.
func _init(trunk: Array[BodySketch.Ring], arm: Array[BodySketch.Ring], boxy: float) -> void:
	_trunk = trunk
	_arm = arm
	_boxy = boxy


## The place of a point of the trunk or the sleeve after melting. old: its own direction.
func point(p: Vector3, old: Vector3, of_arm: bool) -> Vector3:
	normal = old
	if p.y < LOW.x or p.y > HIGH or absf(p.x) < 0.03:
		return p
	var flip := Vector3(-1.0 if p.x < 0.0 else 1.0, 1, 1)
	var at: Vector3 = p * flip
	var wide: float = WIDTH * smoothstep(LOW.x, LOW.y, p.y)
	_piece = _nearest(at)
	var a: float = _off_arm(at)
	var t: float = _off_trunk(at)
	var own: float = a if of_arm else t
	var other: float = t if of_arm else a
	var share: float = 1.0 - absf(a - t) / maxf(wide, 0.001)
	if share <= 0.0 or other < -DEEP:
		return p
	# Creases and gear keep their distance.
	var goal: float = own - clampf(-other * 0.25, 0.0, HIDDEN)
	var n := Vector3.ZERO
	for i: int in 3:
		var f: float = _common(at, wide)
		n = Vector3(_common(at + Vector3(NEAR, 0, 0), wide) - f, _common(at + Vector3(0, NEAR, 0), wide) - f, _common(at + Vector3(0, 0, NEAR), wide) - f) / NEAR
		var steep: float = n.length_squared()
		if steep < 0.01:
			return p
		if i < 2:
			at -= n * clampf((f - goal) / steep, -0.02, 0.02)
	normal = old.lerp(n.normalized() * flip, smoothstep(0.0, 0.35, share)).normalized()
	return at * flip


## The place next to p that lies so far off the common surface; `normal` is the way outwards there.
func lift(p: Vector3, off: float) -> Vector3:
	var flip := Vector3(-1.0 if p.x < 0.0 else 1.0, 1, 1)
	var at: Vector3 = p * flip
	var wide: float = maxf(WIDTH * smoothstep(LOW.x, LOW.y, p.y), 0.001)
	for i: int in 4:
		_piece = _nearest(at)
		var f: float = _common(at, wide)
		var n := Vector3(_common(at + Vector3(NEAR, 0, 0), wide) - f, _common(at + Vector3(0, NEAR, 0), wide) - f, _common(at + Vector3(0, 0, NEAR), wide) - f) / NEAR
		if n.length_squared() < 0.01:
			break
		normal = n.normalized() * flip
		at -= n * clampf((f - off) / n.length_squared(), -0.03, 0.03)
	return at * flip


func _common(p: Vector3, wide: float) -> float:
	var a: float = _off_arm(p)
	var t: float = _off_trunk(p)
	var h: float = maxf(wide - absf(a - t), 0.0) / wide
	return minf(a, t) - h * h * wide * 0.25


func _off_trunk(p: Vector3) -> float:
	var i: int = 0
	while i < _trunk.size() - 2 and _trunk[i + 1].at.y < p.y:
		i += 1
	var low: BodySketch.Ring = _trunk[i]
	var high: BodySketch.Ring = _trunk[i + 1]
	var t: float = clampf((p.y - low.at.y) / (high.at.y - low.at.y), 0.0, 1.0)
	var wide: float = lerpf(low.wide, high.wide, t)
	var z: float = p.z - lerpf(low.at.z, high.at.z, t)
	var deep: float = lerpf(low.back, high.back, t) if z > 0.0 else lerpf(low.front, high.front, t)
	var far: float = pow(pow(absf(p.x) / wide, _boxy) + pow(absf(z) / deep, _boxy), 1.0 / _boxy)
	# On the slope of the shoulder the surface is nearer than it is far aside.
	# Without a jump from ring to ring: a jump would show as a dark spot.
	var slope: float = lerpf(_slope(i), _slope(i + 1), t)
	return (far - 1.0) * minf(wide, deep) / sqrt(1.0 + slope * slope * 0.5)


## How much the trunk narrows upwards at this ring, from the pieces below and above it.
func _slope(i: int) -> float:
	var sum: float = 0.0
	for k: int in [maxi(i - 1, 0), mini(i, _trunk.size() - 2)]:
		sum += clampf((_trunk[k].wide - _trunk[k + 1].wide) / (_trunk[k + 1].at.y - _trunk[k].at.y), 0.0, 3.0)
	return sum * 0.5


func _nearest(p: Vector3) -> int:
	var best: int = 0
	var least: float = INF
	for i: int in _arm.size() - 1:
		var way: Vector3 = _arm[i + 1].at - _arm[i].at
		var t: float = clampf((p - _arm[i].at).dot(way) / way.length_squared(), 0.0, 1.0)
		var far: float = p.distance_squared_to(_arm[i].at + way * t)
		if far < least:
			least = far
			best = i
	return best


func _off_arm(p: Vector3) -> float:
	var from: BodySketch.Ring = _arm[_piece]
	var to: BodySketch.Ring = _arm[_piece + 1]
	var way: Vector3 = to.at - from.at
	var t: float = (p - from.at).dot(way) / way.length_squared()
	var over: float = maxf(-t, 0.0) * way.length() if _piece == 0 else 0.0
	t = clampf(t, 0.0, 1.0)
	var beside: Vector3 = p - from.at - way * t
	var wide: float = lerpf(from.wide, to.wide, t)
	var deep: float = lerpf(from.front, to.front, t)
	var far: float = (Vector2(beside.dot(from.turn.x.lerp(to.turn.x, t)) / wide, beside.dot(from.turn.z.lerp(to.turn.z, t)) / deep).length() - 1.0) * minf(wide, deep)
	return far if over <= 0.0 else Vector2(maxf(far, 0.0), over).length() + minf(far, 0.0)
