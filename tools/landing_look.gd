extends Node
## Standing in the open land where nobody has modelled anything: the ground of the place and the land
## around it must look like one piece. Each spot: Swiss coordinates, metres over the ground, direction in
## degrees (0 = north, 90 = east), pitch in degrees; fov if it is not 70.

@export var spots: Array[Dictionary] = [
	{"name": "goeschenen", "at": Vector2(677600, 167100), "over": 12.0, "turn": 235.0, "pitch": -4.0},
	{"name": "goeschenen_feet", "at": Vector2(677600, 167100), "over": 1.8, "turn": 235.0, "pitch": -6.0},
	{"name": "matterhorn", "at": Vector2(619900, 92900), "over": 12.0, "turn": 215.0, "pitch": -4.0},
	{"name": "matterhorn_feet", "at": Vector2(619900, 92900), "over": 1.8, "turn": 215.0, "pitch": -6.0},
]
@export var folder: String = "res://.godot/show/landing"
@export var year: int = 1478
@export var season: StringName = &"summer"
@export var hour: float = 10.0
## Seconds until everything around a place stands.
@export var settles: float = 7.0
## And then, until flowers and animals are there too.
@export var stays: float = 6.0
@export var limit: float = 165.0


func _ready() -> void:
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_watch()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(hour)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	for spot: Dictionary in spots:
		await _look(spot)
	print("landing look: done")
	get_tree().quit()


func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("not in time")
	get_tree().quit(1)


func _look(spot: Dictionary) -> void:
	OpenShape.choose(spot.at)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(settles).timeout
	var player: Player = get_tree().get_first_node_in_group(&"player")
	player.visible = false
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector2 = shape.from_swiss(spot.at)
	var camera := Camera3D.new()
	camera.fov = spot.get("fov", 70.0)
	camera.far = get_viewport().get_camera_3d().far
	get_tree().current_scene.add_child(camera)
	camera.global_position = Vector3(at.x, shape.height_at(at.x, at.y) + float(spot.over), at.y)
	camera.rotation = Vector3(deg_to_rad(spot.pitch), -deg_to_rad(spot.turn), 0.0)
	camera.make_current()
	# Flowers and animals keep to the traveller.
	player.global_position = Vector3(at.x, shape.height_at(at.x, at.y) + 0.1, at.y)
	await get_tree().create_timer(stays).timeout
	await _picture(spot.name)


func _picture(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [folder, title], 0.92)
