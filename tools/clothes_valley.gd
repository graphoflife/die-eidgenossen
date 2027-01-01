extends "res://tools/body_look.gd"
## Open tools/clothes_valley.tscn and press F6 (needs a window). Eight people in the light of
## the real valley, each from ahead and from behind. One sheet into .godot/body/valley_clothes.png.

## Outfit and for a woman?, or a kind of TownPeople, or of GlarusPeople: ["town", kind], ["1890", kind].
@export var shown: Array = [[&"mercenary", false], [&"traveller", true], ["town", TownPeople.Kind.CRAFTSMAN], ["town", TownPeople.Kind.WIFE],
	["1890", GlarusPeople.Kind.JOURNEYMAN], [&"farmwoman", true], [&"hoodie", false], [&"rain_jacket", true]]
@export var shot := Vector2i(300, 560)
@export var in_a_row: int = 4
@export var turns: Array[float] = [-0.45, PI - 0.60]
@export var dice: int = 7
@export var file: String = "valley_clothes.png"

var _world: Node
var _at: Vector3


func _ready() -> void:
	Options.for_tools = true
	Options.remembers = false
	HowTo.at_boards = false
	Season.use(season)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	_world = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(_world)
	var player: Player = _world.get_node(^"Player")
	for i: int in 240:
		await get_tree().physics_frame
	player.visible = false
	_view.size = shot
	_view.world_3d = get_viewport().world_3d
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_view.add_child(_camera)
	_camera.fov = 24.0
	_camera.make_current()
	get_viewport().disable_3d = true
	_at = player.global_position
	_at.y = TerrainShape.shared().height_at(_at.x, _at.z)
	_camera.look_at_from_position(_at + Vector3(0, 1.15, -5.0), _at + Vector3.UP * 0.98)
	var sheet := Image.create_empty(shot.x * turns.size() * in_a_row, shot.y * ceili(float(shown.size()) / in_a_row), false, Image.FORMAT_RGB8)
	for i: int in shown.size():
		var figure := Figure.new()
		figure.look = _look_of(shown[i])
		figure.exposed = 0.0
		figure.animate_itself = false
		figure.motion_seed = 7 + i
		_world.add_child(figure)
		figure.global_position = _at
		figure.motion.gestures = false
		for k: int in turns.size():
			figure.rotation.y = turns[k]
			_advance(figure, 1.5, 0.0)
			for wait: int in 5:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var seen: Image = _view.get_texture().get_image()
			seen.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(seen, Rect2i(Vector2i.ZERO, shot), Vector2i(i % in_a_row * turns.size() + k, floori(float(i) / in_a_row)) * shot)
		print("%s: %d triangles of the clothes, %d of the whole person, %d parts" % [shown[i], _triangles(figure._body), _all_triangles(figure), figure._bones.get_child_count()])
		figure.free()
	sheet.save_png(output_folder.path_join(file))
	get_tree().quit()


func _look_of(one: Array) -> FigureLook:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	match one[0]:
		"town": return TownPeople.dress_1478(one[1], rng)
		"1890": return GlarusPeople.dress(one[1], rng)
	return person(one[0], one[1])
