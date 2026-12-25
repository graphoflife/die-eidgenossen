extends Node3D
## Builds the houses of sheet_plan.gd with the building kit.


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var land := func(at: Vector2) -> float: return shape.height_at(at.x, at.y)
	var water := func(at: Vector2) -> float: return shape.water_level_at(at.x, at.y)
	var began: int = Time.get_ticks_msec()
	var all: Array[Array] = SheetPlan.houses()
	for one: Array in all:
		var house := KitHouse.new(KitWish.from(one[0]), one[1], deg_to_rad(one[2]), land, water)
		for side: int in one[3]:
			house.sides[side] = KitHouse.COVERED
		house.draw()
		add_child(house.node())
		if house.chimney != Vector3.ZERO and get_child_count() % 3 == 0:
			var smoke := RoofSmoke.new()
			smoke.position = house.chimney
			add_child(smoke)
	print("%d houses of the kit in %d ms" % [all.size(), Time.get_ticks_msec() - began])
