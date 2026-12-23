extends Node3D
## The buildings everybody knows: the water tower, St Peter's chapel and the
## wooden bridges with the mills. The two large churches are drawn by
## grounds.gd together with the land around them.

var _shape: TerrainShape = TerrainShape.shared()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	add_child(_body)
	WaterTower.build(_sketch, _body, LucernePlan.WATER_TOWER)
	BuildingParts.add_mesh(self, _sketch)
	add_child(preload("res://scripts/lucerne/fields.gd").new())
	add_child(preload("res://scripts/lucerne/grounds.gd").new())
	for mill: Vector3 in LucernePlan.MILLS:
		var house := RiverMill.new()
		house.plan = mill
		add_child(house)
	var chapel := Chapel.new()
	chapel.size = Vector2(6.6, 11.0)
	chapel.position = _shape.on_ground(LucernePlan.PETERSKAPELLE)
	add_child(chapel)
	for line: PackedVector2Array in [LucernePlan.KAPELLBRUECKE, LucernePlan.HOFBRUECKE, LucernePlan.SPREUERBRUECKE, LucernePlan.REUSSBRUECKE]:
		var bridge := CoveredBridge.new()
		bridge.line = line
		bridge.roofed = line != LucernePlan.REUSSBRUECKE
		bridge.gate_houses = line == LucernePlan.KAPELLBRUECKE
		bridge.width = 3.2 if bridge.roofed else 4.6
		add_child(bridge)
