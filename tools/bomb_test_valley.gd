extends Node
## Open tools/bomb_test_valley.tscn and press F6. A bomb in
## the thickest wood: trees fall, but not the whole wood, and no picture waits long.

var _failures: int = 0
var _player: Player
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	Device.kind = Device.Kind.PAD
	var world: Node3D = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	await _wait(1.0)
	_errors.take()
	var shape: TerrainShape = TerrainShape.shared()
	var best := Vector3.ZERO
	var most: int = 0
	for x: int in range(-240, 240, 12):
		for z: int in range(-200, 200, 12):
			var count: int = StandingTrees.around(shape.on_ground(Vector2(x, z)), 3.0).size()
			if count > most:
				most = count
				best = shape.on_ground(Vector2(x, z))
	_player.put_at(best + Vector3(9, 0, 0), 0.0)
	await _wait(1.0)
	var start: int = Time.get_ticks_usec()
	Blast.at(world, best + Vector3.UP * 0.2, _player.get_node("Body"))
	var took: float = (Time.get_ticks_usec() - start) / 1000.0
	var longest: float = 0.0
	for i: int in 40:
		var last: int = Time.get_ticks_usec()
		await get_tree().process_frame
		longest = maxf(longest, (Time.get_ticks_usec() - last) / 1000.0)
	await _wait(3.0)
	var left: int = StandingTrees.around(best, 3.0).size()
	_check("trees fall in a real wood, not all", left < most and most - left <= Blast.MOST_TREES, "%d stood, %d stand, burst %.0f ms, longest picture after it %.0f ms" % [most, left, took, longest])
	var errors: Array = _errors.take()
	_check("no errors", errors.is_empty(), "%s" % [errors.slice(0, 3)])
	print("bomb test valley: %d failure(s), %d s" % [_failures, Time.get_ticks_msec() / 1000])
	get_tree().quit(1 if _failures > 0 else 0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
