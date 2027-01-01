extends Node
## tools/tree_smooth_test.tscn in a real window: it needs pictures. Walks towards one tree
## of each kind, from far slope to trunk, and round it, without wind. The view zooms so that
## the tree always fills it. Then walking alone changes next to nothing from one picture to
## the next, and whatever switches, jumps in size or vanishes is a spike.

@export var kinds: Array[String] = ["beech", "maple", "oak", "lime_tree", "ash", "birch", "alder", "willow", "apple", "hazel", "spruce", "fir", "larch"]
## One with bunches of leaves and one with the older crowns, see plant_style.gd.
@export var looks: Array[StringName] = [&"valley", &"entlebuch_1478"]
@export var season: StringName = &"summer"
## Way towards the tree, metres from the trunk, and steps between two pictures.
@export var from: float = 250.0
@export var to: float = 7.0
@export var step: float = 0.12
## Beyond this many metres one runs instead, so many times as fast.
@export var runs_from: float = 60.0
@export var runs: float = 4.0
@export var circles: Array[float] = [8.0, 30.0]
@export var circle_steps: int = 240
@export var size := Vector2i(160, 160)
## Not the setting of whoever runs it, or two runs could not be compared.
@export var quality: StringName = &"high"
## So much of the height of the view is filled by the tree.
@export var fills: float = 0.80
## How far one picture may stand out from the `around` before and after it: points that get
## covered or free, and the step in the size of the tree, both as share of the tree. Close
## up walking alone changes a lot, and one late picture doubles it: 1.5 times the usual
## change there is taken off first.
@export var most_changed: float = 0.020
@export var most_grown: float = 0.015
@export var around: int = 8
@export var folder: String = "res://.godot/leaves"
## Saves pictures of the way towards the tree at these distances, metres. Empty = none.
@export var pictures: Array[float] = []

var _view := SubViewport.new()
var _eye := Camera3D.new()
var _failures: int = 0
var _tree_height: float


func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Season.use(season)
	Quality.use(quality)
	# Leaves that tremble would hide the small steps this looks for.
	Weather.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.global_shader_parameter_set(&"wind_vector", Vector2.ZERO)
	_view.size = size
	_view.own_world_3d = true
	# So the picture itself says where the tree is.
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_view.add_child(_eye)
	_eye.far = 600.0
	var air := Environment.new()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.62, 0.72, 0.62)
	_eye.environment = air
	for look: StringName in looks:
		TerrainShape.place = look
		TreeKinds.forget()
		for kind: String in kinds:
			await _test(kind, look)
	TreeKinds.forget()
	print("%d failure(s)" % _failures)
	get_tree().quit(_failures)


func _test(kind: String, look: StringName) -> void:
	var places: Array[Transform3D] = [Transform3D.IDENTITY]
	var customs: Array[Color] = [Color(1.0, 1.0, 0.5, TreeKinds.KINDS[kind][1])]
	var parts: Array[MultiMeshInstance3D] = TreeKinds.instances(kind, places, customs, Vector3.ZERO)
	for part: MultiMeshInstance3D in parts:
		_view.add_child(part)
	_tree_height = TreeKinds.near(kind).get_aabb().end.y
	var way: Array[Vector3] = []
	var far: float = from
	while far > to:
		way.append(Vector3(0.0, 2.0, far))
		far -= step * (runs if far > runs_from else 1.0)
	await _walk(way, "%s, %s, towards it" % [look, kind])
	for circle: float in circles:
		way.clear()
		for i: int in circle_steps:
			var angle: float = i * step * 0.5 / circle
			way.append(Vector3(sin(angle) * circle, 2.0, cos(angle) * circle))
		await _walk(way, "%s, %s, round it at %.0f m" % [look, kind, circle])
	for part: MultiMeshInstance3D in parts:
		part.queue_free()


func _walk(way: Array[Vector3], title: String) -> void:
	var before := PackedByteArray()
	var many_before: int = 0
	var sizes := Vector2(INF, 0.0)
	var changes := PackedFloat32Array()
	var growths := PackedFloat32Array()
	var file := FileAccess.open("%s/smooth_%s.csv" % [folder, title.replace(", ", "_").replace(" ", "_")], FileAccess.WRITE)
	for i: int in way.size():
		var middle := Vector3(0.0, _tree_height * 0.5, 0.0)
		_eye.look_at_from_position(way[i], middle)
		_eye.fov = maxf(rad_to_deg(2.0 * atan(_tree_height * 0.5 / fills / way[i].distance_to(middle))), 1.0)
		await RenderingServer.frame_post_draw
		if i == 0:
			# After a jump of the camera the first pictures can still be from before.
			for wait: int in 10:
				await RenderingServer.frame_post_draw
		var image: Image = _view.get_texture().get_image()
		_save(image, title, way[i].z, way[maxi(i - 1, 0)].z)
		var covered: PackedByteArray = _covered(image)
		var many: int = covered.count(1)
		sizes = Vector2(minf(sizes.x, many), maxf(sizes.y, many))
		if i > 0:
			var changed: int = 0
			for k: int in covered.size():
				changed += int(covered[k] != before[k])
			changes.append(changed / maxf(many, 1.0))
			growths.append(absi(many - many_before) / maxf(many, 1.0))
			file.store_line("%.2f,%.5f,%.5f,%d" % [Vector2(way[i].x, way[i].z).length(), changes[-1], growths[-1], many])
		before = covered
		many_before = many
	var jump: Vector2 = _spike(changes)
	var grown: Vector2 = _spike(growths)
	var sorted: PackedFloat32Array = changes.duplicate()
	sorted.sort()
	var usual: float = sorted[sorted.size() >> 1]
	var good: bool = jump.x <= most_changed and grown.x <= most_grown
	_failures += int(not good)
	var away := func(i: float) -> float: return Vector2(way[int(i) + 1].x, way[int(i) + 1].z).length()
	print("%s  %-50s jumps %6.2f %% at %3.0f m (usual change %.2f), size jumps %6.2f %% at %3.0f m, smallest %.0f %% of largest" % ["ok  " if good else "FAIL", title,
			jump.x * 100.0, away.call(jump.y), usual * 100.0, grown.x * 100.0, away.call(grown.y), 100.0 * sizes.x / maxf(sizes.y, 1.0)])


## The value that stands out most from those around it, and its number.
func _spike(values: PackedFloat32Array) -> Vector2:
	var found := Vector2.ZERO
	for i: int in values.size():
		var near: PackedFloat32Array = values.slice(maxi(i - around, 0), i + around + 1)
		near.sort()
		var stands_out: float = values[i] - 1.5 * near[near.size() >> 1]
		if stands_out > found.x:
			found = Vector2(stands_out, i)
	return found


## 1 for every point where the tree is.
func _covered(image: Image) -> PackedByteArray:
	image.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = image.get_data()
	var found := PackedByteArray()
	found.resize(size.x * size.y)
	for i: int in found.size():
		found[i] = int(data[i * 4 + 3] > 127)
	return found


func _save(image: Image, title: String, now: float, before: float) -> void:
	for at: float in pictures:
		if now <= at and before > at:
			image.save_png("%s/smooth_%s_%03d.png" % [folder, title.replace(", ", "_").replace(" ", "_"), int(at)])
