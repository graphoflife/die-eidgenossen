class_name LeafTrees
extends RefCounted
## Broad-leaved trees and bushes. Boughs reach from the trunk to the outside of
## the crown, twigs branch off them, and every twig ends in a few leafy sprays.
## Colours, blossom and bare twigs come from the season, see
## shaders/include/plant_seasons.gdshaderinc.

## number = kind in the shader; seed; high = top; from = lowest leaves;
## wide = half width of the crown; belly = where it is widest (small = low);
## trunk = radius (0 = many stems, a bush); trunk_top = where the trunk ends,
## share of the height; boughs; rise = how steeply they climb; twigs per bough;
## spray = size of a leafy piece, cell = its part of the pattern; hang = how
## far the ends droop; rough = bark (-1 birch); fruit = number.
## shape = the crown is made of clouds of leaves instead of boughs and sprays, see
## SHAPES; flat = height of a cloud against the usual one; pieces = bunches of
## leaves on a cloud as wide as half the crown.
## Only where a kind needs it: weep = length of the thin twigs that hang straight
## down from the ends of the boughs; upturn = how far the ends of the boughs bend
## upwards again; gnarl = how crooked the boughs are; tufts = leaves only at the ends of the twigs, gaps between.
const KINDS: Dictionary = {
	beech = {number = 1, seed = 21, high = 12.6, from = 3.0, wide = 3.7, belly = 0.80, trunk = 0.28, trunk_top = 0.80, boughs = 19, rise = 0.75, twigs = 4,
		spray = 1.18, cell = Vector2(0, 0), hang = 0.10, rough = 0.22, bark = Color(0.265, 0.250, 0.215), shape = "dome", flat = 1.00, pieces = 34},
	maple = {number = 2, seed = 34, high = 12.4, from = 2.6, wide = 4.8, belly = 0.80, trunk = 0.36, trunk_top = 0.52, boughs = 20, rise = 0.95, twigs = 4,
		spray = 1.36, cell = Vector2(1, 0), hang = 0.12, rough = 0.75, bark = Color(0.215, 0.180, 0.140), shape = "round", flat = 1.00, pieces = 36},
	alder = {number = 3, seed = 45, high = 10.6, from = 2.0, wide = 2.3, belly = 0.62, trunk = 0.19, trunk_top = 0.95, boughs = 19, rise = 0.55, twigs = 3,
		spray = 1.02, cell = Vector2(0, 0), hang = 0.12, rough = 0.9, bark = Color(0.135, 0.115, 0.100), shape = "loose", flat = 1.00, pieces = 22},
	willow = {number = 4, seed = 52, high = 8.2, from = 1.6, wide = 3.7, belly = 0.70, trunk = 0.42, trunk_top = 0.42, boughs = 17, rise = 1.05, twigs = 4,
		spray = 1.45, cell = Vector2(0, 1), hang = 0.85, rough = 1.0, bark = Color(0.205, 0.170, 0.120), shape = "round", flat = 1.05, pieces = 36},
	cherry = {number = 5, seed = 63, high = 8.4, from = 2.3, wide = 2.7, belly = 0.88, trunk = 0.20, trunk_top = 0.55, boughs = 14, rise = 1.10, twigs = 4,
		spray = 1.0, cell = Vector2(0, 0), hang = 0.10, rough = 0.45, bark = Color(0.190, 0.115, 0.085), fruit = 34, shape = "round", flat = 1.00, pieces = 28},
	pear = {number = 6, seed = 71, high = 9.6, from = 2.0, wide = 2.0, belly = 0.54, trunk = 0.21, trunk_top = 0.86, boughs = 16, rise = 1.45, twigs = 3,
		spray = 0.95, cell = Vector2(0, 0), hang = 0.12, rough = 1.0, bark = Color(0.165, 0.138, 0.110), fruit = 26, shape = "heart", flat = 1.10, pieces = 28},
	apple = {number = 7, seed = 78, high = 5.3, from = 1.7, wide = 3.3, belly = 0.74, trunk = 0.21, trunk_top = 0.38, boughs = 14, rise = 0.30, twigs = 4,
		spray = 0.98, cell = Vector2(0, 0), hang = 0.42, rough = 0.85, bark = Color(0.195, 0.165, 0.130), fruit = 34, gnarl = 0.14, shape = "round", flat = 0.90, pieces = 28},
	birch = {number = 8, seed = 91, high = 11.8, from = 2.8, wide = 2.3, belly = 0.60, trunk = 0.155, trunk_top = 0.97, boughs = 17, rise = 1.25, twigs = 2,
		spray = 0.86, cell = Vector2(0, 0), hang = 0.60, weep = 1.9, rough = -1.0, bark = Color(0.560, 0.545, 0.500), shape = "loose", flat = 1.25, pieces = 20},
	oak = {number = 16, seed = 107, high = 12.4, from = 2.4, wide = 5.5, belly = 0.76, trunk = 0.48, trunk_top = 0.44, boughs = 19, rise = 0.42, twigs = 4,
		spray = 1.50, cell = Vector2(0, 0), hang = 0.10, rough = 1.0, bark = Color(0.180, 0.150, 0.118), gnarl = 0.17, tufts = true, shape = "wide", flat = 0.95, pieces = 36},
	ash = {number = 17, seed = 113, high = 14.2, from = 4.2, wide = 3.2, belly = 0.74, trunk = 0.27, trunk_top = 0.80, boughs = 16, rise = 1.45, twigs = 4,
		spray = 1.40, cell = Vector2(0, 1), hang = 0.22, upturn = 0.16, tufts = true, rough = 0.7, bark = Color(0.235, 0.215, 0.178), shape = "loose", flat = 1.00, pieces = 30},
	lime_tree = {number = 18, seed = 127, high = 13.4, from = 1.2, wide = 3.9, belly = 0.62, trunk = 0.40, trunk_top = 0.70, boughs = 20, rise = 0.90, twigs = 4,
		spray = 1.22, cell = Vector2(0, 0), hang = 0.38, rough = 0.6, bark = Color(0.200, 0.172, 0.138), upturn = 0.15, shape = "heart", flat = 1.05, pieces = 36},
	chestnut = {number = 18, seed = 139, high = 12.4, from = 4.3, wide = 3.9, belly = 0.95, trunk = 0.36, trunk_top = 0.62, boughs = 20, rise = 0.62, twigs = 4,
		spray = 1.42, cell = Vector2(1, 0), hang = 0.20, rough = 0.7, bark = Color(0.190, 0.160, 0.130), shape = "dome", flat = 1.00, pieces = 34},
	grey_alder = {number = 3, seed = 131, high = 8.8, from = 1.4, wide = 2.4, belly = 0.70, trunk = 0.15, trunk_top = 0.92, boughs = 17, rise = 0.70, twigs = 3,
		spray = 1.00, cell = Vector2(0, 0), hang = 0.10, rough = 0.25, bark = Color(0.290, 0.280, 0.250), shape = "loose", flat = 1.00, pieces = 22},
	hazel = {number = 9, seed = 83, high = 3.7, from = 0.5, wide = 1.8, belly = 0.80, trunk = 0.0, trunk_top = 0.05, boughs = 12, rise = 1.4, twigs = 2,
		spray = 0.85, cell = Vector2(0, 0), hang = 0.15, rough = 0.3, bark = Color(0.215, 0.165, 0.110), shape = "round", flat = 1.00, pieces = 20},
}
## Half widths of the crown that differ when it is painted, see PlantStyle.
const PAINTED_WIDE: Dictionary = {beech = 4.6, birch = 2.6}
## Clouds of leaves in a crown, the largest first: x and z from the trunk and w =
## radius as share of the crown's half width, y = height in the crown, 0 to 1.
const SHAPES: Dictionary = {
	dome = [Vector4(0.0, 0.52, 0.0, 0.74), Vector4(0.50, 0.30, 0.25, 0.50), Vector4(-0.50, 0.36, -0.20, 0.52), Vector4(0.12, 0.80, -0.12, 0.50), Vector4(-0.22, 0.22, 0.60, 0.36),
		Vector4(0.30, 0.42, -0.62, 0.36), Vector4(-0.48, 0.66, 0.36, 0.30), Vector4(0.60, 0.62, 0.05, 0.27)],
	wide = [Vector4(-0.22, 0.56, 0.10, 0.54), Vector4(0.52, 0.42, -0.15, 0.46), Vector4(0.12, 0.82, -0.12, 0.42), Vector4(-0.74, 0.34, -0.22, 0.32), Vector4(0.22, 0.26, 0.66, 0.34),
		Vector4(0.80, 0.66, 0.26, 0.22), Vector4(-0.50, 0.84, 0.34, 0.24), Vector4(-0.10, 0.36, -0.74, 0.32)],
	loose = [Vector4(-0.10, 0.44, 0.10, 0.58), Vector4(0.42, 0.20, 0.10, 0.46), Vector4(0.24, 0.66, -0.22, 0.46), Vector4(-0.52, 0.18, -0.10, 0.36), Vector4(0.52, 0.45, -0.18, 0.30),
		Vector4(-0.40, 0.68, 0.16, 0.34), Vector4(0.02, 0.86, 0.04, 0.34), Vector4(0.05, 0.12, 0.60, 0.30), Vector4(0.06, 0.99, 0.0, 0.20)],
	heart = [Vector4(0.0, 0.34, 0.0, 0.74), Vector4(0.44, 0.24, 0.32, 0.50), Vector4(-0.46, 0.28, -0.26, 0.50), Vector4(0.06, 0.64, 0.04, 0.54), Vector4(-0.20, 0.46, 0.55, 0.32),
		Vector4(0.32, 0.48, -0.52, 0.34), Vector4(-0.34, 0.72, -0.12, 0.26), Vector4(0.02, 0.81, 0.0, 0.36)],
	round = [Vector4(0.0, 0.50, 0.0, 0.66), Vector4(0.48, 0.36, 0.20, 0.46), Vector4(-0.46, 0.44, -0.25, 0.48), Vector4(0.08, 0.80, -0.10, 0.42), Vector4(-0.14, 0.24, 0.56, 0.34),
		Vector4(0.34, 0.66, -0.46, 0.28), Vector4(-0.40, 0.74, 0.30, 0.26)],
}
## Height of a cloud against its width, and of its lower half against the upper one.
## The crown of flown() begins so low, metres, and is so bright against the painted trees.
const FLOWN_FROM: float = 1.6
const FLOWN_TINT: float = 0.62
const FLOWN_SPOT: float = 1.36
const CLOUD_HIGH: float = 0.76
const CLOUD_BELOW: float = 0.58
## The one bunch that stands for a cloud then, so large that the crown keeps its outline.
const SPOT: float = 1.42
## Smaller clouds than this share of the crown are left out then: nobody misses them.
const LEAST_SPOT: float = 0.29
## The small clouds of a loose crown need larger ones.
const LOOSE_SPOT: float = 1.68
## Closed core of a crown hundreds of metres away: share of its half width and height.
const CORE := Vector3(0.60, 0.62, 0.60)
const CORE_KNOBBLY: float = 0.20
## Share of bunches that hang loosely outside a cloud, and of those left out for the sky.
const LOOSE: float = 0.16
const GAPS: float = 0.10
## A simple crown keeps one bunch in so many of the near one, or in a small cloud every other
## one, each so much larger. The others shrink away with the distance.
const KEEPS_ONE_IN: int = 3
const SMALL_CLOUD: int = 14
const FAR_GROWTH: float = 1.5
## A tiny crown of more pieces than this is a shadow, which does not change with the distance.
const SHADOW_FROM: int = 20
## Boughs of a bare painted tree in each cloud, near and tiny, and the twigs on each of
## them. A simple tree has only every third of these boughs and every other twig,
## so much thicker.
const WINTER_BOUGHS := Vector2i(7, 1)
const WINTER_TWIGS := Vector2i(4, 0)
const WINTER_GROWTH: float = 1.8
const BLOSSOM_CELL := Vector2(1, 1)


static func near(id: String) -> ArrayMesh:
	return _build(plan_of(id), true)


## Simple crown for everything beyond the detailed trees and for shadows.
static func far(id: String) -> ArrayMesh:
	return _build(plan_of(id), false)


## Only some spots of leaves: 20 big ones for slopes hundreds of metres away,
## more and smaller ones as the shape that throws the shadow.
static func tiny(sprays: int = 20, size: float = 4.3, id: String = "beech", born: int = 2, dies: int = 0) -> ArrayMesh:
	var plan: Dictionary = plan_of(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed
	var sketch := PlantSketch.new()
	var crown := Crown.new(plan)
	sketch.born = 0 if sprays > SHADOW_FROM else born
	sketch.dies = dies
	sketch.strip(Vector3(0, -0.8, 0), crown.middle, 0.30, 0.15, plan.bark, 0.3, 0.0, 0.0)
	if PlantStyle.trees_painted() and plan.has("shape"):
		_spots(sketch, plan, crown, rng, sprays > SHADOW_FROM, 1.0, CORE, LOOSE_SPOT if plan.shape == "loose" else SPOT)
		return sketch.commit()
	for i: int in sprays:
		var from: Vector3 = crown.middle.lerp(crown.surface((i + 0.5) / sprays, i * 2.4), 1.0 - size * 0.15)
		_spray(sketch, plan, crown, from, crown.out(from), size, 0.0, rng)
	return sketch.commit()


## A full round crown for whoever flies over the woods of the country, near by and far
## away alike: the spots of tiny() are loose scraps from close by. Dark thin trunk.
static func flown() -> ArrayMesh:
	var plan: Dictionary = KINDS["beech"].merged({from = FLOWN_FROM}, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed
	var sketch := PlantSketch.new()
	var crown := Crown.new(plan)
	# As tiny(): it can shrink where the full trees stand, see NearWoods.
	sketch.born = 2
	sketch.strip(Vector3(0, -0.8, 0), crown.middle, 0.30, 0.15, Color(plan.bark) * 0.45, 0.3, 0.0, 0.0)
	_spots(sketch, plan, crown, rng, false, FLOWN_TINT, CORE * 0.95, FLOWN_SPOT)
	return sketch.commit()


## Every cloud as a single bunch of leaves; for the shadow as a closed ball, with
## a few bunches around it that let sun spots through.
static func _spots(sketch: PlantSketch, plan: Dictionary, crown: Crown, rng: RandomNumberGenerator, for_shadow: bool, tint: float = 1.0, core: Vector3 = CORE, broad: float = SPOT) -> void:
	if not for_shadow:
		# Without it a tree in the meadow, seen from the pass, is a few loose leaves.
		sketch.heart(crown.middle, crown.half * core, 0.85, func(out: Vector3) -> Color: return Color(clampf(0.60 + 0.45 * out.y, 0.15, 1.0) * 0.8, 1.25 * tint, 0.5, 0.3), 0.0, 0.5, 3, 5, CORE_KNOBBLY)
	for one: Vector4 in SHAPES[plan.shape]:
		var radius: float = one.w * float(plan.wide)
		var half := Vector3(radius, radius * CLOUD_HIGH * float(plan.flat), radius)
		var middle := Vector3(one.x * float(plan.wide), lerpf(float(plan.from) + half.y * CLOUD_BELOW, float(plan.high) - half.y, one.y), one.z * float(plan.wide))
		if not for_shadow and one.w < LEAST_SPOT:
			continue
		if not for_shadow:
			_winter_boughs(sketch, plan, middle, half, crown.middle.lerp(middle, 0.2) - Vector3.UP * half.y * 0.6, rng, false, true, 0.0)
			sketch.clump(middle, crown.out(middle), Color(lerpf(0.45, 1.0, crown.light(middle + Vector3.UP * half.y * 0.6)), rng.randf_range(0.95, 1.15) * tint, rng.randf(), 0.5), radius * broad, plan.cell, 0.0, rng.randf())
			continue
		sketch.heart(middle, half * 0.40, CLOUD_BELOW, func(_out: Vector3) -> Color: return Color.BLACK, 0.0, 0.5, 2, 5)
		for k: int in 4:
			var turn: float = k * 1.57 + one.x * 9.0
			var out := Vector3(cos(turn), 0.35 if k % 2 == 0 else -0.25, sin(turn))
			sketch.clump(middle + out * half * 0.80, out, Color.BLACK, radius * rng.randf_range(0.30, 0.42), plan.cell, 0.0, rng.randf())


## The kind as it grows in this place.
static func plan_of(id: String) -> Dictionary:
	if PlantStyle.trees_painted() and PAINTED_WIDE.has(id):
		return KINDS[id].merged({wide = PAINTED_WIDE[id]}, true)
	return KINDS[id]


## Stretches a tiny crown or a shadow, which many kinds share, to the size of this one.
static func far_scale(id: String, shape: String) -> Vector3:
	var own: Dictionary = plan_of(id)
	var other: Dictionary = plan_of(shape)
	var wide: float = float(own.wide) / float(other.wide)
	return Vector3(wide, float(own.high) / float(other.high), wide)


static func _build(plan: Dictionary, detailed: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed
	var sketch := PlantSketch.new()
	var crown := Crown.new(plan)
	var painted: bool = PlantStyle.trees_painted() and plan.has("shape")
	# Near and simple painted crowns are the same tree, the simple one only has fewer
	# pieces. The older ones are two different trees: one grows out of the other.
	sketch.born = 0 if detailed or painted else 1
	sketch.dies = 2 if not detailed else (0 if painted else 1)
	sketch.turn = 0 if not painted else (1 if detailed else 2)
	var trunk: Curve3D = _trunk(sketch, plan, rng, detailed)
	if painted:
		_clouds(sketch, plan, crown, trunk, rng, detailed)
		sketch.shade_wood(float(plan.from) - 2.2, float(plan.from) + 0.6, Color(0.20, 0.24, 0.31))
		return sketch.commit(detailed)
	var boughs: int = plan.boughs if detailed else 17
	for i: int in boughs:
		var up: float = (i + 0.6) / boughs
		var angle: float = i * 2.4 + rng.randf_range(-0.35, 0.35)
		var target: Vector3 = crown.surface(up, angle) * Vector3(1, 1, 1)
		target = crown.middle.lerp(target, rng.randf_range(0.76, 0.98))
		_bough(sketch, plan, crown, trunk, target, rng, detailed)
	return sketch.commit(detailed)


## The crown as a few clouds of leaves, each at the end of a bough. Every leaf is
## lit as if it lay on the outside of its cloud: one side in the light, one in
## the shade. The same clouds near and far: the simple crown only leaves out some of the
## bunches and twigs. The dice must fall the same way for both.
static func _clouds(sketch: PlantSketch, plan: Dictionary, crown: Crown, trunk: Curve3D, rng: RandomNumberGenerator, detailed: bool) -> void:
	var wide: float = plan.wide
	var places: Array[Vector3] = []
	var halves: Array[Vector3] = []
	for one: Vector4 in SHAPES[plan.shape]:
		var radius: float = one.w * wide
		var half := Vector3(radius, radius * CLOUD_HIGH * float(plan.flat), radius)
		halves.append(half)
		places.append(Vector3(one.x * wide, lerpf(float(plan.from) + half.y * CLOUD_BELOW, float(plan.high) - half.y, one.y), one.z * wide))
	for i: int in places.size():
		var middle: Vector3 = places[i]
		var half: Vector3 = halves[i]
		sketch.phase = (i + 0.5) / places.size()
		var long: float = Vector2(middle.x, middle.z).length() + half.x * 0.5
		_limb(sketch, plan, trunk, middle, long, detailed)
		var swinging: float = long * 0.75
		_winter_boughs(sketch, plan, middle, half, Vector3(middle.x * 0.55, middle.y - half.y * 0.75, middle.z * 0.55), RandomNumberGenerator.new(), detailed, false, swinging)
		var above: float = clampf((middle.y - float(plan.from)) / (float(plan.high) - float(plan.from)), 0.0, 1.0)
		var light := func(out: Vector3) -> float:
			return clampf(0.32 + 0.36 * out.y + 0.24 * above + 0.20 * out.dot((middle - crown.middle).normalized()), 0.04, 1.0)
		sketch.heart(middle, half * 0.70, CLOUD_BELOW, func(out: Vector3) -> Color: return Color(light.call(out) * 0.55, 1.0, 0.5, 0.3), swinging, rng.randf(), 3, 5)
		# A small cloud needs fewer bunches, not as few as its size says.
		var pieces: int = maxi(int(float(plan.pieces) * pow(half.x / wide * 2.0, 1.3) * 1.6), 8)
		var size: float = lerpf(half.x, wide * 0.5, 0.45) * 0.37
		for k: int in pieces:
			# Evenly over the ball, with a little chance.
			var y: float = 1.0 - 2.0 * (k + 0.5) / pieces
			var turn: float = k * 2.39996 + rng.randf_range(-0.25, 0.25)
			var out := Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
			var dice: float = rng.randf()
			var loose: bool = dice < LOOSE
			var at: Vector3 = out * half * (rng.randf_range(1.04, 1.24) if loose else rng.randf_range(0.72, 0.98))
			at.y *= CLOUD_BELOW if out.y < 0.0 else 1.0
			at += middle
			# Inside a neighbour nobody would see it.
			var hidden: bool = dice > 1.0 - GAPS
			for other: int in places.size():
				var off: Vector3 = (at - places[other]) / halves[other]
				off.y /= CLOUD_BELOW if off.y < 0.0 else 1.0
				hidden = hidden or other != i and off.length() < 0.70
			var luck: float = rng.randf()
			if hidden:
				continue
			var keeps: bool = k % (2 if pieces < SMALL_CLOUD else KEEPS_ONE_IN) == 0
			var color := Color(light.call(out), rng.randf_range(0.88, 1.12), rng.randf(), 0.8)
			var broad: float = size * (rng.randf_range(0.45, 0.70) if loose else rng.randf_range(0.80, 1.20))
			if not detailed and not keeps:
				continue
			sketch.dies = 2 if not detailed else 1
			if detailed and plan.has("fruit") and k % 9 == 4:
				sketch.fruit(middle + out * half * 1.06, 0.045 if plan.number == 7 else (0.040 if plan.number == 6 else 0.022), swinging, luck)
			if keeps:
				sketch.dies = 0 if detailed else 2
				sketch.near_share = 1.0 / FAR_GROWTH
			sketch.clump(at, (out / half).normalized(), color, broad * (FAR_GROWTH if keeps else 1.0), plan.cell, swinging, luck, PlantSketch.clump_parts.x if detailed else PlantSketch.clump_parts.y)
			sketch.near_share = 1.0
		sketch.dies = 0 if detailed else 2


## What is left of a cloud in winter: boughs that rise out of its limb and fork into
## fine twigs. They fill the shape of the cloud and are not drawn while it has leaves.
## from_afar = only a few thick ones and a limb of their own.
static func _winter_boughs(sketch: PlantSketch, plan: Dictionary, middle: Vector3, half: Vector3, from: Vector3, rng: RandomNumberGenerator, detailed: bool, from_afar: bool, swinging: float) -> void:
	rng.seed = hash(middle)
	var fine: float = 0.140 if from_afar else 0.060
	var count: int = WINTER_BOUGHS.y if from_afar else WINTER_BOUGHS.x
	var twigs: int = WINTER_TWIGS.y if from_afar else WINTER_TWIGS.x
	var usual: int = sketch.dies
	if from_afar:
		# The others have a real limb here.
		sketch.bare_twig(Vector3(0, minf(middle.y - half.y, from.y), 0), middle, fine * 1.5, fine, plan.bark, 0.0, swinging * 0.5)
	for i: int in count:
		var y: float = lerpf(0.95, -0.25, (i + 0.5) / count)
		var turn: float = i * 2.39996 + rng.randf_range(-0.4, 0.4)
		var wide: float = sqrt(1.0 - y * y)
		var tip: Vector3 = middle + Vector3(cos(turn) * wide, y, sin(turn) * wide) * half * rng.randf_range(0.85, 1.08)
		var root: Vector3 = from.lerp(middle, rng.randf_range(0.0, 0.9))
		var knee: Vector3 = root.lerp(tip, 0.5) + Vector3(tip.x - root.x, 0, tip.z - root.z) * 0.14 - Vector3.UP * half.y * 0.10
		var stays: bool = from_afar or i % 3 == 0
		for k: int in range(-2, twigs):
			var a: Vector3 = root if k == -2 else knee
			var b: Vector3 = knee if k == -2 else tip
			var thick: Vector2 = Vector2(1.0, 0.65) if k == -2 else Vector2(0.65, 0.30)
			var swings: Vector2 = Vector2(0.5, 0.8) if k == -2 else Vector2(0.8, 1.0)
			if k >= 0:
				a = knee.lerp(tip, (k + 0.3) / twigs)
				var way: Vector3 = ((tip - knee).normalized() + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 0.8), rng.randf_range(-1, 1)) * 0.9).normalized()
				b = a + way * half.x * rng.randf_range(0.28, 0.50)
				thick = Vector2(0.42, 0.20)
				swings = Vector2.ONE
			var keeps: bool = from_afar or stays and (k < 0 or k % 2 == 0)
			if not (detailed or keeps):
				continue
			if not from_afar:
				sketch.dies = 1 if not keeps else usual
				sketch.near_share = 1.0 / WINTER_GROWTH if keeps else 1.0
			thick *= fine * (WINTER_GROWTH if keeps and not from_afar else 1.0)
			sketch.bare_twig(a, b, thick.x, thick.y, plan.bark, swinging * swings.x, swinging * swings.y)
	sketch.dies = usual
	sketch.near_share = 1.0


## Bough from the trunk into the middle of a cloud.
static func _limb(sketch: PlantSketch, plan: Dictionary, trunk: Curve3D, to: Vector3, long: float, detailed: bool) -> void:
	var root := Vector3(0, -0.2, 0)
	if float(plan.trunk) > 0.0:
		root = trunk.sample_baked(clampf(to.y - long * (0.45 + float(plan.rise) * 0.5), float(plan.from) * 0.7, trunk.get_baked_length() - 1.6) + 0.7)
	var thick: float = clampf(float(plan.trunk) * 0.42, 0.03, 0.17)
	var knee: Vector3 = root.lerp(to, 0.5) + Vector3(to.x, 0, to.z) * 0.10 - Vector3.UP * long * 0.05
	sketch.tube(PackedVector3Array([root, knee, to]), PackedFloat32Array([thick, thick * 0.55, thick * 0.12]), 5 if detailed else 3, plan.bark, plan.rough, PackedFloat32Array([0.0, long * 0.25, long * 0.75]))


## Trunk with a spreading foot and slight bends. Returns its line.
static func _trunk(sketch: PlantSketch, plan: Dictionary, rng: RandomNumberGenerator, detailed: bool) -> Curve3D:
	var line := Curve3D.new()
	line.bake_interval = 0.3
	var thick: float = plan.trunk
	var top: float = float(plan.high) * float(plan.trunk_top)
	if PlantStyle.trees_painted() and plan.has("shape"):
		# It ends unseen inside the largest cloud.
		top = lerpf(plan.from, plan.high, (SHAPES[plan.shape][0] as Vector4).y)
	if thick <= 0.0:
		line.add_point(Vector3(0, -0.2, 0))
		line.add_point(Vector3(0, 0.1, 0))
		return line
	var points := PackedVector3Array([Vector3(0, -0.7, 0), Vector3(0, 0.02, 0), Vector3(0, 0.35, 0), Vector3(0, 1.0, 0)])
	var radii := PackedFloat32Array([thick * 2.3, thick * 1.65, thick * 1.18, thick])
	# A painted trunk is the same line near and simple, or it would jump aside.
	var same: bool = PlantStyle.trees_painted() and plan.has("shape")
	var pieces: int = 5 if detailed or same else 2
	var at := Vector2.ZERO
	for i: int in pieces:
		var t: float = (i + 1.0) / pieces
		at += Vector2(rng.randfn(), rng.randfn()) * top * 0.022
		points.append(Vector3(at.x, lerpf(1.0, top, t), at.y))
		radii.append(thick * lerpf(0.98, 0.16 if float(plan.trunk_top) > 0.6 else 0.42, pow(t, 1.15)))
	if not detailed and not same:
		points.remove_at(2)
		radii.remove_at(2)
	sketch.tube(points, radii, 8 if detailed else (5 if same else 4), plan.bark, plan.rough, PackedFloat32Array(), PackedFloat32Array([0.42, 0.30, 0.10]) if detailed or same else PackedFloat32Array())
	for point: Vector3 in points:
		line.add_point(point)
	return line


static func _bough(sketch: PlantSketch, plan: Dictionary, crown: Crown, trunk: Curve3D, target: Vector3, rng: RandomNumberGenerator, detailed: bool) -> void:
	var flat: float = Vector2(target.x, target.z).length()
	var top: float = float(plan.high) * float(plan.trunk_top)
	var leaves_at: float = clampf(target.y - flat * float(plan.rise), minf(float(plan.from) * 0.8, top), top * 0.97)
	var root: Vector3 = trunk.sample_baked(leaves_at + 0.7) if float(plan.trunk) > 0.0 else Vector3(rng.randf_range(-0.22, 0.22), -0.2, rng.randf_range(-0.22, 0.22))
	var long: float = root.distance_to(target)
	# First steeply up, then outwards; the end gives way to its weight.
	var knee: Vector3 = root.lerp(target, 0.45) + Vector3.UP * long * (0.10 + 0.10 * float(plan.rise)) + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * long * float(plan.get("gnarl", 0.06))
	var tip: Vector3 = target - Vector3.UP * long * 0.10 * float(plan.hang)
	if plan.has("upturn"):
		knee -= Vector3.UP * long * float(plan.upturn)
		tip += Vector3.UP * long * float(plan.upturn) * 0.6
	var points := PackedVector3Array()
	var swings := PackedFloat32Array()
	var radii := PackedFloat32Array()
	var pieces: int = 3 if detailed else 2
	var thick: float = clampf(long * 0.020, 0.03, maxf(float(plan.trunk) * 0.50, 0.035))
	for i: int in pieces + 1:
		var t: float = float(i) / pieces
		points.append(root.lerp(knee, t).lerp(knee.lerp(tip, t), t))
		swings.append(t * t * long)
		radii.append(thick * lerpf(1.0, 0.24, t))
	sketch.phase = rng.randf()
	if detailed:
		sketch.tube(points, radii, 3, plan.bark, plan.rough, swings)
	else:
		sketch.strip(root, points[1], thick * 1.2, thick * 0.6, plan.bark, plan.rough, 0.0, swings[1])
		# Few pieces must fill the crown as well as the many near by, or a tree would
		# suddenly turn thin when its simple shape takes over.
		for i: int in 5:
			var t: float = rng.randf_range(0.38, 1.0)
			var from: Vector3 = root.lerp(knee, t).lerp(knee.lerp(tip, t), t)
			var way: Vector3 = ((from - crown.middle).normalized() * 0.8 + Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()) * 0.75).normalized()
			_spray(sketch, plan, crown, from - way * 0.8 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * float(plan.spray) * 0.38, way, float(plan.spray) * rng.randf_range(1.65, 2.15), t * t * long, rng)
		if plan.has("weep"):
			for i: int in 2:
				var from: Vector3 = knee.lerp(tip, 0.6 + 0.4 * i)
				_spray(sketch, plan, crown, from, Vector3(rng.randfn() * 0.12, -1.0, rng.randfn() * 0.12), float(plan.weep) * rng.randf_range(0.8, 1.2), long, rng)
		return
	var twigs: int = plan.twigs
	for i: int in twigs + 1:
		var t: float = lerpf(0.42, 1.0, float(i) / twigs)
		var from: Vector3 = root.lerp(knee, t).lerp(knee.lerp(tip, t), t)
		var way: Vector3 = (tip - knee).normalized()
		var away: float = (0.9 if i % 2 == 0 else -0.9) * (1.0 if i < twigs else 0.15)
		way = (way + way.cross(Vector3.UP).normalized() * away + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.28 + (from - crown.middle).normalized() * 0.35).normalized()
		var reach: float = float(plan.wide) * lerpf(0.36, 0.22, t) * rng.randf_range(0.8, 1.25)
		var end: Vector3 = from + way * reach
		var swinging: float = t * t * long
		if i < twigs:
			sketch.strip(from, end, thick * 0.42, 0.010, plan.bark, plan.rough, swinging, swinging + reach * 0.5)
		if plan.has("weep"):
			_weep(sketch, plan, crown, end, swinging + reach * 0.5, rng)
		for k: int in 4 if i == twigs else (2 if plan.has("weep") else 3):
			var s: float = ([0.98, 0.90, 0.80, 0.96] if plan.has("tufts") else [0.95, 0.60, 0.18, 0.75])[k]
			var turned: Vector3 = (way * (1.0 if k == 0 else 0.55) + Vector3(rng.randfn(), rng.randfn() * 0.75 + 0.12, rng.randfn()) * 0.62).normalized()
			_spray(sketch, plan, crown, from.lerp(end, s), turned, float(plan.spray) * rng.randf_range(0.85, 1.28), swinging + reach * 0.5 * s, rng)
	if plan.has("fruit"):
		for i: int in ceili(float(plan.fruit) / float(plan.boughs)):
			var hangs: Vector3 = tip + Vector3(rng.randfn(), rng.randfn() - 0.3, rng.randfn()) * 0.50
			sketch.fruit(hangs, 0.045 if plan.number == 7 else (0.040 if plan.number == 6 else 0.022), long, rng.randf())


## Thin twigs that hang from the end of a bough, leaves along them.
static func _weep(sketch: PlantSketch, plan: Dictionary, crown: Crown, from: Vector3, swinging: float, rng: RandomNumberGenerator) -> void:
	var long: float = float(plan.weep) * rng.randf_range(0.55, 1.15)
	var out: Vector3 = crown.out(from) * Vector3(1, 0, 1)
	var end: Vector3 = from + out * long * 0.16 + Vector3.DOWN * long
	end.y = maxf(end.y, 1.5)
	sketch.strip(from, end, 0.012, 0.005, plan.bark * 0.45, 0.3, swinging, swinging + long * 0.6)
	for k: int in 2:
		_spray(sketch, plan, crown, from.lerp(end, 0.12 + 0.46 * k), (end - from).normalized(), long * rng.randf_range(0.50, 0.66), swinging + long * 0.3 * (k + 1), rng)


## One leafy piece. Its light belongs to the whole crown: bright on top and
## outside, dark inside, so the card itself does not look flat.
static func _spray(sketch: PlantSketch, plan: Dictionary, crown: Crown, root: Vector3, way: Vector3, size: float, swinging: float, rng: RandomNumberGenerator) -> void:
	way = (way + Vector3.DOWN * float(plan.hang) * rng.randf_range(0.7, 1.5)).normalized()
	var tip: Vector3 = root + way * size
	# Leaves turn their faces to the sky, each piece a little differently.
	var face: Vector3 = (Vector3.UP * 0.7 + crown.out(tip) * 0.6 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.55).normalized()
	var side: Vector3 = way.cross(face).normalized() * size * 0.40
	var tint: float = rng.randf_range(0.88, 1.12)
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var lift: Vector3 = face * size * 0.09
	for at: Vector3 in [root - side, root + side, tip - side, tip + side]:
		var bump: Vector3 = side.normalized() * (0.35 if normals.size() % 2 == 1 else -0.35)
		normals.append((crown.out(at) * 0.75 + face * 0.40 + bump + Vector3.UP * 0.12).normalized())
	for at: Vector3 in [root, tip]:
		colors.append(Color(crown.light(at), tint, rng.randf(), 0.25 if at == root else 1.0))
	# The pattern keeps a border free, which would only cost time to draw.
	sketch.card(root, tip, side, normals, colors, PlantSketch.SPRAY, Rect2(Vector2(plan.cell) * 0.5 + Vector2(0.035, 0.006), Vector2(0.43, 0.488)), swinging, rng.randf(), lift if size < 2.0 and rng.randf() < 0.25 else Vector3.ZERO)


## The outer shape of a crown.
class Crown:
	var middle: Vector3
	var half: Vector3
	var _belly: float

	func _init(plan: Dictionary) -> void:
		middle = Vector3(0, lerpf(plan.from, plan.high, 0.48), 0)
		half = Vector3(plan.wide, (float(plan.high) - float(plan.from)) * 0.5, plan.wide)
		_belly = plan.belly

	func surface(up: float, angle: float) -> Vector3:
		var wide: float = half.x * pow(sin(PI * pow(clampf(up * 0.90 + 0.06, 0.0, 1.0), _belly)), 0.62)
		return Vector3(cos(angle) * wide, middle.y + half.y * (up * 1.96 - 0.92), sin(angle) * wide)

	func out(at: Vector3) -> Vector3:
		return ((at - middle) / half + Vector3(0, 0.05, 0)).normalized()

	func light(at: Vector3) -> float:
		var away: Vector3 = (at - middle) / half
		var outside: float = smoothstep(0.25, 1.05, away.length())
		return clampf(0.08 + 0.52 * outside * (0.62 + 0.38 * away.y) + 0.34 * clampf(away.y * 0.5 + 0.5, 0.0, 1.0), 0.0, 1.0)
