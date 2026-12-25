extends Node3D
## Wooden signpost at the end of a road. Leads to another place.

@export var leads_to: StringName = &"lucerne_1478"
@export var text: String = "Walk to Lucerne"
## Direction the arm points to, degrees.
@export var points_to: float = 0.0
## Moves to the nearest place so far from trodden ground, metres; negative = stays.
@export var beside_road: float = -1.0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	if beside_road >= 0.0:
		_step_aside()
	position.y = TerrainShape.shared().height_at(position.x, position.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var sketch := MeshSketch.new()
	var turn := Basis(Vector3.UP, deg_to_rad(points_to))
	sketch.stick(Vector3(0, -0.5, 0), Vector3(0.04, 2.5, 0), 0.10, 0.075, 7, BuildingParts.OLD_LOG)
	for i: int in 2:
		sketch.box(Vector3(0, 2.02 + i * 0.17, 0) + turn * Vector3(0, 0, -0.55), Vector3(0.06, 0.16, 1.35 - i * 0.12), BuildingParts.shade(BuildingParts.PLANK, rng), turn)
	# A stone heap holds the post.
	for i: int in 9:
		sketch.box(Vector3(sin(i * 0.7) * 0.28, 0.06, cos(i * 0.7) * 0.28), Vector3(0.24, 0.2, 0.2), BuildingParts.shade(BuildingParts.STONE, rng), Basis(Vector3.UP, i * 1.3))
	BuildingParts.add_mesh(self, sketch)
	var spot := Interactable.new()
	spot.text = text
	spot.radius = 3.2
	spot.used.connect(Journey.travel.bind(leads_to))
	add_child(spot)


## The nearest place at the edge of a road: seen from it, but in nobody's way.
func _step_aside() -> void:
	const FURTHEST: float = 24.0
	const STEP: float = 0.5
	var shape: TerrainShape = TerrainShape.shared()
	var from := Vector2(position.x, position.z)
	for ring: int in int(FURTHEST / STEP):
		for turn: int in maxi(ring * 6, 1):
			var at: Vector2 = from + Vector2.from_angle(TAU * turn / maxi(ring * 6, 1)) * ring * STEP
			if absf(shape.trodden_distance(at.x, at.y) - beside_road) < 0.35 and shape.building_distance(at.x, at.y) > 1.5:
				position = Vector3(at.x, position.y, at.y)
				return
