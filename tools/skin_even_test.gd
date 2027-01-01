extends Node3D
## Open tools/skin_even_test.tscn and press F6 (needs a window). Is the skin one even face?
## Under the real sky every head turns once round in the sun. Along a path from the cheek to the ear brightness
## and colour may change only slowly and without a bend: a bend is seen as a line. For a light and a dark skin.
## Prints PASS or FAIL for every head.

## How far neighbouring places of the path are apart, degrees round the head.
@export var step: float = 3.0
## Where the path begins (on the cheek, clear of the shadow of the nose) and ends (before the ear), degrees from the front.
@export var from_angle: float = 41.0
@export var to_angle: float = 82.0
## Heights of the paths under the eyes, metres.
@export var heights: Array[float] = [0.030, 0.045, 0.060]
## Pictures of one turn, and the hour of the day.
@export var turns: int = 12
@export var hour: float = 10.0
## The largest change allowed between two neighbours: brightness and colour, shares.
@export var most_light: float = 0.10
@export var most_color: float = 0.050
## The largest bend of the brightness (the light that drew a line reached 0.25 to 0.44 on men, the cured one 0.05 to 0.14): how much one step may differ from the next, share.
@export var most_bend: float = 0.15
@export var skins: Array[Color] = [Color(0.560, 0.405, 0.320), Color(0.210, 0.115, 0.070)]
@export var picture := Vector2i(1280, 960)

var _camera := Camera3D.new()
var _failed: int = 0
var _highest := Vector3.ZERO


func _ready() -> void:
	get_window().size = picture
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	add_child(load("res://scenes/sky.tscn").instantiate())
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	DayClock.running = false
	DayClock.set_hours(hour)
	Quality.use(&"high")
	position.y = 600.0
	_camera.fov = 20.0
	add_child(_camera)
	_camera.make_current()
	await get_tree().create_timer(0.6).timeout
	var faces: Array[String] = []
	for file: String in ResourceLoader.list_directory("res://assets/people"):
		if file.begins_with("face_") and not file.contains("~"):
			faces.append(file.trim_prefix("face_").trim_suffix("_painted.res"))
	for face: String in faces:
		await _head(face)
	print("skin_even_test: %d heads, %d failed; highest light %.3f, colour %.3f, bend %.3f" % [faces.size(), _failed, _highest.x, _highest.y, _highest.z])
	get_tree().quit(1 if _failed > 0 else 0)


func _head(face: String) -> void:
	# Worst of all paths: brightness, colour, bend.
	var worst := Vector3.ZERO
	var paths: Array[PackedVector3Array] = []
	for skin: Color in skins:
		var figure := Figure.new()
		figure.look = FigureLook.new()
		figure.look.face = StringName(face)
		figure.look.woman = face.contains("woman") or face.begins_with("girl")
		figure.look.skin = skin
		figure.look.stubble = 0.0
		figure.look.beard = 0.0
		figure.look.freckles = 0.0
		figure.look.own_face = 0.0
		figure.look.headwear = FigureLook.Headwear.NONE
		figure.look.hair_style = &"short"
		figure.look.has_cloak = false
		figure.animate_itself = false
		add_child(figure)
		if paths.is_empty():
			for height: float in heights:
				paths.append(_path(FigureHead.face(figure.look), height))
		figure.animate(1.0 / 60.0)
		figure._hair.visible = false
		var bones := figure._head.get_node(figure._head.skeleton) as Skeleton3D
		for k: int in turns:
			figure.rotation.y = TAU * k / turns
			figure.animate(0.0001)
			var there: Transform3D = bones.global_transform * bones.get_bone_global_pose(FigureRig.HEAD) * bones.get_bone_global_rest(FigureRig.HEAD).affine_inverse()
			var middle: Vector3 = there * Vector3(0.0, FigureHats.EYES - 0.03, 0.0)
			_camera.look_at_from_position(middle + there.basis * Vector3(-sin(1.0), 0.0, -cos(1.0)) * 0.95, middle)
			for i: int in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image: Image = get_viewport().get_texture().get_image()
			for path: PackedVector3Array in paths:
				worst = worst.max(_judge(image, there * path))
		figure.free()
	var good: bool = worst.x <= most_light and worst.y <= most_color and worst.z <= most_bend
	_failed += 0 if good else 1
	_highest = _highest.max(worst)
	print("%s %-12s light %.3f  colour %.3f  bend %.3f" % ["PASS" if good else "FAIL", face, worst.x, worst.y, worst.z])


## Places on the skin at one height, from the cheek to the ear.
func _path(face: FigureFace, height: float) -> PackedVector3Array:
	var arrays: Array = face.near.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var result := PackedVector3Array()
	var from := Vector3(0.0, FigureHats.EYES - height, 0.0)
	var angle: float = from_angle
	while angle <= to_angle:
		var way := Vector3(-sin(deg_to_rad(angle)), 0.0, -cos(deg_to_rad(angle)))
		var best := Vector3.ZERO
		for i: int in range(0, order.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, points[order[i]], points[order[i + 1]], points[order[i + 2]])
			if hit != null and (hit - from).length() > (best - from).length() * float(best != Vector3.ZERO):
				best = hit
		result.append(best)
		angle += step
	return result


## The largest step of brightness, of colour, and the largest bend of the brightness.
func _judge(image: Image, path: PackedVector3Array) -> Vector3:
	var light := PackedFloat32Array()
	var warm := PackedFloat32Array()
	for p: Vector3 in path:
		var at := Vector2i(_camera.unproject_position(p) * float(image.get_width()) / get_viewport().get_visible_rect().size.x)
		var sum := Color(0, 0, 0)
		for x: int in range(-2, 3):
			for y: int in range(-2, 3):
				sum += image.get_pixelv(at + Vector2i(x, y)).srgb_to_linear() / 25.0
		light.append(sum.get_luminance())
		warm.append(sum.r / maxf(sum.g, 0.001))
	var result := Vector3.ZERO
	for i: int in range(1, light.size()):
		result.x = maxf(result.x, absf(light[i] - light[i - 1]) / maxf(light[i], light[i - 1]))
		result.y = maxf(result.y, absf(warm[i] / warm[i - 1] - 1.0))
	for i: int in range(2, light.size() - 2):
		result.z = maxf(result.z, absf(light[i - 2] - 2.0 * light[i] + light[i + 2]) / light[i])
	return result
