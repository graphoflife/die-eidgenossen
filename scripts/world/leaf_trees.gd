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
const KINDS: Dictionary = {
	beech = {number = 1, seed = 21, high = 12.6, from = 3.0, wide = 3.7, belly = 0.80, trunk = 0.28, trunk_top = 0.80, boughs = 19, rise = 0.75, twigs = 4,
		spray = 1.18, cell = Vector2(0, 0), hang = 0.10, rough = 0.22, bark = Color(0.265, 0.250, 0.215)},
	maple = {number = 2, seed = 34, high = 11.4, from = 2.6, wide = 4.6, belly = 0.72, trunk = 0.36, trunk_top = 0.52, boughs = 18, rise = 0.80, twigs = 4,
		spray = 1.36, cell = Vector2(1, 0), hang = 0.12, rough = 0.75, bark = Color(0.215, 0.180, 0.140)},
	alder = {number = 3, seed = 45, high = 10.6, from = 2.0, wide = 2.3, belly = 0.62, trunk = 0.19, trunk_top = 0.95, boughs = 19, rise = 0.55, twigs = 3,
		spray = 1.02, cell = Vector2(0, 0), hang = 0.12, rough = 0.9, bark = Color(0.135, 0.115, 0.100)},
	willow = {number = 4, seed = 52, high = 8.2, from = 1.6, wide = 3.7, belly = 0.70, trunk = 0.42, trunk_top = 0.42, boughs = 17, rise = 1.05, twigs = 4,
		spray = 1.45, cell = Vector2(0, 1), hang = 0.85, rough = 1.0, bark = Color(0.205, 0.170, 0.120)},
	cherry = {number = 5, seed = 63, high = 7.2, from = 1.9, wide = 2.9, belly = 0.80, trunk = 0.20, trunk_top = 0.55, boughs = 15, rise = 0.85, twigs = 4,
		spray = 1.0, cell = Vector2(0, 0), hang = 0.10, rough = 0.45, bark = Color(0.190, 0.115, 0.085), fruit = 34},
	pear = {number = 6, seed = 71, high = 8.8, from = 2.0, wide = 2.2, belly = 0.66, trunk = 0.21, trunk_top = 0.78, boughs = 16, rise = 1.10, twigs = 3,
		spray = 0.95, cell = Vector2(0, 0), hang = 0.12, rough = 1.0, bark = Color(0.165, 0.138, 0.110), fruit = 26},
	apple = {number = 7, seed = 78, high = 5.8, from = 1.7, wide = 3.1, belly = 0.74, trunk = 0.21, trunk_top = 0.38, boughs = 14, rise = 0.55, twigs = 4,
		spray = 0.98, cell = Vector2(0, 0), hang = 0.18, rough = 0.85, bark = Color(0.195, 0.165, 0.130), fruit = 34},
	birch = {number = 8, seed = 91, high = 11.8, from = 2.8, wide = 2.3, belly = 0.60, trunk = 0.155, trunk_top = 0.96, boughs = 18, rise = 0.95, twigs = 3,
		spray = 0.98, cell = Vector2(0, 0), hang = 0.60, rough = -1.0, bark = Color(0.560, 0.545, 0.500)},
	oak = {number = 16, seed = 107, high = 12.8, from = 2.4, wide = 5.2, belly = 0.76, trunk = 0.44, trunk_top = 0.46, boughs = 19, rise = 0.50, twigs = 4,
		spray = 1.40, cell = Vector2(0, 0), hang = 0.10, rough = 1.0, bark = Color(0.180, 0.150, 0.118)},
	ash = {number = 17, seed = 113, high = 14.2, from = 3.8, wide = 3.6, belly = 0.66, trunk = 0.29, trunk_top = 0.74, boughs = 17, rise = 1.05, twigs = 3,
		spray = 1.40, cell = Vector2(0, 1), hang = 0.18, rough = 0.7, bark = Color(0.235, 0.215, 0.178)},
	lime_tree = {number = 18, seed = 127, high = 13.4, from = 1.9, wide = 4.2, belly = 0.92, trunk = 0.40, trunk_top = 0.70, boughs = 20, rise = 0.72, twigs = 4,
		spray = 1.22, cell = Vector2(0, 0), hang = 0.26, rough = 0.6, bark = Color(0.200, 0.172, 0.138)},
	grey_alder = {number = 3, seed = 131, high = 8.8, from = 1.4, wide = 2.4, belly = 0.70, trunk = 0.15, trunk_top = 0.92, boughs = 17, rise = 0.70, twigs = 3,
		spray = 1.00, cell = Vector2(0, 0), hang = 0.10, rough = 0.25, bark = Color(0.290, 0.280, 0.250)},
	hazel = {number = 9, seed = 83, high = 3.7, from = 0.5, wide = 1.8, belly = 0.80, trunk = 0.0, trunk_top = 0.05, boughs = 12, rise = 1.4, twigs = 2,
		spray = 0.85, cell = Vector2(0, 0), hang = 0.15, rough = 0.3, bark = Color(0.215, 0.165, 0.110)},
}
## Which simple crown stands for which kind from afar.
const FAR_SHAPES: Dictionary = {beech = "beech", maple = "maple", alder = "alder", willow = "willow", cherry = "maple", pear = "alder", apple = "maple", birch = "alder",
	oak = "maple", ash = "alder", lime_tree = "beech", grey_alder = "alder"}
const BLOSSOM_CELL := Vector2(1, 1)


static func near(id: String) -> ArrayMesh:
	return _build(KINDS[id], true)


## Simple crown for everything beyond the detailed trees and for shadows.
static func far(id: String) -> ArrayMesh:
	return _build(KINDS[FAR_SHAPES[id]], false)


## Only some spots of leaves: 13 big ones for slopes hundreds of metres away,
## more and smaller ones as the shape that throws the shadow.
static func tiny(sprays: int = 13, size: float = 3.6) -> ArrayMesh:
	var plan: Dictionary = KINDS.beech
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed
	var sketch := PlantSketch.new()
	var crown := Crown.new(plan)
	sketch.strip(Vector3(0, -0.8, 0), crown.middle, 0.30, 0.15, plan.bark, 0.3, 0.0, 0.0)
	for i: int in sprays:
		var from: Vector3 = crown.middle.lerp(crown.surface((i + 0.5) / sprays, i * 2.4), 1.0 - size * 0.15)
		_spray(sketch, plan, crown, from, crown.out(from), size, 0.0, rng)
	return sketch.commit()


## Stretches a simple crown to the size of another kind.
static func far_scale(id: String, shape: String = "") -> Vector3:
	var own: Dictionary = KINDS[id]
	var other: Dictionary = KINDS[shape if shape != "" else FAR_SHAPES[id]]
	var wide: float = float(own.wide) / float(other.wide)
	return Vector3(wide, float(own.high) / float(other.high), wide)


static func _build(plan: Dictionary, detailed: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed
	var sketch := PlantSketch.new()
	var crown := Crown.new(plan)
	var trunk: Curve3D = _trunk(sketch, plan, rng, detailed)
	var boughs: int = plan.boughs if detailed else 12
	for i: int in boughs:
		var up: float = (i + 0.6) / boughs
		var angle: float = i * 2.4 + rng.randf_range(-0.35, 0.35)
		var target: Vector3 = crown.surface(up, angle) * Vector3(1, 1, 1)
		target = crown.middle.lerp(target, rng.randf_range(0.76, 0.98))
		_bough(sketch, plan, crown, trunk, target, rng, detailed)
	return sketch.commit()


## Trunk with a spreading foot and slight bends. Returns its line.
static func _trunk(sketch: PlantSketch, plan: Dictionary, rng: RandomNumberGenerator, detailed: bool) -> Curve3D:
	var line := Curve3D.new()
	line.bake_interval = 0.3
	var thick: float = plan.trunk
	var top: float = float(plan.high) * float(plan.trunk_top)
	if thick <= 0.0:
		line.add_point(Vector3(0, -0.2, 0))
		line.add_point(Vector3(0, 0.1, 0))
		return line
	var points := PackedVector3Array([Vector3(0, -0.7, 0), Vector3(0, 0.02, 0), Vector3(0, 0.35, 0), Vector3(0, 1.0, 0)])
	var radii := PackedFloat32Array([thick * 2.3, thick * 1.65, thick * 1.18, thick])
	var pieces: int = 5 if detailed else 2
	var at := Vector2.ZERO
	for i: int in pieces:
		var t: float = (i + 1.0) / pieces
		at += Vector2(rng.randfn(), rng.randfn()) * top * 0.022
		points.append(Vector3(at.x, lerpf(1.0, top, t), at.y))
		radii.append(thick * lerpf(0.98, 0.16 if float(plan.trunk_top) > 0.7 else 0.42, pow(t, 1.15)))
	if not detailed:
		points.remove_at(2)
		radii.remove_at(2)
	sketch.tube(points, radii, 8 if detailed else 4, plan.bark, plan.rough, PackedFloat32Array(), PackedFloat32Array([0.42, 0.30, 0.10]) if detailed else PackedFloat32Array())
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
	var knee: Vector3 = root.lerp(target, 0.45) + Vector3.UP * long * (0.10 + 0.10 * float(plan.rise)) + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * long * 0.06
	var tip: Vector3 = target - Vector3.UP * long * 0.10 * float(plan.hang)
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
		for i: int in 7:
			var t: float = rng.randf_range(0.55, 1.0)
			var from: Vector3 = root.lerp(knee, t).lerp(knee.lerp(tip, t), t)
			var way: Vector3 = ((from - crown.middle).normalized() * 0.8 + Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()) * 0.75).normalized()
			_spray(sketch, plan, crown, from - way * 0.55, way, float(plan.spray) * rng.randf_range(1.30, 1.75), t * t * long, rng)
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
		for k: int in 4 if i == twigs else 3:
			var s: float = [0.95, 0.60, 0.18, 0.75][k]
			var turned: Vector3 = (way * (1.0 if k == 0 else 0.55) + Vector3(rng.randfn(), rng.randfn() * 0.75 + 0.12, rng.randfn()) * 0.62).normalized()
			_spray(sketch, plan, crown, from.lerp(end, s), turned, float(plan.spray) * rng.randf_range(0.85, 1.28), swinging + reach * 0.5 * s, rng)
	if plan.has("fruit"):
		for i: int in ceili(float(plan.fruit) / float(plan.boughs)):
			var hangs: Vector3 = tip + Vector3(rng.randfn(), rng.randfn() - 0.3, rng.randfn()) * 0.50
			sketch.fruit(hangs, 0.045 if plan.number == 7 else (0.040 if plan.number == 6 else 0.022), long, rng.randf())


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
