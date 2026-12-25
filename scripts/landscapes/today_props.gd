class_name TodayProps
extends RefCounted
## Small things of our time on alps and ridges: benches with a back, yellow
## signs, fences of wire, steps, chains and railings. Drawn into a SiteSketch.

const LARCH := Color(0.300, 0.200, 0.120, 0.0)
const GREY_WOOD := Color(0.255, 0.225, 0.190, 0.0)
## Painted or bare metal: this alpha is the smooth surface of building.gdshader.
## So never multiply these colours.
const STEEL := Color(0.200, 0.205, 0.210, 0.305)
const STEEL_LIGHT := Color(0.300, 0.307, 0.315, 0.305)
const SIGN_YELLOW := Color(0.560, 0.430, 0.006, 0.305)
const SIGN_WHITE := Color(0.480, 0.475, 0.455, 0.305)
const SIGN_RED := Color(0.480, 0.035, 0.024, 0.305)

const BENCH_WIDE: float = 2.3
const BENCH_HIGH: float = 0.47
## A letter on a sign, metres.
const LETTER: float = 0.052


## A wooden bench: three boards to sit on, two to lean against. Local +z looks out.
static func bench(site: SiteSketch, foot: Vector3, view: Vector2) -> void:
	var turn := Basis(Vector3.UP, atan2(view.x, view.y))
	var put := func(at: Vector3, size: Vector3, color: Color, tilt: float) -> void:
		site.base.hewn(foot - site.origin + turn * at, size, site.shade(color, 0.12), turn * Basis(Vector3.RIGHT, tilt), MeshSketch.ALL_FACES, site.rng, 0.002, 0.8)
	for row: int in 3:
		put.call(Vector3(0, BENCH_HIGH - 0.022 - row * 0.004, 0.135 - row * 0.137), Vector3(BENCH_WIDE, 0.044, 0.122), LARCH, 0.03)
	for row: int in 2:
		put.call(Vector3(0, 0.665 + row * 0.165, -0.262 - row * 0.042), Vector3(BENCH_WIDE, 0.128, 0.036), LARCH, -0.25)
	for side: float in [-0.82, 0.82]:
		put.call(Vector3(side, 0.09, 0.10), Vector3(0.10, 0.70, 0.09), GREY_WOOD, 0.0)
		put.call(Vector3(side, 0.335, -0.235), Vector3(0.10, 1.24, 0.075), GREY_WOOD, -0.20)
		put.call(Vector3(side, BENCH_HIGH - 0.10, -0.04), Vector3(0.09, 0.09, 0.44), GREY_WOOD, 0.0)
	site.solid(foot + Vector3.UP * 0.22, Vector3(BENCH_WIDE, 0.48, 0.40), turn)
	site.solid(foot + turn * Vector3(0, 0.70, -0.30), Vector3(BENCH_WIDE, 0.40, 0.08), turn)


## Posts with two wires; grey, crooked wood.
static func wire_fence(site_at: Callable, line: PackedVector2Array, gap: float = 3.4) -> void:
	var before := Vector3.INF
	for spot: Vector2 in GradedWay.even_steps(line, gap):
		var site: SiteSketch = site_at.call(spot)
		var foot: Vector3 = site.ground(spot)
		var top: Vector3 = foot + Vector3(site.rng.randf_range(-0.05, 0.05), site.rng.randf_range(0.98, 1.10), site.rng.randf_range(-0.05, 0.05))
		site.base.stick(foot - Vector3.UP * 0.3 - site.origin, top - site.origin, 0.048, 0.042, 6, site.shade(GREY_WOOD, 0.25), true)
		if before != Vector3.INF:
			for down: float in [0.07, 0.48]:
				site.near.stick(before - Vector3.UP * down - site.origin, top - Vector3.UP * down - site.origin, 0.005, 0.005, 3, STEEL_LIGHT)
		before = top


## Yellow hiking sign. arms: [text, direction in degrees (0 = north, 90 = east)].
## The words hang on `parent`, as sketches cannot hold letters.
static func hiking_sign(parent: Node3D, site: SiteSketch, spot: Vector2, place: String, arms: Array[Array]) -> void:
	var foot: Vector3 = site.ground(spot)
	site.base.stick(foot - Vector3.UP * 0.4 - site.origin, foot + Vector3.UP * 2.42 - site.origin, 0.032, 0.032, 8, STEEL_LIGHT, true)
	site.solid(foot + Vector3.UP * 1.2, Vector3(0.12, 2.4, 0.12))
	var high: float = 2.28
	if place != "":
		_board(parent, site, foot + Vector3.UP * high, Basis(Vector3.UP, -deg_to_rad(float(arms[0][1]) - 90.0)), 0.46, SIGN_WHITE, place, false)
		high -= 0.17
	for arm: Array in arms:
		_board(parent, site, foot + Vector3.UP * high, Basis(Vector3.UP, -deg_to_rad(float(arm[1]) - 90.0)), 0.60, SIGN_YELLOW, arm[0], true)
		high -= 0.155


## Board along local x from the post outwards, pointed at its end.
static func _board(parent: Node3D, site: SiteSketch, at: Vector3, turn: Basis, long: float, color: Color, text: String, pointed: bool) -> void:
	const HIGH: float = 0.066
	for side: float in [-1.0, 1.0]:
		var z: float = 0.040 * side
		var corner := func(x: float, y: float) -> Vector3: return at + turn * Vector3(x, y, z)
		site.quad(corner.call(-0.05, HIGH), corner.call(long, HIGH), corner.call(long, -HIGH), corner.call(-0.05, -HIGH), turn * Vector3(0, 0, side), color)
		if pointed:
			site.quad(corner.call(long, HIGH), corner.call(long + 0.075, 0.0), corner.call(long + 0.0749, 0.0), corner.call(long, -HIGH), turn * Vector3(0, 0, side), color)
		var words := Label3D.new()
		words.text = text
		words.font_size = 64
		words.pixel_size = LETTER / 64.0
		words.modulate = Color(0.02, 0.02, 0.02)
		words.outline_size = 0
		words.shaded = true
		words.double_sided = false
		words.position = at + turn * Vector3(long * 0.5 - 0.01, 0.0, z + 0.003 * side)
		words.basis = turn if side > 0.0 else turn * Basis(Vector3.UP, PI)
		words.visibility_range_end = 14.0
		parent.add_child(words)


## White, red, white: a mountain path. On a stone or a post.
static func mountain_mark(site: SiteSketch, at: Vector3, turn: Basis) -> void:
	for band: int in 3:
		site.near.box(at + turn * Vector3(0, (1 - band) * 0.05, 0) - site.origin, Vector3(0.17, 0.05, 0.012), SIGN_RED if band == 1 else SIGN_WHITE, turn)


## A squared timber across the path, held by two pegs. right: along the timber.
static func step(site: SiteSketch, foot: Vector3, right: Vector3, _uphill: float, wide: float) -> void:
	var turn := Basis(Vector3.UP, atan2(-right.z, right.x) + site.rng.randf_range(-0.05, 0.05))
	site.near.hewn(foot - site.origin + Vector3.UP * 0.015, Vector3(wide, 0.13, 0.12), site.shade(GREY_WOOD, 0.25), turn, MeshSketch.ALL_FACES, site.rng, 0.004, 0.8)
	for side: float in [-0.40, 0.40]:
		site.near.stick(foot - site.origin + turn * Vector3(side * wide, -0.2, 0.085), foot - site.origin + turn * Vector3(side * wide, 0.09, 0.085), 0.016, 0.016, 5, STEEL)


## Steel posts along `line` with a chain that sags between them.
static func chain_fence(site_at: Callable, line: PackedVector2Array, gap: float) -> void:
	const HIGH: float = 0.92
	const LINK: float = 0.075
	var before := Vector3.INF
	for spot: Vector2 in GradedWay.even_steps(line, gap):
		var site: SiteSketch = site_at.call(spot)
		var foot: Vector3 = site.ground(spot)
		var top: Vector3 = foot + Vector3.UP * HIGH
		site.base.stick(foot - Vector3.UP * 0.3 - site.origin, top + Vector3.UP * 0.05 - site.origin, 0.022, 0.022, 6, STEEL_LIGHT, true)
		if before != Vector3.INF:
			var count: int = int(before.distance_to(top) / LINK)
			for k: int in count:
				var ends: Array[Vector3] = []
				for part: float in [float(k) / count, float(k + 1) / count]:
					ends.append(before.lerp(top, part) - Vector3.UP * 0.6 * part * (1.0 - part))
				var along: Vector3 = (ends[1] - ends[0]).normalized()
				var turn := Basis(Quaternion(Vector3.RIGHT, along)) * Basis(Vector3.RIGHT, PI * 0.5 * (k % 2))
				site.near.box((ends[0] + ends[1]) * 0.5 - site.origin, Vector3(LINK * 1.15, 0.030, 0.010), STEEL_LIGHT, turn)
		before = top


## Table and two benches in one piece, of thick boards.
static func picnic_table(site: SiteSketch, foot: Vector3, turn_by: float) -> void:
	var turn := Basis(Vector3.UP, turn_by)
	var put := func(at: Vector3, size: Vector3, color: Color) -> void:
		site.base.hewn(foot - site.origin + turn * at, size, site.shade(color, 0.12), turn, MeshSketch.ALL_FACES, site.rng, 0.002, 0.8)
	for row: int in 4:
		put.call(Vector3(0, 0.74, -0.29 + row * 0.192), Vector3(1.9, 0.045, 0.18), LARCH)
	for side: float in [-1.0, 1.0]:
		put.call(Vector3(0, 0.45, 0.72 * side), Vector3(1.9, 0.045, 0.27), LARCH)
		put.call(Vector3(0.7 * side, 0.40, 0), Vector3(0.07, 0.09, 1.6), GREY_WOOD)
		for leg: float in [-0.3, 0.3]:
			put.call(Vector3(0.7 * side, 0.30, leg), Vector3(0.08, 0.86, 0.09), GREY_WOOD)
	site.solid(foot + Vector3.UP * 0.38, Vector3(1.9, 0.76, 0.8), turn)


static func summit_cross(site: SiteSketch, foot: Vector3, turn_by: float) -> void:
	var turn := Basis(Vector3.UP, turn_by)
	site.block(foot + Vector3.UP * 1.9, Vector3(0.20, 4.6, 0.20), GREY_WOOD, turn)
	site.block(foot + Vector3.UP * 3.25, Vector3(1.9, 0.20, 0.18), GREY_WOOD, turn)
	site.solid(foot + Vector3.UP * 1.9, Vector3(0.24, 4.6, 0.24), turn)
	for k: int in 7:
		var way := Vector2.from_angle(k * TAU / 7.0) * 0.38
		site.block(foot + Vector3(way.x, 0.08, way.y), Vector3(0.34, 0.34, 0.30), site.shade(Color(0.36, 0.35, 0.33, 1.0), 0.2), Basis(Vector3.UP, k * 1.7))


## Fence of split posts with two rails, as farmers make them.
static func split_fence(site_at: Callable, line: PackedVector2Array, gap: float = 2.6) -> void:
	var before := Vector3.INF
	for spot: Vector2 in GradedWay.even_steps(line, gap):
		var site: SiteSketch = site_at.call(spot)
		var foot: Vector3 = site.ground(spot)
		var top: Vector3 = foot + Vector3(site.rng.randf_range(-0.05, 0.05), site.rng.randf_range(1.0, 1.15), site.rng.randf_range(-0.05, 0.05))
		site.base.stick(foot - Vector3.UP * 0.3 - site.origin, top - site.origin, 0.070, 0.055, 5, site.shade(GREY_WOOD, 0.25), true)
		if before != Vector3.INF:
			for down: float in [0.16, 0.56]:
				site.base.stick(before - Vector3.UP * down - site.origin, top - Vector3.UP * (down + site.rng.randf_range(-0.04, 0.04)) - site.origin, 0.040, 0.032, 5, site.shade(GREY_WOOD, 0.2))
		before = top


## Four posts, a table and a small roof.
static func picnic_shelter(site: SiteSketch, foot: Vector3, turn_by: float) -> void:
	const SHINGLES := Color(0.150, 0.115, 0.085, 0.0)
	var turn := Basis(Vector3.UP, turn_by)
	var corner := func(x: float, y: float, z: float) -> Vector3: return foot + turn * Vector3(x, y, z)
	for x: float in [-1.7, 1.7]:
		for z: float in [-1.2, 1.2]:
			site.pile(corner.call(x, -0.3, z), corner.call(x, 2.15, z), 0.075, site.shade(GREY_WOOD, 0.15))
			site.solid(corner.call(x, 1.1, z), Vector3(0.16, 2.2, 0.16), turn)
		site.block(corner.call(x, 2.15, 0), Vector3(0.12, 0.14, 3.0), GREY_WOOD, turn)
	for side: float in [-1.0, 1.0]:
		site.quad(corner.call(-2.2, 2.95, 0), corner.call(2.2, 2.95, 0), corner.call(2.2, 2.1, 1.75 * side), corner.call(-2.2, 2.1, 1.75 * side), turn * Vector3(0, 1, 0.4 * side), SHINGLES)
		site.quad(corner.call(-2.2, 2.90, 0), corner.call(2.2, 2.90, 0), corner.call(2.2, 2.05, 1.75 * side), corner.call(-2.2, 2.05, 1.75 * side), turn * Vector3(0, -1, -0.4 * side), LARCH)
	picnic_table(site, foot, turn_by)


## The small green box for dog bags that stands beside so many Swiss benches.
static func bag_box(site: SiteSketch, foot: Vector3, turn_by: float) -> void:
	const GREEN := Color(0.030, 0.130, 0.055, 0.305)
	var turn := Basis(Vector3.UP, turn_by)
	site.base.stick(foot - Vector3.UP * 0.3 - site.origin, foot + Vector3.UP * 1.25 - site.origin, 0.025, 0.025, 6, STEEL_LIGHT, true)
	site.block(foot + turn * Vector3(0, 0.75, 0.11), Vector3(0.36, 0.52, 0.24), GREEN, turn)
	site.block(foot + turn * Vector3(0, 1.18, 0.06), Vector3(0.24, 0.22, 0.10), GREEN, turn)
	site.solid(foot + turn * Vector3(0, 0.6, 0.08), Vector3(0.36, 1.2, 0.3), turn)
