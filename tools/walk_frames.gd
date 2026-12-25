extends "res://tools/capture.gd"
## Open tools/walk_frames.tscn and press F6. Which frames take too long while walking?
## Carries the camera over the land at running speed and prints the slowest frames
## and which scripts worked how long in them. Nothing else should be drawn.

@export var from := Vector2(17.0, 112.0)
@export var to := Vector2(17.0, 22.0)
@export var speed: float = 6.0
## The first seconds do not count: everything is new then.
@export var warm_up: float = 2.0

## Kinds of pipelines the engine makes. Made while drawing, they stop the picture;
## made ahead (mesh, surface, special) they do not.
const PIPELINES: Dictionary = {
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, "surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"DRAW": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, "special": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
}

## Every node with a _process of its own, by script.
var _workers: Dictionary[String, Array] = {}


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	await _set_up({name = "walk", hour = 11.0, weather = "clear", from = [from.x, from.y, 1.7], to = [to.x, to.y, 1.7]})
	# Their own _process stops; this script calls it and takes the time.
	_find_workers(get_tree().root)
	var viewport: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await GpuTurn.take(self, true)
	var frames: Array[Dictionary] = []
	var way: float = 0.0
	var time: float = 0.0
	var pipelines: Dictionary[String, int] = {}
	var last: int = Time.get_ticks_usec()
	var worked: int = _worked()
	while way < from.distance_to(to):
		var delta: float = get_process_delta_time()
		time += delta
		if time > warm_up:
			way += speed * minf(delta, 0.1)
		var at: Vector2 = from.move_toward(to, way)
		var ahead: Vector2 = at + (to - from).normalized() * 20.0
		var ground: float = TerrainShape.shared().height_at(at.x, at.y)
		_camera.look_at_from_position(Vector3(at.x, ground + 1.7, at.y), Vector3(ahead.x, TerrainShape.shared().height_at(ahead.x, ahead.y) + 1.2, ahead.y))
		var row: Dictionary = {}
		var began: int = Time.get_ticks_usec()
		for maker: String in _workers:
			var start: int = Time.get_ticks_usec()
			for worker: Variant in _workers[maker]:
				if is_instance_valid(worker) and (worker as Node).is_inside_tree() and (worker as Node).can_process():
					(worker as Node).call(&"_process", delta)
			row[maker] = (Time.get_ticks_usec() - start) / 1000.0
		row["all scripts"] = (Time.get_ticks_usec() - began) / 1000.0
		await get_tree().process_frame
		_find_workers(get_tree().root)
		for id: String in PIPELINES:
			var many: int = RenderingServer.get_rendering_info(PIPELINES[id])
			if many > pipelines.get(id, many) and id != "special":
				print("PIPES at %.0f m, second %.1f: %d of kind %s" % [way, time, many - pipelines[id], id])
			pipelines[id] = many
		row["drawing, processor"] = RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu()
		row["drawing, graphics"] = RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		var now: int = Time.get_ticks_usec()
		row["frame"] = (now - last) / 1000.0
		row["work of the main thread"] = (_worked() - worked) / 1000.0
		worked = _worked()
		row["way"] = way
		last = now
		if time > warm_up:
			frames.append(row)
	GpuTurn.give_back()
	print("PIPES in all: ", pipelines)
	var parts: Array = ["frame", "work of the main thread", "all scripts", "drawing, processor", "drawing, graphics"] + _workers.keys()
	var lines: Array[Array] = []
	for part: String in parts:
		var all := PackedFloat32Array()
		for row: Dictionary in frames:
			all.append(row.get(part, 0.0))
		all.sort()
		lines.append([all[-1], "WALK %-26s middle %6.2f ms, slowest 1 %% from %6.2f, slowest %6.2f, over 4 ms: %d of %d" % [part, all[all.size() >> 1], all[int(all.size() * 0.99)], all[-1], all.size() - all.bsearch(4.0), all.size()]])
	lines.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for line: Array in lines.slice(0, 22):
		print(line[1])
	frames.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.frame > b.frame)
	for row: Dictionary in frames.slice(0, 8):
		var most: Array = row.keys().filter(func(it: String) -> bool: return row[it] > 1.0)
		print("SLOW ", ", ".join(most.map(func(it: String) -> String: return "%s %.1f" % [it, row[it]])))


## Time this thread really worked, microseconds, in steps of about 1 ms (Linux only, else 0). A frame that is
## long without much work was held up by other programs, not by the game.
static func _worked() -> int:
	var file := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	@warning_ignore("integer_division")
	return int(file.get_line().get_slice(" ", 0)) / 1000 if file != null else 0


func _find_workers(node: Node) -> void:
	var script := node.get_script() as Script
	if script != null and node != self and node.is_processing() and node.has_method(&"_process"):
		node.set_process(false)
		(_workers.get_or_add(script.resource_path.get_file(), []) as Array).append(node)
	for child: Node in node.get_children():
		_find_workers(child)
