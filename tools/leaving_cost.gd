extends "res://tools/walk_on_test.gd"
## What a picture costs while a place stands alone, and while the stream shows the land around it (WorldStream.leave),
## from the same spot, in turns. Needs a window; the time of the graphics chip hardly depends on what else runs.

@export var turns: int = 3
@export var pictures: int = 150
## So far before the end of the place one stands, metres, and looks outwards.
@export var before_end: float = 200.0


func _run() -> void:
	await _open()
	var stream: WorldStream = Journey.stream
	var who: Player = _player()
	var home := TerrainShape.shared() as TrueShape
	get_tree().current_scene.find_children("*", "WorldEdge", true, false).map(func(edge: Node) -> void: edge.process_mode = Node.PROCESS_MODE_DISABLED)
	who.put_at(home.on_ground(Vector2(0.0, before_end - home.half), 0.1), 0.0)
	who.get_node(^"CameraRig").set("yaw", 0.0)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	stream.prepare()
	await get_tree().create_timer(6.0).timeout
	for turn: int in turns:
		await _measure("home")
		while stream.state == WorldStream.State.HOME:
			stream.leave()
			await get_tree().process_frame
		await get_tree().create_timer(5.0).timeout
		await _measure("leaving")
		if turn == 0:
			await _without(stream)
		stream._turn_back()
		await get_tree().create_timer(3.0).timeout


## The same without one part after the other: which of them costs?
func _without(stream: WorldStream) -> void:
	var land: FarLand = stream.land.far_land
	for one: Array in [["fine nets", land._fine], ["wide nets", land._nets], ["woods", stream.land.squares]]:
		var part: Node3D = one[1]
		if part == null:
			continue
		var layers: Dictionary[GeometryInstance3D, int] = {}
		for node: Node in part.find_children("*", "GeometryInstance3D", true, false):
			var shown := node as GeometryInstance3D
			layers[shown] = shown.layers
			shown.layers = 0
		await _measure("leaving without " + one[0])
		for shown: GeometryInstance3D in layers:
			if is_instance_valid(shown):
				shown.layers = layers[shown]


func _measure(what: String) -> void:
	for i: int in 20:
		await get_tree().process_frame
	var chip: Array[float] = []
	var own: float = Ahead.own_ms()
	for i: int in pictures:
		await get_tree().process_frame
		chip.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	own = (Ahead.own_ms() - own) / pictures
	chip.sort()
	print("COST %-28s graphics chip usual %.1f ms, quickest tenth %.1f; own work %.1f ms; %d k triangles, %d draw calls" % [what, chip[chip.size() >> 1], chip[int(chip.size() * 0.1)], own,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
