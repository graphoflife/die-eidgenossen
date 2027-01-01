extends Node
## Open tools/leaf_swap_look.tscn and press F6. Walks round one tree without wind and
## counts how many points of the crown jump in front of others from one picture to the
## next, beyond plain movement (tools/leaf_swap_look.gdshader). A jump of a whole bunch
## of leaves is a spike. Prints worst and usual pictures for each way of drawing the
## bunches, one line per picture in `folder`, and saves the worst moment as rows of
## pictures: one row for each way of drawing, time runs from left to right.

@export var kind: String = "beech"
## A simple crown, as from afar, instead of the near one.
@export var simple: bool = false
## The look of the plants there, see plant_style.gd.
@export var place: StringName = &"valley"
@export var season: StringName = &"summer"
## Ways to draw: name, then bunch_bulge, bunch_uneven and bunch_opens of foliage.gdshader,
## how far single leaves stand out, metres (tried only here, drawn with DEPTH), and into
## how many squares a bunch is divided, near and simple.
@export var ways: Array[Array] = [["old", 0.0, 0.0, Vector2(-0.3001, -0.2999), 0.0, Vector2i(1, 1)], ["new", 0.7, 0.6, Vector2(-0.60, -0.15), 0.0, Vector2i(2, 1)]]
## From the trunk, and the height the eye looks at, metres.
@export var circles: Array[Vector2] = [Vector2(3, 4.5), Vector2(6, 6.0), Vector2(12, 7.0)]
@export var eye_height: float = 1.8
@export var walk_speed: float = 2.6
@export var steps: int = 480
@export var small_size := Vector2i(960, 540)
## Rows of pictures: so many steps before and after the worst moment, and the part shown.
@export var moments: Array[int] = [-12, -4, -1, 0, 4, 12]
@export var part: int = 420
@export var big_size := Vector2i(1920, 1080)
@export var folder: String = "res://.godot/leaves"

const FIRST_NUMBER: int = 10

var _count: SubViewport
var _numbers: Array[SubViewport] = []
var _looks: Array[SubViewport] = []
var _big: SubViewport
var _rule := ShaderMaterial.new()
var _trees: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Season.use(season)
	Weather.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.global_shader_parameter_set(&"wind_vector", Vector2.ZERO)
	TerrainShape.place = place
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_build_views()
	var tall: float = tan(deg_to_rad(_big.get_camera_3d().fov * 0.5))
	_rule.set_shader_parameter(&"half_view", Vector2(tall * small_size.x / small_size.y, tall))
	for circle: Vector2 in circles:
		var worst: int = -1
		var worst_at := Vector2(0.5, 0.5)
		var rows: Array[Image] = []
		for way: Array in ways:
			_draw_as(way)
			var found: Dictionary = await _walk(circle, "%s %s%s %2.0f m, %s" % [kind, season, " simple" if simple else "", circle.x, way[0]])
			if worst < 0:
				worst = found.step
				worst_at = found.at
			for moment: int in moments:
				rows.append(await _picture(circle, worst + moment, worst_at))
		_save_rows(rows, "%s/%s%s_%d.png" % [folder, kind, "_simple" if simple else "", int(circle.x)])
	TreeKinds.forget()
	get_tree().quit()


func _build_views() -> void:
	_count = _view(small_size, null)
	_count.disable_3d = true
	add_child(_count)
	var spot := ColorRect.new()
	spot.size = small_size
	_rule.shader = preload("res://tools/leaf_swap_look.gdshader")
	spot.material = _rule
	_count.add_child(spot)
	var coloured := World3D.new()
	var numbered := World3D.new()
	coloured.environment = _air()
	numbered.environment = Environment.new()
	numbered.environment.background_mode = Environment.BG_COLOR
	numbered.environment.background_color = Color.BLACK
	for i: int in 2:
		_looks.append(_view(small_size, coloured))
		_numbers.append(_view(small_size, numbered))
		_numbers[i].use_hdr_2d = true
		# Children are drawn before the picture that compares them.
		_count.add_child(_looks[i])
		_count.add_child(_numbers[i])
	_big = _view(big_size, coloured)
	_big.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	_big.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_big)
	_rule.set_shader_parameter(&"pixels", Vector2(small_size))
	for pair: Array in [["now_ids", _numbers[0]], ["old_ids", _numbers[1]], ["now_look", _looks[0]], ["old_look", _looks[1]]]:
		_rule.set_shader_parameter(pair[0], (pair[1] as SubViewport).get_texture())
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_energy = 2.2
	_looks[0].add_child(sun)


func _view(size: Vector2i, world: World3D) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if world != null:
		view.world_3d = world
		var eye := Camera3D.new()
		eye.fov = 62.0
		eye.far = 200.0
		view.add_child(eye)
		eye.make_current()
	return view


func _air() -> Environment:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.62, 0.74, 0.88)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.62, 0.72, 0.90)
	air.ambient_light_energy = 0.8
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return air


## The tree twice: as one sees it, and with the number of each bunch as its colour.
func _draw_as(way: Array) -> void:
	for tree: MultiMeshInstance3D in _trees:
		tree.queue_free()
	_trees.clear()
	PlantSketch.clump_parts = way[5]
	TreeKinds.forget()
	var mesh: ArrayMesh = _with_numbers(TreeKinds.far(TreeKinds.KINDS[kind][0]) if simple else TreeKinds.near(kind))
	var places: Array[Transform3D] = [Transform3D.IDENTITY]
	var customs: Array[Color] = [Color(1.0, 1.0, 0.5, TreeKinds.KINDS[kind][1])]
	for numbered: bool in [false, true]:
		var material: ShaderMaterial = TreeKinds.material().duplicate()
		TreeKinds.show_always(material, TreeKinds.Shape.SIMPLE if simple else TreeKinds.Shape.NEAR)
		material.shader = _changed_shader(numbered, way[4])
		material.set_shader_parameter(&"bunch_bulge", way[1])
		material.set_shader_parameter(&"bunch_uneven", way[2])
		material.set_shader_parameter(&"bunch_opens", way[3])
		material.set_shader_parameter(&"draws_back", 0.0)
		material.set_shader_parameter(&"leaf_stands_out", way[4])
		var tree: MultiMeshInstance3D = Planting.make(mesh, places, customs, Vector3.ZERO, material)
		(_numbers[0] if numbered else _looks[0]).add_child(tree)
		_trees.append(tree)


func _changed_shader(numbered: bool, stands_out: float) -> Shader:
	var code: String = FileAccess.get_file_as_string("res://shaders/foliage.gdshader").replace("#include \"include/", "#include \"res://shaders/include/")
	var last: int = code.rfind("}")
	if stands_out > 0.0:
		code = code.substr(0, last) + "	DEPTH = FRAGCOORD.z;\n	if (is_kind(kind, 7.0)) {\n		float number = cut_out(UV, CLUMPS).w;\n		vec4 clip = PROJECTION_MATRIX * vec4(VERTEX * (1.0 - (number - 0.5) * leaf_stands_out / away), 1.0);\n		DEPTH = clip.z / clip.w;\n	}\n}\n"
		code = code.replace("varying float laden;", "uniform float leaf_stands_out = 0.0;\nvarying float laden;")
		last = code.rfind("}")
	if numbered:
		code = code.substr(0, last) + "	ALBEDO = vec3(bunch_number, -VERTEX.z, 0.0);\n	EMISSION = vec3(0.0);\n}\n"
		code = code.replace("diffuse_burley, specular_schlick_ggx", "unshaded, fog_disabled").replace("varying float laden;", "varying flat float bunch_number;\nvarying float laden;")
		code = code.replace("void vertex() {", "void vertex() {\n	bunch_number = CUSTOM2.x;")
	var shader := Shader.new()
	shader.code = code
	return shader


## Gives every bunch a number and tells the comparison where its middle is.
func _with_numbers(mesh: ArrayMesh) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var numbers := PackedFloat32Array()
	var middles := PackedFloat32Array()
	middles.resize(FIRST_NUMBER * 4)
	var number: int = FIRST_NUMBER - 1
	for i: int in points.size():
		if not is_equal_approx(kinds[i].x, PlantSketch.CLUMP):
			numbers.append(1.0 if is_equal_approx(kinds[i].x, PlantSketch.HEART) else 2.0)
			continue
		if i == 0 or points[i] != points[i - 1] or kinds[i] != kinds[i - 1]:
			number += 1
			middles.append_array(PackedFloat32Array([points[i].x, points[i].y, points[i].z, 0.0]))
		numbers.append(number)
	arrays[Mesh.ARRAY_CUSTOM2] = numbers
	# This tree always keeps its shape, see show_always().
	arrays[Mesh.ARRAY_CUSTOM1] = null
	@warning_ignore("integer_division")
	_rule.set_shader_parameter(&"middles", ImageTexture.create_from_image(Image.create_from_data(middles.size() / 4, 1, false, Image.FORMAT_RGBAF, middles.to_byte_array())))
	@warning_ignore("integer_division")
	print("%s: %d bunches, %d triangles" % [kind, number - FIRST_NUMBER + 1, arrays[Mesh.ARRAY_INDEX].size() / 3])
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
	return made


func _stand(circle: Vector2, step: int) -> Transform3D:
	var angle: float = step * walk_speed / 60.0 / circle.x
	return Transform3D(Basis.IDENTITY, Vector3(sin(angle) * circle.x, eye_height, cos(angle) * circle.x)).looking_at(Vector3(0, circle.y, 0))


func _walk(circle: Vector2, title: String) -> Dictionary:
	var jumps := PackedFloat32Array()
	var clear := PackedFloat32Array()
	var changes := PackedFloat32Array()
	var worst: Dictionary = {step = 0, at = Vector2(0.5, 0.5)}
	var most: float = -1.0
	for step: int in range(1, steps + 1):
		var now: Transform3D = _stand(circle, step)
		var old: Transform3D = _stand(circle, step - 1)
		for i: int in 2:
			_looks[i].get_camera_3d().transform = [now, old][i]
			_numbers[i].get_camera_3d().transform = [now, old][i]
		_rule.set_shader_parameter(&"now_eye", now.origin)
		_rule.set_shader_parameter(&"old_eye", old.origin)
		_rule.set_shader_parameter(&"now_turn", now.basis)
		_rule.set_shader_parameter(&"old_turn", old.basis)
		await RenderingServer.frame_post_draw
		var image: Image = _count.get_texture().get_image()
		image.convert(Image.FORMAT_R8)
		var data: PackedByteArray = image.get_data()
		var many: Dictionary[int, int] = {}
		for flags: int in 16:
			many[flags] = data.count(flags * 16)
		var share := func(flag: int) -> float:
			var sum: int = 0
			for flags: int in many:
				sum += many[flags] if flags & flag else 0
			return 100.0 * sum / maxf(share_base(many), 1.0)
		jumps.append(share.call(2))
		clear.append(share.call(4))
		changes.append(share.call(8))
		if clear[-1] > most:
			most = clear[-1]
			worst = {step = step, at = _where(image)}
	_print_line(title, "jumped", jumps)
	_print_line(title, "jumped, clearly seen", clear)
	_print_line(title, "picture changed", changes)
	var file := FileAccess.open("%s/%s.csv" % [folder, title.replace(" ", "_").replace(",", "")], FileAccess.WRITE)
	for i: int in jumps.size():
		file.store_line("%d,%.4f,%.4f,%.4f" % [i + 1, jumps[i], clear[i], changes[i]])
	return worst


func share_base(many: Dictionary[int, int]) -> float:
	var sum: int = 0
	for flags: int in many:
		sum += many[flags] if flags & 1 else 0
	return sum


func _print_line(title: String, what: String, values: PackedFloat32Array) -> void:
	var sorted: PackedFloat32Array = values.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in values:
		sum += value
	print("SWAP %-32s %-22s worst %6.2f %%  1 in 100 %6.2f  1 in 20 %5.2f  middle %5.2f  mean %5.3f" % [title, what, sorted[-1], sorted[int(sorted.size() * 0.99) - 1], sorted[int(sorted.size() * 0.95) - 1], sorted[sorted.size() >> 1], sum / values.size()])


## The place in the picture where most points have jumped, 0-1.
func _where(image: Image) -> Vector2:
	var best: int = -1
	var at := Vector2(0.5, 0.5)
	var cell: int = small_size.y >> 3
	for y: int in range(0, small_size.y - cell, cell >> 1):
		for x: int in range(0, small_size.x - cell, cell >> 1):
			var data: PackedByteArray = image.get_region(Rect2i(x, y, cell, cell)).get_data()
			var many: int = 0
			for flags: int in [4, 5, 6, 7, 12, 13, 14, 15]:
				many += data.count(flags * 16)
			if many > best:
				best = many
				at = Vector2(x + cell * 0.5, y + cell * 0.5) / Vector2(small_size)
	return at


func _picture(circle: Vector2, step: int, at: Vector2) -> Image:
	_big.get_camera_3d().transform = _stand(circle, step)
	_big.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = _big.get_texture().get_image()
	var from: Vector2i = (Vector2i(at * Vector2(big_size)) - Vector2i.ONE * (part >> 1)).clamp(Vector2i.ZERO, big_size - Vector2i.ONE * part)
	image = image.get_region(Rect2i(from, Vector2i.ONE * part))
	image.convert(Image.FORMAT_RGB8)
	return image


func _save_rows(images: Array[Image], path: String) -> void:
	var sheet := Image.create_empty(moments.size() * (part + 6), ways.size() * (part + 6), false, Image.FORMAT_RGB8)
	for i: int in images.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(images[i], Rect2i(0, 0, part, part), Vector2i(i % moments.size(), i / moments.size()) * (part + 6))
	print(path, " ", error_string(sheet.save_png(path)))
