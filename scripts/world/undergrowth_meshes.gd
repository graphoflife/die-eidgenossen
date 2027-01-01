class_name UndergrowthMeshes
extends RefCounted
## Small plants and dead wood of the forest floor, about life size.

const FERN := Color(0.070, 0.190, 0.030)
const GARLIC := Color(0.040, 0.150, 0.026)
const MOSS := Color(0.078, 0.122, 0.022, 0.03)
const DEAD_WOOD := Color(0.150, 0.112, 0.082, 0.0)
const PETAL := Color(0.52, 0.53, 0.51, 0.4)


## Fronds in a funnel, arching outwards.
static func fern() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var sketch := PlantSketch.new()
	const FRONDS: int = 10
	const PIECES: int = 3
	var cell: Rect2 = FlowerMeshes.cell_of(FlowerMeshes.FERN)
	for i: int in FRONDS:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + rng.randf_range(-0.35, 0.35)) / FRONDS)
		var long: float = rng.randf_range(0.55, 1.0)
		var side: Vector3 = (out.cross(Vector3.UP) + Vector3.UP * rng.randf_range(-0.25, 0.25)).normalized() * long * 0.20
		var rise: float = rng.randf_range(0.80, 1.35)
		var tint: float = rng.randf_range(0.8, 1.25)
		var last := Vector3.ZERO
		for k: int in PIECES:
			var t: float = float(k + 1) / PIECES
			# Up at first, then over in one soft arc.
			var next: Vector3 = out * long * (0.30 * t + 0.70 * t * t) + Vector3.UP * long * rise * (t - 0.64 * t * t)
			var normal: Vector3 = (Vector3.UP + out * (t - 0.4)).normalized()
			var part := Rect2(cell.position + Vector2(0, cell.size.y * float(k) / PIECES), Vector2(cell.size.x, cell.size.y / PIECES))
			sketch.card(last, next, side, PackedVector3Array([normal, normal, normal, normal]),
					PackedColorArray([Color(FERN * lerpf(0.35, 1.35, float(k) / PIECES) * tint, float(k) / PIECES), Color(FERN * lerpf(0.35, 1.35, t) * tint, t)]), PlantSketch.HERB, part, 0.0, 0.5)
			last = next
	return sketch.commit()


## A patch of broad fresh leaves with flowers: wild garlic, or with fewer
## leaves wood anemones and liverleaf.
static func flower_carpet(leaves: int, flowers: int, tall: float, petal: Color = PETAL) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + leaves + flowers
	var sketch := PlantSketch.new()
	var head: Dictionary = {head = FlowerMeshes.SIX_PETALS, petal = petal, size = 0.034, cup = 0.22}
	for i: int in leaves:
		var root := Vector3(rng.randfn(0.0, 0.30), 0.0, rng.randfn(0.0, 0.30))
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var long: float = tall * rng.randf_range(0.8, 1.3)
		var tint: float = rng.randf_range(0.75, 1.3)
		var tip: Vector3 = root + out * long * rng.randf_range(0.45, 0.8) + Vector3.UP * long * 0.72
		var normal: Vector3 = (Vector3.UP + out * 0.25).normalized()
		sketch.card(root, tip, out.cross(Vector3.UP) * long * 0.32, PackedVector3Array([normal, normal, normal, normal]),
				PackedColorArray([Color(GARLIC * 0.5 * tint, 0.1), Color(GARLIC * 1.5 * tint, 0.7)]), PlantSketch.HERB, FlowerMeshes.cell_of(FlowerMeshes.BROAD_LEAF), 0.0, 0.5, Vector3.UP * long * 0.16 if i % 2 == 0 else Vector3.ZERO)
	for i: int in flowers:
		var root := Vector3(rng.randfn(0.0, 0.30), 0.0, rng.randfn(0.0, 0.30))
		var top: Vector3 = root + Vector3(rng.randfn(0.0, 0.03), tall * rng.randf_range(0.95, 1.35), rng.randfn(0.0, 0.03))
		FlowerMeshes.stalk(sketch, root, top)
		if tall > 0.2:
			# Garlic carries a loose ball of small stars.
			for k: int in 2:
				var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, k * 1.6) * 0.034
				sketch.card(top - Vector3.UP * 0.040, top + Vector3.UP * 0.024, side, PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]), PackedColorArray([petal, petal]), PlantSketch.HERB,
						FlowerMeshes.cell_of(FlowerMeshes.UMBEL), 0.0, 0.5)
		else:
			FlowerMeshes.blossom(sketch, top, (Vector3.UP + Vector3(rng.randfn(), 0, rng.randfn()) * 0.3).normalized(), head, 6, rng.randf())
	return sketch.commit()


## Bunches of leaves around a dark middle.
static func _leafy_dome(sketch: PlantSketch, rng: RandomNumberGenerator, twigs: int, wide: float, high: float, size: float) -> void:
	sketch.heart(Vector3(0, high * 0.30, 0), Vector3(wide * 0.72, high * 0.52, wide * 0.72), 1.0, func(out: Vector3) -> Color: return Color(0.12 + 0.20 * out.y, 1.0, 0.5, 0.2), 0.02, 0.5, 3, 7)
	for i: int in twigs * 2:
		var angle: float = i * 2.4
		var away: float = sqrt((i + 0.5) / (twigs * 2.0))
		var out := Vector3(cos(angle) * away, sqrt(1.0 - away * away * 0.92), sin(angle) * away)
		sketch.phase = rng.randf()
		sketch.clump(Vector3(out.x * wide * 0.86, out.y * high * 0.80, out.z * wide * 0.86), (out + Vector3.UP * 0.3).normalized(),
				Color(0.22 + 0.62 * out.y, rng.randf_range(0.88, 1.12), rng.randf(), 0.6), size * rng.randf_range(0.55, 0.80), Vector2.ZERO, 0.02, rng.randf(), PlantSketch.clump_parts.y)


## Leafy twigs, each a flat piece.
static func _sprays(sketch: PlantSketch, rng: RandomNumberGenerator, twigs: int, wide: float, high: float, size: float) -> void:
	var ends: Array[Array] = _twigs(twigs, wide, high)
	for i: int in twigs:
		var angle: float = i * 2.4
		var away: float = sqrt((i + 0.5) / twigs)
		var out := Vector3(cos(angle), 0, sin(angle))
		var root: Vector3 = ends[i][0]
		var tip: Vector3 = ends[i][1]
		var along: Vector3 = (tip - root).normalized()
		var side: Vector3 = along.cross((Vector3.UP + out * rng.randf_range(-0.6, 0.6) + Vector3.RIGHT * 0.01).normalized()).normalized() * size * 0.42
		var normal: Vector3 = (out * away + Vector3.UP * 0.8).normalized()
		sketch.phase = rng.randf()
		sketch.card(root, tip, side, PackedVector3Array([normal, normal, (normal + side).normalized(), (normal - side).normalized()]),
				PackedColorArray([Color(0.15, 1.0, rng.randf(), 0.1), Color(0.95, rng.randf_range(0.85, 1.15), rng.randf(), 0.8)]), PlantSketch.SPRAY, Rect2(0.035, 0.006, 0.43, 0.488), 0.0, rng.randf())


## Low bush: a dome of leaves, coloured by the season like the trees.
static func low_bush(twigs: int, wide: float, high: float, size: float, berries: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + twigs
	var sketch := PlantSketch.new()
	if PlantStyle.trees_painted():
		_leafy_dome(sketch, rng, twigs, wide, high, size)
	else:
		_sprays(sketch, rng, twigs, wide, high, size)
	for i: int in berries:
		var angle: float = rng.randf() * TAU
		var away: float = rng.randf_range(0.35, 0.95)
		var at := Vector3(cos(angle) * wide * away, high * (1.12 - 0.62 * away), sin(angle) * wide * away)
		for k: int in 3:
			sketch.fruit(at + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.022, 0.011, 0.05, rng.randf())
	return sketch.commit()


## Mountain pine: crooked stems on the ground with upright tufts of needles.
static func mountain_pine() -> ArrayMesh:
	return _needle_shrub(94, 9, 1.0, 1.0, PackedColorArray([Color(0.022, 0.056, 0.024, 0.2), Color(0.078, 0.172, 0.044, 0.9)]))


## Dwarf juniper: a low, dense, blue-green mat.
static func juniper() -> ArrayMesh:
	return _needle_shrub(97, 11, 0.62, 0.34, PackedColorArray([Color(0.026, 0.054, 0.036, 0.1), Color(0.088, 0.160, 0.092, 0.5)]))


## wide and high: compared with a mountain pine. colors: inside, tips.
static func _needle_shrub(shape_seed: int, stems: int, wide: float, high: float, colors: PackedColorArray) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var sketch := PlantSketch.new()
	for i: int in stems:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var long: float = rng.randf_range(0.9, 1.7) * wide
		var points := PackedVector3Array([Vector3(0, -0.1, 0), out * long * 0.45 + Vector3.UP * 0.16 * high, out * long + Vector3.UP * rng.randf_range(0.5, 1.1) * high])
		sketch.phase = rng.randf()
		sketch.tube(points, PackedFloat32Array([0.07, 0.05, 0.018]), 4, Color(0.150, 0.118, 0.092), 0.8, PackedFloat32Array([0.0, 0.1, 0.3]))
		for k: int in 6:
			var from: Vector3 = points[1].lerp(points[2], rng.randf_range(0.05, 1.0))
			var way: Vector3 = (Vector3.UP * 1.1 * high + out * 0.5 + Vector3(rng.randfn(), rng.randfn() * 0.3, rng.randfn()) * 0.55).normalized()
			var reach: float = rng.randf_range(0.32, 0.60) * lerpf(1.0, wide, 0.6)
			var side: Vector3 = way.cross(Vector3(rng.randfn(), 0.2, rng.randfn()).normalized()).normalized() * reach * 0.34
			var up: Vector3 = (way + Vector3.UP * 0.4).normalized()
			for edge: float in [-1.0, 1.0]:
				sketch.flap(from, from + way * reach, side * edge, edge, PackedVector3Array([up, up, (up + side.normalized() * edge).normalized()]), colors, 0.3, rng.randf())
	return sketch.commit()


## Fallen leaves on the ground, curled a little.
static func litter() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	var sketch := PlantSketch.new()
	const SHADES: Array[Color] = [Color(0.36, 0.155, 0.020), Color(0.45, 0.285, 0.022), Color(0.29, 0.085, 0.018), Color(0.21, 0.115, 0.045), Color(0.40, 0.200, 0.020)]
	for i: int in 34:
		var at := Vector3(rng.randfn(0.0, 0.62), rng.randf_range(0.012, 0.034), rng.randfn(0.0, 0.62))
		var way: Vector3 = (Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) + Vector3.UP * rng.randf_range(-0.10, 0.22)).normalized()
		var long: float = rng.randf_range(0.050, 0.082)
		var side: Vector3 = (way.cross(Vector3.UP).normalized() + Vector3.UP * rng.randf_range(-0.3, 0.3)) * long * 0.52
		var color := Color(SHADES[rng.randi() % SHADES.size()] * rng.randf_range(0.75, 1.2), 0.03)
		var up: Vector3 = (Vector3.UP + Vector3(rng.randfn(), 0, rng.randfn()) * 0.25).normalized()
		sketch.card(at - way * long * 0.5, at + way * long * 0.5, side, PackedVector3Array([up, up, up, up]), PackedColorArray([color, color]), PlantSketch.HERB,
				FlowerMeshes.cell_of(FlowerMeshes.BROAD_LEAF), 0.0, 0.5)
	return sketch.commit()


## Ceps, the mushrooms of autumn: thick pale stem, chestnut cap.
static func ceps() -> ArrayMesh:
	return _mushrooms(31, 4, 0.24, [Vector2(0.15, 0.66), Vector2(0.52, 0.70), Vector2(0.50, 0.86), Vector2(0.32, 1.04), Vector2(0.0, 1.10)],
			Color(0.50, 0.41, 0.28, 0.03), Color(0.46, 0.42, 0.24, 0.03), Color(0.200, 0.085, 0.032, 0.03))


## Fly agaric: slender white stem, flat red cap with white crumbs.
static func fly_agaric() -> ArrayMesh:
	return _mushrooms(33, 3, 0.10, [Vector2(0.08, 0.78), Vector2(0.50, 0.80), Vector2(0.46, 0.90), Vector2(0.26, 1.02), Vector2(0.0, 1.06)],
			Color(0.50, 0.48, 0.42, 0.03), Color(0.50, 0.47, 0.38, 0.03), Color(0.400, 0.024, 0.012, 0.03), 11)


## Chanterelles: small egg-yellow funnels, many together in the moss.
static func chanterelles() -> ArrayMesh:
	return _mushrooms(35, 9, 0.12, [Vector2(0.13, 0.35), Vector2(0.24, 0.72), Vector2(0.52, 0.96), Vector2(0.46, 1.02), Vector2(0.0, 0.80)],
			Color(0.46, 0.27, 0.020, 0.03), Color(0.44, 0.25, 0.015, 0.03), Color(0.48, 0.27, 0.012, 0.03), 0, 0.5)


## A group of mushrooms. rings: outline of the cap (radius, height) for a
## mushroom 1 high, from the stem over the rim to the middle.
static func _mushrooms(shape_seed: int, count: int, stem: float, rings: Array[Vector2], stem_color: Color, below: Color, cap: Color, crumbs: int = 0, small: float = 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var sketch := PlantSketch.new()
	const SIDES: int = 9
	var up := Vector3.UP
	for i: int in count:
		var root := Vector3(rng.randfn(0.0, 0.15), 0.0, rng.randfn(0.0, 0.15))
		var tall: float = rng.randf_range(0.07, 0.14) * small
		for k: int in 5:
			var a: Vector3 = Vector3.RIGHT.rotated(up, TAU * k / 5)
			var b: Vector3 = Vector3.RIGHT.rotated(up, TAU * (k + 1) / 5)
			var top: Vector3 = root + up * tall * (rings[0].y + 0.06)
			sketch.triangle([root + a * tall * stem - up * 0.02, top + a * tall * stem * 0.7, top + b * tall * stem * 0.7], [a, a, b], [stem_color * 0.8, stem_color, stem_color])
			sketch.triangle([root + a * tall * stem - up * 0.02, top + b * tall * stem * 0.7, root + b * tall * stem - up * 0.02], [a, b, b], [stem_color * 0.8, stem_color, stem_color * 0.8])
		for r: int in 4:
			var color: Color = below if r == 0 else cap * lerpf(0.8, 1.25, r / 3.0)
			color.a = 0.03
			var rise: float = [-1.0, 0.2, 0.9, 3.0][r]
			for k: int in SIDES:
				var a: Vector3 = Vector3.RIGHT.rotated(up, TAU * k / SIDES)
				var b: Vector3 = Vector3.RIGHT.rotated(up, TAU * (k + 1) / SIDES)
				var low: Vector2 = rings[r] * tall
				var high: Vector2 = rings[r + 1] * tall
				var na: Vector3 = (a + up * rise).normalized()
				var nb: Vector3 = (b + up * rise).normalized()
				sketch.triangle([root + a * low.x + up * low.y, root + a * high.x + up * high.y, root + b * high.x + up * high.y], [na, na, nb], [color, color, color])
				sketch.triangle([root + a * low.x + up * low.y, root + b * high.x + up * high.y, root + b * low.x + up * low.y], [na, nb, nb], [color, color, color])
		for k: int in crumbs:
			var away: float = sqrt((k + 0.5) / crumbs) * 0.40
			var out: Vector3 = Vector3.RIGHT.rotated(up, k * 2.4)
			var at: Vector3 = root + (out * away + up * (1.075 - away * away * 0.85)) * tall
			var wide: float = tall * 0.045
			sketch.triangle([at - out * wide, at + out.cross(up) * wide, at + out * wide], [up, up, up], [Color(0.5, 0.49, 0.44, 0.03), Color(0.5, 0.49, 0.44, 0.03), Color(0.5, 0.49, 0.44, 0.03)])
	return sketch.commit()


## Morels: the mushrooms of April. Pale stem, honeycombed brown cap.
static func morels() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var sketch := MeshSketch.new()
	const SIDES: int = 7
	for i: int in 5:
		var root := Vector3(rng.randfn(0.0, 0.17), 0.0, rng.randfn(0.0, 0.17))
		var tall: float = rng.randf_range(0.09, 0.16)
		sketch.stick(root - Vector3.UP * 0.02, root + Vector3.UP * tall * 0.5, tall * 0.17, tall * 0.14, 5, Color(0.62, 0.52, 0.36, 0.03))
		var rings: Array[Vector2] = [Vector2(0.16, 0.40), Vector2(0.33, 0.55), Vector2(0.27, 0.90), Vector2(0.02, 1.20)]
		for r: int in 3:
			for k: int in SIDES:
				var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / SIDES)
				var b: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / SIDES)
				var low: Vector2 = rings[r] * tall
				var high: Vector2 = rings[r + 1] * tall
				# Pits and ribs in turn.
				var one := Color(0.300, 0.180, 0.070, 0.03) if (k + r) % 2 == 0 else Color(0.090, 0.050, 0.025, 0.03)
				var two := Color(0.300, 0.180, 0.070, 0.03) if (k + r) % 2 == 1 else Color(0.120, 0.070, 0.032, 0.03)
				var up := Vector3.UP
				sketch.triangle(root + a * low.x + up * low.y, root + a * high.x + up * high.y, root + b * high.x + up * high.y, [a, a, b], [one, two, one])
				sketch.triangle(root + a * low.x + up * low.y, root + b * high.x + up * high.y, root + b * low.x + up * low.y, [a, b, b], [one, one, two])
	return sketch.commit()


## Uneven outline of a cushion, about 1.
static func _ragged(k: int, ring: int, hump: int) -> float:
	return 1.0 + 0.16 * sin(k * 2.3 + hump * 1.7 + ring) + 0.12 * sin(k * 4.1 + hump)


## Soft cushion of moss over a root or a small stone.
static func moss_cushion() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var sketch := MeshSketch.new()
	const SIDES: int = 11
	for hump: int in 5:
		var middle := Vector3(rng.randfn(0.0, 0.24), -0.02, rng.randfn(0.0, 0.24))
		var wide: float = rng.randf_range(0.10, 0.27)
		var rings: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.78, 0.13), Vector2(0.42, 0.20), Vector2(0.0, 0.24)]
		for r: int in 3:
			for k: int in SIDES:
				var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / SIDES) * _ragged(k, r, hump)
				var b: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / SIDES) * _ragged((k + 1) % SIDES, r, hump)
				var p: Array[Vector3] = [middle + (a * rings[r].x + Vector3.UP * rings[r].y) * wide, middle + (a * rings[r + 1].x + Vector3.UP * rings[r + 1].y) * wide,
						middle + (b * rings[r + 1].x + Vector3.UP * rings[r + 1].y) * wide, middle + (b * rings[r].x + Vector3.UP * rings[r].y) * wide]
				var n: Array[Vector3] = []
				for corner: Vector3 in p:
					n.append((corner - middle + Vector3.UP * wide * 0.15).normalized())
				var low := Color(MOSS * lerpf(0.35, 1.0, rings[r].y * 4.1) * (0.8 + 0.4 * _ragged(k * 3, r, hump + 2) - 0.2), 0.03)
				var high := Color(MOSS * lerpf(0.35, 1.0, rings[r + 1].y * 4.1) * (0.8 + 0.4 * _ragged(k * 5, r, hump) - 0.2), 0.03)
				sketch.triangle(p[0], p[1], p[2], [n[0], n[1], n[2]], [low, high, high])
				if r < 2 or rings[r].x > 0.0:
					sketch.triangle(p[0], p[2], p[3], [n[0], n[2], n[3]], [low, high, low])
	return sketch.commit()


## Twigs and bits of bark that every tree drops.
static func fallen_twigs() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var sketch := PlantSketch.new()
	for i: int in 9:
		var from := Vector3(rng.randfn(0.0, 0.40), 0.015, rng.randfn(0.0, 0.40))
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) + Vector3.UP * rng.randf_range(0.0, 0.10)
		var end: Vector3 = from + way * rng.randf_range(0.18, 0.60)
		var color: Color = DEAD_WOOD * rng.randf_range(0.8, 1.5)
		color.a = 0.0
		sketch.strip(from, end, 0.010, 0.004, color, 0.6, 0.0, 0.0)
		sketch.strip(from.lerp(end, 0.4), end + way.cross(Vector3.UP) * 0.13, 0.006, 0.002, color, 0.6, 0.0, 0.0)
	return sketch.commit()


## Long cones of the spruce, some gnawed.
static func cones() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var sketch := PlantSketch.new()
	for i: int in 6:
		var at := Vector3(rng.randfn(0.0, 0.42), 0.018, rng.randfn(0.0, 0.42))
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var long: float = rng.randf_range(0.10, 0.15)
		var color: Color = Color(0.200, 0.108, 0.050) * rng.randf_range(0.75, 1.25)
		color.a = 0.0
		sketch.tube([at, at + way * long * 0.25, at + way * long * 0.65, at + way * long], [0.010, 0.021, 0.018, 0.004], 5, color, 1.0)
	return sketch.commit()


## Stiff dark rushes from one root, each with a brown tuft below its tip.
static func rush() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var sketch := PlantSketch.new()
	for i: int in 30:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var root: Vector3 = out * sqrt(i / 30.0) * 0.12
		var tip: Vector3 = root + (Vector3.UP + out * rng.randf_range(0.05, 0.42)).normalized() * rng.randf_range(0.42, 0.78)
		var side: Vector3 = out.cross(Vector3.UP).rotated(Vector3.UP, rng.randfn() * 0.8) * 0.0045
		var normal: Vector3 = (out + Vector3.UP * 0.7).normalized()
		_blade(sketch, root, tip, side, normal, Color(0.026, 0.072, 0.024, 0.02), Color(0.085, 0.180, 0.050, 0.35))
		if i % 3 == 0:
			var at: Vector3 = root.lerp(tip, 0.80)
			var brown := Color(0.150, 0.088, 0.040, 0.30)
			sketch.triangle([at, at + out * 0.030 + Vector3.UP * 0.022, at + Vector3.UP * 0.034], [normal, normal, normal], [brown, brown, brown])
	return sketch.commit()


## Sedge: a tussock of long leaves that hang over on all sides.
static func sedge() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	var sketch := PlantSketch.new()
	for i: int in 46:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + rng.randfn() * 0.2)
		var root: Vector3 = out * sqrt(i / 46.0) * 0.13
		var long: float = rng.randf_range(0.30, 0.58)
		var knee: Vector3 = root + (Vector3.UP + out * rng.randf_range(0.10, 0.50)) * long * 0.62
		var tip: Vector3 = knee + (out + Vector3.UP * rng.randf_range(-0.45, 0.35)) * long * 0.55
		var side: Vector3 = out.cross(Vector3.UP) * 0.006
		var normal: Vector3 = (Vector3.UP + out * 0.6).normalized()
		var low := Color(0.050, 0.075, 0.022, 0.02)
		var high := Color(0.135, 0.205, 0.052, 0.4)
		sketch.triangle([root - side, knee - side, knee + side], [normal, normal, normal], [low, high * 0.8, high * 0.8])
		sketch.triangle([root - side, knee + side, root + side], [normal, normal, normal], [low, high * 0.8, low])
		_blade(sketch, knee, tip, side, normal, high * 0.8, high)
	return sketch.commit()


## Stinging nettles: upright stems, toothed leaves in crossed pairs.
static func nettle() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 59
	var sketch := PlantSketch.new()
	for i: int in 6:
		var root := Vector3(rng.randfn(0.0, 0.20), 0.0, rng.randfn(0.0, 0.20))
		var tall: float = rng.randf_range(0.55, 1.00)
		var top: Vector3 = root + Vector3(rng.randfn() * 0.06, tall, rng.randfn() * 0.06)
		FlowerMeshes.stalk(sketch, root, top)
		for level: int in 5:
			var t: float = 0.32 + level * 0.16
			var size: float = lerpf(0.150, 0.075, float(level) / 4.0)
			for turn: int in 2:
				var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i + level * PI * 0.5 + turn * PI)
				var from: Vector3 = root.lerp(top, t)
				var normal: Vector3 = (Vector3.UP + out * 0.35).normalized()
				var green := Color(0.050, 0.130, 0.028, 0.35) * rng.randf_range(0.8, 1.25)
				green.a = 0.35
				sketch.card(from, from + (out + Vector3.UP * rng.randf_range(-0.40, 0.10)) * size, out.cross(Vector3.UP) * size * 0.33, PackedVector3Array([normal, normal, normal, normal]),
						PackedColorArray([green * 0.7, green]), PlantSketch.HERB, FlowerMeshes.cell_of(FlowerMeshes.BROAD_LEAF), 0.0, 0.5)
	return sketch.commit()


## Clusters of small bells at the ends of the twigs, for the low_bush() of the
## same measures while it flowers.
static func alpine_rose_bloom(twigs: int, wide: float, high: float, petal: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var sketch := PlantSketch.new()
	var plan: Dictionary = {head = FlowerMeshes.FIVE_PETALS, petal = petal, size = 0.028, cup = 0.7}
	for twig: Array[Vector3] in _twigs(twigs, wide, high):
		var along: Vector3 = (twig[1] - twig[0]).normalized()
		var at: Vector3 = twig[0].lerp(twig[1], 0.90)
		for k: int in 3:
			var out: Vector3 = (along + Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 3.0 + rng.randf()) * 0.9).normalized()
			FlowerMeshes.blossom(sketch, at + out * 0.018, out, plan, 4, rng.randf())
	return sketch.commit()


## Foot and tip of every twig of a low bush.
static func _twigs(count: int, wide: float, high: float) -> Array[Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + count
	var twigs: Array[Array] = []
	for i: int in count:
		var away: float = sqrt((i + 0.5) / count)
		var out := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var root: Vector3 = out * away * wide * 0.55
		var along: Vector3 = (out * (0.25 + away) + Vector3.UP * (1.15 - away * 0.75) + Vector3(rng.randfn(), 0, rng.randfn()) * 0.30).normalized()
		twigs.append([root, root + along * high * (1.15 - 0.50 * away) * rng.randf_range(0.75, 1.25)] as Array[Vector3])
	return twigs


## One pointed leaf of a grass-like plant.
static func _blade(sketch: PlantSketch, from: Vector3, tip: Vector3, side: Vector3, normal: Vector3, low: Color, high: Color) -> void:
	sketch.triangle([from - side, tip, from + side], [normal, normal, normal], [low, high, low])
