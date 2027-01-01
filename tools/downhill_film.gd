extends Node
## Open tools/downhill_film.tscn and press F6 (needs a window). Runs and walks down three
## slopes of the valley, straight and across, seen from the side. Every second step of the
## physics becomes a picture (30 a second) in `into`; start Godot with --fixed-fps 60.

## Name, where on the map, way downhill.
@export var slopes: Array = [["10 deg", Vector2(-35.5, -377.6), Vector2(-0.999, 0.050)], ["20 deg", Vector2(108, -96), Vector2(-0.921, 0.390)], ["30 deg", Vector2(56, -260), Vector2(0.099, 0.995)]]
## Name, keys, turned from straight down, degrees.
@export var ways: Array = [["run", "run move_forward", 0.0], ["walk", "move_forward:0.5", 0.0], ["run across", "run move_forward", 65.0]]
@export var seconds: float = 2.4
## Pictures until the valley stands and the player has woken up.
@export var wait_frames: int = 240
@export_dir var into: String = "res://.godot/downhill"
@export var beside: float = 4.6

var player: Player
var _eye := Camera3D.new()
var _aside := Vector3.RIGHT
var _taken: int = 0


func _ready() -> void:
	Options.for_tools = true
	Options.remembers = false
	HowTo.at_boards = false
	get_window().size = Vector2i(800, 600)
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	player = world.get_node(^"Player")
	player.get_node(^"CameraRig").set("follows_ways", false)
	add_child(_eye)
	_eye.fov = 32.0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(into))
	get_viewport().disable_3d = true  # much faster while nothing is to be seen
	for i: int in wait_frames:
		await get_tree().physics_frame
	for slope: Array in slopes:
		for way: Array in ways:
			await _go(slope, way)
	get_tree().quit()


func _go(slope: Array, way: Array) -> void:
	var at: Vector2 = slope[1]
	var down: Vector2 = slope[2]
	if float(way[2]) != 0.0:  # across the slope that is really there
		down = _downhill(at).rotated(deg_to_rad(way[2]))
	player.put_at(Vector3(at.x, TerrainShape.shared().height_at(at.x, at.y) + 0.05, at.y), atan2(-down.x, -down.y))
	# Seen from the side where the land falls away or lies level.
	_aside = Vector3(-down.y, 0, down.x) * (1.0 if float(way[2]) == 0.0 else -1.0)
	if Vector3(slope[2].x, 0, slope[2].y).dot(_aside) < -0.01:
		_aside = -_aside
	_eye.make_current()
	print("      at %s, wanted %s" % [player.global_position, at])
	for i: int in 50:
		await get_tree().physics_frame
	for key: String in (way[1] as String).split(" "):
		Input.action_press(key.get_slice(":", 0), key.get_slice(":", 1).to_float() if ":" in key else 1.0)
	get_viewport().disable_3d = false
	print("PART %s %s %d" % [slope[0], way[0], _taken])
	var from: Vector3 = player.global_position
	var flying: int = 0
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame
		flying += 1 if player._flying else 0
		if i % 2 == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [into, _taken], 0.92)
			_taken += 1
	get_viewport().disable_3d = true
	var gone: Vector3 = player.global_position - from
	print("      %.1f m on, %.1f m down, %.1f m/s at the end, %d of %d steps in the air" % [Vector2(gone.x, gone.z).length(), -gone.y, player.velocity.length(), flying, int(seconds * 60.0)])
	for key: String in ["run", "move_forward"]:
		Input.action_release(key)


## Straight down, measured over the next metres around that place.
func _downhill(at: Vector2) -> Vector2:
	var land: TerrainShape = TerrainShape.shared()
	var far: float = 5.0
	return Vector2(land.height_at(at.x - far, at.y) - land.height_at(at.x + far, at.y), land.height_at(at.x, at.y - far) - land.height_at(at.x, at.y + far)).normalized()


func _process(_delta: float) -> void:
	if player == null or not _eye.is_inside_tree():
		return
	var heart: Vector3 = Smooth.place(player) + Vector3.UP * 0.85
	var eye: Vector3 = heart + _aside * beside
	eye.y = maxf(eye.y, TerrainShape.shared().height_at(eye.x, eye.z) + 0.7)
	_eye.global_position = eye
	_eye.look_at(heart)
