extends Node3D
## The far land as a journey shows it, without any place and in few seconds:
## Is everything beyond the national border white? Pictures to .godot/flight/abroad_*.jpg.

## name, looks at (Swiss coordinates), distance km, direction in degrees, season, hour
@export var shots: Array[Array] = [
	["zermatt", Vector2(640000, 160000), 130.0, 30.0, &"summer", 11.0],
	["country", Vector2(655000, 185000), 330.0, 0.0, &"summer", 11.0],
	["ticino", Vector2(700000, 110000), 60.0, -10.0, &"autumn", 17.0],
	["winter", Vector2(560000, 140000), 90.0, 60.0, &"winter", 12.0],
]
const FOLDER: String = "res://.godot/flight/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	WorldTime.use(1478)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	Season.use(&"summer")
	DayClock.set_hours(11.0)
	DayClock.running = false
	OpenShape.choose(Vector2(666000, 211000))
	TerrainShape.place = &"open"
	var land: SwissLand = SwissLand.big()
	var sky: Node3D = (load("res://scenes/sky.tscn") as PackedScene).instantiate()
	var eye := Camera3D.new()
	eye.fov = 50.0
	eye.near = 40.0
	eye.far = 900000.0
	add_child(eye)
	eye.make_current()
	add_child(sky)
	sky.set(&"aloft", true)
	# The land may hang in the scene of the sky or beside it.
	var found: Array[Node] = find_children("*", "FarLand", true, false)
	var far_land: FarLand = found[0] if not found.is_empty() else FarLand.new()
	if found.is_empty():
		add_child(far_land)
	far_land.fill_middle()
	far_land.go_aloft()
	far_land.use_land(land)
	var zero: Vector2 = TerrainShape.shared().zero
	for shot: Array in shots:
		Season.use(shot[4])
		DayClock.set_hours(shot[5])
		var turn := Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(shot[3]), 0.0))
		eye.global_transform = Transform3D(turn, Vector3(shot[1].x - zero.x, 0.0, zero.y - shot[1].y) + turn.z * float(shot[2]) * 1000.0)
		for i: int in 50:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(FOLDER + "abroad_%s.jpg" % shot[0], 0.9)
	print("done, memory %d MB" % (OS.get_static_memory_usage() / 1048576))
	get_tree().quit()
