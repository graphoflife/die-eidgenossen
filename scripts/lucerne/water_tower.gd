class_name WaterTower
extends RefCounted
## The tower in the river beside the chapel bridge: treasury, prison and watch.


## Eight-sided, straight out of the water, with a pointed tile roof.
static func build(sketch: MeshSketch, body: StaticBody3D, at: Vector2, roof: float = 10.5) -> void:
	const RADIUS: float = 5.4
	const HIGH: float = 21.0
	var foot := Vector3(at.x, TerrainShape.shared().water_line() - 5.0, at.y)
	# Down into the bed of the lake, which is deeper than the walls are drawn.
	TownParts.prism(sketch, foot - Vector3.UP * 4.0, RADIUS + 1.0, 4.2, 8, TownParts.STONE * Color(0.7, 0.7, 0.7, 1.0), PI / 8.0)
	TownParts.prism(sketch, foot, RADIUS + 0.6, 6.4, 8, TownParts.STONE * Color(0.85, 0.85, 0.85, 1.0), PI / 8.0)
	TownParts.prism(sketch, foot + Vector3.UP * 6.0, RADIUS, HIGH, 8, TownParts.STONE, PI / 8.0)
	var top: Vector3 = foot + Vector3.UP * (6.0 + HIGH)
	sketch.grain = Vector3.UP
	TownParts.prism(sketch, top - Vector3.UP * 2.4, RADIUS + 0.5, 2.4, 8, BuildingParts.PLANK, PI / 8.0)
	sketch.grain = Vector3.ZERO
	for i: int in 24:
		# Arms under the wooden storey.
		var arm := Basis(Vector3.UP, TAU * (i + 0.5) / 24.0)
		sketch.box(top - Vector3.UP * 2.55 + arm.z * (RADIUS - 0.05), Vector3(0.24, 0.30, 1.1), TownParts.BEAM, arm)
		sketch.box(top - Vector3.UP * 3.0 + arm.z * (RADIUS - 0.12), Vector3(0.18, 0.95, 0.20), TownParts.BEAM, arm * Basis(Vector3.RIGHT, 0.6))
	TownParts.spire(sketch, top, RADIUS + 1.1, roof, 8, TownParts.TILE, PI / 8.0)
	sketch.box(top + Vector3.UP * (roof + 0.5), Vector3(0.12, 2.0, 0.12), BuildingParts.DARK)
	for i: int in 8:
		var face := Basis(Vector3.UP, TAU * i / 8.0 + PI / 4.0)
		var wall: float = RADIUS * cos(PI / 8.0)
		for y: float in [11.0, 17.0]:
			sketch.box(foot + Vector3.UP * (y + (i % 3)) + face.z * wall, Vector3(0.4, 1.3, 0.14), BuildingParts.DARK * 0.4, face)
		TownParts.pane(sketch, top - Vector3.UP * 1.1 + face.z * ((RADIUS + 0.5) * cos(PI / 8.0) + 0.03), Vector2(0.9, 0.9), face, 0.9)
	var shape := CollisionShape3D.new()
	var round_wall := CylinderShape3D.new()
	round_wall.radius = RADIUS + 0.3
	round_wall.height = HIGH + 8.0
	shape.shape = round_wall
	shape.position = foot + Vector3.UP * HIGH * 0.5
	body.add_child(shape)
