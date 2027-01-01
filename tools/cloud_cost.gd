extends "res://tools/cloud_look.gd"
## What the clouds in space cost on the graphics card: with and without them, by turns, at each spot.
## If old_sky names a file with the sky shader from before (clouds inside the sky), also what that
## needed. Measure alone, on a quiet computer.

@export_file var old_sky: String = ""
@export var quality: StringName = &"medium"
@export var turns: int = 4


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Quality.use(quality)
	print("MEASURE %s, window %s, quality %s, picture %.2f" % [RenderingServer.get_video_adapter_name(), get_window().size, quality, get_viewport().scaling_3d_scale])
	super()


func _look(spot: Dictionary) -> void:
	Weather.jump_to(spot.get("weather", weather))
	DayClock.set_hours(spot.get("hour", hour))
	var ready: Dictionary = spot.duplicate()
	if spot.has("height"):
		ready.over = float(spot.height) - (TerrainShape.shared() as TrueShape).land.height_at(spot.at.x, spot.at.y)
	await _stand(ready)
	var sky: Node = _stream._place.get_node(^"Sky")
	var effect: CloudEffect = sky.get_node(^"Clouds").get(&"_effect")
	var paint: ShaderMaterial = sky.get(&"_sky")
	var after: Shader = paint.shader
	var before: Shader = load(old_sky) if old_sky != "" else null
	paint.set_shader_parameter(&"cloud_map", CloudMap.shared())
	paint.set_shader_parameter(&"cloud_cover", Weather.current.cloud_cover * (1.0 - smoothstep(0.0, 0.6, Weather.current.layered)))
	paint.set_shader_parameter(&"cloud_steps", 13 if quality == &"medium" else 15)
	paint.set_shader_parameter(&"layered", Weather.current.layered)
	paint.set_shader_parameter(&"scraps", Weather.current.scraps)
	var found: Dictionary[String, Array] = {"new": [], "none": [], "old": []}
	for i: int in turns:
		found.new.append(await _card_needs())
		effect.enabled = false
		found.none.append(await _card_needs())
		if before != null:
			paint.shader = before
			found.old.append(await _card_needs())
			paint.shader = after
		effect.enabled = true
	var line: String = "MEASURE %-14s" % spot.name
	for way: String in found:
		var row: Array = found[way]
		row.sort()
		if not row.is_empty():
			line += "  %s %.2f ms (%.2f to %.2f)" % [way, row[row.size() >> 1], row[0], row[-1]]
	print(line)


## Middle of some pictures, in milliseconds.
func _card_needs() -> float:
	var times: Array[float] = []
	for i: int in 18:
		await get_tree().process_frame
		if i >= 6:
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	times.sort()
	return times[times.size() >> 1]
