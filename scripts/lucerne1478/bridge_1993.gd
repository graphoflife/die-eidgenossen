extends Node3D
## August 1993, only the bridge and its tower. The city of that time is not
## modelled: darkness, smoke and fog lie over its place.


func _ready() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var sketch := MeshSketch.new()
	WaterTower.build(sketch, body, Plan1478.site("wasserturm"), 7.5)
	BuildingParts.add_mesh(self, sketch)
	add_child(ChapelBridge.new())
