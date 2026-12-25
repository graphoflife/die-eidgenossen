class_name PlankBridge
extends Node3D
## Simple bridge for carts or people: trunks from bank to bank, planks across,
## a rail on both sides, piles in the water if it is long. No roof.

## Ends on the banks, x and z.
@export var from := Vector2.ZERO
@export var to := Vector2.ZERO
@export var width: float = 3.0
## How much higher the middle lies than the banks.
@export var arch: float = 0.55
@export var pile_from: float = 9.0    ## metres; shorter ones need no piles

const PLANK_WIDTH: float = 0.30
const PART: float = 1.4
const THICK: float = 0.075
const RAIL: float = 0.95

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _ends: Array[Vector3] = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = int(from.x * 7.0 + from.y)
	_ends = [_shape.on_ground(from, 0.05), _shape.on_ground(to, 0.05)]
	var long: float = _ends[0].distance_to(_ends[1])
	var body := StaticBody3D.new()
	add_child(body)
	var planks: int = roundi(long / PLANK_WIDTH)
	for i: int in planks:
		var at: Vector3 = _deck((i + 0.5) / planks)
		var turn: Basis = _turn((i + 0.5) / planks) * Basis(Vector3.UP, _rng.randf_range(-0.025, 0.025))
		_sketch.box(at - turn.y * THICK * 0.5, Vector3(width * _rng.randf_range(0.97, 1.05), THICK, PLANK_WIDTH - 0.02), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.3), turn)
	var parts: int = maxi(roundi(long / PART), 3)
	for i: int in parts:
		var a: Vector3 = _deck(float(i) / parts)
		var b: Vector3 = _deck(float(i + 1) / parts)
		var turn: Basis = _turn((i + 0.5) / parts)
		BuildingParts.add_box(body, (a + b) * 0.5 - turn.y * 0.15, Vector3(width, 0.30, a.distance_to(b) + 0.06), turn)
		for side: float in [-1.0, 1.0]:
			var beside: Vector3 = turn.x * side * (width * 0.5 - 0.12)
			_sketch.stick(a + beside - turn.y * 0.24, b + beside - turn.y * 0.24, 0.17, 0.17, 7, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
			_sketch.stick(a + beside + Vector3.UP * RAIL, b + beside + Vector3.UP * RAIL, 0.055, 0.052, 5, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
			BuildingParts.add_box(body, (a + b) * 0.5 + beside + Vector3.UP * RAIL * 0.5, Vector3(0.12, RAIL, a.distance_to(b) + 0.06), turn)
			_sketch.stick(a + beside - Vector3.UP * 0.35, a + beside + Vector3.UP * (RAIL + 0.08), 0.07, 0.062, 6, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
			if i > 0 and long > pile_from and i % 3 == 0:
				_sketch.stick(a + beside * 0.86 - Vector3.UP * 3.4, a + beside * 0.86 - Vector3.UP * 0.2, 0.17, 0.15, 7, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
	BuildingParts.add_mesh(self, _sketch)


func _deck(t: float) -> Vector3:
	return _ends[0].lerp(_ends[1], t) + Vector3.UP * sin(t * PI) * arch


func _turn(t: float) -> Basis:
	return Basis.looking_at(_deck(minf(t + 0.02, 1.0)) - _deck(maxf(t - 0.02, 0.0)))
