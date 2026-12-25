class_name CutBridgeThing
extends QuestThing
## "cut_bridge": the two ends of a wooden bridge whose middle is gone.
##   at, towards   points: this bank and the other one
##   left          metres that still stand at each end, 1.2 if left out
##   cut           "sawn" (smooth and pale) or "broken"
##   pier          metres of the bridge that still stand on a trestle in the middle;
##                 the two gaps beside it can be closed with planks
##   sets_laid     two facts: the plank at this bank lies, the one at the other bank lies

const WIDE: float = 1.9
const THICK: float = 0.32
const BEAM: float = 0.38
## Fresh wood and what the saw left of it.
const FRESH := Color(0.82, 0.36, 0.09, 0.0)
const DUST := Color(0.78, 0.40, 0.13, 0.0)
## Weathered, so that the cut stands out.
const GREY_PLANK := Color(0.20, 0.165, 0.125, 0.0)
## The beams stand out so far under the planks, and are cut aslant.
const STANDS_OUT: float = 0.95
## So flat that whoever stands on the path sees the whole cut.
const DROPS: float = 0.10


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "left", "cut", "pier", "sets_laid"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "left", 0.3, 20.0, false)
	c.one_of(what, "cut", ["sawn", "broken"])
	c.number(what, "pier", 0.8, 20.0, false)
	QuestFile.check_sets(what, c, "sets_laid")
	if what.has("sets_laid") and (what.sets_laid.size() != 2 or not what.has("pier")):
		c.say("\"sets_laid\" needs two facts, and \"pier\"")


func _ready() -> void:
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var a: Vector3 = ground("at", 0.10)
	var b: Vector3 = ground("towards", 0.10)
	_end(a, b, sketch, body, rng)
	_end(b, a, sketch, body, rng)
	if thing.has("pier"):
		_pier(a, b, sketch, body, rng)
	BuildingParts.add_mesh(self, sketch)


## One bank: three beams that stand out, planks across, two rails. All cuts are
## aslant and look up, so that one sees them from the path.
func _end(from: Vector3, to: Vector3, sketch: MeshSketch, body: StaticBody3D, rng: RandomNumberGenerator) -> void:
	var out: Vector3 = Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var left: float = thing.get("left", 1.2)
	var turned := Basis(out.cross(Vector3.UP), Vector3.UP, -out)
	var back: float = 0.8
	var sawn: bool = thing.cut == "sawn"
	for i: int in 3:
		var beside: Vector3 = turned.x * (i - 1) * WIDE * 0.40
		var long: float = left + back + (0.0 if sawn else rng.randf_range(-0.1, 0.9))
		sketch.box(from + beside + out * (long * 0.5 - back) + Vector3.DOWN * (THICK * 0.5 + 0.07), Vector3(BEAM, THICK, long), BuildingParts.OLD_LOG, turned)
		if sawn:
			_slant(sketch, from + beside + out * (long - back) + Vector3.DOWN * 0.07, out, turned.x, BEAM)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = from + turned.x * side * WIDE * 0.5
		sketch.stick(foot + Vector3.DOWN * 0.5, foot + Vector3.UP * 1.02, 0.075, 0.065, 7, BuildingParts.OLD_LOG, true)
		var end: Vector3 = foot + out * left * 0.75 + Vector3.UP * 0.92
		sketch.stick(foot - out * 0.3 + Vector3.UP * 0.92, end, 0.06, 0.06, 8, BuildingParts.OLD_LOG)
		if sawn:
			sketch.stick(end, end + out * 0.035 + Vector3.UP * 0.02, 0.066, 0.066, 8, FRESH, true)
	var planks: int = int((left + back) / 0.27)
	for i: int in planks:
		var tint: Color = BuildingParts.shade(GREY_PLANK, rng, 0.3)
		var at: Vector3 = from + out * (left - 0.14 - i * 0.27) + Vector3.DOWN * 0.035
		sketch.box(at, Vector3(WIDE * rng.randf_range(0.96, 1.05), 0.07, 0.25), tint, turned)
	BuildingParts.add_box(body, from + out * (left - back) * 0.5 + Vector3.DOWN * 0.18, Vector3(WIDE, 0.36, left + back), turned)
	if sawn:
		_leavings(from, out, turned, left, sketch, rng)


## What still stands in the middle, on four legs down to the ground, and the gaps beside it.
func _pier(a: Vector3, b: Vector3, sketch: MeshSketch, body: StaticBody3D, rng: RandomNumberGenerator) -> void:
	var out: Vector3 = Vector3(b.x - a.x, 0, b.z - a.z)
	var span: float = out.length()
	out /= span
	var turned := Basis(out.cross(Vector3.UP), Vector3.UP, -out)
	var left: float = thing.get("left", 1.2)
	var long: float = thing.pier
	var top: Vector3 = a.lerp(b, 0.5)
	for i: int in 3:
		var beside: Vector3 = turned.x * (i - 1) * WIDE * 0.40
		sketch.box(top + beside + Vector3.DOWN * (THICK * 0.5 + 0.07), Vector3(BEAM, THICK, long), BuildingParts.OLD_LOG, turned)
		if thing.cut == "sawn":
			for way: float in [-1.0, 1.0]:
				_slant(sketch, top + beside + out * way * long * 0.5 + Vector3.DOWN * 0.07, out * way, turned.x * way, BEAM)
	for i: int in int(long / 0.27):
		sketch.box(top + out * (-long * 0.5 + 0.14 + i * 0.27) + Vector3.DOWN * 0.035, Vector3(WIDE * rng.randf_range(0.96, 1.05), 0.07, 0.25), BuildingParts.shade(GREY_PLANK, rng, 0.3), turned)
	BuildingParts.add_box(body, top + Vector3.DOWN * 0.18, Vector3(WIDE, 0.36, long), turned)
	_legs(top, out, turned.x, long, sketch, body)
	var facts: Array = thing.get("sets_laid", [])
	if facts.is_empty():
		return
	var ends: Array = [[a + out * left, top - out * long * 0.5], [b - out * left, top + out * long * 0.5]]
	for i: int in 2:
		var gap := PlankGap.new(ends[i][0], ends[i][1], run.facts.has(facts[i]))
		gap.laid.connect(func() -> void: run.learn([facts[i]]))
		add_child(gap)


func _legs(top: Vector3, out: Vector3, side: Vector3, long: float, sketch: MeshSketch, body: StaticBody3D) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var feet: Array[Vector3] = []
	var heads: Array[Vector3] = []
	for way: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		var head: Vector3 = top + out * way.x * long * 0.36 + side * way.y * WIDE * 0.40 + Vector3.DOWN * 0.4
		var foot: Vector3 = head + out * way.x * 0.7 + side * way.y * 1.0
		foot.y = shape.height_at(foot.x, foot.z) - 0.6
		heads.append(head)
		feet.append(foot)
		sketch.stick(foot, head, 0.20, 0.15, 8, BuildingParts.OLD_LOG)
		var turned: Basis = Basis.looking_at(head - foot, out)
		BuildingParts.add_box(body, foot.lerp(head, 0.5), Vector3(0.32, 0.32, foot.distance_to(head)), turned)
	var stages: int = maxi(int((top.y - feet[0].y) / 5.5), 1)
	for stage: int in stages:
		for i: int in 4:
			var k: int = (i + 1) % 4
			var low: float = (stage + 0.15) / stages
			var high: float = (stage + 0.95) / stages
			sketch.stick(feet[i].lerp(heads[i], low), feet[k].lerp(heads[k], high), 0.075, 0.075, 6, BuildingParts.OLD_LOG)
			sketch.stick(feet[i].lerp(heads[i], high), feet[k].lerp(heads[k], high), 0.085, 0.085, 6, BuildingParts.OLD_LOG)


## The sawn end of a beam: a long flat cut, seen from the path, and its last edge.
func _slant(sketch: MeshSketch, top: Vector3, out: Vector3, side: Vector3, wide: float) -> void:
	var a: Vector3 = top - side * wide * 0.5
	var b: Vector3 = top + side * wide * 0.5
	var c: Vector3 = b + out * STANDS_OUT + Vector3.DOWN * DROPS
	var d: Vector3 = a + out * STANDS_OUT + Vector3.DOWN * DROPS
	var under: Vector3 = Vector3.DOWN * THICK
	var under_end: Vector3 = Vector3.DOWN * (THICK - DROPS)
	sketch.quad(a, d, c, b, FRESH)
	sketch.quad(a, b, c, d, FRESH)
	sketch.quad(d, c, c + under_end, d + under_end, FRESH)
	sketch.quad(c, d, d + under_end, c + under_end, FRESH)
	for edge: Array in [[a, d], [c, b], [d, a], [b, c]]:
		var from_low: Vector3 = under if edge[0] in [a, b] else under_end
		var to_low: Vector3 = under if edge[1] in [a, b] else under_end
		sketch.quad(edge[0], edge[1], (edge[1] as Vector3) + to_low, (edge[0] as Vector3) + from_low, BuildingParts.OLD_LOG)


## Sawdust on planks, path and grass, and a piece that nobody cleared away.
func _leavings(from: Vector3, out: Vector3, turned: Basis, left: float, sketch: MeshSketch, rng: RandomNumberGenerator) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var ground_at := func(at: Vector3) -> Vector3:
		var far: float = (at - from).dot(out)
		var on_planks: bool = far > -0.75 and far < left and absf((at - from).dot(turned.x)) < WIDE * 0.5
		return Vector3(at.x, from.y if on_planks else shape.height_at(at.x, at.z), at.z)
	for heap: Vector3 in [Vector3(-0.6, 0.30, 0.34), Vector3(0.62, 0.55, 0.30), Vector3(1.45, -0.5, 0.60), Vector3(-1.5, -0.9, 0.5)]:
		var middle: Vector3 = ground_at.call(from + turned.x * heap.x + out * heap.y * (left if heap.y > 0.0 else 1.0))
		for i: int in 190:
			var way: Vector2 = Vector2.from_angle(rng.randf() * TAU) * heap.z * absf(rng.randfn(0.0, 0.62))
			var fleck: Vector3 = ground_at.call(middle + Vector3(way.x, 0, way.y))
			sketch.box(fleck + Vector3.UP * (0.008 + 0.05 * exp(-way.length() * 5.0) * rng.randf()), Vector3(rng.randf_range(0.04, 0.09), 0.010, rng.randf_range(0.05, 0.10)), BuildingParts.shade(DUST, rng, 0.2), Basis(Vector3.UP, rng.randf() * TAU))
	var piece: Vector3 = ground_at.call(from + turned.x * 1.75 - out * 1.5) + Vector3.UP * 0.17
	var along: Vector3 = (turned.x * 0.35 - out).normalized()
	var lies := Basis(along.cross(Vector3.UP), Vector3.UP, -along)
	sketch.box(piece, Vector3(BEAM, THICK, 1.0), BuildingParts.OLD_LOG, lies)
	for end: float in [-1.0, 1.0]:
		sketch.box(piece + along * end * 0.505, Vector3(BEAM + 0.002, THICK + 0.002, 0.012), FRESH, lies)
