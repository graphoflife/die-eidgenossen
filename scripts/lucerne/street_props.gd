class_name StreetProps
extends RefCounted
## Things that stand about in streets and yards. Each is drawn at a place whose
## origin lies on the ground, z pointing away from the wall behind it.

const HOOP := Color(0.085, 0.070, 0.055, 0.0)
const CLAY := Color(0.440, 0.150, 0.060, 0.0)
const SACK := Color(0.420, 0.310, 0.170, 0.35)
const LINEN := Color(0.720, 0.650, 0.500, 0.35)
const WASHED: Array[Color] = [Color(0.74, 0.67, 0.52, 0.35), Color(0.74, 0.67, 0.52, 0.35), Color(0.34, 0.075, 0.045, 0.35), Color(0.10, 0.20, 0.27, 0.35), Color(0.58, 0.38, 0.12, 0.35)]
const GOODS: Array[Color] = [Color(0.13, 0.26, 0.05, 0.0), Color(0.50, 0.075, 0.035, 0.0), Color(0.58, 0.34, 0.09, 0.0), Color(0.48, 0.42, 0.28, 0.0)]


static func barrel(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator, scale: float = 1.0) -> void:
	const SIDES: int = 9
	var wood: Color = BuildingParts.shade(BuildingParts.PLANK * 0.8, rng)
	wood.a = 0.0
	var foot: Vector3 = place.origin
	var up: Vector3 = Vector3.UP * scale
	sketch.disc(foot, Vector3.DOWN, 0.25 * scale, SIDES, wood)
	sketch.stick(foot, foot + up * 0.44, 0.25 * scale, 0.33 * scale, SIDES, wood)
	sketch.stick(foot + up * 0.44, foot + up * 0.90, 0.33 * scale, 0.26 * scale, SIDES, wood)
	sketch.disc(foot + up * 0.892, Vector3.UP, 0.26 * scale, SIDES, BuildingParts.CUT_WOOD * 0.7)
	for y: float in [0.12, 0.70]:
		sketch.stick(foot + up * y, foot + up * (y + 0.07), (0.285 if y < 0.4 else 0.315) * scale, (0.30 if y < 0.4 else 0.295) * scale, SIDES, HOOP)


static func crate(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator) -> void:
	var wood: Color = BuildingParts.shade(BuildingParts.PLANK, rng)
	for i: int in 3:
		sketch.box(place * Vector3(0, 0.09 + i * 0.17, 0), Vector3(0.74, 0.155, 0.52), BuildingParts.shade(wood, rng, 0.12), place.basis)
	for x: float in [-0.33, 0.33]:
		sketch.box(place * Vector3(x, 0.26, 0.27), Vector3(0.09, 0.52, 0.035), wood * 0.8, place.basis)


## Wicker basket full of something to eat.
static func basket(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator) -> void:
	var foot: Vector3 = place.origin
	sketch.stick(foot, foot + Vector3.UP * 0.26, 0.19, 0.27, 9, Color(0.38, 0.23, 0.09, 0.0))
	sketch.stick(foot + Vector3.UP * 0.24, foot + Vector3.UP * 0.29, 0.285, 0.285, 9, Color(0.30, 0.17, 0.06, 0.0))
	var goods: Color = GOODS[rng.randi() % GOODS.size()]
	for i: int in 8:
		var out: Vector3 = Vector3(0.17 if i > 0 else 0.0, 0, 0).rotated(Vector3.UP, TAU * i / 7.0)
		var p: Vector3 = foot + out + Vector3.UP * rng.randf_range(0.20, 0.25)
		sketch.stick(p, p + Vector3.UP * 0.09, 0.09, 0.06, 6, BuildingParts.shade(goods, rng))
		sketch.stick(p + Vector3.UP * 0.09, p + Vector3.UP * 0.12, 0.06, 0.01, 6, BuildingParts.shade(goods, rng))


static func bench(sketch: MeshSketch, place: Transform3D, wide: float, rng: RandomNumberGenerator) -> void:
	sketch.box(place * Vector3(0, 0.45, 0), Vector3(wide, 0.08, 0.36), BuildingParts.shade(BuildingParts.PLANK, rng), place.basis)
	for x: float in [-0.38, 0.38]:
		for z: float in [-0.11, 0.11]:
			sketch.stick(place * Vector3(x * wide * 1.06, -0.1, z * 1.5), place * Vector3(x * wide, 0.43, z), 0.035, 0.04, 5, BuildingParts.OLD_LOG)


## Split logs stacked against a wall. Origin: middle of the foot.
static func firewood(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator, wide: float, rows: int = 5) -> void:
	var columns: int = maxi(int(wide / 0.20), 2)
	for row: int in rows:
		for column: int in columns:
			var x: float = ((column + 0.5 + 0.5 * (row % 2)) / (columns + 0.5) - 0.5) * wide
			var y: float = 0.09 + row * 0.165
			var out: float = rng.randf_range(0.12, 0.24)
			var a: Vector3 = place * Vector3(x, y, out)
			var b: Vector3 = place * Vector3(x, y, -0.25)
			var bark: Color = BuildingParts.shade(BuildingParts.OLD_LOG, rng)
			var wood: Color = BuildingParts.shade(BuildingParts.CUT_WOOD * 1.15, rng, 0.25)
			wood.a = 0.0
			sketch.stick(b, a, 0.10, 0.095, 5, bark)
			sketch.disc(a, place.basis.z.normalized(), 0.097, 5, wood)
	for side: float in [-1.0, 1.0]:
		sketch.stick(place * Vector3(side * (wide * 0.5 + 0.06), -0.2, 0.05), place * Vector3(side * (wide * 0.5 + 0.05), rows * 0.165 + 0.28, 0.0), 0.045, 0.04, 5, BuildingParts.OLD_LOG)


static func sacks(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator) -> void:
	for spot: Vector3 in [Vector3(-0.25, 0, 0), Vector3(0.24, 0, 0.04), Vector3(0.0, 0, 0.28)]:
		var foot: Vector3 = place * spot
		var color: Color = BuildingParts.shade(SACK, rng, 0.2)
		var lean := Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06))
		for ring: Vector4 in [Vector4(0.0, 0.19, 0.18, 0.25), Vector4(0.18, 0.25, 0.42, 0.20), Vector4(0.42, 0.20, 0.54, 0.05), Vector4(0.54, 0.05, 0.63, 0.10)]:
			sketch.stick(foot + lean * ring.x + Vector3.UP * ring.x, foot + lean * ring.z + Vector3.UP * ring.z, ring.y, ring.w, 8, color)


## From the foot to the top; across = direction of the rungs.
static func ladder(sketch: MeshSketch, from: Vector3, to: Vector3, across: Vector3) -> void:
	var side: Vector3 = across.normalized() * 0.20
	for end: float in [-1.0, 1.0]:
		sketch.stick(from + side * end * 1.15, to + side * end, 0.035, 0.03, 5, BuildingParts.PLANK * 0.9)
	var rungs: int = int(from.distance_to(to) / 0.32)
	for i: int in range(1, rungs):
		var p: Vector3 = from.lerp(to, float(i) / rungs)
		sketch.stick(p - side * 1.1, p + side * 1.1, 0.02, 0.02, 4, BuildingParts.PLANK * 0.7)


static func wheel(sketch: MeshSketch, middle: Vector3, axle: Vector3, radius: float) -> void:
	const PARTS: int = 10
	var spoke: Vector3 = axle.cross(Vector3.UP).normalized() * radius
	for i: int in PARTS:
		var a: Vector3 = middle + spoke.rotated(axle, TAU * i / PARTS)
		var b: Vector3 = middle + spoke.rotated(axle, TAU * (i + 1) / PARTS)
		sketch.stick(a, b, 0.045, 0.045, 4, BuildingParts.OLD_LOG)
		if i % 2 == 0:
			sketch.stick(middle, a, 0.03, 0.025, 4, BuildingParts.PLANK)
	sketch.cut_log(middle - axle * 0.09, middle + axle * 0.09, 0.075, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 7)


## Two-wheeled cart, long side along z.
static func handcart(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator) -> void:
	var axle: Vector3 = place.basis.x.normalized()
	for x: float in [-0.52, 0.52]:
		wheel(sketch, place * Vector3(x, 0.42, 0), axle, 0.40)
	sketch.stick(place * Vector3(-0.52, 0.42, 0), place * Vector3(0.52, 0.42, 0), 0.04, 0.04, 5, BuildingParts.OLD_LOG)
	var tip := place * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, 0.56, 0))
	for i: int in 4:
		sketch.box(tip * Vector3((i - 1.5) * 0.21, 0, 0), Vector3(0.20, 0.05, 1.35), BuildingParts.shade(BuildingParts.PLANK, rng), tip.basis)
	for x: float in [-0.42, 0.42]:
		sketch.box(tip * Vector3(x, 0.17, 0), Vector3(0.045, 0.28, 1.35), BuildingParts.shade(BuildingParts.PLANK, rng), tip.basis)
		sketch.stick(tip * Vector3(x, -0.03, -0.5), tip * Vector3(x * 0.9, 0.0, -1.6), 0.035, 0.03, 5, BuildingParts.OLD_LOG)
	sketch.box(tip * Vector3(0, 0.17, 0.66), Vector3(0.84, 0.28, 0.045), BuildingParts.shade(BuildingParts.PLANK, rng), tip.basis)
	match rng.randi() % 3:
		0:
			for i: int in 3:
				var p := tip * Vector3(rng.randf_range(-0.2, 0.2), 0.05, -0.35 + i * 0.35)
				sketch.stick(p, p + Vector3.UP * 0.30, 0.20, 0.18, 7, BuildingParts.shade(SACK, rng))
				sketch.stick(p + Vector3.UP * 0.30, p + Vector3.UP * 0.40, 0.18, 0.05, 7, BuildingParts.shade(SACK, rng))
		1:
			for i: int in 9:
				var x: float = (i % 3 - 1) * 0.22
				var y: float = 0.12 + int(i / 3.0) * 0.15
				sketch.cut_log(tip * Vector3(x, y, -0.6), tip * Vector3(x + 0.04, y, 0.6), 0.09, BuildingParts.shade(BuildingParts.OLD_LOG, rng), BuildingParts.CUT_WOOD, 5)
		_:
			basket(sketch, tip * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0.25)), rng)
			basket(sketch, tip * Transform3D(Basis.IDENTITY, Vector3(0.05, 0.03, -0.35)), rng)


static func pot(sketch: MeshSketch, foot: Vector3, rng: RandomNumberGenerator, scale: float = 1.0) -> void:
	var color: Color = BuildingParts.shade(CLAY if rng.randf() < 0.65 else Color(0.11, 0.20, 0.09, 0.0), rng, 0.2)
	sketch.stick(foot, foot + Vector3.UP * 0.09 * scale, 0.05 * scale, 0.09 * scale, 7, color)
	sketch.stick(foot + Vector3.UP * 0.09 * scale, foot + Vector3.UP * 0.19 * scale, 0.09 * scale, 0.05 * scale, 7, color)
	sketch.stick(foot + Vector3.UP * 0.19 * scale, foot + Vector3.UP * 0.22 * scale, 0.05 * scale, 0.065 * scale, 7, color)
	sketch.disc(foot + Vector3.UP * 0.215 * scale, Vector3.UP, 0.064 * scale, 7, color * 0.3)


## Line with washing. The cloth sways, see building.gdshader.
static func washing(sketch: MeshSketch, from: Vector3, to: Vector3, rng: RandomNumberGenerator, tones: Array = WASHED) -> void:
	var long: float = from.distance_to(to)
	var sag: float = long * 0.045
	var rope := func(share: float) -> Vector3: return from.lerp(to, share) - Vector3.UP * sag * 4.0 * share * (1.0 - share)
	const PARTS: int = 5
	for i: int in PARTS:
		sketch.stick(rope.call(float(i) / PARTS), rope.call(float(i + 1) / PARTS), 0.012, 0.012, 3, Color(0.30, 0.23, 0.13, 0.0))
	var t: float = 0.08
	while t < 0.88:
		var wide: float = rng.randf_range(0.45, 0.95) / long
		if t + wide > 0.95:
			break
		_cloth(sketch, rope.call(t), rope.call(t + wide), rng.randf_range(0.6, 1.15), BuildingParts.shade(tones[rng.randi() % tones.size()], rng, 0.1))
		t += wide + rng.randf_range(0.10, 0.5) / long


static func _cloth(sketch: MeshSketch, a: Vector3, b: Vector3, drop: float, color: Color) -> void:
	const ROWS: int = 2
	var out: Vector3 = (b - a).cross(Vector3.UP).normalized()
	# How loose the cloth hangs grows downwards.
	sketch.set_gloom(1.0, 0.0, minf(a.y, b.y) - drop, maxf(a.y, b.y))
	for row: int in ROWS:
		var y0 := Vector3.DOWN * drop * row / ROWS
		var y1 := Vector3.DOWN * drop * (row + 1) / ROWS
		var bulge0: Vector3 = out * 0.05 * row
		var bulge1: Vector3 = out * 0.05 * (row + 1)
		sketch.quad(a + y1 + bulge1, a + y0 + bulge0, b + y0 + bulge0, b + y1 + bulge1, color)
		sketch.quad(b + y1 + bulge1, b + y0 + bulge0, a + y0 + bulge0, a + y1 + bulge1, color)
	sketch.set_gloom(0.0)


## Draw well with a roof on two posts.
static func well(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator, stone: Color, of_field_stones: bool = false) -> void:
	const SIDES: int = 10
	var foot: Vector3 = place.origin
	for ring: int in 3:
		for i: int in SIDES:
			var turn := Basis(Vector3.UP, TAU * i / SIDES)
			sketch.box(foot + turn * Vector3(0, 0.10 + ring * 0.29, 0.84), Vector3(0.60, 0.28, 0.28), BuildingParts.shade(stone * Color(0.7, 0.7, 0.7, 1.0), rng, 0.1), turn)
	for i: int in SIDES:
		# Fitted stones around, worn slabs on top.
		var turn := Basis(Vector3.UP, TAU * i / SIDES)
		if of_field_stones:
			for row: int in 4:
				var wide: float = rng.randf_range(0.42, 0.72)
				var side: float = (0.16 if row % 2 == 0 else -0.16) + rng.randf_range(-0.05, 0.05)
				StoneWork.boulder(sketch, Transform3D(turn * Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08)), foot + turn * Vector3(side, 0.05 + row * 0.215, 0.92)), Vector3(wide, rng.randf_range(0.23, 0.31), 0.40), rng, StoneWork.tone(stone, rng, 0.22))
		else:
			StoneWork.courses(sketch, Transform3D(turn, foot + turn * Vector3(-0.325, -0.2, 0.98)), 0.65, Vector2.ZERO, Vector2(0.98, 0.98), rng, stone, 0.24, 0.045)
		StoneWork.boulder(sketch, Transform3D(turn, foot + turn * Vector3(0, 0.84, 0.86)), Vector3(0.66, 0.15, 0.42), rng, StoneWork.tone(stone, rng, 0.15))
	for i: int in SIDES:
		var a: Vector3 = Vector3(0, 0.45, 0.75).rotated(Vector3.UP, TAU * i / SIDES)
		var b: Vector3 = Vector3(0, 0.45, 0.75).rotated(Vector3.UP, TAU * (i + 1) / SIDES)
		sketch.triangle(foot + Vector3.UP * 0.45, foot + b, foot + a, [Vector3.UP, Vector3.UP, Vector3.UP], [Color(0.018, 0.034, 0.036, 0.0), Color(0.018, 0.034, 0.036, 0.0), Color(0.018, 0.034, 0.036, 0.0)])
	for x: float in [-0.95, 0.95]:
		sketch.box(place * Vector3(x, 1.15, 0), Vector3(0.15, 2.5, 0.15), BuildingParts.shade(BuildingParts.LOG, rng), place.basis)
	sketch.stick(place * Vector3(-1.15, 1.85, 0), place * Vector3(1.1, 1.85, 0), 0.09, 0.09, 7, BuildingParts.OLD_LOG)
	sketch.stick(place * Vector3(1.1, 1.85, 0), place * Vector3(1.1, 1.55, 0.18), 0.03, 0.03, 5, HOOP)
	sketch.stick(place * Vector3(0.1, 1.85, 0.08), place * Vector3(0.1, 1.15, 0.08), 0.015, 0.015, 4, Color(0.30, 0.23, 0.13, 0.0))
	sketch.stick(place * Vector3(0.1, 0.85, 0.08), place * Vector3(0.1, 1.13, 0.08), 0.12, 0.15, 8, BuildingParts.PLANK)
	for side: float in [-1.0, 1.0]:
		TownParts.roof(sketch, place * Vector3(-1.35, 2.15, side * 0.95), place * Vector3(1.35, 2.15, side * 0.95), place * Vector3(1.35, 2.85, 0), place * Vector3(-1.35, 2.85, 0), Color(0.300, 0.190, 0.095, 0.5))


## Heap of hay with a fork in it.
static func hay(sketch: MeshSketch, place: Transform3D, rng: RandomNumberGenerator, size: float = 1.0, loose: int = 16) -> void:
	var foot: Vector3 = place.origin
	var straw := Color(0.300, 0.245, 0.105, 0.35)
	const LAYERS: int = 9
	const HIGH: float = 1.55
	# A settled mound: fat below the middle, round on top, a little crooked.
	var rings: Array[Vector2] = []
	for i: int in LAYERS + 1:
		var share: float = float(i) / LAYERS
		rings.append(Vector2(0.98 * pow(1.0 - pow(share, 2.4), 0.62) * (0.90 + 0.10 * sin(share * PI)) + 0.03, share * HIGH - 0.08))
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
	for i: int in LAYERS:
		var low: Vector3 = foot + (lean * float(i) / LAYERS + Vector3.UP * rings[i].y) * size
		var top: Vector3 = foot + (lean * float(i + 1) / LAYERS + Vector3.UP * rings[i + 1].y) * size
		sketch.stick(low, top, rings[i].x * size, rings[i + 1].x * size, 14, BuildingParts.shade(straw, rng, 0.05))
		# Loose stalks hang down along the outside.
		for k: int in loose:
			var out: Vector3 = Basis(Vector3.UP, rng.randf() * TAU).z
			var aside: Vector3 = out.cross(Vector3.UP) * rng.randf_range(-0.10, 0.10)
			var from: Vector3 = top + out * (rings[i + 1].x + 0.01) * size
			var to: Vector3 = low + (out * (rings[i].x + rng.randf_range(0.015, 0.05)) + aside - Vector3.UP * rng.randf_range(0.0, 0.10)) * size
			sketch.stick(from, to, 0.022, 0.006, 3, BuildingParts.shade(straw, rng, 0.22))
	sketch.stick(foot + Vector3.UP * size, foot + Vector3(0.05, 1.95, 0.03) * size, 0.035, 0.028, 5, BuildingParts.OLD_LOG)
	sketch.stick(foot + Vector3(0.2, 0.6, 0.3) * size, foot + Vector3(0.65, 2.0, 0.75) * size, 0.022, 0.022, 5, BuildingParts.PLANK)
