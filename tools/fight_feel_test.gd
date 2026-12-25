extends Node
## Open tools/fight_feel_test.tscn and press F6. Measures the answer of the
## weapon in the three characters of FightStyle, in pictures of 1/60 s: from
## the button to the first movement, and to the hit. Then the rules of rows,
## answers and help. Run with --fixed-fps 60.

const PICTURE: float = 1.0 / 60.0

var _player: Player
var _yard: FightYard
var _skill: Fencing
var _failures: int = 0


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_yard = get_tree().get_first_node_in_group(&"fight_yard")
	await _wait(1.0)
	await _test_times()
	FightStyle.now = FightStyle.middle()
	await _test_row()
	await _test_early_button()
	await _test_answers()
	await _test_help()
	await _test_feint()
	await _test_slow_end()
	FightStyle.now = FightStyle.middle()
	print("fight feel test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_times() -> void:
	var seen: Dictionary = {}
	for style: FightStyle in [FightStyle.before(), FightStyle.middle(), FightStyle.light()]:
		FightStyle.now = style
		for tap: int in [3, 6]:
			await _fight(1.9)
			seen["%s %d" % [style.id, tap]] = await _one_cut(tap)
		await _fight(1.9)
		var heavy: Vector3 = await _one_cut(26)
		print("      %-7s tap 50 ms: moves %d, hits %d | tap 100 ms: moves %d, hits %d | held 430 ms: hits %d after letting go; stands still %d" % [style.id,
				seen["%s 3" % style.id].x, seen["%s 3" % style.id].y, seen["%s 6" % style.id].x, seen["%s 6" % style.id].y, heavy.y - 26, heavy.z])
	_check("middle: the blade moves within two pictures", seen["middle 3"].x <= 2, "%d" % seen["middle 3"].x)
	_check("middle: a light cut hits after 0.13 to 0.20 s", int(seen["middle 3"].y) in range(7, 13) and int(seen["middle 6"].y) in range(7, 13), "%.2f and %.2f s" % [seen["middle 3"].y * PICTURE, seen["middle 6"].y * PICTURE])
	_check("and in not much more than half the old time", seen["middle 6"].y < seen["before 6"].y * 0.6, "%d instead of %d" % [seen["middle 6"].y, seen["before 6"].y])


## x: pictures until the point of the blade has moved 3 cm, y: until the hit, z: how long both stand still.
func _one_cut(tap: int) -> Vector3:
	var weapon: Node3D = _skill.get("_weapon")
	await _picture_begins()
	var into: Transform3D = _player.global_transform.affine_inverse()
	var from: Vector3 = into * weapon.to_global(Vector3(0, 0.8, 0))
	var landed: int = _skill.landed_hits
	Input.action_press(&"use")
	var result := Vector3(-1, -1, 0)
	for i: int in 90:
		_still(1.9)
		await get_tree().process_frame
		if i + 1 == tap:
			Input.action_release(&"use")
		var now: Vector3 = _player.global_transform.affine_inverse() * weapon.to_global(Vector3(0, 0.8, 0))
		if result.x < 0 and now.distance_to(from) > 0.03:
			result.x = i + 1
		if result.y < 0 and _skill.landed_hits > landed:
			result.y = i + 1
		if _skill.play.frozen > 0.0:
			result.z += 1
	return result


func _test_row() -> void:
	await _fight(1.8)
	var sides: Array[int] = []
	var forces: Array[float] = []
	var times: Array[int] = []
	var clock: int = 0
	await _picture_begins()
	for i: int in 110:
		if i % 9 == 0 and i < 40:
			Input.action_press(&"use")
		if i % 9 == 4:
			Input.action_release(&"use")
		var before: int = _skill.landed_hits
		await get_tree().process_frame
		clock += 1
		_still(1.8)
		if _skill.landed_hits > before and times.size() < 3:
			sides.append(_skill.play.side)
			forces.append(_skill.play.force)
			times.append(clock)
	_release()
	var differ: bool = sides.size() == 3 and sides[0] != sides[1] and sides[1] != sides[2]
	_check("three quick taps are a row from different sides, the last one stronger", differ and forces[2] > forces[0] * 1.2, "sides %s, force %s, hits at %s" % [sides, forces, times])


func _test_early_button() -> void:
	for early: Array in [[0.10, true], [0.5, false]]:
		await _fight(1.8)
		_skill.play.break_off(1.0, 1.0 / (early[0] as float) * 0.76)
		await _tap(&"use")
		var began: bool = false
		for i: int in 45:
			await get_tree().process_frame
			began = began or _skill.play.striking()
		_check("a button %.2f s too early %s" % [early[0], "counts" if early[1] else "is forgotten"], began == early[1], "")


## A parry, and a step past the blow: both open the other one, and the answer counts double.
func _test_answers() -> void:
	await _fight(1.8)
	var man: Opponent = _yard.master
	_skill.me.play.guard(SwordPlay.Cut.LEFT)
	man.me.play.strike(SwordPlay.Cut.RIGHT)
	var outcome: Combatant.Outcome = man.me.blow_against(_skill.me, -man.global_basis.z, -(_player.get_node("Body") as Node3D).global_basis.z)
	_skill.call("_on_struck", outcome, false)
	_skill.me.play.parrying = false
	var before: int = man.me.hits_left
	await _tap(&"use")
	for i: int in 24:
		_still(1.8)
		await get_tree().process_frame
	_check("the answer to a parry hits twice as hard", outcome == Combatant.Outcome.PARRIED and before - man.me.hits_left == 2, "%d" % (before - man.me.hits_left))
	await _fight(1.8)
	man.me.play.strike(SwordPlay.Cut.RIGHT)
	_skill.me.safe = true
	outcome = man.me.blow_against(_skill.me, man.global_position.direction_to(_player.global_position), Vector3.FORWARD)
	_check("whoever strikes past somebody stands open", outcome == Combatant.Outcome.DODGED and man.me.play.shock > 0.6, "%.2f" % man.me.play.shock)


func _test_help() -> void:
	await _fight(2.5)
	var from: Vector3 = _player.global_position
	var fastest: float = 0.0
	var landed: int = _skill.landed_hits
	await _tap(&"use")
	for i: int in 25:
		await get_tree().process_frame
		_yard.master.global_position = from + Vector3(0, 0, -2.5)
		# A stopped cut has met, too, but here only the way counts.
		_yard.master.me.play.parrying = false
		fastest = maxf(fastest, Vector2(_player.velocity.x, _player.velocity.z).length())
	_check("a cut a little too far away steps in and hits, without a jump", _skill.landed_hits > landed and fastest < 5.0, "%.2f m, at most %.1f m/s" % [_player.global_position.distance_to(from), fastest])


func _test_feint() -> void:
	await _fight(1.8)
	var landed: int = _skill.landed_hits
	await _tap(&"use")
	Input.action_press(&"aim")
	for i: int in 25:
		_still(1.8)
		await get_tree().process_frame
	_check("a light cut turns into a guard in its first pictures", _skill.landed_hits == landed and _skill.play.parrying, "")
	_release()


func _test_slow_end() -> void:
	await _fight(1.8)
	_yard.master.me.hits_left = 1
	await _tap(&"use")
	var slowest: float = 1.0
	for i: int in 30:
		if _yard.master.stands():
			_still(1.8)
		await get_tree().process_frame
		slowest = minf(slowest, Engine.time_scale)
		if slowest < 1.0:
			break
	_player.put_at(_player.global_position + Vector3(12, 0, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	_check("the last blow is slow, and leaving at that moment ends it", slowest < 0.5 and is_equal_approx(Engine.time_scale, 1.0), "%.2f, then %.2f" % [slowest, Engine.time_scale])


# --- Tools --------------------------------------------------------------------------

func _fight(far: float) -> void:
	_release()
	_player.put_away()
	await _wait(0.3)
	var man: Opponent = _yard.master
	man.figure.stand()
	man.mind.temper = man.temper
	man._to(Opponent.State.REST)
	man.global_position = man._home.origin
	await _wait(0.1)
	(_player.get_node("Survival") as Survival).stamina = 1.0
	_player.put_at(TerrainShape.shared().on_ground(Vector2(-13, 12), 0.05), 0.0)
	_skill = _yard.fence([man])
	man.mind.temper = FightTemper.master()
	man.mind.temper.pause = Vector2(99, 99)
	man.mind.temper.guards = -2.0
	man.mind.temper.steps_back = 0.0
	man.mind._next = 99.0
	await _wait(0.5)
	_still(far)
	await get_tree().physics_frame
	await _wait(0.4)
	_still(far)


## The master only stands there.
func _still(far: float) -> void:
	var man: Opponent = _yard.master
	man.velocity = Vector3.ZERO
	man.me.play.parrying = false
	man.me.safe = false
	man.global_position = _player.global_position + Vector3(0, 0, -far)


func _picture_begins() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame


func _tap(action: StringName) -> void:
	await _picture_begins()
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)


func _release() -> void:
	for action: StringName in [&"use", &"aim", &"move_forward"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1
