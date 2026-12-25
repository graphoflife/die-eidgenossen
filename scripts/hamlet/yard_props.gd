class_name YardProps
extends Node3D
## Fences, gardens, the wooden water trough and what people left outside.

const POST_GAP: float = 2.2
const RAIL_HEIGHTS: Array[float] = [0.42, 0.85]

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _green := MeshSketch.new()
var _body := StaticBody3D.new()
var _shape: TerrainShape = TerrainShape.shared()
var _plan: HamletPlan = HamletPlan.current()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 9
	add_child(_body)
	for fence: PackedVector2Array in _plan.fences:
		for i: int in fence.size() - 1:
			_build_fence(fence[i], fence[i + 1])
	for gate: Vector4 in _plan.gates:
		_build_gate(Vector2(gate.x, gate.y), Vector2(gate.z, gate.w))
	for rail: Vector4 in _plan.tying_rails:
		_build_tying_rail(Vector2(rail.x, rail.y), Vector2(rail.z, rail.w))
	for at: Vector2 in [_plan.trough] + _plan.more_troughs:
		if at != Vector2.INF:
			_build_trough(at)
	for cart: Vector3 in _plan.carts:
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(cart.z)), _on_ground(Vector2(cart.x, cart.y)))
		StreetProps.handcart(_sketch, place, _rng)
		BuildingParts.add_box(_body, place.origin + Vector3.UP * 0.5, Vector3(1.1, 1.2, 1.5), place.basis)
	for at: Vector2 in _plan.hay:
		StreetProps.hay(_sketch, Transform3D(Basis.IDENTITY, _on_ground(at)), _rng, 1.1)
		BuildingParts.add_box(_body, _on_ground(at, 0.7), Vector3(1.6, 1.6, 1.6))
	for line: Vector4 in _plan.washing:
		_hang_washing(Vector2(line.x, line.y), Vector2(line.z, line.w))
	for garden: Dictionary in _plan.gardens:
		KitchenGarden.new().draw(_sketch, _green, garden, _rng)
		BuildingParts.add_box(_body, _on_ground(garden.at, 0.4), Vector3(garden.size.x, 1.0, garden.size.y), Basis(Vector3.UP, deg_to_rad(garden.facing)))
	BuildingParts.add_mesh(self, _sketch)
	if not _plan.gardens.is_empty():
		add_child(BuildingParts.leaf_instance(_green.commit(), Vector3.ZERO, 0.0))


func _hang_washing(from: Vector2, to: Vector2) -> void:
	var ends: Array[Vector3] = [_on_ground(from), _on_ground(to)]
	for foot: Vector3 in ends:
		_sketch.stick(foot + Vector3.DOWN * 0.4, foot + Vector3.UP * 2.0, 0.06, 0.045, 6, BuildingParts.OLD_LOG)
	_sketch.begin_house(minf(ends[0].y, ends[1].y), 0.0)
	StreetProps.washing(_sketch, ends[0] + Vector3.UP * 1.9, ends[1] + Vector3.UP * 1.9, _rng)


func _on_ground(at: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(at.x, _shape.height_at(at.x, at.y) + up, at.y)


func _build_fence(from: Vector2, to: Vector2) -> void:
	var count: int = maxi(roundi(from.distance_to(to) / POST_GAP), 1)
	for i: int in count + 1:
		var at: Vector3 = _on_ground(from.lerp(to, float(i) / count))
		var lean := Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08))
		_sketch.stick(at + Vector3.DOWN * 0.4, at + lean + Vector3.UP * _rng.randf_range(1.0, 1.25), 0.07, 0.05, 5, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
		if i == count:
			break
		var next: Vector3 = _on_ground(from.lerp(to, float(i + 1) / count))
		var along: Vector3 = (next - at).normalized() * 0.2
		for high: float in RAIL_HEIGHTS:
			_sketch.stick(at - along + Vector3.UP * (high + _rng.randf_range(-0.07, 0.07)), next + along + Vector3.UP * (high + _rng.randf_range(-0.07, 0.07)),
					0.055, 0.04, 5, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
		BuildingParts.add_box(_body, (at + next) * 0.5 + Vector3.UP * 0.5, Vector3(0.14, 1.1, at.distance_to(next)), Basis.looking_at(next - at))


## A gate of poles that stands open beside the road.
func _build_gate(hinge: Vector2, other: Vector2) -> void:
	for at: Vector2 in [hinge, other]:
		var foot: Vector3 = _on_ground(at)
		_sketch.stick(foot + Vector3.DOWN * 0.5, foot + Vector3(0.03, 1.55, 0.02), 0.12, 0.10, 7, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
		BuildingParts.add_box(_body, foot + Vector3.UP * 0.7, Vector3(0.24, 1.6, 0.24))
	var wide: Vector2 = (other - hinge) * 0.94
	var end: Vector2 = hinge + wide.rotated(deg_to_rad(104.0))
	var a: Vector3 = _on_ground(hinge, 0.08)
	var b: Vector3 = _on_ground(end, 0.08)
	b.y = maxf(b.y, a.y)
	for high: float in [0.25, 0.55, 0.85, 1.12]:
		_sketch.stick(a + Vector3.UP * high, b + Vector3.UP * (high - 0.03), 0.045, 0.04, 6, BuildingParts.shade(BuildingParts.PLANK, _rng))
	for part: float in [0.04, 0.97]:
		var foot: Vector3 = a.lerp(b, part)
		_sketch.stick(foot + Vector3.UP * 0.15, foot + Vector3.UP * 1.25, 0.05, 0.05, 6, BuildingParts.OLD_LOG)
	_sketch.stick(a + Vector3.UP * 0.25, b + Vector3.UP * 1.08, 0.035, 0.035, 5, BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, (a + b) * 0.5 + Vector3.UP * 0.65, Vector3(0.14, 1.2, a.distance_to(b)), Basis.looking_at(b - a))


## Two posts and a bar worn smooth, with ends of rope.
func _build_tying_rail(from: Vector2, to: Vector2) -> void:
	var a: Vector3 = _on_ground(from)
	var b: Vector3 = _on_ground(to)
	for part: float in [0.0, 0.5, 1.0]:
		var foot: Vector3 = a.lerp(b, part)
		_sketch.stick(foot + Vector3.DOWN * 0.5, foot + Vector3.UP * 1.12, 0.085, 0.075, 7, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
	_sketch.stick(a + (a - b).normalized() * 0.3 + Vector3.UP * 1.08, b + (b - a).normalized() * 0.3 + Vector3.UP * 1.10, 0.06, 0.055, 8, BuildingParts.shade(BuildingParts.LOG, _rng))
	for part: float in [0.22, 0.71]:
		var knot: Vector3 = a.lerp(b, part) + Vector3.UP * 1.08
		_sketch.stick(knot + Vector3.UP * 0.075, knot + Vector3(0.07, -0.52, 0.03), 0.014, 0.012, 5, Color(0.30, 0.23, 0.13, 0.0))
	BuildingParts.add_box(_body, (a + b) * 0.5 + Vector3.UP * 0.6, Vector3(0.2, 1.2, a.distance_to(b)), Basis.looking_at(b - a))


## Hollowed trunk, fed by a wooden pipe.
func _build_trough(at: Vector2) -> void:
	var foot: Vector3 = _on_ground(at)
	var wood: Color = BuildingParts.OLD_LOG
	_sketch.box(foot + Vector3(0, 0.3, 0), Vector3(0.7, 0.12, 2.6), wood)
	for side: float in [-1.0, 1.0]:
		_sketch.box(foot + Vector3(side * 0.33, 0.45, 0), Vector3(0.1, 0.4, 2.6), BuildingParts.shade(wood, _rng))
		_sketch.box(foot + Vector3(0, 0.45, side * 1.27), Vector3(0.7, 0.4, 0.1), BuildingParts.shade(wood, _rng))
		_sketch.box(foot + Vector3(0, 0.05, side * 0.9), Vector3(0.75, 0.4, 0.25), BuildingParts.STONE)
	_sketch.box(foot + Vector3(0, 0.55, 0), Vector3(0.58, 0.02, 2.45), Color(0.02, 0.035, 0.035, 0.0))
	_sketch.stick(foot + Vector3(0, -0.4, -1.6), foot + Vector3(0, 1.35, -1.6), 0.12, 0.10, 7, BuildingParts.LOG)
	_sketch.stick(foot + Vector3(0, 1.1, -1.65), foot + Vector3(0, 0.98, -0.9), 0.05, 0.045, 6, wood)
	_sketch.stick(foot + Vector3(0, 0.97, -0.9), foot + Vector3(0, 0.55, -0.82), 0.018, 0.025, 5, Color(0.28, 0.33, 0.35, 0.0))
	BuildingParts.add_box(_body, foot + Vector3(0, 0.35, -0.15), Vector3(0.8, 0.75, 3.0))
