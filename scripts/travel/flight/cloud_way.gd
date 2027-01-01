class_name CloudWay
extends Node
## The journey to or from a place that is nowhere in Switzerland: practice world
## and title. Cloud closes around the camera, wanders past while the next place is
## built, and opens again above the traveller. No line, no map.

@export var close_seconds: float = 1.7
@export var open_seconds: float = 2.6
## Walking on over a border.
@export var short_close_seconds: float = 0.7
@export var short_open_seconds: float = 1.3
## The eye rises and sinks by so much, metres.
@export var lift: float = 16.0
## How fast the wisps wander past, per second.
@export var pace: float = 0.10

const BRIGHT := Vector3(0.86, 0.87, 0.88)
const SHADE := Vector3(0.50, 0.55, 0.62)

## Did the time of day run before the journey? Whoever stopped it finds it stopped.
var _time_ran: bool = true
var loader := PlaceLoader.new()
var _camera := Camera3D.new()
var _cloud := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _from := Transform3D.IDENTITY
## The eye of the traveller who already walks while the cloud opens. null = the camera stands still.
var _eye: Camera3D
var _seconds: float = 0.0
## 0 = clear, 1 = nothing but cloud.
var _closed: float = 0.0:
	set(now):
		_closed = now
		_paint.set_shader_parameter(&"thick", smoothstep(0.0, 0.6, now))
		_paint.set_shader_parameter(&"closed", smoothstep(0.45, 1.0, now))
		_cloud.visible = now > 0.001
var _hidden: Array[CanvasLayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the eye has moved in this picture.
	process_priority = 100
	add_child(loader)
	add_child(_camera)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_paint.shader = preload("res://shaders/flight_cloud.gdshader")
	_paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_paint.set_shader_parameter(&"bright", BRIGHT)
	_paint.set_shader_parameter(&"shade", SHADE)
	_paint.render_priority = 100
	_cloud.mesh = quad
	_cloud.material_override = _paint
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud.custom_aabb = AABB(Vector3.ONE * -1.0e6, Vector3.ONE * 2.0e6)
	add_child(_cloud)
	_closed = 0.0


func _process(delta: float) -> void:
	_seconds += delta
	_paint.set_shader_parameter(&"way", _seconds * pace + 5.0)
	if is_instance_valid(_eye):
		_from = _eye.global_transform
		_camera.fov = _eye.fov
		_lift_camera()


func _lift_camera() -> void:
	_camera.global_transform = _from.translated(Vector3.UP * lift * _closed * _closed)


## Closes the cloud and takes the old scene away.
func leave(shortly: bool = false) -> void:
	if shortly:
		close_seconds = short_close_seconds
		open_seconds = short_open_seconds
		lift = 0.0
	var old: Node = get_tree().current_scene
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye != null:
		_from = eye.global_transform
		_camera.fov = eye.fov
		_camera.far = eye.far
	_camera.global_transform = _from
	_camera.make_current()
	if old != null:
		_hide_words(old)
	Prompt.visible = false
	await _drift(0.0, 1.0, close_seconds)
	if old != null:
		if old.has_method(&"greet"):
			await loader.take_down(old)
		else:
			await _let_it_stop()
			get_tree().unload_current_scene()
			await get_tree().process_frame
			await get_tree().process_frame
	TerrainShape.between = null
	Prompt.clear()
	_time_ran = DayClock.running
	DayClock.running = false


## Everything that was handed to the other cores until now has had its turn.
func _pool_is_free() -> void:
	var last: int = WorkerThreadPool.add_task(func() -> void: pass, true, "pool is free")
	while not WorkerThreadPool.is_task_completed(last):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(last)


## The title may still be building its picture. It ends after the part in work, and the
## cloud wanders on meanwhile: whoever frees it at once waits for that without a picture.
func _let_it_stop() -> void:
	var others: Array[Node] = get_tree().get_nodes_in_group(PlaceLoader.GROUP).filter(func(one: Node) -> bool: return one != loader)
	for one: PlaceLoader in others:
		one.stop()
	while not LandLoader.is_done() or others.any(func(one: PlaceLoader) -> bool: return is_instance_valid(one) and one.is_working()):
		await get_tree().process_frame


## False if the place could not be opened.
func arrive(trip: Trip, scene: String) -> bool:
	loader.fetch(scene)
	trip.change_time()
	trip.choose_land()
	await loader.build(trip.to)
	if loader.place == null:
		return false
	_hidden.clear()
	# Nothing moves yet. The physics would only stand in line behind what the graphics card
	# prepares for the new parts, and the cloud with it.
	PhysicsServer3D.set_active(false)
	await loader.put_up(_before)
	await _pool_is_free()
	PhysicsServer3D.set_active(true)
	_hide_words(loader.place)
	loader.show_up()
	DayClock.running = _time_ran
	if trip.hour >= 0.0:
		DayClock.set_hours(trip.hour)
	Journey.begin_card(loader.place)
	# Keys pressed while there is nothing but cloud do nothing: the traveller sleeps, only the eye
	# behind them already finds its place.
	var player: Player = loader.place.get_node(^"Player")
	var rig: Node = player.get_node(^"CameraRig")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	rig.process_mode = Node.PROCESS_MODE_ALWAYS
	await loader.wake()
	var eye: Camera3D = rig.find_children("*", "Camera3D", true, false)[0]
	for i: int in 6:
		await get_tree().process_frame
	_camera.far = eye.far
	_eye = eye
	rig.process_mode = Node.PROCESS_MODE_INHERIT
	player.process_mode = Node.PROCESS_MODE_INHERIT
	await _drift(1.0, 0.0, open_seconds)
	_eye = null
	eye.make_current()
	for layer: CanvasLayer in _hidden:
		if is_instance_valid(layer):
			layer.visible = true
	Prompt.visible = true
	return true


func _before(part: Node) -> void:
	if part.name != &"Player":
		return
	loader.place.call(&"greet", part)
	_camera.make_current.call_deferred()


## amount of cloud from .. to; the eye is highest where the cloud is thickest.
func _drift(from: float, to: float, seconds: float) -> void:
	var gone: float = 0.0
	while gone < seconds:
		gone += minf(get_process_delta_time(), 0.05)
		var now: float = lerpf(from, to, smoothstep(0.0, 1.0, gone / seconds))
		_closed = now
		_lift_camera()
		if not _camera.current:
			_camera.make_current()
		await get_tree().process_frame


func _hide_words(place: Node) -> void:
	for layer: Node in place.find_children("*", "CanvasLayer", true, false):
		if (layer as CanvasLayer).visible:
			(layer as CanvasLayer).visible = false
			_hidden.append(layer)
