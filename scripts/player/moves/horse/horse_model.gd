class_name HorseModel
extends HoofModel
## The horse has one round hoof instead of two claws, and hair over the fetlock.


static func make_horse(plan: HoofPlan) -> AnimalModel:
	var model := AnimalModel.new()
	model.near = HorseModel.new()._build_hoofed(plan, false)
	model.far = HorseModel.new()._build_hoofed(plan, true)
	model.rig = _rig_of(plan)
	return model


func _draw_claws(top: Vector3, side: float, part: int) -> void:
	var p: HoofPlan = _hoofed
	var sides: int = 9 if _far else 22
	# Height, size, how far it leans back: sole, edge, wall, crown.
	var rows: Array = [[0.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.62, 0.86, 0.16], [1.0, 0.78, 0.28], [1.12, 0.0, 0.30]] if _far \
			else [[0.0, 0.0, 0.0], [0.0, 0.97, 0.0], [0.05, 1.0, 0.0], [0.35, 0.93, 0.09], [0.70, 0.86, 0.19], [0.92, 0.81, 0.26], [1.02, 0.83, 0.28], [1.16, 0.72, 0.31], [1.18, 0.0, 0.31]]
	_sketch.sheet(rows.size(), sides, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var a: float = TAU * column / sides
		var up: float = rows[row][0]
		var size: float = rows[row][1]
		# Round in front, a little straighter at the heels, lower there.
		var heel: float = maxf(cos(a), 0.0)
		var at := Vector3(sin(a) * p.hoof_wide * 0.5 * (1.0 - 0.18 * heel), up * p.hoof_high * lerpf(1.0, 0.66, smoothstep(-0.6, 1.0, cos(a))), cos(a) * p.hoof_long * 0.5 * (1.0 - 0.16 * heel))
		at *= Vector3(size, 1, size)
		at.z += rows[row][2] * p.hoof_long * 0.62 - p.hoof_long * 0.20
		at = at.rotated(Vector3.UP, -p.hoof_turn)
		c.at = Vector3((top.x + at.x) * side, at.y + 0.02, top.z + at.z) * UNIT
		c.uv = Vector2(a * p.hoof_wide * 0.5, up * p.hoof_high) * UNIT
		c.part = part
		c.share = 4.0
		c.folded = Vector3(1, 0, 0)
		c.size = 0.022
		c.sheen = 0.0
		c.thin = 0.0
		BirdPlan.paint(c, p.hoof_color.lerp(p.hoof_color * 1.7, up), p.hoof_color * 0.8, 0.25, AnimalSketch.HORN, 0.30)
		if up > 0.98:
			p.leg_coat.call(c, part == AnimalSketch.FRONT_LEG, 3.9, c.at / UNIT))
	if _far:
		return
	# A tuft behind the fetlock.
	for i: int in 5:
		var x: float = (i - 2) * 0.9
		var root := Vector3(_hoofed.front[3].x + x, 14.0, (_hoofed.front[3].z if part == AnimalSketch.FRONT_LEG else _hoofed.hind[3].z) + 2.6 - absf(x) * 0.5)
		var mirror := Vector3(side, 1, 1)
		_sketch.tube(PackedVector3Array([root * mirror * UNIT, (root + Vector3(x * 0.1, -2.6, 0.7)) * mirror * UNIT, (root + Vector3(0, -5.2, 0.3)) * mirror * UNIT]),
				PackedFloat32Array([0.9 * UNIT, 1.0 * UNIT, 0.1 * UNIT]), part, PackedFloat32Array([3.0, 3.1, 3.2]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
					p.leg_coat.call(c, part == AnimalSketch.FRONT_LEG, 3.0, root)
					c.base *= 0.7
					c.part = part
					c.folded = Vector3(1, 0, 0), 5, 2)
