extends Node
## Open tools/body_look.tscn and press F6. Bodies and clothes from all sides, standing, and
## in a row of running pictures, always with the same camera and light: to compare before
## and after a change. One sheet for every person into .godot/body/, numbers into the log.

@export var output_folder: String = "res://.godot/body"
## Goes in front of the name of every file.
@export var mark: String = "now"
## Outfits of data/outfits.json: first for the man, then for the woman.
@export var men: Array[StringName] = [&"mercenary", &"craftsman"]
@export var women: Array[StringName] = [&"maid", &"blouse"]
@export var cell := Vector2i(340, 680)
## How far the camera goes around the person, radians.
@export var sides: Array[float] = [-0.12, -0.75, -PI * 0.5, PI - 0.35]
## With &"winter" the cloak is worn.
@export var season: StringName = &"summer"
## Seconds a person stands before the picture; every person his own, so that nobody stands alike.
@export var stands: float = 4.0
@export var run_speed: float = 5.2
@export var walk_speed: float = 1.5
## Pictures of one stride, from left heel to left heel.
@export var frames: int = 8
## Films: this many small pictures of both walk and run into a folder, 0 = none.
@export var film_frames: int = 0
@export var distance: float = 5.4
@export var look_height: float = 0.93
@export var measured: int = 400

const STEP: float = 1.0 / 60.0

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _stage := Node3D.new()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	Season.use(season)
	_build_stage()
	for id: StringName in men:
		await _show(id, false)
	for id: StringName in women:
		await _show(id, true)
	get_tree().quit()


func _build_stage() -> void:
	_view.size = cell
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_view.add_child(_stage)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.36, 0.40, 0.42)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.90, 0.93, 1.0)
	air.ambient_light_energy = 0.42
	air.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.tonemap_white = 6.0
	_camera.environment = air
	_camera.fov = 23.0
	_stage.add_child(_camera)
	_camera.look_at_from_position(Vector3(0, look_height + 0.10, -distance), Vector3(0, look_height, 0))
	_lamp(Vector3(-1.9, 2.9, -3.2), Color(1.0, 0.93, 0.83), 2.5, true)
	_lamp(Vector3(3.0, 1.7, -2.4), Color(0.72, 0.82, 1.0), 0.75, false)
	_lamp(Vector3(1.5, 2.7, 3.0), Color(1.0, 0.93, 0.83), 2.0, false)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.20, 0.21, 0.19)
	paint.roughness = 1.0
	plane.material = paint
	ground.mesh = plane
	_view.add_child(ground)


func _lamp(from: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var one := SpotLight3D.new()
	one.light_color = color
	one.light_energy = energy
	one.spot_range = 9.0
	one.spot_angle = 32.0
	one.spot_attenuation = 0.6
	one.shadow_enabled = shadow
	one.shadow_blur = 1.5
	_stage.add_child(one)
	one.look_at_from_position(from, Vector3(0, 1.0, 0))


func _show(id: StringName, woman: bool) -> void:
	var look: FigureLook = person(id, woman)
	var figure := Figure.new()
	figure.look = look
	figure.exposed = 0.0
	figure.animate_itself = false
	figure.motion_seed = absi(hash(id)) % 1000
	var began: int = Time.get_ticks_usec()
	_view.add_child(figure)
	var built: float = (Time.get_ticks_usec() - began) / 1000.0
	figure.motion.gestures = false
	var name_of: String = "%s_%s_%s" % [mark, "woman" if woman else "man", id]
	var sheet := Image.create_empty(cell.x * maxi(sides.size(), frames), cell.y * 5, false, Image.FORMAT_RGB8)
	_advance(figure, stands, 0.0)
	for i: int in sides.size():
		await _take(figure, sides[i], sheet, Vector2i(i, 0))
	for k: int in 4:  # walk from the side and three quarters, run the same
		await _stride(figure, walk_speed if k < 2 else run_speed, -PI * 0.5 + (0.0 if k % 2 == 0 else 0.75), sheet, k + 1)
	for k: int in 2 if film_frames > 0 else 0:
		await _film(figure, walk_speed if k == 0 else run_speed, "%s_%s" % [name_of, ["walk", "run"][k]])
	sheet.save_png(output_folder.path_join(name_of + ".png"))
	began = Time.get_ticks_usec()
	for i: int in measured:
		figure.position.z -= run_speed * STEP
		figure.animate(STEP)
	print("%s %s: %d triangles of the body, %d of the whole person, %d parts, %d bones, built in %.0f ms, %.3f ms to move" % [mark, id, _triangles(figure._body), _all_triangles(figure), figure._bones.get_child_count(),
		figure._bones.get_bone_count(), built, (Time.get_ticks_usec() - began) / 1000.0 / measured])
	figure.free()


static func person(id: StringName, woman: bool) -> FigureLook:
	var look := FigureLook.new()
	var form: Dictionary = OwnPerson.FIRST_BODY[woman]
	look.woman = woman
	look.own_face = 0.0
	look.face = form[&"face"]
	look.skin = form[&"skin"]
	look.hair_style = form[&"hair_style"]
	look.hair = form[&"hair"]
	look.eyes = form[&"eyes"]
	look.height = form[&"height"]
	look.stoutness = form[&"build"]
	var wear: Dictionary = OwnPerson.outfit(id).wear
	for what: String in wear:
		look.set(what, OwnPerson._value(what, wear[what]))
	if look.has_long_skirt():
		look.hose_left = look.main_color * 0.85
		look.hose_right = look.hose_left
	return look


func _advance(figure: Figure, seconds: float, speed: float) -> void:
	figure.motion.velocity = Vector3(0, 0, -speed)
	for i: int in roundi(seconds / STEP):
		figure.position.z -= speed * STEP
		figure.animate(STEP)


## One whole stride in even steps.
func _stride(figure: Figure, speed: float, around: float, sheet: Image, row: int) -> void:
	_advance(figure, 2.0, speed)
	while figure.motion.feet.phase > 0.12:
		_advance(figure, STEP, speed)
	var from: float = figure.motion.feet.phase
	for i: int in frames:
		while i > 0 and fposmod(figure.motion.feet.phase - from, TAU) < TAU * i / frames:
			_advance(figure, STEP, speed)
		await _take(figure, around, sheet, Vector2i(i, row))


## Every second picture of the movement, 30 a second.
func _film(figure: Figure, speed: float, name_of: String) -> void:
	_advance(figure, 2.0, speed)
	for i: int in film_frames:
		_advance(figure, STEP * 2.0, speed)
		var one := Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGB8)
		await _take(figure, -PI * 0.5 + 0.45, one, Vector2i.ZERO)
		one.save_png(output_folder.path_join("%s_%02d.png" % [name_of, i]))


func _take(figure: Figure, around: float, sheet: Image, at: Vector2i) -> void:
	_stage.transform = Transform3D(Basis(Vector3.UP, around), Vector3(0, 0, figure.position.z))
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var picture: Image = _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, cell), at * cell)


func _all_triangles(figure: Figure) -> int:
	var all: int = 0
	for part: Node in figure._bones.get_children():
		if part is MeshInstance3D:
			all += _triangles(part)
	return all


func _triangles(part: MeshInstance3D) -> int:
	var all: int = 0
	for i: int in part.mesh.get_surface_count():
		all += floori(((part.mesh as ArrayMesh).surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0)
	return all
