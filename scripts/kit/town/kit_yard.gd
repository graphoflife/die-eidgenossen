class_name KitYard
extends RefCounted
## Draws what stands around the houses of a town: trough, washing, gardens, and the
## things of each trade. Every thing has a frame: x along its front, z away from the
## house it belongs to. All feet follow the land.

## Kinds and the room they take, x along and z across, metres. A recipe may say "size".
const KINDS: Dictionary[String, Vector2] = {
	"lime_tree": Vector2(3.4, 3.4), "trough": Vector2(3.2, 1.3), "washing": Vector2(5.6, 1.2), "handcart": Vector2(1.4, 2.6), "wood": Vector2(2.6, 1.0),
	"garden": Vector2(5.0, 4.0), "churchyard": Vector2.ZERO, "hay": Vector2(1.9, 1.9),
	"baker": Vector2(5.0, 2.2), "weaver": Vector2(6.0, 2.0), "cooper": Vector2(4.2, 2.4), "fisher": Vector2(6.0, 2.2), "smithy": Vector2(3.6, 2.0), "carpenter": Vector2(4.8, 2.4),
	# To push and pull, see HeavyThings.
	"crates": Vector2(2.6, 2.4), "barrels": Vector2(2.6, 1.9), "cart": Vector2(1.6, 2.4)}
const RED := Color(0.45, 0.060, 0.040, 0.35)
const BLUE := Color(0.060, 0.150, 0.290, 0.35)
const OCHRE := Color(0.54, 0.33, 0.06, 0.35)
const GREEN := Color(0.09, 0.22, 0.09, 0.35)
const FIELD_STONE := Color(0.330, 0.300, 0.245, 1.0)
const NET := Color(0.20, 0.16, 0.10, 0.0)
const SOOT := Color(0.05, 0.045, 0.04, 1.0)

var sketch := MeshSketch.new()
var green := MeshSketch.new()
## Cloth that sways needs a height of its own, so each line is a sketch of its own.
var cloths: Array[MeshSketch] = []
var body := StaticBody3D.new()
var smokes: Array[Vector3] = []
var seats: Array[RestSeat] = []

var _land: Callable
var _rng: RandomNumberGenerator
var _frame: Transform3D


func _init(land: Callable) -> void:
	_land = land


func draw(thing: Dictionary) -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = hash(thing.kind) + roundi(float(thing.at[0]) * 7.0)
	var at := Vector2(thing.at[0], thing.at[1])
	_frame = Transform3D(Basis(Vector3.UP, deg_to_rad(thing.facing)), Vector3(at.x, _land.call(at), at.y))
	var size := Vector2(thing.size[0], thing.size[1])
	match thing.kind:
		"lime_tree":
			_round_bench()
		"trough":
			_trough()
		"washing":
			_washing_line(size.x, 0.0, StreetProps.WASHED)
		"handcart":
			StreetProps.handcart(sketch, _frame, _rng)
			_solid(Vector3(0, 0.5, 0), Vector3(1.1, 1.1, 1.5))
		"wood":
			StreetProps.firewood(sketch, _frame, _rng, size.x, 6)
			_solid(Vector3(0, 0.5, 0), Vector3(size.x, 1.0, 0.6))
		"hay":
			StreetProps.hay(sketch, _frame, _rng, 1.1)
			_solid(Vector3(0, 0.7, 0), Vector3(1.6, 1.4, 1.6))
		"garden":
			KitchenGarden.new().draw(sketch, green, {"at": at, "size": size, "facing": thing.facing}, _rng)
			_solid(Vector3(0, 0.4, 0), Vector3(size.x, 1.0, size.y))
		"churchyard":
			_churchyard(size)
		"baker":
			_baker()
		"weaver":
			_weaver(size.x)
		"cooper":
			_cooper()
		"fisher":
			_fisher(size.x)
		"smithy":
			_smithy(thing.get("anvil", true))
		"carpenter":
			_carpenter()


## A place in the frame with its foot on the land.
func _on(x: float, z: float, up: float = 0.0) -> Vector3:
	var p: Vector3 = _frame * Vector3(x, 0, z)
	return Vector3(p.x, float(_land.call(Vector2(p.x, p.z))) + up, p.z)


func _there(x: float, z: float, turn: float = 0.0) -> Transform3D:
	return Transform3D(_frame.basis * Basis(Vector3.UP, turn), _on(x, z))


func _solid(middle: Vector3, size: Vector3, turn: float = 0.0) -> void:
	BuildingParts.add_box(body, _on(middle.x, middle.z, middle.y), size, _frame.basis * Basis(Vector3.UP, turn))


func _wood(tone: Color = BuildingParts.PLANK) -> Color:
	return BuildingParts.shade(tone, _rng)


## Eight planks on posts around a trunk; the tree itself is planted by the land.
func _round_bench() -> void:
	const SIDES: int = 8
	const OUT: float = 1.15
	var level: float = -INF
	for i: int in SIDES:
		var a: float = TAU * i / SIDES
		level = maxf(level, _on(sin(a) * OUT, cos(a) * OUT).y)
	for i: int in SIDES:
		var turn := Basis(Vector3.UP, TAU * i / SIDES)
		var middle := Vector3(_frame.origin.x, level + 0.46, _frame.origin.z)
		var facing: Basis = _frame.basis * turn
		for row: int in 2:
			sketch.box(middle + facing * Vector3(0, 0, OUT - 0.12 + row * 0.21), Vector3(0.80 + row * 0.17, 0.06, 0.19), _wood(), facing)
		var post: Vector3 = middle + facing * Basis(Vector3.UP, PI / SIDES) * Vector3(0, 0, OUT + 0.02)
		sketch.stick(post + Vector3.DOWN * 0.8, post + Vector3.DOWN * 0.03, 0.065, 0.06, 6, _wood(BuildingParts.OLD_LOG))
		BuildingParts.add_box(body, middle + facing * Vector3(0, -0.22, OUT), Vector3(0.95, 0.5, 0.42), facing)
		if i % 2 == 0:
			seats.append(RestSeat.new(middle + facing * Vector3(0, -0.46, OUT), facing.z, 0.8, 0.49))


## Hollowed trunk on stones, fed by a wooden pipe.
func _trough() -> void:
	for x: float in [-1.0, 1.0]:
		StoneWork.boulder(sketch, _there(x, 0), Vector3(0.45, 0.5, 0.8), _rng, BuildingParts.STONE)
	var level: float = maxf(_on(-1.0, 0).y, _on(1.0, 0).y)
	var middle := Vector3(_frame.origin.x, level, _frame.origin.z)
	var frame := Transform3D(_frame.basis, middle)
	sketch.box(frame * Vector3(0, 0.30, 0), Vector3(2.7, 0.12, 0.7), _wood(BuildingParts.OLD_LOG), frame.basis)
	for way: float in [-1.0, 1.0]:
		sketch.box(frame * Vector3(0, 0.46, way * 0.33), Vector3(2.7, 0.40, 0.10), _wood(BuildingParts.OLD_LOG), frame.basis)
		sketch.box(frame * Vector3(way * 1.30, 0.46, 0), Vector3(0.10, 0.40, 0.70), _wood(BuildingParts.OLD_LOG), frame.basis)
	sketch.box(frame * Vector3(0, 0.57, 0), Vector3(2.5, 0.02, 0.58), Color(0.02, 0.035, 0.035, 0.0), frame.basis)
	sketch.stick(frame * Vector3(-1.55, -0.4, 0), frame * Vector3(-1.55, 1.35, 0), 0.12, 0.10, 7, BuildingParts.LOG)
	sketch.stick(frame * Vector3(-1.6, 1.12, 0), frame * Vector3(-0.95, 1.0, 0), 0.05, 0.045, 6, BuildingParts.OLD_LOG)
	sketch.stick(frame * Vector3(-0.95, 0.99, 0), frame * Vector3(-0.88, 0.57, 0), 0.018, 0.026, 5, Color(0.28, 0.33, 0.35, 0.0))
	BuildingParts.add_box(body, frame * Vector3(-0.1, 0.35, 0), Vector3(3.0, 0.72, 0.8), frame.basis)


func _washing_line(long: float, z: float, tones: Array) -> void:
	var ends: Array[Vector3] = [_on(-long * 0.5 + 0.2, z), _on(long * 0.5 - 0.2, z)]
	for foot: Vector3 in ends:
		sketch.stick(foot + Vector3.DOWN * 0.4, foot + Vector3.UP * 2.05, 0.06, 0.045, 6, BuildingParts.OLD_LOG)
	var line := MeshSketch.new()
	line.begin_house(minf(ends[0].y, ends[1].y), 0.0)
	StreetProps.washing(line, ends[0] + Vector3.UP * 1.95, ends[1] + Vector3.UP * 1.95, _rng, tones)
	cloths.append(line)


## Graves with crosses of wood inside a low wall with a gap in front.
func _churchyard(size: Vector2) -> void:
	const GAP: float = 1.3
	var x: float = size.x * 0.5
	var z: float = size.y * 0.5
	for pair: Array in [[Vector2(-x, z), Vector2(-GAP, z)], [Vector2(GAP, z), Vector2(x, z)], [Vector2(x, z), Vector2(x, -z)], [Vector2(x, -z), Vector2(-x, -z)], [Vector2(-x, -z), Vector2(-x, z)]]:
		_field_wall(pair[0], pair[1])
	for i: int in 9:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var spot := Vector2(side * (x - 1.3), lerpf(-z + 1.6, z - 2.6, i / 8.0))
		var turn := _frame.basis * Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)) * Basis(Vector3.BACK, _rng.randf_range(-0.09, 0.09))
		var foot: Vector3 = _on(spot.x, spot.y)
		var high: float = _rng.randf_range(0.65, 0.95)
		sketch.box(foot + turn * Vector3(0, high * 0.5 - 0.1, 0), Vector3(0.09, high + 0.2, 0.05), _wood(BuildingParts.OLD_LOG), turn)
		sketch.box(foot + turn * Vector3(0, high * 0.68, 0), Vector3(0.46, 0.09, 0.05), _wood(BuildingParts.OLD_LOG), turn)
		StoneWork.boulder(sketch, Transform3D(turn, foot + turn * Vector3(0, -0.02, 0.75)), Vector3(0.62, 0.20, 1.3), _rng, Color(0.16, 0.13, 0.08, 1.0))


## Dry wall of field stones with a face on both sides.
func _field_wall(a: Vector2, b: Vector2) -> void:
	const HIGH: float = 0.72
	const HALF: float = 0.20
	var parts: int = maxi(roundi(a.distance_to(b) / 1.3), 1)
	var feet := PackedVector3Array()
	for i: int in parts + 1:
		var p: Vector2 = a.lerp(b, float(i) / parts)
		feet.append(_on(p.x, p.y))
	for i: int in parts:
		var along: Vector3 = feet[i + 1] - feet[i]
		BuildingParts.add_box(body, (feet[i] + feet[i + 1]) * 0.5 + Vector3.UP * 0.35, Vector3(0.62, 0.9, along.length()), Basis.looking_at(along))
	for way: int in 2:
		var line: PackedVector3Array = feet.duplicate()
		if way == 1:
			line.reverse()
		var right: Vector3 = ((line[-1] - line[0]) * Vector3(1, 0, 1)).normalized()
		var out: Vector3 = right.cross(Vector3.UP)
		var stations: Array[Transform3D] = []
		var tops := PackedFloat32Array()
		for i: int in line.size():
			stations.append(Transform3D(Basis(right, Vector3.UP, out), line[i] + out * HALF))
			tops.append(HIGH + 0.06 * sin(line[i].x * 1.7 + line[i].z))
		StoneWork.dry_wall(sketch, stations, tops, _rng, FIELD_STONE, sketch)


## Oven of clay that smokes, and a table with loaves.
func _baker() -> void:
	var oven: Transform3D = _there(-1.35, 0)
	StoneWork.hearth(sketch, oven.origin, Vector3(1.7, 0.75, 1.6), _rng)
	var clay := Color(0.46, 0.27, 0.15, 1.0)
	var last := Vector2(0.80, 0.70)
	for ring: Vector2 in [Vector2(0.78, 0.98), Vector2(0.66, 1.22), Vector2(0.42, 1.40), Vector2(0.12, 1.48)]:
		sketch.stick(oven.origin + Vector3.UP * last.y, oven.origin + Vector3.UP * ring.y, last.x, ring.x, 14, clay)
		last = ring
	sketch.stick(oven.origin + Vector3.UP * 1.3, oven.origin + Vector3.UP * 1.95, 0.16, 0.13, 8, clay * Color(0.7, 0.7, 0.7, 1.0))
	sketch.box(oven * Vector3(0, 0.96, 0.74), Vector3(0.52, 0.40, 0.14), SOOT, oven.basis)
	sketch.box(oven * Vector3(0, 1.20, 0.76), Vector3(0.70, 0.12, 0.18), BuildingParts.STONE, oven.basis)
	BuildingParts.add_box(body, oven * Vector3(0, 0.7, 0), Vector3(1.7, 1.5, 1.6), oven.basis)
	smokes.append(oven.origin + Vector3.UP * 1.95)
	_table(1.25, 0.1, 2.0)
	ShopGoods.lay_out(sketch, Transform3D(_frame.basis, _on(1.25, 0.1, 0.83)), 1.9, ShopGoods.Trade.BAKER, _rng)
	StreetProps.sacks(sketch, _there(1.2, -0.75), _rng)


func _table(x: float, z: float, long: float) -> void:
	sketch.box(_on(x, z, 0.80), Vector3(long, 0.06, 0.74), _wood(), _frame.basis)
	for way: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			sketch.stick(_on(x + way * (long * 0.5 - 0.12), z + side * 0.30, -0.2), _on(x + way * (long * 0.5 - 0.2), z + side * 0.24, 0.78), 0.05, 0.045, 6, _wood(BuildingParts.LOG))
	_solid(Vector3(x, 0.4, z), Vector3(long, 0.84, 0.74))


## Dyed cloth on a line and skeins of yarn on a rack.
func _weaver(long: float) -> void:
	_washing_line(long, 0.45, [RED, BLUE, OCHRE, GREEN])
	for x: float in [-1.3, 1.3]:
		sketch.stick(_on(x, -0.55, -0.3), _on(x, -0.55, 1.55), 0.05, 0.045, 6, _wood(BuildingParts.OLD_LOG))
	sketch.stick(_on(-1.4, -0.55, 1.5), _on(1.4, -0.55, 1.5), 0.03, 0.03, 6, _wood(BuildingParts.OLD_LOG))
	for i: int in 9:
		var x: float = -1.08 + i * 0.27
		var tone: Color = BuildingParts.shade([RED, OCHRE, BLUE, GREEN, StreetProps.WASHED[0]][i % 5], _rng, 0.12)
		for side: float in [-0.05, 0.05]:
			sketch.stick(_on(x + side * 0.4, -0.55 + side, 1.52), _on(x + side, -0.55 + side, 0.85 + 0.1 * (i % 3)), 0.045, 0.06, 6, tone)
	StreetProps.basket(sketch, _there(0.3, -0.5), _rng)


## Staves stacked crosswise, finished barrels, hoops against a post.
func _cooper() -> void:
	for i: int in 3:
		var spot := Vector2(1.0 + 0.72 * (i % 2), -0.45 + 0.75 * floorf(i / 2.0))
		StreetProps.barrel(sketch, _there(spot.x, spot.y), _rng, 1.0 - 0.12 * i)
		_solid(Vector3(spot.x, 0.4, spot.y), Vector3(0.62, 0.8, 0.62))
	for layer: int in 7:
		var turn: float = 0.0 if layer % 2 == 0 else PI * 0.5
		for i: int in 5:
			var off: Vector3 = Basis(Vector3.UP, turn) * Vector3(0, 0, (i - 2) * 0.20)
			sketch.box(_on(-1.15, 0, 0.05 + layer * 0.09) + _frame.basis * off, Vector3(1.05, 0.035, 0.11), _wood(BuildingParts.CUT_WOOD * 0.8), _frame.basis * Basis(Vector3.UP, turn))
	_solid(Vector3(-1.15, 0.33, 0), Vector3(1.05, 0.68, 1.05))
	sketch.stick(_on(0.05, -0.7, -0.3), _on(0.05, -0.7, 1.3), 0.06, 0.05, 6, _wood(BuildingParts.OLD_LOG))
	for i: int in 3:
		_ring(_on(0.05 + i * 0.05, -0.58 + i * 0.05, 0.42), 0.40 - i * 0.05)


func _ring(middle: Vector3, radius: float) -> void:
	for i: int in 12:
		var a: float = TAU * i / 12.0
		var b: float = TAU * (i + 1) / 12.0
		sketch.stick(middle + _frame.basis * Vector3(cos(a) * radius, sin(a) * radius, 0), middle + _frame.basis * Vector3(cos(b) * radius, sin(b) * radius, 0), 0.018, 0.018, 4, _wood(BuildingParts.CUT_WOOD * 0.6))


## Nets hung over poles to dry, and baskets.
func _fisher(long: float) -> void:
	var half: float = long * 0.5 - 0.4
	var posts: Array[float] = [-half, 0.0, half]
	for x: float in posts:
		sketch.stick(_on(x, 0, -0.3), _on(x, 0, 1.75), 0.055, 0.045, 6, _wood(BuildingParts.OLD_LOG))
	for k: int in 2:
		sketch.stick(_on(posts[k], 0, 1.68), _on(posts[k + 1], 0, 1.68), 0.035, 0.035, 6, _wood(BuildingParts.OLD_LOG))
		var from: Vector3 = _on(posts[k] + 0.2, 0.05, 1.66)
		var to: Vector3 = _on(posts[k + 1] - 0.2, 0.05, 1.66)
		const COLUMNS: int = 11
		const ROWS: int = 6
		for i: int in COLUMNS:
			for row: int in ROWS:
				var a: Vector3 = _knot(from, to, float(i) / COLUMNS, row / float(ROWS))
				for step: int in [-1, 1]:
					var next: float = float(i + step) / COLUMNS
					if next >= 0.0 and next <= 1.0:
						sketch.stick(a, _knot(from, to, next, (row + 1) / float(ROWS)), 0.007, 0.007, 3, NET)
		for i: int in 5:
			var float_at: Vector3 = _knot(from, to, (i + 0.5) / 5.0, 1.0)
			sketch.stick(float_at, float_at + Vector3.UP * 0.09, 0.05, 0.05, 6, BuildingParts.CUT_WOOD)
	StreetProps.basket(sketch, _there(-0.8, 0.6), _rng)
	StreetProps.basket(sketch, _there(-0.2, 0.75), _rng)


## A knot of a hanging net; it sags between the posts.
func _knot(from: Vector3, to: Vector3, along: float, down: float) -> Vector3:
	return from.lerp(to, along) + Vector3.DOWN * (down * 1.05 + 0.16 * sin(along * PI)) + _frame.basis * Vector3(0, 0, 0.16 * sin(down * PI))


## Wheels waiting for their iron, and an anvil on a block if there is none in the house.
func _smithy(with_anvil: bool) -> void:
	if with_anvil:
		_anvil()
	for i: int in 2:
		StreetProps.wheel(sketch, _on(-1.0 + i * 0.35, -0.75 + i * 0.12, 0.55), (_frame.basis * Vector3(0, 0.22, 1)).normalized(), 0.56)
	StreetProps.crate(sketch, _there(1.45, -0.4, 0.3), _rng)


func _anvil() -> void:
	var block: Vector3 = _on(0.6, 0.1)
	sketch.cut_log(block + Vector3.DOWN * 0.1, block + Vector3.UP * 0.52, 0.27, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	sketch.box(block + Vector3.UP * 0.62, Vector3(0.24, 0.20, 0.20), ShopGoods.IRON, _frame.basis)
	sketch.box(block + Vector3.UP * 0.76, Vector3(0.52, 0.10, 0.22), ShopGoods.IRON * 1.5, _frame.basis)
	sketch.stick(block + Vector3.UP * 0.77 + _frame.basis.x * 0.25, block + Vector3.UP * 0.78 + _frame.basis.x * 0.52, 0.06, 0.015, 7, ShopGoods.IRON * 1.5)
	_solid(Vector3(0.6, 0.4, 0.1), Vector3(0.6, 0.85, 0.5))


## Squared beams on bearers and a saw horse with a trunk on it.
func _carpenter() -> void:
	for row: int in 3:
		for i: int in 4 - row:
			var z: float = -0.75 + (i + row * 0.5) * 0.27
			sketch.box((_on(-1.6, z, 0.18 + row * 0.24) + _on(1.4, z, 0.18 + row * 0.24)) * 0.5, Vector3(3.4 - _rng.randf() * 0.4, 0.23, 0.25), _wood(BuildingParts.CUT_WOOD * 0.85), _frame.basis)
	_solid(Vector3(-0.1, 0.4, -0.35), Vector3(3.4, 0.8, 1.1))
	for x: float in [0.4, 1.7]:
		for side: float in [-1.0, 1.0]:
			sketch.stick(_on(x, 0.75 + side * 0.32, -0.05), _on(x, 0.75 - side * 0.2, 0.95), 0.045, 0.045, 6, _wood(BuildingParts.OLD_LOG))
	sketch.cut_log(_on(-0.1, 0.75, 0.78), _on(2.2, 0.75, 0.78), 0.13, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	_solid(Vector3(1.05, 0.45, 0.75), Vector3(2.2, 0.9, 0.6))


func add_to(town: Node3D) -> void:
	if not sketch.is_empty():
		BuildingParts.add_mesh(town, sketch)
	for line: MeshSketch in cloths:
		BuildingParts.add_mesh(town, line)
	if not green.is_empty():
		town.add_child(BuildingParts.leaf_instance(green.commit(), Vector3.ZERO, 0.0))
	town.add_child(body)
	for at: Vector3 in smokes:
		var smoke := RoofSmoke.new()
		smoke.position = at
		town.add_child(smoke)
	for seat: RestSeat in seats:
		town.add_child(seat)
