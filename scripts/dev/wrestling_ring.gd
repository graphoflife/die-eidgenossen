class_name WrestlingRing
extends Node3D
## A round of wood shavings in the meadow, benches of split logs around it.

const MIDDLE := Vector2(-27.0, 86.0)
const RADIUS: float = 4.2

## Where it lies, x and z in the world.
var place: Vector2 = MIDDLE
## Turns the half round of benches, radians: 0 = towards z+.
var benches_turn: float = 0.0

var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	# All points are those of the world, wherever its parent stands.
	top_level = true
	global_transform = Transform3D.IDENTITY
	_spread_shavings()
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	for i: int in 5:
		var turn: float = PI * (0.12 + 0.19 * i) + benches_turn
		var out := Vector2(cos(turn), sin(turn))
		var along := Vector2(-out.y, out.x) * 1.15
		var seat: Vector2 = place + out * (RADIUS + 1.5)
		var a: Vector3 = _shape.on_ground(seat - along, 0.40)
		var b: Vector3 = _shape.on_ground(seat + along, 0.40)
		sketch.cut_log(a, b, 0.17, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 9)
		for foot: Vector3 in [a.lerp(b, 0.18), a.lerp(b, 0.82)]:
			sketch.cut_log(foot - Vector3.UP * 0.48, foot - Vector3.UP * 0.10, 0.13, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 8)
		BuildingParts.add_box(body, (a + b) * 0.5 - Vector3.UP * 0.12, Vector3(a.distance_to(b), 0.56, 0.32), Basis(Vector3.UP, -atan2(along.y, along.x)))
	BuildingParts.add_mesh(self, sketch)


func middle() -> Vector3:
	return _shape.on_ground(place)


## A thin heap with an uneven edge and thousands of curls on it.
func _spread_shavings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var around: int = 40
	for ring: int in 7:
		var points := PackedVector3Array()
		for i: int in around + 1:
			var turn: float = TAU * (i % around) / around
			var far: float = RADIUS * ring / 6.0 * (1.0 + 0.05 * sin(turn * 5.0 + 1.0) + 0.03 * sin(turn * 11.0))
			var at: Vector2 = place + Vector2(cos(turn), sin(turn)) * far
			points.append(_shape.on_ground(at, 0.05 * (1.0 - pow(ring / 6.0, 6.0)) - 0.02 * float(ring == 6) + 0.012 * sin(at.x * 3.1) * sin(at.y * 2.7)))
		rings.append(points)
	for ring: int in 6:
		for i: int in around:
			for p: Vector3 in [rings[ring][i], rings[ring + 1][i], rings[ring + 1][i + 1], rings[ring][i], rings[ring + 1][i + 1], rings[ring][i + 1]]:
				lines.add_vertex(p)
	lines.generate_normals()
	var heap := MeshInstance3D.new()
	heap.mesh = lines.commit()
	heap.material_override = PlainPaint.paint(Color(0.59, 0.49, 0.35), 0.95, 0.1)
	add_child(heap)
	var curls := MultiMesh.new()
	curls.transform_format = MultiMesh.TRANSFORM_3D
	curls.use_colors = true
	var curl := BoxMesh.new()
	curl.size = Vector3(0.085, 0.010, 0.030)
	curls.mesh = curl
	curls.instance_count = 2600
	for i: int in curls.instance_count:
		var at: Vector2 = place + Vector2.RIGHT.rotated(rng.randf() * TAU) * RADIUS * 1.12 * sqrt(rng.randf())
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))).scaled(Vector3.ONE * rng.randf_range(0.5, 1.4))
		curls.set_instance_transform(i, Transform3D(turn, _shape.on_ground(at, 0.045 if at.distance_to(place) < RADIUS * 0.95 else 0.015)))
		curls.set_instance_color(i, Color.WHITE.lerp(Color(0.62, 0.50, 0.38), rng.randf()))
	var litter := MultiMeshInstance3D.new()
	litter.multimesh = curls
	litter.material_override = PlainPaint.paint(Color(0.78, 0.66, 0.48), 0.9, 0.1)
	litter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	litter.visibility_range_end = 45.0
	add_child(litter)
