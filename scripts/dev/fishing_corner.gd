class_name FishingCorner
extends Node3D
## Station of the test world: a strong little pier into deep water, also a high
## edge for swimmers.

const JETTY := Vector2(60.0, 15.5)
const JETTY_LONG: float = 7.0

var station: Station


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	station = Station.new(TerrainShape.shared().on_ground(Vector2(56.5, 19.5)), 0.0, "Fishing", "Take the rod")
	add_child(station)
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	var top: float = DevShape.POND_LEVEL + 0.42
	for i: int in int(JETTY_LONG / 0.24):
		sketch.box(Vector3(JETTY.x, top - 0.03, JETTY.y + 1.2 - i * 0.24), Vector3(1.9 + rng.randf_range(-0.06, 0.06), 0.055, 0.215), BuildingParts.shade(BuildingParts.PLANK, rng))
	for side: float in [-0.85, 0.85]:
		for k: int in 4:
			sketch.stick(Vector3(JETTY.x + side, top - 4.0, JETTY.y + 0.8 - k * 2.0), Vector3(JETTY.x + side, top + 0.32, JETTY.y + 0.8 - k * 2.0), 0.10, 0.085, 7, BuildingParts.OLD_LOG)
	BuildingParts.add_box(body, Vector3(JETTY.x, top - 0.15, JETTY.y + 1.3 - JETTY_LONG * 0.5), Vector3(1.9, 0.3, JETTY_LONG))
	BuildingParts.add_mesh(self, sketch)
