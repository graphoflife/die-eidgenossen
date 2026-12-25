extends "res://tools/fight_feel_test.gd"
## Open tools/fight_strip.tscn, run with --fixed-fps 60, in a real window. One
## hit, picture by picture, in the characters of FightStyle, seen from beside
## and from the player's own camera. Pictures: output_folder/<style>_<number>.png

@export var output_folder: String = "res://.godot/strip"
## Pictures of 1/60 s after the button.
@export var moments: Array[int] = [0, 2, 5, 8, 10, 13, 16, 20, 26, 34]
@export var moments_before: Array[int] = [0, 4, 10, 16, 21, 24, 28, 32, 38, 46]
@export var from_beside: bool = true
## Pictures of 1/60 s the button is held; more than 14 is a heavy blow.
@export var held_pictures: int = 4
@export var side: SwordPlay.Cut = SwordPlay.Cut.RIGHT

var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(960, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_yard = get_tree().get_first_node_in_group(&"fight_yard")
	_eye.fov = 34.0
	add_child(_eye)
	DayClock.running = false
	DayClock.set_hours(10.5)
	await _wait(1.0)
	for style: FightStyle in [FightStyle.before(), FightStyle.middle(), FightStyle.light()]:
		FightStyle.now = style
		await _film(style, moments_before if style.id == &"before" else moments)
	get_tree().quit()


func _film(style: FightStyle, when: Array[int]) -> void:
	await _fight(1.8)
	var middle: Vector3 = _player.global_position + Vector3(0, 1.0, -1.1)
	if from_beside:
		_eye.global_position = middle + Vector3(5.2, 0.5, 0.8)
		_eye.look_at(middle)
		_eye.make_current()
	_skill.play.side = side
	await _picture_begins()
	Input.action_press(&"use")
	var landed: int = _skill.landed_hits
	for i: int in when[-1] + 1:
		if i == held_pictures:
			Input.action_release(&"use")
		if _skill.landed_hits == landed:
			_still(1.8)
		if i in when:
			await RenderingServer.frame_post_draw
			var image: Image = get_viewport().get_texture().get_image()
			image.save_png(output_folder.path_join("%s_%02d.png" % [style.id, when.find(i)]))
		if _skill.landed_hits > landed and landed >= 0:
			landed = -1
			print("%s: hit in picture %d" % [style.id, i])
		await get_tree().process_frame
	_release()
	await _wait(0.6)
