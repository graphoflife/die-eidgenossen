extends MoveCourse
## Open tools/move_film.tscn and press F6 (needs a window; best with --fixed-fps 60). Films
## everything one does on foot, one sheet each: above from the side, below through the camera
## of the game.

## Only these, empty = all.
@export var only: Array[String] = []
@export var output_folder: String = "res://.godot/moves"
@export var pictures_per_second: float = 12.0
@export var cell := Vector2i(230, 300)
@export var in_a_row: int = 8

var _side := SubViewport.new()
var _eye := Camera3D.new()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	get_window().size = Vector2i(960, 600)
	await open()
	_side.size = cell
	_side.world_3d = get_viewport().find_world_3d()
	_side.msaa_3d = Viewport.MSAA_4X
	_side.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_side)
	_side.add_child(_eye)
	_eye.fov = 26.0
	for id: String in clips:
		if only.is_empty() or id in only:
			await _film(id)
	release()
	get_tree().quit()


func _film(id: String) -> void:
	await begin(id)
	var clip: Array = clips[id]
	var lead: float = clip[2]
	var way := Basis(Vector3.UP, float(clip[1]))
	var pictures: Array[Image] = []
	var next: float = lead
	var time: float = 0.0
	if lead < 0.0:
		_events = _events.map(func(e: Array) -> Array: return [float(e[0]) - lead, e[1]])
		next = 0.0
	var end: float = maxf(lead, 0.0) + float(clip[3])
	while time < end:
		await step_on()
		time += 1.0 / 60.0
		var heart: Vector3 = Smooth.place(player) + Vector3.UP * 0.92
		_eye.global_position = heart + way * Vector3(4.7, 0.25, -0.6)
		_eye.look_at(heart)
		if time >= next:
			next += 1.0 / pictures_per_second
			await RenderingServer.frame_post_draw
			pictures.append(_side.get_texture().get_image())
			var seen: Image = get_viewport().get_texture().get_image()
			seen.resize(int(cell.y * 0.8 * seen.get_width() / seen.get_height()), int(cell.y * 0.8), Image.INTERPOLATE_BILINEAR)
			pictures.append(seen.get_region(Rect2i(int((seen.get_width() - cell.x) * 0.5) - 20, 0, cell.x, int(cell.y * 0.8))))
	@warning_ignore("integer_division")
	var many: int = pictures.size() / 2
	var rows: int = ceili(float(many) / in_a_row)
	var high: int = int(cell.y * 1.8) + 6
	var sheet := Image.create(cell.x * in_a_row, high * rows, false, Image.FORMAT_RGB8)
	for i: int in many:
		@warning_ignore("integer_division")
		var at := Vector2i(i % in_a_row * cell.x, i / in_a_row * high)
		for k: int in 2:
			var one: Image = pictures[i * 2 + k]
			one.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), at + Vector2i(0, k * cell.y))
	sheet.save_jpg("%s/%s.jpg" % [output_folder, id], 0.88)
	print("filmed ", id)
