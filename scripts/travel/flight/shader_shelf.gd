class_name ShaderShelf
extends RefCounted
## Makes the shaders of a place ready one after the other, before anything uses them.
##
## The first time on a computer each shader is translated for the graphics chip, and all of
## that goes through the pool of workers in one long line. The physics and the drawing of
## the main thread have to queue behind it: with thirty shaders at once the picture stood
## for ten to twenty seconds. One at a time it waits for one shader at most.
## Later the finished ones come from user://shader_cache and this takes next to no time.

const FOLDER: String = "res://shaders"
## The map and the cloud of every journey: whoever leaves the title at once needs them first of all.
const FIRST: Array[String] = ["res://shaders/painted_map.gdshader", "res://shaders/flight_cloud.gdshader"]

## So many shaders go through before the workers gather once.
const AT_ONCE: int = 6
## A worker with something else in hand holds the others up no longer than this, milliseconds.
const PATIENCE: int = 3000

## The kinds of StandardMaterial3D the places use: Godot writes a shader for each kind.
## tools/shader_shelf_test.gd says when one is missing here.
const KINDS: Array[Dictionary] = [
	{},
	{vertex_color_use_as_albedo = true},
	{transparency = 1},
	{cull_mode = 2},
	{cull_mode = 2, vertex_color_use_as_albedo = true},
	{cull_mode = 2, vertex_color_use_as_albedo = true, vertex_color_is_srgb = true},
	{emission_enabled = true},
	{clearcoat_enabled = true},
	{shading_mode = 0},
	{shading_mode = 0, disable_receive_shadows = true},
	{shading_mode = 0, transparency = 1, cull_mode = 2},
	{shading_mode = 0, transparency = 1, cull_mode = 2, vertex_color_use_as_albedo = true},
	{shading_mode = 0, transparency = 1, billboard_mode = 3},
	{shading_mode = 0, transparency = 1, billboard_mode = 3, vertex_color_use_as_albedo = true},
	{shading_mode = 0, transparency = 1, billboard_mode = 3, vertex_color_use_as_albedo = true, billboard_keep_scale = true},
	{transparency = 1, billboard_mode = 3, vertex_color_use_as_albedo = true, proximity_fade_enabled = true},
	{transparency = 1, billboard_mode = 3, vertex_color_use_as_albedo = true, proximity_fade_enabled = true, billboard_keep_scale = true},
	# What Label3D takes for its words: as usual, as the lab writes them, painted on a side
	# of something, always towards the eye.
	{transparency = 1, vertex_color_use_as_albedo = true, vertex_color_is_srgb = true, texture_repeat = false},
	{shading_mode = 0, transparency = 1, cull_mode = 2, vertex_color_use_as_albedo = true, vertex_color_is_srgb = true, texture_repeat = false, billboard_mode = 1, billboard_keep_scale = true},
	{shading_mode = 0, transparency = 1, cull_mode = 2, vertex_color_use_as_albedo = true, vertex_color_is_srgb = true, texture_repeat = false},
	{shading_mode = 0, transparency = 1, cull_mode = 2, vertex_color_use_as_albedo = true, vertex_color_is_srgb = true, texture_repeat = false, texture_filter = 5},
]
## The same for ParticleProcessMaterial.
const PARTICLE_KINDS: Array[Dictionary] = [{}, {emission_shape = 3}]

## The shorter ones made of terrain.gdshader have no files of their own, see GroundLook.
const GROUND: String = "ground %d"

static var _ready_made: Dictionary[String, bool] = {}
## Held for ever: with the last material of a kind Godot throws the shader away. And only a
## shader with a material is written to disk for the next time.
static var _held: Array[Material] = []
## Shaders that still lack their material.
static var _new: Array[Material] = []
## How many workers of the pool have come to the end of the line, and their lock.
static var _arrived: int = 0
static var _counting := Mutex.new()
static var _kinds_made: int = 0
## One at a time, also when two places are built at once.
static var _line := Mutex.new()
## How many the last call made, and what they took, for tools.
static var made: int = 0
static var took_ms: int = 0


## Never on the main thread, and not from a task of the pool. Only shaders that the scripts of
## the place have already read: those will be used. stop: asked between two of them.
static func make_ready(stop: Callable) -> void:
	_line.lock()
	_make_all(stop)
	_finish()
	_line.unlock()


static func make_first() -> void:
	_line.lock()
	for path: String in FIRST:
		_make(path)
	_finish()
	_line.unlock()


static func _make(path: String) -> void:
	if not _ready_made.has(path):
		_ready_made[path] = true
		var material := ShaderMaterial.new()
		material.shader = load(path)
		_one(material, material.shader.get_rid)


static func _make_all(stop: Callable) -> void:
	made = 0
	var began: int = Time.get_ticks_msec()
	for path: String in _all_in(FOLDER):
		if stop.call():
			return
		if ResourceLoader.has_cached(path):
			_make(path)
		for kind: GroundLook.Kind in GroundLook.Kind.values() if path == GroundLook.FULL.resource_path else []:
			var id: String = GROUND % kind
			if not _ready_made.has(id) and not stop.call():
				_ready_made[id] = true
				var ground := ShaderMaterial.new()
				ground.shader = GroundLook.shader(kind)
				_one(ground, ground.shader.get_rid)
	while _kinds_made < KINDS.size() + PARTICLE_KINDS.size() and not stop.call():
		var number: int = _kinds_made
		_kinds_made += 1
		var is_particle: bool = number >= KINDS.size()
		var material: Material = StandardMaterial3D.new()
		if is_particle:
			material = ParticleProcessMaterial.new()
		var kind: Dictionary = PARTICLE_KINDS[number - KINDS.size()] if is_particle else KINDS[number]
		for id: String in kind:
			material.set(id, kind[id])
		_one(material, material.inspect_native_shader_code)
	took_ms = Time.get_ticks_msec() - began


## ask: asks for the number of the shader alone, which starts the translation, shared out among
## all workers of the pool. The pool works in order: behind the empty task comes the main thread,
## before the next shader.
static func _one(material: Material, ask: Callable) -> void:
	ask.call()
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(_nothing, true, "shader ready"))
	_held.append(material)
	_new.append(material)
	made += 1
	if _new.size() >= AT_ONCE:
		_finish()


## The workers gather: once all have come, nobody works on these shaders any more. Only now the
## materials: the next picture fills them in, and would wait for their shaders.
static func _finish() -> void:
	if _new.is_empty():
		return
	var workers: int = _workers()
	_arrived = 0
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_gather.bind(workers, Time.get_ticks_msec() + PATIENCE), workers, workers, true, "shaders ready"))
	for material: Material in _new:
		material.get_rid()
	_new.clear()


static func _nothing() -> void:
	pass


static func _gather(_i: int, workers: int, until: int) -> void:
	_counting.lock()
	_arrived += 1
	_counting.unlock()
	while _arrived < workers and Time.get_ticks_msec() < until:
		OS.delay_msec(1)


static func _workers() -> int:
	var most: int = ProjectSettings.get_setting("threading/worker_pool/max_threads", -1)
	return most if most > 0 else OS.get_processor_count()


static func _all_in(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in ResourceLoader.list_directory(folder):
		if file.ends_with("/"):
			found.append_array(_all_in(folder.path_join(file.trim_suffix("/"))))
		elif file.ends_with(".gdshader"):
			found.append(folder.path_join(file))
	return found
