extends "res://tools/stream_film.gd"
## A film of the change from the land seen while flying to the real place below: flies
## slowly from the spot until a place stands there. Is anything seen to jump?
## The pictures from `pictures_before` before the swap to `pictures_after` after it are kept.

@export var pictures_before: int = 5
@export var pictures_after: int = 12
@export var slow_speed: float = 14.0


func _look(spot: Dictionary) -> void:
	await _go_to(spot)
	_arrives = true
	var arrived: int = _stream.arrived
	Input.action_press(&"move_forward")
	var pictures: Array[Image] = []
	var frames: Array[Array] = []
	var after: int = -1
	var next: int = 0
	var last: int = Time.get_ticks_usec()
	var own: float = Ahead.own_ms()
	var began: int = Time.get_ticks_msec()
	var wrong_eye: int = 0
	while _stream.arrived == arrived or after < pictures_after or _late():
		await RenderingServer.frame_pre_draw
		var before_draw: float = Ahead.own_ms()
		await RenderingServer.frame_post_draw
		var drawn: float = Ahead.own_ms() - before_draw
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var eye: Camera3D = get_viewport().get_camera_3d()
		wrong_eye += int(eye == null or not _stream._player.is_ancestor_of(eye))
		var loader: PlaceLoader = _stream._loader if is_instance_valid(_stream._loader) else null
		frames.append([(now - last) / 1000.0, Ahead.own_ms() - own, drawn, frames.size(), _stream.doing + ("/" + loader.doing if loader != null else "") + (" late" if _late() else "")])
		if now >= next and after < pictures_after:
			next = now + int(every * 1.0e6)
			await RenderingServer.frame_post_draw
			var picture: Image = get_viewport().get_texture().get_image()
			if after == 0 or pictures.is_empty():
				picture.save_jpg("%s/%s%s_%s.jpg" % [folder, prefix, spot.name, "old" if after < 0 else "new"], 0.92)
			picture.resize(wide, roundi(wide * picture.get_height() / float(picture.get_width())), Image.INTERPOLATE_BILINEAR)
			pictures.append(picture)
			if after >= 0 or _stream._place != _old:
				after += 1
			elif pictures.size() > pictures_before:
				pictures.pop_front()
		last = Time.get_ticks_usec()
		own = Ahead.own_ms()
	Input.action_release(&"move_forward")
	for i: int in pictures.size():
		pictures[i].save_jpg("%s/%s%s_%02d.jpg" % [folder, prefix, spot.name, i], 0.9)
	print("%s: place %s, %.1f s from the first word to the last" % [spot.name, TerrainShape.place, (Time.get_ticks_msec() - began) / 1000.0])
	print("%s  one always looks through the eyes of the one who flies (%d frames not)" % ["ok  " if wrong_eye == 0 else "FAIL", wrong_eye])
	frames.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("   over 33 ms: %d of %d frames; the longest by own work [frame ms, own ms, of them drawing, number of the frame, during]:" % [frames.filter(func(one: Array) -> bool: return one[0] > 33.0).size(), frames.size()])
	frames.resize(mini(told, frames.size()))
	frames.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	for i: int in frames.size():
		print("   %.1f  %.1f  %.1f  %d  %s" % frames[i])


var _arrives: bool = false
var _old: Node3D


func _go_to(spot: Dictionary) -> void:
	speed = slow_speed
	_player = get_tree().get_first_node_in_group(&"player")
	await _stand(spot)
	_old = _stream._place


func _late() -> bool:
	var parts: Node = _stream._place.get_node_or_null(^"LateParts") if _stream._place != null else null
	return parts != null and not (parts as LateParts).is_complete


func _process(delta: float) -> void:
	if not _arrives:
		super(delta)
