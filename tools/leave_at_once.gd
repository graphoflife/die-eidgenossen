extends Node
## Arrives in a place and leaves it again at once, while its last solid bodies still come in: from
## the lab into the valley and straight back, twice; then once with all bodies still outside.
## With a window everything is built on several cores as in the game; also works headless.

@export var home_place: StringName = &"lab"
@export var goal: StringName = &"valley"

## The last time all late bodies stay outside.
@export var turns: int = 3

var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.scene_of(home_place))
	await get_tree().create_timer(5.0).timeout
	var loose: Array[int] = []
	for turn: int in turns:
		if turn == turns - 1:
			get_tree().node_added.connect(_starve)
		await Journey.travel(goal)
		_stands("turn %d, arrived" % turn, goal)
		await Journey.travel(home_place)
		_stands("turn %d, back again" % turn, home_place)
		await get_tree().create_timer(1.0).timeout
		await _keeps_standing("turn %d, a second later" % turn)
		await get_tree().create_timer(6.0).timeout
		loose.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	print("   loose at the end: ", _names(Node.get_orphan_node_ids()))
	# The vehicles of the lab leave about 8 small nodes behind at each visit, see docs/todo/town.md,
	# and what is read ahead makes the number swing. A forgotten place would be thousands.
	_check(loose[-1] <= loose[0] + 60, "nothing is left over: %s loose nodes after each turn" % [loose])
	print("leave at once test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


static func _names(ids: Array[int]) -> Dictionary[String, int]:
	var known: Dictionary[String, int] = {}
	for id: int in ids:
		var node := instance_from_id(id) as Node
		if node == null or node.get_parent() != null:
			continue
		var made_by := node.get_script() as Script
		var what: String = "%s %s" % [made_by.resource_path.get_file() if made_by != null else node.get_class(), node.name if not String(node.name).begins_with("@") else &""]
		known[what] = known.get(what, 0) + 1
	return known


## This time no late body comes in by itself.
func _starve(node: Node) -> void:
	if node is LateParts:
		node.set("_budget_ms", 0.0)


func _stands(what: String, place: StringName) -> void:
	var late: LateParts = null
	for child: Node in get_tree().current_scene.get_children():
		if child is LateParts:
			late = child
	var open: int = (late.get("_waiting") as Array).size() if late != null else -1
	_check(TerrainShape.place == place or Journey.scene_of(place) == get_tree().current_scene.scene_file_path, "%s: at the right place, %d bodies still outside" % [what, open])


func _keeps_standing(what: String) -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var from: float = player.global_position.y
	for i: int in 60:
		await get_tree().physics_frame
	_check(player.is_on_floor() and absf(player.global_position.y - from) < 0.5, "%s: stands on firm ground" % what)


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
