extends "res://tools/stream_look.gd"
## Pictures of the clouds from fixed spots over real land: from below, beside, inside and above.
## As stream_look, and each spot may also name "height" (metres above the sea instead of "over"),
## "weather", "hour" and "fire" (burning sky, 0-1). Needs a window.

## So many pictures until the clouds have settled.
@export var settle_frames: int = 24
## At most so long until the land around stands; far towns and gullies may be missing, seconds.
@export var land_wait: float = 5.0
## Only spots whose name contains one of these; empty = all.
@export var only: Array[String] = []


func _look(spot: Dictionary) -> void:
	if not only.is_empty() and not only.any(func(part: String) -> bool: return String(spot.name).contains(part)):
		return
	if spot.has("season"):
		Season.use(spot.season)
	Weather.jump_to(spot.get("weather", weather))
	DayClock.set_hours(spot.get("hour", hour))
	Weather.burning.override = spot.get("fire", -1.0)
	var ready: Dictionary = spot.duplicate()
	if spot.has("height"):
		var land: SwissLand = (TerrainShape.shared() as TrueShape).land
		ready.over = float(spot.height) - land.height_at(spot.at.x, spot.at.y)
	await _stand(ready)
	for i: int in settle_frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s%s.jpg" % [folder, prefix, spot.name], 0.9)


## There, but without waiting for everything that belongs to it: the clouds matter here.
func _stand(spot: Dictionary) -> void:
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector2 = shape.from_swiss(spot.at)
	_leap(Vector3(at.x, shape.compute_height(at.x, at.y) + float(spot.over), at.y))
	var rig: Node3D = _player.get_node(^"CameraRig")
	rig.set("yaw", -deg_to_rad(spot.turn))
	rig.set("pitch", deg_to_rad(spot.pitch))
	rig.call(&"snap")
	var until: int = Time.get_ticks_msec() + int(land_wait * 1000.0)
	for i: int in 5:
		await get_tree().process_frame
	while not _stream.land.squares.is_complete() and Time.get_ticks_msec() < until:
		_stream._slow_for = 0.0
		await get_tree().process_frame
