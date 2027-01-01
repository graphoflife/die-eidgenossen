class_name TreeMeshes
extends RefCounted
## Builds conifers and stones. Broad-leaved trees: leaf_trees.gd.
## All sizes in metres.

## seed; tiers of boughs; from = lowest green bough; reach = its length;
## droop = how far low boughs hang, lift = how steeply the highest climb;
## dead = dry boughs on the bare trunk of a tree that grew up in the dark.
## Only where a kind differs from the spruce: crest = length of the highest boughs,
## taper = how long the crown stays wide (large = a column), per = boughs per tier,
## curtain = twigs hanging below a bough, sag = how far its sides hang, rough = bark,
## nest = no leading shoot, the old crown is flat on top;
## far_light = brightness from afar.
const CONIFERS: Dictionary = {
	spruce = {seed = 5, tiers = 19, from = 1.0, reach = 3.3, droop = 0.46, lift = 0.40, dead = 0,
		bark = Color(0.150, 0.102, 0.074), dark = Color(0.028, 0.066, 0.028), tip = Color(0.092, 0.200, 0.046)},
	forest_spruce = {seed = 7, tiers = 14, from = 4.6, reach = 2.7, droop = 0.50, lift = 0.42, dead = 17,
		bark = Color(0.158, 0.110, 0.080), dark = Color(0.034, 0.074, 0.032), tip = Color(0.100, 0.205, 0.052)},
	fir = {seed = 8, tiers = 21, from = 2.7, reach = 2.9, droop = 0.20, lift = 0.26, dead = 7,
		crest = 1.35, taper = 1.9, per = 6, curtain = 0.55, sag = 0.70, rough = 0.50, nest = true,
		bark = Color(0.300, 0.282, 0.240), dark = Color(0.026, 0.062, 0.032), tip = Color(0.080, 0.168, 0.058)},
	larch = {seed = 15, tiers = 16, from = 2.4, reach = 2.5, droop = 0.30, lift = 0.34, dead = 5,
		bark = Color(0.205, 0.142, 0.105), dark = Color(0.055, 0.105, 0.036), tip = Color(0.150, 0.275, 0.070), per = 5, curtain = 1.25, sag = 1.2, crest = 0.36, taper = 1.0, far_light = 0.85},
	young = {seed = 12, tiers = 9, from = 0.7, reach = 4.6, droop = 0.05, lift = 0.75, dead = 0,
		bark = Color(0.150, 0.102, 0.074), dark = Color(0.040, 0.092, 0.034), tip = Color(0.115, 0.250, 0.056)},
}
## What differs when they are painted, see PlantStyle. skirts = layers of broad
## boughs, drawn instead of single tiers. arch = how far a bough sinks before its tip
## turns up again, cover = how far it reaches under the skirt above, slim = width of a bough, core = width of
## the dark inside, plate = height of a skirt from afar.
const PAINTED: Dictionary = {
	spruce = {skirts = 10, dark = Color(0.022, 0.062, 0.036), tip = Color(0.118, 0.228, 0.062)},
	forest_spruce = {skirts = 8, dark = Color(0.025, 0.068, 0.040), tip = Color(0.122, 0.230, 0.066)},
	fir = {skirts = 10, droop = 0.42, arch = 0.09, cover = 0.40, core = 0.45, plate = 2.7, dark = Color(0.022, 0.058, 0.040), tip = Color(0.088, 0.186, 0.082)},
	# Light falls through: small steps, slender boughs that hang and turn up again.
	larch = {skirts = 11, droop = 0.60, arch = 0.15, cover = 0.10, core = 0.20, slim = 0.80, plate = 2.3, dark = Color(0.050, 0.108, 0.034), tip = Color(0.170, 0.300, 0.072)},
	# A small cone down to the grass, pale at the new tips.
	young = {skirts = 8, from = 0.4, reach = 4.3, droop = 0.30, arch = 0.04, cover = 0.45, core = 0.26, crest = 0.75, dark = Color(0.026, 0.074, 0.036), tip = Color(0.138, 0.262, 0.066)},
}
const HIGH: float = 14.0
## So many of the lowest skirts consist of single boughs.
const OPEN_LAYERS: int = 2


## The kind as it grows in this place.
static func plan_of(id: String) -> Dictionary:
	if PlantStyle.trees_painted() and PAINTED.has(id):
		return CONIFERS[id].merged(PAINTED[id], true)
	return CONIFERS[id]


static func conifer(id: String) -> ArrayMesh:
	var plan: Dictionary = plan_of(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed
	var sketch := PlantSketch.new()
	# The simple shape grows out of it before it goes; young ones just go.
	sketch.dies = 1
	var full: bool = id != "young"
	# The foot of the trunk spreads into the ground.
	var bend := Vector2(rng.randfn(), rng.randfn()) * 0.10
	sketch.tube(PackedVector3Array([Vector3(0, -0.8, 0), Vector3(0, 0.02, 0), Vector3(0, 0.45, 0), Vector3(0, 1.4, 0), Vector3(bend.x, 6.5, bend.y), Vector3(0, HIGH - 0.4, 0)]),
			PackedFloat32Array([0.62, 0.43, 0.32, 0.26, 0.17, 0.02]), 9 if full else 4, plan.bark, plan.get("rough", 0.85), PackedFloat32Array(), PackedFloat32Array([0.42, 0.30, 0.10]))
	if plan.has("skirts"):
		_skirts(sketch, rng, plan)
		sketch.shade_wood(float(plan.from) - 1.5, float(plan.from) + 1.0, Color(0.34, 0.38, 0.46))
		return sketch.commit(true)
	var tiers: int = plan.tiers
	for tier: int in tiers:
		var t: float = float(tier) / (tiers - 1)
		var y: float = lerpf(plan.from, HIGH - 0.75, pow(t, 0.92))
		# Fullest a little above the lowest boughs, slim towards the top.
		var long: float = lerpf(plan.reach, plan.get("crest", 0.42), pow(t, plan.get("taper", 0.90))) * lerpf(0.80, 1.0, smoothstep(0.0, 0.18, t))
		var branches: int = (int(plan.get("per", 7)) if t < 0.7 else 5) if full else (6 if t < 0.6 else 4)
		for b: int in branches:
			var angle: float = TAU * (b + rng.randf_range(-0.36, 0.36)) / branches + tier * 1.1
			_bough(sketch, rng, plan, Vector3(0, y + rng.randf_range(-0.34, 0.34), 0), angle, long * rng.randf_range(0.66, 1.16), t, full)
	for i: int in plan.dead:
		_dead_bough(sketch, rng, lerpf(1.3, float(plan.from) + 0.4, (i + rng.randf()) / float(plan.dead)), i * 2.4)
	if plan.has("nest"):
		return sketch.commit(true)
	# The leading shoot.
	for b: int in 3:
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, b * PI / 3.0) * 0.20
		var up := PackedVector3Array([side.normalized(), Vector3.UP, side.normalized()])
		var colors := PackedColorArray([Color(plan.tip, 0.4), Color((plan.tip as Color) * 1.15, 0.8)])
		sketch.flap(Vector3(0, HIGH - 1.1, 0), Vector3(0, HIGH + 0.45, 0), side, 1.0, up, colors, 0.1, 0.5)
		sketch.flap(Vector3(0, HIGH - 1.1, 0), Vector3(0, HIGH + 0.45, 0), -side, -1.0, up, colors, 0.1, 0.5)
	return sketch.commit(true)


## Broad boughs, one skirt above the other like tiles: clear steps from afar, soft
## hanging tips from near by. A dark cone inside closes the gaps, but not in the
## lowest layers: there one looks up into single boughs with sky between them.
static func _skirts(sketch: PlantSketch, rng: RandomNumberGenerator, plan: Dictionary) -> void:
	var layers: int = plan.skirts
	var crest: float = plan.get("crest", 0.50)
	for i: int in layers:
		var t: float = float(i) / (layers - 1)
		var bottom: float = lerpf(plan.from, HIGH - 1.7, pow(t, 0.94))
		var radius: float = lerpf(plan.reach, crest, pow(t, plan.get("taper", 0.86))) * rng.randf_range(0.90, 1.10)
		var step: float = (HIGH - float(plan.from)) / layers
		var open: bool = i < OPEN_LAYERS
		if not open:
			_cone(sketch, bottom + step * 0.45, bottom + step * 2.0, radius * float(plan.get("core", 0.30)), (plan.dark as Color) * 0.80)
		var count: int = 6 if open else (9 if t < 0.45 else (7 if t < 0.8 else 5))
		for b: int in count:
			var angle: float = TAU * (b + rng.randf_range(-0.22, 0.22)) / count + i * 0.7
			var out := Vector3(cos(angle), 0, sin(angle))
			var side := Vector3(-out.z, 0, out.x)
			var long: float = radius * rng.randf_range(0.82, 1.16)
			var root := Vector3(0, bottom + step * (rng.randf_range(1.05, 1.40) + float(plan.get("cover", 0.0))), 0)
			var tip: Vector3 = root + out * long - Vector3.UP * (step * 1.05 + long * float(plan.droop) * 0.40)
			var normal: Vector3 = (out + Vector3.UP * 0.75).normalized()
			var fresh: float = rng.randf_range(0.86, 1.14)
			var colors := PackedColorArray([Color((plan.dark as Color).lerp(plan.tip, 0.30) if open else (plan.dark as Color) * 0.60, 0.05), Color((plan.dark as Color).lerp(plan.tip, (0.80 if open else 0.62) + 0.30 * t) * fresh, 1.0)])
			var luck: float = rng.randf()
			sketch.phase = rng.randf()
			for edge: float in [-1.0, 1.0]:
				var bent: Vector3 = side * edge * long * (0.27 if open else (0.40 if t < 0.8 else 0.32)) * float(plan.get("slim", 1.0)) - Vector3.UP * long * rng.randf_range(0.10, 0.18)
				var normals := PackedVector3Array([normal, normal, (normal + side * edge * 0.45).normalized()])
				if not plan.has("arch"):
					sketch.flap(root, tip, bent, edge, normals, colors, long, luck)
					continue
				var knee: Vector3 = root.lerp(tip, 0.55) - Vector3.UP * long * float(plan.arch)
				var half_way: Color = colors[0].lerp(colors[1], 0.55)
				sketch.flap(root, knee, bent, edge, normals, PackedColorArray([colors[0], half_way]), long * 0.55, luck, 0.02, 0.53)
				sketch.flap(knee, tip, bent, edge, normals, PackedColorArray([half_way, colors[1]]), long, luck, 0.53, 0.98)


static func _cone(sketch: PlantSketch, bottom: float, top: float, radius: float, dark: Color) -> void:
	const SIDES: int = 6
	var color := Color(dark, 0.1)
	for i: int in SIDES:
		var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SIDES)
		var b: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / SIDES)
		sketch.triangle(PackedVector3Array([a * radius + Vector3.UP * bottom, Vector3.UP * top, b * radius + Vector3.UP * bottom]), PackedVector3Array([a, a + b, b]),
				PackedColorArray([color, color, color]), PackedVector2Array([Vector2(0.3, 0.45), Vector2(0.5, 0.1), Vector2(0.7, 0.45)]), PlantSketch.FAR_SPRUCE, 0.5, 0.0, 1)


## A bough with two sloping sides, two side boughs and a curtain of twigs that
## hangs below. The normals point away from the trunk, so the whole tree is lit
## as one round body.
static func _bough(sketch: PlantSketch, rng: RandomNumberGenerator, plan: Dictionary, root: Vector3, angle: float, long: float, up: float, full: bool) -> void:
	var out := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3(-out.z, 0, out.x)
	var fall: float = lerpf(plan.droop, -float(plan.lift), pow(up, 0.8)) + rng.randf_range(-0.08, 0.08)
	var tip: Vector3 = root + out * long - Vector3(0, long * fall, 0)
	var normal: Vector3 = (out * 0.85 + Vector3.UP * 0.75).normalized()
	var fresh: float = rng.randf_range(0.80, 1.20)
	var dark: Color = plan.dark
	var light: Color = plan.tip
	var sag: float = plan.get("sag", 1.0)
	var colors := PackedColorArray([Color(dark * 0.62, 0.05), Color(dark.lerp(light, 0.60 + 0.30 * up) * fresh * 1.15, 1.0)])
	var luck: float = rng.randf()
	sketch.phase = rng.randf()
	for edge: float in [-1.0, 1.0]:
		var slanted: Vector3 = (normal + side * edge * 0.75).normalized()
		var bent: Vector3 = side * edge * long * 0.23 - Vector3(0, long * rng.randf_range(0.07, 0.15) * sag, 0)
		sketch.flap(root, tip, bent, edge, PackedVector3Array([normal, normal, slanted]), colors, long, luck)
		if not full:
			continue
		# Side boughs fork off and make the outline feathery.
		var fork: Vector3 = root.lerp(tip, rng.randf_range(0.28, 0.50))
		var way: Vector3 = (out + side * edge * rng.randf_range(0.65, 1.05)).normalized()
		var reach: float = long * rng.randf_range(0.42, 0.60)
		var end: Vector3 = fork + way * reach - Vector3(0, reach * (fall + 0.10 * sag), 0)
		var wide: Vector3 = way.cross(Vector3.UP) * reach * 0.30 * edge - Vector3(0, reach * 0.07 * sag, 0)
		var turned: Vector3 = (way * 0.8 + Vector3.UP * 0.75).normalized()
		sketch.card(fork, end, wide, PackedVector3Array([turned, turned, turned, turned]), PackedColorArray([Color(colors[0] * 1.7, 0.2), colors[1]]), PlantSketch.NEEDLES,
				Rect2(0.16, 0.02, 0.68, 0.96), long * 0.6, luck, Vector3.ZERO, root)
	if full and float(plan.get("curtain", 1.0)) > 0.0:
		var hang := Vector3(0, -long * lerpf(0.26, 0.12, up) * float(plan.get("curtain", 1.0)), 0) + side * rng.randf_range(-0.08, 0.08) * long
		sketch.flap(root.lerp(tip, 0.12), tip, hang, 1.0, PackedVector3Array([out, out, out]), PackedColorArray([Color(colors[0] * 1.5, 0.3), Color(colors[1] * 0.72, 0.9)]), long, luck, 0.10)


## Dry, broken bough without needles, as in every dense spruce wood.
static func _dead_bough(sketch: PlantSketch, rng: RandomNumberGenerator, y: float, angle: float) -> void:
	var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, angle)
	var long: float = rng.randf_range(0.5, 1.7)
	var root := Vector3(0, y, 0)
	var middle: Vector3 = root + out * long * 0.55 + Vector3.UP * long * rng.randf_range(-0.16, 0.05)
	var tip: Vector3 = root + out * long + Vector3(rng.randfn() * 0.15, -long * rng.randf_range(0.15, 0.42), rng.randfn() * 0.15)
	sketch.phase = rng.randf()
	sketch.tube(PackedVector3Array([root, middle, tip]), PackedFloat32Array([0.026, 0.016, 0.005]), 3, Color(0.160, 0.138, 0.118), 0.3, PackedFloat32Array([0.0, 0.1, 0.4]))


## Seen from afar: ragged skirts, one above the other. from = lowest boughs,
## gaps = share of the boughs left out, so that a shadow has spots of sun.
## born and dies: see plant_sketch.gd.
static func spruce_far(from: float, layers: int = 9, gaps: float = 0.0, born: int = 1, dies: int = 2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var sketch := PlantSketch.new()
	sketch.born = born
	sketch.dies = dies
	sketch.tube(PackedVector3Array([Vector3(0, -0.8, 0), Vector3(0, 0.3, 0), Vector3(0, from + 3.0, 0)]), PackedFloat32Array([0.5, 0.30, 0.18]), 4, CONIFERS.spruce.bark)
	for i: int in layers:
		var t: float = float(i) / (layers - 1)
		var bottom: float = lerpf(from, 11.4, t)
		_skirt(sketch, bottom, bottom + lerpf(3.7, 3.0, t) * 9.0 / layers, lerpf(3.3 if from < 2.0 else 2.8, 0.72, pow(t, 0.9)) * rng.randf_range(0.86, 1.10), (9 if t < 0.6 else 6) if layers > 6 or gaps > 0.0 else 5, rng, plan_of("spruce"), 0.9, 0.2, gaps)
	return sketch.commit()


## Fir or larch from afar: flat plates with gaps between them. The fir is wide
## almost to the top, as if somebody had cut that off.
static func plates_far(id: String, layers: int = 12, sides: int = 8, born: int = 1, dies: int = 2) -> ArrayMesh:
	var plan: Dictionary = plan_of(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed
	var sketch := PlantSketch.new()
	sketch.born = born
	sketch.dies = dies
	sketch.tube(PackedVector3Array([Vector3(0, -0.8, 0), Vector3(0, 0.3, 0), Vector3(0, HIGH - 1.0, 0)]), PackedFloat32Array([0.5, 0.30, 0.08]), 4, plan.bark)
	for i: int in layers:
		var t: float = float(i) / (layers - 1)
		var bottom: float = lerpf(float(plan.from) - 0.5, HIGH - 1.1, t)
		_skirt(sketch, bottom, bottom + lerpf(plan.get("plate", 1.75), 0.55 if plan.has("nest") else 1.5, t) * 12.0 / layers, lerpf(plan.reach, plan.crest, pow(t, plan.taper)) * rng.randf_range(0.84, 1.10), sides if t < 0.6 or sides < 6 else sides - 2, rng, plan, 0.25, 0.42)
	return sketch.commit()


## Long and short boughs in turn. Dark where the skirt above covers it.
static func _skirt(sketch: PlantSketch, bottom: float, top: float, radius: float, sides: int, rng: RandomNumberGenerator, plan: Dictionary, steep: float = 0.9, ragged: float = 0.2, gaps: float = 0.0) -> void:
	var points := PackedVector3Array()
	var shift: float = rng.randf() * TAU
	for i: int in sides:
		var angle: float = shift + TAU * i / sides
		var r: float = radius * rng.randf_range(0.70, 1.18)
		points.append(Vector3(cos(angle) * r, bottom + (radius * 1.1 - r) * steep + rng.randf_range(-ragged, ragged), sin(angle) * r))
	var rim := Color((plan.tip as Color) * float(plan.get("far_light", 0.42)), 0.6)
	var inside := Color((plan.dark as Color) * 0.60, 0.1)
	for i: int in sides:
		if gaps > 0.0 and rng.randf() < gaps:
			continue
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % sides]
		var na: Vector3 = (Vector3(a.x, 0, a.z).normalized() + Vector3.UP * 0.6).normalized()
		var nb: Vector3 = (Vector3(b.x, 0, b.z).normalized() + Vector3.UP * 0.6).normalized()
		sketch.triangle(PackedVector3Array([Vector3(0, top, 0), b, a]), PackedVector3Array([Vector3.UP, nb, na]), PackedColorArray([inside, rim, rim]),
				PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.98, 0.80), Vector2(0.02, 0.80)]), PlantSketch.FAR_SPRUCE, rng.randf())


## Stone with cut faces: a ball with flat pieces taken off.
static func boulder(shape_seed: int, detailed: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var cuts: Array[Plane] = []
	for i: int in 13:
		var out := Vector3(rng.randfn(), rng.randfn() * 0.8, rng.randfn()).normalized()
		cuts.append(Plane(out, rng.randf_range(0.52, 0.86)))
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 18 if detailed else 7
	sphere.rings = 10 if detailed else 4
	var stretch := Vector3(rng.randf_range(0.95, 1.3), rng.randf_range(0.65, 0.9), rng.randf_range(0.8, 1.05))
	var faces: PackedVector3Array = sphere.get_faces()
	for i: int in faces.size():
		var p: Vector3 = faces[i]
		for cut: Plane in cuts:
			var over: float = cut.distance_to(p)
			if over > 0.0:
				p -= cut.normal * over
		faces[i] = p * stretch
	var sketch := MeshSketch.new()
	for i: int in range(0, faces.size(), 3):
		var normal: Vector3 = (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		if normal.length() < 0.0001:
			continue
		normal = normal.normalized()
		sketch.triangle(faces[i], faces[i + 1], faces[i + 2], [normal, normal, normal], [Color.WHITE, Color.WHITE, Color.WHITE])
	return sketch.commit()


## One flat card of leaves from root to tip, for creepers and herbs on houses.
## kind as in foliage.gdshader: 1 = needles, 2 = leaves.
static func flat_bough(sketch: MeshSketch, root: Vector3, tip: Vector3, side: Vector3, normal: Vector3, color: Color, kind: float = 1.0) -> void:
	var n: Array[Vector3] = [normal, normal, normal]
	var c: Array[Color] = [color, color, color]
	# The empty border of the pattern is left out: it costs time to draw.
	var low: float = 0.06 if kind == 2.0 else 0.02
	var high: float = 1.0 - low
	sketch.patch([root - side, tip - side, tip + side], [Vector2(low, low), Vector2(low, high), Vector2(high, high)], n, c, kind)
	sketch.patch([root - side, tip + side, root + side], [Vector2(low, low), Vector2(high, high), Vector2(high, low)], n, c, kind)
