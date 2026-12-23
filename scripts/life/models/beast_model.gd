class_name BeastModel
extends RefCounted
## Turns a BeastPlan into meshes.

const UNIT: float = 0.01

var _plan: BeastPlan
var _sketch: AnimalSketch
var _skin: BodySkin
var _far: bool


static func make(plan: BeastPlan) -> AnimalModel:
	var model := AnimalModel.new()
	model.near = BeastModel.new()._build(plan, false)
	model.far = BeastModel.new()._build(plan, true)
	var skin := BodySkin.new()
	skin.rings = plan.rings
	var neck: Vector3 = skin.middle(plan.neck_ring)
	var skull: Vector3 = skin.middle(plan.skull_ring)
	var rig: Dictionary = {
		&"winged": false, &"neck_joint": Vector2(neck.y, neck.z), &"skull_joint": Vector2(skull.y, skull.z), &"neck_bends": plan.neck_bends,
		&"stride_walk": plan.stride * UNIT, &"stride_run": plan.stride_run * UNIT, &"fur_long": plan.fur_long * UNIT,
		# One side after the other: hind foot, then the front foot of the same side.
		&"order_walk": Vector4(0.22, 0.72, 0.0, 0.5), &"order_run": Vector4(0.40, 0.52, 0.0, 0.08), &"stance_walk": 0.66, &"stance_run": 0.26,
	}
	for legs: Array in [[&"front_leg", plan.front], [&"hind_leg", plan.hind]]:
		var joints := PackedVector2Array()
		for joint: Vector3 in legs[1]:
			joints.append(Vector2(joint.y, joint.z) * UNIT)
		rig[legs[0]] = joints
	rig[&"hip_pivot"] = rig[&"hind_leg"][0] if not plan.hind.is_empty() else Vector2(skin.middle(2).y, skin.middle(2).z)
	if not plan.tail_points.is_empty():
		rig[&"tail_joint"] = Vector2(plan.tail_points[0][1], plan.tail_points[0][0]) * UNIT
	rig.merge(plan.look, true)
	# How far the body can sink until the belly lies on the ground.
	var belly: float = INF
	for i: int in range(1, mini(6, plan.rings.size())):
		belly = minf(belly, plan.rings[i][1] - plan.rings[i][2])
	rig[&"belly"] = belly * UNIT
	rig[&"reach_down"] = AnimalModel.find_reach_down(rig, Vector2(plan.rings[-1][1] - plan.rings[-2][2], plan.rings[-1][0]) * UNIT, 0.3, 2.0, 0.05 if plan.hoof else 0.12, 0.08 if plan.hoof else 0.004)
	model.rig = rig
	return model


func _build(plan: BeastPlan, far: bool) -> ArrayMesh:
	_plan = plan
	_far = far
	_sketch = AnimalSketch.new()
	_skin = BodySkin.new()
	_skin.rings = plan.rings
	_skin.square = plan.square
	_skin.draw(_sketch, 1 if far else 4, 10 if far else 28, plan.coat, plan.bulge)
	for side: float in [-1.0, 1.0]:
		_draw_eye(side)
		_draw_ear(side)
		if not plan.front.is_empty():
			_draw_leg(side, true)
		if not plan.hind.is_empty():
			_draw_leg(side, false)
	_draw_nose()
	_draw_tail()
	if plan.extras.is_valid():
		plan.extras.call(_sketch, _skin, far)
	return _sketch.commit()


func _draw_eye(side: float) -> void:
	var p: BeastPlan = _plan
	var out: Vector3 = (p.eye_out * Vector3(side, 1, 1)).normalized()
	var skin_at: Vector3 = _skin.point(p.eye_ring, p.eye_angle * side)
	if p.bulge.is_valid():
		skin_at += (skin_at - _skin.middle(p.eye_ring)).normalized() * p.bulge.call(skin_at / UNIT * Vector3(side, 1, 1), p.eye_ring) * UNIT
	var at: Vector3 = skin_at - out * p.eye_size * UNIT * 0.52
	_sketch.eye(at, p.eye_size * UNIT, out, 2.0, p.iris, p.pupil, p.slit, 4 if _far else 10, 6 if _far else 16)
	if _far:
		return
	# Lids: an almond-shaped rim that lies on the ball.
	var across: Vector3 = out.cross(Vector3.UP).normalized()
	var up: Vector3 = across.cross(out)
	var r: float = p.eye_size * UNIT
	_sketch.sheet(4, 18, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var a: float = TAU * column / 18.0
		var open: float = 0.86 - 0.20 * maxf(cos(a), 0.0) - 0.16 * maxf(-cos(a), 0.0)
		var wide: float = open + [0.0, 0.08, 0.18, 0.30][row]
		var high: float = sqrt(maxf(1.12 - minf(wide, 1.05) * minf(wide, 1.05), 0.0)) + [0.0, 0.05, 0.02, -0.10][row]
		c.at = at + (across * sin(a) * wide * 1.08 + up * cos(a) * wide + out * high) * r
		c.part = AnimalSketch.SPINE
		c.share = 2.0
		c.uv = Vector2(a, wide) * r
		c.sheen = 0.0
		c.thin = 0.0
		c.size = 0.002
		BirdPlan.paint(c, p.lid, p.lid, 0.0, AnimalSketch.PLAIN, 0.35), out)


func _draw_ear(side: float) -> void:
	var p: BeastPlan = _plan
	if p.ear_long <= 0.0:
		return
	var mirror := Vector3(side, 1, 1)
	var root: Vector3 = _skin.point(p.ear_ring, p.ear_angle * side)
	var way: Vector3 = (p.ear_way * mirror).normalized()
	var open: Vector3 = (p.ear_front * mirror).normalized()
	open = (open - way * open.dot(way)).normalized()
	var across: Vector3 = way.cross(open).normalized() * side
	var rows: int = 4 if _far else 9
	var columns: int = 3 if _far else 9
	for inside: bool in [false, true]:
		_sketch.sheet(rows, columns, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var t: float = float(row) / (rows - 1)
			var s: float = float(column) / (columns - 1) * 2.0 - 1.0
			var pointed: float = pow(1.0 - t, 0.8) * (1.0 + 0.9 * t)
			var rounded: float = sqrt(maxf(1.0 - pow(t, 3.0), 0.0))
			var wide: float = p.ear_wide * 0.5 * lerpf(pointed, rounded, p.ear_round) * lerpf(0.75, 1.0, smoothstep(0.0, 0.3, t))
			# A shell: the edges come forwards.
			var cup: float = wide * 0.85 * (s * s - 0.5) * (1.0 - 0.5 * t)
			c.at = root + (way * (p.ear_long * (t - 0.10)) + across * s * wide + open * (cup + (0.05 * p.ear_wide if inside else 0.0) - 0.10 * p.ear_long * sin(PI * t) * 0.6)) * UNIT
			p.coat.call(c, _skin.point(p.ear_ring, p.ear_angle * side) / UNIT * mirror, p.ear_ring, p.ear_angle)
			c.uv = Vector2(s * wide, p.ear_long * (1.0 - t)) * UNIT
			c.part = AnimalSketch.SPINE
			c.share = 2.0
			c.thin = 0.75
			if p.ear_color != Color.BLACK:
				c.base = p.ear_color
			if inside:
				c.base = p.ear_inside.lerp(c.base, smoothstep(0.55, 1.0, absf(s)) * 0.8 + 0.3 * t)
				c.amount *= 0.4
			if p.ear_tip.a > 0.0:
				c.blend(p.ear_tip, smoothstep(0.72, 0.84, t)), open if inside else -open)


func _draw_leg(side: float, front: bool) -> void:
	var p: BeastPlan = _plan
	var joints: Array[Vector3] = p.front if front else p.hind
	var thick: Array = p.front_thick if front else p.hind_thick
	var points := PackedVector3Array()
	var wide := PackedFloat32Array()
	var high := PackedFloat32Array()
	var shares := PackedFloat32Array()
	for i: int in thick.size():
		var bone: int = mini(i / 2, 2)
		var at: Vector3 = joints[bone].lerp(joints[bone + 1], i * 0.5 - bone)
		# Muscles lie behind the forearm and the shank.
		if i == 3:
			at.z += thick[i] * (0.15 if front else -0.1)
		# The upper end sinks into the body.
		points.append(at * Vector3(side * (0.55 if i == 0 else 1.0), 1, 1) * UNIT)
		high.append(thick[i] * (0.80 if i == 0 else 1.0) * UNIT)
		wide.append(thick[i] * lerpf(p.leg_flat.x, p.leg_flat.y, smoothstep(0.0, 4.0, i)) * UNIT)
		shares.append(i * 0.5)
	var part: int = AnimalSketch.FRONT_LEG if front else AnimalSketch.HIND_LEG
	var upper_ring: float = 0.0
	while upper_ring < p.rings.size() - 1 and _skin.middle(upper_ring).z > joints[0].z * UNIT:
		upper_ring += 0.25
	_sketch.tube(points, wide, part, shares, func(c: AnimalSketch.SkinPoint, along: float, _angle: float) -> void:
		c.size = 0.004
		var place: Vector3 = c.at / UNIT * Vector3(side, 1, 1)
		p.leg_coat.call(c, front, along * 3.0, place)
		# Shoulder and thigh wear the coat of the body.
		var upper: float = smoothstep(1.35, 0.5, along * 3.0)
		if upper > 0.0 and upper_ring >= 0.0:
			var own: Array = [c.base, c.second, c.amount, c.kind]
			p.coat.call(c, place, upper_ring, 1.5)
			c.base = own[0].lerp(c.base, upper)
			c.second = own[1].lerp(c.second, upper)
			c.amount = lerpf(own[2], c.amount, upper)
			c.kind = c.kind if upper > 0.5 else own[3], 6 if _far else 14, 1 if _far else 4, high)
	var foot: Vector3 = joints[3] * Vector3(side, 1, 1)
	if p.hoof:
		_draw_hoof(foot, part, front)
	else:
		_draw_paw(foot, part, front)


func _draw_paw(foot: Vector3, part: int, front: bool) -> void:
	var p: BeastPlan = _plan
	var long: float = p.paw * (1.4 if front else p.paw_long * 1.4)
	var paint := func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
		c.size = 0.003
		p.leg_coat.call(c, front, 4.0, c.at / UNIT)
	_sketch.tube(PackedVector3Array([foot + Vector3(0, 0, p.paw * 0.55), foot + Vector3(0, -foot.y * 0.25, -long * 0.35), foot + Vector3(0, -foot.y + p.paw * 0.52, -long)] .map(func(v: Vector3) -> Vector3: return v * UNIT)),
			PackedFloat32Array([p.paw * 0.72 * UNIT, p.paw * 0.92 * UNIT, p.paw * 0.90 * UNIT]), part, PackedFloat32Array([3.3, 3.6, 4.0]), paint, 6 if _far else 12, 1 if _far else 3,
			PackedFloat32Array([foot.y * 0.8 * UNIT, foot.y * 0.72 * UNIT, p.paw * 0.50 * UNIT]))
	if _far:
		return
	for i: int in 4:
		var x: float = (i - 1.5) * p.paw * 0.50
		var middle: bool = i == 1 or i == 2
		var toe: Vector3 = foot + Vector3(x, -foot.y + p.paw * 0.42, -long - p.paw * (0.42 if middle else 0.18))
		_sketch.tube(PackedVector3Array([(toe + Vector3(-x * 0.2, p.paw * 0.16, p.paw * 0.8)) * UNIT, (toe + Vector3(0, p.paw * 0.12, p.paw * 0.2)) * UNIT, (toe - Vector3(0, 0, p.paw * 0.25)) * UNIT]),
				PackedFloat32Array([p.paw * 0.26 * UNIT, p.paw * 0.31 * UNIT, p.paw * 0.22 * UNIT]), part, PackedFloat32Array([4.0, 4.0, 4.0]), paint, 7, 2)
		if p.claws > 0.0:
			_sketch.tube(PackedVector3Array([(toe - Vector3(0, 0, p.paw * 0.2)) * UNIT, (toe - Vector3(0, p.claws * 0.1, p.paw * 0.2 + p.claws * 0.6)) * UNIT, (toe - Vector3(0, p.claws * 0.45, p.paw * 0.2 + p.claws)) * UNIT]),
					PackedFloat32Array([p.paw * 0.12 * UNIT, p.paw * 0.09 * UNIT, 0.0002]), part, PackedFloat32Array([4.0, 4.0, 4.0]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
						BirdPlan.paint(c, p.hoof_color, p.hoof_color, 0.0, AnimalSketch.HORN, 0.5), 5, 1)


## Two halves with a gap between them.
func _draw_hoof(foot: Vector3, part: int, _front: bool) -> void:
	var p: BeastPlan = _plan
	var wide: float = p.paw * (0.86 if p.solid_hoof else 0.50)
	for half: float in ([0.0] if p.solid_hoof else [-1.0, 1.0]):
		_sketch.sheet(5, 6 if _far else 12, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var a: float = TAU * column / (6.0 if _far else 12.0)
			var down: float = [0.0, 0.0, 1.0, 1.0, 1.0][row]
			var size: float = [0.0, 0.80, 1.05, 1.05, 0.0][row]
			var x: float = sin(a) * wide * size
			if x * half < 0.0:
				x *= 0.85
			var z: float = cos(a) * p.paw * 1.05 * size
			# The toe reaches forwards, the outline comes to a point.
			var nose: float = maxf(-cos(a), 0.0)
			c.at = Vector3(foot.x + half * wide * 1.02 + x * (1.0 - (0.10 if p.solid_hoof else 0.45) * nose * nose), foot.y * 0.86 * (1.0 - down) + 0.02, foot.z + z - p.paw * (0.12 + 0.62 * down)) * UNIT
			c.uv = Vector2(a * p.paw, down * p.paw) * UNIT
			c.part = part
			c.share = 4.0
			c.size = 0.004
			c.sheen = 0.0
			c.thin = 0.0
			BirdPlan.paint(c, p.hoof_color, p.hoof_color * 1.5, 0.4, AnimalSketch.HORN, 0.35))


func _draw_nose() -> void:
	var p: BeastPlan = _plan
	if p.nose_size == Vector3.ZERO:
		return
	var at: Vector3 = _skin.point(p.rings.size() - 1.6, 0.0) - Vector3(0, p.nose_size.y * 0.55, 0) * UNIT
	_sketch.sheet(4 if _far else 8, 6 if _far else 12, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var a: float = PI * row / (3.0 if _far else 7.0)
		var b: float = TAU * column / (6.0 if _far else 12.0)
		var wide: float = 1.0 + 0.35 * cos(b)
		c.at = at + Vector3(sin(a) * sin(b) * p.nose_size.x * wide, sin(a) * cos(b) * p.nose_size.y, -cos(a) * p.nose_size.z) * UNIT
		c.uv = Vector2(b, a) * 0.006
		c.part = AnimalSketch.SPINE
		c.share = 2.0
		c.size = 0.002
		c.sheen = 0.0
		c.thin = 0.0
		BirdPlan.paint(c, p.nose_color, p.nose_color * 0.4, 0.5, AnimalSketch.WET_SKIN, 0.6)
		# Nostrils.
		var hole: float = 1.0 - smoothstep(0.16, 0.30, Vector2(absf(sin(a) * sin(b)) - 0.52, sin(a) * cos(b) + 0.05).length())
		c.blend(Color(0.004, 0.003, 0.003), hole if a < PI * 0.6 else 0.0))


func _draw_tail() -> void:
	var p: BeastPlan = _plan
	if p.tail_points.is_empty():
		return
	var points := PackedVector3Array()
	var thick := PackedFloat32Array()
	var shares := PackedFloat32Array()
	for i: int in p.tail_points.size():
		points.append(Vector3(0, p.tail_points[i][1], p.tail_points[i][0]) * UNIT)
		thick.append(p.tail_points[i][2] * UNIT)
		shares.append(float(i) / (p.tail_points.size() - 1))
	_sketch.tube(points, thick, AnimalSketch.TAIL, shares, func(c: AnimalSketch.SkinPoint, along: float, _angle: float) -> void:
		var at: float = along * (p.tail_colors.size() - 1)
		var i: int = mini(int(at), p.tail_colors.size() - 2)
		c.base = p.tail_colors[i].lerp(p.tail_colors[i + 1], at - i)
		c.second = c.base * 0.45
		c.amount = 0.5
		c.kind = p.tail_kind
		c.gloss = 0.1 if p.tail_kind == AnimalSketch.FUR else 0.35
		c.uv.y += 0.0, 6 if _far else 12, 1 if _far else 4)
