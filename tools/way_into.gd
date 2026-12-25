extends Node
## The way a player takes from one place into another: seconds until the picture opens and
## until one may walk, and every long frame on the way and afterwards, with what was done in it.

@export var from: StringName = &"lab"
@export var to: StringName = &"valley"
## So long the player looks around before leaving, seconds.
@export var stays_seconds: float = 12.0
## Watched so long after arriving, seconds.
@export var watch_seconds: float = 12.0
## Frames longer than this are listed, milliseconds: the clock in a window, else the main thread's own work.
@export var long_ms: float = 30.0

var _last: int = 0
var _own_last: float = 0.0
var _part: String = ""
var _long: Array[Array] = []
var _all: Dictionary[String, PackedFloat32Array] = {}
var _clouds: CloudWay
var _opens: int = 0
var _took: Dictionary = {}
var _made: Array[int] = [0, 0, 0, 0]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	# Else it would go with the first scene.
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.scene_of(from))
	await get_tree().create_timer(stays_seconds).timeout
	var began: int = Time.get_ticks_msec()
	_last = Time.get_ticks_usec()
	_own_last = Ahead.own_ms()
	_part = "way"
	await Journey.travel(to)
	var walks: int = Time.get_ticks_msec()
	_part = "after"
	print("WAY %s to %s: picture opens after %.1f s, one walks after %.1f s; load %s" % [from, to, (_opens - began) / 1000.0, (walks - began) / 1000.0, _load()])
	print("  steps %s" % [_took])
	Ahead.times.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	print("  own work on other cores, ms: %s" % [", ".join(Ahead.times.slice(0, 22).map(func(it: Array) -> String: return "%s %d" % [it[0], it[2]]))])
	await get_tree().create_timer(watch_seconds).timeout
	_part = ""
	for part: String in _all:
		var sorted: PackedFloat32Array = _all[part].duplicate()
		sorted.sort()
		@warning_ignore("integer_division")
		print("  %s: %d frames, middle %.1f ms, longest %.0f ms" % [part, sorted.size(), sorted[sorted.size() / 2], sorted[-1]])
	_long.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for one: Array in _long.slice(0, 25):
		print("  LONG %s: %4.0f ms, own work %4.0f ms, %s" % [one[2], one[0], one[1], one[3]])
	get_tree().quit()


func _process(_delta: float) -> void:
	if _part == "":
		return
	var now: int = Time.get_ticks_usec()
	var own: float = Ahead.own_ms()
	var passed: float = (now - _last) / 1000.0
	_last = now
	for child: Node in get_tree().root.get_children():
		if child is CloudWay:
			_clouds = child
	var doing: String = ""
	if is_instance_valid(_clouds):
		doing = _clouds.loader.doing
		_took = _clouds.loader.took
		if _clouds.loader.is_awake and _opens == 0:
			_opens = Time.get_ticks_msec()
			_part = "opening"
	var worked: float = own - _own_last
	var made: Array[int] = _pipelines()
	_own_last = own
	var counts: float = worked if DisplayServer.get_name() == "headless" else passed
	var known: PackedFloat32Array = _all.get(_part, PackedFloat32Array())
	known.append(counts)
	_all[_part] = known
	if counts > long_ms:
		_long.append([passed, worked, _part, "%s%s" % [doing, _compiled(made)]])
	_made = made


## What the graphics driver had to prepare since the last frame: for a mesh, for a surface, in the middle of drawing.
func _compiled(now: Array[int]) -> String:
	var text: String = ""
	for i: int in now.size():
		if now[i] > _made[i]:
			text += ", %d new %s" % [now[i] - _made[i], ["mesh", "surface", "draw", "special"][i]]
	return text


static func _pipelines() -> Array[int]:
	return [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) as int, Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) as int,
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) as int, Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION) as int]


static func _load() -> String:
	var file := FileAccess.open("/proc/loadavg", FileAccess.READ)
	return file.get_line().get_slice(" ", 0) if file != null else "?"
