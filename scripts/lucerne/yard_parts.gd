class_name YardParts
extends RefCounted
## Walls, fences and things that stand in gardens and yards. Everything follows
## the ground; nothing is quite straight.

const DRY_STONE := Color(0.330, 0.310, 0.265, 1.0)
const SOIL := Color(0.105, 0.066, 0.038, 1.0)
const THATCH := Color(0.215, 0.155, 0.078, 0.0)
const GRAPE := Color(0.090, 0.190, 0.035)
const PEA := Color(0.135, 0.255, 0.125)
const LEAF := Color(0.075, 0.175, 0.045)


## Masonry along a line of points at its foot. thick = at the foot; it leans in
## a little. uneven = how much the top goes up and down.
static func wall(site: SiteSketch, feet: PackedVector3Array, high: float, thick: float, color: Color = DRY_STONE, uneven: float = 0.07, capped: bool = true, deep: float = 0.7) -> void:
	var line: PackedVector3Array = _split(feet, 2.2)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var tops := PackedFloat32Array()
	for i: int in line.size():
		var along: Vector3 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var side: Vector3 = Vector3(-along.z, 0, along.x).normalized()
		var bend: Vector3 = side * site.rng.randf_range(-0.06, 0.06)
		left.append(line[i] - side * thick * 0.5 + bend)
		right.append(line[i] + side * thick * 0.5 + bend)
		tops.append(high * (1.0 + site.rng.randf_range(-uneven, uneven)))
	for i: int in line.size() - 1:
		var lean: Vector3 = (right[i] - left[i]) * 0.10
		var next_lean: Vector3 = (right[i + 1] - left[i + 1]) * 0.10
		var a: Vector3 = left[i] + lean + Vector3.UP * tops[i]
		var b: Vector3 = left[i + 1] + next_lean + Vector3.UP * tops[i + 1]
		var c: Vector3 = right[i + 1] - next_lean + Vector3.UP * tops[i + 1]
		var d: Vector3 = right[i] - lean + Vector3.UP * tops[i]
		var out: Vector3 = left[i] - right[i]
		site.quad(left[i] + Vector3.DOWN * deep, a, b, left[i + 1] + Vector3.DOWN * deep, out, color)
		site.quad(right[i] + Vector3.DOWN * deep, d, c, right[i + 1] + Vector3.DOWN * deep, -out, color)
		site.quad(a, b, c, d, Vector3.UP, color)
		if capped:
			_cap(site, (a + d) * 0.5, (b + c) * 0.5, thick * 0.92)
	for end: int in [0, line.size() - 1]:
		var out: Vector3 = line[0] - line[1] if end == 0 else line[-1] - line[-2]
		var lean: Vector3 = (right[end] - left[end]) * 0.10
		site.quad(left[end] + Vector3.DOWN * deep, left[end] + lean + Vector3.UP * tops[end], right[end] - lean + Vector3.UP * tops[end], right[end] + Vector3.DOWN * deep, out, color)
	solid_wall(site, feet, high, thick, deep)


## Collision along a line, one box for every piece.
static func solid_wall(site: SiteSketch, feet: PackedVector3Array, high: float, thick: float, deep: float = 0.5) -> void:
	for i: int in feet.size() - 1:
		var along: Vector3 = feet[i + 1] - feet[i]
		if along.length() > 0.05:
			site.solid((feet[i] + feet[i + 1]) * 0.5 + Vector3.UP * (high - deep) * 0.5, Vector3(thick, high + deep, along.length() + 0.05), Basis.looking_at(along))


static func _cap(site: SiteSketch, a: Vector3, b: Vector3, wide: float) -> void:
	var long: float = a.distance_to(b)
	var turn: Basis = Basis.looking_at(b - a)
	var walked: float = 0.0
	while walked < long - 0.1:
		var size: float = minf(site.rng.randf_range(0.34, 0.8), long - walked)
		var at: Vector3 = a.lerp(b, (walked + size * 0.5) / long)
		site.near.box(at - site.origin + Vector3.UP * 0.03, Vector3(wide * site.rng.randf_range(0.92, 1.14), site.rng.randf_range(0.10, 0.18), size - 0.02), site.shade(DRY_STONE, 0.2),
				turn * Basis(Vector3.UP, site.rng.randf_range(-0.07, 0.07)), MeshSketch.ALL_FACES - 4)
		walked += size


static func _split(points: PackedVector3Array, gap: float) -> PackedVector3Array:
	var result := PackedVector3Array([points[0]])
	for i: int in points.size() - 1:
		var parts: int = maxi(roundi(points[i].distance_to(points[i + 1]) / gap), 1)
		for k: int in parts:
			result.append(points[i].lerp(points[i + 1], float(k + 1) / parts))
	return result


## Points on the ground from one place to another.
static func on_ground(site: SiteSketch, from: Vector2, to: Vector2, gap: float = 2.5) -> PackedVector3Array:
	var parts: int = maxi(roundi(from.distance_to(to) / gap), 1)
	var result := PackedVector3Array()
	for i: int in parts + 1:
		result.append(site.ground(from.lerp(to, float(i) / parts)))
	return result


## Rods woven around stakes.
static func wattle(site: SiteSketch, from: Vector2, to: Vector2) -> void:
	var feet: PackedVector3Array = on_ground(site, from, to, 0.8)
	var side := Vector3(to.y - from.y, 0, from.x - to.x).normalized() * 0.035
	for i: int in feet.size():
		var up: float = site.rng.randf_range(0.82, 1.08)
		site.post(feet[i] - Vector3.UP * 0.3, feet[i] + Vector3(site.rng.randf_range(-0.05, 0.05), up, 0), 0.032, site.shade(BuildingParts.OLD_LOG))
		if i == 0:
			continue
		for row: int in 5:
			var way: float = 1.0 if (row + i) % 2 == 0 else -1.0
			var high: Vector3 = Vector3.UP * (0.10 + row * 0.155 + site.rng.randf_range(-0.02, 0.02))
			site.near.stick(feet[i - 1] + high + side * way - site.origin, feet[i] + high - side * way - site.origin, 0.030, 0.026, 3, site.shade(BuildingParts.PLANK * 0.8, 0.3))
	solid_wall(site, on_ground(site, from, to, 1.6), 1.1, 0.12)


## Posts with split rails between them.
static func rails(site: SiteSketch, from: Vector2, to: Vector2) -> void:
	var feet: PackedVector3Array = on_ground(site, from, to, 2.5)
	for i: int in feet.size():
		var lean := Vector3(site.rng.randf_range(-0.08, 0.08), site.rng.randf_range(0.98, 1.2), site.rng.randf_range(-0.08, 0.08))
		site.pile(feet[i] - Vector3.UP * 0.35, feet[i] + lean, site.rng.randf_range(0.055, 0.075), site.shade(BuildingParts.OLD_LOG), 5)
		if i == 0:
			continue
		for high: float in [0.42, 0.84]:
			var a: Vector3 = feet[i - 1] + Vector3.UP * (high + site.rng.randf_range(-0.07, 0.07)) + (feet[i - 1] - feet[i]) * 0.06
			var b: Vector3 = feet[i] + Vector3.UP * (high + site.rng.randf_range(-0.07, 0.07)) + (feet[i] - feet[i - 1]) * 0.06
			site.base.stick(a - site.origin, b - site.origin, 0.052, 0.042, 4, site.shade(BuildingParts.OLD_LOG, 0.3))
	solid_wall(site, feet, 1.15, 0.12)


## Fence around an area with a gap in the middle of the first side.
static func enclose(site: SiteSketch, corners: PackedVector2Array, kind: int, gap: float = 1.7) -> void:
	for i: int in corners.size():
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % corners.size()]
		if i == 0:
			var middle: Vector2 = a.lerp(b, site.rng.randf_range(0.35, 0.65))
			var half: Vector2 = (b - a).normalized() * gap * 0.5
			_fence(site, a, middle - half, kind)
			_fence(site, middle + half, b, kind)
			for side: float in [-1.0, 1.0]:
				var foot: Vector3 = site.ground(middle + half * side)
				site.pile(foot - Vector3.UP * 0.4, foot + Vector3.UP * 1.35, 0.085, site.shade(BuildingParts.OLD_LOG), 6)
			# The gate stands open.
			var hinge: Vector3 = site.ground(middle + half)
			var out: Vector2 = (b - a).normalized().orthogonal().rotated(0.35) * gap * 0.92
			var end: Vector3 = hinge + Vector3(-out.x, 0.0, -out.y)
			for high: float in [0.35, 0.65, 0.95]:
				site.post(hinge + Vector3.UP * high, end + Vector3.UP * high, 0.034, site.shade(BuildingParts.PLANK), 4)
			site.post(end + Vector3.UP * 0.22, end + Vector3.UP * 1.08, 0.04, BuildingParts.OLD_LOG, 4)
		else:
			_fence(site, a, b, kind)


static func _fence(site: SiteSketch, a: Vector2, b: Vector2, kind: int) -> void:
	if a.distance_to(b) < 0.6:
		return
	match kind:
		0:
			wattle(site, a, b)
		1:
			rails(site, a, b)
		_:
			wall(site, on_ground(site, a, b), 0.95, 0.55)


## Long bed of dark soil held by boards, planted in rows. kind: 0 cabbage,
## 1 leeks and onions, 2 herbs in flower, 3 peas climbing on twigs (beans on
## poles came from America, after 1492).
static func bed(site: SiteSketch, from: Vector2, to: Vector2, wide: float, kind: int) -> void:
	var a: Vector3 = site.ground(from)
	var b: Vector3 = site.ground(to)
	var long: float = a.distance_to(b)
	var turn := Basis.looking_at(b - a)
	var tops: PackedFloat32Array = _bed_frame(site, from, to, wide)
	var rows: int = maxi(int(long / 0.5), 1)
	for row: int in rows:
		for side: float in [-0.27, 0.27]:
			if site.rng.randf() < 0.12:
				continue
			var share: float = (row + 0.5) / rows
			var p: Vector3 = a.lerp(b, share) + turn.x * (side * wide + site.rng.randf_range(-0.05, 0.05))
			var section: float = share * (tops.size() - 1)
			p.y = lerpf(tops[int(section)], tops[mini(int(section) + 1, tops.size() - 1)], section - int(section))
			match kind:
				0:
					var size: float = site.rng.randf_range(0.20, 0.34)
					for i: int in 4:
						site.leaves(p + Vector3.UP * 0.05, Vector3(1, 0.8, 0).rotated(Vector3.UP, TAU * i / 4.0 + row), size, Color(0.105, 0.225, 0.085))
				1:
					for i: int in 3:
						site.green.stick(p - site.origin, p + Vector3(site.rng.randf_range(-0.12, 0.12), site.rng.randf_range(0.28, 0.44), site.rng.randf_range(-0.12, 0.12)) - site.origin, 0.016, 0.006, 3, Color(0.10, 0.23, 0.06, 0.3))
				2:
					for i: int in 3:
						site.leaves(p, Vector3(site.rng.randf_range(-1, 1), 1.0, site.rng.randf_range(-1, 1)), 0.30, Color(0.095, 0.165, 0.070))
				_:
					# A branched twig as it was cut, and the peas that hold on to it.
					var top: Vector3 = p + Vector3(site.rng.randf_range(-0.10, 0.10), site.rng.randf_range(0.85, 1.15), site.rng.randf_range(-0.10, 0.10))
					site.post(p - Vector3.UP * 0.2, top, 0.012, BuildingParts.OLD_LOG, 3)
					for i: int in 5:
						var knot: Vector3 = p.lerp(top, 0.12 + i * 0.19)
						var out := Vector3(site.rng.randf_range(-1, 1), 0.7, site.rng.randf_range(-1, 1))
						site.near.stick(knot - site.origin, knot + out * 0.16 - site.origin, 0.006, 0.003, 3, BuildingParts.OLD_LOG)
						site.leaves(knot + out * 0.05, out, site.rng.randf_range(0.15, 0.22), PEA)


## Soil between boards, in cross-sections that ask the land on both sides: level
## across, never floating and never sunk. Too low to block anybody. Returns the
## height of the soil at every section.
static func _bed_frame(site: SiteSketch, from: Vector2, to: Vector2, wide: float) -> PackedFloat32Array:
	const SECTION: float = 1.1
	const PROUD: float = 0.16
	const BOARD: float = 0.05
	var parts: int = maxi(roundi(from.distance_to(to) / SECTION), 1)
	var way: Vector2 = (to - from).normalized()
	var side: Vector2 = way.orthogonal() * wide * 0.5
	var tops := PackedFloat32Array()
	var lows := PackedFloat32Array()
	for i: int in parts + 1:
		var at: Vector2 = from.lerp(to, float(i) / parts)
		var left: float = site.ground(at - side).y
		var right: float = site.ground(at + side).y
		tops.append(maxf(maxf(left, right), site.ground(at).y) + PROUD)
		lows.append(minf(left, right) - 0.25)
	var soil: Color = site.shade(SOIL, 0.12)
	var wood: Color = site.shade(BuildingParts.OLD_LOG)
	site.base.wraps = true
	for i: int in parts:
		var a: Vector2 = from.lerp(to, float(i) / parts)
		var b: Vector2 = from.lerp(to, float(i + 1) / parts)
		site.quad(_up(a - side, tops[i]), _up(b - side, tops[i + 1]), _up(b + side, tops[i + 1]), _up(a + side, tops[i]), Vector3.UP, soil)
		for hand: float in [-1.0, 1.0]:
			var inner: Vector2 = side * hand
			var outer: Vector2 = inner + inner.normalized() * BOARD
			var out := Vector3(inner.x, 0, inner.y)
			site.quad(_up(a + outer, lows[i]), _up(a + outer, tops[i] + 0.04), _up(b + outer, tops[i + 1] + 0.04), _up(b + outer, lows[i + 1]), out, wood)
			site.quad(_up(a + inner, tops[i] + 0.04), _up(b + inner, tops[i + 1] + 0.04), _up(b + outer, tops[i + 1] + 0.04), _up(a + outer, tops[i] + 0.04), Vector3.UP, wood)
			site.quad(_up(a + inner, tops[i]), _up(a + inner, tops[i] + 0.04), _up(b + inner, tops[i + 1] + 0.04), _up(b + inner, tops[i + 1]), -out, wood)
	for i: int in [0, parts]:
		var at: Vector2 = from.lerp(to, float(i) / parts)
		site.quad(_up(at - side * 1.08, lows[i]), _up(at - side * 1.08, tops[i] + 0.04), _up(at + side * 1.08, tops[i] + 0.04), _up(at + side * 1.08, lows[i]), Vector3(way.x, 0, way.y) * (-1.0 if i == 0 else 1.0), wood)
	site.base.wraps = false
	return tops


static func _up(at: Vector2, high: float) -> Vector3:
	return Vector3(at.x, high, at.y)


## Row of vines on stakes with a cross rail.
static func vine_row(site: SiteSketch, from: Vector2, to: Vector2) -> void:
	var feet: PackedVector3Array = on_ground(site, from, to, 1.5)
	for i: int in feet.size():
		var top: Vector3 = feet[i] + Vector3(site.rng.randf_range(-0.07, 0.07), site.rng.randf_range(1.3, 1.6), site.rng.randf_range(-0.07, 0.07))
		site.base.stick(feet[i] - Vector3.UP * 0.2 - site.origin, top - site.origin, 0.030, 0.024, 3, site.shade(BuildingParts.OLD_LOG, 0.3))
		if i == 0:
			continue
		var a: Vector3 = feet[i - 1] + Vector3.UP * 0.95
		var b: Vector3 = feet[i] + Vector3.UP * 0.95
		site.near.stick(a - site.origin, b - site.origin, 0.020, 0.020, 3, BuildingParts.OLD_LOG)
		# The old stem, then this year's shoots.
		var stem: Vector3 = feet[i].lerp(feet[i - 1], site.rng.randf_range(0.2, 0.5))
		var knee: Vector3 = stem + Vector3(site.rng.randf_range(-0.14, 0.14), 0.45, site.rng.randf_range(-0.14, 0.14))
		site.near.stick(stem - Vector3.UP * 0.1 - site.origin, knee - site.origin, 0.045, 0.035, 4, Color(0.115, 0.075, 0.050, 0.0))
		site.near.stick(knee - site.origin, a.lerp(b, 0.5) - site.origin, 0.034, 0.018, 4, Color(0.115, 0.075, 0.050, 0.0))
		for k: int in 5:
			var p: Vector3 = a.lerp(b, site.rng.randf()) + Vector3(0, site.rng.randf_range(-0.35, 0.42), 0)
			site.leaves(p, Vector3(site.rng.randf_range(-1, 1), 0.35, site.rng.randf_range(-1, 1)), site.rng.randf_range(0.30, 0.52), GRAPE)


## Hay on a pole with short arms, as it dries before it goes to the barn.
static func hay_pole(site: SiteSketch, at: Vector2, size: float) -> void:
	StreetProps.hay(site.near, site.local(Transform3D(Basis(Vector3.UP, site.rng.randf() * TAU), site.ground(at))), site.rng, size)
	site.solid(site.ground(at, 0.35 * size), Vector3(1.2, 0.9, 1.2) * size)
	site.solid(site.ground(at, 1.0 * size), Vector3(0.7, 0.8, 0.7) * size)


static func grave_cross(site: SiteSketch, at: Vector2, facing: float) -> void:
	var foot: Vector3 = site.ground(at)
	var turn := Basis(Vector3.UP, facing) * Basis.from_euler(Vector3(site.rng.randf_range(-0.10, 0.10), 0, site.rng.randf_range(-0.09, 0.09)))
	var high: float = site.rng.randf_range(0.75, 1.15)
	var wood: Color = site.shade(BuildingParts.OLD_LOG, 0.3)
	site.near.box(foot + turn * Vector3(0, high * 0.5 - 0.15, 0) - site.origin, Vector3(0.095, high + 0.3, 0.06), wood, turn)
	site.near.box(foot + turn * Vector3(0, high * 0.70, 0) - site.origin, Vector3(high * 0.52, 0.09, 0.055), wood, turn)
	if site.rng.randf() < 0.55:
		# Two small boards keep the rain off.
		for side: float in [-1.0, 1.0]:
			site.near.box(foot + turn * Vector3(side * 0.14, high + 0.02, 0) - site.origin, Vector3(0.34, 0.03, 0.16), wood * 0.8, turn * Basis(Vector3.BACK, side * -0.7))
	# The mound of earth, more or less sunken.
	var mound: float = site.rng.randf_range(0.02, 0.13)
	site.near.box(foot + turn * Vector3(0, mound * 0.5 - 0.05, 0.95) - site.origin, Vector3(0.62, mound, 1.65), site.shade(Color(0.085, 0.092, 0.036, 1.0), 0.2), Basis(Vector3.UP, facing), MeshSketch.ALL_FACES - 4)


## Tall cross of two beams on a stone foot.
static func wayside_cross(site: SiteSketch, at: Vector2, facing: float) -> void:
	var foot: Vector3 = site.ground(at)
	var turn := Basis(Vector3.UP, facing) * Basis(Vector3.BACK, 0.03)
	site.block(foot + Vector3.UP * 0.1, Vector3(0.95, 0.8, 0.95), site.shade(TownParts.STONE), turn)
	site.block(foot + turn * Vector3(0, 1.9, 0), Vector3(0.20, 3.4, 0.17), BuildingParts.OLD_LOG, turn)
	site.block(foot + turn * Vector3(0, 2.75, 0), Vector3(1.5, 0.18, 0.15), BuildingParts.OLD_LOG, turn)
	for side: float in [-1.0, 1.0]:
		site.block(foot + turn * Vector3(side * 0.42, 3.62, 0), Vector3(1.05, 0.05, 0.5), BuildingParts.SHINGLE, turn * Basis(Vector3.BACK, side * -0.62))
	site.solid(foot + Vector3.UP * 0.1, Vector3(0.95, 0.8, 0.95), turn)
	site.solid(foot + turn * Vector3(0, 1.9, 0), Vector3(0.24, 3.4, 0.24), turn)


## Stack of planks or trunks for the carpenter.
static func timber_stack(site: SiteSketch, at: Vector2, facing: float, long: float) -> void:
	var foot: Vector3 = site.ground(at)
	var turn := Basis(Vector3.UP, facing)
	for layer: int in 3:
		for i: int in 5 - layer:
			var x: float = (i - (4 - layer) * 0.5) * 0.36
			var shift: float = site.rng.randf_range(-0.3, 0.3)
			var y: float = 0.14 + layer * 0.31
			site.base.cut_log(foot + turn * Vector3(x, y, -long * 0.5 + shift) - site.origin, foot + turn * Vector3(x, y, long * 0.5 + shift) - site.origin, 0.17, site.shade(BuildingParts.OLD_LOG), BuildingParts.CUT_WOOD, 7)
	# The stack grows narrower towards the top, and so does its body.
	for layer: int in 3:
		site.solid(foot + Vector3.UP * (0.14 + layer * 0.31), Vector3(0.34 + (4 - layer) * 0.36, 0.34, long), turn)
