extends "res://tools/cloud_look.gd"
## The fighter jet climbs through the clouds; single pictures for a film, one per drawn picture.
## Start it with --fixed-fps 30, else a busy computer makes the flight jump. Needs a window.

@export var seconds: float = 17.5
@export var pace: float = 330.0
## How far the stick is pulled, by time: [until second, pull up 0-1, to the right -1 to 1].
@export var stick: Array[Vector3] = [Vector3(4.0, 0.0, 0.0), Vector3(10.0, 0.2, 0.0), Vector3(14.0, 1.0, 0.0), Vector3(15.5, 0.0, 0.8), Vector3(17.5, -0.6, 0.0)]
@export var wide: int = 1280


func _look(spot: Dictionary) -> void:
	Weather.jump_to(spot.get("weather", weather))
	DayClock.set_hours(spot.get("hour", hour))
	var ready: Dictionary = spot.duplicate()
	ready.over = float(spot.height) - (TerrainShape.shared() as TrueShape).land.height_at(spot.at.x, spot.at.y)
	await _stand(ready)
	_player.visible = true
	Flying.toggle(_player)
	var jet := Jet.new()
	jet.kind = Aeroplane.Kind.EASY
	OwnJet.of(_player).take(jet)
	_player.get_parent().add_child(jet)
	jet.put_at(_player.global_position, -deg_to_rad(spot.turn))
	jet.flying = true
	jet.pace = pace
	_player.go_by(jet.taken_by())
	for i: int in 20:
		await get_tree().process_frame
	var now: float = 0.0
	var count: int = 0
	while now < seconds:
		_steer(now)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.resize(wide, roundi(wide * picture.get_height() / float(picture.get_width())), Image.INTERPOLATE_BILINEAR)
		picture.save_jpg("%s/%s%s_%04d.jpg" % [folder, prefix, spot.name, count], 0.9)
		count += 1
		now += get_process_delta_time()
	print("CLOUD film: %d pictures, up to %.0f m above the sea, %.0f m/s" % [count, jet.global_position.y + TrueShape.SEA_LEVEL_OF_ZERO, jet.pace])


func _steer(now: float) -> void:
	for part: Vector3 in stick:
		if now <= part.x:
			_hold(&"run", 1.0)
			_hold(&"move_back", part.y)
			_hold(&"move_forward", -part.y)
			_hold(&"move_right", part.z)
			_hold(&"move_left", -part.z)
			return


func _hold(key: StringName, much: float) -> void:
	if much > 0.02:
		Input.action_press(key, much)
	else:
		Input.action_release(key)
