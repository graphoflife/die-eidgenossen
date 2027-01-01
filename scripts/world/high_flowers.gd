class_name HighFlowers
extends RefCounted
## Flowers with a shape of their own: those of the high mountains, of bogs and
## of still water. About life size; simpler herbs: flower_meshes.gd.

const WOOLLY := Color(0.200, 0.235, 0.165)
const DARK_GREEN := Color(0.040, 0.095, 0.024)
static var UP := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])


static func make(shape: StringName) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(shape)
	var sketch := PlantSketch.new()
	match shape:
		&"edelweiss": _edelweiss(sketch, rng)
		&"trumpet_clusius": _trumpet(sketch, rng, Color(0.022, 0.046, 0.46))
		&"trumpet_koch": _trumpet(sketch, rng, Color(0.030, 0.062, 0.52))
		&"soldanella": _soldanella(sketch, rng)
		&"cushion": _cushion(sketch, rng)
		&"avens": _avens(sketch, rng)
		&"globe": _globe(sketch, rng)
		&"yellow_gentian": _yellow_gentian(sketch, rng)
		&"wool": _wool(sketch, rng)
		&"slipper": _slipper(sketch, rng)
		&"water_lily": _water_lily(sketch, rng)
		&"strawberries": _strawberries(sketch, rng)
	return sketch.commit()


## A few white woolly stars on short grey stems.
static func _edelweiss(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 9:
		_leaf(sketch, Vector3.ZERO, _way(i, rng), rng.randf_range(0.030, 0.055), 0.5, WOOLLY, 0.20)
	for i: int in 4:
		var foot: Vector3 = _way(i, rng) * 0.018 * i
		var top: Vector3 = foot + _way(i, rng) * 0.022 * i + Vector3.UP * rng.randf_range(0.055, 0.115)
		_stem(sketch, foot, top, 0.0022, WOOLLY)
		for k: int in 4:
			_leaf(sketch, foot.lerp(top, 0.25 + 0.2 * k), _way(k + i, rng), 0.026, 0.9, WOOLLY * 1.15, 0.22)
		var out: Vector3 = (Vector3.UP + _way(i, rng) * 0.30).normalized()
		FlowerMeshes.blossom(sketch, top + Vector3.UP * 0.002, out, {head = FlowerMeshes.EDELWEISS, petal = Color(0.60, 0.61, 0.55), size = rng.randf_range(0.044, 0.062), cup = -0.10}, 8, rng.randf())


## Stemless gentian: deep trumpets that sit almost on the ground.
static func _trumpet(sketch: PlantSketch, rng: RandomNumberGenerator, blue: Color) -> void:
	for i: int in 8:
		_leaf(sketch, Vector3.ZERO, _way(i, rng), rng.randf_range(0.035, 0.055), 0.25, DARK_GREEN * 1.3, 0.30)
	for i: int in 3:
		var foot: Vector3 = _way(i, rng) * 0.030
		var out: Vector3 = (Vector3.UP + _way(i, rng) * 0.22).normalized()
		var side: Vector3 = out.cross(Vector3.BACK).normalized()
		var other: Vector3 = out.cross(side)
		var long: float = rng.randf_range(0.048, 0.064)
		var mouth: Vector3 = foot + out * long
		for k: int in 6:
			var a: Vector3 = side * cos(TAU * k / 6.0) + other * sin(TAU * k / 6.0)
			var b: Vector3 = side * cos(TAU * (k + 1) / 6.0) + other * sin(TAU * (k + 1) / 6.0)
			var dark := Color(blue * 0.42, 0.10)
			var light := Color(blue * 0.95, 0.20)
			sketch.triangle([foot + a * 0.004, mouth + a * 0.0165, mouth + b * 0.0165], [a, a, b], [Color(DARK_GREEN, 0.05), light, light])
			sketch.triangle([foot + a * 0.004, mouth + b * 0.0165, foot + b * 0.004], [a, b, b], [Color(DARK_GREEN, 0.05), light, Color(DARK_GREEN, 0.05)])
			# The dark throat.
			sketch.triangle([mouth + a * 0.016, mouth - out * 0.022, mouth + b * 0.016], [out, out, out], [dark, Color(blue * 0.10, 0.1), dark])
		for k: int in 5:
			var way: Vector3 = side * cos(TAU * k / 5.0) + other * sin(TAU * k / 5.0)
			var across: Vector3 = out.cross(way) * 0.0135
			var up: Vector3 = (out + way * 0.3).normalized()
			sketch.triangle([mouth + way * 0.0145 - across, mouth + way * 0.034 + out * 0.004, mouth + way * 0.0145 + across], [up, up, up], [Color(blue * 0.8, 0.3), Color(blue * 1.15, 0.4), Color(blue * 0.8, 0.3)])


## Fringed violet bells that nod over the melting snow.
static func _soldanella(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 6:
		_disc(sketch, _way(i, rng) * rng.randf_range(0.015, 0.045) + Vector3.UP * rng.randf_range(0.008, 0.020), rng.randf_range(0.011, 0.017), DARK_GREEN * 1.2, 7, 0.0)
	for i: int in 3:
		var foot: Vector3 = _way(i, rng) * 0.02
		var top: Vector3 = foot + _way(i, rng) * 0.02 + Vector3.UP * rng.randf_range(0.075, 0.125)
		_stem(sketch, foot, top, 0.0014, Color(0.120, 0.060, 0.050))
		for k: int in 2:
			var out: Vector3 = _way(k * 3 + i, rng)
			var neck: Vector3 = top + out * 0.010 + Vector3.UP * 0.003
			_crossed(sketch, neck, neck + out * 0.007 - Vector3.UP * 0.024, 0.026, FlowerMeshes.FRINGED_BELL, Color(0.250, 0.130, 0.460, 0.5))


## Moss campion: a low mat in the ground, ragged at the rim, strewn with pink stars.
static func _cushion(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	const SIDES: int = 18
	var ragged: Array[float] = []
	for k: int in SIDES:
		ragged.append(rng.randf_range(0.72, 1.12))
	var plan: Dictionary = {head = FlowerMeshes.FIVE_PETALS, petal = Color(0.520, 0.130, 0.300), size = 0.018, cup = 0.15}
	var rings: Array[Vector2] = [Vector2(0.105, -0.010), Vector2(0.088, 0.003), Vector2(0.050, 0.010), Vector2(0.0, 0.012)]
	for r: int in 3:
		for k: int in SIDES:
			var p: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(r, k), Vector2i(r + 1, k), Vector2i(r + 1, k + 1), Vector2i(r, k + 1)]:
				var angle: float = TAU * (corner.y % SIDES) / SIDES
				var wide: float = rings[corner.x].x * lerpf(1.0, ragged[corner.y % SIDES], 1.0 - corner.x / 3.0)
				p.append(Vector3(cos(angle) * wide, rings[corner.x].y, sin(angle) * wide))
			var n: Array[Vector3] = []
			for corner: Vector3 in p:
				n.append((corner * Vector3(1.6, 0, 1.6) + Vector3.UP).normalized())
			var green := Color(Color(0.074, 0.106, 0.030) * rng.randf_range(0.80, 1.15), 0.03)
			sketch.triangle([p[0], p[1], p[2]], [n[0], n[1], n[2]], [green * 0.8, green, green])
			sketch.triangle([p[0], p[2], p[3]], [n[0], n[2], n[3]], [green * 0.8, green, green * 0.8])
	# Pointed leaves break the outline and run out into the turf.
	for i: int in 84:
		var way: Vector3 = _way(i, rng)
		var foot: Vector3 = way * sqrt((i + 1.0) / 84.0) * 0.104
		foot.y = 0.012 - foot.length_squared() * 0.7
		_leaf(sketch, foot, way, rng.randf_range(0.016, 0.036), 0.35, Color(0.080, 0.118, 0.032) * rng.randf_range(0.75, 1.25), 0.24)
	for i: int in 24:
		var away: float = sqrt((i + 0.5) / 24.0) * 0.092
		var at: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * away
		at.y = 0.018 - away * away * 0.8
		FlowerMeshes.blossom(sketch, at, (Vector3.UP + at * 2.0).normalized(), plan, 4, rng.randf())


## Mountain avens: small dark leaves flat on the rock, large white flowers.
static func _avens(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 48:
		var foot: Vector3 = _way(i, rng) * sqrt(i / 48.0) * 0.16 + Vector3.UP * 0.006
		_leaf(sketch, foot, _way(i * 3, rng), rng.randf_range(0.032, 0.046), 0.25, DARK_GREEN * rng.randf_range(0.8, 1.25), 0.36)
	for i: int in 6:
		var foot: Vector3 = _way(i * 2, rng) * rng.randf_range(0.02, 0.15)
		var top: Vector3 = foot + Vector3(rng.randfn() * 0.008, rng.randf_range(0.045, 0.075), rng.randfn() * 0.008)
		_stem(sketch, foot, top, 0.0014, Color(0.110, 0.080, 0.045))
		FlowerMeshes.blossom(sketch, top, (Vector3.UP + _way(i, rng) * 0.3).normalized(), {head = FlowerMeshes.SIX_PETALS, petal = Color(0.54, 0.54, 0.51), size = 0.036, cup = 0.30}, 5, rng.randf())


## Globeflower: closed yellow balls over hand-shaped leaves.
static func _globe(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 6:
		_leaf(sketch, Vector3.ZERO, _way(i, rng), rng.randf_range(0.12, 0.20), 1.0, FlowerMeshes.GREEN * 1.05, 0.45, FlowerMeshes.JAGGED_LEAF)
	for i: int in 3:
		var foot: Vector3 = _way(i, rng) * 0.025 * i
		var top: Vector3 = foot + _way(i, rng) * 0.05 + Vector3.UP * rng.randf_range(0.28, 0.46)
		_stem(sketch, foot, top, 0.0026, FlowerMeshes.GREEN)
		_ball(sketch, top + Vector3.UP * 0.012, rng.randf_range(0.014, 0.018), Color(0.540, 0.400, 0.012), rng.randf())


## Petals that close to a ball. Every second one lies a little further inside.
static func _ball(sketch: PlantSketch, middle: Vector3, radius: float, color: Color, turn: float) -> void:
	const PETALS: int = 8
	const HEIGHTS: Array[float] = [-1.0, -0.62, 0.05, 0.68, 0.96]
	for k: int in PETALS:
		var from: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (k - 0.06) / PETALS)
		var to: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (k + 1.06) / PETALS)
		var share: float = 1.0 if k % 2 == 0 else 0.90
		for level: int in HEIGHTS.size() - 1:
			var low: float = HEIGHTS[level]
			var high: float = HEIGHTS[level + 1]
			var wide: float = sqrt(1.0 - low * low)
			var narrow: float = sqrt(1.0 - high * high)
			var n: Array[Vector3] = [from * wide + Vector3.UP * low, to * wide + Vector3.UP * low, to * narrow + Vector3.UP * high, from * narrow + Vector3.UP * high]
			var p: Array[Vector3] = []
			for way: Vector3 in n:
				p.append(middle + way * radius * share)
			var below := Color(color * lerpf(0.62, 1.0, (low + 1.0) * 0.5) * share, 0.4)
			var above := Color(color * lerpf(0.62, 1.0, (high + 1.0) * 0.5) * share, 0.4)
			sketch.triangle([p[0], p[1], p[2]], [n[0], n[1], n[2]], [below, below, above])
			sketch.triangle([p[0], p[2], p[3]], [n[0], n[2], n[3]], [below, above, above])


## Waist-high stem with stars in rings above pairs of large leaves.
static func _yellow_gentian(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	var top := Vector3(0.03, 0.95, 0.02)
	_stem(sketch, Vector3.ZERO, top, 0.007, Color(0.105, 0.170, 0.040))
	for i: int in 6:
		_leaf(sketch, Vector3.ZERO, _way(i, rng), rng.randf_range(0.22, 0.32), 0.7, Color(0.075, 0.140, 0.052), 0.45)
	for level: int in 7:
		var t: float = 0.22 + level * 0.125
		var at: Vector3 = top * t
		for turn: int in 2:
			var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, level * PI * 0.5 + turn * PI)
			_leaf(sketch, at, way, lerpf(0.21, 0.055, level / 6.0), 0.55, Color(0.090, 0.160, 0.055), 0.46)
		if level < 2:
			continue
		for k: int in 7:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + rng.randf() * 0.4) / 7.0)
			FlowerMeshes.blossom(sketch, at + out * rng.randf_range(0.018, 0.036) + Vector3.UP * rng.randf_range(0.012, 0.038), (out + Vector3.UP * 0.7).normalized(),
					{head = FlowerMeshes.STAR, petal = Color(0.520, 0.400, 0.030), size = 0.040, cup = 0.45}, 4, rng.randf())


## Cotton grass: white tufts blowing on thin stalks.
static func _wool(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 5:
		var foot: Vector3 = _way(i, rng) * 0.02 * i
		var top: Vector3 = foot + _way(i, rng) * 0.05 + Vector3.UP * rng.randf_range(0.26, 0.44)
		_stem(sketch, foot, top, 0.0018, Color(0.085, 0.135, 0.035))
		_leaf(sketch, foot, _way(i + 2, rng), 0.20, 2.2, Color(0.085, 0.130, 0.032), 0.07)
		for k: int in 3:
			var out: Vector3 = _way(k * 2 + i, rng)
			_crossed(sketch, top, top + out * 0.024 - Vector3.UP * rng.randf_range(0.020, 0.036), 0.036, FlowerMeshes.WOOL, Color(0.60, 0.60, 0.57, 0.8))


## Lady's slipper: a yellow shoe between four dark ribbons.
static func _slipper(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 3:
		var foot: Vector3 = _way(i, rng) * 0.045 * i
		var top: Vector3 = foot + Vector3(rng.randfn() * 0.02, rng.randf_range(0.24, 0.36), rng.randfn() * 0.02)
		_stem(sketch, foot, top, 0.0032, FlowerMeshes.GREEN)
		for k: int in 4:
			_leaf(sketch, foot.lerp(top, 0.10 + 0.2 * k), _way(k * 2 + i, rng), 0.15, 0.65, FlowerMeshes.GREEN * 1.1, 0.50)
		var ahead: Vector3 = _way(i, rng)
		var shoe: Vector3 = top + ahead * 0.020 - Vector3.UP * 0.006
		var aside: Vector3 = ahead.cross(Vector3.UP)
		for k: int in 8:
			var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 8.0)
			var b: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / 8.0)
			var near_a: Vector3 = shoe + (ahead * a.dot(ahead) * 0.021 + aside * a.dot(aside) * 0.013)
			var near_b: Vector3 = shoe + (ahead * b.dot(ahead) * 0.021 + aside * b.dot(aside) * 0.013)
			var yellow := Color(0.520, 0.390, 0.020, 0.3)
			sketch.triangle([near_a, near_b, shoe - Vector3.UP * 0.014], [a, b, Vector3.DOWN], [yellow, yellow, yellow * 0.7])
			sketch.triangle([near_a, shoe + Vector3.UP * 0.009 + ahead * 0.004, near_b], [(a + Vector3.UP).normalized(), Vector3.UP, (b + Vector3.UP).normalized()], [yellow, yellow * 0.75, yellow])
		for way: Vector3 in [Vector3.UP, aside - Vector3.UP * 0.35, -aside - Vector3.UP * 0.35, -Vector3.UP + ahead * 0.2]:
			var tip: Vector3 = top + way.normalized() * 0.046
			var wide: Vector3 = (aside if absf(way.normalized().dot(Vector3.UP)) > 0.8 else Vector3.UP) * 0.008
			sketch.card(top, tip, wide, UP, PackedColorArray([Color(0.150, 0.030, 0.030, 0.3), Color(0.190, 0.040, 0.036, 0.5)]), PlantSketch.HERB, FlowerMeshes.cell_of(FlowerMeshes.BROAD_LEAF), 0.0, 0.5, ahead * 0.004)


## Round leaves on the water, and white flowers between them. y = 0 is the surface.
static func _water_lily(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 11:
		var away: float = sqrt((i + 0.3) / 11.0) * 0.62
		_disc(sketch, _way(i, rng) * away + Vector3.UP * (0.012 + 0.003 * (i % 3)), rng.randf_range(0.085, 0.150), Color(0.052, 0.135, 0.030) * rng.randf_range(0.8, 1.25), 12, rng.randf() * TAU)
	for i: int in 2:
		var at: Vector3 = _way(i * 2 + 1, rng) * (0.18 + 0.24 * i) + Vector3.UP * 0.018
		for layer: int in 3:
			FlowerMeshes.blossom(sketch, at + Vector3.UP * 0.004 * layer, Vector3.UP, {head = FlowerMeshes.DAISY, petal = Color(0.56, 0.56, 0.54), size = [0.130, 0.105, 0.070][layer], cup = [0.28, 0.65, 1.20][layer]}, 9, layer * 0.4)


## Red berries hanging among three-part leaves.
static func _strawberries(sketch: PlantSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 5:
		var out: Vector3 = _way(i, rng)
		var top: Vector3 = out * rng.randf_range(0.03, 0.07) + Vector3.UP * rng.randf_range(0.06, 0.10)
		_stem(sketch, Vector3.ZERO, top, 0.0014, Color(0.110, 0.100, 0.035))
		var red := Color(0.460, 0.020, 0.014, 0.3)
		for k: int in 5:
			var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 5.0)
			var b: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / 5.0)
			var middle: Vector3 = top + out * 0.006 - Vector3.UP * 0.008
			sketch.triangle([middle + a * 0.0068, middle - Vector3.UP * 0.012, middle + b * 0.0068], [a, Vector3.DOWN, b], [red, red * 0.8, red])
			sketch.triangle([middle + a * 0.0068, middle + b * 0.0068, middle + Vector3.UP * 0.006], [(a + Vector3.UP).normalized(), (b + Vector3.UP).normalized(), Vector3.UP], [red, red, Color(0.080, 0.150, 0.030, 0.3)])


## Directions all around, one after the other.
static func _way(i: int, rng: RandomNumberGenerator) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + rng.randf() * 0.7)


## wide = half width compared with its length. rise = how steeply it stands.
static func _leaf(sketch: PlantSketch, foot: Vector3, way: Vector3, long: float, rise: float, green: Color, wide: float, cell: Vector2 = FlowerMeshes.BROAD_LEAF) -> void:
	var tip: Vector3 = foot + (way + Vector3.UP * rise).normalized() * long
	var up: Vector3 = (Vector3.UP + way * 0.2).normalized()
	sketch.card(foot, tip, way.cross(Vector3.UP) * long * wide, [up, up, up, up], [Color(green * 0.65, 0.0), Color(green, 0.2)], PlantSketch.HERB, FlowerMeshes.cell_of(cell), 0.0, 0.5, Vector3.UP * long * 0.10 if long > 0.06 else Vector3.ZERO)


static func _stem(sketch: PlantSketch, foot: Vector3, top: Vector3, thick: float, color: Color) -> void:
	for side: Vector3 in [Vector3(thick, 0, 0), Vector3(0, 0, thick)]:
		sketch.triangle([foot - side, foot + side, top], [Vector3.UP, Vector3.UP, Vector3.UP], [Color(color * 0.7, 0.0), Color(color * 0.7, 0.0), Color(color, 0.4)])


## Two crossed cards from root to tip.
static func _crossed(sketch: PlantSketch, root: Vector3, tip: Vector3, wide: float, cell: Vector2, color: Color) -> void:
	var along: Vector3 = (tip - root).normalized()
	var side: Vector3 = along.cross(Vector3(0.3, 0.2, 1.0)).normalized() * wide * 0.5
	for k: int in 2:
		sketch.card(root, tip, side.rotated(along, k * PI * 0.5), UP, [Color(color, 0.1), color], PlantSketch.HERB, FlowerMeshes.cell_of(cell), 0.0, 0.5)


## Round leaf lying flat, with a notch towards its stem.
static func _disc(sketch: PlantSketch, middle: Vector3, radius: float, green: Color, sides: int, turn: float) -> void:
	var rim := Color(green, 0.03)
	for k: int in sides - 1:
		var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (k + 0.6) / sides) * radius
		var b: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (k + 1.6) / sides) * radius
		sketch.triangle([middle, middle + a, middle + b], [Vector3.UP, Vector3.UP, Vector3.UP], [Color(green * 1.25, 0.03), rim, rim])
