class_name PlaceLoader
extends Node
## Opens a place without stopping the picture. Everything that takes time is
## calculated on another processor core (see Ahead); then the finished parts
## enter the scene a few at a time, in the order of the scene file.
##
##   fetch(path)              reads the scene file; allowed while the old place still stands
##   await take_down(place)   lets the old place go, a few parts per frame
##   await build(id)          calculates the new land and everything on it
##   await put_up()           brings the parts into the scene, asleep and unseen
##   show_up()                the new place takes over the picture, with its own sky
##   await wake()             lets them live
##
## The old place must be gone before build(): there is only one land at a time.

## A share of the way, 0-1, has been done.
signal moved_on(share: float)

## Time per frame for bringing parts in or taking them away, milliseconds.
@export var budget_ms: float = 4.0
## Parts with more children than this come in piece by piece.
@export var many: int = 16
## What each step takes of the whole, roughly. Together 1.
const STEPS: Dictionary[StringName, float] = {&"fetch": 0.12, &"take_down": 0.08, &"land": 0.25, &"parts": 0.33, &"put_up": 0.20, &"wake": 0.02}

## Scene files stay in memory: small, and the next visit need not read them again.
static var _files: Dictionary[String, PackedScene] = {}
## Files that are being read.
static var _asked: Dictionary[String, bool] = {}

var place: Node3D
var share: float = 0.0
## What happens just now, for tools.
var doing: String = ""
## What each step took, milliseconds.
var took: Dictionary[StringName, float] = {}
## The slowest single parts while coming in: [name, milliseconds, of them own work].
var slow_parts: Array[Array] = []

## From here "near" is counted, in the numbers of the new place. INF = from the player.
var around := Vector3.INF
## Solid things nearer than this stand before anybody walks; the others come right after.
@export var near_enough: float = 120.0

## All loaders there are, for Farewell.
const GROUP: StringName = &"place_loaders"

## So many parts of the place are calculated at the same time.
@export var hands: int = Ahead.hands()
## Somebody flies about meanwhile: few cores, it may take longer, but no picture has to wait.
@export var gently: bool = false
const HANDS_GENTLY: int = 1

## These look at their neighbours and come when all others are done.
const LAST: Array[StringName] = [&"SmallLife"]

## All of it lives.
var is_awake: bool = false

## Where the place goes; null = it becomes the current scene.
var home: Node
## Called on the other core with the fresh place, before its parts are built: takes
## away what is not needed, builds what comes along.
var prepare := Callable()
## The right land stands already and is kept.
var keeps_land: bool = false

var _stopped: bool = false
## Nobody needs the place any more, see call_off().
var is_called_off: bool = false
## Around each part that enters: the next land holds only as long as it takes, see WorldStream. true = begin.
var around_each := Callable()
var _path: String = ""
var _thread: Thread
var _late: LateParts
## In the order in which they enter: [parent, part].
var _plan: Array[Array] = []
## The sky comes last: from then on light and clouds belong to the new place.
var _sky: Node
var _built: int = 0
var _parts: int = 1
## While the old place is looked through: since when this picture works at it.
var _looked_since: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


## The game ends: no further parts.
func stop() -> void:
	_stopped = true


## The place is not needed: build() comes back as soon as the parts in work are done, and place is null.
func call_off() -> void:
	is_called_off = true
	_stopped = true


func is_working() -> bool:
	return _thread != null and _thread.is_alive()


## Is any scene file still being read?
static func is_reading() -> bool:
	return _asked.keys().any(func(path: String) -> bool:
		return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS)


func fetch(path: String) -> void:
	_path = path
	if _files.has(path) or _asked.has(path):
		return
	if Ahead.side_by_side:
		_asked[path] = true
		# On many cores only while nobody moves about: its scripts would hold up those of the picture.
		ResourceLoader.load_threaded_request(path, "", not gently)
	else:
		_files[path] = load(path)


## Reads the scene file of a place where one will probably go next, on one core, while nobody
## waits for it. The first time in a game its many scripts take a second or more.
static func fetch_early(path: String) -> void:
	if Ahead.side_by_side and path != "" and not _files.has(path) and not _asked.has(path):
		_asked[path] = true
		ResourceLoader.load_threaded_request(path)


func is_fetched() -> bool:
	return _files.has(_path) or ResourceLoader.load_threaded_get_status(_path) == ResourceLoader.THREAD_LOAD_LOADED


func _keep() -> void:
	if not _files.has(_path):
		_files[_path] = ResourceLoader.load_threaded_get(_path)
		_asked.erase(_path)


## Nothing of the old place is left afterwards.
func take_down(old: Node) -> void:
	var began: int = Time.get_ticks_msec()
	old.process_mode = Node.PROCESS_MODE_DISABLED
	var parts: Array[Node] = []
	_looked_since = Time.get_ticks_usec()
	await _collect(old, parts)
	var count: int = parts.size()
	var frame: int = _looked_since
	for i: int in count:
		if is_instance_valid(parts[i]):
			var part: Node = parts[i]
			while is_instance_valid(part) and part.has_method(&"is_idle") and not part.call(&"is_idle"):
				await get_tree().process_frame
				frame = Time.get_ticks_usec()
			while is_instance_valid(part) and part.has_method(&"gives_back") and not part.call(&"gives_back", frame + int(budget_ms * 1000.0)):
				await get_tree().process_frame
				frame = Time.get_ticks_usec()
			if is_instance_valid(part):
				doing = "away with " + part.name
				part.free()
		if Time.get_ticks_usec() - frame > budget_ms * 1000.0:
			_tell(&"take_down", float(i) / count)
			await get_tree().process_frame
			frame = Time.get_ticks_usec()
	took[&"take_down"] = Time.get_ticks_msec() - began
	_tell(&"take_down", 1.0)


## Last ones first, children before their parents where there are many. To look at a whole place in one go took 12 ms:
## this too is spread out. What goes by itself meanwhile is left out.
func _collect(from: Node, into: Array[Node]) -> void:
	var children: Array[Node] = from.get_children()
	children.reverse()
	for child: Variant in children:
		if Time.get_ticks_usec() - _looked_since > budget_ms * 1000.0:
			await get_tree().process_frame
			_looked_since = Time.get_ticks_usec()
		if not is_instance_valid(child):
			continue
		var part: Node = child
		if _is_large(part) or part.name == &"World":
			await _collect(part, into)
		else:
			into.append(part)
	if is_instance_valid(from):
		into.append(from)


## Also with one child that has many: the far towns, 1145 nodes, took 12 ms to free.
func _is_large(part: Node) -> bool:
	if part.get_child_count() > many:
		return true
	for i: int in part.get_child_count():
		if part.get_child(i).get_child_count() > many:
			return true
	return false


## The land and all parts, on another core. The year must be right already.
func build(id: StringName) -> void:
	var asked: int = Time.get_ticks_msec()
	while not is_fetched():
		await get_tree().process_frame
	_keep()
	took[&"waited_for_file"] = Time.get_ticks_msec() - asked
	_tell(&"fetch", 1.0)
	# Told to stop before it began: whoever waits for the place waits until it is taken away.
	while _stopped and is_inside_tree() and not is_called_off:
		await get_tree().process_frame
	if _stopped:
		return
	var began: int = Time.get_ticks_msec()
	doing = "build"
	# The mixer belongs to this core.
	Sounds.make_buses()
	Ahead.times.clear()
	if not keeps_land:
		TerrainShape.forget()
	TerrainShape.use(id)
	TerrainShape.is_loading = not keeps_land
	Ahead.gently = gently
	if gently:
		hands = mini(hands, HANDS_GENTLY)
	if Ahead.side_by_side:
		_thread = Thread.new()
		_thread.start(_work)
	else:
		Ahead.do_here(_work)
	while _thread != null and _thread.is_alive():
		if _built > 0:
			_tell(&"parts", float(_built) / _parts)
		await get_tree().process_frame
	# The game ends: whoever waits for this place waits until then.
	while _stopped and is_inside_tree() and not is_called_off:
		await get_tree().process_frame
	if _stopped and not is_called_off:
		return
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	Ahead.gently = false
	TerrainShape.is_loading = false
	took[&"parts"] = Time.get_ticks_msec() - began - took.get(&"land", 0.0)
	_tell(&"parts", 1.0)


func _work() -> void:
	var began: int = Time.get_ticks_msec()
	if Ahead.side_by_side:
		doing = "shaders"
		ShaderShelf.make_ready(func() -> bool: return _stopped)
		took[&"shaders"] = Time.get_ticks_msec() - began
		doing = "build"
		began = Time.get_ticks_msec()
	if _stopped:
		return
	var worked: float = Ahead.own_ms()
	# The root of a scene chooses its land, so it comes first.
	Ahead.at_work = "scene"
	var made: Node3D = _files[_path].instantiate()
	Ahead.at_work = "land"
	TerrainShape.shared()
	Ahead.at_work = ""
	took[&"land_own"] = Ahead.own_ms() - worked
	took[&"land"] = Time.get_ticks_msec() - began
	if prepare.is_valid():
		prepare.call(made)
	if made.has_node(^"Player"):
		made.call(&"prepare", made.get_node(^"Player"))
	var tops: Array[Node] = []
	for child: Node in made.get_children():
		tops.append_array(child.get_children() if child.name == &"World" else [child])
	_parts = tops.size() + 1
	var first: Array[Node] = tops.filter(func(top: Node) -> bool: return not top.name in LAST)
	# Whoever is free takes the next one.
	var line := Mutex.new()
	var next: Array[int] = [0]
	var take: Callable = func() -> void:
		while true:
			line.lock()
			var mine: int = next[0]
			next[0] += 1
			_built = mini(mine, first.size())
			line.unlock()
			if mine >= first.size() or _stopped:
				return
			Ahead.build(first[mine])
	var helpers: Array[Thread] = []
	for i: int in (hands - 1 if Ahead.side_by_side else 0):
		helpers.append(Thread.new())
		helpers[i].start(take)
	take.call()
	for helper: Thread in helpers:
		helper.wait_to_finish()
	for top: Node in tops:
		if top.name in LAST and not _stopped:
			Ahead.build(top)
	if _stopped:
		made.free()
		return
	_plan.clear()
	for child: Node in made.get_children():
		if child.is_queued_for_deletion():
			# It found that it is not needed here.
			continue
		child.owner = null
		made.remove_child(child)
		if child.name == &"Sky":
			_sky = child
			continue
		_plan.append([made, child])
		if child.name == &"World":
			_take_apart(child)
	place = made


func _take_apart(from: Node) -> void:
	for child: Node in from.get_children():
		if child.is_queued_for_deletion():
			continue
		child.owner = null
		from.remove_child(child)
		_plan.append([from, child])
		if child.has_meta(Ahead.BUILT) and child.get_child_count() > many:
			_take_apart(child)


## A part of the finished place is not needed: the player who walks in brings themselves along.
func leave_out(id: StringName) -> void:
	for i: int in _plan.size():
		if _plan[i][1].name == id:
			var part: Node = _plan[i][1]
			_plan.remove_at(i)
			_free_whole(part)
			return


## The parts come in asleep. before: called with the name of a part right before it enters.
func put_up(before: Callable) -> void:
	var began: int = Time.get_ticks_msec()
	place.process_mode = Node.PROCESS_MODE_DISABLED
	place.visible = false
	if around_each.is_valid():
		around_each.call(true)
	if around_each.is_valid():
		get_tree().root.add_child(place)
		around_each.call(false)
	elif home != null:
		home.add_child(place)
	else:
		get_tree().root.add_child(place)
		get_tree().current_scene = place
	var frame: int = Time.get_ticks_usec()
	for i: int in _plan.size():
		var part: Node = _plan[i][1]
		if _plan[i][0] == place:
			before.call(part)
		var start: int = Time.get_ticks_usec()
		var worked: float = Ahead.own_ms()
		doing = "put up " + part.name
		if around_each.is_valid():
			around_each.call(true)
		(_plan[i][0] as Node).add_child(part)
		if around_each.is_valid():
			around_each.call(false)
		var now: int = Time.get_ticks_usec()
		if now - start > budget_ms * 1000.0:
			slow_parts.append([String(part.name) if not String(part.name).begins_with("@") else "%s in %s" % [(part.get_script() as Script).resource_path.get_file() if part.get_script() != null else part.get_class(), _plan[i][0].name], (now - start) / 1000.0, Ahead.own_ms() - worked])
		if now - frame > budget_ms * 1000.0:
			_tell(&"put_up", float(i) / _plan.size())
			await get_tree().process_frame
			# The game ends: no further parts, see build().
			while _stopped and is_inside_tree() and not is_called_off:
				await get_tree().process_frame
			if _stopped:
				return
			frame = Time.get_ticks_usec()
	_plan.clear()
	took[&"put_up"] = Time.get_ticks_msec() - began
	_tell(&"put_up", 1.0)


## Many parts make children already when they are made, and hang them up only when they enter. Whoever
## never enters would leave them behind: they fill the memory, and at the end of the game the
## renderer stumbles over them.
static func _free_whole(part: Node) -> void:
	var loose: Array[Node] = []
	for node: Node in [part] + part.find_children("*", "", true, false):
		if node.get_script() == null:
			continue
		for one: Dictionary in node.get_property_list():
			if not one.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				continue
			var what: Variant = node.get(one.name)
			if typeof(what) == TYPE_OBJECT and is_instance_valid(what) and what is Node and (what as Node).get_parent() == null and what != part:
				loose.append(what)
	part.free()
	for node: Node in loose:
		if is_instance_valid(node) and node.get_parent() == null:
			_free_whole(node)


## What was built is not needed after all.
func throw_away() -> void:
	var began: int = Time.get_ticks_usec()
	for pair: Array in _plan:
		if is_instance_valid(pair[1]):
			_free_whole(pair[1])
		if Time.get_ticks_usec() - began > budget_ms * 1000.0:
			await get_tree().process_frame
			began = Time.get_ticks_usec()
	_plan.clear()
	if _sky != null:
		_sky.free()
		_sky = null
	place.free()
	place = null


func show_up() -> void:
	doing = "sky"
	if _sky != null:
		place.add_child(_sky)
		place.move_child(_sky, 0)
		_sky = null
	place.visible = true


## One part per frame begins to live, the ground first.
## first: this part before all others.
func wake(first: StringName = &"") -> void:
	var began: int = Time.get_ticks_msec()
	var sleepers: Array[Node] = []
	for child: Node in place.get_children():
		sleepers.append_array(child.get_children() if child.name == &"World" else [child])
	sleepers = sleepers.filter(func(part: Node) -> bool: return part.process_mode == Node.PROCESS_MODE_INHERIT)
	for i: int in sleepers.size():
		if sleepers[i].name == first:
			sleepers.push_front(sleepers.pop_at(i))
			break
	for part: Node in sleepers:
		part.process_mode = Node.PROCESS_MODE_DISABLED
	var player := place.get_node_or_null(^"Player") as Node3D
	_late = LateParts.new(around if around != Vector3.INF or player == null else player.position, budget_ms)
	place.add_child(_late)
	# Everything is still asleep, so it may take some pictures: in one it is felt.
	var looked: int = Time.get_ticks_usec()
	for part: Node in sleepers:
		if part != player and is_instance_valid(part):
			_late.hold_back(part)
			if Time.get_ticks_usec() - looked > budget_ms * 1000.0:
				await get_tree().process_frame
				looked = Time.get_ticks_usec()
	place.process_mode = Node.PROCESS_MODE_INHERIT
	for i: int in sleepers.size():
		# The player is awake already and may have ended a flight meanwhile: that part is gone.
		if not is_instance_valid(sleepers[i]):
			continue
		var part: Node = sleepers[i]
		var start: int = Time.get_ticks_usec()
		var worked: float = Ahead.own_ms()
		doing = "wake " + part.name
		part.process_mode = Node.PROCESS_MODE_INHERIT
		var spent: float = (Time.get_ticks_usec() - start) / 1000.0
		if spent > budget_ms:
			slow_parts.append(["wake " + String(part.name), spent, Ahead.own_ms() - worked])
		await get_tree().process_frame
		if _late != null and is_instance_valid(part):
			await _late.take_in(part, near_enough)
	if _late != null:
		_late.go_on()
	is_awake = true
	SwissLand.warm_up()
	took[&"wake"] = Time.get_ticks_msec() - began
	_tell(&"wake", 1.0)


func _tell(step: StringName, part: float) -> void:
	var sum: float = 0.0
	for id: StringName in STEPS:
		if id == step:
			break
		sum += STEPS[id]
	share = maxf(share, sum + STEPS[step] * part)
	moved_on.emit(share)


## Whoever leaves in the middle of it waits only for the part in work. That may ask
## the renderer for something, which only the main thread hands out.
func _exit_tree() -> void:
	_stopped = true
	if _thread != null:
		while _thread.is_alive():
			Ahead.serve()
		_thread.wait_to_finish()
		_thread = null
		TerrainShape.is_loading = false
	for pair: Array in _plan:
		if is_instance_valid(pair[1]) and (pair[1] as Node).get_parent() == null:
			_free_whole(pair[1])
	_plan.clear()
	if _sky != null:
		_sky.free()
	if place != null and is_instance_valid(place) and place.get_parent() == null:
		place.free()
