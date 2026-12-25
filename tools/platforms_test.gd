extends Node
## Open tools/platforms_test.tscn, press F6 (or --headless): goes from the lab
## through the door of every platform and back. Does one arrive on the deck, can
## one stand at all named places, are the paths gentle enough to walk, does
## the block close all round, are there errors?

## Only these platforms; empty = all doors of the lab that lead to one.
@export var only: Array[StringName] = []
## Steepest path, metres up per metre.
@export var steepest: float = 0.75
@export var seconds_to_land: float = 1.2

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	DayClock.set_hours(9.0)
	get_tree().change_scene_to_file(Journey.scene_of(&"lab"))
	await get_tree().create_timer(1.5).timeout
	_errors.take()
	for door: Dictionary in LabHall.DOORS:
		if TerrainShape.SIZES.get(door.id, 0.0) != 64.0 or not (only.is_empty() or only.has(door.id)):
			continue
		await _travel(door.id)
		await _look(String(door.id))
	await _travel(&"lab")
	print("platforms test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _travel(to: StringName) -> void:
	Journey.travel(to)
	while Journey.is_busy():
		await get_tree().process_frame
	await get_tree().create_timer(seconds_to_land).timeout
	_check(TerrainShape.place == to, "%s: arrived" % to)


func _look(id: String) -> void:
	var shape := TerrainShape.shared() as IslandShape
	var player: Player = get_tree().get_first_node_in_group(&"player")
	_check(PlantStyle.painted(), "%s: painted plants" % id)
	_check(player.is_on_floor() and absf(player.global_position.y - shape.deck_height()) < 0.1, "%s: one arrives on the deck, %.2f m high" % [id, player.global_position.y])
	for spot: String in shape.places():
		var at: Vector2 = shape.places()[spot]
		var ground: float = shape.height_at(at.x, at.y)
		player.velocity = Vector3.ZERO
		player.global_position = Vector3(at.x, ground + 1.2, at.y)
		await get_tree().create_timer(seconds_to_land).timeout
		var away: float = Vector2(player.global_position.x, player.global_position.z).distance_to(at)
		_check(player.is_on_floor() and away < 1.0 and player.global_position.y > ground - 0.2, "%s: one stands at \"%s\", %.2f m above the ground" % [id, spot, player.global_position.y - ground])
	for way: GradedWay in shape.ways:
		var worst: float = 0.0
		for i: int in way.line.size() - 1:
			var a: Vector2 = way.line[i]
			var b: Vector2 = way.line[i + 1]
			if shape.is_inside(a.x, a.y) and shape.is_inside(b.x, b.y) and a.distance_to(b) > 0.2:
				worst = maxf(worst, absf(shape.height_at(b.x, b.y) - shape.height_at(a.x, a.y)) / a.distance_to(b))
		_check(worst < steepest, "%s: steepest piece of a path rises %.2f per metre" % [id, worst])
	var lowest: float = INF
	for height: float in shape.heights:
		lowest = minf(lowest, height)
	_check(lowest > IslandShape.FLOOR + 0.1, "%s: the lowest ground is %.2f m above the floor of the lab" % [id, lowest])
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [id, "" if found.is_empty() else ", first " + found[0]])


func _check(good: bool, what: String) -> void:
	_failures += int(not good)
	print("%s  %s" % ["ok  " if good else "FAIL", what])
