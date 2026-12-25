class_name Ahead
extends RefCounted
## Builds the heavy parts of a place before they enter the scene, on another
## processor core, so that the picture goes on while a place is loading.
##
## How a heavy part takes part: its work stands in build_ahead(), and _ready()
## begins with Ahead.finish(self). Opened directly (F5, tests), everything
## happens in _ready() as always. During a journey PlaceLoader calls build()
## first, and _ready() finds the work done.
##
## build_ahead() must not touch the scene tree, the camera, global positions or
## global shader values: at that moment the part is not in the scene yet.

const BUILT: StringName = &"built_ahead"

## What each part of the last build() took, for tools/slices_look.gd: [name, milliseconds, of them this core's own work].
static var times: Array[Array] = []
static var _lock := Mutex.new()


## In _ready(): do the work now, unless it has been done ahead.
static func finish(part: Node) -> void:
	if part.has_meta(BUILT):
		part.remove_meta(BUILT)
	else:
		part.call(&"build_ahead")


## Waits for a task of the pool that may read something back from the renderer:
## Texture2D.get_image(), Mesh.surface_get_arrays(), PrimitiveMesh.get_faces(),
## MultiMesh.get_instance_transform(), global_shader_parameter_get(). Only the main thread
## hands that out: with wait_for_task_completion() both would wait for ever.
## Making meshes, textures and materials is harmless, and so is mere arithmetic.
static func wait_for(task: int) -> void:
	while _is_main() and not WorkerThreadPool.is_task_completed(task):
		_serve()
	WorkerThreadPool.wait_for_task_completion(task)


## Instead of lock.lock(), when something is read back while the lock is held:
## the main thread goes on serving whoever has it.
static func take(lock: Mutex) -> void:
	if not _is_main():
		lock.lock()
		return
	while not lock.try_lock():
		_serve()


static func _is_main() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


static func _serve() -> void:
	RenderingServer.force_sync()
	OS.delay_msec(1)


## As add_child(), for a part that is needed complete right away.
static func adopt(parent: Node, part: Node) -> void:
	parent.add_child(part)
	if not parent.is_inside_tree():
		build(part)


## Everything below and in this node, children first, as _ready() does it.
static func build(from: Node) -> void:
	var before: Array[Node] = from.get_children()
	# By number: building one part may take away another.
	for i: int in before.size():
		if is_instance_valid(before[i]):
			build(before[i])
	if from.has_meta(BUILT) or not from.has_method(&"build_ahead"):
		return
	var began: int = Time.get_ticks_usec()
	var worked: float = own_ms()
	from.call(&"build_ahead")
	from.set_meta(BUILT, true)
	_lock.lock()
	times.append([String(from.name) if not String(from.name).begins_with("@") else (from.get_script() as Script).resource_path.get_file(), (Time.get_ticks_usec() - began) / 1000.0, own_ms() - worked])
	_lock.unlock()
	var after: Array = from.get_children().filter(func(child: Node) -> bool: return not child in before)
	for i: int in after.size():
		if is_instance_valid(after[i]):
			build(after[i])


## Signals of nodes that are in the scene belong to the main thread: from another
## one they are connected a moment later, there.
static func listen(to: Signal, with: Callable) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		to.connect(with)
	else:
		_connect_later.bind(to, with).call_deferred()


static func _connect_later(to: Signal, with: Callable) -> void:
	if with.is_valid():
		to.connect(with)


## Where a part stands in the world, also before it is in the scene.
static func placed(part: Node3D) -> Transform3D:
	if part.is_inside_tree():
		return part.global_transform
	var stands: Transform3D = part.transform
	var above: Node = part.get_parent()
	while above != null:
		if above is Node3D:
			stands = (above as Node3D).transform * stands
		above = above.get_parent()
	return stands


## Milliseconds this thread has really worked, Linux only: on a busy computer much of the time is waiting.
static func own_ms() -> float:
	var file := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	return file.get_line().get_slice(" ", 0).to_float() / 1.0e6 if file != null else 0.0
