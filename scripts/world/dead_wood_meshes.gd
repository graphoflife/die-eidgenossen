class_name DeadWoodMeshes
extends RefCounted
## Fallen trees, stumps, branches and driftwood. Lying pieces reach from the
## origin along +X; their lengths are in dead_wood_plan.gd.

const OLD_BARK := Color(0.150, 0.112, 0.082, 0.0)
const FRESH_BARK := Color(0.200, 0.128, 0.086, 0.0)
const OLD_CORE := Color(0.200, 0.120, 0.060, 0.0)
const FRESH_CORE := Color(0.420, 0.270, 0.130, 0.0)
const CUT_FACE := Color(0.250, 0.168, 0.092, 0.0)
const BLEACHED := Color(0.330, 0.300, 0.255, 0.0)
const SOIL := Color(0.115, 0.078, 0.048, 0.0)


## Rotten trunk, sunk into the ground, with bracket fungi on its flank.
static func old_trunk() -> ArrayMesh:
	var rng := _dice(9)
	var sketch := PlantSketch.new()
	var line: PackedVector3Array = _lying(6.5, 0.18, 0.10, rng, 5)
	_trunk(sketch, line, 0.29, 0.19, 8, OLD_BARK, 1.0)
	_broken_end(sketch, line[0], Vector3.LEFT, 0.28, OLD_CORE, rng)
	_broken_end(sketch, line[-1], Vector3.RIGHT, 0.18, OLD_CORE, rng)
	for i: int in 5:
		_stub(sketch, line, 0.29, 0.19, rng, rng.randf_range(0.15, 0.45), OLD_BARK)
	for i: int in 7:
		var t: float = 0.22 + i * 0.045 + rng.randf() * 0.03
		var out := Vector3(0, rng.randf_range(-0.1, 0.75), 1).normalized()
		_bracket(sketch, _on(line, t) + out * 0.24, out, rng.randf_range(0.07, 0.14))
	return sketch.commit()


## A spruce the last storm broke: red-brown bark, pale wood, bare boughs.
static func fresh_trunk() -> ArrayMesh:
	var rng := _dice(12)
	var sketch := PlantSketch.new()
	var line: PackedVector3Array = _lying(10.0, 0.22, 0.16, rng, 5)
	_trunk(sketch, line, 0.27, 0.07, 8, FRESH_BARK, 0.8)
	_broken_end(sketch, line[0], Vector3.LEFT, 0.26, FRESH_CORE, rng)
	_boughs(sketch, line, 0.27, 0.07, rng, 26, FRESH_BARK)
	return sketch.commit()


## The whole tree went over: a wall of roots and soil stands at its foot.
static func uprooted() -> ArrayMesh:
	var rng := _dice(15)
	var sketch := PlantSketch.new()
	var line: PackedVector3Array = _lying(10.5, 0.62, 0.16, rng, 5)
	_trunk(sketch, line, 0.30, 0.07, 8, FRESH_BARK, 0.8)
	_boughs(sketch, line, 0.30, 0.07, rng, 24, FRESH_BARK)
	var middle := Vector3(-0.10, 0.55, 0)
	_root_wall(sketch, middle, rng)
	for i: int in 34:
		var way := Vector3(rng.randf_range(-0.75, 0.15), sin(i * 2.4), cos(i * 2.4)).normalized()
		if way.y < -0.55:
			continue
		var root: Vector3 = middle + way * rng.randf_range(0.35, 0.8) - Vector3(0.12, 0, 0)
		var bend: Vector3 = root + way * rng.randf_range(0.35, 0.6)
		var tip: Vector3 = bend + (way + Vector3(rng.randfn(), rng.randfn() - 0.5, rng.randfn()) * 0.5) * rng.randf_range(0.25, 0.6)
		var thick: float = rng.randf_range(0.018, 0.075)
		sketch.tube([root, bend, tip], [thick, thick * 0.6, thick * 0.15], 4, _shade(OLD_BARK, rng, 0.2), 0.6)
	# The earth that fell off lies at its foot.
	_mound(sketch, Vector3(-0.35, -0.05, 0), Vector2(0.75, 1.25), 0.30, SOIL, rng)
	return sketch.commit()


## Uneven wall of soil that the roots hold, thick in the middle.
static func _root_wall(sketch: PlantSketch, middle: Vector3, rng: RandomNumberGenerator) -> void:
	const SIDES: int = 18
	# From the trunk over the rim to the underside: share of the width, depth.
	const RINGS: Array[Vector2] = [Vector2(0.30, 0.30), Vector2(0.72, 0.12), Vector2(1.0, -0.08), Vector2(0.74, -0.32), Vector2(0.38, -0.46), Vector2(0.0, -0.50)]
	var points: Array[PackedVector3Array] = []
	var wides := PackedFloat32Array()
	for i: int in SIDES:
		wides.append(rng.randf_range(0.92, 1.42))
	for ring: Vector2 in RINGS:
		var row := PackedVector3Array()
		for i: int in SIDES:
			var way := Vector3(0, sin(TAU * i / SIDES), cos(TAU * i / SIDES))
			row.append(middle + way * ring.x * wides[i] * rng.randf_range(0.90, 1.10) + Vector3(ring.y + rng.randfn() * 0.06, 0, 0))
		points.append(row)
	for r: int in RINGS.size() - 1:
		for i: int in SIDES:
			var k: int = (i + 1) % SIDES
			var corners := PackedVector3Array([points[r][i], points[r + 1][i], points[r + 1][k], points[r][k]])
			var flat: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[3]).normalized()
			var side: Vector3 = Vector3.RIGHT if r < 2 else Vector3.LEFT
			if flat.dot(side + (corners[0] - middle).normalized() * 0.5) < 0.0:
				flat = -flat
			var color: Color = _shade(SOIL, rng, 0.22)
			for three: PackedInt32Array in [PackedInt32Array([0, 1, 2]), PackedInt32Array([0, 2, 3])]:
				var at := PackedVector3Array([corners[three[0]], corners[three[1]], corners[three[2]]])
				var normals := PackedVector3Array()
				var uvs := PackedVector2Array()
				for corner: Vector3 in at:
					normals.append(((corner - middle).normalized() * 0.7 + side * 0.4 + flat * 0.6).normalized())
					uvs.append(Vector2(corner.y, corner.z * 0.45) * 3.2)
				# The bark pattern makes crumbly earth, too.
				sketch.triangle(at, normals, [color, color, color], uvs, PlantSketch.WOOD, 0.55)


## What stays behind of a broken tree: torn fibres on top.
static func snag() -> ArrayMesh:
	var rng := _dice(18)
	var sketch := PlantSketch.new()
	sketch.tube([Vector3(0, -0.4, 0), Vector3(0, 0.05, 0), Vector3(0, 0.45, 0), Vector3(0.02, 1.25, 0.03)], [0.62, 0.46, 0.33, 0.27], 9, OLD_BARK, 1.0,
			PackedFloat32Array(), [0.35, 0.25, 0.10])
	_broken_end(sketch, Vector3(0.02, 1.25, 0.03), Vector3.UP, 0.26, FRESH_CORE * 0.8, rng, 3.0)
	for i: int in 3:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		_bracket(sketch, out * 0.28 + Vector3.UP * rng.randf_range(0.35, 0.80), out, rng.randf_range(0.05, 0.12))
	return sketch.commit()


## Felled with the axe: a low stump, cut slanting from two sides.
static func stump() -> ArrayMesh:
	var rng := _dice(10)
	var sketch := PlantSketch.new()
	const SIDES: int = 10
	sketch.tube([Vector3(0, -0.35, 0), Vector3(0, 0.02, 0), Vector3(0, 0.24, 0), Vector3(0, 0.40, 0)], [0.62, 0.46, 0.34, 0.31], SIDES, OLD_BARK, 1.0,
			PackedFloat32Array(), [0.40, 0.30, 0.12])
	# The two cuts meet in a low ridge.
	for i: int in SIDES:
		var a := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES)) * 0.315
		var b := Vector3(cos(TAU * (i + 1) / SIDES), 0, sin(TAU * (i + 1) / SIDES)) * 0.315
		var face := Vector3(signf(a.x + b.x) * 0.25, 1, 0).normalized()
		var color: Color = _shade(CUT_FACE, rng, 0.15)
		sketch.triangle([Vector3(0, 0.45, 0), a + Vector3.UP * (0.45 - absf(a.x) * 0.16), b + Vector3.UP * (0.45 - absf(b.x) * 0.16)], [face, face, face], [color * 0.55, color, color])
		var down := Vector3.UP * 0.38
		sketch.triangle([a + down, a + Vector3.UP * (0.45 - absf(a.x) * 0.16), b + Vector3.UP * (0.45 - absf(b.x) * 0.16)], [a, a, b], [OLD_BARK, OLD_BARK, OLD_BARK])
		sketch.triangle([a + down, b + Vector3.UP * (0.45 - absf(b.x) * 0.16), b + down], [a, b, b], [OLD_BARK, OLD_BARK, OLD_BARK])
	for i: int in 3:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, 2.0 + i * 0.45)
		_bracket(sketch, out * 0.33 + Vector3.UP * (0.12 + 0.09 * i), out, 0.12 - 0.02 * i)
	return sketch.commit()


## A broken bough with its twigs.
static func branch() -> ArrayMesh:
	var rng := _dice(21)
	var sketch := PlantSketch.new()
	var line := PackedVector3Array([Vector3(-0.9, 0.04, 0), Vector3(-0.2, 0.09, 0.06), Vector3(0.5, 0.06, -0.04), Vector3(1.2, 0.10, 0.10)])
	sketch.tube(line, [0.045, 0.036, 0.026, 0.008], 4, OLD_BARK, 0.6)
	for i: int in 9:
		var t: float = rng.randf_range(0.15, 0.95)
		var from: Vector3 = _on(line, t)
		var way := Vector3(rng.randf_range(0.5, 1.0), rng.randf_range(-0.02, 0.45), 0.9 if i % 2 == 0 else -0.9).normalized()
		var end: Vector3 = from + way * rng.randf_range(0.3, 0.7) * (1.2 - t * 0.6)
		sketch.strip(from, end, 0.016, 0.004, OLD_BARK, 0.5, 0.0, 0.0)
		sketch.strip(from.lerp(end, 0.55), end + Vector3(0.12, 0.04, -0.14 * signf(way.z)), 0.008, 0.003, OLD_BARK, 0.5, 0.0, 0.0)
	return sketch.commit()


## Trunk with the start of its roots, ground smooth by gravel and pale from the sun.
static func driftwood() -> ArrayMesh:
	var rng := _dice(24)
	var sketch := PlantSketch.new()
	var line: PackedVector3Array = _lying(3.2, 0.12, 0.10, rng, 4)
	_trunk(sketch, line, 0.17, 0.08, 7, BLEACHED, 0.25)
	_broken_end(sketch, line[-1], Vector3.RIGHT, 0.075, BLEACHED * 0.85, rng)
	_broken_end(sketch, line[0], Vector3.LEFT, 0.16, BLEACHED * 0.7, rng)
	for i: int in 6:
		var way := Vector3(rng.randf_range(-0.8, 0.0), sin(i * 1.05), cos(i * 1.05)).normalized()
		if way.y > -0.5:
			sketch.tube([line[0], line[0] + way * 0.32, line[0] + way * 0.55 + Vector3(-0.12, 0.05, 0)], [0.10, 0.055, 0.014], 4, BLEACHED, 0.25)
	_stub(sketch, line, 0.17, 0.08, rng, 0.45, BLEACHED)
	_stub(sketch, line, 0.17, 0.08, rng, 0.25, BLEACHED)
	return sketch.commit()


## Sticks that somebody has piled up to fetch later.
static func brushwood() -> ArrayMesh:
	var rng := _dice(27)
	var sketch := PlantSketch.new()
	for i: int in 30:
		var level: float = float(i) / 30.0
		var middle := Vector3(rng.randfn() * 0.12, 0.04 + level * 0.42, rng.randfn() * 0.42 * (1.0 - level * 0.7))
		var way := Vector3(1, rng.randfn() * 0.06, rng.randfn() * 0.22).normalized() * rng.randf_range(0.55, 0.95)
		var thick: float = rng.randf_range(0.012, 0.038)
		sketch.tube([middle - way, middle + way], [thick, thick * 0.5], 4, _shade(OLD_BARK, rng, 0.3), 0.6)
	return sketch.commit()


static func _dice(number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	return rng


static func _shade(color: Color, rng: RandomNumberGenerator, by: float) -> Color:
	var shaded: Color = color * rng.randf_range(1.0 - by, 1.0 + by)
	shaded.a = 0.0
	return shaded


## Middle line of a lying trunk, a little crooked. The start and the end lie at
## these heights.
static func _lying(long: float, from: float, to: float, rng: RandomNumberGenerator, pieces: int) -> PackedVector3Array:
	var line := PackedVector3Array()
	for i: int in pieces + 1:
		var t: float = float(i) / pieces
		line.append(Vector3(long * t, lerpf(from, to, t) + (rng.randfn() * 0.02 if i > 0 else 0.0), rng.randfn() * 0.035 * long * t * (1.0 - t)))
	return line


static func _on(line: PackedVector3Array, t: float) -> Vector3:
	var at: float = clampf(t, 0.0, 0.999) * (line.size() - 1)
	return line[int(at)].lerp(line[int(at) + 1], at - int(at))


static func _trunk(sketch: PlantSketch, line: PackedVector3Array, thick: float, thin: float, sides: int, color: Color, rough: float) -> void:
	var radii := PackedFloat32Array()
	for i: int in line.size():
		radii.append(lerpf(thick, thin, float(i) / (line.size() - 1)))
	sketch.tube(line, radii, sides, color, rough)


## Closes a trunk with torn, pointed fibres. torn = how long they are.
static func _broken_end(sketch: PlantSketch, at: Vector3, out: Vector3, radius: float, color: Color, rng: RandomNumberGenerator, torn: float = 1.2) -> void:
	const SIDES: int = 8
	var side: Vector3 = out.cross(Vector3(0.31, 0.2, 0.93)).normalized() * radius
	var other: Vector3 = out.cross(side).normalized() * radius
	var heart: Vector3 = at + out * radius * 0.2
	for i: int in SIDES:
		var a: Vector3 = side * cos(TAU * i / SIDES) + other * sin(TAU * i / SIDES)
		var b: Vector3 = side * cos(TAU * (i + 1) / SIDES) + other * sin(TAU * (i + 1) / SIDES)
		var tip: Vector3 = at + (a + b) * rng.randf_range(0.30, 0.46) + out * radius * torn * rng.randf_range(0.25, 1.0)
		var shaded: Color = _shade(color, rng, 0.25)
		var turned: Vector3 = (a + b).normalized()
		sketch.triangle([at + a, tip, at + b], [turned, turned, turned], [shaded * 0.75, shaded, shaded * 0.75])
		sketch.triangle([at + a, tip, heart], [out, out, out], [shaded * 0.7, shaded, shaded * 0.5])
		sketch.triangle([at + b, tip, heart], [out, out, out], [shaded * 0.7, shaded, shaded * 0.5])


## The rest of a bough that broke off.
static func _stub(sketch: PlantSketch, line: PackedVector3Array, thick: float, thin: float, rng: RandomNumberGenerator, long: float, color: Color) -> void:
	var t: float = rng.randf_range(0.25, 0.9)
	var out := Vector3(rng.randf_range(0.2, 0.7), rng.randf_range(0.2, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
	var from: Vector3 = _on(line, t)
	var radius: float = lerpf(thick, thin, t)
	sketch.tube([from, from + out * (radius + long)], [radius * 0.32, radius * 0.16], 4, color, 0.7)


## Bare boughs all around except below; those on the ground are bent aside.
static func _boughs(sketch: PlantSketch, line: PackedVector3Array, thick: float, thin: float, rng: RandomNumberGenerator, count: int, color: Color) -> void:
	for i: int in count:
		var t: float = lerpf(0.28, 0.98, (i + rng.randf() * 0.6) / count)
		var angle: float = rng.randf_range(-0.15, PI + 0.15)
		var out := Vector3(rng.randf_range(0.25, 0.6), sin(angle), cos(angle)).normalized()
		var from: Vector3 = _on(line, t)
		var long: float = rng.randf_range(0.5, 1.7) * (1.25 - t)
		var end: Vector3 = from + out * (lerpf(thick, thin, t) + long)
		end.y = maxf(end.y - long * 0.12, 0.02)
		sketch.strip(from, end, 0.026, 0.006, color, 0.6, 0.0, long * 0.15)
		sketch.strip(from.lerp(end, 0.6), end + Vector3(0.22, -0.02, 0.16 * signf(out.z)) * long, 0.011, 0.003, color, 0.6, long * 0.05, long * 0.15)


## Shelf-shaped tinder fungus, found on dead beech and spruce all year.
static func _bracket(sketch: PlantSketch, at: Vector3, out: Vector3, size: float) -> void:
	var level: Vector3 = Vector3(out.x, 0, out.z).normalized()
	var side: Vector3 = level.cross(Vector3.UP)
	var brown := Color(0.200, 0.115, 0.060, 0.0)
	var rim := Color(0.500, 0.360, 0.210, 0.0)
	var last: Vector3 = at - side * size
	for i: int in range(1, 6):
		var next: Vector3 = at + (side * -cos(PI * i / 5.0) + level * sin(PI * i / 5.0)) * size
		sketch.triangle([at + Vector3.UP * size * 0.45, last, next], [Vector3.UP, level, level], [brown, rim, rim])
		sketch.triangle([at - Vector3.UP * size * 0.25, next, last], [Vector3.DOWN, level, level], [brown, rim, rim])
		last = next


## Flat uneven heap of earth.
static func _mound(sketch: PlantSketch, at: Vector3, half: Vector2, high: float, color: Color, rng: RandomNumberGenerator) -> void:
	const SIDES: int = 9
	var rim := PackedVector3Array()
	for i: int in SIDES:
		var angle: float = TAU * i / SIDES
		rim.append(at + Vector3(cos(angle) * half.x, 0, sin(angle) * half.y) * rng.randf_range(0.8, 1.2))
	for i: int in SIDES:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % SIDES]
		sketch.triangle([a, at + Vector3.UP * high, b], [(a - at + Vector3.UP * half.x).normalized(), Vector3.UP, (b - at + Vector3.UP * half.x).normalized()],
				[color * 0.8, _shade(color, rng, 0.2), color * 0.8])
