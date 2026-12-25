extends LabLane
## The large water without anything else, for tools/lake_test.tscn.


func _init() -> void:
	id = &"lake"
	title = "Lake"
	title_de = "See"
	wide = 90.0
	long = 270.0
	paved = LabLake.NEAR


func land() -> LabGround:
	return LabLake.ground()


func furnish() -> void:
	var lake := LabLake.new()
	lake.position.z = -LabLake.NEAR
	lake.build()
	add_child(lake)
