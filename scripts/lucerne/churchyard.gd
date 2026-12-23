class_name Churchyard
extends RefCounted
## The walled terrace around the great church: retaining wall, stairs up from
## the square, gate to the road, graves.

const LEVEL: float = GroundsPlan.CHURCHYARD_LEVEL
const THICK: float = 1.0
const PARAPET: float = 1.05
## The stairs from the square: foot and head, half width.
const STAIRS_FROM := Vector2(212.6, -179.7)
const STAIRS_TO := Vector2(224.3, -181.5)
const STAIRS_HALF: float = 1.7
const ROAD_GATE := Vector2(266.5, -171.7)
const GATE_HALF: float = 1.3


static func plan(hand_out: Callable, trees: PlantedTrees, shape: LucerneShape) -> void:
	var area: PackedVector2Array = GroundsPlan.CHURCHYARD
	for i: int in area.size():
		hand_out.call((area[i] + area[(i + 1) % area.size()]) * 0.5, _wall.bind(area[i], area[(i + 1) % area.size()]))
	hand_out.call(STAIRS_TO, _stairs)
	hand_out.call(ROAD_GATE, _road_gate)
	hand_out.call(Vector2(252, -176.5), _graves.bind(Vector2(231, -179.6), 26, 2))
	hand_out.call(Vector2(258, -207), _graves.bind(Vector2(236, -206.6), 27, 2))
	hand_out.call(Vector2(281, -186), _graves.bind(Vector2(280, -201), 3, 7))
	for spot: Vector2 in [Vector2(228.5, -197.5), Vector2(229, -186.5), Vector2(242, -175.4), Vector2(276.5, -177), Vector2(282, -204), Vector2(247, -209.6)]:
		trees.add(&"lime", shape.on_ground(spot), 0.9)


static func _is_open(at: Vector2) -> bool:
	return at.distance_to(STAIRS_TO) < STAIRS_HALF + 0.35 or at.distance_to(ROAD_GATE) < GATE_HALF + 0.3


## Drawn in short pieces, so that the outside can follow the slope.
static func _wall(site: SiteSketch, from: Vector2, to: Vector2) -> void:
	var parts: int = maxi(roundi(from.distance_to(to) / 0.8), 1)
	var out: Vector2 = (to - from).normalized().orthogonal()
	if GroundsPlan.edge_distance((from + to) * 0.5 + out * 0.3, GroundsPlan.CHURCHYARD) < 0.0:
		out = -out
	var side := Vector3(out.x, 0, out.y)
	for i: int in parts:
		var a: Vector2 = from.lerp(to, float(i) / parts)
		var b: Vector2 = from.lerp(to, float(i + 1) / parts)
		if _is_open((a + b) * 0.5):
			continue
		var tops: Array[float] = []
		var lows: Array[float] = []
		for p: Vector2 in [a, b]:
			var outside: float = site.shape.height_at(p.x + out.x * 1.9, p.y + out.y * 1.9)
			tops.append(maxf(LEVEL + PARAPET, outside + 0.45))
			lows.append(minf(outside, LEVEL) - 1.0)
		var foot_a := Vector3(a.x, 0, a.y)
		var foot_b := Vector3(b.x, 0, b.y)
		# The outside leans in a little, like every wall that holds earth.
		site.quad(foot_a + side * (THICK + 0.45) + Vector3.UP * lows[0], foot_a + side * THICK + Vector3.UP * tops[0], foot_b + side * THICK + Vector3.UP * tops[1], foot_b + side * (THICK + 0.45) + Vector3.UP * lows[1], side, TownParts.STONE)
		site.quad(foot_a - side * 0.2 + Vector3.UP * (LEVEL - 0.6), foot_a - side * 0.2 + Vector3.UP * tops[0], foot_b - side * 0.2 + Vector3.UP * tops[1], foot_b - side * 0.2 + Vector3.UP * (LEVEL - 0.6), -side, TownParts.STONE)
		site.quad(foot_a - side * 0.2 + Vector3.UP * tops[0], foot_a + side * THICK + Vector3.UP * tops[0], foot_b + side * THICK + Vector3.UP * tops[1], foot_b - side * 0.2 + Vector3.UP * tops[1], Vector3.UP, TownParts.STONE)
		var middle: Vector3 = (foot_a + foot_b) * 0.5 + side * (THICK - 0.2) * 0.5 + Vector3.UP * ((tops[0] + tops[1]) * 0.5 + 0.06)
		site.block(middle, Vector3(THICK + 0.42, 0.17, a.distance_to(b) - 0.02), site.shade(TownParts.STONE * 1.15, 0.15), Basis.looking_at(foot_b - foot_a) * Basis(Vector3.UP, site.rng.randf_range(-0.02, 0.02)))
		for end: int in [i - 1, i + 1]:
			var beside: Vector2 = from.lerp(to, (end + 0.5) / parts)
			if _is_open(beside):
				var p: Vector3 = foot_a if end < i else foot_b
				var y: float = tops[0 if end < i else 1]
				var away: Vector3 = (foot_b - foot_a).normalized() * (-1.0 if end < i else 1.0)
				site.quad(p - side * 0.2 + Vector3.UP * (LEVEL - 3.0), p - side * 0.2 + Vector3.UP * y, p + side * THICK + Vector3.UP * y, p + side * (THICK + 0.3) + Vector3.UP * (LEVEL - 3.0), away, TownParts.STONE)
		var low: float = minf(lows[0], lows[1])
		site.solid(Vector3(middle.x, (low + middle.y) * 0.5, middle.z), Vector3(THICK + 0.3, middle.y - low + 0.4, a.distance_to(b) + 0.05), Basis.looking_at(foot_b - foot_a))


static func _stairs(site: SiteSketch) -> void:
	var along: Vector2 = STAIRS_TO - STAIRS_FROM
	var long: float = along.length()
	var turn := Basis(Vector3.UP, atan2(along.x, along.y))
	var low: float = site.shape.height_at(STAIRS_FROM.x, STAIRS_FROM.y) - 0.05
	var count: int = ceili((LEVEL - low) / 0.19)
	var foot := Vector3(STAIRS_FROM.x, low, STAIRS_FROM.y)
	for i: int in count:
		var y: float = (LEVEL + 0.03 - low) * (i + 1) / count
		for side: float in [-0.5, 0.5]:
			site.block(foot + turn * Vector3(side * STAIRS_HALF, y - 0.35, (i + 0.5) * long / count), Vector3(STAIRS_HALF - 0.02, 0.7, long / count + 0.05), site.shade(TownParts.STONE * 1.05, 0.12), turn, MeshSketch.ALL_FACES - 4)
	var slope: float = atan2(LEVEL + 0.03 - low, long)
	site.solid(foot + turn * Vector3(0, (LEVEL + 0.03 - low) * 0.5 - 0.2 / cos(slope), long * 0.5), Vector3(STAIRS_HALF * 2.0, 0.4, long / cos(slope) + 0.2), turn * Basis(Vector3.RIGHT, -slope))
	# A paved step behind the wall, and cheeks beside the stairs.
	site.block(foot + turn * Vector3(0, LEVEL - low - 0.27, long + 0.9), Vector3(STAIRS_HALF * 2.0, 0.6, 2.2), TownParts.STONE, turn)
	site.solid(foot + turn * Vector3(0, LEVEL - low - 0.28, long + 0.9), Vector3(STAIRS_HALF * 2.0, 0.6, 2.2), turn)
	for side: float in [-1.0, 1.0]:
		for i: int in 6:
			var t: float = (i + 0.5) / 6.0
			var high: float = (LEVEL - low) * (i + 1) / 6.0 + 0.85
			site.block(foot + turn * Vector3(side * (STAIRS_HALF + 0.24), high * 0.5 - 1.0, t * long), Vector3(0.5, high + 2.0, long / 6.0 + 0.01), site.shade(TownParts.STONE, 0.06), turn, MeshSketch.ALL_FACES - 4)
			site.block(foot + turn * Vector3(side * (STAIRS_HALF + 0.24), high + 0.06, t * long), Vector3(0.66, 0.14, long / 6.0 + 0.05), site.shade(TownParts.STONE * 1.2, 0.1), turn)
			site.solid(foot + turn * Vector3(side * (STAIRS_HALF + 0.24), high * 0.5 - 1.0, t * long), Vector3(0.5, high + 2.0, long / 6.0), turn)
	_arch(site, Vector3(STAIRS_TO.x, LEVEL, STAIRS_TO.y) + turn.z * -0.4, turn, STAIRS_HALF)


## Gate from the road, a few steps down into the yard.
static func _road_gate(site: SiteSketch) -> void:
	var out: Vector2 = Vector2(0.03, 1.0).normalized()
	var turn := Basis(Vector3.UP, atan2(-out.x, -out.y))
	var head: Vector2 = ROAD_GATE + out * 1.5
	var high: float = site.shape.height_at(head.x, head.y)
	var count: int = maxi(ceili((high - LEVEL) / 0.2), 1)
	var top := Vector3(head.x, LEVEL, head.y)
	var long: float = count * 0.42
	for i: int in count:
		var y: float = (high - LEVEL) * (1.0 - float(i) / count)
		site.block(top + turn * Vector3(0, y * 0.5 - 0.3, (i + 0.5) * 0.42), Vector3(GATE_HALF * 2.0 + 0.2, y + 0.6, 0.45), site.shade(TownParts.STONE * 1.05, 0.12), turn, MeshSketch.ALL_FACES - 4)
	var slope: float = atan2(high - LEVEL, long)
	site.solid(top + turn * Vector3(0, (high - LEVEL) * 0.5 - 0.2 / cos(slope), long * 0.5), Vector3(GATE_HALF * 2.0 + 0.2, 0.4, long / cos(slope) + 0.3), turn * Basis(Vector3.RIGHT, slope))
	_arch(site, Vector3(ROAD_GATE.x, high - 0.2, ROAD_GATE.y) + turn.z * -0.5, turn, GATE_HALF)


## Two pillars with a round arch under a small roof.
static func _arch(site: SiteSketch, foot: Vector3, turn: Basis, half: float) -> void:
	const HIGH: float = 2.5
	for side: float in [-1.0, 1.0]:
		site.block(foot + turn * Vector3(side * (half + 0.42), HIGH * 0.5 - 1.0, 0), Vector3(0.85, HIGH + 2.0, 1.1), site.shade(TownParts.STONE * 1.1, 0.06), turn)
		site.solid(foot + turn * Vector3(side * (half + 0.42), HIGH * 0.5, 0), Vector3(0.85, HIGH + 2.0, 1.1), turn)
	for i: int in 9:
		var angle: float = PI * (i + 0.5) / 9.0
		site.block(foot + turn * Vector3(cos(angle) * (half + 0.2), HIGH - 0.35 + sin(angle) * 1.05, 0), Vector3(half * 0.42 + 0.12, 0.5, 1.0), site.shade(TownParts.STONE * 1.15, 0.12), turn * Basis(Vector3.BACK, angle - PI * 0.5))
	for side: float in [-1.0, 1.0]:
		site.block(foot + turn * Vector3(side * (half + 0.45), HIGH + 0.45, 0), Vector3(0.95, 1.4, 0.98), TownParts.WHITE, turn)
	var place := Transform3D(turn * Basis(Vector3.UP, PI * 0.5), foot)
	FarmBuildings.saddle(site, place, Vector2(1.1, half * 2.0 + 1.9), HIGH + 1.15, 0.75, 0.42, 0.0, TownParts.OLD_TILE)


static func _graves(site: SiteSketch, from: Vector2, columns: int, rows: int) -> void:
	for row: int in rows:
		for i: int in columns:
			var at: Vector2 = from + Vector2(i * 1.75 + site.rng.randf_range(-0.3, 0.3), row * 2.7 + site.rng.randf_range(-0.2, 0.2)) + Vector2(0, 0)
			if rows > 5:
				at = from + Vector2(i * 2.3, row * 2.5) + Vector2(site.rng.randf_range(-0.2, 0.2), site.rng.randf_range(-0.3, 0.3))
			if site.rng.randf() < 0.24 or GroundsPlan.edge_distance(at, GroundsPlan.CHURCHYARD) > -2.6 or at.distance_to(ROAD_GATE) < 6.5 or at.distance_to(STAIRS_TO) < 5.0:
				continue
			YardParts.grave_cross(site, at, site.rng.randf_range(-0.12, 0.12))
