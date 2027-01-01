extends Node
## Open tools/howto_lab_look.tscn and press F6. Takes the moving pictures of the
## cards "sliding", "driving", "boating", "dolphin", "acrobat" and the two of the wingsuit in the lab into
## assets/howto/. The window must be visible. tools/howto_look.gd does the others.

@export var output_folder: String = "res://assets/howto"
@export var pictures: int = 8
## Only these; empty = all.
@export var only: Array[String] = []
@export var quality: float = 0.72

var _hall: LabHall
var _player: Player
var _eye := Camera3D.new()
## So the hand turns the view, radians each second.
var _view_turns := Vector2.ZERO
var _from := Vector3.ZERO
var _looks_at: float = 0.9


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	get_window().size = Vector2i(1280, 720)
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	_hall = get_tree().get_first_node_in_group(&"lab")
	_player = get_tree().get_first_node_in_group(&"player")
	_eye.fov = 46.0
	_eye.far = 3000.0
	add_child(_eye)
	for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is CanvasLayer:
			(node as CanvasLayer).hide.call_deferred())
	await _wait(1.0)
	for card: String in ["sliding", "driving", "driving_new", "boating", "dolphin", "acrobat", "wingsuit", "wingsuit_dive", "aeroplane", "aeroplane_b", "helicopter", "helicopter_b", "jet", "jet_b"]:
		if only.is_empty() or card in only:
			await call("_" + card)
	get_tree().quit()


func _process(delta: float) -> void:
	if _view_turns != Vector2.ZERO:
		_player.get_node(^"CameraRig").call("_turn", _view_turns * delta)
	if _from == Vector3.ZERO:
		return
	_eye.global_position = _player.global_position + _from
	_eye.look_at(_player.global_position + Vector3.UP * _looks_at)


## Over the jump.
func _sliding() -> void:
	_hall.go_to(&"snow")
	await _wait(0.6)
	_hall.choose(&"snow", &"alpine")
	_hall.lane(&"snow").call("start")
	_look(Vector3(-4.6, 0.5, 2.6), 0.9)
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.velocity.length() > 9.0, 12.0)
	Input.action_release(&"move_forward")
	await _until(func() -> bool: return _player.global_position.z > LabHill.z_of(LabHill.JUMP.x - 17.0), 30.0)
	Input.action_press(&"jump")
	await _until(func() -> bool: return _player.global_position.z > LabHill.z_of(LabHill.JUMP.x - 4.0), 3.0)
	_series("sliding", 7.0)
	await _until(func() -> bool: return _player.global_position.z > LabHill.z_of(LabHill.JUMP.x - 0.8), 3.0)
	Input.action_release(&"jump")
	await _wait(1.6)
	_player.on_foot()


## A slide through a bend.
func _driving() -> void:
	await _drives(&"old", "driving", &"jump")


## The electric one: round the bend without sliding.
func _driving_new() -> void:
	await _drives(&"new", "driving_new", &"run")


func _drives(version: StringName, card: String, with: StringName) -> void:
	_hall.go_to(&"car")
	await _wait(0.6)
	_hall.lane(&"car").choose_version(version)
	var car: Car = _hall.lane(&"car").get("car")
	_player.go_by(Driving.new(car))
	_look(Vector3(-5.6, 2.6, -5.6), 0.5)
	await _wait(1.2)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _until(func() -> bool: return car.velocity.length() > 17.0, 8.0)
	Input.action_press(&"move_left")
	Input.action_press(with)
	await _wait(0.25)
	await _series(card, 7.0)
	_release()
	_player.on_foot()


## The ramp in the lake.
func _boating() -> void:
	_hall.go_to(&"boat")
	await _wait(0.6)
	var lane: LabLane = _hall.lane(&"boat")
	var boat: MotorBoat = lane.get("boat")
	_player.go_by(Driving.new(boat))
	await _wait(0.8)
	_look(Vector3(-9.5, 1.6, -5.5), 0.5)
	boat.put_at(lane.global_position + Vector3(0, LabLake.LEVEL, -70.0), 0.0)
	boat.velocity = Vector3(0, 0, -19.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _until(func() -> bool: return boat.position.z < -106.0, 6.0)
	await _series("boating", 7.0)
	_release()
	_player.on_foot()


func _wingsuit() -> void:
	await _fly(&"glide", 200.0, 6.5, &"", Vector3(2.0, 3.0, -4.0))
	await _series("wingsuit", 7.0)
	_release()
	_player.on_foot()


func _wingsuit_dive() -> void:
	await _fly(&"dive", 66.0, 60.0, &"move_forward", Vector3(4.2, 2.6, -3.4))
	await _wait(0.5)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await _series("wingsuit_dive", 7.0)
	_release()
	_player.on_foot()


## Over somebody in need: the rope goes down.
func _helicopter() -> void:
	var craft: Helicopter = await _in_helicopter(&"easy")
	var person: RescuePerson = _hall.lane(&"helicopter").get("person")
	craft.put_at(person.global_position + Vector3(-1.4, 11.0, 0.6), 0.0)
	_carry(craft)
	_look(Vector3(11.0, -3.0, 15.0), -3.5)
	await _wait(0.6)
	craft.trick(1.0)
	await _wait(0.35)
	await _series("helicopter", 3.2)
	_out_of(craft)


func _helicopter_b() -> void:
	var craft: Helicopter = await _in_helicopter(&"feeling")
	craft.put_at(_hall.lane(&"helicopter").to_global(Vector3(20, 24, -40)), 0.0)
	_carry(craft)
	_look(Vector3(10.0, 2.5, 12.0), 1.6)
	Input.action_press(&"move_forward")
	await _wait(0.2)
	await _series("helicopter_b", 3.0)
	_out_of(craft)


func _carry(craft: Helicopter) -> void:
	craft.flying = true
	craft.air_time = 5.0
	craft.turning = 1.0


func _in_helicopter(version: StringName) -> Helicopter:
	_hall.go_to(&"helicopter")
	_hall.choose(&"helicopter", version)
	var lane: LabLane = _hall.lane(&"helicopter")
	await _wait(2.0)
	lane.call("start")
	await _wait(0.8)
	return lane.get("craft")


## Rolls over the grass and rises.
func _aeroplane() -> void:
	var plane: Aeroplane = await _in_plane(&"easy", Vector3(-62, 0, -20), Vector3(7.0, 2.6, 11.5))
	plane.flying = false
	plane.put_at(plane.global_position, 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.4)
	await _series("aeroplane", 2.6)
	_out_of(plane)


func _aeroplane_b() -> void:
	var plane: Aeroplane = await _in_plane(&"feeling", Vector3(70, 40, -500), Vector3(5.0, 3.0, 11.5))
	plane.throttle = 0.9
	Input.action_press(&"move_left")
	await _wait(0.12)
	await _series("aeroplane_b", 7.0)
	_out_of(plane)


## Flown by the mouse: the view goes to the left and up, and the jet after it.
func _jet() -> void:
	var jet: Jet = await _in_jet(&"easy", Vector3(-20, 45, -430), Vector3(9.0, 3.0, 17.0))
	Input.action_press(&"run")
	await _wait(0.3)
	_view_turns = Vector2(1.5, 0.35)
	await _wait(0.15)
	await _series("jet", 7.0)
	_view_turns = Vector2.ZERO
	_out_of(jet)


## A loop.
func _jet_b() -> void:
	var jet: Jet = await _in_jet(&"feeling", Vector3(0, 70, -300), Vector3(16.0, 4.0, 14.0))
	jet.nose = -1.0
	jet.trick(1.0)
	await _series("jet_b", 3.0)
	_out_of(jet)


func _in_jet(version: StringName, at: Vector3, eye: Vector3) -> Jet:
	_hall.go_to(&"jet")
	_hall.choose(&"jet", version)
	var lane: LabLane = _hall.lane(&"jet")
	await _wait(2.0)
	lane.call("start")
	await _wait(0.8)
	var jet: Jet = lane.get("jet")
	jet.put_at(at + Vector3(lane.position.x, 0, 0), 0.0)
	jet.flying = true
	jet.pace = 90.0
	_look(eye, 1.5)
	return jet


func _in_plane(version: StringName, at: Vector3, eye: Vector3) -> Aeroplane:
	_hall.go_to(&"aeroplane")
	_hall.choose(&"aeroplane", version)
	var lane: LabLane = _hall.lane(&"aeroplane")
	await _wait(2.0)
	lane.call("start")
	await _wait(0.8)
	var plane: Aeroplane = lane.get("plane")
	plane.put_at(at + Vector3(lane.position.x, 0, 0), 0.0)
	plane.flying = true
	plane.pace = 30.0
	_look(eye, 1.5)
	return plane


func _out_of(plane: Aircraft) -> void:
	_release()
	_player.on_foot()
	plane.go_home()


## In the air over the gully, so many metres down and over the ground.
func _fly(version: StringName, down: float, over: float, key: StringName, eye: Vector3) -> void:
	_hall.go_to(&"wingsuit")
	_hall.choose(&"wingsuit", version)
	var lane: LabLane = _hall.lane(&"wingsuit")
	await _wait(2.0)
	lane.call("start")
	var suit := WingSuit.new(WingSuit.Kind.GLIDE if version == &"glide" else WingSuit.Kind.DIVE)
	_player.global_position = Vector3(lane.position.x + WingMountain.bend(down), WingMountain.height(WingMountain.bend(down), down) + over, WingMountain.z_of(down))
	_player.go_by(suit)
	suit.yaw = PI
	suit.pace = 27.0
	_look(eye, 0.9)
	if key != &"":
		Input.action_press(key)
	await _wait(0.6)


func _dolphin() -> void:
	_hall.go_to(&"swim")
	_hall.choose(&"swim", &"dolphin")
	await _wait(0.5)
	var lane: LabLane = _hall.lane(&"swim")
	_player.put_at(lane.global_position + Vector3(0, LabBasin.LEVEL - 1.8, -14.0), 0.0)
	_player.get_node(^"CameraRig").set("yaw", 0.0)
	_look(Vector3(6.4, 1.9, -1.0), 0.8)
	await _wait(0.6)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(1.6)
	await _series("dolphin", 6.0)
	_release()


## A leap over the wide gap, and one more in the air.
func _acrobat() -> void:
	_hall.go_to(&"moves")
	_hall.choose(&"moves", &"acrobat")
	await _wait(0.5)
	var lane: LabLane = _hall.lane(&"moves")
	_player.put_at(lane.global_position + Vector3(0, 3.05, -69.8), 0.0)
	_player.get_node(^"CameraRig").set("yaw", 0.0)
	_look(Vector3(5.4, 1.6, -1.2), 1.0)
	await _wait(0.4)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _until(func() -> bool: return _player.global_position.z < lane.global_position.z - 73.6, 3.0)
	_series("acrobat", 7.0)
	for i: int in 2:
		Input.action_press(&"jump")
		await _wait(0.1)
		Input.action_release(&"jump")
		await _wait(0.32)
	await _wait(1.2)
	_release()


func _look(from: Vector3, at: float) -> void:
	_from = from
	_looks_at = at
	_eye.make_current()


func _series(id: String, per_second: float) -> void:
	var made: Array[Image] = []
	for i: int in pictures:
		await RenderingServer.frame_post_draw
		made.append(get_viewport().get_texture().get_image())
		await _wait(1.0 / per_second)
	for i: int in made.size():
		made[i].resize(960, 540, Image.INTERPOLATE_LANCZOS)
		made[i].save_webp(output_folder.path_join("%s_%d.webp" % [id, i + 1]), true, quality)
	print("saved ", id)


func _release() -> void:
	for key: StringName in [&"move_forward", &"move_back", &"move_left", &"run", &"jump"]:
		Input.action_release(key)


func _until(done: Callable, longest: float) -> void:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
