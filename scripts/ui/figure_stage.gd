class_name FigureStage
extends SubViewportContainer
## One person, large, in good light of their own, whatever weather it is outside. The
## right stick or the mouse turns them; the picture goes close to the face or shows all.
## A new look is drawn in a thread and takes the place of the old one when it is ready.

@export var backdrop := Color(0.120, 0.135, 0.150)
## Light on the wall behind.
@export var glow := Color(0.390, 0.410, 0.400)
@export var floor_color := Color(0.200, 0.195, 0.185)
## Three soft lamps: from the front left, from the right, from behind.
@export var lamp := Color(1.0, 0.93, 0.83)
@export var lamp_energy: float = 2.5
@export var fill := Color(0.72, 0.82, 1.0)
@export var fill_energy: float = 0.75
@export var edge_energy: float = 2.4
@export var ambient_energy: float = 0.32
## Distance of the camera and height it looks at: whole person, face.
@export var whole := Vector2(5.4, 0.90)
@export var close := Vector2(1.75, 1.55)
@export var turn_speed: float = 2.4
## A little to the side: a face is nicest at a small angle.
@export var first_turn: float = -0.24

## Shows the face large.
var near: bool = false
var figure: Figure

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _turn: float = 0.0
var _goal: float = 0.0
var _in: float = 0.0
var _task: int = -1
var _drawing: Figure
var _next: FigureLook


func _init() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_PASS
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	_goal = first_turn
	_turn = first_turn


func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = backdrop
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.90, 0.93, 1.0)
	environment.ambient_light_energy = ambient_energy
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 6.0
	_camera.environment = environment
	_camera.fov = 26.0
	_view.add_child(_camera)
	_lamp(Vector3(-1.9, 2.9, -3.2), lamp, lamp_energy, true)
	_lamp(Vector3(3.0, 1.7, -2.4), fill, fill_energy, false)
	_lamp(Vector3(1.5, 2.7, 3.0), lamp, edge_energy, false)
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.78
	disc.bottom_radius = 0.80
	disc.height = 0.05
	disc.radial_segments = 96
	var paint := StandardMaterial3D.new()
	paint.albedo_color = floor_color
	paint.roughness = 1.0
	disc.material = paint
	ground.mesh = disc
	ground.position.y = -0.03
	_view.add_child(ground)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_drawing.free()


func _lamp(from: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var one := SpotLight3D.new()
	one.light_color = color
	one.light_energy = energy
	one.spot_range = 9.0
	one.spot_angle = 32.0
	one.spot_attenuation = 0.6
	one.shadow_enabled = shadow
	one.shadow_blur = 2.0
	one.light_size = 0.25 if shadow else 0.0
	_view.add_child(one)
	one.look_at_from_position(from, Vector3(0, 1.0, 0))


func show_look(look: FigureLook) -> void:
	_next = look
	if figure == null:
		_draw_next()
		WorkerThreadPool.wait_for_task_completion(_task)
		_take_over()


## True while a new look is not to be seen yet.
func is_drawing() -> bool:
	return _task >= 0 or _next != null


func _draw_next() -> void:
	_drawing = Figure.new()
	_drawing.look = _next
	_drawing.exposed = 0.0
	_next = null
	_task = WorkerThreadPool.add_task(_drawing.draw)


func _take_over() -> void:
	_task = -1
	if figure != null:
		figure.free()
	figure = _drawing
	_drawing = null
	figure.rotation.y = _turn
	_view.add_child(figure)
	# Nobody can hit a picture.
	figure.remove_from_group(Hit.GROUP)


func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_take_over()
	if _task < 0 and _next != null:
		_draw_next()
	_goal -= Input.get_axis(&"look_left", &"look_right") * turn_speed * delta
	_turn = lerpf(_turn, _goal, 1.0 - exp(-12.0 * delta))
	_in = lerpf(_in, 1.0 if near else 0.0, 1.0 - exp(-7.0 * delta))
	if figure == null:
		return
	figure.rotation.y = _turn
	var tall: float = figure.look.height
	var where: Vector2 = whole.lerp(Vector2(close.x, close.y * tall), _in)
	_camera.look_at_from_position(Vector3(0, where.y + 0.10 * (1.0 - _in), -where.x), Vector3(0, where.y, 0))


## The face looks at the camera again.
func face_front() -> void:
	_goal = roundf((_goal - first_turn) / TAU) * TAU + first_turn


func _gui_input(event: InputEvent) -> void:
	var move := event as InputEventMouseMotion
	if move != null and move.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_goal += move.relative.x * 0.010
		accept_event()
