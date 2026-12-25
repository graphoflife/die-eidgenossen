class_name KitInnThings
extends Node3D
## What makes the room of an inn lived in: a counter, hams and herbs under the
## beams, barrels, a cat by the fire. Origin: middle of the floor, +z is the door side.

const HAM := Color(0.060, 0.029, 0.017, 0.35)
const HERB := Color(0.080, 0.105, 0.040, 0.0)
const DRY := Color(0.185, 0.140, 0.060, 0.0)
const ROPE := Color(0.30, 0.23, 0.13, 0.0)
const JUGS: Array[Color] = [Color(0.082, 0.042, 0.024, 0.35), Color(0.036, 0.055, 0.028, 0.35)]
const COUNTER_LONG: float = 2.3
const COUNTER_HIGH: float = 1.0

const CAT_CURL: float = 6.6

var room := Vector3(9.2, 2.5, 8.0)

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 47
	_counter(Vector3(room.x * 0.5 - 1.45, 0, 1.3))
	_barrels(Vector3(room.x * 0.5 - 1.40, 0, 1.3 + COUNTER_LONG * 0.5 + 0.45))
	for i: int in 5:
		_ham(Vector3(room.x * 0.5 - 1.6 + _rng.randf_range(-0.25, 0.25), 0, 0.25 + i * 0.42))
	for i: int in 9:
		_herbs(Vector3(-room.x * 0.5 + 1.0 + i * 0.42, 0, -0.75 + _rng.randf_range(-0.1, 0.1)))
	_cat(Vector3(room.x * 0.5 - 2.75, 0, -room.z * 0.5 + 1.75))
	BuildingParts.add_mesh(self, _sketch)


func _counter(at: Vector3) -> void:
	for i: int in 9:
		_sketch.box(at + Vector3(-0.27, COUNTER_HIGH * 0.5, ((i + 0.5) / 9.0 - 0.5) * COUNTER_LONG), Vector3(0.05, COUNTER_HIGH, COUNTER_LONG / 9.0 - 0.01), BuildingParts.shade(BuildingParts.PLANK * 0.7, _rng))
	for i: int in 2:
		_sketch.box(at + Vector3(-0.20 + i * 0.33, COUNTER_HIGH + 0.03, 0), Vector3(0.32, 0.07, COUNTER_LONG + 0.16), BuildingParts.shade(BuildingParts.PLANK, _rng))
	var body := StaticBody3D.new()
	BuildingParts.add_box(body, at + Vector3(-0.03, COUNTER_HIGH * 0.5, 0), Vector3(0.66, COUNTER_HIGH, COUNTER_LONG + 0.1))
	add_child(body)
	var top: float = COUNTER_HIGH + 0.065
	for i: int in 4:
		Turned.jug(_sketch, at + Vector3(_rng.randf_range(-0.2, 0.15), top, -0.95 + i * 0.28), JUGS[i % 2], _rng.randf() * TAU)
	var cheese: Vector3 = at + Vector3(-0.05, top, 0.35)
	_sketch.cut_log(cheese, cheese + Vector3.UP * 0.12, 0.17, ShopGoods.CHEESE, ShopGoods.CHEESE * 1.15, 11)
	_sketch.box(at + Vector3(-0.08, top + 0.01, 0.8), Vector3(0.30, 0.025, 0.42), BuildingParts.shade(BuildingParts.CUT_WOOD * 0.7, _rng), Basis(Vector3.UP, 0.3))
	Turned.draw(_sketch, Transform3D(Basis.IDENTITY, at + Vector3(-0.08, top + 0.065, 0.8)), Turned.LOAF, Color(0.120, 0.062, 0.024, 0.35))
	_sketch.box(at + Vector3(0.14, top + 0.012, 0.75), Vector3(0.24, 0.02, 0.34), Color(0.62, 0.56, 0.44, 0.35), Basis(Vector3.UP, -0.4))


func _ham(at: Vector3) -> void:
	var top: Vector3 = at + Vector3(0, room.y - 0.17, 0)
	_sketch.stick(top, top + Vector3.DOWN * 0.15, 0.006, 0.006, 4, ROPE)
	var turn := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.12)
	Turned.draw(_sketch, Transform3D(turn.scaled(Vector3(1.0, 1.0, 0.72) * _rng.randf_range(0.85, 1.1)), top + Vector3.DOWN * 0.14), Turned.HAM, BuildingParts.shade(HAM, _rng, 0.15))


func _herbs(at: Vector3) -> void:
	var top: Vector3 = at + Vector3(0, room.y - 0.16, 0)
	_sketch.stick(top, top + Vector3.DOWN * 0.09, 0.006, 0.006, 3, ROPE)
	var tone: Color = HERB if _rng.randf() < 0.6 else DRY
	var tied: Vector3 = top + Vector3.DOWN * 0.13
	_sketch.stick(top + Vector3.DOWN * 0.08, tied, 0.022, 0.014, 6, tone * Color(0.7, 0.7, 0.7, 1.0))
	for i: int in 26:
		# Stalks that hang close together, each with a few leaves.
		var out := Vector3(_rng.randfn(0.0, 0.05), -_rng.randf_range(0.16, 0.33), _rng.randfn(0.0, 0.05))
		_sketch.stick(tied, tied + out, 0.003, 0.002, 3, BuildingParts.shade(tone * Color(0.8, 0.8, 0.8, 1.0), _rng, 0.2))
		for k: int in 3:
			var on: Vector3 = tied + out * (0.45 + k * 0.27)
			_sketch.stick(on, on + Vector3(_rng.randf_range(-0.035, 0.035), -0.035, _rng.randf_range(-0.035, 0.035)), 0.012, 0.001, 3, BuildingParts.shade(tone, _rng, 0.35))


## A cat of the wild life, asleep and rolled up.
func _cat(at: Vector3) -> void:
	var cat := OneAnimal.new(&"cat_tabby")
	cat.position = at
	cat.rotation.y = -0.9
	cat.animal.sink = cat.measure(&"belly", 0.14)
	cat.animal.nod = 0.45
	cat.curl = CAT_CURL
	add_child(cat)


func _barrels(at: Vector3) -> void:
	var body := StaticBody3D.new()
	for spot: Vector2 in [Vector2(0.05, 0.0), Vector2(-0.12, 0.70), Vector2(0.58, 0.42)]:
		var foot: Vector3 = at + Vector3(spot.x, 0, spot.y)
		StreetProps.barrel(_sketch, Transform3D(Basis.IDENTITY, foot), _rng, 0.92)
		BuildingParts.add_box(body, foot + Vector3.UP * 0.42, Vector3(0.5, 0.84, 0.5))
	add_child(body)
