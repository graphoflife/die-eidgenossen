class_name ShopGoods
extends RefCounted
## What a workshop sells and the tool that hangs outside as its sign. Signs
## carry no writing: hardly anybody could read.

enum Trade { BAKER, COBBLER, SMITH, POTTER, COOPER, CLOTH, CHEESE, LOCKS }

const IRON := Color(0.075, 0.070, 0.066, 0.0)
const GILT := Color(0.520, 0.300, 0.060, 0.0)
const CRUST := Color(0.480, 0.235, 0.070, 0.0)
const LEATHER := Color(0.240, 0.090, 0.035, 0.0)
const CHEESE := Color(0.640, 0.420, 0.110, 0.0)
const DYED: Array[Color] = [Color(0.45, 0.060, 0.040, 0.35), Color(0.060, 0.120, 0.270, 0.35), Color(0.50, 0.32, 0.07, 0.35), Color(0.09, 0.20, 0.09, 0.35)]


## place: middle of the counter top, x along the counter, z to the street.
static func lay_out(sketch: MeshSketch, place: Transform3D, wide: float, trade: Trade, rng: RandomNumberGenerator) -> void:
	var count: int = int(wide / 0.30)
	for i: int in count:
		var x: float = ((i + 0.5) / count - 0.5) * (wide - 0.1)
		var at := func(dx: float, y: float, z: float) -> Vector3: return place * Vector3(x + dx, y, z + rng.randf_range(-0.03, 0.03))
		match trade:
			Trade.BAKER:
				for z: float in [-0.12, 0.12]:
					sketch.stick(at.call(0, 0.0, z), at.call(0, 0.11, z), 0.13, 0.07, 7, BuildingParts.shade(CRUST, rng))
			Trade.COBBLER:
				for dx: float in [-0.06, 0.06]:
					sketch.box(place * Vector3(x + dx, 0.05, 0.02), Vector3(0.08, 0.08, 0.25), BuildingParts.shade(LEATHER, rng), place.basis)
					sketch.box(place * Vector3(x + dx, 0.14, -0.06), Vector3(0.075, 0.14, 0.09), BuildingParts.shade(LEATHER, rng), place.basis)
			Trade.SMITH:
				sketch.stick(at.call(-0.08, 0.03, -0.14), at.call(0.06, 0.03, 0.18), 0.018, 0.018, 4, IRON * 2.0)
				sketch.box(at.call(0.05, 0.05, 0.16), Vector3(0.16, 0.07, 0.07), IRON * 1.6, place.basis)
			Trade.POTTER:
				pot_pair(sketch, place * Vector3(x, 0, -0.10), place * Vector3(x + 0.05, 0, 0.13), rng)
			Trade.COOPER:
				sketch.stick(at.call(0, 0, 0), at.call(0, 0.20, 0), 0.10, 0.13, 8, BuildingParts.shade(BuildingParts.PLANK, rng))
				sketch.stick(at.call(0, 0.05, 0), at.call(0, 0.08, 0), 0.125, 0.127, 8, IRON)
			Trade.CLOTH:
				sketch.stick(place * Vector3(x, 0.08, -0.22), place * Vector3(x, 0.08, 0.24), 0.085, 0.085, 7, DYED[(i + int(trade)) % DYED.size()])
				if i % 2 == 0:
					sketch.stick(place * Vector3(x + 0.12, 0.21, -0.22), place * Vector3(x + 0.12, 0.21, 0.20), 0.075, 0.075, 7, DYED[(i + 2) % DYED.size()])
			Trade.CHEESE:
				var high: float = rng.randf_range(0.10, 0.24)
				var foot: Vector3 = at.call(0, 0, 0)
				sketch.cut_log(foot, foot + Vector3.UP * high, 0.135, BuildingParts.shade(CHEESE, rng), CHEESE * 1.1, 9)
			Trade.LOCKS:
				sketch.box(at.call(0, 0.06, 0), Vector3(0.18, 0.12, 0.13), BuildingParts.shade(BuildingParts.PLANK, rng), place.basis)
				sketch.box(at.call(0, 0.06, 0.07), Vector3(0.06, 0.07, 0.02), GILT, place.basis)


static func pot_pair(sketch: MeshSketch, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	StreetProps.pot(sketch, a, rng, rng.randf_range(0.9, 1.4))
	StreetProps.pot(sketch, b, rng, rng.randf_range(0.6, 0.9))


## Wrought iron arm that stands out of the wall (z), the tool hanging below.
static func hang_sign(sketch: MeshSketch, place: Transform3D, trade: Trade) -> void:
	sketch.set_gloom(0.0)
	var p := func(x: float, y: float, z: float) -> Vector3: return place * Vector3(x, y, z)
	sketch.stick(p.call(0, 0, 0), p.call(0, 0, 1.02), 0.022, 0.016, 4, IRON)
	# A curl below the arm.
	var last: Vector3 = p.call(0, -0.42, 0.0)
	for i: int in 7:
		var angle: float = -PI * 0.5 + i * 0.62
		var next: Vector3 = p.call(0, -0.20 + sin(angle) * 0.17, 0.17 - cos(angle) * 0.14 + i * 0.022)
		sketch.stick(last, next, 0.013, 0.013, 3, IRON)
		last = next
	for z: float in [0.60, 0.88]:
		sketch.stick(p.call(0, 0, z), p.call(0, -0.14, z), 0.008, 0.008, 3, IRON)
	# The sign hangs in the plane that people see as they walk along.
	var s := func(u: float, v: float) -> Vector3: return place * Vector3(0, -0.42 + v, 0.74 + u)
	match trade:
		Trade.BAKER:
			var before: Vector3 = s.call(-0.16, -0.16)
			for point: Vector2 in [Vector2(0.12, 0.10), Vector2(0.24, 0.20), Vector2(0.26, 0.04), Vector2(0.12, -0.16), Vector2(-0.12, -0.16), Vector2(-0.26, 0.04), Vector2(-0.24, 0.20), Vector2(-0.12, 0.10), Vector2(0.16, -0.16)] as Array[Vector2]:
				var here: Vector3 = s.call(point.x, point.y)
				sketch.stick(before, here, 0.038, 0.038, 5, CRUST * 1.15)
				before = here
		Trade.COBBLER:
			sketch.box(s.call(-0.10, 0.06), Vector3(0.10, 0.40, 0.17), LEATHER * 1.7, place.basis)
			sketch.box(s.call(0.03, -0.15), Vector3(0.11, 0.13, 0.42), LEATHER * 1.7, place.basis)
			sketch.box(s.call(0.02, -0.23), Vector3(0.12, 0.04, 0.46), GILT, place.basis)
		Trade.SMITH:
			var before: Vector3 = s.call(-0.17, -0.20)
			for i: int in 7:
				var angle: float = PI * (1.12 - i * 1.24 / 6.0)
				var here: Vector3 = s.call(cos(angle) * 0.21, sin(angle) * 0.24)
				sketch.stick(before, here, 0.036, 0.036, 4, IRON * 2.6)
				before = here
			sketch.stick(before, s.call(0.17, -0.20), 0.036, 0.036, 4, IRON * 2.6)
		Trade.POTTER:
			var foot: Vector3 = s.call(0, -0.24)
			var up: Vector3 = place.basis.y.normalized()
			for ring: Vector4 in [Vector4(0.0, 0.09, 0.14, 0.17), Vector4(0.14, 0.17, 0.30, 0.08), Vector4(0.30, 0.08, 0.40, 0.11)]:
				sketch.stick(foot + up * ring.x, foot + up * ring.z, ring.y, ring.w, 9, Color(0.10, 0.22, 0.12, 0.0))
			sketch.stick(s.call(0.14, -0.02), s.call(0.24, 0.05), 0.02, 0.02, 4, Color(0.10, 0.22, 0.12, 0.0))
			sketch.stick(s.call(0.24, 0.05), s.call(0.10, 0.14), 0.02, 0.02, 4, Color(0.10, 0.22, 0.12, 0.0))
		Trade.COOPER:
			var side: Vector3 = place.basis.z.normalized()
			var middle: Vector3 = s.call(0, 0)
			sketch.cut_log(middle - side * 0.24, middle, 0.13, BuildingParts.PLANK, BuildingParts.CUT_WOOD, 9)
			sketch.cut_log(middle, middle + side * 0.24, 0.13, BuildingParts.PLANK, BuildingParts.CUT_WOOD, 9)
			for z: float in [-0.17, 0.10]:
				sketch.stick(middle + side * z, middle + side * (z + 0.05), 0.142, 0.142, 9, IRON)
		Trade.CLOTH:
			# Shears.
			for turn: float in [-1.0, 1.0]:
				sketch.stick(s.call(turn * 0.09, 0.20), s.call(0, 0.02), 0.022, 0.022, 4, IRON * 2.6)
				sketch.box(s.call(turn * 0.06, -0.14), Vector3(0.03, 0.36, 0.075), IRON * 3.0, place.basis * Basis(Vector3.RIGHT, -turn * 0.28))
			sketch.stick(s.call(-0.09, 0.20), s.call(0.09, 0.20), 0.022, 0.022, 4, IRON * 2.6)
		Trade.CHEESE:
			var out: Vector3 = place.basis.x.normalized() * 0.05
			var middle: Vector3 = s.call(0, 0)
			sketch.cut_log(middle - out, middle + out, 0.22, CHEESE * 0.7, CHEESE, 11)
		Trade.LOCKS:
			sketch.stick(s.call(0, 0.12), s.call(0, -0.26), 0.03, 0.03, 5, GILT)
			for v: float in [-0.23, -0.14]:
				sketch.box(s.call(0.07, v), Vector3(0.04, 0.05, 0.13), GILT, place.basis)
			var before: Vector3 = s.call(0.0, 0.10)
			for i: int in 7:
				var angle: float = -PI * 0.5 + TAU * (i + 1) / 7.0
				var here: Vector3 = s.call(cos(angle) * 0.10, 0.20 + sin(angle) * 0.10)
				sketch.stick(before, here, 0.026, 0.026, 4, GILT)
				before = here
