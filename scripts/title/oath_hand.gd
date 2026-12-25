class_name OathHand
extends RefCounted
## The hand of the oath: thumb, index and middle finger stretched out, ring and
## little finger folded into the palm. The usual hand of a figure closes all four
## fingers together, so here the points of the right hand itself are bent, finger
## by finger, along a line through its middle. Skin, nails and wrist stay as they are.
##
## All places as in the parts of the figure: fingers hang down (-y), the thumb is
## in front (-z), the palm looks at the body (-x). Metres for a figure of 1.80 m.

## A joint: how far below ROOTS, half its length, angle in degrees towards the palm.
class Finger:
	## The middle of the finger as it is: (x, y, z) from the root to the tip.
	var line: PackedVector3Array
	var joints: PackedVector3Array
	## Longer than the resting hand, which is a little bent, and how far aside, degrees.
	var stretch: float
	var aside: float
	## The new middle line, one point every STEP.
	var bent: PackedVector2Array

	func _init(middle: PackedVector3Array, bends: PackedVector3Array, longer: float, splay: float) -> void:
		line = middle
		joints = bends
		stretch = longer
		aside = deg_to_rad(splay)
		var at := Vector2(line[0].x, ROOTS)
		bent = [at]
		for k: int in COUNT:
			var s: float = (k + 0.5) * STEP
			var turned: float = turn(s)
			at -= Vector2(sin(turned), cos(turned)) * STEP * lerpf(1.0, stretch, smoothstep(0.008, 0.020, s))
			bent.append(at)

	func turn(s: float) -> float:
		var whole: float = 0.0
		for joint: Vector3 in joints:
			whole += deg_to_rad(joint.z) * smoothstep(joint.x - joint.y, joint.x + joint.y, s)
		return whole

	func middle_at(y: float) -> Vector3:
		for i: int in line.size() - 1:
			if y >= line[i + 1].y:
				return line[i].lerp(line[i + 1], clampf((line[i].y - y) / (line[i].y - line[i + 1].y), 0.0, 1.0))
		return line[-1]

	func bend(p: Vector3) -> Vector3:
		var s: float = ROOTS - p.y
		if s <= 0.0:
			return p
		var off: float = p.x - middle_at(p.y).x
		var k: float = minf(s / STEP, COUNT - 1.0)
		var on: Vector2 = bent[int(k)].lerp(bent[int(k) + 1], fmod(k, 1.0))
		var turned: float = turn(s)
		var q := Vector3(on.x + cos(turned) * off, on.y - sin(turned) * off, p.z)
		var root := Vector2(KNUCKLES, middle_at(KNUCKLES).z)
		var spread: Vector2 = (Vector2(q.y, q.z) - root).rotated(-aside * smoothstep(0.002, 0.024, s)) + root
		return p.lerp(Vector3(q.x, spread.x, spread.y), smoothstep(0.0, 0.010, s))


## Above this height nothing moves; the knuckles; below CUT the fingers are apart.
const ROOTS: float = 0.826
const KNUCKLES: float = 0.812
const CUT: float = 0.803
const STEP: float = 0.0005
const COUNT: int = 260
## Between two fingers, along z.
const BORDERS: Array[float] = [-0.0073, 0.0135, 0.0334]
const THUMB_ROOT := Vector3(0.203, 0.866, -0.022)
const THUMB_TIP := Vector3(0.172, 0.812, -0.051)
## Where the thumb points, clear of the palm, and how much longer it gets.
const THUMB_WAY := Vector3(-0.12, -0.62, -0.80)
const THUMB_STRETCH: float = 0.12
const CUFF_WIDER: float = 1.16


## Bends the right hand of a fine figure that already stands in the tree. The
## whole hand then hangs on one bone. bigger: so that it can be read from afar.
static func put_on(man: Figure, bigger: float = 1.0) -> void:
	var body: MeshInstance3D = man.get("_body")
	var arrays: Array = body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var stuffs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var hand: Dictionary[int, bool] = {}
	for i: int in points.size():
		if roundi(stuffs[i].x) == BodySketch.Stuff.HAND and bones[i * 4] == FigureRig.HAND_R:
			hand[i] = true
			continue
		# The cuff stays with the arm, else it is wrung when the palm turns.
		for k: int in 4:
			if bones[i * 4 + k] == FigureRig.HAND_R:
				bones[i * 4 + k] = FigureRig.FOREARM_R
		# And it lies over the end of the sleeve all around, not partly in it.
		if roundi(stuffs[i].x) == BodySketch.Stuff.LINEN and points[i].y < 0.92 and points[i].y > 0.86 and points[i].x > 0.17:
			var middle := Vector3(0.2225, points[i].y, 0.0035)
			points[i] = middle + (points[i] - middle) * CUFF_WIDER
	var corners := PackedInt32Array()
	for i: int in range(0, order.size(), 3):
		if hand.has(order[i]):
			corners.append_array([order[i], order[i + 1], order[i + 2]])
	var belongs: Dictionary[Vector3, int] = _apart(points, corners)
	var fingers: Array[Finger] = _fingers()
	var wrist: Vector3 = FigureRig.JOINTS[FigureRig.HAND_R]
	var before: PackedVector3Array = points.duplicate()
	for i: int in hand:
		var p: Vector3 = before[i]
		var q := Vector3.ZERO
		if belongs.has(_key(p)):
			q = fingers[belongs[_key(p)]].bend(p)
		else:
			var past: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0]
			for k: int in 3:
				past[k + 1] = past[k] * smoothstep(BORDERS[k] - 0.0025, BORDERS[k] + 0.0025, p.z)
			for k: int in 4:
				if past[k] > past[k + 1]:
					q += fingers[k].bend(p) * (past[k] - past[k + 1])
		var thumb: float = weights[i * 4 + 3]
		if thumb > 0.0:
			q = _thumb(p, thumb)
		points[i] = wrist + (q - wrist) * lerpf(1.0, bigger, smoothstep(wrist.y + 0.02, wrist.y - 0.02, p.y))
		for k: int in 4:
			weights[i * 4 + k] = 1.0 if k == 0 else 0.0
	_smooth(before, points, normals, corners)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	body.mesh = mesh


## Index, middle, ring and little finger.
static func _fingers() -> Array[Finger]:
	return [
		Finger.new([Vector3(0.2125, 0.826, -0.0200), Vector3(0.2110, 0.812, -0.0190), Vector3(0.2091, 0.800, -0.0184), Vector3(0.2062, 0.788, -0.0192), Vector3(0.2002, 0.776, -0.0200), Vector3(0.1948, 0.764, -0.0203), Vector3(0.1905, 0.752, -0.0207)],
			[], 1.18, -7.0),
		Finger.new([Vector3(0.2150, 0.826, 0.0035), Vector3(0.2135, 0.812, 0.0038), Vector3(0.2115, 0.800, 0.0039), Vector3(0.2076, 0.788, 0.0047), Vector3(0.2034, 0.776, 0.0047), Vector3(0.1975, 0.764, 0.0049), Vector3(0.1932, 0.752, 0.0051), Vector3(0.1915, 0.742, 0.0045)],
			[], 1.14, 5.0),
		Finger.new([Vector3(0.2145, 0.826, 0.0220), Vector3(0.2135, 0.812, 0.0221), Vector3(0.2116, 0.800, 0.0222), Vector3(0.2100, 0.788, 0.0235), Vector3(0.2025, 0.776, 0.0247), Vector3(0.1979, 0.764, 0.0254), Vector3(0.1955, 0.752, 0.0263)],
			[Vector3(0.012, 0.012, 94), Vector3(0.034, 0.0080, 122), Vector3(0.050, 0.007, 72)], 0.86, 2.0),
		Finger.new([Vector3(0.2110, 0.826, 0.0390), Vector3(0.2075, 0.812, 0.0400), Vector3(0.2040, 0.800, 0.0406), Vector3(0.1977, 0.788, 0.0421), Vector3(0.1945, 0.780, 0.0427)],
			[Vector3(0.012, 0.012, 94), Vector3(0.0275, 0.0065, 120), Vector3(0.038, 0.005, 66)], 1.0, 8.0),
	]


static func _thumb(p: Vector3, share: float) -> Vector3:
	var from: Vector3 = (THUMB_TIP - THUMB_ROOT).normalized()
	var to: Vector3 = THUMB_WAY.normalized()
	return THUMB_ROOT + (p - THUMB_ROOT).rotated(from.cross(to).normalized(), from.angle_to(to) * share) * (1.0 + THUMB_STRETCH * share)


static func _key(p: Vector3) -> Vector3:
	return p.snapped(Vector3.ONE * 0.00002)


## Which finger the points below CUT belong to: whatever hangs together there.
static func _apart(points: PackedVector3Array, corners: PackedInt32Array) -> Dictionary[Vector3, int]:
	var next: Dictionary[Vector3, Vector3] = {}
	var root := func(p: Vector3) -> Vector3:
		while next[p] != p:
			p = next[p]
		return p
	for i: int in range(0, corners.size(), 3):
		var three: Array[Vector3] = [_key(points[corners[i]]), _key(points[corners[i + 1]]), _key(points[corners[i + 2]])]
		if three.all(func(p: Vector3) -> bool: return p.y < CUT):
			for p: Vector3 in three:
				if not next.has(p):
					next[p] = p
			next[root.call(three[1])] = root.call(three[0])
			next[root.call(three[2])] = root.call(three[0])
	var groups: Dictionary[Vector3, PackedVector3Array] = {}
	for p: Vector3 in next:
		var one: Vector3 = root.call(p)
		if not groups.has(one):
			groups[one] = PackedVector3Array()
		groups[one].append(p)
	var found: Dictionary[Vector3, int] = {}
	for one: Vector3 in groups:
		var sum: float = 0.0
		for p: Vector3 in groups[one]:
			sum += p.z
		var finger: int = 0
		while finger < 3 and sum / groups[one].size() > BORDERS[finger]:
			finger += 1
		for p: Vector3 in groups[one]:
			found[p] = finger
	return found


## New normals; points on a seam of the paint share theirs.
static func _smooth(before: PackedVector3Array, points: PackedVector3Array, normals: PackedVector3Array, corners: PackedInt32Array) -> void:
	var sums: Dictionary[Vector3, Vector3] = {}
	for i: int in range(0, corners.size(), 3):
		var a: Vector3 = points[corners[i]]
		var across: Vector3 = (points[corners[i + 2]] - a).cross(points[corners[i + 1]] - a)
		for k: int in 3:
			var key: Vector3 = _key(before[corners[i + k]])
			sums[key] = sums.get(key, Vector3.ZERO) + across
	for i: int in corners:
		normals[i] = sums[_key(before[i])].normalized()
