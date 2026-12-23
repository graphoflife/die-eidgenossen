class_name Shelter
extends RoomHouse
## Herders' hut below the pass. Whoever comes keeps the fire going.


func _init() -> void:
	super()
	size = Vector2(5.4, 5.0)
	base_height = 0.35
	wall_height = 2.25
	room_height = 2.2
	roof_rise = 1.25
	eaves = 0.8
	wood = BuildingParts.OLD_LOG
	build_seed = 31
	openings = [
		{side = Wall.FRONT, at = 1.2, width = 1.05, bottom = 0.0, height = 1.85, kind = "door"},
		{side = Wall.LEFT, at = 0.6, width = 0.5, bottom = 1.0, height = 0.42, kind = "window"},
	]


func _furnish(room: Vector3) -> void:
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	add_child(body)
	var floor_y := Vector3(0, base_height, 0)
	# Low hearth in the back corner.
	var hearth: Vector3 = floor_y + Vector3(room.x * 0.5 - 1.0, 0, -room.z * 0.5 + 1.0)
	StoneWork.hearth(sketch, hearth, Vector3(1.66, 0.20, 1.66), rng)
	StoneWork.sooty_wall(sketch, Transform3D(Basis.IDENTITY, floor_y + Vector3(room.x * 0.5 - 2.0, 0.0, -room.z * 0.5 + 0.10)), 2.0, 1.45, rng)
	StoneWork.sooty_wall(sketch, Transform3D(Basis(Vector3.UP, -PI * 0.5), floor_y + Vector3(room.x * 0.5 - 0.10, 0.0, -room.z * 0.5)), 2.0, 1.45, rng)
	BuildingParts.add_box(body, hearth + Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.5))
	var fire := HearthFire.new()
	fire.light_energy = 2.0
	fire.light_range = 6.0
	fire.flame_size = Vector2(0.6, 0.62)
	fire.position = hearth + Vector3(0, 0.2, 0)
	add_child(fire)
	# Bench by the fire, straw bed, firewood.
	var bench: Vector3 = floor_y + Vector3(-0.3, 0, -room.z * 0.5 + 0.45)
	sketch.box(bench + Vector3(0, 0.42, 0), Vector3(1.4, 0.07, 0.36), BuildingParts.PLANK)
	for end: float in [-0.55, 0.55]:
		sketch.box(bench + Vector3(end, 0.2, 0), Vector3(0.1, 0.4, 0.3), BuildingParts.LOG)
	BuildingParts.add_box(body, bench + Vector3(0, 0.23, 0), Vector3(1.4, 0.46, 0.36))
	var bed: Vector3 = floor_y + Vector3(-room.x * 0.5 + 0.55, 0, -0.55)
	sketch.box(bed + Vector3(0.48, 0.2, 0), Vector3(0.08, 0.4, 2.1), BuildingParts.LOG)
	sketch.box(bed + Vector3(0, 0.15, 0), Vector3(0.95, 0.3, 2.05), Color(0.23, 0.185, 0.09, 0.0))
	for i: int in 60:
		var at: Vector3 = bed + Vector3(rng.randf_range(-0.42, 0.42), 0.31, rng.randf_range(-0.95, 0.95))
		var turn: float = rng.randf() * TAU
		sketch.stick(at, at + Vector3(cos(turn) * 0.24, rng.randf_range(0.0, 0.07), sin(turn) * 0.24), 0.008, 0.006, 3, BuildingParts.shade(Color(0.32, 0.26, 0.12, 0.0), rng, 0.3))
	BuildingParts.add_box(body, bed + Vector3(0, 0.15, 0), Vector3(1.0, 0.3, 2.1))
	for row: int in 4:
		for i: int in 5:
			var at: Vector3 = floor_y + Vector3(room.x * 0.5 - 0.12, 0.09 + row * 0.15, 0.55 + i * 0.17)
			sketch.cut_log(at, at + Vector3(-0.45, 0, 0), 0.075, BuildingParts.shade(BuildingParts.OLD_LOG, rng), BuildingParts.shade(BuildingParts.CUT_WOOD, rng))
	BuildingParts.add_box(body, floor_y + Vector3(room.x * 0.5 - 0.35, 0.35, 0.9), Vector3(0.6, 0.7, 0.95))
	BuildingParts.add_mesh(self, sketch)
