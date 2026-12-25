extends Node
## Opens a place through PlaceLoader in front of an empty picture and prints how
## long each step took, what blocked, and how long the frames were. Then compares
## it with the same place opened directly: both must hold the same parts.

@export var region: StringName = &"lucerne_1478"
@export var compare: bool = false
@export var second: StringName = &""

var _frames := PackedFloat32Array()
var _last: int = 0
var _own := PackedFloat32Array()
var _own_last: float = 0.0
var _measuring: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	var camera := Camera3D.new()
	camera.position = Vector3(0, 3000, 0)
	camera.rotation.x = -1.2
	camera.far = 200000.0
	add_child(camera)
	camera.make_current()
	for id: StringName in [region, second]:
		if id != &"":
			await _open(id, camera)
	get_tree().quit()


func _open(id: StringName, camera: Camera3D) -> void:
	LandRelief.softly = true
	var loader := PlaceLoader.new()
	add_child(loader)
	_frames.clear()
	_last = Time.get_ticks_usec()
	_own_last = Ahead.own_ms()
	_measuring = true
	var began: int = Time.get_ticks_msec()
	loader.fetch(Journey.scene_of(id))
	if get_tree().current_scene != null:
		await loader.take_down(get_tree().current_scene)
	_step("fetched, old place gone", loader)
	await loader.build(id)
	_step("built", loader)
	await loader.put_up(func(part: Node) -> void:
		if part.name == &"Player":
			loader.place.greet(part)
			part.find_children("*", "Camera3D", true, false)[0].current = false)
	_step("put up", loader)
	loader.show_up()
	await get_tree().process_frame
	_step("sky", loader)
	camera.position = (loader.place.get_node(^"Player") as Node3D).position + Vector3(0, 40, 0)
	await loader.wake()
	_step("awake", loader)
	for i: int in 60:
		await get_tree().process_frame
	_step("60 frames later", loader)
	_measuring = false
	print("SLICES %s: %.1f s in all; steps %s" % [id, (Time.get_ticks_msec() - began) / 1000.0, loader.took])
	print("  blocked: %s" % [loader.slow_parts])
	Ahead.times.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("  built ahead: %s" % [Ahead.times.slice(0, 25)])
	print("  memory: %d MB, video %d MB" % [OS.get_static_memory_usage() / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
	if compare:
		_compare(loader.place)
	loader.queue_free()


func _process(_delta: float) -> void:
	if _measuring:
		var now: int = Time.get_ticks_usec()
		_frames.append((now - _last) / 1000.0)
		_last = now
		_own.append(Ahead.own_ms() - _own_last)
		_own_last = Ahead.own_ms()


func _step(called: String, _loader: PlaceLoader) -> void:
	var sorted: PackedFloat32Array = _frames.duplicate()
	sorted.sort()
	sorted.reverse()
	var sum: float = 0.0
	for one: float in sorted:
		sum += one
	_own.sort()
	_own.reverse()
	print("  %-26s %5d frames, mean %5.1f ms, longest %s, own work %s" % [called, sorted.size(), sum / maxi(sorted.size(), 1), Array(sorted.slice(0, 6)).map(func(it: float) -> int: return roundi(it)), Array(_own.slice(0, 8)).map(func(it: float) -> int: return roundi(it))])
	_own.clear()
	_frames.clear()


## What stands in a place, whatever the order: kinds of nodes, meshes, points, instances, shapes.
func _compare(place: Node) -> void:
	var ahead: Dictionary = _count(place)
	print("  parts: %s" % [ahead])
	print("  COUNT %s %d" % [region, ahead.hash()])


static func _count(from: Node) -> Dictionary:
	var sums: Dictionary = {}
	for node: Node in from.find_children("*", "", true, false):
		var kind: String = node.get_class()
		sums[kind] = sums.get(kind, 0) + 1
		if node is MeshInstance3D and (node as MeshInstance3D).mesh is ArrayMesh:
			for surface: int in (node as MeshInstance3D).mesh.get_surface_count():
				sums["points"] = sums.get("points", 0) + ((node as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(surface)
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
			sums["planted"] = sums.get("planted", 0) + (node as MultiMeshInstance3D).multimesh.instance_count
	return sums
