extends Node
## Travels through the same places again and again and tells what stays in memory after each visit:
## the program as the system sees it, what the engine has asked for, objects, nodes, resources.
## What the second and later rounds add is what grows for whoever plays for hours. Also --headless.

@export var stops: Array[Array] = [[&"lucerne_1478", 1478], [&"entlebuch_1478", 1478], [&"valley", 1478]]
@export var rounds: int = 4
@export var stays: float = 4.0
## Goes over the land around there at every stop, metres; 0 = stands still.
@export var walks: float = 0.0
@export var limit: float = 270.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.scene_of(stops[-1][0]))
	await get_tree().create_timer(4.0).timeout
	_tell("begin")
	for i: int in rounds:
		for stop: Array in stops:
			await _visit(stop[0], stop[1])
			if Time.get_ticks_msec() > limit * 1000.0:
				break
			_tell("round %d, %s" % [i + 1, stop[0]])
	print("memory tour: done")
	Journey.farewell.quit()


func _visit(to: StringName, year: int) -> void:
	Journey.travel(to, year)
	await get_tree().process_frame
	while (Journey.is_busy() or TerrainShape.place != to) and Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	await get_tree().create_timer(stays).timeout


func _tell(when: String) -> void:
	print("MEMORY %-28s %s; heights %d tiles" % [when, (load("res://tools/stream_reach.gd") as GDScript).call(&"memory_line"), TrueHeights.shared()._tiles.size() if TrueHeights.shared() != null else -1])
