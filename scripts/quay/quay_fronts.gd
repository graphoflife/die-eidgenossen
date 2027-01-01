extends Node3D
## The first row of houses and the quiet rows behind it. The hotels follow the
## spirit of the 19th century; no real front is copied and no name is written.

@export var cell: float = 160.0         ## metres; quiet houses of one cell share one mesh
## Quiet houses have windows up to here from the middle of the promenade.
@export var windows_within: float = 640.0

var _shape: QuayShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	_rng.seed = 1845
	add_child(_body)
	for front: Dictionary in QuayPlan.fronts():
		var house := FrontHouse.new(front)
		add_child(house)
		BuildingParts.add_box(_body, house.position + house.basis * Vector3(0, house.high * 0.5 - 1.5, 0), Vector3(front.size.x, house.high + 3.0, front.size.y), house.basis)
	_quiet_rows()


func _quiet_rows() -> void:
	var cells: Dictionary[Vector2i, MeshSketch] = {}
	for house: Dictionary in _shape.back_rows:
		var at: Vector2 = house.at
		var key := Vector2i((at / cell).floor())
		if not cells.has(key):
			cells[key] = MeshSketch.new()
		var middle := (Vector2(key) + Vector2(0.5, 0.5)) * cell
		var size: Vector2 = house.size
		var turn := Basis(Vector3.UP, house.facing)
		var outside: bool = maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF
		var ground: float = _shape.compute_height(at.x, at.y)
		var foot := Vector3(at.x - middle.x, ground, at.y - middle.y)
		var high: float = 1.0 + int(house.floors) * 3.1
		var part: MeshSketch = cells[key]
		part.box(foot + Vector3.UP * (high * 0.5 - 1.5), Vector3(size.x, high + 3.0, size.y), ModernParts.plaster(house.tint) * Color(0.92, 0.92, 0.92, 1.0), turn, MeshSketch.ALL_FACES - 12)
		_quiet_roof(part, foot, turn, size, high, ModernParts.TILES * Color(0.75 + 0.5 * fposmod(house.tint * 7.0, 1.0), 0.9, 0.9, 1.0))
		if at.length() < windows_within:
			_quiet_windows(part, foot, turn, size, int(house.floors))
		if not outside:
			BuildingParts.add_box(_body, Vector3(at.x, ground + high * 0.5 - 1.5, at.y), Vector3(size.x, high + 3.0, size.y), turn)
	for key: Vector2i in cells:
		var middle := (Vector2(key) + Vector2(0.5, 0.5)) * cell
		if maxf(absf(middle.x), absf(middle.y)) < TerrainShape.HALF + cell:
			RoofSolid.add(_body, cells[key], Transform3D(Basis.IDENTITY, Vector3(middle.x, 0, middle.y)), Transform3D.IDENTITY, false)
		ModernParts.add_mesh(self, cells[key], Vector3(middle.x, 0, middle.y))


func _quiet_roof(sketch: MeshSketch, foot: Vector3, turn: Basis, size: Vector2, high: float, color: Color) -> void:
	var out := Vector2(size.x * 0.5 + 0.5, size.y * 0.5 + 0.5)
	var low: Array[Vector3] = [Vector3(-out.x, high, out.y), Vector3(out.x, high, out.y), Vector3(out.x, high, -out.y), Vector3(-out.x, high, -out.y)]
	var ridge: Array[Vector3] = [Vector3(-out.x + out.y * 0.7, high + out.y * 0.85, 0), Vector3(out.x - out.y * 0.7, high + out.y * 0.85, 0)]
	for one: Array in [[low[0], ridge[0], ridge[1], low[1]], [low[2], ridge[1], ridge[0], low[3]], [low[1], ridge[1], ridge[1], low[2]], [low[3], ridge[0], ridge[0], low[0]]]:
		sketch.quad(foot + turn * (one[0] as Vector3), foot + turn * (one[1] as Vector3), foot + turn * ((one[2] as Vector3) + (Vector3(0.0, 0.0, -0.01) if one[1] == one[2] else Vector3.ZERO)), foot + turn * (one[3] as Vector3), color)


func _quiet_windows(sketch: MeshSketch, foot: Vector3, turn: Basis, size: Vector2, floors: int) -> void:
	for side: int in 4:
		var face: Basis = turn * Basis(Vector3.UP, side * PI * 0.5)
		var wide: float = size.x if side % 2 == 0 else size.y
		var out: float = (size.y if side % 2 == 0 else size.x) * 0.5
		var count: int = int(wide / 3.6)
		for level: int in floors:
			for i: int in count:
				ModernParts.pane(sketch, foot + face * Vector3((i - (count - 1) * 0.5) * wide / count, 2.2 + level * 3.1, out + 0.02), Vector2(1.1, 1.6), face, _rng.randf())
