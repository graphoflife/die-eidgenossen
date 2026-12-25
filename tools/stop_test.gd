extends "res://tools/wield_test.gd"
## Open tools/stop_test.tscn and press F6. People who come to stop somebody:
## they bar the way, leave in peace, lose heart, give up, strike when it lasts.


func _ready() -> void:
	_world = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	_shape = TerrainShape.shared()
	await _wait(1.0)
	await _peace()
	await _heart()
	await _spared()
	await _patience_ends()
	await _one_sweep()
	print("stop test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _three() -> Array[Figure]:
	await _stand(Vector2(-13, 30))
	_player.life.left = 5.0
	var all: Array[Figure] = []
	var wills: Array[FigureWill] = []
	for i: int in 3:
		var one: Figure = await _person(Vector2(-15.0 + i * 2.0, 24.0), 0.0, true)
		all.append(one)
		wills.append(one.wake())
		one.blow.will.weapon = [&"cudgel", &"spear", &"axe"][i]
	for one: FigureWill in wills:
		one.stop(_player, wills)
	return all


func _peace() -> void:
	_player.gear.choose(&"sword")
	_player.gear.draw()
	var all: Array[Figure] = await _three()
	var left: Array[int] = [0]
	for one: Figure in all:
		one.blow.will.content.connect(func() -> void: left[0] += 1)
	await _wait(3.5)
	var far: Array = all.map(func(one: Figure) -> float: return one.blow.held().origin.distance_to(_player.global_position))
	var apart: float = minf(all[0].blow.held().origin.distance_to(all[1].blow.held().origin), all[1].blow.held().origin.distance_to(all[2].blow.held().origin))
	_check("three bar the way side by side and wait", all.all(func(one: Figure) -> bool: return one.blow.will.wish == FigureWill.Wish.STOP) and far.min() > 1.8 and far.max() < 4.0 and apart > 0.9 and _player.life.left == 5.0, "%s m, %.1f m between them" % [far.map(func(x: float) -> String: return "%.1f" % x), apart])
	await _tap(&"put_away")
	await _wait(4.0)
	_check("without a weapon before them they go in peace", left[0] == 3 and _player.life.left == 5.0, "%d of 3" % left[0])
	_clear(all)


func _heart() -> void:
	_player.gear.draw()
	var all: Array[Figure] = await _three()
	var gave: Array[int] = [0]
	for one: Figure in all:
		one.blow.will.gave_up.connect(func() -> void: gave[0] += 1)
	await _wait(1.0)
	_cut(all[0], 9.0)
	_check("one falls, the others lose heart but stay", all[0].blow.is_down() and gave[0] == 0 and all[1].blow.will.resolve < 0.8, "%.1f" % all[1].blow.will.resolve)
	_cut(all[1], 0.4)
	await _wait(0.2)
	_cut(all[1], 0.4)
	await _wait(2.0)
	_check("wounded twice, one lays the weapon down and lives", gave[0] == 1 and all[1].blow.will.wish == FigureWill.Wish.YIELD and all[1].blow.will.play == null and not all[1].blow.is_down(), "life %.1f" % all[1].blow.life)
	_check("the last one still stands against one", all[2].blow.will.is_against(), "")
	_clear(all)


## The slow way of fighting pays: one swing for all who stand in its way.
func _one_sweep() -> void:
	var before: StringName = Options.fight_way
	Options.fight_way = &"heavy"
	_player.gear.choose(&"sword")
	var all: Array[Figure] = await _three()
	_player.gear.draw()
	await _wait(3.0)
	var from: Vector3 = _player.global_position
	var far: Array = all.map(func(one: Figure) -> String: return "%.1f" % one.blow.held().origin.distance_to(from))
	(_player.skill as Wielding).use_way(FightWay.now())
	await _tap(&"use")
	await _wait(1.4)
	var down: int = all.filter(func(one: Figure) -> bool: return one.blow.is_down()).size()
	_check("one heavy swing throws down all three", down == 3, "%d, they stood at %s m" % [down, far])
	Options.fight_way = before
	_clear(all)


func _spared() -> void:
	await _stand(Vector2(-13, 30))
	var man: Figure = await _person(Vector2(-13, 28.0), 0.0, true)
	man.wake().spares = true
	man.blow.will.stop(_player)
	await _wait(0.3)
	_cut(man, 9.0)
	_check("one who must live falls, but not dead", man.blow.state == FigureBlow.State.OUT, "")
	for i: int in 1200:
		await get_tree().process_frame
		if man.blow.will.wish == FigureWill.Wish.YIELD:
			break
	_check("and gives up when on the feet again", man.blow.will.wish == FigureWill.Wish.YIELD, "")
	man.queue_free()


func _patience_ends() -> void:
	await _stand(Vector2(-13, 30))
	_player.gear.draw()
	_player.life.left = 5.0
	var man: Figure = await _person(Vector2(-13, 27.0), 0.0, true)
	man.wake().stop(_player)
	var struck: bool = false
	for i: int in 60 * 20:
		await get_tree().process_frame
		if _player.life.left < 5.0:
			struck = true
			break
	await _wait(1.5)
	_check("when it lasts too long one blow falls, then the doubt is back", struck and man.blow.will.wish == FigureWill.Wish.STOP, "hearts %.1f" % _player.life.left)
	man.queue_free()


func _cut(whom: Figure, force: float) -> void:
	Hit.strike(whom, &"sword", force, Vector3.FORWARD, whom.blow.held().origin + Vector3.UP * 1.3, _player)


func _clear(all: Array[Figure]) -> void:
	for one: Figure in all:
		one.queue_free()
