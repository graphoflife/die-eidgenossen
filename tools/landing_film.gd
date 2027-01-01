extends "res://tools/stream_look.gd"
## The moment of landing as single pictures in a row: F high above open land, down to the feet, and on until
## the place stands around. Does the ground change its shape or colour? Needs a window. Look at the pictures one after the other.

## Seconds between two pictures.
@export var every: float = 0.2
@export var wide: int = 800
## Seconds to film after the feet are down.
@export var after: float = 8.0


func _look(spot: Dictionary) -> void:
	await _stand(spot)
	var pictures: Array[Image] = []
	var told := PackedStringArray()
	# So that the tool no longer holds the flier in the air.
	var stream: WorldStream = _stream
	_stream = null
	Input.action_press(&"put_away")
	var began: int = Time.get_ticks_msec()
	var down: float = INF
	var next: float = 0.0
	while true:
		await RenderingServer.frame_post_draw
		var now: float = (Time.get_ticks_msec() - began) / 1000.0
		if now > 0.1:
			Input.action_release(&"put_away")
		var player: Player = get_tree().get_first_node_in_group(&"player")
		player.visible = false
		if down == INF and player.other_way == null and player.is_on_floor():
			down = now
		if now > minf(down, 20.0) + after:
			break
		if now >= next:
			next = now + (every if now < down + 1.0 else every * 5.0)
			var picture: Image = get_viewport().get_texture().get_image()
			picture.resize(wide, roundi(wide * picture.get_height() / float(picture.get_width())), Image.INTERPOLATE_BILINEAR)
			pictures.append(picture)
			told.append("%d: %.1f s %s %s" % [pictures.size() - 1, now, WorldStream.State.keys()[stream.state], stream.doing])
	for i: int in pictures.size():
		pictures[i].save_jpg("%s/%s%s_%03d.jpg" % [folder, prefix, spot.name, i], 0.9)
	print("FILM %s: feet down after %.1f s\n%s" % [spot.name, down, "\n".join(told)])
	# A second landing would need the flight again: one spot for each run.
	Journey.farewell.quit()
	await get_tree().create_timer(60.0).timeout
