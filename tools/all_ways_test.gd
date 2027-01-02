extends "res://tools/walk_on_test.gd"
## All ways of moving over the end of a place, one after the other in one game: none may meet a journey, a
## new scene, a cloud or, in a window, a picture with too much work. In four parts, so that each is quick:
## on land, in the water (_water), in the air (_air), into the towns of 1478 by day and by night (_towns).
## Jumping out of a jet is in tools/jump_out_test.tscn, ladder and scenes in tools/edge_ways_test.tscn.

## Each a dictionary with what differs from walk_on_test.gd; "name" is only for the eye.
@export var legs: Array[Dictionary] = []

var _usual: Dictionary[StringName, Variant] = {}


func _run() -> void:
	for one: Dictionary in get_script().get_base_script().get_script_property_list():
		if one.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and one.usage & PROPERTY_USAGE_EDITOR:
			_usual[one.name] = get(one.name)
	for leg: Dictionary in legs:
		for what: StringName in _usual:
			set(what, _usual[what])
		for what: String in leg:
			if what != "name":
				set(what, leg[what])
		print("== %s" % leg.name)
		var before: int = _failures
		_stuck = 0
		_with = null
		# As a journey does: nothing may be half done.
		await Journey.stream.settle()
		await Journey.stream.clear_up()
		# Meanwhile the old place may have let go of the player again: no journey holds it back here.
		await Journey.stream.settle()
		if get_tree().current_scene != null:
			get_tree().unload_current_scene()
			await get_tree().process_frame
			await get_tree().process_frame
		TerrainShape.between = null
		await _open()
		await _go()
		var now: float = OS.get_static_memory_usage() / 1048576.0
		print("      %s: %d failure(s); memory %.0f MB, whole game %.0f MB, on the graphics card %.0f MB" % [leg.name, _failures - before, now, _resident(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])


## Megabytes the whole game holds in memory, Linux only.
func _resident() -> float:
	var file := FileAccess.open("/proc/self/statm", FileAccess.READ)
	return float(file.get_line().split(" ")[1]) * 4096.0 / 1048576.0 if file != null else 0.0
