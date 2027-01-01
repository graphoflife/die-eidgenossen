extends Node
## Open tools/hit_test.tscn and press F6. Does everything answer a blow: people,
## children, animals, horse, straw, jug, wall, arrow, and does a wall protect?
## hit_test_animals does the same with the animals of the Entlebuch.

@export var with_animals: bool = false

var _player: Player
var _world: Node
var _failures: int = 0
var _shape: TerrainShape


func _ready() -> void:
	if with_animals:
		Season.use(&"spring")
		Weather.auto_change = false
		DayClock.running = false
	_world = (load(Journey.scene_of(&"entlebuch_1478") if with_animals else "res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	_shape = TerrainShape.shared()
	await _wait(1.0)
	if with_animals:
		await _animals()
	else:
		await _people()
		await _opponent_gone()
		await _things()
		await _arrows()
		_horse()
		_levels()
	print("hit test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _person(at: Vector2, child: float = 0.0) -> Figure:
	var one := Figure.new()
	one.look = FigureLook.new()
	one.look.childlike = child
	_world.add_child(one)
	one.global_position = _shape.on_ground(at)
	return one


## Whoever one fights may be taken out of the world in the middle of it.
func _opponent_gone() -> void:
	for only_out: bool in [false, true]:
		var man: Figure = _person(Vector2(20, 30))
		var other: Figure = _person(Vector2(20, 28.4))
		man.wake().fight(other)
		for i: int in 200:
			await get_tree().process_frame
			if man.blow.will.threat > 0.2:
				break
		var fought: bool = man.blow.will.wish == FigureWill.Wish.FIGHT and man.blow.will.threat > 0.0
		if only_out:
			_world.remove_child(other)
		else:
			other.free()
		await _wait(0.3)
		_check("the opponent is %s in the middle of a blow: he goes home" % ("taken out" if only_out else "freed"), fought and not man.blow.will.is_against(), "")
		if only_out:
			other.free()
		man.queue_free()
	var one: Figure = _person(Vector2(20, 30))
	one.wake()
	one.blow.hop(Vector3(8, 0, 0))
	await _wait(0.4)
	_check("hop: aside at once", one.blow.held().origin.x > 20.8, "%.1f m" % (one.blow.held().origin.x - 20.0))
	one.queue_free()


## Strikes the nearest thing with a tool. Its answer, and the thing.
func _swing(tool: StringName, strength: float = 1.0) -> Array:
	var all: Array[Hit] = HitFinder.in_front(_player, _player.global_position + Vector3.UP * 1.2, Vector3.FORWARD, 2.0, 0.9, [_player.get_rid()])
	if all.is_empty():
		return [&"nothing", null]
	var hit: Hit = all[0]
	hit.tool = tool
	hit.strength = strength
	hit.way = Vector3.FORWARD
	hit.by = _player
	return [hit.on(HitFinder.thing(hit)), HitFinder.thing(hit)]


## The blows push him away.
func _follow(man: Figure) -> void:
	_player.global_position.z = (man.get("_bones") as Node3D).global_position.z + 1.4


func _body(of: Figure) -> Vector3:
	return (of.get("_bones") as Node3D).position


func _people() -> void:
	await _stand(Vector2(-13, 30))
	var man: Figure = _person(Vector2(-13, 28.5))
	await _wait(0.2)
	var answer: Array = _swing(&"sword")
	await _wait(0.2)
	_check("somebody without a body of his own is hit and staggers", answer[0] == &"flesh" and answer[1] == man and man.blow.busy() and not man.blow.is_down(), str(answer))
	var pushed: float = _body(man).length()
	# Without anger or fear, or he would walk elsewhere first.
	man.blow.will.forget()
	await _wait(3.0)
	_check("he is pushed and comes back to his place", pushed > 0.1 and _body(man).length() < 0.02, "%.2f m, then %.2f" % [pushed, _body(man).length()])
	for i: int in 9:
		_follow(man)
		_swing(&"cudgel")
		await _wait(0.1)
	await _wait(0.8)
	var out: bool = man.blow.state == FigureBlow.State.OUT
	await _wait(9.5)
	_check("a cudgel only knocks out, and he gets up", out and man.blow.state == FigureBlow.State.WELL, "")
	man.queue_free()
	await _wait(0.1)
	man = _person(Vector2(-13, 28.5))
	var blows: int = 0
	while blows < 9 and (man.blow == null or not man.blow.is_down()):
		_follow(man)
		_swing(&"sword")
		blows += 1
		await _wait(0.4)
	await _wait(0.8)
	if man.blow != null:
		var head: Vector3 = (man.get("_bones") as Node3D).to_global(Vector3(0, 1.7, 0)) - man.global_position
		_check("after some blows of a sword he falls, away from the blow, and lies still", man.blow.state == FigureBlow.State.DEAD and blows in range(3, 7) and head.y < 0.5 and head.z < -1.0, "%d blows, head %s" % [blows, head])
		_player.put_at(_shape.on_ground(Vector2(-13, 160), 0.1), 0.0)
		await _wait(6.0)
		_check("at the next visit he stands there again", man.blow.state == FigureBlow.State.WELL and _body(man) == Vector3.ZERO, "")
	man.queue_free()
	await _stand(Vector2(-13, 30))
	var child: Figure = _person(Vector2(-13, 28.5), 0.8)
	await _wait(0.2)
	for i: int in 6:
		answer = _swing(&"sword", 2.0)
		await _wait(0.1)
	_check("a child hops aside", child.blow != null and child.blow.life == FigureBlow.LIFE, str(answer))
	child.queue_free()


func _things() -> void:
	await _stand(Vector2(-13, 30))
	var jug := Jug.new()
	_world.add_child(jug)
	jug.global_position = _shape.on_ground(Vector2(-13, 29))
	await _wait(0.1)
	var answer: Array = _swing(&"cudgel")
	_check("a jug breaks", answer[0] == &"clay" and jug.state == Carried.State.GONE, str(answer))
	var man: StrawMan = (get_tree().get_first_node_in_group(&"fight_yard") as FightYard).straw_men[0]
	_player.put_at(man.global_position + Vector3(0, 0.1, 1.3), 0.0)
	await _wait(0.3)
	answer = _swing(&"sword")
	_check("straw answers", answer[0] == &"straw" and man.hits == 1, str(answer))
	await _stand(Vector2(-13, 30))
	var wall := StaticBody3D.new()
	_world.add_child(wall)
	BuildingParts.add_box(wall, Vector3.ZERO, Vector3(3, 3, 0.2))
	wall.global_position = _player.global_position + Vector3(0, 1.4, -0.9)
	var behind: Figure = _person(Vector2(-13, 28.6))
	await _wait(0.2)
	answer = _swing(&"sword")
	_check("a wall clacks and protects who stands behind it", answer[0] == &"stone" and answer[1] == wall and behind.blow == null, str(answer))
	wall.queue_free()
	behind.queue_free()


func _animals() -> void:
	Weather.jump_to(&"clear")
	DayClock.set_hours(10.0)
	await _stand(Vector2(-203, 60))
	await _wait(8.0)
	var tried: Dictionary = {}
	var insects: int = 0
	for kind: Node in get_tree().get_nodes_in_group(Hit.GROUP):
		if not kind is LifeKind or (kind as LifeKind).animals.is_empty():
			continue
		var id: String = (kind.get_script() as Script).get_global_name()
		if tried.has(id):
			continue
		var animal: Animal = (kind as LifeKind).animals[0]
		var hit: Hit = Hit.make(&"cudgel", 0.3, Vector3.RIGHT, animal.at + Vector3.UP * 0.4, _player)
		hit.key = animal
		if (kind as LifeKind).is_insect:
			insects += 1
			_check("a blade goes through %s" % kind.name, hit.on(kind) == Hit.MISSED and (kind as LifeKind).hit_spots(animal.at, 2.0).is_empty(), "")
			continue
		tried[id] = hit.on(kind)
		if kind is Herd:
			var from: Vector3 = animal.at
			await _wait(2.0)
			_check("a grazing animal runs away", animal.at.distance_to(from) > 2.0, "%.1f m" % animal.at.distance_to(from))
			hit.strength = 30.0
			hit.on(kind)
			_check("and dies in the end", animal.is_dead(), "")
			await _wait(0.6)
			_check("and vanishes in a puff of smoke", animal not in (kind as LifeKind).animals and not kind.find_children("*", "VanishPuff", true, false).is_empty(), "")
	_check("there were insects to try", insects > 0, str(insects))
	_check("all kinds of animals answer", tried.size() > 3 and tried.values().all(func(a: StringName) -> bool: return a == &"flesh"), str(tried))


func _horse() -> void:
	var horses: Array[Node] = _world.find_children("*", "Horse", true, false)
	_check("the horse takes fright", not horses.is_empty() and Hit.strike(horses[0], &"cudgel", 1.0, Vector3.RIGHT) == &"flesh" and (horses[0] as Horse).fear > 0.4, "")


func _arrows() -> void:
	var man: Figure = _person(Vector2(-10, 30))
	await _wait(0.2)
	var arrow := Missile.new()
	_world.add_child(arrow)
	arrow.launch(man.global_position + Vector3(0, 1.35, 8), Vector3(0, 0.6, -47), false, [])
	await _wait(0.6)
	_check("an arrow meets somebody without a body", man.blow != null and man.blow.upset > 0.0, "%s" % arrow.global_position)
	man.queue_free()


func _levels() -> void:
	var usual: bool = Levels.of(&"test") == Levels.Kind.PLAYFUL
	Levels.choose_all(Levels.Kind.MIDDLE)
	Levels.choose(&"test", Levels.Kind.REAL)
	var own: bool = Levels.of(&"test") == Levels.Kind.REAL and Levels.of(&"other") == Levels.Kind.MIDDLE
	Levels.choose_as_all(&"test")
	_check("levels: one for all, one for each", usual and own and Levels.pick(&"test", 1, 2, 3) == 2, "")
	Levels.choose_all(Levels.Kind.PLAYFUL)


func _stand(at: Vector2) -> void:
	_player.put_at(_shape.on_ground(at, 0.05), 0.0)
	await _wait(0.3)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1
