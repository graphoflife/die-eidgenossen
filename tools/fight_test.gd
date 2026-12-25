extends Node
## Open tools/fight_test.tscn and press F6. The player fights by itself: do
## guard, parry, step and roll do what they promise, are all opponents fair,
## and does nobody get stuck or walk through walls? fight_test, _2 and _3 are
## the parts, to run side by side: every parts-th step, together all of them.

@export var part: int = 0
@export var parts: int = 3

const TIME_SCALE: float = 2.5
const LONGEST_FIGHT: float = 110.0

var _player: Player
var _rig: Node3D
var _yard: FightYard
var _survival: Survival
var _failures: int = 0


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_survival = _player.get_node("Survival")
	_yard = get_tree().get_first_node_in_group(&"fight_yard")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	# Sorted so that all three parts take about equally long, near two minutes.
	var steps: Array[Callable] = [
		_test_heavy, _test_lesson, _test_wall.bind(_yard.master),
		_test_good_fighter.bind([_yard.youth] as Array[Opponent]), _test_good_fighter.bind([_yard.halberdier] as Array[Opponent]), _test_wall.bind(_yard.halberdier),
		_test_idle_fighter.bind(_yard.master), _test_good_fighter.bind([_yard.youth, _yard.friend] as Array[Opponent]), _test_wall.bind(_yard.youth),
		_test_idle_fighter.bind(_yard.halberdier), _test_step_and_roll, _test_wall.bind(_yard.master),
		_test_wall.bind(_yard.friend), _test_guards, _test_good_fighter.bind([_yard.master] as Array[Opponent]),
	]
	for i: int in steps.size():
		if i % parts == part:
			var began: int = Time.get_ticks_msec()
			await steps[i].call()
			print("      step %d took %.0f s" % [i, (Time.get_ticks_msec() - began) * 0.001])
	print("fight test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


# --- Rules ------------------------------------------------------------------------

## Two fighters without bodies: only what a blow does.
func _test_guards() -> void:
	var a := Node3D.new()
	var b := Node3D.new()
	add_child(a)
	add_child(b)
	b.position = Vector3(0, 0, -1.8)
	var results: Dictionary = {}
	for case: Array in [["fresh, right side", FightWeapon.Kind.LONG_SWORD, SwordPlay.Cut.RIGHT, SwordPlay.Cut.LEFT, 0.1],
			["early, right side", FightWeapon.Kind.LONG_SWORD, SwordPlay.Cut.RIGHT, SwordPlay.Cut.LEFT, 0.6],
			["fresh, wrong side", FightWeapon.Kind.LONG_SWORD, SwordPlay.Cut.RIGHT, SwordPlay.Cut.RIGHT, 0.1],
			["thrust, wrong side", FightWeapon.Kind.LONG_SWORD, SwordPlay.Cut.THRUST, SwordPlay.Cut.ABOVE, 0.1],
			["thrust, shield", FightWeapon.Kind.SWORD_BUCKLER, SwordPlay.Cut.THRUST, SwordPlay.Cut.ABOVE, 0.6]]:
		var one := Combatant.new(FightWeapon.make(FightWeapon.Kind.LONG_SWORD), a, 3)
		var two := Combatant.new(FightWeapon.make(case[1]), b, 3)
		one.play.strike(case[2])
		two.play.guard(case[3])
		two.play.parried_for = case[4]
		results[case[0]] = one.blow_against(two, Vector3.FORWARD, Vector3.BACK)
		if case[0] == "fresh, right side":
			_check("a parry opens the other one for about a second", one.play.shock == 1.0 and one.play.recovers < 1.0, "")
	_check("a guard in the last moment on the right side throws the blow back", results["fresh, right side"] == Combatant.Outcome.PARRIED, "")
	_check("an early guard only stops it", results["early, right side"] == Combatant.Outcome.GUARDED and results["fresh, wrong side"] == Combatant.Outcome.GUARDED, "")
	_check("a thrust passes a guard on the wrong side, but not a buckler", results["thrust, wrong side"] == Combatant.Outcome.HIT and results["thrust, shield"] == Combatant.Outcome.GUARDED, str(results))
	var tired := Combatant.new(FightWeapon.make(FightWeapon.Kind.LONG_SWORD), b, 3)
	tired.strength = 0.1
	tired.play.guard(SwordPlay.Cut.LEFT)
	tired.play.parried_for = 0.6
	var strong := Combatant.new(FightWeapon.make(FightWeapon.Kind.LONG_SWORD), a, 3)
	strong.play.strike(SwordPlay.Cut.RIGHT, 1.0, true)
	_check("a heavy blow breaks tired arms", strong.blow_against(tired, Vector3.FORWARD, Vector3.BACK) == Combatant.Outcome.BROKEN, "")
	a.queue_free()
	b.queue_free()


## What would a blow do at each moment of a step and a roll?
func _test_step_and_roll() -> void:
	await _place(Vector2(-13, 12), 0.0)
	var skill: Fencing = _yard.fence([_yard.master])
	_calm(_yard.master)
	await _wait(0.6)
	var from: Vector3 = _player.global_position
	Input.action_press(&"move_right")
	await _tap(&"jump")
	var safe: Array[float] = []
	var clock: float = 0.0
	while clock < 0.5:
		await get_tree().process_frame
		clock += get_process_delta_time()
		if skill.me.safe:
			safe.append(clock)
	Input.action_release(&"move_right")
	var far: float = _player.global_position.distance_to(from)
	_check("a step goes aside and is safe for a moment only", far > 0.7 and far < 2.6 and not safe.is_empty() and safe[-1] < 0.34, "%.1f m, safe %.2f-%.2f s" % [far, safe[0] if not safe.is_empty() else -1.0, safe[-1] if not safe.is_empty() else -1.0])
	await _wait(0.6)
	_survival.stamina = 1.0
	Input.action_press(&"move_right")
	await _tap(&"roll")
	var inside: Vector2i = Vector2i.ZERO
	var outside: Vector2i = Vector2i.ZERO
	var now: float = -1.0
	while _player.moves.kind == Moves.Kind.ROLL:
		# The skill has last looked at the clock in the frame before this one.
		var t: float = now
		await get_tree().process_frame
		now = _player.moves.time
		if t < 0.0:
			continue
		_yard.master.global_position = _player.global_position + Vector3(0, 0, -1.3)
		var ghost := Combatant.new(FightWeapon.make(FightWeapon.Kind.LONG_SWORD), _yard.master, 3)
		ghost.play.strike(SwordPlay.Cut.ABOVE)
		var dodged: bool = ghost.blow_against(skill.me, Vector3.BACK, Vector3.FORWARD) == Combatant.Outcome.DODGED
		if t > skill.roll_safe.x + 0.02 and t < skill.roll_safe.y - 0.02:
			inside += Vector2i(1 if dodged else 0, 1)
		elif t < skill.roll_safe.x - 0.02 or t > skill.roll_safe.y + 0.02:
			outside += Vector2i(1 if dodged else 0, 1)
	_release()
	_check("the roll protects in its window and only there", inside.y > 2 and inside.x == inside.y and outside.y > 1 and outside.x == 0, "inside %d of %d, outside %d of %d" % [inside.x, inside.y, outside.x, outside.y])
	_player.put_away()
	await _peace()


func _test_heavy() -> void:
	await _place(Vector2(-13, 9), 0.0)
	var skill: Fencing = _yard.fence([_yard.master])
	_calm(_yard.master)
	_yard.master.global_position = _player.global_position + Vector3(0, 0, -1.7)
	await _wait(0.5)
	var before: int = _yard.master.me.hits_left
	var waits: bool = true
	# About every second time he guards or strikes by luck; then once more.
	for i: int in 12:
		_calm(_yard.master)
		_yard.master.me.strength = 1.0
		_yard.master.global_position = _player.global_position + Vector3(0, 0, -1.7)
		_survival.stamina = 1.0
		await get_tree().process_frame
		Input.action_press(&"use")
		await _wait(0.7)
		waits = waits and (skill.play.held_back and not skill.play.met or not skill.play.striking())
		Input.action_release(&"use")
		await _wait(0.5)
		if _yard.master.me.hits_left < before:
			break
		await _wait(0.8)
	_check("a held cut waits and lands twice as hard", waits and before - _yard.master.me.hits_left == 2, "%d hits, waited %s, last seen %.2f m away, %s" % [before - _yard.master.me.hits_left, waits, _yard.master.global_position.distance_to(_player.global_position), FightMind.Act.keys()[_yard.master.mind.act]])
	await _wait(0.8)
	# He neither strikes nor guards now: a hit of his would take the guard down for a moment.
	_yard.master.global_position = _player.global_position + Vector3(0, 0, -1.7)
	_yard.master.me.play.break_off(0.0)
	_yard.master.set_physics_process(false)
	_yard.master.set_process(false)
	before = _yard.master.me.hits_left
	await get_tree().process_frame
	Input.action_press(&"use")
	await _wait(0.35)
	Input.action_press(&"aim")
	await _wait(0.2)
	Input.action_release(&"use")
	await _wait(0.4)
	_check("a raised cut can be broken off into a guard", _yard.master.me.hits_left == before and skill.play.parrying, "")
	_release()
	await _wait(0.5)
	# A press right after a timer would be missed.
	await get_tree().process_frame
	Input.action_press(&"use")
	await _wait(0.1)
	Input.action_release(&"use")
	await _wait(0.8)
	_check("without the guard the same cut lands", _yard.master.me.hits_left < before, "")
	_yard.master.set_physics_process(true)
	_yard.master.set_process(true)
	_release()
	_player.put_away()
	await _peace()


func _test_lesson() -> void:
	await _place(Vector2(-13, 13), 0.0)
	_yard.stations[&"lesson"].used.emit()
	var skill := _player.skill as FightLesson
	var done: Array[bool] = []
	skill.finished.connect(func(good: bool) -> void: done.append(good))
	var seconds: float = 0.0
	while done.is_empty() and seconds < LONGEST_FIGHT:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		if not done.is_empty() or not is_instance_valid(skill):
			break
		_survival.stamina = 1.0
		var threat: float = _seconds_to_blow(_yard.master)
		match skill.stage:
			FightLesson.Stage.GUARD:
				_guard(skill, _yard.master, threat < 0.8)
			FightLesson.Stage.PARRY:
				_guard(skill, _yard.master, threat < 0.14)
			FightLesson.Stage.ANSWER:
				_guard(skill, _yard.master, threat < 0.14)
				if _yard.master.me.play.shock > 0.4 and not skill.play.striking():
					Input.action_release(&"aim")
					await _tap(&"use")
			FightLesson.Stage.STEP:
				Input.action_release(&"aim")
				if threat < 0.12:
					Input.action_press(&"move_right")
					await _tap(&"jump")
					Input.action_release(&"move_right")
	_release()
	_check("the first lesson can be learned", done == [true], "stage %d after %.0f s" % [skill.stage if is_instance_valid(skill) else 4, seconds])
	await _peace()


## From behind the wall: everybody has to walk around it.
func _test_wall(one: Opponent) -> void:
	await _place(Vector2(-20.4, 3.6), -60.0)
	one.global_position = TerrainShape.shared().on_ground(Vector2(-15.2, 7.6), 0.05)
	_survival.stamina = 1.0
	var skill: Fencing = _yard.fence([one])
	skill.bout.leaves_after = 30.0
	var seconds: float = 0.0
	var came: float = INF
	var inside: int = 0
	while seconds < 9.0 and is_instance_valid(skill) and _player.skill == skill:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		skill.me.hits_left = skill.me.hits_most
		inside += 1 if _in_a_wall(one) else 0
		if one.global_position.distance_to(_player.global_position) < one.me.weapon().reach + 0.2:
			came = minf(came, seconds)
	_check("%s finds the way around the wall" % one.temper.id, came < 9.0 and inside == 0, "%.1f s, %d frames inside something" % [came, inside])
	_player.put_away()
	await _peace()


# --- People -----------------------------------------------------------------------

## Stops at the last moment, strikes when the other stands open, rests when tired.
func _test_good_fighter(against: Array[Opponent]) -> void:
	await _place(Vector2(-13, 13), 0.0)
	_survival.stamina = 1.0
	var who: String = " and ".join(against.map(func(one: Opponent) -> String: return String(one.temper.id)))
	var skill: Fencing = _yard.fence(against)
	var bout: Bout = skill.bout
	var ends: Array[bool] = []
	skill.finished.connect(func(won: bool) -> void: ends.append(won))
	var count: Dictionary = {}
	bout.struck.connect(func(outcome: Combatant.Outcome, hero: bool) -> void:
		var key: String = ("I " if hero else "they ") + String(Combatant.Outcome.keys()[outcome]).to_lower()
		count[key] = count.get(key, 0) + 1)
	var seconds: float = 0.0
	var both: int = 0
	var shortest_warning: float = INF
	var warned: Dictionary = {}
	var stuck: float = 0.0
	var inside: int = 0
	var last_blow: Dictionary = {}
	var shortest_gap: float = INF
	while ends.is_empty() and seconds < LONGEST_FIGHT:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		seconds += delta
		if not is_instance_valid(skill) or not ends.is_empty():
			break
		var threats: int = 0
		var next: float = INF
		var from: Opponent = null
		for one: Opponent in against:
			inside += 1 if _in_a_wall(one) else 0
			if one.mind.threat >= 0:
				threats += 1
				warned[one] = float(warned.get(one, 0.0)) + delta
				if one.me.play.frozen <= 0.0 and _seconds_to_blow(one) < next:
					next = _seconds_to_blow(one)
					from = one
				if one.me.play.striking() and not one.me.play.met and not last_blow.get(one, -1.0) == -2.0:
					shortest_warning = minf(shortest_warning, warned[one] + maxf(_seconds_to_blow(one), 0.0))
					for other: Opponent in last_blow:
						if other != one:
							shortest_gap = minf(shortest_gap, seconds - float(last_blow[other]))
					last_blow[one] = seconds
			else:
				warned[one] = 0.0
			var far: float = one.global_position.distance_to(_player.global_position)
			if one.state == Opponent.State.FIGHT and far > 5.0 and Vector2(one.velocity.x, one.velocity.z).length() < 0.2:
				stuck += delta
		both += 1 if threats > 1 else 0
		if from != null:
			_guard(skill, from, next < 0.15)
		else:
			Input.action_release(&"aim")
			var goal: Opponent = skill.target
			var far: float = goal.global_position.distance_to(_player.global_position)
			var open: bool = goal.me.play.shock > 0.35 and far < skill.play.weapon.reach
			_walk(far > skill.play.weapon.reach - 0.25 and (goal.me.play.shock > 0.35 or goal.mind.tired or far > 4.0))
			if (open or goal.mind.tired and far < 1.9) and skill.play.may_chain() and skill.play.can_act():
				await _tap(&"use")
	_release()
	_check("a good fighter beats: %s" % who, ends == [true], "%.0f s, %d hits left, %s" % [seconds, skill.me.hits_left if is_instance_valid(skill) else -1, count])
	_check("%s: every blow is announced" % who, shortest_warning > 0.34, "shortest warning %.2f s" % shortest_warning)
	_check("%s: nobody stuck or inside a wall" % who, stuck < 1.0 and inside == 0, "%.1f s stuck, %d frames inside" % [stuck, inside])
	if against.size() > 1:
		_check("two take turns", both == 0 and shortest_gap > 0.6, "both at once in %d frames, shortest gap %.2f s" % [both, shortest_gap])
	await _peace()


func _test_idle_fighter(one: Opponent) -> void:
	await _place(Vector2(-13, 12), 0.0)
	_survival.stamina = 1.0
	var skill: Fencing = _yard.fence([one])
	var ends: Array[bool] = []
	skill.finished.connect(func(won: bool) -> void: ends.append(won))
	var seconds: float = 0.0
	while ends.is_empty() and seconds < 60.0:
		await get_tree().process_frame
		seconds += get_process_delta_time()
	await _wait(1.2)
	var sits: bool = (_player.get_node("Body") as Figure).motion.sitting
	await _wait(3.0)
	var stands: bool = not (_player.get_node("Body") as Figure).motion.sitting and _player.skill == null and not _player.rooted
	_check("who only stands there ends on his seat and gets up again (%s)" % one.temper.id, ends == [false] and sits and stands, "%.0f s, sits %s, stands %s" % [seconds, sits, stands])
	await _peace()


# --- Helpers ------------------------------------------------------------------------

## Seconds until the blade of this one arrives, INF = nothing to see.
func _seconds_to_blow(one: Opponent) -> float:
	var play: SwordPlay = one.me.play
	if play.striking() and not play.met:
		return (play._wind_up + play._beat().y * SwordPlay.MEETS_AT - play.time) / play.pace
	return INF


func _guard(skill: Fencing, one: Opponent, now: bool) -> void:
	if one.mind.threat >= 0:
		skill.play.side = SwordPlay.against((one.me.play.side if one.me.play.striking() else one.mind.threat) as SwordPlay.Cut)
	if now:
		Input.action_press(&"aim")
	else:
		Input.action_release(&"aim")


func _walk(forward: bool) -> void:
	if forward:
		Input.action_press(&"move_forward")
	else:
		Input.action_release(&"move_forward")


## This one only stands there.
func _calm(one: Opponent) -> void:
	one.mind.temper = FightTemper.master()
	one.mind.temper.pause = Vector2(99, 99)
	one.mind.temper.guards = -2.0
	one.mind.temper.steps_back = 0.0
	one.mind.temper.distance = 0.75
	one.mind._next = 99.0


func _in_a_wall(one: Opponent) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var thin := CapsuleShape3D.new()
	thin.radius = 0.22
	thin.height = 1.2
	query.shape = thin
	query.transform = Transform3D(Basis.IDENTITY, one.global_position + Vector3.UP * 0.95)
	query.exclude = [one.get_rid(), _player.get_rid()]
	for hit: Dictionary in _player.get_world_3d().direct_space_state.intersect_shape(query, 4):
		if hit.collider is StaticBody3D:
			return true
	return false


## Everybody back to his place, for the next test.
func _peace() -> void:
	_release()
	await _wait(0.3)
	_player.put_away()
	for one: Opponent in [_yard.master, _yard.youth, _yard.friend, _yard.halberdier]:
		one.mind.temper = one.temper
		one.figure.stand()
		one._to(Opponent.State.REST)
		one.global_position = one._home.origin
		one.velocity = Vector3.ZERO
	await _wait(0.3)


func _place(at: Vector2, yaw_deg: float) -> void:
	_release()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.rooted = false
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_rig.set("yaw", deg_to_rad(yaw_deg))
	_rig.call("snap")
	await _wait(0.3)


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_right", &"run", &"use", &"aim", &"jump", &"roll", &"interact"]:
		Input.action_release(action)


func _tap(action: StringName) -> void:
	if action == &"roll":
		await get_tree().physics_frame
	else:
		await get_tree().process_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release(action)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
