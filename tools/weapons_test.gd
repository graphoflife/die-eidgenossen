extends Node
## Open tools/weapons_test.tscn and press F6. Tries the strong point of each weapon
## in the lane of the other weapons.

var _failures: int = 0
var _player: Player
var _lane: LabLane


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	# Not what the player has chosen in the settings; nothing is written there.
	Options.fight_way = &"guard"
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.0)
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	hall.go_to(&"weapons")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_lane = hall.lane(&"weapons")
	await _plates()
	await _several()
	await _points()
	await _touches()
	Options.fight_way = &"free"
	await _touches()
	Options.fight_way = &"guard"
	await _round()
	await _round_ends()
	print("weapons test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _plates() -> void:
	for id: StringName in [&"halberd", &"fist", &"dagger", &"two_hander"]:
		var pad: LabPad = _lane.get(&"_pads")[id]
		_put(pad.position + Vector3(0, 0, 1.4), 0.0)
		await _wait(0.3)
		Input.action_press(&"move_forward")
		for i: int in 90:
			await get_tree().process_frame
			if _player.gear.chosen == id:
				break
		Input.action_release(&"move_forward")
		await _wait(0.1)
		_check("stepping on the plate gives the %s" % id, _player.gear.chosen == id and _player.gear.drawn and pad.is_chosen, "")


## One blow into the half round, one thrust along the row of two.
func _several() -> void:
	for row: Array in [[&"two_hander", Vector3(-4.4, 0, -8.9), 3, 5], [&"spear", Vector3(4.4, 0, -7.6), 2, 2], [&"sword", Vector3(4.4, 0, -8.2), 1, 2]]:
		_lane.put_back()
		_put(row[1], 0.0)
		_player.gear.choose(row[0])
		_player.gear.draw()
		await _wait(0.6)
		await _tap()
		await _wait(1.2)
		var met: int = 0
		for one: StrawMan in _lane.get(&"_straw"):
			met += one.hits
		_check("%s: one blow meets %d or more" % [row[0], row[2]], met >= row[2] and met <= row[3], "%d" % met)


## Three blows at one who takes them. What the last one does more than the first.
func _points() -> void:
	for id: StringName in [&"sword", &"halberd", &"cudgel", &"fist", &"dagger", &"spear", &"two_hander"]:
		_put(Vector3(0, 0, -19.0), 0.0)
		_player.gear.choose(id)
		_player.gear.draw()
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var man: Figure = Fighters.make(Fighters.Kind.MERCENARY, rng)
		man.position = Vector3(0, 0, -20.3)
		man.rotation.y = PI
		_lane.add_child(man)
		man.wake().stays = true
		await _wait(0.6)
		var bites: Array[float] = []
		var falls: int = 0
		var left: float = man.blow.life
		for i: int in 3:
			man.blow.life = FigureBlow.LIFE
			left = man.blow.life
			await _tap()
			for k: int in 48:
				await get_tree().process_frame
				if man.blow.life < left:
					break
			bites.append(left - man.blow.life)
			if man.blow.is_down():
				falls += 1
				break
			await _wait(0.16)
		var far: float = 0.0
		for k: int in 40:
			await get_tree().process_frame
			far = maxf(far, man.blow.held().origin.distance_to(_player.global_position))
			falls = maxi(falls, int(man.blow.is_down()))
		var says: String = "bites %s, down %d, away %.1f m" % [bites.map(func(x: float) -> String: return "%.2f" % x), falls, far]
		match id:
			&"halberd", &"cudgel":
				_check("%s: the last blow throws down" % id, falls == 1 and bites.size() == 3, says)
			&"dagger":
				_check("dagger: the last stab goes deep", bites.size() == 3 and bites[2] > bites[0] * 1.8, says)
			&"fist":
				_check("fists: the last blow shoves far", bites.size() == 3 and far > 2.6, says)
			_:
				_check("%s: three blows meet, nobody falls" % id, falls == 0 and bites.min() > 0.0, says)
		man.queue_free()
		await _wait(0.2)


## When a blow counts, the weapon is seen in the body, whether one stands near or far.
func _touches() -> void:
	for row: Array in [[&"spear", 1.4], [&"spear", 2.0], [&"spear", 2.6], [&"cudgel", 1.2], [&"cudgel", 1.8], [&"cudgel", 2.4], [&"two_hander", 1.6], [&"two_hander", 2.2], [&"two_hander", 2.8], [&"sword", 2.4], [&"axe", 2.4], [&"halberd", 2.8], [&"dagger", 2.0], [&"fist", 1.8]]:
		var id: StringName = row[0]
		var start: float = row[1]
		_put(Vector3(0, 0, -19.0), 0.0)
		_player.gear.choose(id)
		_player.gear.draw()
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var man: Figure = Fighters.make(Fighters.Kind.MERCENARY, rng)
		man.position = Vector3(0, 0, -19.0 - start)
		man.rotation.y = PI
		_lane.add_child(man)
		man.wake().stays = true
		await _wait(0.6)
		var short: Array[float] = []
		for i: int in 2:
			var skill := _player.skill as Wielding
			var life: float = man.blow.life
			await _tap()
			for k: int in 60:
				await get_tree().process_frame
				if man.blow.life < life:
					break
			# How far the point is before the skin, in the pictures round the hit.
			var least: float = INF
			for k: int in 4:
				var tip: Vector3 = (skill.get(&"_model") as Node3D).global_transform * Vector3(0, float(skill.get(&"_long")), 0)
				var to: Vector3 = (man.blow.held().origin - _player.global_position) * Vector3(1, 0, 1)
				least = minf(least, to.length() - 0.16 - (tip - _player.global_position).dot(to.normalized()))
				await get_tree().process_frame
			short.append(least)
			await _wait(0.16)
		_check("%s, %s from %.1f m: the point goes in" % [Options.fight_way, id, start], short.max() < 0.02, "%s m before the skin, %.2f m apart" % [short.map(func(x: float) -> String: return "%.2f" % x), _player.global_position.distance_to(man.blow.held().origin)])
		man.queue_free()
		await _wait(0.2)


## A held blow with the two-handed sword: four stand around, each is met once, one after the other.
func _round() -> void:
	_put(Vector3(0, 0, -19.0), 0.0)
	_player.gear.choose(&"two_hander")
	_player.gear.draw()
	await _wait(0.4)
	var body: Node3D = _player.get_node("Body")
	var ahead: float = body.global_rotation.y
	var men: Array[StrawMan] = []
	for i: int in 4:
		var man := StrawMan.new()
		man.position = Vector3(0, 0, -19.0) + Vector3(0, 0, -1.7).rotated(Vector3.UP, i * PI * 0.5)
		_lane.add_child(man)
		men.append(man)
	await _wait(0.4)
	var play: SwordPlay = (_player.skill as Wielding).play
	var when: Array[float] = [-1.0, -1.0, -1.0, -1.0]
	var times: Array[int] = [0, 0, 0, 0]
	var lunge: FigureLunge = (body as Figure).motion.lunge
	var slid: float = 0.0
	var before: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var share: float = 0.0
	Input.action_press(&"use")
	await _wait(0.7)
	Input.action_release(&"use")
	for k: int in 110:
		await get_tree().process_frame
		for i: int in 4:
			times[i] = men[i].hits
			if times[i] > 0 and when[i] < 0.0:
				when[i] = play.gone_round()
		var feet: Array[Vector3] = [(lunge.get(&"_shown") as Array)[0], (lunge.get(&"_shown") as Array)[1]]
		if share > 0.0 and lunge.round_share > share and lunge.round_share < 1.0:
			# The foot in front stands in the first half, the other one in the second.
			var stands: int = (1 if lunge.lead > 0.0 else 0) if lunge.round_share < 0.5 else (0 if lunge.lead > 0.0 else 1)
			slid = maxf(slid, (feet[stands] - before[stands]).length())
		share = lunge.round_share
		before = feet
	_check("two_hander: once round meets all four, each once", times == [1, 1, 1, 1], "%s" % [times])
	_check("one after the other, as the blade comes by", when[0] < when[1] and when[1] < when[2] and when[2] < when[3], "at %s of the round" % [when.map(func(x: float) -> String: return "%.2f" % x)])
	_check("and looks ahead again", absf(angle_difference(ahead, body.global_rotation.y)) < 0.25, "%.2f" % angle_difference(ahead, body.global_rotation.y))
	_check("the standing foot does not slide", slid < 0.02, "%.3f m in a picture" % slid)
	for man: StrawMan in men:
		man.queue_free()
	await _wait(0.2)


class Post extends StaticBody3D:
	var hits: int = 0

	func take_hit(_hit: Hit) -> StringName:
		hits += 1
		return &"wood"


## Something hard ends the round: a tree or a wall, ahead or on the left.
func _round_ends() -> void:
	for row: Array in [["a tree ahead", true, 0.0], ["a tree on the left", true, PI * 0.5], ["a wall ahead", false, 0.0], ["a wall on the left", false, PI * 0.5]]:
		_put(Vector3(0, 0, -19.0), 0.0)
		_player.gear.choose(&"two_hander")
		_player.gear.draw()
		await _wait(0.4)
		var thing: StaticBody3D
		var at: Vector3 = Vector3(0, 0, -19.0) + Vector3(0, 0, -1.7).rotated(Vector3.UP, row[2])
		if row[1]:
			thing = Post.new()
			var shape := CollisionShape3D.new()
			shape.shape = CylinderShape3D.new()
			(shape.shape as CylinderShape3D).radius = 0.25
			(shape.shape as CylinderShape3D).height = 4.0
			thing.add_child(shape)
			thing.position = at
			_lane.add_child(thing)
		else:
			thing = LabParts.box(_lane, at, Vector3(1.6, 2.4, 0.3), LabParts.WHITE, Vector3(0, row[2], 0))
		await _wait(0.2)
		var body: Node3D = _player.get_node("Body")
		var ahead: float = body.global_rotation.y
		var play: SwordPlay = (_player.skill as Wielding).play
		Input.action_press(&"use")
		await _wait(0.7)
		Input.action_release(&"use")
		var most: float = 0.0
		var fell: bool = false
		for k: int in 80:
			await get_tree().process_frame
			most = maxf(most, play.gone_round())
			fell = fell or play.met
		_check("%s ends the round" % row[0], fell and most < 0.5, "at %.2f of it, turned %.2f" % [most, angle_difference(ahead, body.global_rotation.y)])
		thing.queue_free()
		await _wait(0.3)


func _tap() -> void:
	Input.action_press(&"use")
	await _wait(0.06)
	Input.action_release(&"use")


func _put(at: Vector3, turn: float) -> void:
	_player.put_at(_lane.to_global(at + Vector3.UP * 0.05), turn)


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().process_frame


func _check(what: String, fine: bool, detail: String) -> void:
	_failures += 0 if fine else 1
	print("%s  %s   %s" % ["ok  " if fine else "FAIL", what, detail])
