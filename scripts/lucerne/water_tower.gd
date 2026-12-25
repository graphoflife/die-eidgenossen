class_name WaterTower
extends RefCounted
## The tower in the river beside the chapel bridge: treasury, prison and watch.
## Measures of today's tower, see docs/LUCERNE_1478.md, "The landmarks, checked":
## 39 m around, stone up to 20 m, a wooden storey one metre further out, a
## pyramid of tiles of almost 12 m. No hoist yet: that is of the end of the century.

const RADIUS: float = 6.25            ## to the corners
const WALL_TOP: float = 20.5          ## over the water
const STOREY: float = 3.3             ## the wooden watch room
const OUT: float = 1.0                ## so far it stands out
const PLINTH_TOP: float = 1.5
const BED: float = -9.0               ## deeper than the lake
const HALF_SIDE: float = PI / 8.0

const RUBBLE := Color(0.232, 0.214, 0.180, 1.0)
const CORNER := Color(0.186, 0.172, 0.146, 1.0)
const WET := Color(0.050, 0.060, 0.032, 1.0)
const BOARD := Color(0.185, 0.142, 0.102, 0.0)
const TIMBER := Color(0.125, 0.082, 0.050, 0.0)
const TILES: Array[Color] = [Color(0.265, 0.112, 0.060, 0.5), Color(0.200, 0.108, 0.068, 0.5), Color(0.320, 0.140, 0.072, 0.5), Color(0.165, 0.125, 0.078, 0.5)]
const MOSS := Color(0.135, 0.140, 0.058, 0.5)

var _sketch: MeshSketch
var _brush := HouseBrush.new()
var _middle: Vector3                  ## at the height of the water
var _rng := RandomNumberGenerator.new()


static func build(sketch: MeshSketch, body: StaticBody3D, at: Vector2, roof: float = 11.8) -> void:
	var tower := WaterTower.new()
	tower._sketch = sketch
	tower._middle = Vector3(at.x, TerrainShape.shared().water_line(), at.y)
	tower._rng.seed = 1339
	sketch.begin_house(tower._middle.y, 0.37)
	tower._start_brush()
	tower._foot()
	for i: int in 8:
		tower._stone_side(i)
	tower._watch_room()
	tower._roof(roof)
	var shape := CollisionShape3D.new()
	var round_wall := CylinderShape3D.new()
	round_wall.radius = RADIUS
	round_wall.height = WALL_TOP - BED
	shape.shape = round_wall
	shape.position = tower._middle + Vector3.UP * (WALL_TOP + BED) * 0.5
	body.add_child(shape)


func _start_brush() -> void:
	_brush.base = _sketch
	_brush.near = _sketch
	_brush.fine = _sketch
	_brush.green = _sketch
	_brush.rng = _rng


## Corner i of the outline.
func _corner(i: int, radius: float, y: float) -> Vector3:
	var angle: float = TAU * i / 8.0 + HALF_SIDE
	return _middle + Vector3(sin(angle) * radius, y, cos(angle) * radius)


## Middle of side i; z looks outwards.
func _side(i: int, radius: float) -> Transform3D:
	var turn := Basis(Vector3.UP, TAU * i / 8.0)
	return Transform3D(turn, _middle + turn.z * radius * cos(HALF_SIDE))


## Ring of eight faces whose colour changes from the lower to the upper edge.
func _band(low: Vector2, high: Vector2, below: Color, above: Color) -> void:
	for i: int in 8:
		_shaded(_corner(i - 1, low.x, low.y), _corner(i - 1, high.x, high.y), _corner(i, high.x, high.y), _corner(i, low.x, low.y), [below, above, above, below])


func _shaded(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colors: Array[Color]) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n == Vector3.ZERO:
		n = (d - a).cross(c - a).normalized()
	var ns: Array[Vector3] = [n, n, n]
	var first: Array[Color] = [colors[0], colors[1], colors[2]]
	var second: Array[Color] = [colors[0], colors[2], colors[3]]
	_sketch.triangle(a, b, c, ns, first)
	_sketch.triangle(a, c, d, ns, second)


## Broader foot, black and green as far as the waves reach.
func _foot() -> void:
	_sketch.set_gloom(0.0)
	var wide: float = RADIUS + 0.45
	_band(Vector2(wide + 0.5, BED), Vector2(wide, 0.25), WET * 0.6, WET)
	_band(Vector2(wide, 0.25), Vector2(wide - 0.08, 0.95), WET, RUBBLE * Color(0.72, 0.74, 0.66, 1.0))
	_band(Vector2(wide - 0.08, 0.95), Vector2(RADIUS + 0.30, PLINTH_TOP), RUBBLE * Color(0.72, 0.74, 0.66, 1.0), RUBBLE * Color(1.05, 1.05, 1.05, 1.0))
	_band(Vector2(RADIUS + 0.30, PLINTH_TOP), Vector2(RADIUS, PLINTH_TOP + 0.22), CORNER, CORNER)


func _stone_side(i: int) -> void:
	var place: Transform3D = _side(i, RADIUS)
	var half: float = RADIUS * sin(HALF_SIDE)
	_brush.at = place
	var stone: Color = BuildingParts.shade(RUBBLE, _rng, 0.07)
	var holes: Array[WallHole] = []
	# Two slits for the treasury, windows for the room above, a few for the stairs.
	if i % 4 == 1:
		holes.append(WallHole.make(0.3, 7.4, 0.34, 1.15))
	elif i % 2 == 0:
		holes.append(WallHole.make(-0.4 if i % 4 == 0 else 0.5, 13.6, 0.72, 1.15, 0.30))
	elif i == 3:
		holes.append(WallHole.make(-0.9, 10.6, 0.26, 0.95))
	const SHADE: float = 3.4
	_sketch.set_gloom(0.0)
	_brush.wall(-half, half, PLINTH_TOP, WALL_TOP - SHADE, 0.0, holes, 0.85, stone, stone * Color(0.6, 0.6, 0.6, 1.0))
	for hole: WallHole in holes:
		_brush.sheet(hole.left() - 0.05, hole.y - 0.05, hole.right() + 0.05, hole.top(), -0.84, BuildingParts.DARK * 0.25)
		_brush.ashlar(Vector3(hole.x, hole.y - 0.13, 0.05), Vector3(hole.w + 0.6, 0.24, 0.16), BuildingParts.shade(CORNER, _rng, 0.1))
		_brush.ashlar(Vector3(hole.x, hole.top() + 0.15, 0.02), Vector3(hole.w + 0.7, 0.32, 0.10), BuildingParts.shade(CORNER, _rng, 0.1))
		for side: float in [-1.0, 1.0]:
			for k: int in 2:
				_brush.ashlar(Vector3(hole.x + side * (hole.w * 0.5 + 0.17 + 0.07 * k), hole.y + hole.h * (0.25 + 0.5 * k), 0.02), Vector3(0.34 + 0.14 * k, hole.h * 0.48, 0.09), BuildingParts.shade(CORNER, _rng, 0.12))
	# The wooden storey keeps sun and sky away.
	_sketch.set_gloom(0.0, 0.92, _middle.y + WALL_TOP - SHADE, _middle.y + WALL_TOP - 0.7)
	_brush.sheet(-half, WALL_TOP - SHADE, half, WALL_TOP, 0.0, stone)
	_sketch.set_gloom(0.0)
	# Large cut stones hold the corner, long and short in turn.
	var y: float = PLINTH_TOP + 0.24
	var n: int = 0
	while y < WALL_TOP - 0.4:
		var high: float = _rng.randf_range(0.42, 0.66)
		var long: float = _rng.randf_range(0.85, 1.15) if n % 2 == 0 else _rng.randf_range(0.42, 0.60)
		var tone: Color = BuildingParts.shade(CORNER, _rng, 0.20)
		_sketch.set_gloom(0.92 * smoothstep(WALL_TOP - SHADE, WALL_TOP - 0.7, y))
		_brush.ashlar(Vector3(half - long * 0.5 + 0.03, y + high * 0.5, 0.01), Vector3(long, high - 0.03, 0.10), tone)
		_brush.at = _side(i + 1, RADIUS)
		_brush.ashlar(Vector3(-half + (1.5 - long) * 0.5 - 0.03, y + high * 0.5, 0.01), Vector3(1.5 - long, high - 0.03, 0.10), tone)
		_brush.at = place
		y += high
		n += 1


## The wooden storey with two square windows on each side, on beams and struts.
func _watch_room() -> void:
	var wide: float = RADIUS + OUT / cos(HALF_SIDE)
	var half: float = wide * sin(HALF_SIDE)
	for i: int in 8:
		_brush.at = _side(i, wide)
		var inner: float = -OUT
		# Floor from below: black, with the beams that carry it.
		_sketch.set_gloom(0.85)
		_sketch.quad(_corner(i - 1, RADIUS - 0.3, WALL_TOP), _corner(i - 1, wide, WALL_TOP), _corner(i, wide, WALL_TOP), _corner(i, RADIUS - 0.3, WALL_TOP), TIMBER * 0.8)
		for k: int in 5:
			var x: float = ((k + 0.5) / 5.0 - 0.5) * half * 1.86
			_sketch.set_gloom(0.45)
			_brush.block(Vector3(x, WALL_TOP - 0.17, inner * 0.5 + 0.12), Vector3(0.26, 0.32, OUT + 0.35), BuildingParts.shade(TIMBER * 1.25, _rng))
			_sketch.set_gloom(0.75)
			_brush.block(Vector3(x, WALL_TOP - 0.88, inner * 0.55), Vector3(0.20, 1.55, 0.20), BuildingParts.shade(TIMBER, _rng), Basis(Vector3.RIGHT, 0.62))
		_sketch.set_gloom(0.0, 0.62, _middle.y + WALL_TOP + 1.2, _middle.y + WALL_TOP + STOREY)
		var holes: Array[WallHole] = []
		for side: float in [-1.0, 1.0]:
			holes.append(WallHole.make(side * 1.22, WALL_TOP + 1.15, 0.88, 0.92))
		_sketch.grain = Vector3.UP
		_brush.wall(-half, half, WALL_TOP - 0.05, WALL_TOP + STOREY, 0.0, holes, 0.30, BuildingParts.shade(BOARD, _rng, 0.08), TIMBER)
		_sketch.grain = Vector3.ZERO
		for hole: WallHole in holes:
			_brush.sheet(hole.left(), hole.y, hole.right(), hole.top(), -0.29, BuildingParts.DARK * 0.2)
			_shutters(hole)
		_sketch.set_gloom(0.12)
		for y: float in [WALL_TOP + 0.10, WALL_TOP + 1.02]:
			_brush.block(Vector3(0, y, 0.05), Vector3(half * 2.0 + 0.12, 0.20, 0.15), BuildingParts.shade(TIMBER * 1.3, _rng))
		_sketch.set_gloom(0.6)
		_brush.block(Vector3(0, WALL_TOP + STOREY - 0.42, 0.05), Vector3(half * 2.0 + 0.12, 0.20, 0.15), TIMBER)
		_sketch.set_gloom(0.2)
		_sketch.box(_corner(i, wide, WALL_TOP + STOREY * 0.5), Vector3(0.26, STOREY, 0.26), BuildingParts.shade(TIMBER * 1.3, _rng), Basis(Vector3.UP, TAU * (i + 0.5) / 8.0))


## Two leaves; most stand open, some hang a little askew, a few are shut.
func _shutters(hole: WallHole) -> void:
	_sketch.set_gloom(0.2)
	var shut: bool = _rng.randf() < 0.2
	for side: float in [-1.0, 1.0]:
		var x: float = hole.x + side * hole.w * (0.25 if shut else 0.76)
		_brush.trim(Vector3(x, hole.y + hole.h * 0.5, 0.05 if shut else 0.09), Vector3(hole.w * 0.47, hole.h, 0.05), BuildingParts.shade(BOARD * 0.85, _rng, 0.2), Basis(Vector3.BACK, _rng.randf_range(-0.03, 0.03)) * Basis(Vector3.UP, 0.0 if shut else -side * _rng.randf_range(0.0, 0.35)))


## Steep pyramid, a little flatter at its foot; old tiles of several fires, moss below.
func _roof(high: float) -> void:
	var eaves: float = WALL_TOP + STOREY - 0.22
	var wide: float = RADIUS + OUT / cos(HALF_SIDE) + 0.62
	var ys: Array[float] = [0.0, 0.10, 0.20, 0.36, 0.54, 0.74, 1.0]
	var widths: Array[float] = [1.0, 0.855, 0.735, 0.585, 0.420, 0.236, 0.0]
	const ACROSS: int = 3
	_sketch.set_gloom(0.0)
	# One colour for every point, so that no row and no side stands out.
	var tones: Array[Color] = []
	for k: int in ys.size() * 8 * ACROSS:
		var tone: Color = TILES[_rng.randi() % TILES.size()].lerp(TILES[0], 0.45)
		var row: int = floori(float(k) / (8 * ACROSS))
		var north: float = maxf(cos(TAU * ((k % (8 * ACROSS)) / float(8 * ACROSS)) + PI), 0.0)
		tones.append(tone.lerp(MOSS, clampf((0.55 - 0.13 * row) * _rng.randf_range(0.2, 1.0) + 0.35 * north * _rng.randf(), 0.0, 0.75)))
	for i: int in 8:
		for k: int in ys.size() - 1:
			for part: int in ACROSS:
				var points: Array[Vector3] = []
				var colors: Array[Color] = []
				for spot: Vector2i in [Vector2i(part, k), Vector2i(part, k + 1), Vector2i(part + 1, k + 1), Vector2i(part + 1, k)]:
					var y: float = eaves + high * ys[spot.y] - (0.05 * sin(i * 2.1 + spot.x * 1.7) if spot.y == 0 else 0.0)
					points.append(_corner(i - 1, wide * widths[spot.y], y).lerp(_corner(i, wide * widths[spot.y], y), float(spot.x) / ACROSS))
					colors.append(tones[spot.y * 8 * ACROSS + (i * ACROSS + spot.x) % (8 * ACROSS)])
				_shaded(points[0], points[1], points[2], points[3], colors)
		_sketch.set_gloom(0.75)
		_sketch.quad(_corner(i - 1, wide - 1.3, eaves + 0.25), _corner(i - 1, wide, eaves - 0.09), _corner(i, wide, eaves - 0.09), _corner(i, wide - 1.3, eaves + 0.25), TIMBER)
		_sketch.set_gloom(0.2)
		_sketch.quad(_corner(i - 1, wide, eaves - 0.10), _corner(i - 1, wide, eaves + 0.03), _corner(i, wide, eaves + 0.03), _corner(i, wide, eaves - 0.10), TIMBER)
		# Rounded tiles over the hips.
		_sketch.set_gloom(0.0)
		for k: int in ys.size() - 1:
			_sketch.stick(_corner(i, wide * widths[k], eaves + high * ys[k]), _corner(i, wide * widths[k + 1], eaves + high * ys[k + 1]), 0.12, 0.11 if k < 5 else 0.05, 5, BuildingParts.shade(TILES[1], _rng, 0.2))
	var top: Vector3 = _middle + Vector3.UP * (eaves + high)
	_sketch.stick(top - Vector3.UP * 0.4, top + Vector3.UP * 1.5, 0.09, 0.04, 6, BuildingParts.DARK * 0.8)
	_sketch.stick(top + Vector3.UP * 0.25, top + Vector3.UP * 0.62, 0.20, 0.14, 8, BuildingParts.DARK * 1.4, true)
	_sketch.box(top + Vector3(0.28, 1.25, 0.0), Vector3(0.55, 0.30, 0.03), BuildingParts.DARK, Basis(Vector3.UP, 0.7))
