extends Node
## Open tools/new_growth_test.tscn and press F6. Walks out of open land into the next place and looks whether
## grass, plants and rocks there begin small and are full-grown soon.

@export var at := Vector2(647000, 199500)
@export var seconds_most: float = 5.0

var _failed: int = 0


func _ready() -> void:
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.year = 2025
	OpenShape.choose(at)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().scene_changed
	for i: int in 10:
		await get_tree().process_frame
	var place: Node = get_tree().current_scene
	var parts: Array[Node] = get_tree().get_nodes_in_group(NewGrowth.GROUP)
	print("      %s" % [parts.map(func(part: Node) -> String: return (part.get_script() as Script).resource_path.get_file())])
	_check(parts.size() >= 5, "grass, flowers, undergrowth, dead wood and rocks take part")
	NewGrowth.begin(place)
	_check(parts.all(func(part: Node) -> bool: return _reaches(part) <= NewGrowth.FROM), "all begin near the feet")
	var growth: Node = place.get_child(-1)
	var before: Dictionary[Node, float] = {}
	var shrinks: int = 0
	var gone: float = 0.0
	while is_instance_valid(growth) and gone < seconds_most:
		await get_tree().process_frame
		gone += get_process_delta_time()
		for part: Node in parts:
			shrinks += int(_reaches(part) < before.get(part, 0.0) - 0.01)
			before[part] = _reaches(part)
	_check(not is_instance_valid(growth), "all is grown after %.1f s" % gone)
	_check(shrinks == 0, "nothing shrinks again")
	for part: Node in parts:
		var full: float = 100000.0 if not part is PlantCells and part.name != &"Grass" else (part as PlantCells).reach if part is PlantCells else minf(part.get("reach"), Quality.values.grass_reach)
		_check(is_equal_approx(_reaches(part), full), "%s reaches %.0f m again" % [(part.get_script() as Script).resource_path.get_file(), _reaches(part)])
	print("new growth test: %d failure(s)" % _failed)
	Journey.farewell.quit()


func _reaches(part: Node) -> float:
	var material: ShaderMaterial = part.get("_material")
	var id: StringName = &"shrink_distance" if part is PlantCells else &"reach" if part.name == &"Grass" else &"grown_to"
	return float(material.get_shader_parameter(id))


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failed += int(not good)
