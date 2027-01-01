extends Node
## Open tools/folk_look.tscn and press F6 (needs a window). Portraits of people as they stand in the
## streets of a real place, first those in groups. One picture into .godot/figures/folk_look.png.

@export var place: StringName = &"lucerne_1478"
@export var hour: float = 10.5
@export var how_many: int = 8
@export var columns: int = 4
## Middle of the picture over the feet at the height 1, and distance of the camera, metres.
@export var up: float = 1.60
@export var away: float = 2.1
@export var shot := Vector2i(440, 520)
@export var view: float = 25.0
## Seen from so far beside the front, degrees, in turn.
@export var beside: Array[float] = [30.0, -30.0, 8.0]
## So many may wear the same hat or hood, so that hair is seen as well.
@export var same_hat: int = 1
## A bare head may come more often.
@export var bare_heads: int = 4
@export_file("*.png") var output: String = "res://.godot/figures/folk_look.png"

var _camera := Camera3D.new()


func _ready() -> void:
	Season.use(&"spring")
	Weather.auto_change = false
	get_window().size = Vector2i(1280, 960)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.scene_of(place))
	await get_tree().scene_changed
	Weather.jump_to(&"clear")
	DayClock.running = false
	DayClock.set_hours(hour)
	await get_tree().create_timer(2.0).timeout
	var folk: Node3D = get_tree().current_scene.find_child("Townsfolk", true, false)
	_camera.fov = view
	_camera.near = 0.05
	get_tree().current_scene.add_child(_camera)
	_camera.make_current()
	var walkers: Array = (folk.get("_walkers") as Array).duplicate()
	walkers = _mixed(walkers)
	@warning_ignore("integer_division")
	var sheet := Image.create_empty(shot.x * columns, shot.y * ceili(float(how_many) / columns), false, Image.FORMAT_RGB8)
	var i: int = -1
	var hats: Dictionary[int, int] = {}
	for walker: Object in walkers:
		if i == how_many - 1:
			break
		var figure: Figure = walker.get("figure")
		var hat: int = figure.look.headwear
		if hats.get(hat, 0) >= (bare_heads if hat == FigureLook.Headwear.NONE else same_hat):
			continue
		var place_now: Vector2 = walker.get("place")
		_camera.global_position = Vector3(place_now.x, figure.global_position.y + 2.0, place_now.y + 1.5)
		await get_tree().create_timer(0.5).timeout
		var turned: float = deg_to_rad(beside[(i + 1) % beside.size()])
		if _in_the_way(walkers, walker, _middle(figure), _middle(figure) + _way(figure, turned) * away):
			turned = -turned
			if _in_the_way(walkers, walker, _middle(figure), _middle(figure) + _way(figure, turned) * away):
				continue
		i += 1
		hats[hat] = hats.get(hat, 0) + 1
		# People walk on: the camera goes with them.
		for k: int in 70:
			_camera.look_at_from_position(_middle(figure) + _way(figure, turned) * away, _middle(figure))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		image = image.get_region(Rect2i((image.get_size() - shot) / 2, shot))
		image.convert(Image.FORMAT_RGB8)
		@warning_ignore("integer_division")
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, shot), Vector2i(i % columns, i / columns) * shot)
		print("%d %s %s %s" % [i, figure.look.face, FigureHead.style_of(figure.look), FigureLook.Headwear.find_key(figure.look.headwear)])
	sheet.save_png(output)
	get_tree().quit()


func _middle(figure: Figure) -> Vector3:
	return figure.global_position + Vector3.UP * up * figure.look.height


func _way(figure: Figure, turned: float) -> Vector3:
	return (-figure.global_basis.z).rotated(Vector3.UP, turned)


## Who stands in a group first; men, women, old people and children in turn.
func _mixed(walkers: Array) -> Array:
	var kinds: Array[Array] = [[], [], [], []]
	walkers.sort_custom(func(a: Object, b: Object) -> bool: return (a.get("group") as Vector2) != Vector2.INF and (b.get("group") as Vector2) == Vector2.INF)
	for walker: Object in walkers:
		var look: FigureLook = (walker.get("figure") as Figure).look
		kinds[3 if look.childlike > 0.5 else (2 if look.age > 0.7 else int(look.woman))].append(walker)
	var result: Array = []
	for k: int in walkers.size():
		for kind: Array in kinds:
			if k < kind.size():
				result.append(kind[k])
	return result


func _in_the_way(walkers: Array, who: Object, from: Vector3, to: Vector3) -> bool:
	var aside: Vector3 = (to - from).cross(Vector3.UP).normalized() * 0.25
	for off: Vector3 in [Vector3.ZERO, aside, -aside]:
		var ray := PhysicsRayQueryParameters3D.create(to + off, from + off)
		var hit: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and from.distance_to(hit["position"]) > 0.45:
			return true
	return walkers.any(func(other: Object) -> bool:
		var at: Vector3 = (other.get("figure") as Figure).global_position
		at.y = from.y
		return other != who and Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) < 0.42)
