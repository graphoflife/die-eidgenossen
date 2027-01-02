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
## The part another core builds just now, for tools/smooth_test.gd.
static var at_work: String = ""
static var _lock := Mutex.new()

## May other cores make meshes, textures and materials while this one does? Without a window
## (tests) Godot 4.7 draws with a stand-in whose lists of them have no lock: two cores at
## once corrupt them, and the program crashes sooner or later. The real renderer locks its lists.
## Mended in Godot 4.8 (godot#124183, #121958); then this can go.
static var side_by_side: bool = DisplayServer.get_name() != "headless"
static var _doing_for_others: int = 0
const KEEPS_FREE: int = 2
const LEAVES_FOR_NEAR: int = 1
## Work that can wait takes at most this share of all cores together. In the build one plays with, the engine looks up
## every object a script touches in one list with one lock. Scripts on many cores wait for each other there, and the
## main thread with them: asking an object took 5 to 40 times as long, single pictures 100 to 200 ms (smooth_test.gd).
const SHARE: float = 0.25
## While somebody flies and looks about, a place is built gently: whoever builds a part does
## all of it alone. With all cores taken the picture hardly got a turn and stood for half a
## second at a time. See PlaceLoader.gently.
static var gently: bool = false
## An old place goes after the next one stands: what both share must stay.
static var next_stands: bool = false
## The next place is put up while the old one is still seen: whatever all shaders read
## belongs to the old one until take_over_light() is called.
static var old_is_seen: bool = false
## Tasks of add() that wait or are being done.
static var _running: int = 0


## Work for another core that makes meshes, textures, materials or whole parts: always through
## here, never through WorkerThreadPool.add_task(). Returns the number of the task; without a
## window the work has been done already. Mere arithmetic may go to the pool directly.
static func add(job: Callable, urgent: bool = false, what: String = "") -> int:
	if side_by_side:
		_count_running(1)
		return WorkerThreadPool.add_task(Ahead._work.bind(job), urgent, what)
	do_here(job)
	return WorkerThreadPool.add_task(_nothing)


## RULE: never a lambda here. The pool keeps a task until somebody has waited for it, at the latest to the very end of
## the game. GDScript is gone by then, and a lambda that is thrown away without it makes the game crash.
static func _work(job: Callable) -> void:
	job.call()
	_count_running(-1)


## The same for add_group_task(): job(i) for each i below count.
static func add_group(job: Callable, count: int, urgent: bool = false) -> int:
	if side_by_side:
		return WorkerThreadPool.add_group_task(job, count, _few() if gently else -1, urgent)
	for i: int in count:
		do_here(job.bind(i))
	return WorkerThreadPool.add_group_task(_nothing.unbind(1), 1)


## So many workers of the pool one group may take while somebody moves about. Physics and drawing
## need the pool as well: when the houses and people of Lucerne had all of it, the picture stood
## for 9 seconds. Up to three groups are at work at once, and some workers stay free.
static func _few() -> int:
	return maxi(floori((OS.get_processor_count() - KEEPS_FREE) / 3.0), 1)


## Mere arithmetic for a part that is being built: job(i) for each i below count, back when
## all is done. Never from a task of the pool, see share_out().
static func compute(job: Callable, count: int) -> void:
	if gently:
		for i: int in count:
			Breath.take()
			job.call(i)
	else:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, count))


## For work that can wait (woods and towns below a flier): is there a core for it?
## for_later: for things far away. They leave one for what somebody stands on and sees beside them.
static func has_room(for_later: bool = false) -> bool:
	var most: int = maxi(ceili(OS.get_processor_count() * SHARE), 1 + LEAVES_FOR_NEAR)
	return _running < most - (LEAVES_FOR_NEAR if for_later else 0)


## Is any task of add() still waiting or being done? They ask autoloads, so the game must not take itself apart yet.
static func is_busy() -> bool:
	return _running > 0


static func _count_running(more: int) -> void:
	_lock.lock()
	_running += more
	_lock.unlock()


## job(i) for each i below count, on several cores, and back when all is done. Not through the
## pool, and the caller joins in. RULE: whoever holds a lock, or is a task of the pool, uses
## this and never waits for the pool. Otherwise the game stands still for ever:
## - all workers stand before the lock, and the group its holder waits for never gets one;
## - with 6 cores or fewer Godot does one task without "urgent" at a time, and the group that
##   this task waits for is the next one.
static func share_out(job: Callable, count: int) -> void:
	var line := Mutex.new()
	var next: Array[int] = [0]
	var take_next: Callable = func() -> void:
		while true:
			line.lock()
			var mine: int = next[0]
			next[0] += 1
			line.unlock()
			if mine >= count:
				return
			job.call(mine)
	var helpers: Array[Thread] = []
	if side_by_side:
		for i: int in (0 if gently else mini(count, OS.get_processor_count() - KEEPS_FREE) - 1):
			helpers.append(Thread.new())
			helpers[i].start(take_next)
		take_next.call()
	else:
		do_here(take_next)
	for helper: Thread in helpers:
		# It may read something back from the renderer, see wait_for().
		while _is_main() and helper.is_alive():
			serve()
		helper.wait_to_finish()


## The main thread does what another core should have done, and counts as that core meanwhile.
static func do_here(job: Callable) -> void:
	_doing_for_others += 1
	job.call()
	_doing_for_others -= 1


## Is this the game itself, not somebody who prepares things for later? They may be
## given another land: see TerrainShape.shared().
static func is_game() -> bool:
	return _is_main() and _doing_for_others == 0


static func _nothing() -> void:
	pass


## So many cores may draw at the same time; the last one stays free for the picture.
static func hands() -> int:
	return clampi(OS.get_processor_count() - 1, 3, 7) if side_by_side else 1


## In _ready(): do the work now, unless it has been done ahead. True = it was: then the
## picture goes on, and what is left to do on this core comes in small pieces.
static func finish(part: Node) -> bool:
	if part.has_meta(BUILT):
		part.remove_meta(BUILT)
		return true
	part.call(&"build_ahead")
	return false


## Waits for a task of the pool that may read something back from the renderer:
## Texture2D.get_image(), Mesh.surface_get_arrays(), PrimitiveMesh.get_faces(),
## MultiMesh.get_instance_transform(), global_shader_parameter_get(). Only the main thread
## hands that out: with wait_for_task_completion() both would wait for ever.
## Making meshes, textures and materials is harmless, and so is mere arithmetic.
static func wait_for(task: int) -> void:
	while _is_main() and not WorkerThreadPool.is_task_completed(task):
		serve()
	WorkerThreadPool.wait_for_task_completion(task)


## The same for a task that is shared out among all cores.
static func wait_for_group(group: int) -> void:
	while _is_main() and not WorkerThreadPool.is_group_task_completed(group):
		serve()
	WorkerThreadPool.wait_for_group_task_completion(group)


## Instead of lock.lock(), when something is read back while the lock is held:
## the main thread goes on serving whoever has it.
static func take(lock: Mutex) -> void:
	if not _is_main():
		lock.lock()
		return
	while not lock.try_lock():
		serve()


static func _is_main() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


## What another core has asked of the renderer or of the physics, only the main thread hands
## out. For loops in which it waits for that core and no picture is drawn meanwhile.
static func serve() -> void:
	RenderingServer.force_sync()
	# Any call from here also answers all the waiting ones.
	PhysicsServer3D.free_rid(PhysicsServer3D.sphere_shape_create())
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
		if _stays(before[i]):
			build(before[i])
	if from.has_meta(BUILT) or not from.has_method(&"build_ahead"):
		return
	var began: int = Time.get_ticks_usec()
	var worked: float = own_ms()
	at_work = from.name
	from.call(&"build_ahead")
	at_work = ""
	from.set_meta(BUILT, true)
	_lock.lock()
	times.append([String(from.name) if not String(from.name).begins_with("@") else (from.get_script() as Script).resource_path.get_file(), (Time.get_ticks_usec() - began) / 1000.0, own_ms() - worked])
	_lock.unlock()
	var after: Array = from.get_children().filter(func(child: Node) -> bool: return not child in before)
	for i: int in after.size():
		if _stays(after[i]):
			build(after[i])


## A part that is to be freed may vanish at any moment: the main thread does it, while another core builds here.
static func _stays(part: Variant) -> bool:
	return is_instance_valid(part) and not (part as Object).is_queued_for_deletion()


## Signals of nodes that are in the scene belong to the main thread: from another
## one they are connected a moment later, there.
static func listen(to: Signal, with: Callable) -> void:
	if is_game():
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
