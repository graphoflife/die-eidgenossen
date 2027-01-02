extends "res://tools/stream_look.gd"
## A film of the flight as single pictures in a row: does anything pop up, does anything
## jerk? Flies from the first spot in its direction, "over" metres above the ground.
## Needs a window. Then look at the pictures one after the other.

@export var speed: float = 100.0
@export var seconds: float = 6.0
## Seconds between two pictures.
@export var every: float = 0.1
@export var wide: int = 640
## Until full speed.
@export var warm_up: float = 2.5
## The longest frames are told.
@export var told: int = 6


func _look(spot: Dictionary) -> void:
	await super(spot)
	var way := _player.other_way as Flying
	way.top_speed = speed
	way.top_after = 1.6
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	_stream.work.is_on = true
	var pictures: Array[Image] = []
	var frames: Array[Array] = []
	var spent: float = 0.0
	var next: float = warm_up
	var last: int = Time.get_ticks_usec()
	var own: float = Ahead.own_ms()
	var rig: Node3D = _player.get_node(^"CameraRig")
	while spent < seconds + warm_up:
		var shape := TerrainShape.shared() as TrueShape
		var at: Vector3 = _player.global_position
		var soon: Vector3 = at + _player.velocity * 1.5
		rig.set("pitch", lerpf(rig.get("pitch"), clampf((maxf(shape.compute_height(soon.x, soon.z), shape.compute_height(at.x, at.z)) + float(spot.over) - at.y) / 300.0, -0.5, 0.6), 0.05))
		await RenderingServer.frame_pre_draw
		var before_draw: float = Ahead.own_ms()
		await RenderingServer.frame_post_draw
		var drawn: float = Ahead.own_ms() - before_draw
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		spent += (now - last) / 1.0e6
		frames.append([(now - last) / 1000.0, Ahead.own_ms() - own, drawn, _stream.work.last_ms, spent])
		if spent > next:
			next += every
			await RenderingServer.frame_post_draw
			var picture: Image = get_viewport().get_texture().get_image()
			picture.resize(wide, roundi(wide * picture.get_height() / float(picture.get_width())), Image.INTERPOLATE_BILINEAR)
			pictures.append(picture)
		last = Time.get_ticks_usec()
		own = Ahead.own_ms()
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	for i: int in pictures.size():
		pictures[i].save_jpg("%s/%s%s_%03d.jpg" % [folder, prefix, spot.name, i], 0.9)
	frames.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("%s: %.0f m/s, %d frames, %d pictures; longest by own work [frame ms, own ms, of them drawing, stream before, at s]:" % [spot.name, _player.velocity.length(), frames.size(), pictures.size()])
	for i: int in mini(told, frames.size()):
		print("   %.1f  %.1f  %.1f  %.1f  %.2f" % frames[i])
	print("   half of all below %.1f ms own work" % frames[frames.size() / 2][1])
