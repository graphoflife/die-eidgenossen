extends Node
## Open tools/lake_flight.tscn and press F6 (start with --fixed-fps 60). A slow
## flight over a lake: pictures of the whole view far apart, and a small part of it
## frame after frame. What flickers, crawls or jumps on the water shows there.

@export var place: StringName = &"maeris_2025"
@export var year: int = 2025
@export var season: StringName = &"summer"
@export var weather: StringName = &"clear"
@export var hour: float = 10.0
## [name, height above the lake, pitch down in degrees, bearing it flies to]
@export var flights: Array[Array] = [["100", 100.0, 8.0, 220.0], ["400", 400.0, 18.0, 220.0], ["1500", 1500.0, 30.0, 220.0]]
@export var starts := Vector2(-900.0, 1300.0)   ## x and z of the place
@export var speed: float = 25.0                 ## metres a second
@export var views: int = 4                      ## pictures of the whole view
@export var frames_between: int = 45
@export var part := Rect2i(720, 560, 480, 270)  ## the part shown frame after frame
@export var parts: int = 4
@export var output_folder: String = "res://.godot/land_pics"
@export var tag: String = "flight"

var _camera := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	WorldTime.use(year)
	var main: Node = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(main)
	(main.get_node("DebugPanel") as CanvasLayer).visible = false
	_camera.far = TerrainShape.shared().view_distance()
	_camera.fov = 62.0
	add_child(_camera)
	Quality.use(&"high")
	Weather.auto_change = false
	DayClock.running = false
	Season.use(season)
	DayClock.set_hours(hour)
	Weather.jump_to(weather)
	await GpuTurn.take(self)
	for flight: Array in flights:
		await _fly(flight)
	GpuTurn.give_back()
	get_tree().quit()


func _fly(flight: Array) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var bearing: float = deg_to_rad(flight[3])
	var ahead := Vector3(sin(bearing), 0.0, -cos(bearing))
	var at := Vector3(starts.x, shape.water_line() + float(flight[1]), starts.y)
	var look: Vector3 = ahead * cos(deg_to_rad(flight[2])) + Vector3.DOWN * sin(deg_to_rad(flight[2]))
	_camera.make_current()
	_camera.look_at_from_position(at, at + look)
	for i: int in 60:
		await get_tree().process_frame
	var unrest: float = 0.0
	var before: Image
	for view: int in views:
		for i: int in frames_between:
			at += ahead * speed / 60.0
			_camera.look_at_from_position(at, at + look)
			await RenderingServer.frame_post_draw
			if view == 0 and i < parts:
				var small: Image = _picture().get_region(part)
				small.save_png("%s/%s_%s_part%d.png" % [output_folder, tag, flight[0], i])
				if before != null:
					unrest += _difference(before, small)
				before = small
		_picture().save_png("%s/%s_%s_view%d.png" % [output_folder, tag, flight[0], view])
	print("%s: unrest %.2f of 255 from frame to frame" % [flight[0], unrest / maxi(parts - 1, 1)])


func _picture() -> Image:
	var image: Image = get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


func _difference(a: Image, b: Image) -> float:
	return (a.compute_image_metrics(b, false).mean) as float
