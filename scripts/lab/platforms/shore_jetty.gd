class_name ShoreJetty
extends Node3D
## Jetty of planks on posts at the shore of the platform, with a rowing boat
## that anybody may take.

const WIDE: float = 1.9
## So high above the water one walks.
const HIGH: float = 0.50
const PLANK: float = 0.24


func _init(shape: ShoreShape) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	var from: Vector2 = ShoreShape.JETTY_FROM
	var long: float = ShoreShape.JETTY_LONG
	var top: float = ShoreShape.LEVEL + HIGH
	for i: int in int(long / PLANK):
		sketch.box(Vector3(from.x - i * PLANK, top - 0.03, from.y), Vector3(0.215, 0.055, WIDE + rng.randf_range(-0.06, 0.06)), BuildingParts.shade(BuildingParts.PLANK, rng))
	for side: float in [-1.0, 1.0]:
		var z: float = from.y + side * WIDE * 0.42
		sketch.stick(Vector3(from.x, top - 0.13, z), Vector3(from.x - long, top - 0.13, z), 0.085, 0.075, 7, BuildingParts.OLD_LOG)
		for k: int in 5:
			var x: float = from.x - 1.4 - k * 2.8
			sketch.stick(Vector3(x, shape.height_at(x, z) - 0.3, z + side * 0.12), Vector3(x, top + (0.75 if k == 4 else 0.24), z + side * 0.12), 0.11, 0.09, 8, BuildingParts.OLD_LOG, true)
	BuildingParts.add_box(body, Vector3(from.x - long * 0.5, top - 0.15, from.y), Vector3(long, 0.3, WIDE))
	BuildingParts.add_mesh(self, sketch)
	var boat := RowingBoat.new()
	boat.position = Vector3(from.x - long * 0.72, ShoreShape.LEVEL, from.y - 2.1)
	boat.rotation.y = PI * 0.5
	add_child(boat)
