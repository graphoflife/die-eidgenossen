extends "res://tools/lake_flight.gd"
## Open tools/rain_look.tscn and press F6 (start with --fixed-fps 60). Stands in the
## rain: one picture of the whole view, and a small part of it frame after frame.

## Here "flights" are looks: [name, eye, point looked at], both as x, z and height above the ground or lake.
@export var every: int = 3   ## frames from one small picture to the next


func _fly(look: Array) -> void:
	var from: Vector3 = _spot(look[1])
	_camera.look_at_from_position(from, _spot(look[2]))
	_camera.make_current()
	for i: int in 90:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_picture().save_png("%s/%s_%s_view.png" % [output_folder, tag, look[0]])
	for i: int in parts:
		for k: int in every:
			await RenderingServer.frame_post_draw
		_picture().get_region(part).save_png("%s/%s_%s_part%d.png" % [output_folder, tag, look[0], i])
	print("%s OK" % look[0])


func _spot(of: Vector3) -> Vector3:
	var shape: TerrainShape = TerrainShape.shared()
	return Vector3(of.x, maxf(shape.height_at(of.x, of.y), shape.water_line()) + of.z, of.y)
