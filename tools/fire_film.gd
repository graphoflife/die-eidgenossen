extends Node3D
## Open tools/fire_film.tscn in a real window and press F6 (with --fixed-fps 30). Films the room of the
## valley's inn by its hearth, with a camera that stands still, into .godot/ui_pics/fire_<title>_*.jpg, and
## measures how much the shadows change from one frame to the next, apart from the light as a whole.

@export var title: String = "after"
@export var pictures: int = 90

const ROOM := Vector3(9.75, 2.6, 8.75)


func _ready() -> void:
	var walls := MeshSketch.new()
	walls.box(Vector3(0, -0.05, 0), Vector3(ROOM.x, 0.1, ROOM.z), BuildingParts.PLANK)
	walls.box(Vector3(0, ROOM.y, 0), Vector3(ROOM.x, 0.1, ROOM.z), BuildingParts.PLANK)
	for side: float in [-1.0, 1.0]:
		walls.box(Vector3(side * ROOM.x * 0.5, ROOM.y * 0.5, 0), Vector3(0.1, ROOM.y, ROOM.z), BuildingParts.PLANK)
		walls.box(Vector3(0, ROOM.y * 0.5, side * ROOM.z * 0.5), Vector3(ROOM.x, ROOM.y, 0.1), BuildingParts.PLANK)
	BuildingParts.add_mesh(self, walls)
	var inn := InnFurniture.new()
	inn.fire_energy = 4.2
	add_child(inn)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.BLACK
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.20, 0.22, 0.30)
	world.environment.ambient_light_energy = 0.4
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(world)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 70.0
	eye.position = Vector3(4.2, 1.9, 3.9)
	eye.look_at(Vector3(-1.2, 0.7, -1.6))
	eye.make_current()
	Prompt.visible = false
	for i: int in 20:
		await get_tree().process_frame
	var before: Image
	var sum: float = 0.0
	var most: float = 0.0
	for i: int in pictures:
		await RenderingServer.frame_post_draw
		var now: Image = get_viewport().get_texture().get_image()
		now.resize(960, 540)
		now.save_jpg("res://.godot/ui_pics/fire_%s_%03d.jpg" % [title, i], 0.88)
		now.convert(Image.FORMAT_L8)
		now.resize(240, 135, Image.INTERPOLATE_BILINEAR)
		if before != null:
			var change: float = _change(before, now)
			sum += change
			most = maxf(most, change)
		before = now
	print("fire film %s: shadows change by %.3f of 255 a frame on average, at most %.3f" % [title, sum / (pictures - 1), most])
	get_tree().quit()


## How much the picture changes apart from getting brighter or darker as a whole.
func _change(a: Image, b: Image) -> float:
	var x: PackedByteArray = a.get_data()
	var y: PackedByteArray = b.get_data()
	var sum_x: float = 1.0
	var sum_y: float = 1.0
	for i: int in x.size():
		sum_x += x[i]
		sum_y += y[i]
	var off: float = 0.0
	for i: int in x.size():
		off += absf(x[i] * sum_y / sum_x - y[i])
	return off / x.size()
