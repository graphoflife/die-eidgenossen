extends Node
## Pictures of the land as a flier between two places sees it, from fixed spots.
## Each spot: Swiss coordinates, metres over the ground, direction in degrees
## (0 = north, 90 = east), pitch in degrees.

@export var spots: Array[Dictionary] = [
	{"name": "engelberg", "at": Vector2(673500, 189000), "over": 260.0, "turn": 170.0, "pitch": -8.0},
	{"name": "titlis", "at": Vector2(676500, 184500), "over": 200.0, "turn": 200.0, "pitch": -6.0},
	{"name": "mythen", "at": Vector2(691000, 208500), "over": 250.0, "turn": 60.0, "pitch": -4.0},
	{"name": "emmental", "at": Vector2(630000, 205000), "over": 150.0, "turn": 200.0, "pitch": -8.0},
]
@export var folder: String = "res://.godot/land_pics/stream"
@export var prefix: String = ""
@export var year: int = 1478
@export var season: StringName = &"summer"
@export var hour: float = 10.0
@export var weather: StringName = &"clear"
## 0 = only the heights every 100 metres, everywhere.
@export var middle_counts: float = 1.0
## false = without the measured heights every 2 m, to compare.
@export var true_heights: bool = true
## false = woods, rock and meadows only by the old rules.
@export var true_cover: bool = true
@export var limit: float = 145.0

var _player: Player
var _stream: WorldStream


func _ready() -> void:
	Options.for_tools = true
	TrueHeights.is_wanted = true_heights
	CoverMap.is_wanted = true_cover
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_watch()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(hour)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(weather)
	OpenShape.choose(Vector2(647000, 199000))
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(1.5).timeout
	_player = get_tree().get_first_node_in_group(&"player")
	_stream = Journey.stream
	_stream.is_on = true
	Flying.toggle(_player)
	_player.visible = false
	var land: SwissLand = (TerrainShape.shared() as TrueShape).land
	land.middle_counts = middle_counts
	_leap(Vector3(0, 700, TerrainShape.HALF + 400.0))
	_stream.leave()
	while _stream.state != WorldStream.State.AWAY:
		if _stream.state == WorldStream.State.HOME:
			_stream.leave()  # says "ask again" while the shores are still on their way
		await get_tree().process_frame
	_stream.land.far_land.material().set_shader_parameter(&"middle_share", middle_counts)
	for spot: Dictionary in spots:
		await _look(spot)
	print("stream look: done")
	Journey.farewell.quit()


func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("not in time")
	get_tree().quit(1)


func _look(spot: Dictionary) -> void:
	await _stand(spot)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s%s.jpg" % [folder, prefix, spot.name], 0.92)


## There, with everything around that belongs to it.
func _stand(spot: Dictionary) -> void:
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector2 = shape.from_swiss(spot.at)
	_leap(Vector3(at.x, shape.compute_height(at.x, at.y) + float(spot.over), at.y))
	var rig: Node3D = _player.get_node(^"CameraRig")
	rig.set("yaw", -deg_to_rad(spot.turn))
	rig.set("pitch", deg_to_rad(spot.pitch))
	rig.call(&"snap")
	for i: int in 5:
		await get_tree().process_frame
	# From the same spot, only higher, no new relief is painted.
	var relief: int = _stream.land.relief.shown if _stream.land.relief._is_old() else -1
	var began: int = Time.get_ticks_msec()
	while (_is_waiting_for_heights() and Time.get_ticks_msec() < began + 25000) or not _stream.land.squares.is_complete() or _stream.land.relief.shown <= relief or not _stream.land.wide_towns.visible or not _stream.land.wide_towns.is_filled():
		_stream._slow_for = 0.0
		await get_tree().process_frame
	print("%s: %d towns, %d houses, empty %s" % [spot.name, _stream.land.wide_towns.count(), _stream.land.wide_towns.houses(), _stream.land.wide_towns.empty_towns()])


## Until the tiles are there, have faded in, and the relief has been painted out of them.
func _is_waiting_for_heights() -> bool:
	var layers: TrueLayers = _stream.land.far_land.true_layers()
	var cover: CoverLayers = _stream.land.far_land.cover_layers()
	return cover != null and not cover.is_complete() or layers != null and (not layers.is_complete() or _stream.land.relief._is_old() or _stream.land.relief._busy)


func _leap(to: Vector3) -> void:
	_player.global_position = to
	_player.get_node(^"CameraRig").call(&"snap")
	(_player.other_way as Flying)._flight = Vector3.ZERO


func _process(_delta: float) -> void:
	# Hangs still, and yet no place opens below.
	if _stream != null:
		_stream._slow_for = 0.0
