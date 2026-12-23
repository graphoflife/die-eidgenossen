class_name HoofModel
extends BeastModel
## Turns a HoofPlan into meshes: one skin over muscles and bones from tail to
## muzzle, legs with real joints and cloven hooves, lids and lashes.

const SIDES: int = 44
const SIMPLE_SIDES: int = 14

var _hoofed: HoofPlan
var _sculpted: SculptSkin


static func make_from(plan: HoofPlan) -> AnimalModel:
	var model := AnimalModel.new()
	model.near = HoofModel.new()._build_hoofed(plan, false)
	model.far = HoofModel.new()._build_hoofed(plan, true)
	model.rig = _rig_of(plan)
	return model


static func _rig_of(plan: HoofPlan) -> Dictionary:
	var skin := BodySkin.new()
	skin.rings = plan.rings
	var neck: Vector3 = skin.middle(plan.neck_ring)
	var skull: Vector3 = skin.middle(plan.skull_ring)
	var joint := Vector2(neck.y + plan.neck_up * UNIT, neck.z)
	if plan.withers != Vector2.ZERO:
		joint = Vector2(plan.withers.y, plan.withers.x) * UNIT
	var rig: Dictionary = {
		&"winged": false, &"soft_skin": true, &"neck_joint": joint, &"skull_joint": Vector2(skull.y, skull.z), &"neck_bends": plan.neck_bends,
		&"stride_walk": plan.stride * UNIT, &"stride_run": plan.stride_run * UNIT, &"fur_long": plan.fur_long * UNIT,
		&"order_walk": Vector4(0.22, 0.72, 0.0, 0.5), &"order_run": Vector4(0.40, 0.52, 0.0, 0.08), &"stance_walk": 0.66, &"stance_run": 0.26,
		&"front_leg": _flat(plan.front), &"hind_leg": _flat(plan.hind), &"hip_pivot": Vector2(plan.hind[0].y, plan.hind[0].z) * UNIT,
		&"tail_joint": Vector2(plan.tail_points[0][1], plan.tail_points[0][0]) * UNIT,
		&"front_lying": _turns(plan.front, plan.front_lying), &"hind_lying": _turns(plan.hind, plan.hind_lying),
		&"lying_high": Vector2(plan.front_lying[0].y, plan.hind_lying[0].y) * UNIT,
	}
	rig.merge(plan.look, true)
	if plan.neck_long > 0.0:
		rig[&"neck_stretch"] = plan.neck_long * UNIT
	rig[&"graze_step"] = plan.graze_step * UNIT
	rig[&"belly"] = (plan.hind[0].y - plan.hind_lying[0].y) * UNIT
	var mouth: Vector3 = plan.on_head(0.0, plan.jaw_from * 3.0, plan.mouth_up)
	rig[&"reach_down"] = AnimalModel.find_reach_down(rig, Vector2(mouth.y, mouth.z) * UNIT, plan.graze.x, plan.graze.y, plan.graze.z, 0.05 * plan.grown)
	rig[&"graze_nod"] = (rig[&"reach_down"] as Vector3).x
	return rig


static func _flat(joints: Array[Vector3]) -> PackedVector2Array:
	var result := PackedVector2Array()
	for joint: Vector3 in joints:
		result.append(Vector2(joint.y, joint.z) * UNIT)
	return result


## By how much each bone turns when the animal lies down.
static func _turns(standing: Array[Vector3], lying: Array[Vector2]) -> Vector4:
	var result := Vector4.ZERO
	for i: int in 3:
		var from := Vector2(standing[i + 1].y - standing[i].y, standing[i + 1].z - standing[i].z)
		var to := Vector2(lying[i + 1].y - lying[i].y, lying[i + 1].x - lying[i].x)
		result[i] = from.angle_to(to)
	result.w = result.z
	return result


func _build_hoofed(plan: HoofPlan, far: bool) -> ArrayMesh:
	_plan = plan
	_hoofed = plan
	_far = far
	_sketch = AnimalSketch.new()
	_sculpted = SculptSkin.new()
	_skin = _sculpted
	_sculpted.rings = plan.rings
	_sculpted.square = plan.square
	_sculpted.lumps = plan.lumps
	_sculpted.size = plan.grown
	_sculpted.joints = {AnimalSketch.FRONT_LEG: plan.front, AnimalSketch.HIND_LEG: plan.hind}
	_sculpted.rows_between = func(i: int, simple: bool) -> int:
		if i < plan.neck_ring - 1:
			return 2 if simple else 5
		return 1 if simple else (4 if i < plan.head_ring else 8)
	_sculpted.jaw = func(place: Vector3, at: float) -> float:
		if at < plan.head_ring - 1.0:
			return 0.0
		var on: Vector3 = plan.from_head(place)
		return smoothstep(0.0, 1.0, (on.y - plan.jaw_from * 0.35) / (plan.jaw_from * 0.9)) * smoothstep(0.35 * plan.grown, -0.5 * plan.grown, on.z - plan.mouth_up)
	_sculpted.draw_sculpted(_sketch, far, SIMPLE_SIDES if far else SIDES, _coat)
	for side: float in [-1.0, 1.0]:
		_draw_hoofed_eye(side)
		_draw_soft_ear(side)
		_draw_free_leg(side, true)
		_draw_free_leg(side, false)
	_draw_tail()
	_draw_tuft()
	if plan.extras.is_valid():
		plan.extras.call(_sketch, _skin, far)
	return _sketch.commit()


## The coat is painted in the measures before scaling.
func _coat(c: AnimalSketch.SkinPoint, place: Vector3, ring: float, angle: float) -> void:
	_plan.coat.call(c, place / _hoofed.grown, ring, angle)


# --- Legs ------------------------------------------------------------------------

func _draw_free_leg(side: float, front: bool) -> void:
	var p: HoofPlan = _hoofed
	var chain: Array[Vector3] = (p.front if front else p.hind).duplicate()
	var fetlock: Vector3 = chain[3]
	chain.append(Vector3(fetlock.x, p.hoof_high * 0.72, fetlock.z - (fetlock.y - p.hoof_high * 0.72) * 0.55))
	var shape: Array = p.front_shape if front else p.hind_shape
	var part: int = AnimalSketch.FRONT_LEG if front else AnimalSketch.HIND_LEG
	var steps: int = 1 if _far else 3
	var sides: int = 7 if _far else 18
	var many: int = (shape.size() - 1) * steps + 1
	var value := func(at: float, which: int) -> float:
		var i: int = clampi(int(at), 0, shape.size() - 2)
		return cubic_interpolate(shape[i][which], shape[i + 1][which], shape[maxi(i - 1, 0)][which], shape[mini(i + 2, shape.size() - 1)][which], at - i)
	var on_bone := func(share: float) -> Vector3:
		var i: int = clampi(int(share), 0, 3)
		return chain[i].lerp(chain[i + 1], share - i)
	var length := PackedFloat32Array([0.0])
	for i: int in many - 1:
		length.append(length[i] + (on_bone.call(value.call(float(i) / steps, 0)) as Vector3).distance_to(on_bone.call(value.call((i + 1.0) / steps, 0))))
	_sketch.sheet(many + 1, sides, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var i: int = mini(row, many - 1)
		var at: float = float(i) / steps
		var share: float = value.call(at, 0)
		var axis: Vector3 = ((on_bone.call(minf(share + 0.22, 3.99)) as Vector3) - (on_bone.call(maxf(share - 0.22, 0.0)) as Vector3)).normalized()
		var back: Vector3 = Vector3.RIGHT.cross(axis).normalized()
		if back.z < 0.0:
			back = -back
		var a: float = TAU * column / sides
		var closed: float = 0.0 if row == many else 1.0
		var place: Vector3 = on_bone.call(share)
		place += back * (value.call(at, 1) + cos(a) * value.call(at, 2) * closed) + Vector3.RIGHT * sin(a) * value.call(at, 3) * closed
		c.at = place * Vector3(side, 1, 1) * UNIT
		c.uv = Vector2(a / TAU * TAU * value.call(at, 3), -length[i]) * UNIT
		c.part = part
		c.share = minf(share, 4.0)
		c.folded = Vector3(1, 0, 0)
		c.size = 0.004
		c.sheen = 0.0
		c.thin = 0.0
		p.leg_coat.call(c, front, share, place / p.grown))
	_draw_claws(chain[4], side, part)


## Two claws with a gap between them, and two small ones behind the fetlock.
func _draw_claws(top: Vector3, side: float, part: int) -> void:
	var p: HoofPlan = _hoofed
	var sides: int = 8 if _far else 16
	for half: float in [-1.0, 1.0]:
		var turn: float = p.hoof_turn + half * 0.045
		_sketch.sheet(4 if _far else 7, sides, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var a: float = TAU * column / sides
			var up: float = [0.0, 0.0, 0.62, 1.0][row] if _far else [0.0, 0.0, 0.10, 0.45, 0.80, 1.0, 1.10][row]
			var size: float = [0.0, 1.0, 0.86, 0.0][row] if _far else [0.0, 0.97, 1.0, 0.90, 0.82, 0.74, 0.0][row]
			var nose: float = maxf(-cos(a), 0.0)
			var x: float = sin(a) * p.hoof_wide * 0.5
			# Straight inside, round outside, pointed in front.
			x *= (0.72 if x * half < 0.0 else 1.12) * (1.0 - 0.62 * nose * nose * nose)
			x -= half * nose * nose * p.hoof_wide * 0.16
			var z: float = cos(a) * p.hoof_long * 0.5
			var high: float = p.hoof_high * lerpf(1.0, 0.62, smoothstep(-1.0, 1.0, cos(a)))
			var at := Vector3(half * p.hoof_wide * 0.54 + x * size, up * high, z * size - p.hoof_long * 0.10 + up * p.hoof_long * 0.20)
			at = at.rotated(Vector3.UP, -turn)
			c.at = Vector3((top.x + at.x) * side, at.y + 0.02, top.z + at.z) * UNIT
			c.uv = Vector2(a * p.hoof_wide * 0.5, up * p.hoof_high) * UNIT
			c.part = part
			c.share = 4.0
			c.folded = Vector3(1, 0, 0)
			c.size = 0.007
			c.sheen = 0.0
			c.thin = 0.0
			BirdPlan.paint(c, p.hoof_color.lerp(p.hoof_color * 1.9 + Color(0.02, 0.016, 0.01), up), p.hoof_color * 0.55, 0.55, AnimalSketch.HORN, 0.42)
			if up > 0.95:
				p.leg_coat.call(c, part == AnimalSketch.FRONT_LEG, 3.9, c.at / UNIT))
		if _far:
			continue
		var knob: Vector3 = Vector3(top.x + half * p.hoof_wide * 0.42, top.y + p.hoof_high * 0.62, top.z + p.hoof_long * 0.52)
		_sketch.tube(PackedVector3Array([(knob + Vector3(0, p.hoof_high * 0.22, -p.hoof_long * 0.16)) * Vector3(side, 1, 1) * UNIT, knob * Vector3(side, 1, 1) * UNIT, (knob + Vector3(0, -p.hoof_high * 0.26, p.hoof_long * 0.03)) * Vector3(side, 1, 1) * UNIT]),
				PackedFloat32Array([p.hoof_wide * 0.28 * UNIT, p.hoof_wide * 0.29 * UNIT, p.hoof_wide * 0.12 * UNIT]), part, PackedFloat32Array([4.0, 4.0, 4.0]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
					c.folded = Vector3(1, 0, 0)
					BirdPlan.paint(c, p.hoof_color, p.hoof_color * 0.5, 0.4, AnimalSketch.HORN, 0.35), 7, 2)


# --- Head ------------------------------------------------------------------------

func _on_skull(c: AnimalSketch.SkinPoint) -> void:
	c.part = AnimalSketch.SPINE
	c.share = 2.0
	c.folded = Vector3(0, 0, 2)
	c.sheen = 0.0
	c.thin = 0.0
	c.size = 0.002


func _draw_hoofed_eye(side: float) -> void:
	var p: HoofPlan = _hoofed
	var mirror := Vector3(side, 1, 1)
	var out: Vector3 = (p.eye_out * mirror).normalized()
	var r: float = p.eye_size
	# Two thirds of the ball lie in the skull.
	var at: Vector3 = _sculpted.hit(p.eye_at * mirror + out * r * 3.0, -out) - out * r * p.eye_deep
	_sketch.eye(at * UNIT, r * UNIT, out, 2.0, p.iris, p.pupil, p.slit, 5 if _far else 11, 8 if _far else 20)
	# Along the face, forwards and a little down, as the lids lie.
	var ahead: Vector3 = p.on_head(0.0, 1.0, -0.12) - p.on_head(0.0, 0.0, 0.0)
	ahead = (ahead - out * ahead.dot(out)).normalized()
	var up: Vector3 = ahead.cross(out).normalized()
	if up.y < 0.0:
		up = -up
	var columns: int = 10 if _far else 28
	# Radii of the opening: ahead, behind, above, below.
	var lid := func(a: float) -> Vector2:
		var s: float = sin(a)
		var c: float = cos(a)
		return Vector2(s * (1.02 if s > 0.0 else 0.94), signf(c) * pow(absf(c), 1.25) * (0.60 if c > 0.0 else 0.62)) * r
	_sketch.sheet(5, columns, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var a: float = TAU * column / columns
		var edge: Vector2 = lid.call(a)
		var wide: float = [0.94, 1.0, 1.16, 1.42, 1.80][row]
		var place: Vector2 = edge * wide
		var flat: float = minf(place.length_squared(), r * r * 0.98)
		var above: float = maxf(cos(a), 0.0)
		var high: float = sqrt(r * r - flat) + r * ([0.02, 0.13 + 0.10 * above, 0.16 + 0.16 * above, 0.0, 0.0][row] as float)
		var where: Vector3 = at + ahead * place.x + up * place.y + out * high
		if row >= 3:
			# From here on the lid lies on the skin.
			where = _sculpted.hit(at + ahead * place.x + up * place.y + out * r * 1.6, -out)
			where += out * r * (0.03 if row == 3 else -0.10)
		c.at = where * UNIT
		_on_skull(c)
		_coat(c, where * mirror, _sculpted.ring_near(where * mirror), 1.2)
		c.uv = Vector2(a, wide) * r * UNIT
		c.blend(p.lid, [1.0, 1.0, 0.72, 0.15, 0.0][row])
		c.amount *= [0.0, 0.2, 0.5, 1.0, 1.0][row]
		c.gloss = 0.35 if row < 2 else c.gloss
		c.kind = AnimalSketch.FUR
		_on_skull(c), out)
	if _far or p.lash <= 0.0:
		return
	for i: int in 15:
		var a: float = lerpf(-1.25, 1.25, i / 14.0)
		var edge: Vector2 = (lid.call(a) as Vector2) * 1.02
		var root: Vector3 = at + ahead * edge.x + up * edge.y + out * (sqrt(maxf(r * r - minf(edge.length_squared(), r * r * 0.98), 0.0)) + r * 0.12)
		var way: Vector3 = (out * 1.0 + ahead * sin(a) * 0.55 - up * 0.22).normalized() * p.lash * (0.75 + 0.25 * cos(a) + 0.10 * (i % 3))
		var broad: Vector3 = way.cross(up).normalized() * p.lash * 0.045
		_sketch.sheet(3, 2, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var t: float = row * 0.5
			c.at = (root + way * t - up * p.lash * 0.22 * t * (1.0 - t) * 2.0 + broad * (column * 2.0 - 1.0) * (1.0 - 0.85 * t)) * UNIT
			_on_skull(c)
			c.uv = Vector2(column, row) * 0.001
			BirdPlan.paint(c, Color(0.022, 0.016, 0.013), Color.BLACK, 0.0, AnimalSketch.PLAIN, 0.2), up)


## A soft shell with hair inside. It shakes off flies.
func _draw_soft_ear(side: float) -> void:
	var p: HoofPlan = _hoofed
	var mirror := Vector3(side, 1, 1)
	var root: Vector3 = p.ear_at * mirror
	var way: Vector3 = (p.ear_way * mirror).normalized()
	var open: Vector3 = (p.ear_front * mirror).normalized()
	open = (open - way * open.dot(way)).normalized()
	var across: Vector3 = way.cross(open).normalized() * side
	var rows: int = 5 if _far else 12
	var columns: int = 3 if _far else 9
	var shell := func(t: float, s: float, inside: float) -> Vector3:
		# Narrow at the root, widest in the middle, a soft tip.
		var wide: float = p.ear_wide * 0.5 * pow(sin(PI * clampf(0.13 + 0.87 * t, 0.0, 1.0) * lerpf(0.86, 1.0, t)), lerpf(1.0, 0.62, p.ear_round))
		var cup: float = wide * (1.25 - 0.75 * t) * (s * s - 0.55)
		var hang: float = -0.10 * p.ear_long * sin(PI * t * 0.8)
		return root + way * p.ear_long * (t - 0.06) + across * s * wide + open * (cup + inside * 0.05 * p.ear_wide + hang)
	var paint := func(c: AnimalSketch.SkinPoint, t: float) -> void:
		_coat(c, p.ear_at, float(p.head_ring), 1.0)
		if p.ear_color != Color.BLACK:
			c.base = p.ear_color
		c.part = AnimalSketch.EAR
		c.share = 2.0
		c.folded = root * UNIT
		c.thin = 0.55
		c.sheen = 0.0
		if p.ear_tip.a > 0.0:
			c.blend(p.ear_tip, smoothstep(0.70, 0.86, t))
	for inside: bool in [false, true]:
		_sketch.sheet(rows, columns, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var t: float = float(row) / (rows - 1)
			var s: float = float(column) / (columns - 1) * 2.0 - 1.0
			c.at = shell.call(t, s, 1.0 if inside else 0.0) * UNIT
			paint.call(c, t)
			c.uv = Vector2(s * p.ear_wide * 0.5, p.ear_long * (1.0 - t)) * UNIT
			if inside:
				c.base = p.ear_inside.lerp(c.base, smoothstep(0.45, 1.0, absf(s)) * 0.7 + 0.25 * t)
				c.amount *= 0.4, open if inside else -open)
	if _far:
		return
	for i: int in 34:
		var t: float = 0.10 + 0.72 * fposmod(i * 0.618, 1.0)
		var s: float = (1.0 if i % 2 == 0 else -1.0) * lerpf(0.55, 0.98, fposmod(i * 0.37, 1.0))
		var from: Vector3 = shell.call(t, s, 1.0)
		var hair: Vector3 = (way * 0.75 + open * 0.55 - across * s * 0.75).normalized() * p.ear_wide * lerpf(0.30, 0.52, fposmod(i * 0.77, 1.0))
		var broad: Vector3 = way.cross(hair).normalized() * p.ear_wide * 0.022
		_sketch.sheet(3, 2, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			paint.call(c, t)
			c.at = (from + hair * row * 0.5 + broad * (column * 2.0 - 1.0) * (1.0 - 0.45 * row)) * UNIT
			c.uv = Vector2(column, row) * 0.002
			c.base = c.base.lerp(p.ear_inside * 1.35, 0.65)
			c.kind = AnimalSketch.PLAIN
			c.amount = 0.0, open)


# --- Tail ------------------------------------------------------------------------

## Long hair at the end of the tail.
func _draw_tuft() -> void:
	var p: HoofPlan = _hoofed
	if p.tuft <= 0.0:
		return
	var end: Array = p.tail_points[-1]
	var from := Vector3(0, end[1], end[0])
	var color: Color = p.tail_colors[-1]
	for i: int in (5 if _far else 22):
		var a: float = i * 2.4
		var out: Vector3 = Vector3(sin(a), 0, cos(a)) * sqrt(fposmod(i * 0.618, 1.0))
		var root: Vector3 = from + Vector3(0, p.tuft * 0.35 * fposmod(i * 0.41, 1.0), 0) + out * end[2] * 0.7
		var long: float = p.tuft * lerpf(0.75, 1.1, fposmod(i * 0.29, 1.0))
		var thick: float = p.tuft * (0.050 if _far else 0.024)
		_sketch.tube(PackedVector3Array([root * UNIT, (root + Vector3(0, -long * 0.45, 0) + out * p.tuft * 0.13) * UNIT, (root + Vector3(0, -long, 0) + out * p.tuft * 0.07) * UNIT]),
				PackedFloat32Array([thick * UNIT, thick * 1.35 * UNIT, thick * 0.12 * UNIT]), AnimalSketch.TAIL, PackedFloat32Array([0.92, 0.97, 1.0]), func(c: AnimalSketch.SkinPoint, along: float, _angle: float) -> void:
					Beasts._fur(c, color.lerp(color * (0.6 + 0.8 * fposmod(i * 0.53, 1.0)), 0.6) * (1.0 - 0.25 * along), 0.5, 0.5), 3 if _far else 5, 1 if _far else 3)
