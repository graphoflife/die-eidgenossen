class_name StoneWork
extends RefCounted
## Masonry from single stones: fitted field stones in courses, coping, loose
## boulders. Everything goes into a MeshSketch and works on any thread.

const JOINT: float = 0.011


## Courses of irregular stones that fit into each other, in the plane of
## `frame` (x along, y up, z out), from x = 0 to `wide`. The upper edge runs
## from high.x to high.y, the ground from low.x to low.y; stones below it are
## left out.
static func courses(sketch: MeshSketch, frame: Transform3D, wide: float, low: Vector2, high: Vector2, rng: RandomNumberGenerator, color: Color,
		course: float = 0.22, proud: float = 0.05, spread: float = 0.22) -> void:
	var tall: float = maxf(high.x - low.x, high.y - low.y)
	if tall < 0.05 or wide < 0.12:
		return
	var rows: int = maxi(roundi(tall / course), 1)
	# Lines between the courses, as shares of the height. They wander.
	var lines := PackedFloat32Array([0.0])
	for i: int in rows:
		lines.append(lines[i] + rng.randf_range(0.65, 1.4))
	var whole: float = lines[rows]
	var phase: float = rng.randf() * TAU
	for row: int in rows:
		var upper: float = lines[row] / whole
		var lower: float = lines[row + 1] / whole
		var thick: float = (lower - upper) * tall
		var x: float = 0.0
		var slant: float = 0.0
		while x < wide - 0.001:
			var to: float = x + thick * rng.randf_range(0.8, 2.6)
			if wide - to < thick * 0.7:
				to = wide
			var next: float = 0.0 if to == wide else rng.randf_range(-0.16, 0.16) * thick
			var middle: float = (x + to) * 0.5
			if _line(high, wide, tall, middle, upper, thick, phase, row) > lerpf(low.x, low.y, middle / wide) - 0.02:
				var outline := PackedVector2Array()
				outline.append(Vector2(x - slant, _line(high, wide, tall, x, lower, thick, phase, row + 1)))
				outline.append(Vector2(middle + rng.randf_range(-0.2, 0.2) * (to - x), _line(high, wide, tall, middle, lower, thick, phase, row + 1) + rng.randf_range(-0.01, 0.015)))
				outline.append(Vector2(to - next, _line(high, wide, tall, to, lower, thick, phase, row + 1)))
				outline.append(Vector2(to + next, _line(high, wide, tall, to, upper, thick, phase, row)))
				outline.append(Vector2(middle + rng.randf_range(-0.2, 0.2) * (to - x), _line(high, wide, tall, middle, upper, thick, phase, row) + rng.randf_range(-0.015, 0.01)))
				outline.append(Vector2(x + slant, _line(high, wide, tall, x, upper, thick, phase, row)))
				sketch.stone(frame, _shrunk(outline, JOINT), proud * rng.randf_range(0.65, 1.25), minf(thick * 0.24, 0.06), tone(color, rng, spread))
				# A chip wedged into the joint.
				if thick > 0.12 and rng.randf() < 0.22 and to < wide:
					_chip(sketch, frame, outline[2], thick * rng.randf_range(0.16, 0.26), proud * 0.75, tone(color * 0.9, rng, spread), rng)
			x = to
			slant = next


static func _line(high: Vector2, wide: float, tall: float, x: float, share: float, thick: float, phase: float, row: int) -> float:
	var t: float = x / wide
	var y: float = lerpf(high.x, high.y, t) - share * tall
	if row == 0:
		return y
	return y + 0.13 * thick * (sin(x * 2.9 + phase + row * 2.1) + 0.6 * sin(x * 6.7 + phase * 1.7 + row * 4.3))


static func _shrunk(outline: PackedVector2Array, by: float) -> PackedVector2Array:
	var middle := Vector2.ZERO
	for p: Vector2 in outline:
		middle += p / outline.size()
	var result := PackedVector2Array()
	for p: Vector2 in outline:
		result.append(p - (p - middle).normalized() * by)
	return result


static func _chip(sketch: MeshSketch, frame: Transform3D, at: Vector2, size: float, proud: float, color: Color, rng: RandomNumberGenerator) -> void:
	var outline := PackedVector2Array()
	var turn: float = rng.randf() * TAU
	for i: int in 4:
		outline.append(at + Vector2.from_angle(turn + TAU * i / 4.0) * size * rng.randf_range(0.6, 1.0))
	sketch.stone(frame, outline, proud, size * 0.4, color, 0.02)


## Flat sheet of mortar behind the stones, in pieces that can follow a bent wall.
static func mortar(sketch: MeshSketch, frame: Transform3D, wide: float, low: Vector2, high: Vector2, color: Color) -> void:
	var parts: int = maxi(ceili(wide / 1.8), 1)
	for i: int in parts:
		var a: float = float(i) / parts
		var b: float = float(i + 1) / parts
		sketch.quad(frame * Vector3(a * wide, lerpf(low.x, low.y, a), 0), frame * Vector3(a * wide, lerpf(high.x, high.y, a), 0),
				frame * Vector3(b * wide, lerpf(high.x, high.y, b), 0), frame * Vector3(b * wide, lerpf(low.x, low.y, b), 0), color)


## Stone of four corners, given around the edge against the clock.
static func block(sketch: MeshSketch, frame: Transform3D, a: Vector2, b: Vector2, c: Vector2, d: Vector2, proud: float, color: Color, joint: float = 0.006, worn: float = 0.022) -> void:
	sketch.stone(frame, _shrunk(PackedVector2Array([a, b, c, d]), joint), proud, worn, color)


## Dry-stone wall that follows a bent line and an uneven upper edge. stations =
## places along its foot: x = onwards, y = up along the leaning face, z = out.
## tops = height of the wall at each of them. Long flat stones in layers, the
## thick ones at the foot, slabs on the top. earth = gets the dark filling behind the stones.
static func dry_wall(sketch: MeshSketch, stations: Array[Transform3D], tops: PackedFloat32Array, rng: RandomNumberGenerator, color: Color, earth: MeshSketch) -> void:
	const BURIED: float = 0.35
	const BACK: float = 0.55
	const EARTH := Color(0.120, 0.105, 0.080, 1.0)
	var reached := PackedFloat32Array([0.0])
	var high: float = 0.0
	for i: int in stations.size():
		high = maxf(high, tops[i])
		if i > 0:
			reached.append(reached[i - 1] + stations[i].origin.distance_to(stations[i - 1].origin))
			var a: Transform3D = stations[i - 1]
			var b: Transform3D = stations[i]
			earth.piece = 8.0
			earth.quad(a * Vector3(0, -BURIED, 0), a * Vector3(0, tops[i - 1], 0), b * Vector3(0, tops[i], 0), b * Vector3(0, -BURIED, 0), EARTH)
			earth.quad(a * Vector3(0, tops[i - 1], 0), a * Vector3(0, tops[i - 1] - 0.10, -BACK), b * Vector3(0, tops[i] - 0.10, -BACK), b * Vector3(0, tops[i], 0), EARTH)
			earth.piece = 9.0
	var long: float = reached[reached.size() - 1]
	var phase: float = rng.randf() * TAU
	var y: float = -BURIED + 0.1
	var row: int = 0
	while y < high:
		var thick: float = rng.randf_range(0.10, 0.16) + 0.07 * (1.0 - clampf(y / high, 0.0, 1.0))
		var x: float = -0.04
		var slant: float = 0.0
		while x < long:
			var to: float = minf(x + thick * rng.randf_range(1.6, 5.2), long + 0.04)
			var next: float = rng.randf_range(-0.16, 0.16) * thick
			var middle: float = (x + to) * 0.5
			var index: int = clampi(reached.bsearch(middle) - 1, 0, stations.size() - 2)
			var share: float = clampf((middle - reached[index]) / maxf(reached[index + 1] - reached[index], 0.001), 0.0, 1.0)
			var top: float = lerpf(tops[index], tops[index + 1], share)
			if y + thick * 0.6 < top and to - x > 0.07:
				var half: float = (to - x) * 0.5
				var outline := PackedVector2Array([Vector2(-half - slant, _joint(x, y, thick, phase, row)), Vector2(rng.randf_range(-0.2, 0.2) * half, _joint(middle, y, thick, phase, row) - rng.randf_range(0.0, 0.02)),
						Vector2(half - next, _joint(to, y, thick, phase, row)), Vector2(half + next, _joint(to, y + thick, thick, phase, row + 1)),
						Vector2(rng.randf_range(-0.3, 0.3) * half, _joint(middle, y + thick, thick, phase, row + 1) + rng.randf_range(-0.01, 0.015)), Vector2(-half + slant, _joint(x, y + thick, thick, phase, row + 1))])
				var frame: Transform3D = stations[index].interpolate_with(stations[index + 1], share)
				var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.07, 0.07), 0.0))
				sketch.stone(Transform3D(frame.basis * tilt, frame.origin), _shrunk(outline, 0.005), rng.randf_range(0.07, 0.14), thick * 0.11, tone(color, rng, 0.24), 0.05)
				if rng.randf() < 0.22:
					_chip(sketch, frame, outline[2] - Vector2(0.0, 0.01), thick * rng.randf_range(0.18, 0.30), 0.075, tone(color * 0.85, rng, 0.2), rng)
			x = to
			slant = next
		y += thick
		row += 1
	# Flat stones hold the top down.
	var at: float = 0.1
	while at < long - 0.05:
		var wide: float = rng.randf_range(0.45, 0.95)
		var index: int = clampi(reached.bsearch(at + wide * 0.5) - 1, 0, stations.size() - 2)
		var share: float = clampf((at + wide * 0.5 - reached[index]) / maxf(reached[index + 1] - reached[index], 0.001), 0.0, 1.0)
		var frame: Transform3D = stations[index].interpolate_with(stations[index + 1], share)
		var turn: Basis = frame.basis.orthonormalized() * Basis.from_euler(Vector3(rng.randf_range(-0.02, 0.07), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.04, 0.04)))
		boulder(sketch, Transform3D(turn, frame * Vector3(0, lerpf(tops[index], tops[index + 1], share) + 0.03, -0.12)), Vector3(wide * 1.12, rng.randf_range(0.09, 0.14), rng.randf_range(0.42, 0.56)), rng, tone(color, rng, 0.2))
		at += wide


static func _joint(x: float, y: float, thick: float, phase: float, row: int) -> float:
	return y + 0.10 * thick * (sin(x * 2.7 + phase + row * 2.1) + 0.6 * sin(x * 6.1 + phase * 1.7 + row * 4.3))


## Flat stone to step on, sunk into the ground. place.y = up.
static func step(sketch: MeshSketch, place: Transform3D, wide: float, deep: float, high: float, rng: RandomNumberGenerator, color: Color) -> void:
	var outline := PackedVector2Array()
	for i: int in 7:
		var angle: float = TAU * i / 7.0 + 0.3
		var p := Vector2(signf(cos(angle)) * pow(absf(cos(angle)), 0.55), signf(sin(angle)) * pow(absf(sin(angle)), 0.55))
		outline.append(p * Vector2(wide, deep) * 0.5 * rng.randf_range(0.90, 1.04))
	sketch.stone(Transform3D(place.basis * Basis(Vector3.RIGHT, -PI * 0.5), place.origin), outline, high, 0.035, color, 0.22)


## Low fireplace: field stones around, flat slabs on top. foot = its middle on the floor.
static func hearth(sketch: MeshSketch, foot: Vector3, size: Vector3, rng: RandomNumberGenerator) -> void:
	const STONE := Color(0.300, 0.280, 0.240, 1.0)
	sketch.box(foot + Vector3.UP * (size.y * 0.5 - 0.02), size, Color(0.10, 0.085, 0.07, 1.0))
	for side: int in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * side)
		var wide: float = size.x if side % 2 == 0 else size.z
		var out: float = (size.z if side % 2 == 0 else size.x) * 0.5
		courses(sketch, Transform3D(turn, foot + turn * Vector3(-wide * 0.5 - 0.02, 0, out)), wide + 0.04, Vector2.ZERO, Vector2(size.y - 0.02, size.y - 0.02), rng, STONE, 0.18, 0.05)
	courses(sketch, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), foot + Vector3(-size.x * 0.5 - 0.03, size.y - 0.02, size.z * 0.5 + 0.03)), size.x + 0.06, Vector2.ZERO, Vector2(size.z + 0.06, size.z + 0.06), rng, STONE * Color(0.72, 0.70, 0.68, 1.0), 0.42, 0.035)


## Stones that keep the fire from a wooden wall, black from below.
static func sooty_wall(sketch: MeshSketch, frame: Transform3D, wide: float, high: float, rng: RandomNumberGenerator) -> void:
	const SOOT := Color(0.125, 0.115, 0.102, 1.0)
	mortar(sketch, frame, wide, Vector2.ZERO, Vector2(high, high), SOOT * Color(0.6, 0.6, 0.6, 1.0))
	sketch.quad(frame * Vector3(0, high, 0), frame * Vector3(0, high, -0.12), frame * Vector3(wide, high, -0.12), frame * Vector3(wide, high, 0), SOOT)
	courses(sketch, frame, wide, Vector2.ZERO, Vector2(high, high), rng, SOOT, 0.24, 0.05, 0.35)


## Warmer and cooler stones from one quarry.
static func tone(color: Color, rng: RandomNumberGenerator, spread: float) -> Color:
	var light: float = rng.randf_range(1.0 - spread, 1.0 + spread)
	var warm: float = rng.randf_range(-0.09, 0.09)
	return Color(color.r * light * (1.0 + warm), color.g * light, color.b * light * (1.0 - warm), 1.0)


## Round field stone, complete on all sides. size = its three diameters.
static func boulder(sketch: MeshSketch, place: Transform3D, size: Vector3, rng: RandomNumberGenerator, color: Color) -> void:
	const AROUND: int = 7
	const RINGS: Array[Vector2] = [Vector2(0.62, -0.42), Vector2(1.0, -0.10), Vector2(0.93, 0.22), Vector2(0.52, 0.46)]
	var dents := PackedFloat32Array()
	for i: int in AROUND:
		dents.append(rng.randf_range(0.80, 1.10))
	var bed := Transform3D(place.basis * Basis.from_scale(size), place.origin)
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for ring: int in RINGS.size():
		var line := PackedVector3Array()
		var ways := PackedVector3Array()
		for i: int in AROUND + 1:
			var angle: float = TAU * (i % AROUND) / AROUND
			var out: float = RINGS[ring].x * 0.5 * dents[i % AROUND]
			var p := Vector3(cos(angle) * out, RINGS[ring].y * (0.9 + 0.2 * dents[(i + ring * 2) % AROUND] * 0.5), sin(angle) * out)
			line.append(bed * p)
			ways.append((place.basis * (Vector3(cos(angle), RINGS[ring].y * 1.9, sin(angle)) / size)).normalized())
		points.append(line)
		normals.append(ways)
	var tip: Vector3 = bed * Vector3(0.02, 0.52, -0.03)
	var foot: Vector3 = bed * Vector3(0, -0.5, 0)
	var up: Vector3 = place.basis.y.normalized()
	var c: Array[Color] = [color, color, color]
	sketch.piece = 8.0
	for i: int in AROUND:
		for ring: int in RINGS.size() - 1:
			sketch.triangle(points[ring][i], points[ring][i + 1], points[ring + 1][i + 1], [normals[ring][i], normals[ring][i + 1], normals[ring + 1][i + 1]], c)
			sketch.triangle(points[ring][i], points[ring + 1][i + 1], points[ring + 1][i], [normals[ring][i], normals[ring + 1][i + 1], normals[ring + 1][i]], c)
		sketch.triangle(points[3][i], points[3][i + 1], tip, [normals[3][i], normals[3][i + 1], up], c)
		sketch.triangle(points[0][i], foot, points[0][i + 1], [normals[0][i], -up, normals[0][i + 1]], c)
	sketch.piece = 9.0
