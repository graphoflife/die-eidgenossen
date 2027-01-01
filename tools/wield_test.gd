extends Node
## Open tools/wield_test.tscn and press F6. A weapon drawn anywhere: one button,
## three blows, strong blow, guard, step, people who fight back, run and help,
## the player falls and wakes, and every weapon meets.

## The same for each weapon, in a run of its own: wield_test_weapons.
@export var weapons: bool = false

var _player: Player
var _world: Node
var _shape: TerrainShape
var _failures: int = 0


func _ready() -> void:
	_world = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	_shape = TerrainShape.shared()
	await _wait(1.0)
	if weapons:
		await _both_hands()
		await _all_weapons()
		await _ways()
	else:
		await _drawing()
		await _rows()
		await _seen()
		await _their_hands()
		await _answers()
		await _falling()
		await _others()
		await _archery()
	print("wield test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _drawing() -> void:
	await _stand(Vector2(-13, 30))
	await _tap(&"use")
	_check("use draws and strikes at once", _player.gear.drawn and _player.skill is Wielding and _wield().play.striking(), "")
	await _wait(1.0)
	await _tap(&"put_away")
	await _wait(0.2)
	_check("put away sheathes and does not draw again", not _player.gear.drawn and _player.skill == null, "")
	await _tap(&"put_away")
	_check("the same button draws", _player.gear.drawn, "")
	_player.gear.choose(&"axe")
	await _wait(0.1)
	_check("another weapon at once", _wield().id == &"axe" and _player.gear.drawn, "")
	_player.gear.choose(&"bow")
	await _wait(0.1)
	_check("the bow, too", _player.skill is Archery and _player.gear.drawn, "")
	_player.gear.choose(&"sword")


func _rows() -> void:
	await _stand(Vector2(-13, 30))
	var man: Figure = await _person(Vector2(-13, 27.2), 1.0)
	var hits: Array[float] = []
	_wield().landed.connect(func(_what: Object, _of: StringName) -> void: hits.append(_seconds))
	var start: float = _seconds
	for i: int in 3:
		await _tap(&"use")
		await _wait(0.24)
	await _wait(0.6)
	_check("three taps are three hits, the step closes the distance", hits.size() == 3, "%s after %.2f s" % [hits.size(), hits[0] - start if not hits.is_empty() else -1.0])
	_check("he lives, is hurt and has an own will", not man.blow.is_down() and man.blow.life < 1.5 and man.blow.will.busy(), "life %.1f" % man.blow.life)
	man.queue_free()
	# The steps have led on; the next one shall stand right ahead, not beside.
	await _stand(Vector2(-13, 30))
	_player.gear.draw()
	man = await _person(Vector2(-13, 28.4), 1.0)
	hits.clear()
	# Drawn anew, it is another skill.
	if not _wield().landed.has_connections():
		_wield().landed.connect(func(_what: Object, _of: StringName) -> void: hits.append(_seconds))
	Input.action_press(&"use")
	await _wait(0.6)
	Input.action_release(&"use")
	await _wait(0.5)
	_check("a held blow is a strong one", hits.size() == 1 and man.blow.life < 2.3, "life %.1f" % (man.blow.life if man.blow != null else -1.0))
	for i: int in 6:
		if man.blow == null or not man.blow.is_down():
			await _tap(&"use")
			await _wait(0.35)
	await _wait(1.0)
	_check("in the end he lies there, dead", man.blow != null and man.blow.state == FigureBlow.State.DEAD, "")
	man.queue_free()


## In the player's own picture the struck one is not hidden by the own back:
## metres between both, measured across the view.
func _seen() -> void:
	for locks: bool in [false, true]:
		await _stand(Vector2(-13, 30))
		var man: Figure = await _person(Vector2(-13, 27.6), 1.0)
		man.wake().stays = true
		_player.gear.choose(&"sword")
		_player.gear.draw()
		if locks:
			Input.action_press(&"aim")
		await _wait(0.5)
		var apart: Array[float] = []
		_wield().landed.connect(func(_what: Object, _of: StringName) -> void:
			var eye: Transform3D = get_viewport().get_camera_3d().global_transform.affine_inverse()
			var own: Vector3 = eye * (_player.global_position + Vector3.UP * 1.2)
			var his: Vector3 = eye * (man.blow.held().origin + Vector3.UP * 1.2)
			apart.append(absf(his.x / -his.z - own.x / -own.z) * -own.z))
		for i: int in 3:
			await _tap(&"use")
			await _wait(0.3)
		await _wait(0.4)
		Input.action_release(&"aim")
		var least: float = apart.slice(1).min() if apart.size() > 1 else 0.0
		_check("one sees the hit past the own back, %s" % ("locked on" if locks else "free"), least > 0.55, "metres aside %s" % str(apart.map(func(x: float) -> String: return "%.2f" % x)))
		man.queue_free()
		await _wait(0.2)


## Who has walked up to somebody still has the weapon in the hands.
func _their_hands() -> void:
	await _stand(Vector2(-13, 30))
	for id: StringName in [&"sword", &"spear", &"halberd"]:
		var man: Figure = await _person(Vector2(-13, 24.5), 0.0, true)
		man.wake().weapon = id
		man.blow.will.fight(_player)
		await _wait(1.6)
		var worst: float = 0.0
		for i: int in 60:
			await get_tree().process_frame
			_player.life.left = 5.0
			if man.motion.grips.size() == 2 and man.blow.state == FigureBlow.State.WELL:
				for hand: int in 2:
					worst = maxf(worst, (man.motion.hand_place(hand).origin - man.motion.grips[hand].origin).length())
		var walked: float = man.blow.held().origin.distance_to(man.global_position)
		_check("the hands of an opponent stay on the %s" % id, walked > 1.0 and worst < 0.12, "worst %.2f m after %.1f m of way" % [worst, walked])
		man.queue_free()
		await _wait(0.2)


func _answers() -> void:
	await _stand(Vector2(-13, 30))
	# One is taken away in the middle of a blow: the next one must strike all the same.
	var gone: Figure = await _person(Vector2(-13, 28.6), 0.0)
	gone.wake().fight(_player)
	for i: int in 600:
		await get_tree().process_frame
		if gone.blow.will.threat > 0.2:
			break
	_check("somebody lifts the weapon", gone.blow.will.threat > 0.2, "")
	gone.queue_free()
	await _wait(0.2)
	_player.life.left = 5.0
	var man: Figure = await _person(Vector2(-13, 28.6), 0.0)
	man.wake().fight(_player)
	await _wait(5.0)
	_check("a brave one hits back", _player.life.left < 5.0, "hearts %.1f" % _player.life.left)
	await _wait(1.0)
	_player.life.left = 5.0
	Input.action_press(&"aim")
	await _wait(6.0)
	_check("a guard stops it, and he is held in view", _player.life.left > 4.99 and _wield().target != null and _wield().target.thing == man, "hearts %.1f" % _player.life.left)
	var opened: Array[int] = [0]
	_wield().opened.connect(func() -> void: opened[0] += 1)
	var slowest: float = 1.0
	var before: Vector3 = _player.global_position
	for i: int in 900:
		await get_tree().process_frame
		slowest = minf(slowest, Engine.time_scale)
		if man.blow.will.threat > 0.97 and opened[0] == 0 and _player.is_on_floor():
			Input.action_press(&"move_right")
			await _tap(&"jump")
			Input.action_release(&"move_right")
		if opened[0] > 0 and slowest < 0.9:
			break
	_check("a step at the last moment slows everything", opened[0] > 0 and slowest < 0.5, "%d, %.2f, %.1f m" % [opened[0], slowest, before.distance_to(_player.global_position)])
	Input.action_release(&"aim")
	var until: int = Time.get_ticks_msec() + 3000
	while Engine.time_scale < 0.99 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_check("and then it is as fast as before", is_equal_approx(Engine.time_scale, 1.0), str(Engine.time_scale))
	man.queue_free()


func _falling() -> void:
	await _stand(Vector2(-13, 60))
	await _wait(8.0)
	await _stand(Vector2(-13, 30))
	_player.life.left = 0.5
	Hit.strike(_player, &"sword", 1.0, Vector3.BACK)
	await _wait(1.0)
	var down: bool = _player.life.is_down() and (_player.get_node("Body") as Figure).blow.is_down()
	await _wait(3.5)
	var far: float = _player.global_position.distance_to(_shape.on_ground(Vector2(-13, 30)))
	_check("the player falls and wakes nearby, all hearts back", down and not _player.life.is_down() and far > 10.0 and _player.life.left > 4.9, "%.0f m away" % far)
	var at: Vector3 = _player.global_position
	Input.action_press(&"move_forward")
	await _wait(1.0)
	Input.action_release(&"move_forward")
	_check("and walks again", _player.global_position.distance_to(at) > 1.0, "")


func _others() -> void:
	await _stand(Vector2(-13, 30))
	var man: Figure = await _person(Vector2(-13, 28.6), 0.0)
	var witness: Figure = await _person(Vector2(-10, 27.0), 1.0)
	var guard: Figure = await _person(Vector2(-16, 27.0), 1.0, true)
	Hit.strike(man, &"sword", 1.0, Vector3.FORWARD, Vector3.INF, _player)
	await _wait(1.5)
	_check("a witness runs, an armed one helps", witness.blow.will.wish == FigureWill.Wish.FLEE and guard.blow.will.wish == FigureWill.Wish.FIGHT, "")
	var gone: float = witness.blow.held().origin.distance_to(witness.global_position)
	_check("the witness has come away", gone > 3.0, "%.1f m" % gone)
	guard.queue_free()
	man.queue_free()
	witness.blow.will.go_home()
	await _wait(14.0)
	_check("later the witness is home again", not witness.blow.busy(), "%.1f m" % witness.blow.held().origin.distance_to(witness.global_position))
	witness.queue_free()


func _archery() -> void:
	await _stand(Vector2(-13, 30))
	_player.gear.choose(&"bow")
	_player.gear.draw()
	var man: Figure = await _person(Vector2(-13, 8.0), 1.0)
	(_player.get_node("CameraRig") as Node3D).set("pitch", 0.0)
	Input.action_press(&"use")
	await _wait(0.7)
	# A little beside him.
	var camera: Camera3D = _player.get_node("CameraRig/Arm/Camera")
	var to: Vector3 = man.global_position + Vector3(0.45, 1.2, 0) - camera.global_position
	_player.get_node("CameraRig").set("yaw", atan2(-to.x, -to.z))
	_player.get_node("CameraRig").set("pitch", asin(to.normalized().y))
	await _wait(0.5)
	Input.action_release(&"use")
	var start: float = _seconds
	while man.blow.life > 3.9 and _seconds < start + 2.0:
		await get_tree().process_frame
	_check("an arrow that flies a little beside still meets, soon", man.blow.life < 3.9, "%.2f s over 22 m" % (_seconds - start))
	man.queue_free()
	Input.action_press(&"use")
	await _wait(0.5)
	await _tap(&"jump")
	await _wait(0.1)
	var slow: float = Engine.time_scale
	Input.action_release(&"use")
	await _wait(1.0)
	_check("aiming in a jump slows time, only there", slow < 0.5 and is_equal_approx(Engine.time_scale, 1.0), "%.2f" % slow)


## A weapon for both hands is held with both, all through the row of blows.
func _both_hands() -> void:
	for id: StringName in [&"two_hander", &"halberd", &"spear", &"axe"]:
		await _stand(Vector2(-13, 30))
		_player.gear.choose(id)
		_player.gear.draw()
		await _wait(0.6)
		var motion: FigureMotion = _wield().motion
		var worst: float = 0.0
		var off: int = 0
		var all: int = 0
		for i: int in 130:
			if i in [0, 35, 70]:
				Input.action_press(&"use")
			elif i in [3, 38, 73]:
				Input.action_release(&"use")
			await get_tree().process_frame
			if i > 12 and _wield() != null and _wield().play.striking():
				var far: float = (motion.hand_place(0).origin - motion.grips[0].origin).length()
				worst = maxf(worst, far)
				all += 1
				off += 1 if far > 0.07 else 0
		_check("%s: the left hand stays on it" % id, all > 0 and off <= all * 0.05, "worst %.2f m, off in %d of %d pictures" % [worst, off, all])


func _all_weapons() -> void:
	for id: StringName in Gear.ALL:
		if Gear.INFO[id].kind in [&"bow", &"hook", &"bomb", &"boomerang", &"hoist"]:
			continue
		await _stand(Vector2(-13, 30))
		_player.life.left = 5.0
		_player.gear.choose(id)
		_player.gear.draw()
		var man: Figure = await _person(Vector2(-13, 28.6), 1.0)
		var first: Array[float] = [-1.0]
		_wield().landed.connect(func(_what: Object, _of: StringName) -> void:
			if first[0] < 0.0:
				first[0] = _seconds)
		var start: float = _seconds
		await _tap(&"use")
		await _wait(0.9)
		_check("%s meets" % id, first[0] > 0.0, "after %.2f s, life left %.1f" % [first[0] - start, man.blow.life if man.blow != null else -1.0])
		man.queue_free()


func _ways() -> void:
	_player.gear.choose(&"sword")
	FightWay.choose(&"free")
	await _stand(Vector2(-13, 30))
	_player.gear.draw()
	var man: Figure = await _person(Vector2(-13, 25.7), 1.0)
	await _tap(&"use")
	await _wait(0.7)
	_check("B leaps to somebody 4.3 m away and hits", man.blow.life < 4.0, "life %.1f" % man.blow.life)
	man.queue_free()
	await _wait(0.8)
	await _stand(Vector2(-13, 30))
	_player.gear.draw()
	# Ahead and a little aside, so that turning to it would be seen.
	man = await _person(Vector2(-10.5, 24.0), 1.0)
	await _tap(&"use")
	await _wait(0.12)
	_check("B lets somebody 6.5 m away alone", (_player.skill as Wielding).get("_struck_at") == null, "")
	await _wait(0.8)
	man.queue_free()
	FightWay.choose(&"heavy")
	await _stand(Vector2(-13, 30))
	_player.gear.draw()
	man = await _person(Vector2(-13, 28.6), 1.0)
	await _tap(&"use")
	await _wait(0.9)
	var fell: bool = man.blow.state == FigureBlow.State.OUT and man.blow.life > 0.0
	await _wait(2.2)
	_check("C throws to the ground, and they get up again", fell and not man.blow.is_down(), "life %.1f" % man.blow.life)
	man.queue_free()
	FightWay.choose(&"guard")
	for id: StringName in [&"quick", &"strong"]:
		BowWay.choose(id)
		_player.gear.choose(&"bow")
		await _stand(Vector2(-13, 30))
		_player.gear.draw()
		man = await _person(Vector2(-11.5 if id == &"quick" else -13.0, 16.0), 1.0)
		var archery := _player.skill as Archery
		Input.action_press(&"use")
		await _wait(0.5)
		if id == &"strong":
			await _wait(1.0)
			# Turn until the last dot lies on him.
			for i: int in 60:
				var arc: PackedVector3Array = archery.hud.arc
				if not arc.is_empty():
					var to: Vector3 = arc[-1]
					var goal: Vector3 = man.global_position + Vector3.UP * 1.0
					for point: Vector3 in arc:
						if absf(point.z - goal.z) < absf(to.z - goal.z):
							to = point
					var rig: Node3D = _player.get_node("CameraRig")
					rig.set("yaw", float(rig.get("yaw")) + clampf((to.x - goal.x) * 0.02, -0.05, 0.05))
					rig.set("pitch", float(rig.get("pitch")) + clampf((goal.y - to.y) * 0.02, -0.05, 0.05))
				await get_tree().process_frame
		Input.action_release(&"use")
		await _wait(1.0)
		_check("bow %s meets" % id, man.blow.life < 4.0, "life %.1f" % man.blow.life)
		man.queue_free()
	BowWay.choose(&"steady")


# --- Helpers -------------------------------------------------------------------

var _seconds: float = 0.0


func _process(delta: float) -> void:
	_seconds += delta


func _wield() -> Wielding:
	return _player.skill as Wielding


## fear: 1 = always runs, 0 = always fights.
func _person(at: Vector2, fear: float, armed: bool = false) -> Figure:
	var one := Figure.new()
	one.look = FigureLook.new()
	one.look.armed = armed
	_world.add_child(one)
	one.global_position = _shape.on_ground(at)
	await get_tree().process_frame
	one.wake().courage = fear
	return one


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _stand(at: Vector2) -> void:
	var drawn: bool = _player.gear.drawn
	_player.put_at(_shape.on_ground(at, 0.05), 0.0)
	await _wait(0.4)
	if drawn:
		_player.gear.draw()
	await _wait(0.2)


func _wait(seconds: float) -> void:
	var until: float = _seconds + seconds
	while _seconds < until:
		await get_tree().process_frame


func _check(what: String, fine: bool, detail: String) -> void:
	if not fine:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if fine else "FAIL", what, detail])
