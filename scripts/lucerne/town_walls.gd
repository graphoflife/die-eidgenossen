extends Node3D
## The ring wall: Musegg with its towers in the north, a lower wall with a
## gate in the south.

@export var wall_height: float = 6.5
@export var wall_width: float = 1.5
@export var tower_size: float = 7.0
## The wall is drawn in pieces, metres. What nobody sees can be left out.
@export var cell_size: float = 70.0
## Corner stones and posts, which throw no shadow, show up to here.
@export var fine_reach: float = 200.0

## Towers: x, z, height of the walls, kind of roof.
const TOWERS: Array[Vector4] = [
	Vector4(-300, -44, 15, 1), Vector4(-306, -112, 19, 0), Vector4(-282, -196, 24, 2), Vector4(-236, -212, 22, 0), Vector4(-190, -228, 27, 1),
	Vector4(-135, -230, 23, 3), Vector4(-80, -232, 28, 2), Vector4(-28, -226, 22, 0), Vector4(20, -220, 26, 1), Vector4(76, -182, 20, 0),
	Vector4(-272, 62, 14, 0), Vector4(-250, 100, 15, 1), Vector4(-60, 130, 14, 0), Vector4(62, 126, 14, 1),
]
## Gates: x, z, direction of the road in degrees, height.
const GATES: Array[Vector4] = [Vector4(-170, 126, 0, 15), Vector4(91, -113, 90, 14)]

## What to build; another town brings its own lists.
var lines: Array[PackedVector2Array] = [LucernePlan.NORTH_WALL, LucernePlan.SOUTH_WALL]
var towers: Array[Vector4] = TOWERS
var gates: Array[Vector4] = GATES
## The wooden walk of the watch runs on the side of this point.
var inner := Vector2(-100.0, -20.0)
var with_walk: bool = true
## No wall here: something else stands in its line.
var openings: Array[Vector2] = []

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _fine := MeshSketch.new()
var _cells: Dictionary[Vector2i, Array] = {}
var _body := StaticBody3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1408
	add_child(_body)
	for line: PackedVector2Array in lines:
		for i: int in line.size() - 1:
			_build_wall(line[i], line[i + 1])
	for tower: Vector4 in towers:
		_build_tower(Vector2(tower.x, tower.y), tower.z, int(tower.w))
	for gate: Vector4 in gates:
		_build_gate(Vector2(gate.x, gate.y), deg_to_rad(gate.z), gate.w)
	for cell: Array in _cells.values():
		RoofSolid.add(_body, cell[0])
		BuildingParts.add_mesh(self, cell[0])
		BuildingParts.add_fine(self, cell[1], fine_reach)


func _use_cell(at: Vector2) -> void:
	var key := Vector2i((at / cell_size).floor())
	if not _cells.has(key):
		_cells[key] = [MeshSketch.new(), MeshSketch.new()]
	_sketch = _cells[key][0]
	_fine = _cells[key][1]


func _near_gate(at: Vector2) -> bool:
	if openings.any(func(spot: Vector2) -> bool: return at.distance_to(spot) < 4.6):
		return true
	return gates.any(func(gate: Vector4) -> bool: return at.distance_to(Vector2(gate.x, gate.y)) < 4.6)


func _build_wall(from: Vector2, to: Vector2) -> void:
	const PIECE: float = 6.0
	var count: int = maxi(roundi(from.distance_to(to) / PIECE), 1)
	for i: int in count:
		var a: Vector2 = from.lerp(to, float(i) / count)
		var b: Vector2 = from.lerp(to, float(i + 1) / count)
		var middle: Vector2 = (a + b) * 0.5
		if _near_gate(middle):
			continue
		_use_cell(middle)
		var ground: float = minf(_shape.height_at(a.x, a.y), _shape.height_at(b.x, b.y))
		var top: float = _shape.height_at(middle.x, middle.y) + wall_height
		var long: float = a.distance_to(b)
		var turn := Basis(Vector3.UP, atan2(-(b - a).y, (b - a).x))
		var center := Vector3(middle.x, (ground - 2.0 + top) * 0.5, middle.y)
		_sketch.box(center, Vector3(long + 0.1, top - ground + 2.0, wall_width), TownParts.STONE, turn)
		BuildingParts.add_box(_body, center, Vector3(long + 0.1, top - ground + 2.0, wall_width), turn)
		if not with_walk:
			_sketch.box(Vector3(middle.x, top + 0.06, middle.y), Vector3(long + 0.1, 0.14, wall_width + 0.16), BuildingParts.shade(TownParts.STONE * 0.85, _rng, 0.1), turn)
			continue
		# Wooden walk for the watch on the side of the town.
		var walk: float = top - 1.25
		_sketch.box(Vector3(middle.x, walk, middle.y) + turn * Vector3(0, 0, _town_side(middle, turn) * (wall_width * 0.5 + 0.6)), Vector3(long + 0.05, 0.10, 1.2), BuildingParts.shade(BuildingParts.OLD_LOG, _rng), turn)
		for k: int in 2:
			var foot: Vector3 = Vector3(middle.x, walk, middle.y) + turn * Vector3((k - 0.5) * long * 0.5, 0, _town_side(middle, turn) * wall_width * 0.5)
			var out: Vector3 = turn.z * _town_side(middle, turn)
			_fine.stick(foot - Vector3.UP * 1.3, foot + out * 1.1, 0.08, 0.08, 4, BuildingParts.OLD_LOG)
			_fine.stick(foot + out * 1.12 - Vector3.UP * 0.1, foot + out * 1.12 + Vector3.UP * 1.05, 0.07, 0.06, 4, BuildingParts.OLD_LOG)
		_sketch.box(Vector3(middle.x, walk + 1.0, middle.y) + turn * Vector3(0, 0, _town_side(middle, turn) * (wall_width * 0.5 + 1.12)), Vector3(long + 0.05, 0.10, 0.09), BuildingParts.shade(BuildingParts.OLD_LOG, _rng), turn)
		# Battlements.
		for k: int in 3:
			_sketch.box(Vector3(middle.x, top + 0.45, middle.y) + turn * Vector3((k - 1) * long / 3.0, 0, -wall_width * 0.32), Vector3(long / 3.0 - 0.75, 0.95, 0.5), BuildingParts.shade(TownParts.STONE, _rng, 0.1), turn)


## 1 if the wall's own z points into the town, else -1.
func _town_side(at: Vector2, turn: Basis) -> float:
	var inwards: Vector2 = inner - at
	return signf(Vector2(turn.z.x, turn.z.z).dot(inwards))


func _build_tower(at: Vector2, high: float, roof: int) -> void:
	_use_cell(at)
	var foot: Vector3 = _shape.on_ground(at)
	var half: float = tower_size * 0.5
	var color: Color = TownParts.STONE if roof != 1 else TownParts.WHITE * Color(0.85, 0.85, 0.85, 1.0)
	var turn := Basis(Vector3.UP, 0.12 * sin(at.x))
	# On the slope the outer side goes much further down.
	_sketch.box(foot + Vector3.UP * (high * 0.5 - 4.0), Vector3(tower_size, high + 8.0, tower_size), color, turn)
	BuildingParts.add_box(_body, foot + Vector3.UP * (high * 0.5 - 4.0), Vector3(tower_size, high + 8.0, tower_size), turn)
	_corner_stones(foot, half, high, turn)
	for side: int in 4:
		var face: Basis = turn.rotated(Vector3.UP, side * PI * 0.5)
		for y: float in [high * 0.45, high * 0.70, high - 2.2]:
			_sketch.box(foot + Vector3.UP * y + face.z * half, Vector3(0.34, 1.15, 0.12), BuildingParts.DARK * 0.4, face)
	var top: Vector3 = foot + Vector3.UP * high
	var tile: Color = BuildingParts.shade(TownParts.TILE if roof % 2 == 0 else TownParts.OLD_TILE, _rng, 0.15)
	match roof:
		0:  # hip roof
			TownParts.spire(_sketch, top, half * 1.62, 5.5, 4, tile, turn.get_euler().y + PI * 0.25)
		1:  # steep spire
			TownParts.spire(_sketch, top, half * 1.55, 10.5, 4, tile, turn.get_euler().y + PI * 0.25)
		2:  # wooden watch room under a pointed roof
			_sketch.box(top + Vector3.UP * 1.3, Vector3(tower_size + 1.1, 2.6, tower_size + 1.1), BuildingParts.PLANK, turn)
			TownParts.spire(_sketch, top + Vector3.UP * 2.6, half * 1.9, 7.5, 4, tile, turn.get_euler().y + PI * 0.25)
		_:  # battlements
			for side: int in 4:
				var face: Basis = turn.rotated(Vector3.UP, side * PI * 0.5)
				for k: int in 4:
					_sketch.box(top + Vector3.UP * 0.6 + face * Vector3((k - 1.5) * 1.8, 0, half - 0.25), Vector3(1.05, 1.3, 0.5), TownParts.STONE, face)


func _corner_stones(foot: Vector3, half: float, high: float, turn: Basis) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for i: int in int(high / 0.62):
				var wide: bool = i % 2 == 0
				_fine.box(foot + turn * Vector3(x * (half - (0.38 if wide else 0.22)), 0.3 + i * 0.62, z * (half - (0.22 if wide else 0.38))),
						Vector3(0.9 if wide else 0.56, 0.58, 0.56 if wide else 0.9), BuildingParts.shade(TownParts.STONE * 1.25, _rng, 0.10), turn)


## Tower with a way through; the road runs along local z.
func _build_gate(at: Vector2, facing: float, high: float) -> void:
	const OPENING: float = 3.8
	const ARCH: float = 4.2
	_use_cell(at)
	var foot: Vector3 = _shape.on_ground(at)
	var turn := Basis(Vector3.UP, facing)
	var side_width: float = 2.4
	for side: float in [-1.0, 1.0]:
		var center: Vector3 = foot + turn * Vector3(side * (OPENING + side_width) * 0.5, ARCH * 0.5 - 1.0, 0)
		_sketch.box(center, Vector3(side_width, ARCH + 2.0, tower_size), TownParts.STONE, turn)
		BuildingParts.add_box(_body, center, Vector3(side_width, ARCH + 2.0, tower_size), turn)
		# Open door leaves, flat against the stone: nobody bumps into them.
		_sketch.box(foot + turn * Vector3(side * (OPENING * 0.5 - 0.02), 1.8, -tower_size * 0.5 + 1.2), Vector3(0.12, 3.6, 1.9), BuildingParts.PLANK * 0.7, turn)
	var upper: Vector3 = foot + Vector3.UP * (ARCH + (high - ARCH) * 0.5)
	_sketch.box(upper, Vector3(OPENING + side_width * 2.0, high - ARCH, tower_size), TownParts.WHITE, turn)
	BuildingParts.add_box(_body, upper, Vector3(OPENING + side_width * 2.0, high - ARCH, tower_size), turn)
	for end: float in [-1.0, 1.0]:
		for i: int in 9:
			var angle: float = PI * i / 8.0
			_sketch.box(foot + turn * Vector3(cos(angle) * OPENING * 0.5, ARCH - 1.5 + sin(angle) * 1.75, end * (tower_size * 0.5 + 0.02)), Vector3(0.5, 0.62, 0.28), BuildingParts.shade(TownParts.STONE * 1.2, _rng, 0.12), turn * Basis(Vector3.BACK, angle))
		var face: Basis = turn if end > 0.0 else turn.rotated(Vector3.UP, PI)
		for x: float in [-1.5, 1.5]:
			TownParts.pane(_sketch, foot + Vector3.UP * (high - 2.4) + face * Vector3(x, 0, tower_size * 0.5 + 0.03), Vector2(0.7, 1.1), face, 0.7)
	TownParts.spire(_sketch, foot + Vector3.UP * high, 6.6, 8.0, 4, TownParts.TILE, facing + PI * 0.25)
