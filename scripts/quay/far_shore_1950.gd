extends Node3D
## The other side of the outlet about 1950: the station of 1896 with its great
## dome, and the hall for art and congresses of 1933. Places from
## `far_shore` of the year in data/lucerne_quay.json; shapes only in their spirit.

@export var dome_top: float = 42.0      ## metres, as documented
@export var wing_height: float = 13.5
@export var hall_height: float = 12.0

var _body := StaticBody3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1896
	add_child(_body)
	for one: Array in QuayPlan.of_year(TerrainShape.place).far_shore:
		var sketch := MeshSketch.new()
		var foot := Vector3(one[1], QuayShape.QUAY, one[2])
		var turn := Basis(Vector3.UP, deg_to_rad(one[5]))
		var size := Vector2(one[3], one[4])
		if one[0] == "station":
			_station(sketch, turn, size)
		else:
			_congress(sketch, turn, size)
		var high: float = wing_height if one[0] == "station" else hall_height
		RoofSolid.add(_body, sketch, Transform3D(Basis.IDENTITY, foot))
		ModernParts.add_mesh(self, sketch, foot)
		BuildingParts.add_box(_body, foot + Vector3.UP * (high * 0.5 - 1.0), Vector3(size.x, high + 2.0, size.y), turn)


func _station(sketch: MeshSketch, turn: Basis, size: Vector2) -> void:
	var stone: Color = ModernParts.STONE * Color(1.65, 1.55, 1.38)
	sketch.box(turn * Vector3(0, wing_height * 0.5 - 0.5, 0), Vector3(size.x, wing_height + 1.0, size.y), stone, turn)
	sketch.box(turn * Vector3(0, wing_height, 0), Vector3(size.x + 1.2, 0.7, size.y + 1.2), stone * Color(1.12, 1.12, 1.12), turn)
	ModernParts.hipped(sketch, turn, wing_height + 0.3, size * 0.5, Vector2(size.x * 0.5 - 5.0, size.y * 0.5 - 9.0), 4.5, ModernParts.SLATE)
	var front: float = size.y * 0.5
	for level: int in 3:
		for i: int in 26:
			var x: float = (i - 12.5) * size.x / 26.5
			if absf(x) > 17.0:
				ModernParts.pane(sketch, turn * Vector3(x, 2.4 + level * 4.1, front + 0.03), Vector2(2.4, 2.9 if level < 2 else 1.9), turn, _rng.randf())
	# The hall in the middle with its great arch.
	sketch.box(turn * Vector3(0, 9.5, 1.5), Vector3(33.0, 20.0, size.y + 3.0), stone, turn)
	sketch.box(turn * Vector3(0, 19.6, 1.5), Vector3(34.4, 0.9, size.y + 4.4), stone * Color(1.12, 1.12, 1.12), turn)
	for k: int in 9:
		var x: float = (k - 4) * 1.75
		var tall: float = 8.0 + 6.0 * sqrt(1.0 - pow(x / 8.2, 2.0))
		ModernParts.pane(sketch, turn * Vector3(x, tall * 0.5, front + 3.06), Vector2(1.6, tall), turn, _rng.randf())
	for side: float in [-1.0, 1.0]:
		sketch.box(turn * Vector3(side * 12.2, 11.0, front + 3.2), Vector3(3.6, 21.5, 1.2), stone * Color(1.08, 1.08, 1.08), turn)
	# The dome of glass and iron, eight-sided.
	var rings: int = 7
	var foot: float = 20.0
	var high: float = dome_top - foot - 3.5
	for k: int in rings:
		var from: float = float(k) / rings
		var to: float = float(k + 1) / rings
		var low: float = 13.6 * sqrt(1.0 - from * from * 0.95)
		var top: float = 13.6 * sqrt(1.0 - to * to * 0.95)
		for i: int in 8:
			var a := Basis(Vector3.UP, TAU * (i + 0.5) / 8.0) * Vector3.BACK
			var b := Basis(Vector3.UP, TAU * (i + 1.5) / 8.0) * Vector3.BACK
			var up_low := Vector3.UP * (foot + from * high)
			var up_top := Vector3.UP * (foot + to * high)
			sketch.quad(turn * (a * low + up_low), turn * (a * top + up_top), turn * (b * top + up_top), turn * (b * low + up_low), Color(0.16, 0.24, 0.25, 0.3) if k > 0 and k < 5 else ModernParts.COPPER)
			sketch.stick(turn * (a * (low + 0.08) + up_low), turn * (a * (top + 0.08) + up_top), 0.30, 0.26, 5, ModernParts.COPPER)
	TownParts.prism(sketch, Vector3.UP * (dome_top - 3.8), 2.0, 2.4, 8, stone)
	TownParts.spire(sketch, Vector3.UP * (dome_top - 1.4), 2.4, 2.6, 8, ModernParts.COPPER)


## Smooth white walls, long bands of glass, a flat roof.
func _congress(sketch: MeshSketch, turn: Basis, size: Vector2) -> void:
	var white := Color(0.74, 0.72, 0.66, 1.0)
	sketch.box(turn * Vector3(0, hall_height * 0.5 - 0.5, 0), Vector3(size.x, hall_height + 1.0, size.y), white, turn)
	sketch.box(turn * Vector3(0, hall_height + 0.1, 1.0), Vector3(size.x + 2.0, 0.45, size.y + 4.0), white * Color(1.05, 1.05, 1.05), turn)
	sketch.box(turn * Vector3(size.x * 0.18, hall_height + 3.0, -size.y * 0.12), Vector3(size.x * 0.48, 6.4, size.y * 0.6), white, turn)
	for side: int in 4:
		var face: Basis = turn * Basis(Vector3.UP, side * PI * 0.5)
		var wide: float = size.x if side % 2 == 0 else size.y
		var out: float = (size.y if side % 2 == 0 else size.x) * 0.5
		var count: int = int(wide / 3.0)
		for i: int in count:
			for level: int in 2:
				ModernParts.pane(sketch, face * Vector3((i - (count - 1) * 0.5) * wide / count, 2.7 + level * 5.2, out + 0.03), Vector2(2.7, 3.6), face, _rng.randf())
	for i: int in 13:
		sketch.box(turn * Vector3((i - 6) * size.x / 12.6, hall_height * 0.5, size.y * 0.5 + 2.4), Vector3(0.5, hall_height, 0.5), white, turn)
