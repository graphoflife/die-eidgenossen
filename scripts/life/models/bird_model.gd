class_name BirdModel
extends RefCounted
## Turns a BirdPlan into meshes. The wing is built feather by feather, once
## spread and once folded on the flank; the shader moves between the two.

const UNIT: float = 0.01
## Pieces along the lower edge of the folded wing.
const BED: int = 24

var _plan: BirdPlan
var _sketch: AnimalSketch
var _skin: BodySkin
var _far: bool
var _wing_bed: BodySkin
var _bed := PackedVector2Array()
## Backwards along the body, and up from its back.
var _back: Vector3
var _up: Vector3


static func make(plan: BirdPlan) -> AnimalModel:
	var model := AnimalModel.new()
	model.near = BirdModel.new()._build(plan, false)
	model.far = BirdModel.new()._build(plan, true)
	model.rig = _rig(plan)
	return model


static func _rig(plan: BirdPlan) -> Dictionary:
	var skin := BodySkin.new()
	skin.rings = plan.rings
	var neck: Vector3 = skin.middle(plan.neck_ring)
	var skull: Vector3 = skin.middle(plan.skull_ring)
	var legs := PackedVector2Array()
	for joint: Vector3 in [plan.hip, plan.knee, plan.heel, plan.foot]:
		legs.append(Vector2(joint.y, joint.z) * UNIT)
	var rig: Dictionary = {
		&"winged": true, &"hip_pivot": legs[0], &"neck_joint": Vector2(neck.y, neck.z), &"skull_joint": Vector2(skull.y, skull.z), &"neck_bends": plan.neck_bends,
		&"front_leg": legs, &"hind_leg": legs, &"air_front": plan.air_foot * UNIT, &"air_hind": plan.air_foot * UNIT, &"air_toes": plan.air_toes,
		&"shoulder": plan.shoulder * UNIT, &"wing_length": (plan.arm + plan.hand) * UNIT, &"wing_rise": plan.rise,
		&"posture": plan.posture, &"tail_joint": Vector2(plan.tail_at.y, plan.tail_at.x) * UNIT, &"tail_fan": plan.tail_fan, &"stride_walk": plan.stride * UNIT, &"stride_run": plan.stride * UNIT * 1.7,
		&"stance_run": 0.45, &"order_run": Vector4(0.0, 0.5, 0.0, 0.5),
	}
	rig.merge(plan.look, true)
	var tip: Array = plan.bill_above[-1]
	var root: Array = plan.rings[-1]
	# Swimmers lie in the water up to here.
	var belly: float = INF
	for ring: Array in plan.rings:
		belly = minf(belly, ring[1] - ring[2])
	rig[&"belly"] = belly * UNIT
	rig[&"reach_down"] = AnimalModel.find_reach_down(rig, Vector2(root[1] + tip[1], root[0] - tip[0]) * UNIT, 0.6, 1.45, 1.15)
	return rig


func _build(plan: BirdPlan, far: bool) -> ArrayMesh:
	_plan = plan
	_far = far
	_sketch = AnimalSketch.new()
	_back = Vector3(0, -sin(plan.posture), cos(plan.posture))
	_up = Vector3(0, cos(plan.posture), sin(plan.posture))
	_skin = BodySkin.new()
	_skin.rings = plan.rings
	_skin.feathers = plan.feathers
	_skin.feather_body = plan.feather_body
	_skin.feather_head = plan.feather_head
	_skin.draw(_sketch, 1 if far else 4, 10 if far else 24, plan.coat)
	_make_bed()
	_draw_bill()
	_draw_eyes()
	for side: float in [-1.0, 1.0]:
		_draw_leg(side)
		_draw_wing(side)
	if plan.tail_upright:
		_draw_upright_tail()
	else:
		_draw_tail()
	if plan.extras.is_valid():
		plan.extras.call(_sketch, _skin, far)
	return _sketch.commit()


# --- Head ------------------------------------------------------------------------

func _draw_bill() -> void:
	var root: Vector3 = _skin.middle(_plan.rings.size() - 1.0)
	for pieces: Array in [_plan.bill_above, _plan.bill_below]:
		if pieces.is_empty():
			continue
		var points := PackedVector3Array()
		var wide := PackedFloat32Array()
		var high := PackedFloat32Array()
		var shares := PackedFloat32Array()
		for piece: Array in pieces:
			points.append(root + Vector3(0, piece[1], -piece[0]) * UNIT)
			wide.append(piece[2] * UNIT)
			high.append(piece[3] * UNIT)
			shares.append(2.0)
		_sketch.tube(points, wide, AnimalSketch.SPINE, shares, func(corner: AnimalSketch.SkinPoint, along: float, _angle: float) -> void:
			corner.base = _plan.bill_color.lerp(_plan.bill_tip, smoothstep(0.45, 1.0, along))
			corner.kind = AnimalSketch.HORN
			corner.gloss = 0.55, 5 if _far else 10, 1 if _far else 3, high)


func _draw_eyes() -> void:
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = _skin.point(_plan.eye_ring, _plan.eye_angle * side)
		var out := Vector3(side, 0.12, -0.34).normalized()
		_sketch.eye(at - out * _plan.eye_size * UNIT * 0.42, _plan.eye_size * UNIT, out, 2.0, _plan.iris, _plan.pupil, 0.0, 4 if _far else 9, 6 if _far else 14)


# --- Legs ------------------------------------------------------------------------

func _draw_leg(side: float) -> void:
	var p: BirdPlan = _plan
	var mirror := Vector3(side, 1, 1) * UNIT
	var part: int = AnimalSketch.HIND_LEG
	var sides: int = 5 if _far else 9
	# Feathered thigh down to just above the heel.
	var above_heel: Vector3 = p.knee.lerp(p.heel, 0.9)
	_sketch.tube(PackedVector3Array([p.hip * mirror, p.knee * mirror, p.knee.lerp(p.heel, 0.55) * mirror, above_heel * mirror]),
			PackedFloat32Array([p.thigh * UNIT, p.thigh * 1.05 * UNIT, p.thigh * 0.62 * UNIT, p.shank * 1.25 * UNIT]), part, PackedFloat32Array([0.0, 1.0, 1.55, 1.9]),
			func(corner: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
				corner.base = p.trousers
				corner.second = p.trousers * 1.3
				corner.amount = 0.3
				corner.kind = AnimalSketch.FUR
				corner.gloss = 0.08, sides, 1 if _far else 3)
	if p.boots:
		_sketch.tube(PackedVector3Array([p.knee.lerp(p.heel, 0.7) * mirror, p.heel * mirror, p.heel.lerp(p.foot, 0.55) * mirror, p.heel.lerp(p.foot, 0.93) * mirror]),
				PackedFloat32Array([p.shank * 2.3 * UNIT, p.shank * 2.1 * UNIT, p.shank * 1.75 * UNIT, p.shank * 1.35 * UNIT]), part, PackedFloat32Array([1.7, 2.0, 2.5, 2.9]),
				func(corner: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
					corner.base = p.trousers * 1.5
					corner.second = p.trousers
					corner.amount = 0.4
					corner.kind = AnimalSketch.FUR
					corner.gloss = 0.08, sides, 1 if _far else 3)
	var scaly := func(corner: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
		# The shader tells left from right by the side of the middle.
		corner.at.x = side * maxf(corner.at.x * side, 0.0002)
		corner.base = p.leg_color
		corner.second = p.leg_color * 0.55
		corner.amount = 0.5
		corner.kind = AnimalSketch.SCALY_LEG
		corner.size = p.shank * 0.9 * UNIT
		corner.gloss = 0.35
	_sketch.tube(PackedVector3Array([p.knee.lerp(p.heel, 0.8) * mirror, p.heel * mirror, p.heel.lerp(p.foot, 0.5) * mirror, p.foot * mirror]),
			PackedFloat32Array([p.shank * 0.95 * UNIT, p.shank * 1.3 * UNIT, p.shank * 0.85 * UNIT, p.shank * 1.15 * UNIT]), part, PackedFloat32Array([1.8, 2.0, 2.5, 3.0]), scaly, sides, 1 if _far else 3)
	var tips := PackedVector3Array()
	for angle: float in [-0.55, 0.0, 0.5, PI - 0.15]:
		var long: float = p.toe * (1.0 if angle != 0.0 else 1.15) * (0.6 if angle > 2.0 else 1.0) * (0.55 if p.webbed and angle > 2.0 else 1.0)
		var way: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, -angle * side)
		var knuckle: Vector3 = p.foot * mirror + (way * long * 0.45 + Vector3.UP * p.shank * 0.35) * UNIT
		var tip: Vector3 = p.foot * mirror + (way * long - Vector3.UP * (p.foot.y - p.shank * 0.45)) * UNIT
		tips.append(tip)
		_sketch.tube(PackedVector3Array([p.foot * mirror, knuckle, tip]), PackedFloat32Array([p.shank * 0.85 * UNIT, p.shank * 0.72 * UNIT, p.shank * 0.5 * UNIT]), part,
				PackedFloat32Array([3.2, 3.5, 4.0]), scaly, 3 if _far else 7, 1 if _far else 2)
		if not _far:
			_sketch.tube(PackedVector3Array([tip, tip + (way * p.shank * 1.6 + Vector3.UP * p.shank * 0.1) * UNIT, tip + (way * p.shank * 2.6 - Vector3.UP * p.shank * 0.35) * UNIT]),
					PackedFloat32Array([p.shank * 0.42 * UNIT, p.shank * 0.3 * UNIT, p.shank * 0.06 * UNIT]), part, PackedFloat32Array([4.0, 4.0, 4.0]),
					func(corner: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
						corner.at.x = side * maxf(corner.at.x * side, 0.0002)
						corner.base = p.claw_color
						corner.kind = AnimalSketch.HORN
						corner.gloss = 0.5, 5, 1)
	if p.webbed:
		for pair: Vector2i in [Vector2i(0, 1), Vector2i(1, 2)]:
			_sketch.sheet(4, 4, false, func(corner: AnimalSketch.SkinPoint, row: int, column: int) -> void:
				var along: float = row / 3.0
				var across: float = column / 3.0
				var end: Vector3 = tips[pair.x].lerp(tips[pair.y], across)
				# The web hangs in a bow between the toes.
				corner.at = (p.foot * mirror).lerp(end, along * (1.0 - 0.22 * sin(PI * across))) - Vector3.UP * p.shank * 0.2 * UNIT
				corner.at.x = side * maxf(corner.at.x * side, 0.0002)
				corner.part = part
				corner.share = 3.2 + along * 0.8
				corner.base = p.leg_color * 0.85
				corner.second = p.leg_color * 0.5
				corner.amount = 0.3
				corner.kind = AnimalSketch.WET_SKIN
				corner.uv = Vector2(across, along) * 0.02
				corner.gloss = 0.4
				corner.thin = 0.4, Vector3.UP)


# --- Wing ------------------------------------------------------------------------

## Point of the spread wing: outwards, backwards from the shoulder, and up.
func _spread(side: float, out: float, back: float, up: float) -> Vector3:
	var p: Vector3 = _plan.shoulder * Vector3(side, 1, 1) + Vector3(side * out, 0, 0) + _back * back + _up * up
	return p * UNIT


## Front edge of the spread wing there, measured backwards from the shoulder.
func _front_edge(out: float) -> float:
	var p: BirdPlan = _plan
	if out < p.arm:
		return -p.wrist_forward * smoothstep(0.0, 1.0, out / p.arm) - p.chord * 0.10
	var t: float = (out - p.arm) / p.hand
	return -p.chord * 0.10 - p.wrist_forward * cos(t * 1.7) + p.hand * sin(p.tip_angle) * 0.62 * t * t


## Point on the folded wing. a: 0 = bend to 1 = tip, b: 0 = lower edge to 1 = upper.
## It lies on the body like a cloth; behind the body it lies over the tail.
func _flank(side: float, a: float, b: float, off: float) -> Vector3:
	var p: BirdPlan = _plan
	var place: float = clampf(a, 0.0, 1.0) * BED
	var i: int = mini(int(place), BED - 1)
	var bed: Vector2 = _bed[i].lerp(_bed[i + 1], place - i)
	var angle: float = lerpf(bed.y, p.wing_top, b)
	var at: Vector3 = _wing_bed.point(bed.x, angle * side)
	var out: Vector3 = (at - _wing_bed.middle(bed.x)).normalized()
	return at + (out * off * p.wing_high + _back * minf(a, 0.0) * (p.tip_at - p.wrist_at).length()) * UNIT


## Finds the lower edge of the folded wing on the body once: ring position and angle.
func _make_bed() -> void:
	var p: BirdPlan = _plan
	_wing_bed = BodySkin.new()
	_wing_bed.rings = p.rings.duplicate(true)
	var last: Array = _wing_bed.rings[0]
	last[2] = maxf(last[2], p.tail_wide * 0.5)
	last[3] = maxf(last[3], p.tips_apart)
	_wing_bed.rings.push_front([p.tip_at.x + p.chord * 0.1, p.tip_at.y, p.tail_wide * 0.25, p.tips_apart, 0.0])
	_bed.clear()
	var at: float = p.rings.size() * 0.6
	for i: int in BED + 1:
		var spot: Vector2 = p.wrist_at.lerp(p.tip_at, float(i) / BED)
		var place := Vector3(0, spot.y, spot.x) * UNIT
		# Slide backwards until the slice through the body holds the place.
		while at > 0.0:
			var axis: Vector3 = _wing_bed.middle(maxf(at - 0.02, 0.0)) - _wing_bed.middle(at)
			if (place - _wing_bed.middle(at)).dot(axis) <= 0.0:
				break
			at -= 0.02
		var top: Vector3 = _wing_bed.point(at, 0.0)
		var low: Vector3 = _wing_bed.point(at, PI)
		var high: float = (place - (top + low) * 0.5).dot((top - low).normalized()) / ((top - low).length() * 0.5)
		_bed.append(Vector2(at, acos(clampf(high, -0.75, 0.6))))


func _draw_wing(side: float) -> void:
	var p: BirdPlan = _plan
	var secondaries: int = 4 if _far else p.secondaries
	var primaries: int = 4 if _far else p.primaries
	for j: int in secondaries:
		var u: float = (j + 0.5) / secondaries
		var out: float = lerpf(-0.1, 1.0, u) * p.arm
		var root := Vector2(out, _front_edge(maxf(out, 0.0)) + p.chord * 0.30)
		var tip := Vector2(out + p.arm * lerpf(-0.05, 0.10, u), _front_edge(maxf(out, 0.0)) + p.chord * lerpf(0.94, 1.0, u))
		_quill(side, root, tip, p.arm / secondaries * 0.95, 0.03 * (1.0 - u) * p.chord * 0.4,
				Vector2(0.22, lerpf(0.94, 0.20, u)), Vector2(lerpf(0.98, 0.64, smoothstep(0.0, 0.85, u)), lerpf(0.76, 0.20, u)), lerpf(0.21, 0.14, u) * 9.0 / secondaries, 0.110 - 0.050 * u, false, u)
	for i: int in primaries:
		var u: float = float(i) / (primaries - 1)
		var out: float = p.arm + p.hand * 0.30 * u
		var root := Vector2(out, _front_edge(out) + p.chord * lerpf(0.30, 0.05, u))
		var angle: float = lerpf(PI * 0.46, p.tip_angle, pow(u, 0.85))
		var long: float = lerpf(p.chord * 0.74, p.hand * 0.72, smoothstep(0.0, 0.85, u)) * (1.0 - p.tip_round * smoothstep(0.7, 1.0, u) * 2.0)
		var tip: Vector2 = root + Vector2(cos(angle), sin(angle)) * long
		var wide: float = lerpf(p.arm / p.secondaries, p.chord * 0.105, u) * (1.0 - 0.45 * p.fingers * u) * (1.6 if _far else 1.0)
		_quill(side, root, tip, wide, -0.012 * u * p.chord,
				Vector2(0.30, lerpf(0.24, 0.05, u)), Vector2(lerpf(0.74, 1.0, pow(u, 0.8)), lerpf(0.34, 0.22, u)), lerpf(0.12, 0.07, u) * 9.0 / primaries, 0.050 - 0.03 * u, true, u)
	_draw_coverts(side)


## One feather from root to tip, spread (outwards, backwards) and folded (a, b).
func _quill(side: float, root: Vector2, tip: Vector2, wide: float, up: float, folded_root: Vector2, folded_tip: Vector2, folded_wide: float, off: float, primary: bool, u: float) -> void:
	var stations: Array = [0.0, 0.5, 1.0] if _far else [0.0, 0.3, 0.6, 0.84, 0.95, 1.0]
	var across := Vector2(-(tip - root).y, (tip - root).x).normalized()
	_sketch.sheet(stations.size(), 2 if _far else 3, false, func(corner: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var t: float = stations[row]
		var s: float = column * 2.0 - 1.0 if _far else column - 1.0
		# Slim at the root, round at the tip.
		var shape: float = lerpf(0.55, 1.0, smoothstep(0.0, 0.5, t)) * sqrt(maxf(1.0 - pow(t, 7.0) * 0.93, 0.0))
		if _plan.fingers > 0.0 and primary:
			shape *= 1.0 - 0.35 * _plan.fingers * smoothstep(0.45, 0.7, t) * u
		var place: Vector2 = root.lerp(tip, t) + across * s * wide * shape
		corner.at = _spread(side, place.x, place.y, up - 0.05 * _plan.chord * t * t - absf(s) * wide * 0.10)
		var flat: Vector2 = folded_root.lerp(folded_tip, t)
		corner.folded = _flank(side, flat.x, flat.y - s * folded_wide * shape * 0.62, off - absf(s) * 0.006)
		corner.uv = Vector2(s, t)
		corner.part = AnimalSketch.WING
		corner.share = u
		corner.size = wide * UNIT
		corner.kind = AnimalSketch.QUILL
		corner.amount = 0.0
		corner.gloss = 0.3
		corner.sheen = 0.0
		corner.thin = 0.75
		_plan.quills.call(corner, primary, u, t, s), _up, Vector3(side, 0.25, 0))


## The rows of small feathers over the roots of the big ones.
func _draw_coverts(side: float) -> void:
	var p: BirdPlan = _plan
	var rows: int = 5 if _far else 15
	var columns: int = 4 if _far else 10
	_sketch.sheet(rows, columns, false, func(corner: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var o: float = float(row) / (rows - 1)
		var c: float = float(column) / (columns - 1)
		var out: float = lerpf(-0.12 * p.arm, p.arm + p.hand * 0.42, o)
		var deep: float = p.chord * lerpf(0.56, 0.16, smoothstep(0.62, 1.0, o))
		var ripple: float = 0.03 * sin(o * p.secondaries * TAU) if c == 1.0 and not _far else 0.0
		corner.at = _spread(side, out, _front_edge(maxf(out, 0.0)) + deep * (c + ripple), p.chord * (0.055 * sin(PI * minf(c * 0.8 + 0.2, 1.0)) + 0.012 - 0.02 * c))
		var b: float = lerpf(1.0, 0.03, smoothstep(0.0, 0.95, o))
		var bow: float = 0.10 * pow(absf(b * 2.0 - 1.0), 2.2)
		var end: float = lerpf(0.50, 0.40, o) + ripple * 0.4
		corner.folded = _flank(side, lerpf(bow - 0.02, end, c), b * (1.0 - 0.12 * c), 0.02 + 0.075 * sin(PI * (0.12 + 0.80 * c)) * sin(PI * clampf(b, 0.08, 0.92)))
		# Small feathers in front, big ones behind.
		corner.uv = Vector2(o * p.secondaries * 1.35, pow(c, 0.72) * 3.2)
		corner.part = AnimalSketch.WING
		corner.share = o
		corner.size = p.chord * 0.16 * UNIT
		corner.kind = AnimalSketch.EDGED
		corner.amount = 0.0
		corner.gloss = 0.2
		corner.sheen = 0.0
		corner.thin = 0.35
		p.coverts.call(corner, o, c), _up, Vector3(side, 0.25, 0))


# --- Tail ------------------------------------------------------------------------

func _draw_tail() -> void:
	var p: BirdPlan = _plan
	var pairs: int = 2 if _far else p.tail_pairs
	var root := Vector3(0, p.tail_at.y, p.tail_at.x)
	var back: Vector3 = _back.rotated(Vector3.RIGHT, -p.tail_lift)
	var up: Vector3 = _up.rotated(Vector3.RIGHT, -p.tail_lift)
	var place := func(x: float, along: float, high: float) -> Vector3: return (root + Vector3.RIGHT * x + back * along + up * high) * UNIT
	var stations: Array = [0.0, 0.6, 1.0] if _far else [0.0, 0.3, 0.6, 0.85, 0.96, 1.0]
	for k: int in range(pairs - 1, -1, -1):
		for side: float in [-1.0, 1.0]:
			var u: float = float(k) / maxi(pairs - 1, 1)
			var long: float = p.tail_length * (1.0 + p.tail_fork * pow(u, 1.6))
			var number: float = side * (k + 0.35) * (float(p.tail_pairs) / pairs)
			_sketch.sheet(stations.size(), 3, false, func(corner: AnimalSketch.SkinPoint, row: int, column: int) -> void:
				var t: float = stations[row]
				var s: float = column - 1.0
				var shape: float = lerpf(0.5, 1.0, smoothstep(0.0, 0.5, t)) * sqrt(maxf(1.0 - pow(t, 8.0) * 0.92, 0.0)) * (1.0 - 0.75 * maxf(p.tail_fork - 0.5, 0.0) * u * smoothstep(0.3, 0.9, t))
				var wide: float = s * p.tail_wide * 0.5 * shape * (2.2 if _far else 1.0)
				for open: int in 2:
					var angle: float = number * (p.tail_open if open == 0 else p.tail_closed)
					var x: float = sin(angle) * long * t + cos(angle) * wide + number * 0.05 * p.tail_wide
					var spot: Vector3 = place.call(x, cos(angle) * long * t - sin(angle) * wide, -absf(number) * 0.03 * p.tail_wide - absf(s) * 0.03 * p.tail_wide - 0.02 * long * t * t)
					if open == 0:
						corner.at = spot
					else:
						corner.folded = spot
				corner.uv = Vector2(s, t)
				corner.part = AnimalSketch.TAIL
				corner.share = t
				corner.size = p.tail_wide * 0.5 * UNIT
				corner.kind = AnimalSketch.QUILL
				corner.amount = 0.0
				corner.gloss = 0.3
				corner.sheen = 0.0
				corner.thin = 0.7
				p.tail.call(corner, u, t, s), up)


## Hens carry the tail like a tent on edge.
func _draw_upright_tail() -> void:
	var p: BirdPlan = _plan
	var many: int = 4 if _far else 8
	var root := Vector3(0, p.tail_at.y, p.tail_at.x)
	var sickles: int = 5 if p.sickles > 0.0 else 0
	for side: float in [-1.0, 1.0]:
		for k: int in many + sickles:
			var sickle: bool = k >= many
			var u: float = float(k - many) / 4.0 if sickle else float(k) / (many - 1)
			var angle: float = p.tail_lift + (lerpf(0.75, 0.15, u) if sickle else lerpf(0.42, -0.62, u))
			var long: float = p.tail_length * ((p.sickles * lerpf(1.0, 0.55, u)) if sickle else (1.0 - 0.28 * absf(u - 0.35)))
			var lean: float = side * (0.10 + (0.10 if sickle else 0.22) * u)
			var rows: int = 4 if _far else 14
			_sketch.sheet(rows, 3, false, func(corner: AnimalSketch.SkinPoint, row: int, column: int) -> void:
				var t: float = float(row) / (rows - 1)
				var s: float = column - 1.0
				var shape: float = lerpf(0.6, 1.0, smoothstep(0.0, 0.4, t)) * sqrt(maxf(1.0 - pow(t, 3.0 if sickle else 7.0) * 0.97, 0.0))
				# Sickles go up, over, and down again.
				var bend: float = 2.0 * t * t if sickle else 0.0
				var way := Vector3(sin(lean), sin(angle - bend * 0.5) * cos(lean), cos(angle - bend * 0.5) * cos(lean))
				var across := Vector3(0, -cos(angle - bend), sin(angle - bend))
				corner.at = (root + way * long * t + across * s * p.tail_wide * 0.5 * shape * (0.7 if sickle else 1.0) + Vector3(side * (0.25 + (0.35 if sickle else 0.12 * k)), 0, 0)) * UNIT
				corner.uv = Vector2(s, t)
				corner.part = AnimalSketch.TAIL
				corner.share = t
				corner.size = p.tail_wide * 0.5 * UNIT
				corner.kind = AnimalSketch.QUILL
				corner.amount = 0.0
				corner.gloss = 0.4
				corner.sheen = 0.0
				corner.thin = 0.5
				p.tail.call(corner, 1.0 if sickle else u, t, s), Vector3(side, 0.15, 0))
