extends Node
## Only the last part of a journey: the place is opened directly and the camera
## comes down to the traveller from below the cloud. Quick to look at.

@export var place: StringName = &"lucerne_1478"
@export var as_if_from: StringName = &"entlebuch_1478"
@export var hour: float = 17.0
@export var limit: float = 135.0
## Shares of the descent at which a picture is taken.
@export var moments: Array[float] = [0.48, 0.52, 0.56, 0.60, 0.64, 0.68, 0.72, 0.76, 0.80, 0.86, 0.92]


func _ready() -> void:
	_limit()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(int(Regions.find(place).get("from", 1478)))
	Season.use(&"spring")
	DayClock.set_hours(hour)
	Weather.jump_to(&"clear")
	Journey.came_from = as_if_from
	get_tree().change_scene_to_file(Journey.scene_of(place))
	await get_tree().create_timer(2.5).timeout
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var shape: TrueShape = TerrainShape.shared()
	var flight := Flight.new()
	get_tree().root.add_child(flight)
	flight.set_process(false)
	flight._player = player
	flight._land = shape.land
	flight._zero = shape.zero
	flight._start = player.global_position
	flight._yaw_start = 0.0
	var from: Dictionary = Regions.find(as_if_from)
	var here: Vector2 = shape.to_swiss(player.global_position.x, player.global_position.z)
	flight._line.lay(shape.land, PackedVector2Array([here, here + Vector2(400, 0), here + Vector2(800, 0)]), shape.zero)
	flight._start = Vector3(from.middle.x - shape.zero.x, 0.0, shape.zero.y - from.middle.y)
	flight._set_goal(here)
	flight._goal = player.global_position
	flight._start = Vector3(from.middle.x - shape.zero.x, 0.0, shape.zero.y - from.middle.y)
	flight._yaw_goal = player.rotation.y
	flight._pitch_goal = Flight._eye_of(player).global_rotation.x
	flight.loader.is_awake = true
	flight.stage = 3
	flight._on_land.visible = false
	flight._find_free_way(flight._yaw_goal)
	flight._look_into_place()
	flight._paint_cloud(Vector3(0.9, 0.88, 0.84), Vector3(0.5, 0.55, 0.62))
	flight._camera.far = 260000.0
	flight._camera.make_current()
	for i: int in moments.size():
		flight._sunk = moments[i]
		flight._place_camera()
		for frame: int in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://.godot/flight/down_%02d.jpg" % i, 0.88)
	print("aside %.2f, down %.0f degrees" % [flight._aside, rad_to_deg(flight._down)])
	get_tree().quit()


func _limit() -> void:
	await get_tree().create_timer(limit).timeout
	print("TIME IS UP")
	get_tree().quit()
