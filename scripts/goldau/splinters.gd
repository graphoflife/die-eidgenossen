extends Node3D
## Broken wood in the mud: split boughs, laths and shingles of roofs, bark.
## Lies in drifts, as the slide has left it. One MultiMesh per shape and cell.

@export var tries: int = 26000
## So many pieces lie together, within `heap_wide` metres.
@export var in_a_heap: Vector2i = Vector2i(2, 9)
@export var heap_wide: float = 1.5
@export var cell_size: float = 64.0
@export var reach: float = 62.0
## Only where this noise is high does wood lie, so there are drifts.
@export var drift_from: float = 0.05

const SPREAD: float = 500.0
const PALE := Color(0.400, 0.275, 0.150, 0.0)
const GREY := Color(0.190, 0.165, 0.135, 0.0)
const BARK := Color(0.085, 0.058, 0.040, 0.0)

var _shape: GoldauAfterShape = TerrainShape.shared()
var _places: Dictionary[Vector3i, Array] = {}


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1807
	var meshes: Array[ArrayMesh] = [_split_bough(rng), _lath(rng), _shingles(rng), _brush(rng)]
	var drifts := FastNoiseLite.new()
	drifts.seed = 9
	drifts.frequency = 0.045
	for i: int in tries:
		var at := Vector2(rng.randf_range(-SPREAD, SPREAD), rng.randf_range(-SPREAD, SPREAD))
		var noise: float = drifts.get_noise_2d(at.x, at.y)
		if noise < drift_from + rng.randf() * 0.35 or _shape.bare_at(at.x, at.y) < 0.7 or _shape.trodden_distance(at.x, at.y) < 1.2 \
				or _shape.is_wet(at.x, at.y, 0.1) or at.distance_to(GoldauAfterPlan.CROSS) < 8.0 or _shape.building_distance(at.x, at.y) < 0.8:
			continue
		for k: int in rng.randi_range(in_a_heap.x, in_a_heap.y):
			_lay(at + Vector2(rng.randfn(0.0, heap_wide * 0.5), rng.randfn(0.0, heap_wide * 0.5)), meshes.size(), rng)
	for key: Vector3i in _places:
		var origin: Vector3 = _shape.on_ground((Vector2(key.x, key.y) + Vector2.ONE * 0.5) * cell_size)
		var customs: Array[Color] = []
		customs.resize(_places[key].size())
		var instance: MultiMeshInstance3D = Planting.make(meshes[key.z], _places[key], customs, origin, BuildingParts.material())
		instance.visibility_range_end = reach
		add_child(instance)
	_places.clear()


func _lay(at: Vector2, shapes: int, rng: RandomNumberGenerator) -> void:
	var up: Vector3 = _shape.normal_at(at.x, at.y)
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	ahead = (ahead - up * ahead.dot(up)).normalized()
	var turn := Basis(up.cross(ahead), up, ahead) * Basis(Vector3.RIGHT, rng.randfn(0.0, 0.16)) * Basis(Vector3.BACK, rng.randfn(0.0, 0.25))
	var place := Transform3D(turn.scaled_local(Vector3.ONE * rng.randf_range(0.6, 1.5)), _shape.on_ground(at, 0.015))
	var key := Vector3i(floori(at.x / cell_size), floori(at.y / cell_size), rng.randi() % shapes)
	(_places.get_or_add(key, [] as Array[Transform3D]) as Array[Transform3D]).append(place)


## A bough torn open: bark on one side, long pale fibres at the end.
func _split_bough(rng: RandomNumberGenerator) -> ArrayMesh:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, 0.03, -0.55), Vector3(0.03, 0.05, 0.25), 0.055, 0.045, 6, BARK)
	for i: int in 6:
		var side := Vector3(rng.randf_range(-0.04, 0.04), 0.04 + rng.randf_range(-0.02, 0.03), 0.18)
		sketch.stick(side, side + Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(0.0, 0.10), rng.randf_range(0.18, 0.42)), 0.017, 0.002, 4, BuildingParts.shade(PALE, rng))
	return sketch.commit()


func _lath(rng: RandomNumberGenerator) -> ArrayMesh:
	var sketch := MeshSketch.new()
	sketch.box(Vector3(0, 0.02, 0), Vector3(0.11, 0.028, 1.15), BuildingParts.shade(GREY, rng))
	for i: int in 3:
		sketch.stick(Vector3(-0.035 + i * 0.035, 0.02, 0.55), Vector3(-0.04 + i * 0.04, 0.03, 0.62 + rng.randf() * 0.16), 0.014, 0.002, 4, PALE)
	return sketch.commit()


func _shingles(rng: RandomNumberGenerator) -> ArrayMesh:
	var sketch := MeshSketch.new()
	for i: int in 4:
		sketch.box(Vector3(rng.randf_range(-0.28, 0.28), 0.015 + i * 0.012, rng.randf_range(-0.25, 0.25)), Vector3(0.14, 0.012, 0.44), BuildingParts.shade(BuildingParts.SHINGLE, rng, 0.4), Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, 0.04)))
	return sketch.commit()


## Twigs of a crown that was ground up.
func _brush(rng: RandomNumberGenerator) -> ArrayMesh:
	var sketch := MeshSketch.new()
	for i: int in 9:
		var from := Vector3(rng.randf_range(-0.25, 0.25), 0.02, rng.randf_range(-0.35, 0.1))
		sketch.stick(from, from + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.03, 0.22), rng.randf_range(0.2, 0.6)), 0.012, 0.003, 4, BuildingParts.shade(BARK if i % 3 else GREY, rng))
	return sketch.commit()
