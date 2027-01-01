extends "res://tools/platform_look.gd"
## Open tools/tree_cost.tscn and press F6. What the whole picture costs in front of trees,
## in million cycles of the graphics chip (time x its clock, which changes all the time).
## Run it on two versions of the game in turns to compare them; the quiet frames count.

@export var frames: int = 150


func _costs(tree: SceneTree, screen: RID, id: String) -> void:
	var cycles := PackedFloat32Array()
	var times := PackedFloat32Array()
	for frame: int in frames:
		await tree.process_frame
		var clock: float = _clock()
		var ms: float = RenderingServer.viewport_get_measured_render_time_gpu(screen)
		times.append(ms)
		# Now and then the clock cannot be read.
		if clock > 0.0:
			cycles.append(ms * clock / 1000.0)
	print("TREES %s %-6s quiet %6.2f, usual %6.2f M cycles; quiet %5.2f, usual %5.2f ms; %d calls, %.2f M triangles" % [tag, id, _quiet(cycles), _middle(cycles), _quiet(times), _middle(times),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0])
