class_name FlowerMeshes
extends RefCounted
## Meadow herbs from small cut-outs of the "herbs" pattern, about life size.
## Colours are those of the petals; hearts are yellow, see foliage.gdshader.

## Cells of the pattern, see tools/make_leaf_textures.gd.
const DANDELION := Vector2(0, 0)
const DAISY := Vector2(1, 0)
const CLOCK := Vector2(2, 0)
const FIVE_PETALS := Vector2(3, 0)
const FOUR_PETALS := Vector2(0, 1)
const FORGET_ME_NOT := Vector2(1, 1)
const STAR := Vector2(2, 1)
const SIX_PETALS := Vector2(3, 1)
const CLOVER_LEAF := Vector2(0, 2)
const CLOVER_HEAD := Vector2(1, 2)
const PLUME := Vector2(2, 2)
const FERN := Vector2(3, 2)
const JAGGED_LEAF := Vector2(0, 3)
const BROAD_LEAF := Vector2(1, 3)
const UMBEL := Vector2(2, 3)

## Four small ones share the last square.
const EDELWEISS := Vector2(3, 3)
const FRINGED_BELL := Vector2(3.5, 3)
const ORCHID := Vector2(3, 3.5)
const WOOL := Vector2(3.5, 3.5)

const GREEN := Color(0.075, 0.150, 0.022)


## plan: head = cell, petal = colour, size = width of a blossom, stalk = its
## height, heads = blossoms per stalk, cup = how far petals rise (-1 = hanging),
## leaf = cell, leaves, leaf_size, stalks = flowering stalks per plant.
static func build(plan: Dictionary, shape_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var sketch := PlantSketch.new()
	for i: int in plan.get("leaves", 0):
		_leaf(sketch, plan, i, rng)
	for i: int in plan.get("stalks", 1):
		var foot := Vector3(rng.randfn(), 0, rng.randfn()) * 0.035 * i
		var tall: float = float(plan.stalk) * rng.randf_range(0.75, 1.15)
		var top: Vector3 = foot + Vector3(rng.randfn() * 0.10, 1.0, rng.randfn() * 0.10) * tall
		var spike: bool = plan.get("spike", false)
		if not spike:
			stalk(sketch, foot, top)
		var heads: int = plan.get("heads", 1)
		for head: int in heads:
			var at: Vector3 = top
			var out := Vector3.UP
			if heads > 1:
				var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, head * 2.4 + i)
				at += way * float(plan.size) * lerpf(0.35, 1.0, float(head) / heads) - Vector3.UP * float(plan.size) * 0.5 * head
				out = (Vector3.UP + way * (0.45 if float(plan.cup) >= 0.0 else 2.5)).normalized()
			else:
				out = (Vector3.UP + Vector3(rng.randfn(), 0, rng.randfn()) * 0.22).normalized()
			if spike:
				stalk(sketch, foot, foot.lerp(top, 0.6))
				_upright(sketch, foot.lerp(top, 0.42), top, plan)
			elif plan.get("hanging", false):
				_upright(sketch, at + Vector3.UP * 0.004, at + out.lerp(Vector3.DOWN, 0.85) * float(plan.size), plan)
			elif plan.get("side_view", false):
				_upright(sketch, at - out * float(plan.size) * 0.45, at + out * float(plan.size) * 0.55, plan)
			else:
				blossom(sketch, at, out, plan, 8 if heads == 1 else 4, rng.randf())
	return sketch.commit()


## Round blossom: a shallow bowl or dome of a few triangles.
static func blossom(sketch: PlantSketch, at: Vector3, out: Vector3, plan: Dictionary, sides: int, turn: float) -> void:
	var radius: float = float(plan.size) * 0.5
	var side: Vector3 = out.cross(Vector3.RIGHT if absf(out.x) < 0.8 else Vector3.BACK).normalized()
	var other: Vector3 = out.cross(side)
	var half: float = 0.124 * _share(plan.head)
	var cell: Vector2 = (plan.head as Vector2) * 0.25 + Vector2.ONE * 0.125 * _share(plan.head)
	var petal := Color(plan.petal, 0.4)
	# Four sides reach into the corners of the picture, so no petal is cut off.
	var square: bool = sides == 4
	var wider: float = sqrt(2.0) if square else 1.0
	for i: int in sides:
		var points := PackedVector3Array([at])
		var normals := PackedVector3Array([out])
		var uvs := PackedVector2Array([cell])
		for k: int in 2:
			var angle: float = TAU * (i + k + turn) / sides
			var way: Vector3 = side * cos(angle) + other * sin(angle)
			points.append(at + (way * wider + out * float(plan.cup)) * radius)
			normals.append((out + way * 0.35 * (-1.0 if float(plan.cup) > 0.1 else 1.0)).normalized())
			var picture: float = TAU * (i + k + 0.5) / 4.0 if square else angle
			uvs.append(cell + Vector2(cos(picture), sin(picture)) * half * wider)
		sketch.triangle(points, normals, PackedColorArray([petal, petal, petal]), uvs, PlantSketch.HERB)


## Two crossed cards: spikes, plumes, umbels and clover heads.
static func _upright(sketch: PlantSketch, foot: Vector3, top: Vector3, plan: Dictionary) -> void:
	var petal := Color(plan.petal, 0.4)
	for k: int in 2:
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, k * PI * 0.5 + 0.4) * float(plan.size) * 0.5
		sketch.card(foot, top, side, _all(Vector3.UP), PackedColorArray([Color(plan.petal, 0.05), petal]), PlantSketch.HERB, cell_of(plan.head), 0.0, 0.5)


static func _leaf(sketch: PlantSketch, plan: Dictionary, i: int, rng: RandomNumberGenerator) -> void:
	var size: float = float(plan.leaf_size) * rng.randf_range(0.7, 1.15)
	var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + rng.randf() * 0.6)
	var green := Color(GREEN * rng.randf_range(0.8, 1.25), 0.2)
	if plan.leaf == CLOVER_LEAF:
		# Three leaflets lie flat on top of a thin stem.
		var at: Vector3 = way * rng.randf_range(0.01, 0.085) + Vector3.UP * rng.randf_range(0.04, 0.10)
		var ahead: Vector3 = (way + Vector3.UP * rng.randf_range(-0.2, 0.4)).normalized()
		sketch.card(at - ahead * size * 0.5, at + ahead * size * 0.5, way.cross(Vector3.UP) * size * 0.5, _all(Vector3.UP), PackedColorArray([green, green]), PlantSketch.HERB, cell_of(CLOVER_LEAF), 0.0, 0.5)
		return
	var rise: float = float(plan.get("leaf_rise", 0.35)) * rng.randf_range(0.7, 1.3)
	var tip: Vector3 = (way + Vector3.UP * rise).normalized() * size
	sketch.card(Vector3.ZERO, tip, way.cross(Vector3.UP) * size * 0.5 * (0.62 if plan.leaf == BROAD_LEAF else 0.9), _all((Vector3.UP + way * 0.2).normalized()),
			PackedColorArray([Color(green * 0.6, 0.0), green]), PlantSketch.HERB, cell_of(plan.leaf), 0.0, 0.5, Vector3.UP * size * 0.13)


static func stalk(sketch: PlantSketch, foot: Vector3, top: Vector3) -> void:
	for side: Vector3 in [Vector3(0.0022, 0, 0), Vector3(0, 0, 0.0022)]:
		sketch.triangle(PackedVector3Array([foot - side, foot + side, top]), _all(Vector3.UP).slice(0, 3), PackedColorArray([Color(GREEN, 0.0), Color(GREEN, 0.0), Color(GREEN * 1.2, 0.4)]))


static func cell_of(cell: Vector2) -> Rect2:
	return Rect2(cell * 0.25 + Vector2.ONE * 0.001, Vector2.ONE * (0.25 * _share(cell) - 0.002))


## How much of a square this cell fills.
static func _share(cell: Vector2) -> float:
	return 0.5 if cell.x >= 3.0 and cell.y >= 3.0 else 1.0


static func _all(normal: Vector3) -> PackedVector3Array:
	return PackedVector3Array([normal, normal, normal, normal])
