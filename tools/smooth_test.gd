extends "res://tools/walk_on_test.gd"
## Goes one way of moving over open land and over the end of a place, and says for every picture how much the main
## thread really worked, and at what: steps of the physics, drawing, the parts of WorldStream, the rest. Needs a
## window and scripts/swarm "alone". Own work, not the clock: on a busy computer the clock measures the neighbours.

## Pictures with more own work than this are told one by one, milliseconds.
@export var tells_from: float = 25.0
@export var goal: float = 33.0
@export var calm_seconds: float = 6.0
## Getting on counts neither, seconds.
@export var skips_seconds: float = 1.5
## Calls _process and _physics_process of every script itself and says whose took long. The order of priorities is
## lost and it costs a little: for finding causes, not for comparing.
@export var calls_the_roll: bool = false

var _rows: Array[Dictionary] = []
var _own: float = 0.0
var _in_physics: float = 0.0
var _in_drawing: float = 0.0
var _steps_from: float = -1.0
var _draws_from: float = 0.0
var _at: float = 0.0
var _clock: int = 0
var _going: float = 0.0
## When this picture: the waiting ones went on, the first and the last _process ran.
var _marks: Array[float] = [0.0, 0.0, 0.0]
## Going on after an await, every _process, then tweens and what is deleted.
var _shares: Array[float] = [0.0, 0.0, 0.0]
## Of the steps of the physics what scripts did; the rest is the engine itself.
var _step_from: float = 0.0
var _in_steps: float = 0.0
var _yards: Array[float] = []
var _object_yards: Array[float] = []
var _thing := RefCounted.new()
var _names: Dictionary[String, float] = {}
var _roll: Array[Node] = []


## Before or after all others in a picture.
class Mark extends Node:
	var tells := Callable()
	var tells_step := Callable()

	func _process(_delta: float) -> void:
		tells.call()

	func _physics_process(_delta: float) -> void:
		tells_step.call()


func _mark_with(priority: int, slot: int) -> void:
	var mark := Mark.new()
	mark.process_priority = priority
	mark.process_physics_priority = priority
	mark.tells_step = func() -> void:
		if slot == 1:
			_step_from = Ahead.own_ms()
		else:
			_in_steps += Ahead.own_ms() - _step_from
	mark.tells = func() -> void:
		_yardstick()
		_marks[slot] = Ahead.own_ms()
		if slot == 1 and calls_the_roll:
			_call_roll(&"_process", get_process_delta_time())
	get_tree().root.add_child.call_deferred(mark)


func _take_name(node: Node) -> void:
	var of := node.get_script() as GDScript
	# Whoever switches itself on and off keeps doing so.
	if of != null and not node is Mark and node != self and not of.source_code.contains("set_process(") and not of.source_code.contains("set_physics_process(") and (node.has_method(&"_process") or node.has_method(&"_physics_process")):
		_roll.append(node)
		_silence.call_deferred(node)


func _silence(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	for kind: StringName in [&"process", &"physics_process"]:
		if (node as Node).has_method("_" + kind) and (node as Node).call("is_" + ("processing" if kind == &"process" else "physics_processing")):
			(node as Node).set_meta(kind, true)
			(node as Node).call("set_" + kind, false)


func _call_roll(method: StringName, delta: float) -> void:
	var of: StringName = StringName(String(method).trim_prefix("_"))
	for i: int in range(_roll.size() - 1, -1, -1):
		if not is_instance_valid(_roll[i]) or _roll[i].is_queued_for_deletion():
			_roll.remove_at(i)
			continue
		var node: Node = _roll[i]
		# Whoever was switched on or off meanwhile.
		_silence(node)
		if not node.is_inside_tree() or not node.has_meta(of) or not node.can_process():
			continue
		var began: int = Time.get_ticks_usec()
		node.call(method, delta)
		var spent: float = (Time.get_ticks_usec() - began) / 1000.0
		if spent > 0.7:
			var file: String = ((node.get_script() as Script).resource_path.get_file() if is_instance_valid(node) else "gone") + ("" if of == &"process" else " in a step")
			_names[file] = _names.get(file, 0.0) + snappedf(spent, 0.1)


func _go() -> void:
	RenderingServer.frame_pre_draw.connect(_draw_begins)
	RenderingServer.frame_post_draw.connect(_draw_ends)
	get_tree().physics_frame.connect(_steps_begin)
	get_tree().process_frame.connect(_steps_end)
	Journey.stream.work.is_on = true
	_mark_with(-100000, 1)
	_mark_with(100000, 2)
	if calls_the_roll:
		get_tree().node_added.connect(_take_name)
		for node: Node in get_tree().root.find_children("*", "", true, false):
			_take_name(node)
		get_tree().physics_frame.connect(func() -> void: _call_roll(&"_physics_process", get_physics_process_delta_time()))
	# Everything takes its place where one will set out: a leap of this test must not count.
	var at: Vector2 = TerrainShape.shared().from_swiss(from + way.normalized() * begins)
	_player().put_at(TerrainShape.shared().on_ground(at, 0.1), 0.0)
	await get_tree().create_timer(calm_seconds).timeout
	_rows.clear()
	await super()
	_tell()


## Always the same small sum: how long it takes says how quick the core is just now. This computer has quick and slow
## ones, and other programs beside us slow them down.
func _yardstick() -> void:
	# By the clock: the time of the core itself is only counted in steps of some milliseconds.
	var began: int = Time.get_ticks_usec()
	var sum: float = 0.0
	for i: int in 4000:
		sum += sqrt(i + sum)
	_yards.append((Time.get_ticks_usec() - began) / 1000.0)
	# And one that asks an object each time: slow alone means that scripts on other cores hold this one up.
	began = Time.get_ticks_usec()
	for i: int in 2000:
		_thing.set_meta(&"n", i)
	_object_yards.append((Time.get_ticks_usec() - began) / 1000.0)


func _draw_begins() -> void:
	_draws_from = Ahead.own_ms()
	_shares = [maxf(_marks[1] - _marks[0], 0.0), maxf(_marks[2] - _marks[1], 0.0), maxf(_draws_from - _marks[2], 0.0)]


func _draw_ends() -> void:
	_in_drawing += Ahead.own_ms() - _draws_from


func _steps_begin() -> void:
	if _steps_from < 0.0:
		_steps_from = Ahead.own_ms()
	if calls_the_roll:
		# The first question makes the physics take in everything that has come and gone.
		var began: float = Ahead.own_ms()
		get_viewport().find_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 9000, 0), Vector3(0, 8990, 0)))
		if Ahead.own_ms() - began > 0.7:
			_names["the physics takes in"] = _names.get("the physics takes in", 0.0) + snappedf(Ahead.own_ms() - began, 0.1)


func _steps_end() -> void:
	if _steps_from >= 0.0:
		_in_physics += Ahead.own_ms() - _steps_from
	_steps_from = -1.0
	_marks[0] = Ahead.own_ms()


func _each_picture(who: Player) -> void:
	var now: float = Ahead.own_ms()
	var stream: WorldStream = Journey.stream
	var clock: int = Time.get_ticks_usec()
	_going += who.get_process_delta_time()
	if _own > 0.0 and _going > skips_seconds:
		var parts: Dictionary = {}
		for part: String in stream.work.longest_parts:
			if stream.work.longest_parts[part] > 1.0:
				parts[part] = snappedf(stream.work.longest_parts[part], 0.1)
		_rows.append({objects = _object_yards.min() if not _object_yards.is_empty() else 0.0, yard = _yards.min() if not _yards.is_empty() else 0.0, all = now - _own, shares = _shares.duplicate(), names = _names.duplicate(), steps = _in_steps, physics = _in_physics, drawing = _in_drawing, stream = stream.work.longest_ms, parts = parts, clock = (clock - _clock) / 1000.0,
				where = "%s %s" % [WorldStream.State.keys()[stream.state], stream.doing], loader = stream.next.loader.doing if stream.next != null else "", builds = Ahead.at_work, at = who.global_position.round(), number = _rows.size()})
	stream.work.longest_ms = 0.0
	stream.work.longest_parts.clear()
	_names.clear()
	_yards.clear()
	_object_yards.clear()
	_own = now
	_in_physics = 0.0
	_in_steps = 0.0
	_in_drawing = 0.0
	_clock = clock


func _tell() -> void:
	var rows: Array[Dictionary] = _rows
	var all: Array = rows.map(func(row: Dictionary) -> float: return row.all)
	var yards: Array = rows.map(func(row: Dictionary) -> float: return row.yard)
	yards.sort()
	# As on a core as quick as usual.
	var fair: Array = rows.map(func(row: Dictionary) -> float: return row.all / maxf(row.yard / yards[yards.size() >> 1], 1.0))
	fair.sort()
	var clocks: Array = rows.map(func(row: Dictionary) -> float: return row.clock)
	all.sort()
	clocks.sort()
	print("SMOOTH own work: usual %.1f, 99 of 100 below %.1f, longest %.1f ms; over 16: %d, over %.0f: %d of %d pictures; by the clock usual %.1f, 99 of 100 below %.1f, longest %.1f" % [all[all.size() >> 1], all[int(all.size() * 0.99)], all[-1],
			all.filter(func(one: float) -> bool: return one > 16.0).size(), goal, all.filter(func(one: float) -> bool: return one > goal).size(), all.size(), clocks[clocks.size() >> 1], clocks[int(clocks.size() * 0.99)], clocks[-1]])
	print("SMOOTH as on an even core: usual %.1f, 99 of 100 below %.1f, the five longest %s ms; over 25: %d, over %.0f: %d; the yardstick usual %.2f, longest %.2f" % [fair[fair.size() >> 1], fair[int(fair.size() * 0.99)],
			fair.slice(-5).map(func(one: float) -> float: return snappedf(one, 0.1)), fair.filter(func(one: float) -> bool: return one > 25.0).size(), goal, fair.filter(func(one: float) -> bool: return one > goal).size(), yards[yards.size() >> 1], yards[-1]])
	var objects: Array = rows.map(func(row: Dictionary) -> float: return row.objects)
	objects.sort()
	print("SMOOTH asking an object 2000 times: usual %.2f, 99 of 100 below %.2f, longest %.2f ms" % [objects[objects.size() >> 1], objects[int(objects.size() * 0.99)], objects[-1]])
	var by: Dictionary[String, Array] = {}
	for row: Dictionary in rows:
		(by.get_or_add(row.where, []) as Array).append(row.all)
	for where: String in by:
		var some: Array = by[where]
		some.sort()
		# Averages, for the own time comes in steps of some milliseconds.
		var of: Array = rows.filter(func(row: Dictionary) -> bool: return row.where == where)
		var mean: Callable = func(what: Callable) -> float: return of.reduce(func(sum: float, row: Dictionary) -> float: return sum + what.call(row), 0.0) / of.size()
		print("SMOOTH   %-18s %4d pictures, usual %.1f, longest %.1f; on average %.2f = %.2f physics (scripts %.2f) + %.2f drawing + %.2f stream + rest (waits %.2f, scripts %.2f, after %.2f)" % [where, some.size(), some[some.size() >> 1], some[-1],
				mean.call(func(row: Dictionary) -> float: return row.all), mean.call(func(row: Dictionary) -> float: return row.physics), mean.call(func(row: Dictionary) -> float: return row.steps), mean.call(func(row: Dictionary) -> float: return row.drawing),
				mean.call(func(row: Dictionary) -> float: return row.stream), mean.call(func(row: Dictionary) -> float: return row.shares[0]), mean.call(func(row: Dictionary) -> float: return row.shares[1]), mean.call(func(row: Dictionary) -> float: return row.shares[2])])
	_tell_builds(rows)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.all > b.all)
	for row: Dictionary in rows.slice(0, 14):
		if row.all >= tells_from:
			print("SMOOTH   no. %4d %5.1f ms (yards %.2f, %.2f) = %4.1f physics (scripts %.1f) + %4.1f drawing + %4.1f stream + %4.1f rest (waits %.1f, scripts %.1f, after %.1f); %s %s %s at %s %s" % [row.number, row.all, row.yard, row.objects, row.physics, row.steps, row.drawing, row.stream, row.all - row.physics - row.drawing - row.stream, row.shares[0], row.shares[1], row.shares[2], row.where, row.loader, row.parts, row.at, row.names])


## Which part of the next place another core built in the long pictures.
func _tell_builds(rows: Array[Dictionary]) -> void:
	var by: Dictionary[String, Array] = {}
	for row: Dictionary in rows:
		if row.loader == "build":
			(by.get_or_add(row.builds, []) as Array).append(row)
	for part: String in by:
		var own: Array = by[part].map(func(row: Dictionary) -> float: return row.all)
		var asks: Array = by[part].map(func(row: Dictionary) -> float: return row.objects)
		own.sort()
		asks.sort()
		print("SMOOTH   while %-16s is built: %3d pictures, usual %.1f, longest %.1f, over %.0f: %d; asking an object usual %.2f, longest %.2f" % [part, own.size(), own[own.size() >> 1], own[-1], goal, own.filter(func(one: float) -> bool: return one > goal).size(), asks[asks.size() >> 1], asks[-1]])
