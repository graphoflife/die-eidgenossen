class_name SummitMarks
extends Node3D
## What people left on the mountain: the herders' hut on the saddle, stone men
## beside the path, a log to sit on and a cold fire at the top.

@export var stone_man_gap: float = 46.0

var _shape: TrueShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1387
	add_child(_body)
	var hut := Shelter.new()
	hut.name = "Shelter"
	hut.position = _shape.on_ground(_shape.hut)
	hut.rotation_degrees.y = _shape.hut_turn_deg
	add_child(hut)
	var line: PackedVector2Array = _shape.ways[0].line
	var every: int = int(stone_man_gap / GradedWay.STEP)
	for i: int in range(every, line.size() - 6, every):
		var along: Vector2 = (line[i + 1] - line[i - 1]).normalized()
		stone_man(_sketch, _body, _shape.on_ground(line[i] + along.orthogonal() * (2.1 if i % 2 else -2.1), -0.08), _rng.randf_range(0.55, 0.95), _rng)
	_resting_place()
	BuildingParts.add_mesh(self, _sketch)


## Flat stones, the larger ones below.
static func stone_man(sketch: MeshSketch, body: StaticBody3D, foot: Vector3, high: float, rng: RandomNumberGenerator) -> void:
	var up: float = 0.0
	while up < high:
		var share: float = 1.0 - up / high
		var size := Vector3(lerpf(0.16, 0.52, share), rng.randf_range(0.07, 0.13), lerpf(0.14, 0.42, share))
		sketch.box(foot + Vector3(rng.randf_range(-0.03, 0.03), up + size.y * 0.5, rng.randf_range(-0.03, 0.03)), size,
				BuildingParts.shade(BuildingParts.STONE, rng, 0.3), Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, rng.randf_range(-0.05, 0.05))))
		up += size.y * 0.93
	BuildingParts.add_box(body, foot + Vector3.UP * high * 0.5, Vector3(0.45, high, 0.4))


func _resting_place() -> void:
	var middle: Vector3 = _shape.on_ground(_shape.lookout + Vector2(-2.6, -0.4))
	_sketch.cut_log(middle + Vector3(-0.9, 0.17, 0.5), middle + Vector3(0.9, 0.18, 0.3), 0.19, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
	BuildingParts.add_box(_body, middle + Vector3(0, 0.18, 0.4), Vector3(1.8, 0.36, 0.36))
	var fire: Vector3 = middle + Vector3(0.2, 0.0, -0.9)
	var cold := CampFire.new()
	cold.ring = false
	cold.wood = 5
	cold.wood_at = Vector3(-1.0, 0, 0.5)
	cold.position = fire
	add_child(cold)
	# One sits with the fire in front and the abyss behind it.
	add_child(RestSeat.new(middle + Vector3(0, 0, 0.4), Vector3.FORWARD, 1.8, 0.365, cold))
	for i: int in 9:
		var turn: float = i * TAU / 9.0
		_sketch.box(fire + Vector3(cos(turn) * 0.36, 0.05, sin(turn) * 0.36), Vector3(0.17, 0.15, 0.14) * _rng.randf_range(0.8, 1.2), BuildingParts.shade(BuildingParts.STONE, _rng, 0.3), Basis(Vector3.UP, turn))
	for i: int in 6:
		var turn: float = _rng.randf() * TAU
		_sketch.stick(fire + Vector3(cos(turn), 0.12, sin(turn)) * 0.24, fire + Vector3(-cos(turn) * 0.1, 0.07, -sin(turn) * 0.1), 0.026, 0.020, 6, Color(0.022, 0.020, 0.019, 0.0))
