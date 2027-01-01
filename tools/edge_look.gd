extends Node
## Where a place ends and the painted land around it begins: can one see the border? Opens one place, takes
## pictures of its border from the ground and from the air, and measures the jump of colour across it.
## Needs a window. "JUMP" in the output: mean difference of colour (0-255) between two strips on both sides
## of the border, and for comparison between two strips as far apart inside the place. The second is what is usual.

@export var place: StringName = &"entlebuch_pass_1478"
@export var season: StringName = &"summer"
@export var hour: float = 12.33
@export var weather: StringName = &"clear"
@export var folder: String = "res://.godot/show/edge"
@export var prefix: String = ""
## Each view: side of the place (0 north, 1 east, 2 south, 3 west), metres along it, metres inside, metres over the
## ground, turn against the way out in degrees, pitch in degrees.
@export var views: Array[Dictionary] = [
	{"name": "air_east", "side": 1, "along": 0.0, "inside": 160.0, "over": 150.0, "turn": 40.0, "pitch": -30.0},
	{"name": "air_north", "side": 0, "along": 100.0, "inside": 160.0, "over": 150.0, "turn": -40.0, "pitch": -30.0},
	{"name": "air_south", "side": 2, "along": -100.0, "inside": 160.0, "over": 150.0, "turn": 40.0, "pitch": -30.0},
	{"name": "ground_east", "side": 1, "along": 60.0, "inside": 140.0, "over": 2.0, "turn": 30.0, "pitch": 0.0},
]
## Looks straight down on the border for the number, metres over the ground; plants are hidden for it.
@export var measured_from: float = 130.0
@export var measured_lens: float = 75.0  ## degrees: both strips of each pair must be in the picture
@export var strip: float = 14.0      ## width of a strip, metres
@export var gap: float = 3.0         ## metres left out at the border itself
@export var spots_on_a_side: int = 4

var _camera := Camera3D.new()


func _ready() -> void:
	Options.for_tools = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	var region: Dictionary = Regions.find(place)
	WorldTime.use(int(region.get("from", 1478)))
	Season.use(season)
	DayClock.set_hours(hour)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(weather)
	get_tree().change_scene_to_file(Journey.scene_of(place))
	await get_tree().create_timer(6.0).timeout
	add_child(_camera)
	_camera.far = 65000.0
	var player: Player = get_tree().get_first_node_in_group(&"player")
	_camera.fov = player.get_viewport().get_camera_3d().fov
	player.visible = false
	for view: Dictionary in views:
		_look(view)
		await get_tree().create_timer(2.5).timeout
		(await _picture()).save_jpg("%s/%s%s.jpg" % [folder, prefix, view.name], 0.92)
	await _measure()
	print("edge look: done")
	get_tree().quit()


func _picture() -> Image:
	_camera.make_current()
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _spot(side: int, along: float, inside: float) -> Vector2:
	var out: Vector2 = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][side]
	return out * (TerrainShape.HALF - inside) + Vector2(-out.y, out.x) * along


func _look(view: Dictionary) -> void:
	var at: Vector2 = _spot(view.side, view.along, view.inside)
	_camera.global_position = Vector3(at.x, TerrainShape.shared().height_at(at.x, at.y) + float(view.over), at.y)
	# North is -z: a turn of 0 looks there, 90 east.
	_camera.rotation = Vector3(deg_to_rad(view.pitch), -deg_to_rad(int(view.side) * 90.0 + float(view.turn)), 0.0)
	_camera.make_current()


func _measure() -> void:
	for id: String in ["Forest", "Grass", "Flowers", "Undergrowth", "Rocks"]:
		for found: Node in get_tree().root.find_children(id, "Node3D", true, false):
			(found as Node3D).visible = false
	_camera.fov = measured_lens
	var jumps: Array[float] = []
	var usual: Array[float] = []
	for side: int in 4:
		for i: int in spots_on_a_side:
			var along: float = (float(i) + 0.5) / spots_on_a_side * 2.0 * (TerrainShape.HALF - 120.0) - TerrainShape.HALF + 120.0
			_look({"side": side, "along": along, "inside": 0.0, "over": measured_from, "turn": 0.0, "pitch": -89.9})
			for wait: int in 4:
				await get_tree().process_frame
			var picture: Image = await _picture()
			jumps.append(_differs(_mean(picture, side, along, -gap - strip), _mean(picture, side, along, gap)))
			usual.append(_differs(_mean(picture, side, along, gap + strip * 1.5), _mean(picture, side, along, gap * 3.0 + strip * 2.5)))
	jumps.sort()
	usual.sort()
	print("JUMP %s: middle %.1f, largest %.1f; usual inside: middle %.1f, largest %.1f" % [place, jumps[jumps.size() / 2.0], jumps[-1], usual[usual.size() / 2.0], usual[-1]])


## Mean colour of a strip along the border that begins so many metres inside.
func _mean(picture: Image, side: int, along: float, from: float) -> Vector3:
	var sum := Vector3.ZERO
	var count: int = 0
	for row: int in 8:
		for column: int in 60:
			var at: Vector2 = _spot(side, along + (column - 30.0) * 1.2, from + (row + 0.5) / 8.0 * strip)
			var pixel: Vector2 = _camera.unproject_position(Vector3(at.x, TerrainShape.shared().compute_height(at.x, at.y), at.y))
			pixel *= Vector2(picture.get_size()) / get_viewport().get_visible_rect().size  # any size of window
			if Rect2(Vector2.ZERO, Vector2(picture.get_size())).has_point(pixel):
				var color: Color = picture.get_pixelv(Vector2i(pixel))
				sum += Vector3(color.r8, color.g8, color.b8)
				count += 1
	if count < 240:
		push_error("edge look: a strip lies outside of the picture, the number is worthless")
	return sum / maxf(count, 1.0)


func _differs(a: Vector3, b: Vector3) -> float:
	return (a - b).length()
